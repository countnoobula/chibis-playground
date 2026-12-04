extends RefCounted
class_name TreeCanopyGeometry

## Appends authored-looking leaf and needle sprays to the existing foliage
## surface. This module owns its random stream so changing canopy detail never
## changes the wood topology for a given seed.

const SPECIES_SEED_SALT := {
	"forked_birch": 0x1B17,
	"hollow_oak": 0x0A4B,
	"woodland_fir": 0xF17,
	"berry_rowan": 0xB377,
	"broad_elder": 0xE1DE,
	"leaning_creek_tree": 0xA1DE,
	"tiered_hazel": 0xA2E1,
	"weeping_willow": 0x7110,
}
const SPRAY_LIMITS := {
	"forked_birch": 50,
	"hollow_oak": 50,
	"woodland_fir": 87,
	"berry_rowan": 36,
	"broad_elder": 48,
	"leaning_creek_tree": 80,
	"tiered_hazel": 80,
	"weeping_willow": 96,
}
const LEAVES_PER_SPRAY := {
	"forked_birch": 6,
	"hollow_oak": 6,
	"woodland_fir": 8,
}
const BIRCH_TINTS := [
	Color(0.78, 0.86, 0.48),
	Color(0.94, 0.94, 0.61),
	Color(0.86, 0.91, 0.55),
	Color(0.69, 0.82, 0.43),
]
const OAK_TINTS := [
	Color(0.78, 0.85, 0.47),
	Color(0.91, 0.92, 0.56),
	Color(0.84, 0.89, 0.51),
	Color(0.68, 0.79, 0.39),
]
const FIR_TINTS := [
	Color(0.62, 0.76, 0.46),
	Color(0.79, 0.86, 0.57),
	Color(0.70, 0.82, 0.50),
	Color(0.52, 0.69, 0.36),
]
const ROWAN_TINTS := [
	Color(0.78, 0.90, 0.52),
	Color(0.94, 0.97, 0.67),
	Color(0.86, 0.92, 0.56),
	Color(0.68, 0.82, 0.42),
]
const ELDER_TINTS := [
	Color(0.77, 0.87, 0.46),
	Color(0.94, 0.96, 0.61),
	Color(0.86, 0.92, 0.53),
	Color(0.66, 0.79, 0.37),
]
const ALDER_TINTS := [
	Color(0.77, 0.88, 0.48),
	Color(0.93, 0.96, 0.62),
	Color(0.84, 0.92, 0.55),
	Color(0.68, 0.80, 0.40),
]
const HAZEL_TINTS := [
	Color(0.76, 0.87, 0.44),
	Color(0.93, 0.95, 0.59),
	Color(0.85, 0.91, 0.51),
	Color(0.67, 0.79, 0.36),
]
const WILLOW_TINTS := [
	Color(0.81, 0.89, 0.48),
	Color(0.96, 0.97, 0.62),
	Color(0.88, 0.92, 0.52),
	Color(0.70, 0.81, 0.38),
]


## `attachments` are local-space branch samples from the wood generator. Their
## coordinates are already scaled for `stage`, so this method only uses
## `scale` to size the foliage detail and derive a species-specific RNG seed.
static func append_canopy(
		foliage: SurfaceTool,
		preset: Dictionary,
		stage: String,
		height_m: float,
		scale: float,
		attachments: Array[Dictionary],
		seed_value: int,
		capture_growth_anchors: bool = false) -> void:
	if foliage == null or attachments.is_empty():
		return
	var species := String(preset.get("species", preset.get("id", "")))
	if not SPRAY_LIMITS.has(species):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _canopy_seed(seed_value, species)
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var foliage_data: Dictionary = preset.get("foliage", {})
	var crown: Dictionary = preset.get("crown", {})
	var growth: Dictionary = preset.get("growth", {})
	var density := clampf(float(crown.get("density", 1.0)), 0.55, 1.15)
	var base_leaf_size := float(foliage_data.get("leaf_size", 0.2)) * scale
	var leaf_size := maxf(base_leaf_size, 0.035)
	var crown_scale := pow(scale, float(growth.get("crown_exponent", 1.12)))
	var width := float(dimensions.get("crown_width", 3.0)) * crown_scale
	var stage_density := _stage_density(stage)
	var spray_cap := int(SPRAY_LIMITS[species])
	var paths := _prepare_paths(attachments, species)
	if paths.is_empty():
		return
	var total_length := 0.0
	for path: Dictionary in paths:
		total_length += float(path.get("usable_length", 0.0))
	if total_length <= 0.001:
		return
	var leaf_count := int(LEAVES_PER_SPRAY.get(species, 1))
	var crown_layers := maxi(4, int(crown.get("layers", 5)))
	if species == "woodland_fir":
		_append_fir_sprays(foliage, rng, paths, stage_density, density, leaf_size, width, leaf_count, crown_layers, spray_cap, capture_growth_anchors)
		return
	if species in ["berry_rowan", "broad_elder", "leaning_creek_tree", "tiered_hazel", "weeping_willow"]:
		_append_roster_canopy(foliage, preset, species, stage, height_m, paths,
			rng, stage_density, density, leaf_size, crown_layers, spray_cap, capture_growth_anchors)
		return
	var spray_count := _spray_count(species, attachments, leaf_size, width, density, stage_density, spray_cap)
	if spray_count <= 0:
		return
	var endpoint_sprays := mini(spray_count, paths.size())
	for endpoint_index in endpoint_sprays:
		# Give every branch a visible terminal spray first. Uniform sampling alone
		# can miss short twigs and leave the silhouette bare at eye level.
		var path_index := int(floor(float(endpoint_index) * float(paths.size()) / float(endpoint_sprays)))
		var path: Dictionary = paths[path_index]
		var tier := int(path.get("tier", 0))
		if species == "woodland_fir" and tier >= 10:
			tier = int(floor(float(tier) / 10.0))
		var endpoint_fraction := 0.90
		if species == "woodland_fir" and tier >= crown_layers - 2:
			# Turn the top two fir whorls into the rising leader above the skirts.
			endpoint_fraction = 0.08
		var sample := _sample_path_entry(path, float(path.get("usable_length", 0.0)) * endpoint_fraction)
		_set_growth_anchor_tag(foliage, path_index, endpoint_fraction, capture_growth_anchors)
		_append_spray(foliage, rng, species,
			sample.get("point", Vector3.ZERO),
			sample.get("tangent", Vector3.UP),
			String(sample.get("role", "")),
			int(sample.get("tier", 0)),
			leaf_size, width, leaf_count, crown_layers)
	for spray_index in spray_count:
		if spray_index < endpoint_sprays:
			continue
		# Fill between the terminal sprays with a small seeded offset so spacing
		# feels grown rather than tiled.
		var remaining_sprays := spray_count - endpoint_sprays
		var spacing := total_length / float(maxi(remaining_sprays, 1))
		var interior_index := spray_index - endpoint_sprays
		var distance := (float(interior_index) + rng.randf_range(0.18, 0.82)) * spacing
		var sample := _sample_path(paths, distance)
		var location := _locate_path_fraction(paths, distance)
		_set_growth_anchor_tag(foliage,
			int(location.get("path_index", 0)),
			float(location.get("fraction", 0.0)),
			capture_growth_anchors)
		var point: Vector3 = sample.get("point", Vector3.ZERO)
		var tangent: Vector3 = sample.get("tangent", Vector3.UP)
		var role := String(sample.get("role", ""))
		var tier := int(sample.get("tier", 0))
		_append_spray(foliage, rng, species, point, tangent, role, tier,
			leaf_size, width, leaf_count, crown_layers)


## Appends a fixed, full-density set of birch leaf groups for growth morphs.
## Each group stays attached to its sampled branch point; only its blade scale
## and fold/open profile change with age. The group order and random stream are
## stable for a given seed, so every pose has matching surface topology.
static func append_birch_growth_canopy(
		foliage: SurfaceTool,
		preset: Dictionary,
		scale: float,
		attachments: Array[Dictionary],
		seed_value: int,
		growth_phase: float,
		fixed_spray_count: int = -1,
		reference_attachments: Array[Dictionary] = []) -> void:
	if foliage == null or attachments.is_empty():
		return
	var species := String(preset.get("species", preset.get("id", "")))
	if species != "forked_birch":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = _canopy_seed(seed_value, species)
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var foliage_data: Dictionary = preset.get("foliage", {})
	var crown: Dictionary = preset.get("crown", {})
	var growth: Dictionary = preset.get("growth", {})
	var density := clampf(float(crown.get("density", 1.0)), 0.55, 1.15)
	var leaf_size := maxf(float(foliage_data.get("leaf_size", 0.2)) * scale, 0.035)
	var crown_scale := pow(scale, float(growth.get("crown_exponent", 1.12)))
	var width := float(dimensions.get("crown_width", 3.0)) * crown_scale
	var spray_cap := int(SPRAY_LIMITS[species])
	var paths := _prepare_paths(attachments, species)
	if paths.is_empty():
		return
	var total_length := 0.0
	for path: Dictionary in paths:
		total_length += float(path.get("usable_length", 0.0))
	if total_length <= 0.001:
		return
	var reference_paths := paths
	var reference_total_length := total_length
	if growth_phase < 2.0 and not reference_attachments.is_empty():
		reference_paths = _prepare_paths(reference_attachments, species)
		if reference_paths.size() != paths.size():
			push_error("Birch growth reference and age pose have different branch attachment counts")
			return
		for path_index in paths.size():
			if (String(paths[path_index].get("role", "")) != String(reference_paths[path_index].get("role", ""))
					or int(paths[path_index].get("tier", -1)) != int(reference_paths[path_index].get("tier", -1))):
				push_error("Birch growth branch ordering changed between the mature reference and an age pose")
				return
		reference_total_length = 0.0
		for path: Dictionary in reference_paths:
			reference_total_length += float(path.get("usable_length", 0.0))
		if reference_total_length <= 0.001:
			return
	var leaf_count := int(LEAVES_PER_SPRAY.get(species, 1))
	var crown_layers := maxi(4, int(crown.get("layers", 5)))
	# Use mature density at every pose. Growth is expressed by the leaf groups,
	# not by adding or removing vertices as the world clock advances.
	var spray_count := fixed_spray_count
	if spray_count < 0:
		spray_count = _spray_count(species, attachments, leaf_size, width, density, 1.0, spray_cap)
	spray_count = clampi(spray_count, 0, spray_cap)
	if spray_count <= 0:
		return
	var endpoint_sprays := mini(spray_count, paths.size())
	for endpoint_index in endpoint_sprays:
		var path_index := int(floor(float(endpoint_index) * float(paths.size()) / float(endpoint_sprays)))
		var path: Dictionary = paths[path_index]
		var tier := int(path.get("tier", 0))
		var sample := _sample_path_entry(path, float(path.get("usable_length", 0.0)) * 0.90)
		var openness := _growth_group_openness(endpoint_index, spray_count, growth_phase)
		_append_spray(foliage, rng, species,
			sample.get("point", Vector3.ZERO),
			sample.get("tangent", Vector3.UP),
			String(sample.get("role", "")),
			tier, leaf_size, width, leaf_count, crown_layers,
			lerpf(0.035, 1.0, openness), openness)
	for spray_index in spray_count:
		if spray_index < endpoint_sprays:
			continue
		var remaining_sprays := spray_count - endpoint_sprays
		var spacing := total_length / float(maxi(remaining_sprays, 1))
		var interior_index := spray_index - endpoint_sprays
		var distance_jitter := rng.randf_range(0.18, 0.82)
		var distance := (float(interior_index) + distance_jitter) * spacing
		var sample: Dictionary
		var path_index: int
		var path_fraction: float
		if growth_phase >= 2.0 or reference_attachments.is_empty():
			# Keep the published mature pose's exact sampling and floating-point
			# evaluation order unchanged.
			sample = _sample_path(paths, distance)
			var location := _locate_path_fraction(paths, distance)
			path_index = int(location.get("path_index", 0))
			path_fraction = float(location.get("fraction", 0.0))
		else:
			var reference_spacing := reference_total_length / float(maxi(remaining_sprays, 1))
			var reference_distance := (float(interior_index) + distance_jitter) * reference_spacing
			var reference_location := _locate_path_fraction(reference_paths, reference_distance)
			path_index = int(reference_location.get("path_index", 0))
			path_fraction = float(reference_location.get("fraction", 0.0))
			var age_path: Dictionary = paths[path_index]
			sample = _sample_path_entry(age_path, path_fraction * float(age_path.get("usable_length", 0.0)))
		var openness := _growth_group_openness(spray_index, spray_count, growth_phase)
		_append_spray(foliage, rng, species,
			sample.get("point", Vector3.ZERO),
			sample.get("tangent", Vector3.UP),
			String(sample.get("role", "")),
			int(sample.get("tier", 0)), leaf_size, width,
			leaf_count, crown_layers, lerpf(0.035, 1.0, openness), openness)


static func _locate_path_fraction(paths: Array[Dictionary], distance: float) -> Dictionary:
	var remaining := maxf(distance, 0.0)
	for path_index in paths.size():
		var usable_length := float(paths[path_index].get("usable_length", 0.0))
		if remaining > usable_length:
			remaining -= usable_length
			continue
		return {
			"path_index": path_index,
			"fraction": clampf(remaining / maxf(usable_length, 0.001), 0.0, 1.0),
		}
	if paths.is_empty():
		return {}
	return {"path_index": paths.size() - 1, "fraction": 1.0}


static func growth_anchor_paths(
		attachments: Array[Dictionary],
		species: String,
		reference_paths: Array[Dictionary] = []) -> Array[Dictionary]:
	if reference_paths.is_empty():
		return _prepare_paths(attachments, species)
	var result: Array[Dictionary] = []
	for reference: Dictionary in reference_paths:
		var attachment_index := int(reference.get("attachment_index", -1))
		if attachment_index < 0 or attachment_index >= attachments.size():
			return []
		var attachment: Dictionary = attachments[attachment_index]
		var start := _point(attachment, "start", Vector3.ZERO)
		var end := _point(attachment, "end", start)
		var tip := _point(attachment, "tip", end)
		var first_length := start.distance_to(end)
		var second_length := end.distance_to(tip)
		var total_length := first_length + second_length
		if total_length <= 0.001:
			return []
		var skip := _path_skip_fraction(species, String(attachment.get("role", "")))
		var skip_distance := total_length * skip
		result.append({
			"start": start,
			"end": end,
			"tip": tip,
			"first_length": first_length,
			"second_length": second_length,
			"skip_distance": skip_distance,
			"usable_length": total_length - skip_distance,
			"role": String(attachment.get("role", "")),
			"tier": int(attachment.get("tier", 0)),
			"attachment_index": attachment_index,
		})
	return result


static func growth_anchor_sample(paths: Array[Dictionary], path_index: int, fraction: float) -> Dictionary:
	if path_index < 0 or path_index >= paths.size():
		return {}
	var path: Dictionary = paths[path_index]
	return _sample_path_entry(path, clampf(fraction, 0.0, 1.0) * float(path.get("usable_length", 0.0)))


static func _set_growth_anchor_tag(foliage: SurfaceTool, path_index: int, fraction: float, capture: bool) -> void:
	if capture:
		foliage.set_uv2(Vector2(float(path_index), clampf(fraction, 0.0, 1.0)))


static func birch_growth_spray_count(preset: Dictionary, mature_attachments: Array[Dictionary]) -> int:
	var species := String(preset.get("species", preset.get("id", "")))
	if species != "forked_birch":
		return 0
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var foliage_data: Dictionary = preset.get("foliage", {})
	var crown: Dictionary = preset.get("crown", {})
	var leaf_size := maxf(float(foliage_data.get("leaf_size", 0.2)), 0.035)
	var width := float(dimensions.get("crown_width", 3.0))
	var density := clampf(float(crown.get("density", 1.0)), 0.55, 1.15)
	return _spray_count(species, mature_attachments, leaf_size, width, density, 1.0, int(SPRAY_LIMITS[species]))


static func _growth_group_openness(group_index: int, group_count: int, growth_phase: float) -> float:
	# Spread leaf emergence throughout both forks rather than making one side of
	# the canopy fill before the other. The golden-ratio sequence is deterministic
	# and gives a well-distributed order for the current 50-group cap.
	var group_order := fposmod(float(group_index) * 0.61803398875, 1.0)
	var threshold := lerpf(-0.35, 1.12, group_order)
	var progress := clampf((growth_phase - threshold) / 0.42, 0.0, 1.0)
	return progress * progress * (3.0 - 2.0 * progress)


static func _canopy_seed(seed_value: int, species: String) -> int:
	var salt := int(SPECIES_SEED_SALT.get(species, 0x17A))
	# A small integer mix is stable across project runs and independent of the
	# RandomNumberGenerator state used by the wood baker.
	var mixed := (seed_value * 1103515245 + salt * 12345) & 0x7fffffff
	return mixed if mixed != 0 else salt + 1


static func _stage_density(stage: String) -> float:
	match stage:
		"sapling":
			return 0.46
		"young":
			return 0.72
		_:
			return 1.0


static func _spray_count(
		species: String,
		attachments: Array[Dictionary],
		leaf_size: float,
		width: float,
		density: float,
		stage_density: float,
		cap: int) -> int:
	var usable_length := 0.0
	for attachment: Dictionary in attachments:
		var start := _point(attachment, "start", Vector3.ZERO)
		var end := _point(attachment, "end", start)
		var tip := _point(attachment, "tip", end)
		usable_length += start.distance_to(end) + end.distance_to(tip)
	if usable_length <= 0.001:
		return 0
	var spacing_factor := 1.8
	if species == "hollow_oak":
		spacing_factor = 1.65
	elif species == "woodland_fir":
		spacing_factor = 2.0
	var width_factor := 0.04
	if species == "hollow_oak":
		width_factor = 0.035
	elif species == "woodland_fir":
		width_factor = 0.03
	var spacing := maxf(leaf_size * spacing_factor, width * width_factor)
	var count := int(ceil(usable_length / spacing * density * stage_density))
	var minimum := mini(maxi(2, int(ceil(float(attachments.size()) * stage_density))), cap)
	return clampi(count, minimum, cap)


static func _prepare_paths(attachments: Array[Dictionary], species: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for attachment_index in attachments.size():
		var attachment: Dictionary = attachments[attachment_index]
		var start := _point(attachment, "start", Vector3.ZERO)
		var end := _point(attachment, "end", start)
		var tip := _point(attachment, "tip", end)
		var first_length := start.distance_to(end)
		var second_length := end.distance_to(tip)
		var total_length := first_length + second_length
		if total_length <= 0.035:
			continue
		var role := String(attachment.get("role", ""))
		var skip := _path_skip_fraction(species, role)
		var skip_distance := total_length * skip
		var usable_length := total_length - skip_distance
		if usable_length <= 0.02:
			continue
		result.append({
			"start": start,
			"end": end,
			"tip": tip,
			"first_length": first_length,
			"second_length": second_length,
			"skip_distance": skip_distance,
			"usable_length": usable_length,
			"role": role,
			"tier": int(attachment.get("tier", 0)),
			"attachment_index": attachment_index,
		})
	return result


static func _path_skip_fraction(species: String, role: String) -> float:
	if species == "forked_birch" and role.contains("fork"):
		# Keep the white trunk fork legible between the two leafy crown lobes.
		return 0.36
	if species == "hollow_oak" and role.contains("bough"):
		# Fill the outer boughs first; the crown stays open around its wood.
		return 0.28
	match species:
		"woodland_fir": return 0.10
		"berry_rowan": return 0.12
		"broad_elder": return 0.14
		"leaning_creek_tree": return 0.10
		"tiered_hazel": return 0.12
		"weeping_willow": return 0.08
	return 0.16


static func _sample_path(paths: Array[Dictionary], distance: float) -> Dictionary:
	var remaining := maxf(distance, 0.0)
	for path: Dictionary in paths:
		var usable := float(path.get("usable_length", 0.0))
		if remaining > usable:
			remaining -= usable
			continue
		return _sample_path_entry(path, remaining)
	return {}


static func _sample_path_entry(path: Dictionary, distance: float) -> Dictionary:
	var absolute_distance := float(path.get("skip_distance", 0.0)) + maxf(distance, 0.0)
	var first_length := float(path.get("first_length", 0.0))
	var second_length := float(path.get("second_length", 0.0))
	var start: Vector3 = path.get("start", Vector3.ZERO)
	var end: Vector3 = path.get("end", start)
	var tip: Vector3 = path.get("tip", end)
	if absolute_distance <= first_length and first_length > 0.001:
		var first_t := clampf(absolute_distance / first_length, 0.0, 1.0)
		return {
			"point": start.lerp(end, first_t),
			"tangent": (end - start).normalized(),
			"role": String(path.get("role", "")),
			"tier": int(path.get("tier", 0)),
		}
	if second_length > 0.001:
		var second_t := clampf((absolute_distance - first_length) / second_length, 0.0, 1.0)
		return {
			"point": end.lerp(tip, second_t),
			"tangent": (tip - end).normalized(),
			"role": String(path.get("role", "")),
			"tier": int(path.get("tier", 0)),
		}
	return {}


static func _append_fir_sprays(
		foliage: SurfaceTool,
		rng: RandomNumberGenerator,
		paths: Array[Dictionary],
		stage_density: float,
		density: float,
		leaf_size: float,
		crown_width: float,
		leaf_count: int,
		crown_layers: int,
		spray_cap: int,
		capture_growth_anchors: bool = false) -> void:
	var candidates: Array[Dictionary] = []
	for path_index in paths.size():
		var path: Dictionary = paths[path_index]
		var role := String(path.get("role", ""))
		var tier := int(path.get("tier", 0))
		if tier >= 10:
			tier = int(floor(float(tier) / 10.0))
		var fractions: Array[float] = [0.90]
		if role.contains("fir_sweep"):
			fractions = [0.12, 0.50, 0.90]
			if tier >= crown_layers - 2:
				fractions = [0.10, 0.52, 0.90]
		for fraction in fractions:
			var sample := _sample_path_entry(path, float(path.get("usable_length", 0.0)) * fraction)
			sample["tier"] = tier
			sample["path_index"] = path_index
			sample["path_fraction"] = fraction
			candidates.append(sample)
	if candidates.is_empty():
		return
	# Fill nearly every generated branch section at maturity. The preset's crown
	# density softly trims that count, and the age factor keeps young trees open.
	var density_factor := lerpf(0.90, 1.0, clampf(density, 0.0, 1.0))
	var requested := int(ceil(float(candidates.size()) * density_factor * stage_density))
	var spray_count := clampi(requested, mini(2, spray_cap), mini(candidates.size(), spray_cap))
	if spray_count <= 0:
		return
	for spray_index in spray_count:
		var candidate_index := int(floor((float(spray_index) + 0.5) * float(candidates.size()) / float(spray_count)))
		var sample: Dictionary = candidates[mini(candidate_index, candidates.size() - 1)]
		_set_growth_anchor_tag(foliage,
			int(sample.get("path_index", 0)), float(sample.get("path_fraction", 0.0)),
			capture_growth_anchors)
		_append_spray(foliage, rng, "woodland_fir",
			sample.get("point", Vector3.ZERO),
			sample.get("tangent", Vector3.UP),
			String(sample.get("role", "")),
			int(sample.get("tier", 0)),
			leaf_size, crown_width, leaf_count, crown_layers)


static func _append_roster_canopy(
		foliage: SurfaceTool,
		preset: Dictionary,
		species: String,
		stage: String,
		height_m: float,
		paths: Array[Dictionary],
		rng: RandomNumberGenerator,
		stage_density: float,
		density: float,
		leaf_size: float,
		crown_layers: int,
		spray_cap: int,
		capture_growth_anchors: bool = false) -> void:
	if species == "weeping_willow":
		_append_willow_canopy(foliage, preset, paths, rng, stage_density, density, leaf_size, height_m, spray_cap, capture_growth_anchors)
		return
	var total_length := 0.0
	for path: Dictionary in paths:
		total_length += float(path.get("usable_length", 0.0))
	var spray_count := _roster_spray_count(species, paths.size(), total_length,
		leaf_size, density, stage_density, spray_cap)
	if spray_count <= 0:
		return
	var samples := _roster_samples(paths, spray_count, rng)
	if species == "berry_rowan":
		var fruit_tints := _relative_fruit_tints(preset)
		var fruit_support_index := 0
		for sample_index in samples.size():
			var sample: Dictionary = samples[sample_index]
			_set_growth_anchor_tag(foliage,
				int(sample.get("path_index", 0)), float(sample.get("path_fraction", 0.0)),
				capture_growth_anchors)
			var point: Vector3 = sample.get("point", Vector3.ZERO)
			var tangent: Vector3 = sample.get("tangent", Vector3.UP)
			var tier := int(sample.get("tier", 0))
			var role := String(sample.get("role", ""))
			var radial := _roster_radial(point, preset, height_m)
			var axis := _roster_leaf_axis(species, tangent, radial, tier)
			var rachis_length := leaf_size * 6.0
			var fan_side := Vector3(-radial.z, 0.0, radial.x)
			if role.contains("rowan_leader"):
				# The two upright leader paths cap the split crown with vertical,
				# branching compound sprays; they never carry berry clusters.
				axis = (tangent.normalized() * 0.45 + radial * 0.14 + Vector3.UP * 0.76).normalized()
				rachis_length = leaf_size * 4.8
				_append_compound_spray(foliage, rng, species, point, axis, radial,
					leaf_size, tier, rachis_length)
				var leader_sign := -1.0 if sample_index % 2 == 0 else 1.0
				var leader_fan_point := point + axis * rachis_length * 0.62
				leader_fan_point += fan_side * leader_sign * leaf_size * 0.86 + Vector3.UP * leaf_size * 0.42
				var leader_fan_axis := (axis * 0.52 + fan_side * leader_sign * 0.62 + Vector3.UP * 0.16).normalized()
				var leader_stem := leader_fan_point - point
				_append_blade(foliage, point, leader_stem.normalized(), radial,
					leader_stem.length(), leaf_size * 0.075, &"rachis", 0.008, 0.11,
					Color(0.72, 0.80, 0.49), rng.randf_range(0.0, TAU), 0.035, 0.0)
				_append_compound_spray(foliage, rng, species, leader_fan_point,
					leader_fan_axis, radial, leaf_size * 0.76, tier, rachis_length * 0.56)
			else:
				_append_compound_spray(foliage, rng, species, point, axis, radial,
					leaf_size, tier, rachis_length)
				var fan_sign := -1.0 if sample_index % 2 == 0 else 1.0
				var secondary_point := point + radial * leaf_size * 1.45
				secondary_point += fan_side * fan_sign * leaf_size * 0.95 + Vector3.UP * leaf_size * 0.68
				var secondary_axis := (axis * 0.58 + radial * 0.18
					+ fan_side * fan_sign * 0.44 + Vector3.UP * 0.16).normalized()
				var fan_stem := secondary_point - point
				_append_blade(foliage, point, fan_stem.normalized(), radial,
					fan_stem.length(), leaf_size * 0.075, &"rachis", 0.008, 0.11,
					Color(0.72, 0.80, 0.49), rng.randf_range(0.0, TAU), 0.035, 0.0)
				_append_compound_spray(foliage, rng, species, secondary_point,
					secondary_axis, radial, leaf_size * 0.82, tier, rachis_length * 0.68)
			if bool(sample.get("terminal_sample", false)) or sample_index % 8 == 3:
				var cluster_center := point + radial * leaf_size * 0.28 + Vector3.UP * leaf_size * 0.20
				_append_terminal_leaf_cluster(foliage, rng, species, cluster_center,
					radial, leaf_size, tier, sample_index)
			# Bunches hang from alternating compound-support terminals. Keeping
			# them below and outside the leaf fans gives each cluster a clear shape
			# at player scale without loading every twig with fruit.
			if role.contains("rowan_compound") and bool(sample.get("terminal_sample", false)):
				if fruit_support_index % 2 == 0 and not fruit_tints.is_empty():
					var cluster_anchor := point + axis * rachis_length * 0.58
					cluster_anchor += radial * leaf_size * 0.45 + Vector3.DOWN * leaf_size * 1.75
					var stem_start := point + axis * rachis_length * 0.44
					var fruit_direction := (cluster_anchor - stem_start).normalized()
					_append_blade(foliage, stem_start, fruit_direction, radial,
						stem_start.distance_to(cluster_anchor), leaf_size * 0.09,
						&"rachis", 0.012, 0.075, Color(0.72, 0.80, 0.49),
						rng.randf_range(0.0, TAU), 0.025, 0.0)
					_append_rowan_fruit_cluster(foliage, rng, cluster_anchor,
						 radial, leaf_size, fruit_tints)
				fruit_support_index += 1
		return
	for sample_index in samples.size():
		var sample: Dictionary = samples[sample_index]
		_set_growth_anchor_tag(foliage,
			int(sample.get("path_index", 0)), float(sample.get("path_fraction", 0.0)),
			capture_growth_anchors)
		var point: Vector3 = sample.get("point", Vector3.ZERO)
		var tangent: Vector3 = sample.get("tangent", Vector3.UP)
		var tier := int(sample.get("tier", 0))
		var radial := _roster_radial(point, preset, height_m)
		if species == "broad_elder":
			var axis := _roster_leaf_axis(species, tangent, radial, tier)
			_append_compound_spray(foliage, rng, species, point, axis, radial,
				leaf_size, tier, leaf_size * 4.35)
			var fan_side := Vector3(-radial.z, 0.0, radial.x)
			var fan_sign := -1.0 if sample_index % 2 == 0 else 1.0
			var secondary_point := point + radial * leaf_size * 1.20
			secondary_point += fan_side * fan_sign * leaf_size * 0.76 + Vector3.UP * leaf_size * 0.60
			var secondary_axis := (axis * 0.54 + radial * 0.22
				+ fan_side * fan_sign * 0.40 + Vector3.UP * 0.20).normalized()
			var fan_stem := secondary_point - point
			_append_blade(foliage, point, fan_stem.normalized(), radial,
				fan_stem.length(), leaf_size * 0.08, &"rachis", 0.008, 0.12,
				Color(0.69, 0.76, 0.42), rng.randf_range(0.0, TAU), 0.045, 0.0)
			_append_compound_spray(foliage, rng, species, secondary_point,
				secondary_axis, radial, leaf_size * 0.84, tier, leaf_size * 3.0)
			if bool(sample.get("terminal_sample", false)) or sample_index % 7 == 2:
				var cluster_center := point + radial * leaf_size * 0.30 + Vector3.UP * leaf_size * 0.22
				_append_terminal_leaf_cluster(foliage, rng, species, cluster_center,
					radial, leaf_size, tier, sample_index)
		elif species == "leaning_creek_tree":
			_append_alder_spray(foliage, rng, point, tangent, radial, leaf_size, tier, sample_index)
			if bool(sample.get("terminal_sample", false)) or sample_index % 5 == 1:
				var cluster_center := point + radial * leaf_size * 0.32 + Vector3.UP * leaf_size * 0.18
				_append_terminal_leaf_cluster(foliage, rng, species, cluster_center,
					radial, leaf_size, tier, sample_index)
		elif species == "tiered_hazel":
			_append_hazel_spray(foliage, rng, point, tangent, radial, leaf_size, tier, sample_index)


static func _roster_spray_count(
		species: String,
		path_count: int,
		total_length: float,
		leaf_size: float,
		density: float,
		stage_density: float,
		cap: int) -> int:
	var spacing_factor := 0.84
	match species:
		"berry_rowan":
			spacing_factor = 0.92
		"broad_elder":
			spacing_factor = 0.62
		"leaning_creek_tree":
			spacing_factor = 0.70
		"tiered_hazel":
			spacing_factor = 0.74
	var spacing := maxf(leaf_size * spacing_factor, 0.075)
	var requested := int(ceil(total_length / spacing * density * stage_density))
	var minimum := mini(maxi(2, int(ceil(float(path_count) * stage_density))), cap)
	return clampi(requested, minimum, cap)


static func _roster_samples(
		paths: Array[Dictionary],
		count: int,
		rng: RandomNumberGenerator) -> Array[Dictionary]:
	var samples: Array[Dictionary] = []
	if paths.is_empty() or count <= 0:
		return samples
	var endpoint_count := mini(count, paths.size())
	for endpoint_index in endpoint_count:
		var path_index := int(floor(float(endpoint_index) * float(paths.size()) / float(endpoint_count)))
		var path: Dictionary = paths[path_index]
		var path_fraction := 0.94
		var sample := _sample_path_entry(path, float(path.get("usable_length", 0.0)) * path_fraction)
		if not sample.is_empty():
			sample["terminal_sample"] = true
			sample["path_index"] = path_index
			sample["path_fraction"] = path_fraction
			samples.append(sample)
	var remaining := count - samples.size()
	if remaining <= 0:
		return samples
	var total_length := 0.0
	for path: Dictionary in paths:
		total_length += float(path.get("usable_length", 0.0))
	var spacing := total_length / float(remaining)
	for sample_index in remaining:
		var distance := (float(sample_index) + rng.randf_range(0.24, 0.76)) * spacing
		var location := _locate_path_fraction(paths, distance)
		var sample := _sample_path(paths, distance)
		if not sample.is_empty():
			sample["path_index"] = int(location.get("path_index", 0))
			sample["path_fraction"] = float(location.get("fraction", 0.0))
			samples.append(sample)
	return samples


static func _roster_radial(point: Vector3, preset: Dictionary, height_m: float) -> Vector3:
	var trunk: Dictionary = preset.get("trunk", {})
	var lean := deg_to_rad(float(trunk.get("lean_degrees", 0.0)))
	var sweep := float(trunk.get("sweep_ratio", 0.18))
	var crown_center_x := sin(lean) * height_m * sweep * 0.72
	var radial := Vector3(point.x - crown_center_x, 0.0, point.z)
	if radial.length_squared() < 0.0025:
		radial = Vector3.RIGHT
	return radial.normalized()


static func _roster_leaf_axis(species: String, tangent: Vector3, radial: Vector3, tier: int) -> Vector3:
	var forward := tangent.normalized()
	var vertical := 0.30
	var radial_weight := 0.32
	var tangent_weight := 0.56
	if species == "berry_rowan":
		vertical = 0.30
		radial_weight = 0.38
		tangent_weight = 0.46
	elif species == "broad_elder":
		vertical = 0.22 + 0.07 * float(tier)
		radial_weight = 0.40
		tangent_weight = 0.50
	return (forward * tangent_weight + radial * radial_weight + Vector3.UP * vertical).normalized()


static func _append_compound_spray(
		foliage: SurfaceTool,
		rng: RandomNumberGenerator,
		species: String,
		point: Vector3,
		axis: Vector3,
		radial: Vector3,
		leaf_size: float,
		tier: int,
		rachis_length: float) -> void:
	var rowan := species == "berry_rowan"
	var pair_count := 5 if rowan else 4
	var leaflet_length := leaf_size * (1.58 if rowan else 1.72)
	var leaflet_width := leaf_size * (0.68 if rowan else 0.72)
	var leaflet_style: StringName = &"rowan_leaflet" if rowan else &"elder_leaflet"
	var leaf_tip_weight := 0.42 if rowan else 0.40
	var curvature := 0.055 if rowan else 0.075
	var colors: Array = ROWAN_TINTS if rowan else ELDER_TINTS
	var rachis_tint := Color(0.73, 0.80, 0.49) if rowan else Color(0.69, 0.76, 0.42)
	var side := _stable_side(axis, radial)
	if side.length_squared() < 0.0025:
		side = Vector3(-radial.z, 0.0, radial.x)
	var phase := rng.randf_range(0.0, TAU)
	var stem_base := point + Vector3.UP * leaf_size * 0.025
	_append_blade(foliage, stem_base, axis, radial + Vector3.UP * 0.45,
		rachis_length, leaf_size * 0.075, &"rachis", 0.008, 0.12,
		rachis_tint, phase, curvature * 0.35, 0.0)
	for pair_index in pair_count:
		var fraction := (float(pair_index) + 0.7) / float(pair_count + 0.8)
		var joint := stem_base + axis * rachis_length * fraction
		var leaf_colors: Color = colors[rng.randi_range(0, colors.size() - 1)]
		for side_index in 2:
			var side_sign := -1.0 if side_index == 0 else 1.0
			var direction: Vector3 = (axis * 0.35 + side * side_sign * 0.76 + Vector3.UP * 0.12 + radial * 0.12).normalized()
			var base: Vector3 = joint + side * side_sign * leaf_size * 0.045
			var plane_hint := radial * 0.62 + axis * 0.28 + Vector3.UP * 0.40
			_append_blade(foliage, base, direction, plane_hint, leaflet_length,
				leaflet_width, leaflet_style, 0.012, leaf_tip_weight,
				leaf_colors, rng.randf_range(0.0, TAU), curvature, 0.018)
	var terminal_base := stem_base + axis * rachis_length * 0.94
	var terminal_color: Color = colors[rng.randi_range(0, colors.size() - 1)]
	_append_blade(foliage, terminal_base, (axis * 0.90 + radial * 0.16 + Vector3.UP * 0.10).normalized(),
		radial + Vector3.UP * 0.35, leaflet_length * 0.88, leaflet_width * 0.96,
		leaflet_style, 0.012, leaf_tip_weight, terminal_color,
		rng.randf_range(0.0, TAU), curvature, 0.018)


static func _append_alder_spray(
		foliage: SurfaceTool,
		rng: RandomNumberGenerator,
		point: Vector3,
		tangent: Vector3,
		radial: Vector3,
		leaf_size: float,
		tier: int,
		sample_index: int) -> void:
	var side := Vector3(-radial.z, 0.0, radial.x)
	var count := 5
	for leaf_index in count:
		var sign := -1.0 if (sample_index + leaf_index + tier) % 2 == 0 else 1.0
		var along_branch := (float(leaf_index) - 2.0) * 0.20
		var base := point + tangent.normalized() * leaf_size * along_branch
		base += side * sign * leaf_size * (0.05 + 0.025 * float(leaf_index % 2))
		base += Vector3.UP * leaf_size * (0.03 * float(leaf_index % 3))
		var radial_angle := sign * (0.10 + 0.12 * float(leaf_index % 3))
		var leaf_radial := radial.rotated(Vector3.UP, radial_angle)
		var direction := (tangent.normalized() * 0.28 + leaf_radial * 0.52
			+ side * sign * 0.14 + Vector3.UP * (0.27 + 0.08 * float(leaf_index % 2))).normalized()
		var tint: Color = ALDER_TINTS[(sample_index + leaf_index + tier) % ALDER_TINTS.size()]
		_append_blade(foliage, base, direction, leaf_radial + Vector3.UP * 0.48,
			leaf_size * rng.randf_range(2.24, 2.62), leaf_size * rng.randf_range(1.30, 1.54), &"alder_leaf",
			0.012, 0.42, tint, rng.randf_range(0.0, TAU), 0.055, 0.018)


static func _append_hazel_spray(
		foliage: SurfaceTool,
		rng: RandomNumberGenerator,
		point: Vector3,
		tangent: Vector3,
		radial: Vector3,
		leaf_size: float,
		tier: int,
		sample_index: int) -> void:
	var side := Vector3(-radial.z, 0.0, radial.x)
	var count := 5
	for leaf_index in count:
		var sign := -1.0 if (sample_index + leaf_index) % 2 == 0 else 1.0
		var along_branch := (float(leaf_index) - 2.0) * 0.18
		var base := point + tangent.normalized() * leaf_size * along_branch
		base += side * sign * leaf_size * (0.04 + 0.025 * float(leaf_index % 2))
		base += Vector3.UP * leaf_size * (0.04 * float(leaf_index % 3))
		var tier_lift := 0.39 - float(tier) * 0.045 + (0.07 if leaf_index % 2 == 0 else -0.02)
		var leaf_radial := radial.rotated(Vector3.UP, sign * (0.12 + float(leaf_index % 3) * 0.16))
		var direction := (tangent.normalized() * 0.18 + leaf_radial * 0.48
			+ side * sign * 0.20 + Vector3.UP * tier_lift).normalized()
		var tint: Color = HAZEL_TINTS[(sample_index + leaf_index + tier) % HAZEL_TINTS.size()]
		_append_blade(foliage, base, direction, leaf_radial * 0.74 + Vector3.UP * 0.55,
			leaf_size * rng.randf_range(2.18, 2.52), leaf_size * rng.randf_range(1.60, 1.86), &"hazel_leaf",
			0.01, 0.40, tint, rng.randf_range(0.0, TAU), 0.045, 0.018)


static func _append_terminal_leaf_cluster(
		foliage: SurfaceTool,
		rng: RandomNumberGenerator,
		species: String,
		center: Vector3,
		radial: Vector3,
		leaf_size: float,
		tier: int,
		cluster_index: int) -> void:
	var count := 10
	var leaf_style: StringName = &"rowan_leaflet"
	var length_factor := 1.42
	var width_factor := 0.70
	var leaf_tip_weight := 0.42
	var colors: Array = ROWAN_TINTS
	if species == "broad_elder":
		count = 18
		leaf_style = &"elder_leaflet"
		length_factor = 1.88
		width_factor = 0.94
		leaf_tip_weight = 0.40
		colors = ELDER_TINTS
	elif species == "leaning_creek_tree":
		count = 16
		leaf_style = &"alder_leaf"
		length_factor = 2.52
		width_factor = 1.58
		leaf_tip_weight = 0.42
		colors = ALDER_TINTS
	var side := Vector3(-radial.z, 0.0, radial.x)
	var phase := rng.randf_range(0.0, TAU) + float(cluster_index) * 0.27
	var vertical_layers: Array[float] = [-0.42, -0.18, 0.08, 0.32, 0.56]
	for leaf_index in count:
		var angle := TAU * float(leaf_index) / float(count) + phase
		var ring := radial * cos(angle) + side * sin(angle)
		var vertical_layer := vertical_layers[leaf_index % vertical_layers.size()]
		var is_umbrella_fan := species in ["broad_elder", "leaning_creek_tree"]
		var base := center + ring * leaf_size * (0.38 if is_umbrella_fan else 0.27)
		base += Vector3.UP * leaf_size * (vertical_layer * 0.20 + 0.03 * float(tier % 2))
		var direction := (ring * 0.64 + radial * 0.18 + Vector3.UP * vertical_layer * 0.46).normalized()
		var plane_hint := radial * 0.62 + side * 0.48 + Vector3.UP * 0.35
		if is_umbrella_fan:
			# Spread the terminal rosette low and out around the bough, so it joins
			# neighboring sprays into a layered umbrella rather than a tip tuft.
			var umbrella_lift := vertical_layer * 0.20 + 0.08
			direction = (ring * 0.80 + radial * 0.14 + Vector3.UP * umbrella_lift).normalized()
			plane_hint = radial * 0.36 + side * 0.70 + Vector3.UP * 0.24
		var tint: Color = colors[(cluster_index + leaf_index + tier) % colors.size()]
		var length_variation := rng.randf_range(0.86, 1.16)
		var width_variation := rng.randf_range(0.88, 1.14)
		_append_blade(foliage, base, direction, plane_hint,
			leaf_size * length_factor * length_variation,
			leaf_size * width_factor * width_variation,
			leaf_style, 0.012, leaf_tip_weight, tint,
			rng.randf_range(0.0, TAU), 0.045, 0.018)


static func _append_willow_canopy(
		foliage: SurfaceTool,
		preset: Dictionary,
		paths: Array[Dictionary],
		rng: RandomNumberGenerator,
		stage_density: float,
		density: float,
		leaf_size: float,
		height_m: float,
		spray_cap: int,
		capture_growth_anchors: bool = false) -> void:
	var drop_index := 0
	var sprays_used := 0
	var arch_fractions: Array[float] = [0.16, 0.34, 0.54, 0.74, 0.94]
	var arch_lifts: Array[float] = [0.62, 0.32, -0.06]
	for path_index in paths.size():
		var path: Dictionary = paths[path_index]
		if sprays_used >= spray_cap:
			return
		var role := String(path.get("role", ""))
		var usable_length := float(path.get("usable_length", 0.0))
		if usable_length <= 0.03:
			continue
		var tier := int(path.get("tier", 0))
		if role.contains("willow_drop"):
			var spacing := maxf(leaf_size * 0.70, 0.075)
			var leaf_count := mini(clampi(int(ceil(usable_length / spacing * density * stage_density)), 2, 9), spray_cap - sprays_used)
			for leaf_index in leaf_count:
				var fraction := (float(leaf_index) + rng.randf_range(0.38, 0.62)) / float(leaf_count)
				_set_growth_anchor_tag(foliage, path_index, fraction, capture_growth_anchors)
				var sample := _sample_path_entry(path, usable_length * fraction)
				var point: Vector3 = sample.get("point", Vector3.ZERO)
				var tangent: Vector3 = sample.get("tangent", Vector3.DOWN)
				var radial := _roster_radial(point, preset, height_m)
				var side := Vector3(-radial.z, 0.0, radial.x)
				for curtain_path in 3:
					var fan_angle := TAU * float(curtain_path) / 3.0 + float(drop_index) * 0.31
					var fan := side * cos(fan_angle) + radial * sin(fan_angle)
					var bundle_center := point + fan * leaf_size * 0.80
					bundle_center += tangent * leaf_size * (0.10 * float(curtain_path - 1))
					for curtain_leaf in 3:
						var leaf_offset := float(curtain_leaf - 1)
						var splay := fan.rotated(Vector3.UP, leaf_offset * 0.18)
						var base := bundle_center + splay * leaf_size * (0.10 + 0.07 * absf(leaf_offset))
						base += tangent * leaf_size * (0.13 * leaf_offset)
						var direction := (tangent * 0.15 + Vector3.DOWN * 0.68
							+ fan * 0.34 + splay * (0.12 * leaf_offset)
							+ radial * 0.10).normalized()
						var tint: Color = WILLOW_TINTS[(drop_index + curtain_path + curtain_leaf + tier) % WILLOW_TINTS.size()]
						var lengths := [3.70, 4.18, 4.56]
						_append_blade(foliage, base, direction, radial + side * 0.45,
							leaf_size * float(lengths[curtain_leaf]) * rng.randf_range(0.96, 1.08),
							leaf_size * rng.randf_range(0.98, 1.14), &"willow_leaf",
							0.018, 0.50, tint, rng.randf_range(0.0, TAU), -0.025, -0.015)
				drop_index += 1
				sprays_used += 1
				if sprays_used >= spray_cap:
					return
		elif role.contains("willow_high_arch"):
			# Layer compact fans over the full arch. Each fan opens in several
			# horizontal directions while a few leaves turn down into the curtains.
			for arch_leaf in 5:
				if sprays_used >= spray_cap:
					return
				var fraction: float = arch_fractions[arch_leaf]
				_set_growth_anchor_tag(foliage, path_index, fraction, capture_growth_anchors)
				var sample := _sample_path_entry(path, usable_length * fraction)
				var point: Vector3 = sample.get("point", Vector3.ZERO)
				var tangent: Vector3 = sample.get("tangent", Vector3.UP)
				var radial := _roster_radial(point, preset, height_m)
				var side := Vector3(-radial.z, 0.0, radial.x)
				for fan_index in 10:
					var fan_angle := TAU * float(fan_index) / 10.0 + float(arch_leaf) * 0.25
					var fan := side * cos(fan_angle) + radial * sin(fan_angle)
					var lift: float = arch_lifts[fan_index % 3]
					var fan_direction: Vector3 = (tangent * 0.34 + fan * 0.48
						+ radial * 0.12 + Vector3.UP * lift).normalized()
					var base := point + fan * leaf_size * 0.43
					base += Vector3.UP * leaf_size * (0.12 + 0.10 * float(fan_index % 3))
					var tint: Color = WILLOW_TINTS[(drop_index + fan_index) % WILLOW_TINTS.size()]
					_append_blade(foliage, base, fan_direction, radial + side * 0.52 + Vector3.UP * 0.18,
						leaf_size * rng.randf_range(3.48, 4.18),
						leaf_size * rng.randf_range(0.88, 1.06), &"willow_leaf",
						0.012, 0.46, tint, rng.randf_range(0.0, TAU), 0.025, 0.0)
					drop_index += 1
				if sprays_used >= spray_cap:
					return
				sprays_used += 1


static func _relative_fruit_tints(preset: Dictionary) -> Array[Color]:
	var values: Array = preset.get("foliage", {}).get("fruit_palette", [])
	if values.is_empty():
		return []
	var summer := Color.html(String(preset.get("foliage", {}).get("palette", {}).get("summer", "#78934b"))).srgb_to_linear()
	var result: Array[Color] = []
	for value in values:
		var target := Color.html(String(value)).srgb_to_linear()
		var relative := Color(
			target.r / maxf(summer.r, 0.02),
			target.g / maxf(summer.g, 0.02),
			target.b / maxf(summer.b, 0.02))
		# ArrayMesh stores vertex colors in bytes, so ratios above one clamp. Scale
		# by the red ceiling to preserve the coral hue after green material multiply.
		var red_ceiling := maxf(relative.r, 1.0)
		result.append(Color(relative.r / red_ceiling, relative.g / red_ceiling,
			relative.b / red_ceiling))
	return result


static func _append_rowan_fruit_cluster(
		foliage: SurfaceTool,
		rng: RandomNumberGenerator,
		center: Vector3,
		radial: Vector3,
		leaf_size: float,
		fruit_tints: Array[Color]) -> void:
	var side := Vector3(-radial.z, 0.0, radial.x)
	var cluster_radius := leaf_size * 1.30
	for berry_index in 7:
		var angle := TAU * float(berry_index) / 6.0 + rng.randf_range(-0.12, 0.12)
		# Spread the bunch in a front-readable vertical plane as well as in depth;
		# a flat ground-plane ring collapses to one line from the matched camera.
		var offset := side * sin(angle) * cluster_radius * 0.90
		offset += Vector3.UP * cos(angle) * cluster_radius * 0.78
		offset += radial * sin(angle * 2.0) * cluster_radius * 0.22
		offset += Vector3.DOWN * leaf_size * (0.10 + 0.04 * float(berry_index % 3))
		if berry_index == 6:
			offset = Vector3.DOWN * leaf_size * 0.06
		var tint: Color = fruit_tints[rng.randi_range(0, fruit_tints.size() - 1)]
		_append_low_poly_berry(foliage, center + offset,
		leaf_size * rng.randf_range(0.54, 0.60), tint, rng.randf_range(0.0, TAU))


static func _append_low_poly_berry(
		foliage: SurfaceTool,
		center: Vector3,
		radius: float,
		tint: Color,
		phase: float) -> void:
	const LATITUDES := 4
	const LONGITUDES := 7
	var radii := Vector3(radius * 0.88, radius * 1.08, radius * 0.88)
	var root_wind := 0.012
	var tip_wind := 0.025
	for latitude in LATITUDES:
		var a0 := PI * float(latitude) / float(LATITUDES)
		var a1 := PI * float(latitude + 1) / float(LATITUDES)
		for longitude in LONGITUDES:
			var b0 := TAU * float(longitude) / float(LONGITUDES) + phase
			var b1 := TAU * float(longitude + 1) / float(LONGITUDES) + phase
			var p00 := _ellipsoid_point(center, radii, a0, b0)
			var p01 := _ellipsoid_point(center, radii, a0, b1)
			var p10 := _ellipsoid_point(center, radii, a1, b0)
			var p11 := _ellipsoid_point(center, radii, a1, b1)
			var wind00 := lerpf(root_wind, tip_wind, clampf((p00.y - center.y) / maxf(radii.y, 0.001) * 0.5 + 0.5, 0.0, 1.0))
			var wind01 := lerpf(root_wind, tip_wind, clampf((p01.y - center.y) / maxf(radii.y, 0.001) * 0.5 + 0.5, 0.0, 1.0))
			var wind10 := lerpf(root_wind, tip_wind, clampf((p10.y - center.y) / maxf(radii.y, 0.001) * 0.5 + 0.5, 0.0, 1.0))
			var wind11 := lerpf(root_wind, tip_wind, clampf((p11.y - center.y) / maxf(radii.y, 0.001) * 0.5 + 0.5, 0.0, 1.0))
			var shade := 0.90 + 0.12 * (0.5 + 0.5 * sin(float(latitude + longitude) * 0.72 + phase))
			# Fruit tints may exceed one so the seasonal leaf base color can still
			# produce the palette's vivid coral/red fruit after multiplication.
			var berry_tint := Color(tint.r * shade, tint.g * shade, tint.b * shade)
			var uv00 := Vector2(float(longitude) / float(LONGITUDES), float(latitude) / float(LATITUDES))
			var uv01 := Vector2(float(longitude + 1) / float(LONGITUDES), float(latitude) / float(LATITUDES))
			var uv10 := Vector2(float(longitude) / float(LONGITUDES), float(latitude + 1) / float(LATITUDES))
			var uv11 := Vector2(float(longitude + 1) / float(LONGITUDES), float(latitude + 1) / float(LATITUDES))
			_add_triangle(foliage, p00, uv00, berry_tint, wind00,
				p10, uv10, berry_tint, wind10, p11, uv11, berry_tint, wind11)
			_add_triangle(foliage, p00, uv00, berry_tint, wind00,
				p11, uv11, berry_tint, wind11, p01, uv01, berry_tint, wind01)


static func _ellipsoid_point(center: Vector3, radii: Vector3, latitude: float, longitude: float) -> Vector3:
	var ring := sin(latitude)
	return center + Vector3(
		cos(longitude) * ring * radii.x,
		cos(latitude) * radii.y,
		sin(longitude) * ring * radii.z)


static func _append_spray(
		foliage: SurfaceTool,
		rng: RandomNumberGenerator,
		species: String,
		point: Vector3,
		tangent: Vector3,
		role: String,
		tier: int,
		leaf_size: float,
		crown_width: float,
		leaf_count: int,
		crown_layers: int,
		growth_scale: float = 1.0,
		unfurl: float = 1.0) -> void:
	var structural_tier := tier
	if species == "woodland_fir" and tier >= 10:
		# Accept the former composite payload while the baker transitions to
		# structural-only tier values.
		structural_tier = int(floor(float(tier) / 10.0))
	var radial := Vector3(point.x, 0.0, point.z)
	if radial.length_squared() < 0.0025:
		radial = tangent.cross(Vector3.FORWARD)
	if radial.length_squared() < 0.0025:
		radial = Vector3.RIGHT
	radial = radial.normalized()
	var up := Vector3.UP
	var primary_axis := tangent.normalized()
	var lifted := 0.20
	var length_scale := 2.75
	var width_scale := 1.02
	var curvature := 0.10
	var style := &"birch"
	var colors: Array = BIRCH_TINTS
	var wind_tip_min := 0.35
	var wind_tip_max := 0.45
	var primary_weight := 0.56
	var fan_weight := 0.72
	if species == "forked_birch" and role.contains("fork"):
		# The two structural leaders carry the two mature crown lobes.
		length_scale = 3.55
		width_scale = 1.78
	if species == "hollow_oak":
		style = &"oak"
		colors = OAK_TINTS
		lifted = 0.34
		length_scale = 2.95
		width_scale = 1.55
		curvature = 0.12
		wind_tip_min = 0.28
		wind_tip_max = 0.40
		up = Vector3.UP * 0.56
		primary_weight = 0.48
	elif species == "woodland_fir":
		style = &"needle"
		colors = FIR_TINTS
		lifted = 0.14
		length_scale = 5.20
		width_scale = 2.30
		curvature = 0.16
		wind_tip_min = 0.28
		wind_tip_max = 0.40
		up = Vector3.UP * 0.10
		primary_weight = 0.72
		fan_weight = 0.54
		if structural_tier >= crown_layers - 1:
			primary_axis = (tangent * 0.14 + radial * 0.18 + Vector3.UP).normalized()
		elif structural_tier >= crown_layers - 2:
			primary_axis = (tangent * 0.34 + radial * 0.30 + Vector3.UP * 0.72).normalized()
		else:
			primary_axis = (tangent * 0.70 + radial * 0.52 + Vector3.DOWN * 0.20).normalized()
	else:
		up = Vector3.UP * 0.30
		primary_axis = (tangent * 0.30 + radial * 0.66 + Vector3.UP * 0.28).normalized()
		if role.contains("fork"):
			# Spread each leader's fans outward to build a broad umbrella lobe.
			primary_axis = (tangent * 0.16 + radial * 0.78 + Vector3.UP * 0.38).normalized()
		elif role.contains("bough"):
			primary_axis = (tangent * 0.32 + radial * 0.52 + Vector3.UP * 0.42).normalized()
		if species == "hollow_oak":
			up = Vector3.UP * 0.56
			primary_axis = (tangent * 0.30 + radial * 0.55 + Vector3.UP * 0.52).normalized()
			if role.contains("leader"):
				primary_axis = (tangent * 0.22 + radial * 0.35 + Vector3.UP * 0.76).normalized()
	var spray_side := _stable_side(primary_axis, radial)
	# The shared shader applies height falloff and the material applies the
	# preset wind amplitude. Vertex alpha only describes how firmly each blade
	# is anchored at its base and how freely its tip can flex.
	const wind_root := 0.006
	var fan_span := leaf_size * growth_scale * (2.20 if species == "woodland_fir" else 0.92)
	if species == "forked_birch" and role.contains("fork"):
		fan_span = leaf_size * growth_scale * 1.55
	if species == "hollow_oak":
		fan_span = leaf_size * growth_scale * 1.08
	for leaf_index in leaf_count:
		var angle := TAU * float(leaf_index) / float(leaf_count) + rng.randf_range(-0.23, 0.23)
		var fan := spray_side * cos(angle) + primary_axis.cross(spray_side).normalized() * sin(angle)
		var jitter := Vector3(rng.randf_range(-0.16, 0.16), rng.randf_range(-0.10, 0.18), rng.randf_range(-0.16, 0.16))
		var leaf_direction := primary_axis * primary_weight + fan * fan_weight + up + jitter
		if species == "woodland_fir":
			# The skirt tips lift as the boughs sweep down and out from the leader.
			leaf_direction += Vector3.UP * (0.14 + 0.025 * float(structural_tier))
		leaf_direction = leaf_direction.normalized()
		var base := point + fan * rng.randf_range(fan_span * 0.10, fan_span * 1.08)
		base += tangent.normalized() * rng.randf_range(-leaf_size * growth_scale * 0.34, leaf_size * growth_scale * 0.34)
		var length_jitter := rng.randf_range(0.86, 1.16)
		var role_size := 1.0
		var role_width := 1.0
		if species == "hollow_oak" and role.contains("leader"):
			role_size = 0.78
			role_width = 0.75
		elif species == "woodland_fir" and role.contains("twig"):
			role_size = 0.84
			role_width = 0.88
		var blade_length := leaf_size * growth_scale * length_scale * length_jitter * role_size
		var blade_width := leaf_size * growth_scale * width_scale * rng.randf_range(0.84, 1.12) * role_width
		var plane_hint := radial * cos(angle) + tangent.normalized() * sin(angle) + fan * 0.4 + up * 0.25
		var tint: Color = colors[rng.randi_range(0, colors.size() - 1)]
		var phase := rng.randf_range(0.0, TAU)
		var wind_tip := lerpf(wind_tip_min, wind_tip_max, (sin(phase) + 1.0) * 0.5)
		_append_blade(
			foliage,
			base,
			leaf_direction,
			plane_hint,
			blade_length,
			blade_width,
			style,
			wind_root,
			wind_tip,
			tint,
			phase,
			curvature,
			lifted,
			unfurl)


static func _append_blade(
		foliage: SurfaceTool,
		base: Vector3,
		direction: Vector3,
		plane_hint: Vector3,
		length: float,
		max_width: float,
		style: StringName,
		wind_root: float,
		wind_tip: float,
		tint: Color,
		phase: float,
		curvature: float,
		lift: float,
		unfurl: float = 1.0) -> void:
	var forward := direction.normalized()
	var side := _stable_side(forward, plane_hint)
	var bend_axis := side.cross(forward).normalized()
	var seed_stations := PackedFloat32Array([0.0, 0.24, 0.52, 0.78, 1.0])
	var centers: Array[Vector3] = []
	var lefts: Array[Vector3] = []
	var rights: Array[Vector3] = []
	var wind_weights: Array[float] = []
	var fold := 1.0 - clampf(unfurl, 0.0, 1.0)
	for t in seed_stations:
		var envelope := pow(maxf(sin(PI * t), 0.0), 0.78)
		var shape := 1.0
		if style == &"rowan_leaflet":
			envelope = pow(maxf(sin(PI * t), 0.0), 0.62)
			shape = 0.94 + 0.06 * sin(t * TAU * 3.2 + phase)
		elif style == &"elder_leaflet":
			envelope = pow(maxf(sin(PI * t), 0.0), 0.88)
			shape = 0.91 + 0.09 * sin(t * TAU * 2.2 + phase)
		elif style == &"alder_leaf":
			envelope = pow(maxf(sin(PI * t), 0.0), 0.58)
			if t > 0.78:
				envelope = lerpf(envelope, 0.14, clampf((t - 0.78) / 0.22, 0.0, 1.0))
			shape = 0.94 + 0.06 * sin(t * TAU * 3.0 + phase)
		elif style == &"hazel_leaf":
			envelope = pow(maxf(sin(PI * t), 0.0), 0.54)
			var basal_lobes := 0.74 + 0.48 * exp(-pow((t - 0.34) / 0.23, 2.0))
			shape = basal_lobes * (0.95 + 0.05 * sin(t * TAU * 3.4 + phase))
		elif style == &"willow_leaf":
			envelope = pow(maxf(sin(PI * t), 0.0), 0.72)
			shape = 0.94 + 0.06 * sin(t * TAU * 5.0 + phase)
		elif style == &"oak":
			# Broad alternating lobes give the leaf a rounded oak outline.
			shape = 0.78 + 0.22 * (0.5 + 0.5 * sin(t * TAU * 2.7 + phase))
		elif style == &"birch":
			# Small alternating serrations keep birch blades narrow and toothed.
			shape = 0.91 + 0.09 * sin(t * TAU * 5.0 + phase)
		elif style == &"needle":
			shape = 0.82 + 0.18 * sin(t * TAU * 2.0 + phase)
		var width := max_width * envelope * shape
		var center := base + forward * (length * t)
		center += bend_axis * (length * curvature * sin(PI * t))
		center += Vector3.UP * (length * lift * sin(PI * t))
		var ridge := bend_axis * (max_width * 0.16 * envelope) + Vector3.UP * (max_width * 0.08 * envelope)
		var folded_edges := bend_axis * (width * 0.48 * fold)
		centers.append(center + ridge)
		lefts.append(center - side * width + folded_edges)
		rights.append(center + side * width - folded_edges)
		var eased_t := t * t * (3.0 - 2.0 * t)
		wind_weights.append(lerpf(wind_root, wind_tip, eased_t))
	for station in seed_stations.size() - 1:
		var t0 := seed_stations[station]
		var t1 := seed_stations[station + 1]
		var uv00 := Vector2(0.0, t0)
		var uv01 := Vector2(0.5, t0)
		var uv02 := Vector2(1.0, t0)
		var uv10 := Vector2(0.0, t1)
		var uv11 := Vector2(0.5, t1)
		var uv12 := Vector2(1.0, t1)
		var shadow := _shade(tint, 0.89)
		var ridge_tint := _shade(tint, 1.04)
		_add_triangle(foliage, lefts[station], uv00, shadow, wind_weights[station],
			centers[station], uv01, ridge_tint, wind_weights[station],
			centers[station + 1], uv11, ridge_tint, wind_weights[station + 1])
		_add_triangle(foliage, lefts[station], uv00, shadow, wind_weights[station],
			centers[station + 1], uv11, ridge_tint, wind_weights[station + 1],
			lefts[station + 1], uv10, shadow, wind_weights[station + 1])
		_add_triangle(foliage, centers[station], uv01, ridge_tint, wind_weights[station],
			rights[station], uv02, shadow, wind_weights[station],
			rights[station + 1], uv12, shadow, wind_weights[station + 1])
		_add_triangle(foliage, centers[station], uv01, ridge_tint, wind_weights[station],
			rights[station + 1], uv12, shadow, wind_weights[station + 1],
			centers[station + 1], uv11, ridge_tint, wind_weights[station + 1])


static func _add_triangle(
		foliage: SurfaceTool,
		p0: Vector3,
		uv0: Vector2,
		color0: Color,
		wind0: float,
		p1: Vector3,
		uv1: Vector2,
		color1: Color,
		wind1: float,
		p2: Vector3,
		uv2: Vector2,
		color2: Color,
		wind2: float) -> void:
	foliage.set_color(Color(color0.r, color0.g, color0.b, wind0))
	foliage.set_uv(uv0)
	foliage.add_vertex(p0)
	foliage.set_color(Color(color1.r, color1.g, color1.b, wind1))
	foliage.set_uv(uv1)
	foliage.add_vertex(p1)
	foliage.set_color(Color(color2.r, color2.g, color2.b, wind2))
	foliage.set_uv(uv2)
	foliage.add_vertex(p2)


static func _shade(color: Color, multiplier: float) -> Color:
	return Color(
		clampf(color.r * multiplier, 0.0, 1.0),
		clampf(color.g * multiplier, 0.0, 1.0),
		clampf(color.b * multiplier, 0.0, 1.0))


static func _stable_side(direction: Vector3, hint: Vector3) -> Vector3:
	var result := direction.cross(hint)
	if result.length_squared() < 0.001:
		result = direction.cross(Vector3.UP)
	if result.length_squared() < 0.001:
		result = direction.cross(Vector3.RIGHT)
	return result.normalized()


static func _point(data: Dictionary, key: String, fallback: Vector3) -> Vector3:
	var value: Variant = data.get(key, fallback)
	return value if value is Vector3 else fallback
