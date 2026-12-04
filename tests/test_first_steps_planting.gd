extends SceneTree

const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const SEED := &"seed.birch"
const PEBBLE := &"material.river_pebble"
const LOCAL_PLAYER := &"local_player"
const CLEARING_CELL := Vector2i.ZERO
const ACTOR_POSITION := Vector3(31.5, 4.35, 15.25)
const PLANT_POINT := Vector3(31.5, 0.0, 18.5)

var _passes := 0
var _failures := 0
var _test_save: String
var _capture_dir := ""
var _input_layout := &"keyboard"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_save = "user://worlds/test-planting-%d.save" % OS.get_process_id()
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
	if not _check(session != null, "Title and Atlas reach the First Steps colony session"):
		_finish()
		return
	var world := session.world
	var paused_tick := world.world_clock_tick
	var paused_fraction := world.clock_tick_fraction()
	paused = true
	await create_timer(1.10, true).timeout
	paused = false
	_check(world.world_clock_tick == paused_tick
		and is_equal_approx(world.clock_tick_fraction(), paused_fraction),
		"the integer and fractional world clock stay put while gameplay is paused")
	world.set_process(false)
	var runner := level.get_node("ChibiRunner") as ParkourController
	var inventory := runner.inventory
	_check(inventory.get_quantity(SEED) == 3, "a new saved player receives three birch seeds")
	_check(await level.ensure_streamed_cell_ready(CLEARING_CELL), "the clearing is ready for placement")
	runner.reset_for_respawn(Vector3(32.4, 4.53, 16.0))
	await _ticks(12)
	runner.chibi_input.trigger_touch_pickup()
	await _ticks(6)
	_check(inventory.get_quantity(PEBBLE) == 3, "the world saves a gathered source with its accepted inventory")
	await _position_builder(runner)

	var starting_revision := inventory.revision
	var starting_tick := world.world_clock_tick
	var bad_ground := world.request_placement(LOCAL_PLAYER, &"outside", SEED,
		Vector3(24.0, 0.0, 17.0), starting_revision)
	_check(not bad_ground.ok and bad_ground.reason == &"outside_clearing" and inventory.get_quantity(SEED) == 3,
		"the authoritative validator refuses targets outside the clearing without consuming a seed")
	var blocked_path := world.preview_placement(LOCAL_PLAYER, SEED, Vector3(28.0, 0.0, 17.0))
	_check(not blocked_path.ok and blocked_path.reason == &"path_clearance",
		"the placement preview preserves the original walking route")
	var stale := world.request_placement(LOCAL_PLAYER, &"stale", SEED, PLANT_POINT, starting_revision - 1)
	_check(not stale.ok and stale.reason == &"stale_inventory_revision",
		"confirmation rejects an out-of-date inventory revision")

	runner.hotbar.assign(0, SEED)
	await _ticks(4)
	await _capture("plant-preview.png")
	_placement_action(level, false)
	await _ticks(2)
	_check(world.placements_for_cell(CLEARING_CELL).is_empty() and inventory.get_quantity(SEED) == 3,
		"canceling the selected tool's preview leaves the world and seeds untouched")
	_placement_action(level, true)
	await _ticks(3)
	_placement_action(level, true)
	await _ticks(8)
	var placements := world.placements_for_cell(CLEARING_CELL)
	if not _check(placements.size() == 1 and inventory.get_quantity(SEED) == 2,
			"the selected hotbar tool confirms exactly one planted tree and debits one seed"):
		_finish()
		return
	var record := placements[0]
	var object_id := StringName(record.object_id)
	_check(record.seed == 11 and record.definition_version == 1 and record.planted_tick == starting_tick
		and _stage(session, object_id) == "sapling", "the record resolves to the shared rooted sapling bake")
	await _capture("planted-birch.png")

	var receipts: Dictionary = world.snapshot().world.placement_receipts
	var receipt: Dictionary = receipts.values().front()
	var replay := world.request_placement(LOCAL_PLAYER, record.request_id, SEED,
		receipt.payload.target, starting_revision)
	_check(replay.ok and replay.replayed and replay.record.object_id == object_id
		and inventory.get_quantity(SEED) == 2 and world.placements_for_cell(CLEARING_CELL).size() == 1,
		"retrying the accepted command returns the same object and never spends twice")
	var overlap := world.preview_placement(LOCAL_PLAYER, SEED, record.transform.origin)
	_check(not overlap.ok and overlap.reason == &"occupied", "the committed tree reserves its authored footprint")

	# Match the supported retreat endpoint beyond the clearing's current unload radius.
	var far_position := Vector3(-59.0, 0.0, 34.0)
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	far_position.y = terrain.data.get_height(far_position) + 0.1
	runner.reset_for_respawn(far_position)
	for frame in 180:
		await physics_frame
		if level.get_streamed_chunk(CLEARING_CELL) == null:
			break
	_check(level.get_streamed_chunk(CLEARING_CELL) == null and session.get_placement_view(object_id) == null,
		"leaving the cell retires only the planted tree's scene view")
	_check(world.advance_ticks(50) == OK, "the world advances with the tree's cell unloaded")
	await _position_builder(runner)
	_check(await level.ensure_streamed_cell_ready(CLEARING_CELL) and _stage(session, object_id) == "young",
		"returning reconstructs the same tree at its new growth stage")
	_check(world.save_now() == OK, "the world stores placement, clock, and inventory together")

	level = await _open_valley()
	session = _colony_session(level)
	if not _check(session != null, "the saved colony reopens from the Atlas"):
		_finish()
		return
	world = session.world
	world.set_process(false)
	runner = level.get_node("ChibiRunner") as ParkourController
	_check(await level.ensure_streamed_cell_ready(CLEARING_CELL), "the saved cell reloads")
	var loaded_chunk := level.get_streamed_chunk(CLEARING_CELL)
	_check(runner.inventory.get_quantity(PEBBLE) == 3 and loaded_chunk != null
		and not loaded_chunk.has_node("RiverPebblePickup"),
		"reopen keeps the gathered material and the exhausted source stays gone")
	_check(world.world_clock_tick >= starting_tick + 50 and _stage(session, object_id) == "young"
		and runner.inventory.get_quantity(SEED) == 2 and runner.hotbar.selected_item_id == SEED,
		"reopen restores the clock, same tree ID and age, two seeds, and assigned shortcut")
	_check(world.advance_ticks(starting_tick + 120 - world.world_clock_tick) == OK and _stage(session, object_id) == "mature",
		"the same placement grows to its mature bake at the authored threshold")
	unload_current_scene()
	await process_frame
	await process_frame
	_finish()


func _open_valley() -> FirstStepsValleyController:
	if change_scene_to_file(TITLE_SCENE_PATH) != OK:
		return null
	await scene_changed
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var atlas := current_scene.get_node_or_null("AtlasPreview")
	if atlas == null:
		return null
	var launch := atlas.get_node_or_null("DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	var deadline := Time.get_ticks_msec() + 10_000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == VALLEY \
				and root.get_node_or_null("AtlasCloudTransition") == null:
			return current_scene as FirstStepsValleyController
	return null


func _colony_session(level: FirstStepsValleyController) -> FirstStepsColonySession:
	return level.get_node_or_null("ColonySession") as FirstStepsColonySession if level != null else null


func _position_builder(runner: ParkourController) -> void:
	runner.reset_for_respawn(ACTOR_POSITION)
	runner.global_rotation.y = PI
	runner.camera_ctrl.yaw = PI
	runner.camera_ctrl.pitch = -0.28
	runner.camera_ctrl.reset_after_teleport()
	await _ticks(12)


func _stage(session: FirstStepsColonySession, object_id: StringName) -> String:
	var view := session.get_placement_view(object_id)
	if view == null:
		return ""
	var tree := view.get_child(0) as ProceduralTree3D
	return tree.stage if tree != null else ""


func _placement_action(level: FirstStepsValleyController, confirm: bool) -> void:
	if _input_layout == &"touch":
		var target_name := "PlantButton" if confirm else "CancelButton"
		var target := level.find_child(target_name, true, false) as BaseButton
		if not _check(target != null and target.is_visible_in_tree(),
				"the placement confirmation and cancel controls accept landscape taps"):
			return
		var screen_point := target.get_global_transform_with_canvas() * (target.size * 0.5)
		for pressed in [true, false]:
			var event := InputEventScreenTouch.new()
			event.index = 4
			event.position = screen_point
			event.pressed = pressed
			root.push_input(event, true)
	elif _input_layout == &"gamepad":
		for pressed in [true, false]:
			var event := InputEventJoypadButton.new()
			event.button_index = JOY_BUTTON_Y if confirm else JOY_BUTTON_RIGHT_SHOULDER
			event.pressed = pressed
			root.push_input(event, true)
	else:
		_key(KEY_F if confirm else KEY_Q)


func _key(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func _capture(file_name: String) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var directory_result := DirAccess.make_dir_recursive_absolute(_capture_dir)
	if not _check(directory_result == OK, "the rendered capture directory is available"):
		return
	await RenderingServer.frame_post_draw
	_check(root.get_texture().get_image().save_png(_capture_dir.path_join(file_name)) == OK,
		"captured " + file_name)


func _check(condition: bool, message: String) -> bool:
	if condition:
		_passes += 1
		print("PASS: ", message)
	else:
		_failures += 1
		printerr("FAIL: ", message)
	return condition


func _finish() -> void:
	for suffix in ["", ".pending", ".previous"]:
		if FileAccess.file_exists(_test_save + suffix):
			DirAccess.remove_absolute(_test_save + suffix)
	print("FIRST_STEPS_PLANTING (%s): %d passed, %d failed" % [_input_layout, _passes, _failures])
	quit(0 if _failures == 0 else 1)
