extends "res://tests/test_first_steps_planting.gd"

# Target and standing coordinates in two rows on either side of the protected trail.
const PLANTING_SITES := [
	[Vector2(27.5, 10.0), Vector2(30.75, 10.0)],
	[Vector2(32.0, 10.0), Vector2(35.25, 10.0)],
	[Vector2(36.5, 10.0), Vector2(39.75, 10.0)],
	[Vector2(41.0, 10.0), Vector2(37.75, 10.0)],
	[Vector2(28.0, 20.0), Vector2(28.0, 16.75)],
	[Vector2(32.0, 20.0), Vector2(32.0, 16.75)],
	[Vector2(38.0, 20.0), Vector2(38.0, 23.25)],
	[Vector2(42.0, 20.0), Vector2(42.0, 23.25)],
]
const ROSTER_SEEDS: Array[StringName] = [
	&"seed.birch", &"seed.oak", &"seed.fir", &"seed.rowan", &"seed.elder",
	&"seed.creek_tree", &"seed.hazel", &"seed.willow",
]
const ROSTER_TREES: Array[StringName] = [
	&"tree.forked_birch", &"tree.hollow_oak", &"tree.woodland_fir", &"tree.berry_rowan",
	&"tree.broad_elder", &"tree.leaning_creek_tree", &"tree.tiered_hazel", &"tree.weeping_willow",
]
const BENCH_UNLOCK := &"colony.trail_bench"

var _shower_counts: Dictionary[StringName, int] = {}


func _run() -> void:
	_test_save = "user://worlds/test-planting-roster-%d.save" % OS.get_process_id()
	ProjectSettings.set_setting("chibi/lan/port", 31000 + OS.get_process_id() % 20000)
	ProjectSettings.set_setting("chibi/colony/save_path_override", _test_save)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--plant-capture="):
			_capture_dir = argument.trim_prefix("--plant-capture=")
		elif argument == "--mobile-menu":
			_input_layout = &"touch"
		elif argument == "--gamepad-plant":
			_input_layout = &"gamepad"

	var level := await _open_valley()
	var session := _colony_session(level)
	if not _check(session != null, "the full tree roster enters through Title and Atlas"):
		_finish()
		return
	var world := session.world
	world.set_process(false)
	var runner := level.get_node("ChibiRunner") as ParkourController
	if not _check(await level.ensure_streamed_cell_ready(CLEARING_CELL), "the planting area is ready"):
		_finish()
		return
	var starting_xp := _xp(world)
	var records: Array[Dictionary] = []
	if not _check(PLANTING_SITES.size() == ROSTER_SEEDS.size(), "the Valley route covers every seed"):
		_finish()
		return
	for index in ROSTER_SEEDS.size():
		var seed_id := ROSTER_SEEDS[index]
		var tree_id := ROSTER_TREES[index]
		var expected_supply := 3 if seed_id == SEED else 1
		var definition := runner.inventory.get_definition(seed_id)
		if not _check(definition != null and runner.inventory.get_quantity(seed_id) == expected_supply,
				"Gear starts with the correct supply of %s" % seed_id):
			break
		if not await _select_gear_seed(runner, seed_id):
			break
		if index == 0:
			await _capture("all-eight-seeds-in-gear.png")
		runner.touch_hud.set_menu_open(false)
		await process_frame
		var site: Array = PLANTING_SITES[index]
		var target: Vector2 = site[0]
		var standing: Vector2 = site[1]
		await _aim_at_site(level, runner, target, standing)
		var preview := session.get_node("ColonyPlacementPreview") as ColonyPlacementPreview
		var candidate: Dictionary = preview.get("_last_preview")
		var resolved: Vector3 = candidate.get("position", Vector3.INF)
		if not _check(bool(candidate.get("ok", false)) and Vector2(resolved.x, resolved.z).is_equal_approx(target),
				"%s has a valid in-game preview at %s (%s at %s)" % [
					tree_id, str(target), candidate.get("reason", &"valid"), str(resolved)]):
			break
		if not _check(_shows_sapling_ghost(preview, definition.get_placeable_definition()),
				"%s previews its own sapling shape" % tree_id):
			break
		_placement_action(level, true)
		await _ticks(6)
		var record := _find_placement(world, tree_id)
		var planted_transform: Transform3D = record.get("transform", Transform3D.IDENTITY)
		var planted_position := planted_transform.origin
		if not _check(not record.is_empty()
				and Vector2(planted_position.x, planted_position.z).is_equal_approx(target)
				and runner.inventory.get_quantity(seed_id) == expected_supply - 1
				and _xp(world) == starting_xp + (index + 1) * 6,
				"%s plants through the normal action, spends one seed, and awards 6 XP" % tree_id):
			break
		records.append(record)
		var view := session.get_placement_view(StringName(record.object_id))
		if not _check(view != null and _stage(session, StringName(record.object_id)) == "sapling",
				"%s has a live rooted sapling view" % tree_id):
			break
		view.maturity_sparkle_started.connect(_count_shower.bind(StringName(record.object_id)))
		if index == 3:
			var unlocks: Array = world.progression_snapshot(LOCAL_PLAYER).unlocked_ids
			_check(_xp(world) == starting_xp + 24 and unlocks.has(BENCH_UNLOCK),
				"four plantings earn 24 XP and unlock the Trail Bench")
	if not _check(records.size() == 8, "one each of the eight species coexist in the actual Valley"):
		_finish()
		return
	_check(_xp(world) == starting_xp + 48, "planting all eight awards 48 XP")

	_check(world.advance_ticks(45) == OK and _has_stage(session, records, "young"),
		"all eight trees reach the young stage at age 45")
	_check(world.advance_ticks(74) == OK and _shower_counts.is_empty(),
		"there are no maturity showers before age 120")
	_check(world.advance_ticks(1) == OK and _has_stage(session, records, "mature"),
		"all eight trees reach maturity on the next live tick")
	_check(_has_one_shower_per_tree(records), "each mature canopy emits exactly one shower")
	if not _capture_dir.is_empty() and DisplayServer.get_name() != "headless":
		await _capture_collection(level, records)
	_check(world.advance_ticks(1) == OK and _has_one_shower_per_tree(records),
		"later ticks do not repeat a canopy shower")
	_check(world.save_now() == OK, "the established mixed planting and inventory save together")

	level = await _open_valley()
	session = _colony_session(level)
	if not _check(session != null, "the mixed planted save reopens normally"):
		_finish()
		return
	world = session.world
	world.set_process(false)
	runner = level.get_node("ChibiRunner") as ParkourController
	_check(await level.ensure_streamed_cell_ready(CLEARING_CELL), "saved mature tree views reload")
	_check(_has_stage(session, records, "mature") and _reconstructed_quietly(session, records),
		"the saved object IDs, mature ages, and species restore without restarting their showers")
	var inventories_match := runner.inventory.get_quantity(SEED) == 2
	for index in range(1, ROSTER_SEEDS.size()):
		inventories_match = inventories_match and runner.inventory.get_quantity(ROSTER_SEEDS[index]) == 0
	_check(inventories_match and _xp(world) == starting_xp + 48,
		"spent seed grants and Colony Craft XP persist after reopening")
	unload_current_scene()
	await process_frame
	await process_frame
	_finish()


func _select_gear_seed(runner: ParkourController, seed_id: StringName) -> bool:
	var hud := runner.touch_hud
	hud.set_menu_open(true)
	await process_frame
	var gear := hud.find_child("GearTabButton", true, false) as BaseButton
	if gear == null:
		return _check(false, "Gear is accessible in the Valley pause book")
	gear.pressed.emit()
	await process_frame
	var grid := hud.find_child("InventoryGrid", true, false) as Control
	var shortcut := hud.find_child("GearHotbarSlot1", true, false) as BaseButton
	if grid == null or shortcut == null:
		return _check(false, "Gear has an inventory grid and a shortcut slot")
	for child in grid.get_children():
		if child.get_meta("item_id", &"") != seed_id or not child is Button or not child.is_visible_in_tree():
			continue
		(child as Button).pressed.emit()
		await process_frame
		shortcut.pressed.emit()
		await process_frame
		return _check(runner.hotbar.selected_item_id == seed_id,
			"the Gear page assigns %s to the active shortcut" % seed_id)
	return _check(false, "Gear shows %s in the inventory grid" % seed_id)


func _aim_at_site(level: FirstStepsValleyController, runner: ParkourController, target: Vector2, standing: Vector2) -> void:
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	var position := Vector3(standing.x, 0.0, standing.y)
	position.y = terrain.data.get_height(position) + 0.15
	var facing := (target - standing).normalized()
	var yaw := atan2(-facing.x, -facing.y)
	runner.reset_for_respawn(position)
	runner.global_rotation.y = yaw
	runner.camera_ctrl.yaw = yaw
	runner.camera_ctrl.pitch = -0.28
	runner.camera_ctrl.reset_after_teleport()
	await _ticks(14)


func _find_placement(world: ColonyWorld, tree_id: StringName) -> Dictionary:
	for record: Dictionary in world.snapshot().world.placements:
		if StringName(record.definition_id) == tree_id:
			return record
	return {}


func _shows_sapling_ghost(preview: ColonyPlacementPreview, definition: ColonyPlaceableDefinition) -> bool:
	var ghost := preview.get("_ghost_mesh") as MeshInstance3D
	if ghost == null or definition == null or definition.growth_mesh == null \
			or ghost.mesh != definition.growth_mesh:
		return false
	var phases: PackedFloat32Array = definition.growth_mesh.get_meta("growth_pose_parameters", PackedFloat32Array())
	var sapling_index := phases.find(0.0)
	return sapling_index >= 0 and is_equal_approx(ghost.get_blend_shape_value(sapling_index), 1.0)


func _capture_collection(level: FirstStepsValleyController, records: Array[Dictionary]) -> void:
	var first_transform: Transform3D = records[0].transform
	var bounds := AABB(first_transform.origin, Vector3.ZERO)
	for record in records:
		var plant_transform: Transform3D = record.transform
		bounds = bounds.expand(plant_transform.origin)
	var layers: Array[CanvasLayer] = []
	for node in level.find_children("*", "CanvasLayer", true, false):
		var layer := node as CanvasLayer
		if layer.visible:
			layers.append(layer)
			layer.hide()
	var prior_camera := root.get_camera_3d()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(bounds.size.x, bounds.size.z) * 0.8 + 12.0
	level.add_child(camera)
	var focus := bounds.get_center() + Vector3.UP * 3.0
	camera.look_at_from_position(focus + Vector3(-4.0, 34.0, 24.0), focus)
	camera.make_current()
	await create_timer(1.4).timeout
	await _capture("eight-trees-in-the-valley.png")
	if is_instance_valid(prior_camera):
		prior_camera.make_current()
	camera.queue_free()
	for layer in layers:
		layer.show()


func _has_stage(session: FirstStepsColonySession, records: Array[Dictionary], expected: String) -> bool:
	for record in records:
		if _stage(session, StringName(record.object_id)) != expected:
			return false
	return true


func _count_shower(_effect: Node3D, object_id: StringName) -> void:
	_shower_counts[object_id] = _shower_counts.get(object_id, 0) + 1


func _has_one_shower_per_tree(records: Array[Dictionary]) -> bool:
	for record in records:
		if _shower_counts.get(StringName(record.object_id), 0) != 1:
			return false
	return true


func _reconstructed_quietly(session: FirstStepsColonySession, records: Array[Dictionary]) -> bool:
	for record in records:
		var view := session.get_placement_view(StringName(record.object_id))
		if view == null or view.definition.definition_id != StringName(record.definition_id) \
				or view.global_transform != record.transform \
				or view.find_child("ForkedBirchMaturitySparkle", true, false) != null:
			return false
	return true


func _xp(world: ColonyWorld) -> int:
	return int(world.progression_snapshot(LOCAL_PLAYER).xp)
