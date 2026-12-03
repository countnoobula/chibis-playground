extends RefCounted
class_name TreeCanopyGeometry

## Appends authored-looking leaf and needle sprays to the existing foliage
## surface. This module owns its random stream so changing canopy detail never
## changes the wood topology for a given seed.

const SPECIES_SEED_SALT := {
	"forked_birch": 0x1B17,
	"hollow_oak": 0x0A4B,
	"woodland_fir": 0xF17,
}
const SPRAY_LIMITS := {
	"forked_birch": 50,
	"hollow_oak": 50,
	"woodland_fir": 87,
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
		seed_value: int) -> void:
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
	var leaf_count := int(LEAVES_PER_SPRAY[species])
	var crown_layers := maxi(4, int(crown.get("layers", 5)))
	if species == "woodland_fir":
		_append_fir_sprays(foliage, rng, paths, stage_density, density, leaf_size, width, leaf_count, crown_layers, spray_cap)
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
		var point: Vector3 = sample.get("point", Vector3.ZERO)
		var tangent: Vector3 = sample.get("tangent", Vector3.UP)
		var role := String(sample.get("role", ""))
		var tier := int(sample.get("tier", 0))
		_append_spray(foliage, rng, species, point, tangent, role, tier,
			leaf_size, width, leaf_count, crown_layers)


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
	for attachment: Dictionary in attachments:
		var start := _point(attachment, "start", Vector3.ZERO)
		var end := _point(attachment, "end", start)
		var tip := _point(attachment, "tip", end)
		var first_length := start.distance_to(end)
		var second_length := end.distance_to(tip)
		var total_length := first_length + second_length
		if total_length <= 0.035:
			continue
		var role := String(attachment.get("role", ""))
		var skip := 0.16
		if species == "forked_birch" and role.contains("fork"):
			# Keep the white trunk fork legible between the two leafy crown lobes.
			skip = 0.36
		elif species == "hollow_oak" and role.contains("bough"):
			# Fill the outer boughs first; the crown stays open around its wood.
			skip = 0.28
		elif species == "woodland_fir":
			skip = 0.10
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
		})
	return result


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
		spray_cap: int) -> void:
	var candidates: Array[Dictionary] = []
	for path: Dictionary in paths:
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
		_append_spray(foliage, rng, "woodland_fir",
			sample.get("point", Vector3.ZERO),
			sample.get("tangent", Vector3.UP),
			String(sample.get("role", "")),
			int(sample.get("tier", 0)),
			leaf_size, crown_width, leaf_count, crown_layers)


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
		crown_layers: int) -> void:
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
	var fan_span := leaf_size * (2.20 if species == "woodland_fir" else 0.92)
	if species == "forked_birch" and role.contains("fork"):
		fan_span = leaf_size * 1.55
	if species == "hollow_oak":
		fan_span = leaf_size * 1.08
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
		base += tangent.normalized() * rng.randf_range(-leaf_size * 0.34, leaf_size * 0.34)
		var length_jitter := rng.randf_range(0.86, 1.16)
		var role_size := 1.0
		var role_width := 1.0
		if species == "hollow_oak" and role.contains("leader"):
			role_size = 0.78
			role_width = 0.75
		elif species == "woodland_fir" and role.contains("twig"):
			role_size = 0.84
			role_width = 0.88
		var blade_length := leaf_size * length_scale * length_jitter * role_size
		var blade_width := leaf_size * width_scale * rng.randf_range(0.84, 1.12) * role_width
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
			lifted)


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
		lift: float) -> void:
	var forward := direction.normalized()
	var side := _stable_side(forward, plane_hint)
	var bend_axis := side.cross(forward).normalized()
	var seed_stations := PackedFloat32Array([0.0, 0.24, 0.52, 0.78, 1.0])
	var centers: Array[Vector3] = []
	var lefts: Array[Vector3] = []
	var rights: Array[Vector3] = []
	var wind_weights: Array[float] = []
	for t in seed_stations:
		var envelope := pow(maxf(sin(PI * t), 0.0), 0.78)
		var shape := 1.0
		if style == &"oak":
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
		centers.append(center + ridge)
		lefts.append(center - side * width)
		rights.append(center + side * width)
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
