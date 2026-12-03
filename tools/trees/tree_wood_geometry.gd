extends RefCounted
## Seeded, editor-only wood geometry for the checkpoint-four species.
## This module is called only by the native mesh baker; runtime scenes load baked meshes.

const BIRCH := "forked_birch"
const OAK := "hollow_oak"
const FIR := "woodland_fir"
const ROWAN := "berry_rowan"
const ELDER := "broad_elder"
const CREEK_TREE := "leaning_creek_tree"
const HAZEL := "tiered_hazel"
const WILLOW := "weeping_willow"


static func append_wood(surface: SurfaceTool, preset: Dictionary, stage: String, scale: float, seed_value: int) -> Dictionary:
	var species := String(preset.get("species", preset.get("id", "")))
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	var h := float(dimensions.get("height", 5.0)) * scale
	var radius := float(dimensions.get("trunk_radius", 0.16)) * scale
	# Young crowns are narrower than a uniformly scaled mature tree, while the
	# collision radius and height continue to follow the published stage scale.
	var crown_scale := pow(scale, float(preset.get("growth", {}).get("crown_exponent", 1.12)))
	var width := float(dimensions.get("crown_width", 3.0)) * crown_scale
	var depth := float(dimensions.get("crown_depth", dimensions.get("crown_width", 3.0))) * crown_scale
	var root_spread := float(dimensions.get("root_spread", 1.0)) * pow(scale, 0.92)
	var lean := deg_to_rad(float(trunk.get("lean_degrees", 0.0)))
	var top := Vector3(sin(lean) * h * float(trunk.get("sweep_ratio", 0.18)), h, h * float(trunk.get("curve_ratio", 0.006)))
	var rng := RandomNumberGenerator.new()
	# Seed topology is shared by the three age stages so a sapling, young tree,
	# and mature tree keep homologous forks and branch positions.
	rng.seed = _stable_seed(species, seed_value)
	var attachments: Array[Dictionary] = []
	match species:
		BIRCH:
			_birch(surface, preset, h, radius, width, root_spread, top, rng, attachments)
		OAK:
			_oak(surface, preset, h, radius, width, root_spread, top, rng, attachments)
		FIR:
			_fir(surface, preset, h, radius, width, root_spread, top, rng, attachments)
		ROWAN:
			_rowan(surface, preset, h, radius, width, depth, root_spread, top, rng, attachments)
		ELDER:
			_elder(surface, preset, h, radius, width, depth, root_spread, top, rng, attachments)
		CREEK_TREE:
			_creek_tree(surface, preset, h, radius, width, depth, root_spread, rng, attachments)
		HAZEL:
			_hazel(surface, preset, h, radius, width, depth, root_spread, top, rng, attachments)
		WILLOW:
			_willow(surface, preset, h, radius, width, depth, root_spread, top, rng, attachments)
		_:
			return {"attachments": attachments, "uses_authored_normals": false}
	return {
		"attachments": attachments,
		"uses_authored_normals": true,
		"crown_width_m": width,
		"root_spread_m": root_spread,
		"stage": stage,
	}


static func _rowan(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, depth: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	# The Rowan keeps one curved dominant stem; its two main boughs leave at
	# different heights and sweep in opposite directions rather than forming a
	# symmetrical birch V.
	var trunk_points := PackedVector3Array([
		Vector3.ZERO,
		Vector3(width * 0.012, h * 0.17, 0.0),
		Vector3(width * 0.035, h * 0.36, depth * 0.012),
		Vector3(width * 0.085, h * 0.54, depth * 0.020),
		Vector3(width * 0.145, h * 0.73, depth * 0.018),
		Vector3(width * 0.115, h * 0.94, 0.0),
	])
	_append_growth_trunk(surface, trunk_points, h, radius, trunk, rng, 0.026)
	_append_new_roots(surface, preset, Vector3.ZERO, radius, root_spread, width, rng, 5)

	for bough_index in 2:
		var side := -1.0 if bough_index == 0 else 1.0
		var start := trunk_points[3] if bough_index == 0 else trunk_points[4]
		var outward := Vector3(side, 0.0, 0.0)
		var cross := Vector3(0.0, 0.0, -1.0 if bough_index == 0 else 1.0)
		var end_fraction := 0.40 if bough_index == 0 else 0.34
		var rise_fraction := 0.22 if bough_index == 0 else 0.25
		var bough := PackedVector3Array([
			start,
			start + outward * width * 0.11 + cross * depth * 0.025 + Vector3.UP * h * 0.035,
			start + outward * width * 0.23 + cross * depth * 0.045 + Vector3.UP * h * rise_fraction * 0.48,
			start + outward * width * (end_fraction - 0.07) + cross * depth * 0.060 + Vector3.UP * h * rise_fraction * 0.78,
			start + outward * width * end_fraction + cross * depth * 0.040 + Vector3.UP * h * rise_fraction,
		])
		var bough_radii := PackedFloat32Array([radius * 0.66, radius * 0.50, radius * 0.34, radius * 0.21, radius * 0.07])
		_add_weighted_branch(surface, bough, bough_radii, rng, attachments, &"rowan_leader", bough_index, 9, 0.30, 0.020)

		# Compound-leaf and berry supports grow along the two offset arms. Their
		# short, staggered laterals keep the crown airy and the fruit reachable.
		for support_index in 5:
			var t := 0.24 + 0.17 * float(support_index)
			var branch_base := _point_on_path(bough, t)
			var tangent := _tangent_on_path(bough, t)
			var z_sign := -1.0 if (support_index + bough_index) % 2 == 0 else 1.0
			var direction := (outward * 0.55 + Vector3.FORWARD * z_sign * 0.84).normalized()
			direction = (direction + tangent * 0.10).normalized()
			var reach := width * rng.randf_range(0.18, 0.23)
			var rise := reach * rng.randf_range(0.16, 0.30)
			var mid := branch_base + direction * reach * 0.52 + Vector3.UP * rise * 0.58
			var tip := branch_base + direction * reach + Vector3.UP * rise
			var support := PackedVector3Array([branch_base, mid, tip])
			var support_radii := PackedFloat32Array([radius * 0.30, radius * 0.16, maxf(radius * 0.04, 0.016)])
			_add_weighted_branch(surface, support, support_radii, rng, attachments, &"rowan_compound", support_index, 8, 0.30, 0.015)


static func _elder(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, depth: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	# The upright stem ends where the low boughs divide, avoiding a bare pole
	# rising through the center of the umbrella crown.
	var trunk_points := PackedVector3Array([
		Vector3.ZERO,
		Vector3(width * 0.018, h * 0.10, 0.0),
		Vector3(-width * 0.026, h * 0.21, depth * 0.014),
		Vector3(width * 0.028, h * 0.32, depth * 0.026),
		Vector3(width * 0.035, h * 0.42, 0.0),
	])
	var elder_trunk := trunk.duplicate(true)
	elder_trunk["root_flare"] = maxf(float(trunk.get("root_flare", 1.58)), 2.0)
	_append_growth_trunk(surface, trunk_points, h, radius, elder_trunk, rng, 0.034, 0.24)
	_append_new_roots(surface, preset, Vector3.ZERO, radius, root_spread, width, rng, int(trunk.get("root_buttress_count", 8)))

	var boughs := clampi(int(branching.get("primary_count", 2)), 2, 3)
	for bough_index in boughs:
		var side := -1.0 if bough_index % 2 == 0 else 1.0
		var start := trunk_points[3] if bough_index == 0 else trunk_points[4]
		var direction := Vector3(side, 0.0, rng.randf_range(-0.16, 0.16)).normalized()
		var cross := Vector3(-direction.z, 0.0, direction.x)
		var bough := PackedVector3Array([
			start + direction * radius * 0.12,
			start + direction * width * 0.13 + Vector3.UP * h * 0.025,
			start + direction * width * 0.27 + cross * depth * 0.035 + Vector3.UP * h * 0.070,
			start + direction * width * 0.36 + cross * depth * 0.050 + Vector3.UP * h * 0.15,
			start + direction * width * 0.40 + cross * depth * 0.030 + Vector3.UP * h * 0.22,
		])
		var bough_radii := PackedFloat32Array([radius * 0.82, radius * 0.66, radius * 0.47, radius * 0.28, radius * 0.075])
		_add_weighted_branch(surface, bough, bough_radii, rng, attachments, &"elder_bough", bough_index, 10, 0.29, 0.027)

		# Two rising inner forks from each bough meet above the trunk and fill
		# the center of the umbrella; two outer forks round the canopy edge.
		for twig_index in 4:
			var t := 0.43 + 0.16 * float(twig_index)
			var branch_base := _point_on_path(bough, t)
			var turn := -1.0 if twig_index % 2 == 0 else 1.0
			var lateral: Vector3
			var reach: float
			if twig_index < 2:
				lateral = Vector3(-side * 0.78, 0.0, turn * 0.62).normalized()
				reach = width * rng.randf_range(0.19, 0.245)
			else:
				lateral = Vector3(0.18 * side, 0.0, turn).normalized()
				reach = depth * rng.randf_range(0.34, 0.40)
			var rise := h * (0.26 if twig_index < 2 else 0.17)
			var fork_end := branch_base + lateral * reach * 0.75 + Vector3.UP * rise * 0.72
			var twig_end := branch_base + lateral * reach + Vector3.UP * rise
			var twig := PackedVector3Array([
				branch_base,
				branch_base.lerp(fork_end, 0.38) + Vector3.UP * reach * 0.050,
				branch_base.lerp(fork_end, 0.76) + Vector3.UP * reach * 0.018,
				fork_end,
				twig_end,
			])
			var twig_radii := PackedFloat32Array([radius * 0.36, radius * 0.25, radius * 0.16, radius * 0.09, maxf(radius * 0.03, 0.016)])
			_add_weighted_branch(surface, twig, twig_radii, rng, attachments, &"elder_twig", bough_index, 8, 0.29, 0.016)


static func _creek_tree(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, depth: float, root_spread: float, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	var sweep := clampf(float(trunk.get("sweep_ratio", 0.52)), 0.42, 0.60)
	# The trunk rises out of the bank, then bows into a substantial near-horizontal
	# arch. Its high terminal section keeps the crown above the creek crossing.
	var arch := PackedVector3Array([
		Vector3.ZERO,
		Vector3(width * 0.010, h * 0.19, 0.0),
		Vector3(width * 0.045, h * 0.40, depth * 0.010),
		Vector3(width * 0.125, h * 0.58, depth * 0.020),
		Vector3(width * 0.265, h * 0.71, depth * 0.025),
		Vector3(width * (sweep * 0.82), h * 0.775, depth * 0.020),
		Vector3(width * sweep, h * 0.80, 0.0),
	])
	_append_growth_trunk(surface, arch, h, radius, trunk, rng, 0.032, 0.42)
	var anchor_directions: Array[Vector3] = [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]
	_append_new_roots(surface, preset, Vector3.ZERO, radius, root_spread, width, rng, int(trunk.get("root_buttress_count", 6)), anchor_directions)

	# Staggered side boughs emerge along the sweep. Two high leaders continue the
	# arch into an elevated crown and retain the characteristic open underside.
	for lateral_index in 4:
		var t := 0.32 + 0.12 * float(lateral_index)
		var start := _point_on_path(arch, t)
		var tangent := _tangent_on_path(arch, t)
		var side_sign := -1.0 if lateral_index % 2 == 0 else 1.0
		var direction := Vector3(-tangent.x * 0.18 + 0.30, 0.0, side_sign * 0.95).normalized()
		var reach := depth * rng.randf_range(0.48, 0.54)
		var points := PackedVector3Array([
			start,
			start + tangent * reach * 0.22 + direction * reach * 0.24 + Vector3.UP * h * 0.025,
			start + tangent * reach * 0.46 + direction * reach * 0.62 + Vector3.UP * h * 0.065,
			start + tangent * reach * 0.62 + direction * reach * 0.82 + Vector3.UP * h * 0.075,
		])
		var radii := PackedFloat32Array([radius * 0.47, radius * 0.34, radius * 0.20, radius * 0.065])
		_add_weighted_branch(surface, points, radii, rng, attachments, &"creek_lateral", lateral_index / 2, 8, 0.30, 0.020)

	var fork_origin := arch[-1]
	var crown_directions: Array[Vector3] = [Vector3(1.0, 0.0, -0.16), Vector3(-0.56, 0.0, 0.83)]
	for leader_index in crown_directions.size():
		var direction := crown_directions[leader_index].normalized()
		var reach := width * rng.randf_range(0.18, 0.21)
		var points := PackedVector3Array([
			fork_origin,
			fork_origin + direction * reach * 0.28 + Vector3.UP * h * 0.035,
			fork_origin + direction * reach * 0.63 + Vector3.UP * h * 0.085,
			fork_origin + direction * reach + Vector3.UP * h * 0.12,
		])
		var radii := PackedFloat32Array([radius * 0.78, radius * 0.61, radius * 0.37, radius * 0.12])
		_add_weighted_branch(surface, points, radii, rng, attachments, &"creek_arch", leader_index, 9, 0.30, 0.023)


static func _hazel(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, depth: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	# A short, bending center gives each tier visible wood while the leaders
	# alternate around it instead of forming a straight pole and radial rings.
	var trunk_points := PackedVector3Array([
		Vector3.ZERO,
		Vector3(width * 0.015, h * 0.18, 0.0),
		Vector3(-width * 0.020, h * 0.37, depth * 0.014),
		Vector3(width * 0.035, h * 0.56, depth * 0.016),
		Vector3(width * 0.010, h * 0.73, 0.0),
	])
	_append_growth_trunk(surface, trunk_points, h, radius, trunk, rng, 0.027)
	_append_new_roots(surface, preset, Vector3.ZERO, radius, root_spread, width, rng, int(trunk.get("root_buttress_count", 6)))

	var tiers := clampi(int(preset.get("crown", {}).get("layers", 3)), 3, 3)
	var tier_starts := [0.34, 0.53, 0.72]
	var leader_sides := [-1.0, 1.0, -0.35]
	for tier in tiers:
		var start_ratio: float = tier_starts[tier]
		var tier_offsets := [Vector2(-0.055, 0.02), Vector2(0.075, -0.045), Vector2(0.012, 0.055)]
		var start := _centerline(top, start_ratio, h) + Vector3(width * tier_offsets[tier].x, 0.0, depth * tier_offsets[tier].y)
		var side: float = leader_sides[tier]
		var direction := Vector3(side, 0.0, 0.18 if tier % 2 == 0 else -0.15).normalized()
		var lift := h * (0.18 if tier < 2 else 0.20)
		var leader := PackedVector3Array([
			start,
			start + direction * width * 0.045 + Vector3.UP * lift * 0.36,
			start + direction * width * 0.105 + Vector3.UP * lift * 0.72,
			start + direction * width * 0.16 + Vector3.UP * lift,
		])
		var leader_radii := PackedFloat32Array([radius * 0.62, radius * 0.46, radius * 0.29, radius * 0.11])
		_add_weighted_branch(surface, leader, leader_radii, rng, attachments, &"hazel_leader", tier, 8, 0.30, 0.020)

		var branch_count := clampi(int(branching.get("primary_count", 3)) + 1, 4, 5)
		var reach_x_ratio: float = [0.40, 0.36, 0.31][tier]
		var reach_z_ratio: float = [0.39, 0.36, 0.32][tier]
		var rotation := (0.42 if tier == 0 else (-0.34 if tier == 1 else 0.18)) + rng.randf_range(-0.08, 0.08)
		for branch_index in branch_count:
			var angle := TAU * float(branch_index) / float(branch_count) + rotation
			var reach_x := width * reach_x_ratio * rng.randf_range(0.88, 1.0)
			var reach_z := depth * reach_z_ratio * rng.randf_range(0.88, 1.0)
			var reach_vector := Vector3(cos(angle) * reach_x, 0.0, sin(angle) * reach_z)
			var reach := reach_vector.length()
			var end := start + reach_vector + direction * width * 0.025 + Vector3.UP * reach * 0.24
			var mid := start.lerp(end, 0.52) + Vector3.UP * reach * 0.055
			var branch := PackedVector3Array([start, mid, end])
			var branch_radii := PackedFloat32Array([radius * 0.46, radius * 0.28, maxf(radius * 0.065, 0.022)])
			_add_weighted_branch(surface, branch, branch_radii, rng, attachments, &"hazel_tier", tier, 8, 0.30, 0.019)


static func _willow(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, depth: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	# The central stem reaches the crown fork, then the high arched boughs carry
	# the silhouette. Keeping the top short removes the isolated cut pole.
	var trunk_points := _trunk_points(top, 0.76, 10, h)
	_append_growth_trunk(surface, trunk_points, h, radius, trunk, rng, 0.028)
	_append_new_roots(surface, preset, Vector3.ZERO, radius, root_spread, width, rng, int(trunk.get("root_buttress_count", 7)))

	var bough_count := clampi(int(branching.get("primary_count", 6)), 6, 8)
	var start_ratio := clampf(float(branching.get("fork_height_ratio", 0.73)), 0.70, 0.76)
	var angle_offset := rng.randf_range(-0.15, 0.15)
	for bough_index in bough_count:
		var angle := TAU * float(bough_index) / float(bough_count) + angle_offset
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var start := _centerline(top, start_ratio + float(bough_index % 2) * 0.025, h)
		var end_offset := Vector3(radial.x * width * 0.45, 0.0, radial.z * depth * 0.48)
		var arch := PackedVector3Array([
			start,
			start + end_offset * 0.10 + Vector3.UP * h * 0.055,
			start + end_offset * 0.29 + Vector3.UP * h * 0.12,
			start + end_offset * 0.57 + Vector3.UP * h * 0.17,
			start + end_offset * 0.82 + Vector3.UP * h * 0.15,
			start + end_offset + Vector3.UP * h * 0.08,
		])
		var arch_radii := PackedFloat32Array([radius * 0.46, radius * 0.38, radius * 0.29, radius * 0.17, radius * 0.10, radius * 0.045])
		_add_weighted_branch(surface, arch, arch_radii, rng, attachments, &"willow_high_arch", 0, 9, 0.30, 0.022)

		# Short hanging twigs feed the leaf curtains from the high arch instead of
		# allowing foliage to start as a row of floating clumps.
		for drop_index in 3:
			var t := 0.43 + 0.22 * float(drop_index)
			var drop_start := _point_on_path(arch, t)
			var drop_length := h * rng.randf_range(0.19, 0.28)
			var lean_out := radial * width * rng.randf_range(0.018, 0.042)
			var drop := PackedVector3Array([
				drop_start,
				drop_start + lean_out * 0.44 - Vector3.UP * drop_length * 0.34,
				drop_start + lean_out - Vector3.UP * drop_length * 0.76,
			])
			var drop_radii := PackedFloat32Array([radius * 0.16, radius * 0.085, maxf(radius * 0.025, 0.012)])
			_add_weighted_branch(surface, drop, drop_radii, rng, attachments, &"willow_drop", drop_index % 2, 7, 0.30, 0.014)


static func _append_growth_trunk(surface: SurfaceTool, points: PackedVector3Array, height_m: float, radius: float, trunk: Dictionary, rng: RandomNumberGenerator, irregularity: float, top_factor: float = 0.19) -> void:
	var radii := PackedFloat32Array()
	for point in points:
		var ratio := point.y / maxf(height_m, 0.01)
		radii.append(radius * _trunk_profile(ratio, float(trunk.get("root_flare", 1.42)), float(trunk.get("taper", 0.66)), top_factor))
	_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 12, 0.30, irregularity)


static func _append_new_roots(surface: SurfaceTool, preset: Dictionary, origin: Vector3, radius: float, root_spread: float, width: float, rng: RandomNumberGenerator, root_count: int, preferred_directions: Array[Vector3] = []) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var count := clampi(int(trunk.get("root_buttress_count", root_count)), 4, 9)
	var reach := minf(root_spread * float(trunk.get("root_reach_factor", 0.72)), width * 0.25)
	var stage_scale := radius / maxf(float(dimensions.get("trunk_radius", radius)), 0.01)
	var base_y := maxf(radius * 0.78, float(dimensions.get("height", 5.0)) * stage_scale * 0.12)
	var directions: Array[Vector3] = []
	for preferred in preferred_directions:
		if directions.size() >= count:
			break
		if preferred.length_squared() > 0.001:
			directions.append(preferred.normalized())
	var angle_offset := rng.randf_range(-0.18, 0.18)
	var candidate_index := 0
	while directions.size() < count:
		var angle := TAU * float(candidate_index) / float(maxi(count, 1)) + angle_offset
		var candidate := Vector3(cos(angle), 0.0, sin(angle))
		var separated := true
		for existing in directions:
			if candidate.dot(existing) > 0.94:
				separated = false
				break
		candidate_index += 1
		if separated:
			directions.append(candidate)
		if candidate_index > count * 4:
			break
	for index in directions.size():
		var direction := directions[index]
		var side := Vector3(-direction.z, 0.0, direction.x)
		var jitter := rng.randf_range(-0.09, 0.09)
		var p0 := origin + Vector3.UP * base_y + direction * radius * 0.10
		var p1 := origin + Vector3.UP * (base_y * 0.72) + direction * radius * 0.72
		var p2 := origin + direction * reach * 0.31 + side * reach * jitter + Vector3.UP * maxf(radius * 0.56, 0.16)
		var p3 := origin + direction * reach * 0.53 + side * reach * jitter * 0.75 + Vector3.UP * maxf(radius * 0.38, 0.14)
		var p4 := origin + direction * reach * 0.74 + side * reach * jitter * 0.48 + Vector3.UP * maxf(radius * 0.30, 0.11)
		var p5 := origin + direction * reach + side * reach * jitter * 0.25 + Vector3.UP * maxf(radius * 0.24, 0.08)
		var points := PackedVector3Array([p0, p1, p2, p3, p4, p5])
		var tip_radius := maxf(radius * 0.33, 0.07)
		var radii := PackedFloat32Array([radius * 1.24, radius * 1.18, radius * 1.02, radius * 0.82, radius * 0.55, tip_radius])
		_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 10, 0.30, 0.023)
		_append_rounded_root_tip(surface, p5 - direction * tip_radius * 0.16, direction, tip_radius * 1.18)


static func _append_rounded_root_tip(surface: SurfaceTool, center: Vector3, direction: Vector3, radius: float) -> void:
	var forward := direction.normalized()
	var side := Vector3.UP.cross(forward).normalized()
	var vertical := forward.cross(side).normalized()
	var length_radius := radius * 1.05
	var width_radius := radius * 0.88
	var height_radius := radius * 0.62
	var slices := 10
	var stacks := 6
	var color := Color(0.91, 0.916, 0.902)
	var rings: Array[PackedVector3Array] = []
	var normals: Array[PackedVector3Array] = []
	for stack in stacks + 1:
		var phi := PI * float(stack) / float(stacks)
		var ring := PackedVector3Array()
		var normal_ring := PackedVector3Array()
		for slice in slices + 1:
			var theta := TAU * float(slice) / float(slices)
			var forward_weight := cos(phi)
			var side_weight := sin(phi) * cos(theta)
			var vertical_weight := sin(phi) * sin(theta)
			ring.append(center + forward * forward_weight * length_radius
				+ side * side_weight * width_radius + vertical * vertical_weight * height_radius)
			var normal := (forward * forward_weight / maxf(length_radius, 0.001)
				+ side * side_weight / maxf(width_radius, 0.001)
				+ vertical * vertical_weight / maxf(height_radius, 0.001)).normalized()
			normal_ring.append(normal)
		rings.append(ring)
		normals.append(normal_ring)
	for stack in stacks:
		for slice in slices:
			var u0 := float(slice) / float(slices)
			var u1 := float(slice + 1) / float(slices)
			var v0 := float(stack) / float(stacks)
			var v1 := float(stack + 1) / float(stacks)
			var p00 := rings[stack][slice]
			var p01 := rings[stack][slice + 1]
			var p10 := rings[stack + 1][slice]
			var p11 := rings[stack + 1][slice + 1]
			var n00 := normals[stack][slice]
			var n01 := normals[stack][slice + 1]
			var n10 := normals[stack + 1][slice]
			var n11 := normals[stack + 1][slice + 1]
			_emit_triangle(surface, p00, p01, p11, n00, n01, n11,
				Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), color, color, color)
			_emit_triangle(surface, p00, p11, p10, n00, n11, n10,
				Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), color, color, color)


static func _add_weighted_branch(surface: SurfaceTool, points: PackedVector3Array, radii: PackedFloat32Array, rng: RandomNumberGenerator, attachments: Array[Dictionary], role: StringName, tier: int, sides: int, uv_scale: float, irregularity: float) -> void:
	if points.size() < 2 or radii.size() != points.size():
		return
	_append_path(surface, points, radii, rng.randf_range(0.0, TAU), sides, uv_scale, irregularity)
	var sample_mid := _point_on_path(points, 0.66)
	attachments.append(_attachment(points[0], sample_mid, points[-1], radii[0], role, tier))


static func _birch(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	var fork_ratio := clampf(float(branching.get("fork_height_ratio", 0.34)) + rng.randf_range(-0.024, 0.024), 0.27, 0.42)
	var fork_y := h * fork_ratio
	var trunk_points := _trunk_points(top, fork_ratio, 8, h)
	var trunk_radii := _trunk_radii(radius, trunk_points, h, trunk, 1.42, 0.22)
	_append_path(surface, trunk_points, trunk_radii, rng.randf_range(0.0, TAU), 11, 0.34, 0.018)
	_append_roots(surface, preset, h, radius, root_spread, top, rng, 5, 0.18, false)

	var spread := deg_to_rad(float(branching.get("spread_degrees", 43.0)))
	var plane_rotation := rng.randf_range(-0.32, 0.32)
	var dominant_side := rng.randi_range(0, 1)
	var left := Vector3(-1.0, 0.0, 0.0).rotated(Vector3.UP, plane_rotation)
	var right := Vector3(1.0, 0.0, 0.0).rotated(Vector3.UP, plane_rotation)
	var leaders: Array[PackedVector3Array] = []
	var leader_radii: Array[PackedFloat32Array] = []
	for side_index in 2:
		var direction: Vector3 = left if side_index == 0 else right
		var top_ratio := 0.985 + rng.randf_range(-0.012, 0.012) if side_index == dominant_side else 0.80 + rng.randf_range(-0.04, 0.04)
		var vertical := maxf(0.1, h * (top_ratio - fork_ratio))
		var horizontal := vertical * tan(spread * 0.5) * float(branching.get("fork_spread_multiplier", 1.35)) * rng.randf_range(0.96, 1.04)
		var junction := _centerline(top, fork_ratio, h)
		var start := junction + direction * radius * 0.16
		var points := PackedVector3Array([
			start,
			start + direction * horizontal * 0.28 + Vector3.UP * vertical * 0.30,
			start + direction * horizontal * 0.70 + Vector3.UP * vertical * 0.68,
			start + direction * horizontal + Vector3.UP * vertical,
		])
		var radii := PackedFloat32Array([radius * 0.70, radius * 0.52, radius * 0.34, radius * 0.12])
		_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 9, 0.32, 0.014)
		leaders.append(points)
		leader_radii.append(radii)
		attachments.append(_attachment(start, points[2], points[3], radii[1], &"birch_fork", 0))
		_append_birch_laterals(surface, preset, points, radii, width, radius, rng, attachments, side_index)
	_add_birch_lenticels(surface, trunk_points, trunk_radii, h, rng, 0.0)
	for index in leaders.size():
		_add_birch_lenticels(surface, leaders[index], leader_radii[index], h, rng, float(index + 1) * 0.7)


static func _append_birch_laterals(surface: SurfaceTool, preset: Dictionary, leader: PackedVector3Array, leader_radii: PackedFloat32Array, width: float, trunk_radius: float, rng: RandomNumberGenerator, attachments: Array[Dictionary], side_index: int) -> void:
	var branching: Dictionary = preset.get("branching", {})
	var lateral_count := maxi(3, int(branching.get("lateral_count", 4)))
	var min_length := float(branching.get("min_length_ratio", 0.59))
	var max_length := float(branching.get("max_length_ratio", 0.84))
	var bias := float(branching.get("vertical_bias", 0.48))
	for i in lateral_count:
		var t := 0.34 + 0.53 * float(i) / maxf(float(lateral_count - 1), 1.0)
		var start := _point_on_path(leader, t)
		var tangent := _tangent_on_path(leader, t)
		var azimuth := TAU * float(i) / float(lateral_count) + rng.randf_range(-0.35, 0.35) + float(side_index) * 0.48
		var direction := Vector3(cos(azimuth), 0.0, sin(azimuth))
		# A small component away from the leader keeps the secondary boughs from
		# becoming a planar comb while the main V remains legible.
		direction = (direction + Vector3(tangent.x, 0.0, tangent.z) * 0.24).normalized()
		var length := width * 0.17 * rng.randf_range(min_length, max_length)
		var rise := length * clampf(bias, 0.22, 0.68)
		var end := start + direction * length + Vector3.UP * rise
		var points := PackedVector3Array([
			start,
			start.lerp(end, 0.52) + Vector3.UP * length * 0.055,
			end,
		])
		var base_radius := maxf(trunk_radius * 0.25, 0.018)
		var radii := PackedFloat32Array([base_radius, base_radius * 0.50, base_radius * 0.14])
		_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 7, 0.30, 0.012)
		attachments.append(_attachment(points[0], points[1], points[2], radii[0], &"birch_lateral", 1))


static func _oak(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	var hollow: Dictionary = trunk.get("hollow", {})
	var fork_ratio := float(branching.get("fork_height_ratio", 0.39))
	var trunk_top_ratio := 0.92
	_append_oak_trunk(surface, top, h, radius, trunk, hollow, trunk_top_ratio)
	_append_roots(surface, preset, h, radius, root_spread, top, rng, int(trunk.get("root_buttress_count", 7)), 0.20, true)
	_append_oak_cavity_rim(surface, top, h, radius, trunk, hollow)
	_append_oak_cavity_back(surface, top, h, radius, trunk, hollow)
	_append_oak_cavity_floor(surface, top, h, radius, trunk, hollow)

	# A slightly rising central leader sits behind the boughs. It keeps the crown
	# connected while the outward limbs create the open, spreading oak silhouette.
	var leader_start := _centerline(top, 0.48, h)
	var leader_end := _centerline(top, minf(0.99, trunk_top_ratio + 0.07), h)
	var leader_points := PackedVector3Array([
		leader_start,
		leader_start.lerp(leader_end, 0.36) + Vector3.UP * h * 0.035,
		leader_start.lerp(leader_end, 0.72) + Vector3.UP * h * 0.025,
		leader_end,
	])
	var leader_radii := PackedFloat32Array([radius * 0.70, radius * 0.50, radius * 0.24, radius * 0.025])
	_append_path(surface, leader_points, leader_radii, rng.randf_range(0.0, TAU), 11, 0.30, 0.025)
	attachments.append(_attachment(leader_points[0], leader_points[2], leader_points[3], leader_radii[0], &"oak_leader", 0))

	var count := clampi(int(branching.get("primary_count", 5)), 4, 7)
	var angle_offset := rng.randf_range(-0.20, 0.20)
	var spread := deg_to_rad(clampf(float(branching.get("spread_degrees", 67.0)), 20.0, 88.0))
	var min_length := float(branching.get("min_length_ratio", 0.70))
	var max_length := float(branching.get("max_length_ratio", 1.0))
	for i in count:
		var angle := TAU * float(i) / float(count) + angle_offset + rng.randf_range(-spread * 0.045, spread * 0.045)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		var side := Vector3(-direction.z, 0.0, direction.x)
		var start_ratio := fork_ratio + 0.045 * float(i % 3) + rng.randf_range(-0.015, 0.015)
		var start := _centerline(top, start_ratio, h) + direction * radius * 0.18
		var length := width * 0.43 * rng.randf_range(min_length, max_length)
		var lift := h * 0.16 + length * float(branching.get("vertical_bias", 0.08))
		var twist := rng.randf_range(-0.07, 0.07)
		var points := PackedVector3Array([
			start,
			start + direction * length * 0.25 + side * twist * length * 0.25 + Vector3.UP * lift * 0.18,
			start + direction * length * 0.56 + side * twist * length * 0.80 + Vector3.UP * lift * 0.68,
			start + direction * length * 0.84 + side * twist * length * 0.66 + Vector3.UP * lift,
			start + direction * length + side * twist * length * 0.32 + Vector3.UP * lift * 0.90,
		])
		var radii := PackedFloat32Array([radius * 0.60, radius * 0.48, radius * 0.34, radius * 0.22, radius * 0.075])
		_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 9, 0.28, 0.022)
		attachments.append(_attachment(points[0], points[3], points[4], radii[0], &"oak_bough", 0))
		_append_oak_secondary(surface, preset, points, radii, radius, rng, attachments, i)
		# Occasional forked twig extensions read as a branching crown support,
		# without multiplying the mature wood budget across every limb.
		if i % 2 == 0:
			var twig_start := points[3]
			var twig_direction := direction.rotated(Vector3.UP, rng.randf_range(-0.42, 0.42))
			var twig_length := length * rng.randf_range(0.18, 0.25)
			var twig_points := PackedVector3Array([
				twig_start,
				twig_start + twig_direction * twig_length * 0.55 + Vector3.UP * twig_length * 0.08,
				twig_start + twig_direction * twig_length + Vector3.UP * twig_length * 0.12,
			])
			var twig_radii := PackedFloat32Array([radius * 0.13, radius * 0.075, radius * 0.025])
			_append_path(surface, twig_points, twig_radii, rng.randf_range(0.0, TAU), 6, 0.25, 0.012)
			attachments.append(_attachment(twig_points[0], twig_points[1], twig_points[2], twig_radii[0], &"oak_twig", 2))


static func _append_oak_secondary(surface: SurfaceTool, preset: Dictionary, branch: PackedVector3Array, branch_radii: PackedFloat32Array, trunk_radius: float, rng: RandomNumberGenerator, attachments: Array[Dictionary], branch_index: int) -> void:
	var branching: Dictionary = preset.get("branching", {})
	var count := clampi(int(branching.get("secondary_per_bough", 2)), 1, 3)
	for i in count:
		var t := 0.46 + 0.20 * float(i)
		var start := _point_on_path(branch, t)
		var direction := (start - branch[0]).normalized()
		var tangent := _tangent_on_path(branch, t)
		var fork_direction := direction.rotated(Vector3.UP, (-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(0.28, 0.56))
		var length := (start - branch[0]).length() * rng.randf_range(0.20, 0.29)
		var end := start + fork_direction * length + Vector3.UP * length * (0.18 + float(branching.get("vertical_bias", 0.08)))
		var points := PackedVector3Array([start, start + tangent * length * 0.38 + fork_direction * length * 0.26 + Vector3.UP * length * 0.06, end])
		var base_radius := maxf(trunk_radius * 0.19, branch_radii[2] * 0.48)
		var radii := PackedFloat32Array([base_radius, base_radius * 0.52, base_radius * 0.14])
		_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 7, 0.26, 0.018)
		attachments.append(_attachment(start, points[1], end, base_radius, &"oak_secondary", 1))


static func _fir(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, width: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, attachments: Array[Dictionary]) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	var trunk_points := _trunk_points(top, 1.0, 12, h)
	var trunk_radii := _trunk_radii(radius, trunk_points, h, trunk, 1.35, 0.10)
	_append_path(surface, trunk_points, trunk_radii, rng.randf_range(0.0, TAU), 11, 0.34, 0.022)
	_append_roots(surface, preset, h, radius, root_spread, top, rng, int(trunk.get("root_buttress_count", 5)), 0.14, false)

	var tiers := clampi(int(preset.get("crown", {}).get("layers", 5)), 4, 7)
	var branches_per_tier := clampi(int(branching.get("primary_count", 6)), 4, 7)
	var first_tier_ratio := clampf(float(branching.get("fork_height_ratio", 0.22)), 0.14, 0.36)
	var angle_offset := rng.randf_range(-0.18, 0.18)
	var asymmetry := float(preset.get("crown", {}).get("asymmetry", 0.12))
	var spread := deg_to_rad(float(branching.get("spread_degrees", 37.0)))
	var min_length := float(branching.get("min_length_ratio", 0.44))
	var max_length := float(branching.get("max_length_ratio", 0.72))
	var length_midpoint := maxf((min_length + max_length) * 0.5, 0.05)
	var droop := clampf(0.14 - float(branching.get("vertical_bias", -0.20)) * 0.12, 0.08, 0.30)
	for tier in tiers:
		var t := first_tier_ratio + (0.90 - first_tier_ratio) * float(tier) / maxf(float(tiers - 1), 1.0)
		var base := _centerline(top, t, h)
		var skirt_radius := width * 0.47 * pow(maxf(0.08, 1.0 - t), 0.84)
		for i in branches_per_tier:
			var jitter := rng.randf_range(-spread * 0.18, spread * 0.18)
			var angle := TAU * float(i) / float(branches_per_tier) + angle_offset + float(tier) * 0.19 + jitter
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			var side := Vector3(-direction.z, 0.0, direction.x)
			var reach := skirt_radius * rng.randf_range(min_length, max_length) / length_midpoint * rng.randf_range(0.92 - asymmetry * 0.12, 1.04 + asymmetry * 0.18)
			var sweep := reach * rng.randf_range(0.14, 0.23)
			var points := PackedVector3Array([
				base,
				base + direction * reach * 0.28 + side * jitter * reach * 0.20 + Vector3.UP * sweep * 0.50,
				base + direction * reach * 0.66 + side * jitter * reach * 0.42 + Vector3.UP * sweep * 0.30,
				base + direction * reach + side * jitter * reach * 0.54 - Vector3.UP * reach * droop * rng.randf_range(0.86, 1.14),
			])
			var taper := 1.0 - 0.36 * t
			var branch_base_radius := radius * 0.33 * taper
			var radii := PackedFloat32Array([branch_base_radius, branch_base_radius * 0.66, branch_base_radius * 0.34, maxf(0.012, branch_base_radius * 0.08)])
			_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 7, 0.32, 0.018)
			attachments.append(_attachment(points[0], points[2], points[3], radii[0], &"fir_sweep", tier))
			if i % 2 == tier % 2:
				var twig_direction := direction.rotated(Vector3.UP, rng.randf_range(-0.34, 0.34))
				var twig_length := reach * rng.randf_range(0.16, 0.23)
				var twig_start := points[2]
				var twig_points := PackedVector3Array([
					twig_start,
					twig_start + twig_direction * twig_length * 0.56 - Vector3.UP * twig_length * 0.035,
					twig_start + twig_direction * twig_length - Vector3.UP * twig_length * 0.20,
				])
				var twig_radii := PackedFloat32Array([branch_base_radius * 0.36, branch_base_radius * 0.18, branch_base_radius * 0.035])
				_append_path(surface, twig_points, twig_radii, rng.randf_range(0.0, TAU), 6, 0.28, 0.012)
				attachments.append(_attachment(twig_points[0], twig_points[1], twig_points[2], twig_radii[0], &"fir_twig", tier))


static func _append_roots(surface: SurfaceTool, preset: Dictionary, h: float, radius: float, root_spread: float, top: Vector3, rng: RandomNumberGenerator, fallback_count: int, root_start_ratio: float, avoid_front: bool) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var count := clampi(int(trunk.get("root_buttress_count", fallback_count)), 4, 9)
	var root_reach := minf(root_spread * float(trunk.get("root_reach_factor", 0.48)), float(preset.get("dimensions_m", {}).get("crown_width", 3.0)) * 0.18)
	var angle_offset := rng.randf_range(-0.22, 0.22)
	var moss_coverage := clampf(float(trunk.get("moss_coverage", 0.0)), 0.0, 1.0)
	for i in count:
		var angle := TAU * float(i) / float(count) + angle_offset + rng.randf_range(-0.10, 0.10)
		var direction := Vector3(cos(angle), 0.0, sin(angle))
		if avoid_front and direction.z > 0.82 and absf(direction.x) < 0.60:
			continue
		var start := _centerline(top, root_start_ratio, h) + direction * radius * 0.18
		var p1 := _centerline(top, root_start_ratio * 0.58, h) + direction * radius * 0.72
		var p2 := direction * root_reach * 0.35 + Vector3.UP * maxf(0.03, h * 0.045)
		var p3 := direction * root_reach * 0.72 + Vector3.UP * maxf(0.01, h * 0.018)
		var p4 := direction * root_reach + Vector3.UP * 0.005
		var points := PackedVector3Array([start, p1, p2, p3, p4])
		var radii := PackedFloat32Array([radius * 0.68, radius * 0.56, radius * 0.42, radius * 0.24, maxf(0.025, radius * 0.075)])
		_append_path(surface, points, radii, rng.randf_range(0.0, TAU), 8, 0.30, 0.020)
		if moss_coverage > 0.0 and float(i % 3) / 2.0 <= moss_coverage:
			_append_moss_patch(surface, p3 + Vector3.UP * radius * 0.22, direction, root_reach * 0.24, root_reach * 0.11, radius * 0.035, rng.randf_range(0.0, TAU))


static func _append_oak_trunk(surface: SurfaceTool, top: Vector3, h: float, radius: float, trunk: Dictionary, hollow: Dictionary, top_ratio: float) -> void:
	var floor_y := clampf(float(hollow.get("floor_height_m", 0.08)), 0.02, h * 0.16)
	var cavity_height := clampf(radius * float(hollow.get("height_radius_ratio", 1.75)), 0.92, h * 0.22)
	var arch_ratio := clampf(float(hollow.get("arch_ratio", 0.64)), 0.52, 0.78)
	var spring_y := floor_y + cavity_height * arch_ratio
	var top_y := floor_y + cavity_height
	var half_width := radius * float(hollow.get("width_radius_ratio", 1.22)) * 0.5
	var sides := 28
	var levels := PackedFloat32Array()
	for i in 20:
		levels.append(top_ratio * float(i) / 19.0)
	levels.append(floor_y / h)
	levels.append(spring_y / h)
	levels.append(top_y / h)
	levels.sort()
	var unique_levels := PackedFloat32Array()
	for t in levels:
		if unique_levels.is_empty() or absf(unique_levels[-1] - t) > 0.0001:
			unique_levels.append(t)
	var ring_positions: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	var ring_radii := PackedFloat32Array()
	for t in unique_levels:
		var center := _centerline(top, t, h)
		var profile := _trunk_profile(t, float(trunk.get("root_flare", 1.62)), float(trunk.get("taper", 0.56)), 0.16)
		var ring_radius := radius * profile
		var positions := PackedVector3Array()
		var normals := PackedVector3Array()
		for side in sides + 1:
			var angle := TAU * float(side) / float(sides)
			var radial := Vector3(cos(angle), 0.0, sin(angle))
			var undulation := 1.0 + 0.012 * sin(angle * 5.0 + 0.3) + 0.006 * cos(angle * 3.0 - 0.4)
			positions.append(center + radial * ring_radius * undulation)
			normals.append(radial)
		ring_positions.append(positions)
		ring_normals.append(normals)
		ring_radii.append(ring_radius)
	for ring in unique_levels.size() - 1:
		var t0 := unique_levels[ring]
		var t1 := unique_levels[ring + 1]
		for side in sides:
			var u0 := float(side) / float(sides)
			var u1 := float(side + 1) / float(sides)
			var p00 := ring_positions[ring][side]
			var p01 := ring_positions[ring][side + 1]
			var p10 := ring_positions[ring + 1][side]
			var p11 := ring_positions[ring + 1][side + 1]
			var n00 := ring_normals[ring][side]
			var n01 := ring_normals[ring][side + 1]
			var n10 := ring_normals[ring + 1][side]
			var n11 := ring_normals[ring + 1][side + 1]
			var tint := 0.89 + 0.05 * sin(TAU * u0 * 3.0 + 0.4)
			var color := Color(tint, tint * 0.98, tint * 0.94)
			var uv00 := Vector2(u0, t0 * h * 0.28)
			var uv01 := Vector2(u1, t0 * h * 0.28)
			var uv10 := Vector2(u0, t1 * h * 0.28)
			var uv11 := Vector2(u1, t1 * h * 0.28)
			if not _oak_window_contains((p00 + p01 + p11) / 3.0, top, h, ring_radii[ring], floor_y, spring_y, top_y, half_width):
				_emit_triangle(surface, p00, p11, p01, n00, n11, n01, uv00, uv11, uv01, color, color, color)
			if not _oak_window_contains((p00 + p11 + p10) / 3.0, top, h, ring_radii[ring + 1], floor_y, spring_y, top_y, half_width):
				_emit_triangle(surface, p00, p10, p11, n00, n10, n11, uv00, uv10, uv11, color, color, color)
	var top_center := _centerline(top, top_ratio, h)
	var cap_point := top_center + Vector3.UP * maxf(radius * 0.14, 0.035)
	var cap_normal := Vector3.UP
	for side in sides:
		var p0 := ring_positions[-1][side]
		var p1 := ring_positions[-1][side + 1]
		var n0 := (ring_normals[-1][side] + Vector3.UP * 0.65).normalized()
		var n1 := (ring_normals[-1][side + 1] + Vector3.UP * 0.65).normalized()
		var color := Color(0.88, 0.86, 0.82)
		var u0 := float(side) / float(sides)
		var u1 := float(side + 1) / float(sides)
		var v := top_ratio * h * 0.28
		_emit_triangle(surface, p0, cap_point, p1, n0, cap_normal, n1, Vector2(u0, v), Vector2((u0 + u1) * 0.5, v + 0.03), Vector2(u1, v), color, color, color)


static func _oak_window_contains(point: Vector3, top: Vector3, h: float, radius: float, floor_y: float, spring_y: float, top_y: float, half_width: float) -> bool:
	var local_y := point.y
	if local_y < floor_y or local_y > top_y or point.z < top.z * (local_y / maxf(h, 0.01)) + radius * 0.30:
		return false
	var active_half_width := half_width
	if local_y > spring_y:
		var arch_t := clampf((local_y - spring_y) / maxf(top_y - spring_y, 0.001), 0.0, 1.0)
		active_half_width *= sqrt(maxf(0.0, 1.0 - arch_t * arch_t))
	return absf(point.x - top.x * (local_y / maxf(h, 0.01))) <= active_half_width


static func _append_oak_cavity_rim(surface: SurfaceTool, top: Vector3, h: float, radius: float, trunk: Dictionary, hollow: Dictionary) -> void:
	var floor_y := clampf(float(hollow.get("floor_height_m", 0.08)), 0.02, h * 0.16)
	var cavity_height := clampf(radius * float(hollow.get("height_radius_ratio", 1.75)), 0.92, h * 0.22)
	var arch_ratio := clampf(float(hollow.get("arch_ratio", 0.64)), 0.52, 0.78)
	var spring_y := floor_y + cavity_height * arch_ratio
	var top_y := floor_y + cavity_height
	var half_width := radius * float(hollow.get("width_radius_ratio", 1.22)) * 0.5
	var rim_offset := float(hollow.get("rim_offset_m", 0.012))
	var points := PackedVector3Array()
	var rim_steps := 7
	for i in rim_steps + 1:
		var t := float(i) / float(rim_steps)
		var y := lerpf(floor_y, spring_y, t)
		var x := -half_width
		points.append(_oak_surface_point(top, h, y, x, radius, trunk, rim_offset))
	for i in range(1, 14):
		var angle := PI - PI * float(i) / 14.0
		var x := cos(angle) * half_width
		var y := spring_y + sin(angle) * (top_y - spring_y)
		points.append(_oak_surface_point(top, h, y, x, radius, trunk, rim_offset))
	for i in range(rim_steps, -1, -1):
		var t := float(i) / float(rim_steps)
		var y := lerpf(floor_y, spring_y, t)
		points.append(_oak_surface_point(top, h, y, half_width, radius, trunk, rim_offset))
	for i in range(1, 5):
		var bottom_x := lerpf(half_width, -half_width, float(i) / 5.0)
		points.append(_oak_surface_point(top, h, floor_y, bottom_x, radius, trunk, rim_offset))
	points.append(points[0])
	var radii := PackedFloat32Array()
	for i in points.size():
		radii.append(radius * float(hollow.get("rim_radius_ratio", 0.105)) * (0.84 if i == 0 or i == points.size() - 1 else 1.0))
	_append_path(surface, points, radii, 0.45, 8, 0.29, 0.012, false)


static func _oak_surface_point(top: Vector3, h: float, y: float, x: float, radius: float, trunk: Dictionary, offset: float) -> Vector3:
	var t := y / maxf(h, 0.01)
	var center := _centerline(top, t, h)
	var local_radius := radius * _trunk_profile(t, float(trunk.get("root_flare", 1.62)), float(trunk.get("taper", 0.56)), 0.16)
	var z := sqrt(maxf(0.0, local_radius * local_radius - x * x)) + offset
	return center + Vector3(x, y - center.y, z)


static func _append_oak_cavity_back(surface: SurfaceTool, top: Vector3, h: float, radius: float, trunk: Dictionary, hollow: Dictionary) -> void:
	var floor_y := clampf(float(hollow.get("floor_height_m", 0.08)), 0.02, h * 0.16)
	var cavity_height := clampf(radius * float(hollow.get("height_radius_ratio", 1.75)), 0.92, h * 0.22)
	var arch_ratio := clampf(float(hollow.get("arch_ratio", 0.64)), 0.52, 0.78)
	var spring_y := floor_y + cavity_height * arch_ratio
	var top_y := floor_y + cavity_height
	var half_width := radius * float(hollow.get("width_radius_ratio", 1.22)) * 0.5
	var center_x := top.x * 0.14
	var depth := radius * float(hollow.get("recess_depth_ratio", 0.82))
	var rows := 12
	var columns := 12
	for row in rows:
		var v0 := float(row) / float(rows)
		var v1 := float(row + 1) / float(rows)
		var y0 := lerpf(floor_y, top_y, v0)
		var y1 := lerpf(floor_y, top_y, v1)
		var half_width0 := _oak_half_width_at(y0, half_width, spring_y, top_y)
		var half_width1 := _oak_half_width_at(y1, half_width, spring_y, top_y)
		for column in columns:
			var u0 := float(column) / float(columns)
			var u1 := float(column + 1) / float(columns)
			var x00 := center_x + lerpf(-half_width0, half_width0, u0)
			var x01 := center_x + lerpf(-half_width0, half_width0, u1)
			var x10 := center_x + lerpf(-half_width1, half_width1, u0)
			var x11 := center_x + lerpf(-half_width1, half_width1, u1)
			var p00 := _cavity_back_point(top, h, center_x, depth, half_width, x00, y0)
			var p01 := _cavity_back_point(top, h, center_x, depth, half_width, x01, y0)
			var p10 := _cavity_back_point(top, h, center_x, depth, half_width, x10, y1)
			var p11 := _cavity_back_point(top, h, center_x, depth, half_width, x11, y1)
			var color := Color(0.20, 0.16, 0.12)
			var normal := Vector3(0.0, 0.0, 1.0)
			_emit_triangle(surface, p00, p01, p11, normal, normal, normal, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), color, color, color)
			_emit_triangle(surface, p00, p11, p10, normal, normal, normal, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), color, color, color)


static func _oak_half_width_at(y: float, half_width: float, spring_y: float, top_y: float) -> float:
	if y <= spring_y:
		return half_width
	var arch_t := clampf((y - spring_y) / maxf(top_y - spring_y, 0.001), 0.0, 1.0)
	return half_width * sqrt(maxf(0.0, 1.0 - arch_t * arch_t))


static func _append_oak_cavity_floor(surface: SurfaceTool, top: Vector3, h: float, radius: float, trunk: Dictionary, hollow: Dictionary) -> void:
	var floor_y := clampf(float(hollow.get("floor_height_m", 0.08)), 0.02, h * 0.16)
	var half_width := radius * float(hollow.get("width_radius_ratio", 1.42)) * 0.5
	var columns := 12
	var depth := radius * float(hollow.get("recess_depth_ratio", 0.82))
	var color := Color(0.16, 0.12, 0.09)
	var normal := Vector3.UP
	for column in columns:
		var u0 := float(column) / float(columns)
		var u1 := float(column + 1) / float(columns)
		var x0 := lerpf(-half_width, half_width, u0)
		var x1 := lerpf(-half_width, half_width, u1)
		var front0 := _oak_surface_point(top, h, floor_y, x0, radius, trunk, 0.002)
		var front1 := _oak_surface_point(top, h, floor_y, x1, radius, trunk, 0.002)
		var back0 := _cavity_back_point(top, h, top.x * 0.14, depth, half_width, x0, floor_y)
		var back1 := _cavity_back_point(top, h, top.x * 0.14, depth, half_width, x1, floor_y)
		_emit_triangle(surface, front0, front1, back1, normal, normal, normal, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), color, color, color)
		_emit_triangle(surface, front0, back1, back0, normal, normal, normal, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), color, color, color)


static func _cavity_back_point(top: Vector3, h: float, center_x: float, depth: float, half_width: float, x: float, y: float) -> Vector3:
	var normalized_x := (x - center_x) / maxf(half_width, 0.001)
	var curve := normalized_x * normalized_x * depth * 0.22
	var z := top.z * (y / maxf(h, 0.01)) - depth + curve
	return Vector3(x, y, z)


static func _append_moss_patch(surface: SurfaceTool, center: Vector3, forward: Vector3, length: float, width: float, lift: float, phase: float) -> void:
	var side := Vector3.UP.cross(forward).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	var center_point := center + Vector3.UP * lift * 0.75
	var moss_color := Color(0.76, 1.58, 0.58)
	var segments := 8
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := center + forward * cos(a0 + phase) * length + side * sin(a0 + phase) * width
		var p1 := center + forward * cos(a1 + phase) * length + side * sin(a1 + phase) * width
		var c0 := center_point
		var p2 := p0 + Vector3.UP * lift * (0.36 + 0.18 * sin(a0 + phase))
		var p3 := p1 + Vector3.UP * lift * (0.36 + 0.18 * sin(a1 + phase))
		var n0 := (Vector3.UP + forward * cos(a0 + phase) * 0.20 + side * sin(a0 + phase) * 0.20).normalized()
		var n1 := (Vector3.UP + forward * cos(a1 + phase) * 0.20 + side * sin(a1 + phase) * 0.20).normalized()
		_emit_triangle(surface, c0, p2, p3, Vector3.UP, n0, n1, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), moss_color, moss_color, moss_color)


static func _add_birch_lenticels(surface: SurfaceTool, path: PackedVector3Array, radii: PackedFloat32Array, full_height: float, rng: RandomNumberGenerator, phase: float) -> void:
	if path.size() < 2:
		return
	var path_height := path[-1].y - path[0].y
	var mark_count := clampi(roundi(path_height / maxf(full_height * 0.075, 0.16)), 4, 18)
	var front_angles := [PI * 0.37, PI * 0.50, PI * 0.63]
	for i in mark_count:
		var t := (float(i) + 0.45 + rng.randf_range(-0.15, 0.15)) / float(mark_count)
		var center := _point_on_path(path, t)
		var tangent := _tangent_on_path(path, t)
		var axis_x := tangent.cross(Vector3.FORWARD)
		if axis_x.length_squared() < 0.01:
			axis_x = Vector3.RIGHT
		axis_x = axis_x.normalized()
		var axis_y := tangent.cross(axis_x).normalized()
		var local_radius := lerpf(radii[0], radii[-1], t)
		for angle_index in 2:
			var angle: float = front_angles[(i + angle_index + int(phase * 2.0)) % front_angles.size()]
			var radial := axis_x * cos(angle) + axis_y * sin(angle)
			if radial.dot(Vector3.FORWARD) > 0.12:
				radial = -radial
			var normal := radial.normalized()
			var center_point := center + radial * local_radius * 1.008 + Vector3.UP * rng.randf_range(-0.008, 0.008)
			var long_axis := Vector3.UP.cross(normal).normalized()
			if long_axis.length_squared() < 0.01:
				long_axis = Vector3.RIGHT
			var half_length := clampf(local_radius * rng.randf_range(0.24, 0.42), 0.028, 0.094)
			var half_height := clampf(local_radius * rng.randf_range(0.045, 0.075), 0.007, 0.020)
			var mark_color := Color(0.25, 0.24, 0.22) if i % 3 == 0 else Color(0.40, 0.39, 0.36)
			_append_lenticel(surface, center_point, long_axis, normal, half_length, half_height, mark_color)


static func _append_lenticel(surface: SurfaceTool, center: Vector3, long_axis: Vector3, normal: Vector3, half_length: float, half_height: float, color: Color) -> void:
	var segments := 8
	var raised_center := center + normal * 0.004
	for i in segments:
		var a0 := TAU * float(i) / float(segments)
		var a1 := TAU * float(i + 1) / float(segments)
		var p0 := center + long_axis * cos(a0) * half_length + Vector3.UP * sin(a0) * half_height + normal * 0.002
		var p1 := center + long_axis * cos(a1) * half_length + Vector3.UP * sin(a1) * half_height + normal * 0.002
		var n0 := (normal + long_axis * cos(a0) * 0.20 + Vector3.UP * sin(a0) * 0.22).normalized()
		var n1 := (normal + long_axis * cos(a1) * 0.20 + Vector3.UP * sin(a1) * 0.22).normalized()
		_emit_triangle(surface, raised_center, p0, p1, normal, n0, n1, Vector2(0.5, 0.5), Vector2(0.5 + cos(a0) * 0.5, 0.5 + sin(a0) * 0.5), Vector2(0.5 + cos(a1) * 0.5, 0.5 + sin(a1) * 0.5), color, color, color)


static func _trunk_points(top: Vector3, top_ratio: float, segments: int, h: float) -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in segments + 1:
		var t := top_ratio * float(i) / float(segments)
		points.append(_centerline(top, t, h))
	return points


static func _trunk_radii(radius: float, points: PackedVector3Array, h: float, trunk: Dictionary, root_flare: float, top_factor: float) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	for point in points:
		var t := point.y / maxf(h, 0.01)
		values.append(radius * _trunk_profile(t, float(trunk.get("root_flare", root_flare)), float(trunk.get("taper", 0.68)), top_factor))
	return values


static func _trunk_profile(t: float, root_flare: float, taper: float, top_factor: float) -> float:
	var shaped := pow(clampf(t, 0.0, 1.0), 0.80)
	var top_radius := maxf(top_factor, 0.18 + taper * 0.12)
	return lerpf(root_flare, top_radius, shaped)


static func _centerline(top: Vector3, t: float, h: float) -> Vector3:
	var clamped_t := clampf(t, 0.0, 1.0)
	var curve_amount := top.z if absf(top.z) > 0.0001 else h * 0.006
	var curve := sin(PI * clamped_t) * curve_amount
	return Vector3(top.x * clamped_t, h * clamped_t, curve)


static func _append_path(surface: SurfaceTool, points: PackedVector3Array, radii: PackedFloat32Array, phase: float, sides: int, uv_scale: float, irregularity: float, close_end: bool = true) -> void:
	if points.size() < 2 or radii.size() != points.size():
		return
	var path_points := points.duplicate()
	var path_radii := radii.duplicate()
	if close_end:
		var end_tangent := (points[-1] - points[-2]).normalized()
		path_points.append(points[-1] + end_tangent * maxf(radii[-1] * 0.9, 0.004))
		path_radii.append(0.001)
	var ring_positions: Array[PackedVector3Array] = []
	var ring_normals: Array[PackedVector3Array] = []
	var distances := PackedFloat32Array([0.0])
	var axis_x_previous := Vector3.ZERO
	var distance := 0.0
	var closed_loop := not close_end and points[0].distance_to(points[-1]) < 0.001
	for ring in path_points.size():
		var before: Vector3 = path_points[maxi(0, ring - 1)]
		var after: Vector3 = path_points[mini(path_points.size() - 1, ring + 1)]
		var tangent := (after - before).normalized()
		if tangent.length_squared() < 0.01:
			# Keep one frame per authored point so adjacent strips remain aligned.
			# Duplicate control points can occur at joined roots/rims; search the
			# nearest non-zero segment before using a stable world-up fallback.
			for offset in range(1, path_points.size()):
				var previous_index := maxi(0, ring - offset)
				var next_index := mini(path_points.size() - 1, ring + offset)
				var candidate := (path_points[next_index] - path_points[previous_index]).normalized()
				if candidate.length_squared() > 0.01:
					tangent = candidate
					break
			if tangent.length_squared() < 0.01:
				tangent = Vector3.UP
		var reference := Vector3.FORWARD if absf(tangent.dot(Vector3.FORWARD)) < 0.94 else Vector3.RIGHT
		var axis_x := tangent.cross(reference).normalized()
		if axis_x_previous.length_squared() > 0.01:
			var transported := axis_x_previous - tangent * axis_x_previous.dot(tangent)
			if transported.length_squared() > 0.001:
				axis_x = transported.normalized()
		var axis_y := tangent.cross(axis_x).normalized()
		axis_x_previous = axis_x
		var current_positions := PackedVector3Array()
		var current_normals := PackedVector3Array()
		for side in sides + 1:
			var angle := TAU * float(side) / float(sides)
			var radial := (axis_x * cos(angle) + axis_y * sin(angle)).normalized()
			var bark_ridge := 1.0 + sin(angle * 5.0 + phase) * irregularity + cos(angle * 3.0 - phase * 0.7) * irregularity * 0.45
			var longitudinal := 1.0 + sin(distance * 1.1 + phase) * irregularity * 0.30
			current_positions.append(path_points[ring] + radial * path_radii[ring] * bark_ridge * longitudinal)
			current_normals.append(radial)
		if closed_loop and ring == path_points.size() - 1:
			current_positions = ring_positions[0].duplicate()
			current_normals = ring_normals[0].duplicate()
		ring_positions.append(current_positions)
		ring_normals.append(current_normals)
		if ring > 0:
			distance += path_points[ring].distance_to(path_points[ring - 1])
			distances.append(distance)
	for ring in path_points.size() - 1:
		if ring >= ring_positions.size() - 1:
			break
		var segment_length := maxf(path_points[ring].distance_to(path_points[ring + 1]), 0.001)
		for side in sides:
			var u0 := float(side) / float(sides)
			var u1 := float(side + 1) / float(sides)
			var v0 := distances[ring] * uv_scale
			var v1 := (distances[ring] + segment_length) * uv_scale
			var color0 := 0.91 + 0.035 * sin(float(side) * 1.7 + phase)
			var tint := Color(color0, color0 * 1.006, color0 * 0.992)
			var p00 := ring_positions[ring][side]
			var p01 := ring_positions[ring][side + 1]
			var p10 := ring_positions[ring + 1][side]
			var p11 := ring_positions[ring + 1][side + 1]
			var n00 := ring_normals[ring][side]
			var n01 := ring_normals[ring][side + 1]
			var n10 := ring_normals[ring + 1][side]
			var n11 := ring_normals[ring + 1][side + 1]
			_emit_triangle(surface, p00, p01, p11, n00, n01, n11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), tint, tint, tint)
			_emit_triangle(surface, p00, p11, p10, n00, n11, n10, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1), tint, tint, tint)


static func _emit_triangle(surface: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, uv0: Vector2, uv1: Vector2, uv2: Vector2, c0: Color, c1: Color, c2: Color) -> void:
	_emit_vertex(surface, p0, n0, uv0, c0)
	_emit_vertex(surface, p1, n1, uv1, c1)
	_emit_vertex(surface, p2, n2, uv2, c2)


static func _emit_vertex(surface: SurfaceTool, point: Vector3, normal: Vector3, uv: Vector2, color: Color) -> void:
	surface.set_normal(normal.normalized())
	surface.set_uv(uv)
	surface.set_color(color)
	surface.add_vertex(point)


static func _attachment(start: Vector3, end: Vector3, tip: Vector3, radius: float, role: StringName, tier: int) -> Dictionary:
	return {"start": start, "end": end, "tip": tip, "radius_m": radius, "role": role, "tier": tier}


static func _point_on_path(points: PackedVector3Array, t: float) -> Vector3:
	if points.is_empty():
		return Vector3.ZERO
	if points.size() == 1:
		return points[0]
	var scaled := clampf(t, 0.0, 1.0) * float(points.size() - 1)
	var index := mini(points.size() - 2, int(floor(scaled)))
	return points[index].lerp(points[index + 1], scaled - float(index))


static func _tangent_on_path(points: PackedVector3Array, t: float) -> Vector3:
	if points.size() < 2:
		return Vector3.UP
	var scaled := clampf(t, 0.0, 1.0) * float(points.size() - 1)
	var index := mini(points.size() - 2, int(floor(scaled)))
	return (points[index + 1] - points[index]).normalized()


static func _stable_seed(species: String, seed_value: int) -> int:
	var value := seed_value ^ 2166136261
	for byte in species.to_ascii_buffer():
		value = int((value ^ int(byte)) * 16777619) & 0x7fffffff
	return maxi(value, 1)
