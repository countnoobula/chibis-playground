extends RefCounted

## Focused current, seam, swimming, and walkout checks for First Steps Valley.
## Movement is driven through ChibiInput's touch-stick methods. Explicit spawns
## keep the flow and steering measurements repeatable without a full trail run.

const FIRST_STEPS_SCENE := "res://levels/first_steps/first_steps_valley.tscn"
const ROOFTOP_GYM_SCENE := "res://levels/rooftop_gym/rooftop_parkour_gym.tscn"
const WATER_QUERY_METHODS: Array[StringName] = [
	&"get_surface_height_at",
	&"get_volume_ceiling_height_at",
	&"get_max_depth_at",
	&"get_current_at",
]
const START_SWIM_DEPTH := 0.78


func run(tree: SceneTree, check: Callable) -> void:
	Engine.physics_ticks_per_second = 60
	await _test_first_steps_river(tree, check)
	await _test_rooftop_flat_water_defaults(tree, check)


func _test_first_steps_river(tree: SceneTree, check: Callable) -> void:
	var packed := load(FIRST_STEPS_SCENE) as PackedScene
	if packed == null:
		check.call(false, "First Steps river regression loads the valley scene")
		return
	var level := packed.instantiate() as Node3D
	tree.root.add_child(level)
	await _ticks(tree, 8)

	var player := level.get_node_or_null("ChibiRunner") as ParkourController
	var water := level.get_node_or_null("CreekWater") as WaterBody3D
	var placement := level.get_node_or_null("SoutheastRiverPreview") as RiverPlacement3D
	if player == null or water == null or placement == null:
		check.call(false, "First Steps river scene exposes ChibiRunner, CreekWater, and SoutheastRiverPreview")
		level.queue_free()
		await tree.process_frame
		return

	player.chibi_input.set_touch_mode(true)
	player.chibi_input.clear_touch_input()
	var query_methods_available := true
	for method_name in WATER_QUERY_METHODS:
		query_methods_available = query_methods_available and water.has_method(method_name)
	check.call(query_methods_available,
		"CreekWater exposes point-based surface, ceiling, depth, and current queries")
	if not query_methods_available:
		player.chibi_input.clear_touch_input()
		level.queue_free()
		await tree.process_frame
		return

	var sections := placement.get_sections()
	var section_points := placement.get_section_points()
	var has_authored_reach := sections.size() == 6 and section_points.size() == 6
	if has_authored_reach:
		has_authored_reach = section_points[0].distance_to(Vector3(4.4, 1.1, -22.35)) < 0.02 \
			and section_points[5].distance_to(Vector3(16.5, 0.69, -29.05)) < 0.02
	check.call(has_authored_reach,
		"The runtime water uses the six authored sections from CreekJoin to DownstreamExit")
	if not has_authored_reach:
		player.chibi_input.clear_touch_input()
		level.queue_free()
		await tree.process_frame
		return

	var same_water_body := water.is_in_group(WaterBody3D.WATER_GROUP)
	for index in section_points.size():
		var section_position: Vector3 = section_points[index]
		var sample := Vector3(section_position.x, _surface_height(water, section_position), section_position.z)
		var found := WaterBody3D.find_at(player, sample - Vector3.UP * 0.55)
		same_water_body = same_water_body and found == water
	check.call(same_water_body,
		"Creek and every authored river section resolve through the same CreekWater volume")

	var surface_values: Array[float] = []
	for point in section_points:
		surface_values.append(_surface_height(water, point))
	var downhill_surface := surface_values.size() == section_points.size()
	for index in range(1, surface_values.size()):
		downhill_surface = downhill_surface and surface_values[index] <= surface_values[index - 1] + 0.015
	var total_drop: float = surface_values.front() - surface_values.back() if not surface_values.is_empty() else 0.0
	check.call(downhill_surface and total_drop > 0.25,
		"The waterline follows the authored downhill reach (%.2f m total drop)" % total_drop)

	var join := section_points[0]
	var join_tangent_2d := Vector2(section_points[1].x - join.x, section_points[1].z - join.z).normalized()
	var join_tangent := Vector3(join_tangent_2d.x, 0.0, join_tangent_2d.y)
	var creek_side := join - join_tangent * 0.25
	var river_side := join + join_tangent * 0.25
	var join_surface_error := absf(_surface_height(water, creek_side) - _surface_height(water, river_side))
	var join_is_queryable := WaterBody3D.find_at(player,
		Vector3(creek_side.x, _surface_height(water, creek_side) - 0.55, creek_side.z)) == water \
			and WaterBody3D.find_at(player,
				Vector3(river_side.x, _surface_height(water, river_side) - 0.55, river_side.z)) == water
	check.call(join_is_queryable and join_surface_error < 0.10,
		"The old creek and river surface hand off continuously at the authored join (%.3f m seam)" % join_surface_error)

	var flow_sample := section_points[2]
	var flow_current := _current_at(water, flow_sample)
	var flow_tangent_2d := Vector2(section_points[3].x - section_points[2].x,
		section_points[3].z - section_points[2].z).normalized()
	var flow_tangent := Vector3(flow_tangent_2d.x, 0.0, flow_tangent_2d.y)
	var current_alignment := Vector2(flow_current.x, flow_current.z).normalized().dot(flow_tangent_2d)
	check.call(flow_current.is_finite() and flow_current.length() > 0.2 and current_alignment > 0.75,
		"The river current points downstream along the authored channel (speed %.2f m/s, alignment %.2f)"
		% [flow_current.length(), current_alignment])
	check.call(_max_depth(water, flow_sample) >= 1.0,
		"The main river reach has enough queried depth to enter the swim state (%.2f m)"
		% _max_depth(water, flow_sample))
	await _exercise_river_camera_state(tree, level, player, water,
		section_points[2], section_points[5], check)

	# Cross the seam under normal swim movement while checking that neither the
	# state nor the selected body flickers on the overlap.
	var seam_start := Vector3(2.8, 0.0, -22.88)
	var seam_target := Vector3(8.4, 0.0, -23.8)
	var seam_spawn := _spawn_at_safe_depth(level, water, seam_start, START_SWIM_DEPTH)
	var seam_current_before_swim := _current_at(water, seam_start)
	var seam_entered := await _spawn_swimmer(tree, player, water, seam_spawn)
	var seam_start_xz := Vector2(player.global_position.x, player.global_position.z)
	var seam_stable := seam_entered and seam_current_before_swim.length() < 0.08
	if seam_entered:
		for _tick in 160:
			var target_delta := Vector2(seam_target.x - player.global_position.x,
				seam_target.z - player.global_position.z)
			if target_delta.length() > 0.25:
				player.chibi_input.set_touch_move(_stick_for_world_direction(player,
					Vector3(target_delta.x, 0.0, target_delta.y)))
			else:
				player.chibi_input.set_touch_move(Vector2.ZERO)
			await _ticks(tree, 1)
			seam_stable = seam_stable and player.current_state == "PoolSwim" and player.get_active_water() == water
	player.chibi_input.set_touch_move(Vector2.ZERO)
	var seam_travel := Vector2(player.global_position.x, player.global_position.z).distance_to(seam_start_xz)
	var seam_current_after_swim := _current_at(water, player.global_position)
	check.call(seam_stable and seam_travel > 2.5 and seam_current_after_swim.length() > 0.15,
		"One uninterrupted stick swim carries Chibi from still creek water across the join into the current (%.2f m, %.2f to %.2f m/s)"
		% [seam_travel, seam_current_before_swim.length(), seam_current_after_swim.length()])

	# Idle drift must come from the spatial current query, not from carried input.
	var drift_start := section_points[2]
	var drift_spawn := _spawn_at_depth(water, drift_start, START_SWIM_DEPTH)
	var drift_entered := await _spawn_swimmer(tree, player, water, drift_spawn)
	var drift_origin := player.global_position
	player.chibi_input.set_touch_move(Vector2.ZERO)
	if drift_entered:
		await _ticks(tree, 120)
	var drift := Vector2(player.global_position.x - drift_origin.x,
		player.global_position.z - drift_origin.z)
	var drift_downstream := drift.dot(flow_tangent_2d)
	var drift_lateral := absf(drift.dot(Vector2(-flow_tangent_2d.y, flow_tangent_2d.x)))
	check.call(drift_entered and player.current_state == "PoolSwim" and player.get_active_water() == water
		and drift_downstream > 0.20 and drift_downstream > drift_lateral * 0.5,
		"A neutral swimmer drifts down the river without input (%.2f m downstream, %.2f m across)"
		% [drift_downstream, drift_lateral])

	# Aim opposite the measured tangent so this check remains valid if the river
	# path is adjusted later without changing its direction.
	var upstream := -flow_tangent
	var upstream_spawn := _spawn_at_depth(water, section_points[2], START_SWIM_DEPTH)
	var upstream_entered := await _spawn_swimmer(tree, player, water, upstream_spawn)
	var upstream_origin := player.global_position
	if upstream_entered:
		for _tick in 120:
			player.chibi_input.set_touch_move(_stick_for_world_direction(player, upstream))
			await _ticks(tree, 1)
	var upstream_delta := Vector2(player.global_position.x - upstream_origin.x,
		player.global_position.z - upstream_origin.z)
	var upstream_progress := upstream_delta.dot(flow_tangent_2d)
	check.call(upstream_entered and player.current_state == "PoolSwim" and player.get_active_water() == water
		and upstream_progress < -0.30,
		"Touch-stick swimming makes upstream progress against the current (%.2f m)" % upstream_progress)

	# Dive and rise in the sloping reach, measuring against the local surface.
	var vertical_spawn := _spawn_at_depth(water, section_points[2], START_SWIM_DEPTH)
	var vertical_entered := await _spawn_swimmer(tree, player, water, vertical_spawn)
	if vertical_entered:
		player.chibi_input.set_touch_jump(true)
		await _ticks(tree, 35)
		player.chibi_input.set_touch_jump(false)
		await _ticks(tree, 5)
	var center_before_dive := player.get_capsule_center().y
	var dive_depth := 0.0
	var still_in_river_after_dive := false
	if vertical_entered:
		player.chibi_input.set_touch_slide(true)
		await _ticks(tree, 30)
		player.chibi_input.set_touch_slide(false)
		await _ticks(tree, 3)
		dive_depth = center_before_dive - player.get_capsule_center().y
		still_in_river_after_dive = player.current_state == "PoolSwim" and player.get_active_water() == water
		player.chibi_input.set_touch_jump(true)
		await _ticks(tree, 90)
		player.chibi_input.set_touch_jump(false)
		await _ticks(tree, 5)
	var center_after_rise := player.get_capsule_center().y
	var surface_under_player := _surface_height(water, player.global_position)
	var surface_blend := 0.0
	if player.anim_ctrl.anim_tree != null:
		surface_blend = float(player.anim_ctrl.anim_tree.get("parameters/Swim/SurfaceBlend/blend_amount"))
	check.call(still_in_river_after_dive and dive_depth > 0.30,
		"The dive control submerges Chibi in the sloping reach (%.2f m)" % dive_depth)
	check.call(player.current_state == "PoolSwim" and player.get_active_water() == water
		and absf(center_after_rise - surface_under_player) < 0.30 and surface_blend > 0.45,
		"The rise control returns Chibi to the local river surface (center %.2f, surface %.2f, blend %.2f)"
		% [center_after_rise, surface_under_player, surface_blend])

	# A cross-stream input should carry the swimmer to a real bank, then return
	# normal locomotion with its full dry speed cap.
	var bank_index := mini(3, placement.get_sections().size() - 1)
	var bank_center := section_points[bank_index]
	var banks := placement.get_bank_positions(bank_index)
	var can_measure_bank := banks.size() == 2
	var exited_bank := false
	var exit_side := "none"
	if can_measure_bank:
		for side_index in 2:
			var lateral_bank: Vector3 = banks[side_index]
			var cross_direction := Vector3(lateral_bank.x - bank_center.x, 0.0,
				lateral_bank.z - bank_center.z).normalized()
			var bank_spawn := _spawn_at_depth(water, bank_center, START_SWIM_DEPTH)
			var bank_swimmer_ready := await _spawn_swimmer(tree, player, water, bank_spawn)
			if bank_swimmer_ready:
				for _tick in 240:
					player.chibi_input.set_touch_move(_stick_for_world_direction(player, cross_direction))
					await _ticks(tree, 1)
					if player.current_state == "Locomotion" and player.get_active_water() == null:
						exited_bank = true
						exit_side = "left" if side_index == 0 else "right"
						break
			player.chibi_input.set_touch_move(Vector2.ZERO)
			if exited_bank:
				break
	player.chibi_input.set_touch_move(Vector2.ZERO)
	await _ticks(tree, 24)
	check.call(can_measure_bank and exited_bank and player.current_state == "Locomotion"
		and player.get_active_water() == null and player.external_walk_speed_cap >= player.config.base_run_speed - 0.01
		and player.is_on_floor(),
		"Cross-stream stick input exits onto the %s bank and restores dry grounded movement" % exit_side)

	player.chibi_input.clear_touch_input()
	level.queue_free()
	await _ticks(tree, 2)


func _test_rooftop_flat_water_defaults(tree: SceneTree, check: Callable) -> void:
	var packed := load(ROOFTOP_GYM_SCENE) as PackedScene
	if packed == null:
		check.call(false, "Rooftop water regression loads the gym scene")
		return
	var level := packed.instantiate() as Node3D
	tree.root.add_child(level)
	await _ticks(tree, 8)
	var pool := level.get_node_or_null("Zone5_SlopedSwimPool") as ChibiPool
	var player := level.get_node_or_null("ChibiRunner") as ParkourController
	if pool == null or pool.water_body == null or player == null:
		check.call(false, "Rooftop Gym exposes its ChibiPool water and runner")
		level.queue_free()
		await tree.process_frame
		return

	var water := pool.water_body
	var local_samples: Array[Vector3] = [Vector3(14.8, 0.0, 0.0), Vector3(16.2, 0.0, 0.0)]
	var flat_defaults := true
	for local_sample in local_samples:
		var sample := water.to_global(local_sample)
		var surface := _surface_height(water, sample)
		var ceiling := float(water.call("get_volume_ceiling_height_at", sample))
		var depth := _max_depth(water, sample)
		var current := _current_at(water, sample)
		flat_defaults = flat_defaults and absf(surface - water.get_surface_height()) < 0.01 \
			and absf(ceiling - surface) < 0.01 and absf(depth - water.max_depth) < 0.01 \
			and current.length() < 0.001
	check.call(flat_defaults,
		"Rooftop pool spatial queries preserve the flat surface, fixed depth, open ceiling, and zero current")

	var start := water.to_global(Vector3(15.0, -1.55, 0.0))
	player.chibi_input.set_touch_mode(true)
	player.chibi_input.clear_touch_input()
	player.camera_ctrl.yaw = 0.0
	var rooftop_swimmer_ready := await _spawn_swimmer(tree, player, water, start)
	var found_pool := WaterBody3D.find_at(player,
		Vector3(player.global_position.x, _surface_height(water, player.global_position) - 0.55,
			player.global_position.z)) == water
	var idle_start := player.global_position
	if rooftop_swimmer_ready:
		await _ticks(tree, 60)
	var idle_drift := Vector2(player.global_position.x - idle_start.x,
		player.global_position.z - idle_start.z).length()
	check.call(rooftop_swimmer_ready and found_pool and player.current_state == "PoolSwim" and player.get_active_water() == water
		and idle_drift < 0.10,
		"Rooftop swimmers still enter the correct pool and stay still without a current (%.2f m)" % idle_drift)

	var swim_start := player.global_position
	if rooftop_swimmer_ready:
		for _tick in 45:
			player.chibi_input.set_touch_move(_stick_for_world_direction(player, Vector3(0.0, 0.0, -1.0)))
			await _ticks(tree, 1)
	player.chibi_input.set_touch_move(Vector2.ZERO)
	var controlled_distance := Vector2(player.global_position.x - swim_start.x,
		player.global_position.z - swim_start.z).length()
	check.call(controlled_distance > 0.45 and player.current_state == "PoolSwim"
		and player.get_active_water() == water,
		"Rooftop flat-water swimming remains responsive to the existing stick input (%.2f m)" % controlled_distance)

	player.chibi_input.clear_touch_input()
	level.queue_free()
	await _ticks(tree, 2)


func _spawn_swimmer(tree: SceneTree, player: ParkourController, water: WaterBody3D,
		spawn_position: Vector3) -> bool:
	player.chibi_input.clear_touch_input()
	player.reset_for_respawn(spawn_position)
	player.camera_ctrl.yaw = 0.0
	await _ticks(tree, 10)
	return player.current_state == "PoolSwim" and player.get_active_water() == water


func _exercise_river_camera_state(tree: SceneTree, level: Node3D, player: ParkourController,
		water: WaterBody3D, upstream: Vector3, downstream: Vector3, check: Callable) -> void:
	var probe := Camera3D.new()
	probe.name = "RiverCameraWaterProbe"
	level.add_child(probe)
	var gameplay_camera := player.camera_ctrl.active_camera as Camera3D
	probe.make_current()
	player.camera_ctrl.active_camera = probe
	var shared_y := (_surface_height(water, upstream) + _surface_height(water, downstream)) * 0.5
	probe.global_position = Vector3(upstream.x, shared_y, upstream.z)
	probe.reset_physics_interpolation()
	await _ticks(tree, 30)
	var upstream_water := player.camera_ctrl.get_camera_water()
	var upstream_weight := float(player.camera_ctrl.get("_camera_water_weight"))

	probe.global_position = Vector3(downstream.x, shared_y, downstream.z)
	probe.reset_physics_interpolation()
	await _ticks(tree, 30)
	var downstream_water := player.camera_ctrl.get_camera_water()
	var downstream_weight := float(player.camera_ctrl.get("_camera_water_weight"))
	var follows_sloping_surface := upstream_water == water and downstream_water == water \
		and upstream_weight > 0.50 and downstream_weight < 0.35 \
		and upstream_weight > downstream_weight + 0.20
	check.call(follows_sloping_surface,
		"The active camera changes from underwater to mostly dry at the lower downstream surface at the same Y (%.2f; %.2f to %.2f blend)"
		% [shared_y, upstream_weight, downstream_weight])

	if is_instance_valid(gameplay_camera) and gameplay_camera.is_inside_tree():
		player.camera_ctrl.active_camera = gameplay_camera
		gameplay_camera.make_current()
	probe.queue_free()
	await _ticks(tree, 3)


func _spawn_at_depth(water: WaterBody3D, point: Vector3, depth: float) -> Vector3:
	return Vector3(point.x, _surface_height(water, point) - depth, point.z)


func _spawn_at_safe_depth(level: Node3D, water: WaterBody3D, point: Vector3, depth: float) -> Vector3:
	var spawn := _spawn_at_depth(water, point, depth)
	var terrain := level.get_node_or_null("CreekTerrain") as Node3D
	var terrain_data: Object = terrain.get("data") if terrain != null else null
	if terrain_data != null and terrain_data.has_method("get_surface_height"):
		var terrain_height := float(terrain_data.call("get_surface_height", point))
		if not is_nan(terrain_height) and not is_inf(terrain_height) and absf(terrain_height) < 1.0e20:
			spawn.y = maxf(spawn.y, terrain_height + 0.08)
	return spawn


func _surface_height(water: WaterBody3D, point: Vector3) -> float:
	return float(water.call("get_surface_height_at", point))


func _max_depth(water: WaterBody3D, point: Vector3) -> float:
	return float(water.call("get_max_depth_at", point))


func _current_at(water: WaterBody3D, point: Vector3) -> Vector3:
	var current: Vector3 = water.call("get_current_at", point)
	return current


func _stick_for_world_direction(player: ParkourController, direction: Vector3) -> Vector2:
	var wish := Vector3(direction.x, 0.0, direction.z).normalized()
	var camera_forward: Vector3 = player.camera_ctrl.get_forward_xz()
	var camera_right: Vector3 = player.camera_ctrl.get_right_xz()
	return Vector2(wish.dot(camera_right), -wish.dot(camera_forward)).limit_length(1.0)


func _ticks(tree: SceneTree, count: int) -> void:
	for _i in count:
		await tree.physics_frame
		await tree.process_frame
