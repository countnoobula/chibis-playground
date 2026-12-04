extends SceneTree

## First Steps clearing regression through the configured Startup, Title, and Atlas.
## Run with Godot --headless --path . --script res://tests/test_first_steps_streamed_clearing.gd
## Add `-- --mobile-menu --capture=/absolute/path/clearing.png` for touch-route capture.

const TITLE_SCENE := "res://ui/menu/main_menu.tscn"
const VALLEY_SCENE := "res://levels/first_steps/first_steps_valley.tscn"
const CLEARING_CELL := Vector2i.ZERO
const CLEARING_PATH := "res://levels/first_steps/chunks/colony_clearing.tscn"
const PEBBLE_ITEM := &"material.river_pebble"
const PEBBLE_PATH := "RiverPebblePickup"
const APPROACH: Array[Vector2] = [
	Vector2(11.0, 24.0), Vector2(20.0, 18.0), Vector2(26.0, 15.0), Vector2(32.0, 15.0),
]
const RETREAT: Array[Vector2] = [
	Vector2(26.0, 15.0), Vector2(20.0, 18.0), Vector2(11.0, 24.0),
	Vector2(0.0, 34.0), Vector2(-30.0, 34.0), Vector2(-60.0, 34.0),
]
const RETURN_ROUTE: Array[Vector2] = [
	Vector2(-30.0, 34.0), Vector2(0.0, 34.0), Vector2(11.0, 24.0),
	Vector2(20.0, 18.0), Vector2(26.0, 15.0), Vector2(32.0, 15.0),
]
const PEBBLE_SOURCE_ID := &"first_steps.clearing.river_pebble_01"
const SAVE_OVERRIDE := "chibi/colony/save_path_override"
const LAN_PORT_SETTING := "chibi/lan/port"

var _passed := 0
var _failed := 0
var _touch := false
var _capture_path := ""
var _save_path := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.physics_ticks_per_second = 60
	_touch = OS.get_cmdline_user_args().has("--mobile-menu")
	_capture_path = _capture_argument()
	_save_path = "user://worlds/test-clearing-%d.save" % OS.get_process_id()
	ProjectSettings.set_setting(SAVE_OVERRIDE, _save_path)
	ProjectSettings.set_setting(LAN_PORT_SETTING, 25000 + OS.get_process_id() % 20000)
	var level := await _open_through_atlas()
	if level == null:
		_finish()
		return
	var controller := level as FirstStepsValleyController
	var runner := level.get_node_or_null("ChibiRunner") as ParkourController
	var input := runner.chibi_input if runner != null else null
	var camera := runner.camera_ctrl if runner != null else null
	if controller == null or runner == null or input == null or camera == null:
		_check(false, "the normal Atlas route exposes the Valley, runner, shared input, and camera")
		await _finish_scene()
		_finish()
		return

	var safe_spawn := level.get_node_or_null("SafeSpawn") as Marker3D
	_check(safe_spawn != null and runner.global_position.distance_to(safe_spawn.global_position) < 1.0,
		"First Steps starts Chibi at the authored Valley Trailhead")
	input.set_touch_mode(_touch)
	runner.touch_hud.set_touch_visible(_touch)
	_check(runner.touch_hud.touch_visible == _touch,
		"the selected desktop or landscape-touch HUD layout is active")
	await _exercise_pause_resume(runner)

	var streamer := controller.get("_chunk_streamer") as WorldChunkStreamer
	_check(streamer != null and controller.get_streamed_chunk(CLEARING_CELL) != null,
		"runner interest loads the clearing at the Trailhead without a forced-ready call")
	_assert_single_chunk(level, controller)
	var pip := _pip_in_chunk(controller.get_streamed_chunk(CLEARING_CELL))
	_check(pip != null and _count_pips(controller.get_streamed_chunk(CLEARING_CELL)) == 1,
		"the loaded clearing owns exactly one ordinary Pip NPC")
	var pip_home := pip.global_position if pip != null else Vector3.ZERO
	_assert_no_section_recovery(level, controller, runner)

	for point in APPROACH:
		var target := Vector3(point.x, runner.global_position.y, point.y)
		var reached := await _drive_to_point(runner, input, camera, target, 1.0, 1500)
		_check(reached, "ordinary movement reaches clearing approach waypoint %s" % str(point))
		if not reached:
			await _finish_scene()
			_finish()
			return
	input.set_touch_move(Vector2.ZERO)
	_input_release_keyboard()
	await _ticks(8)
	var first_chunk := controller.get_streamed_chunk(CLEARING_CELL)
	_check(first_chunk != null and runner.is_on_floor()
		and String(runner.current_state) == "Locomotion"
		and runner.get_active_water() == null,
		"Chibi arrives in the clearing on supported dry ground under real physics")
	_check(is_instance_valid(pip) and pip.global_position.distance_to(pip_home) < 0.05,
		"Pip stays at Fern's clearing perch while Chibi walks in from the Trailhead")
	_assert_single_chunk(level, controller)
	_check(_ray_hits_prop(first_chunk),
		"the clearing tree has a live physics collider that blocks a real ray query")
	_assert_no_section_recovery(level, controller, runner)
	await _capture()

	await _gather_pebbles(controller, runner, input, camera)
	_check(runner.inventory.get_quantity(PEBBLE_ITEM) == 3
		and not FileAccess.file_exists(_save_path + ".pending"),
		"the accepted pickup writes the player inventory to the configured persistent save")
	_check(controller.colony_session.world.source_remaining_count(PEBBLE_SOURCE_ID, 3) == 0,
		"the persistent world records the clearing pickup source as collected")

	# Return over the trail, then continue past the cell's complete 88 m unload radius.
	for point in RETREAT:
		var target := Vector3(point.x, runner.global_position.y, point.y)
		var reached := await _drive_to_point(runner, input, camera, target, 1.1, 2400)
		_check(reached, "ordinary return movement reaches exit waypoint %s" % str(point))
		if not reached:
			break
	input.set_touch_move(Vector2.ZERO)
	_input_release_keyboard()
	await _ticks(18)
	var distance_outside := Vector2(runner.global_position.x - 32.0,
		runner.global_position.z - 32.0).length()
	_check(distance_outside > 88.0 and controller.get_streamed_chunk(CLEARING_CELL) == null,
		"walking beyond the full 88 m cell radius releases the transient clearing scene")
	_check(not is_instance_valid(first_chunk),
		"retiring the cell frees its original scene instance")
	_check(controller.get_streamed_chunk_cells().is_empty(),
		"the Trailhead exterior has no gameplay chunk instances in interest")

	for point in RETURN_ROUTE:
		var target := Vector3(point.x, runner.global_position.y, point.y)
		var reached := await _drive_to_point(runner, input, camera, target, 1.2, 2600)
		_check(reached, "walking back re-enters the Valley at waypoint %s" % str(point))
		if not reached:
			break
	input.set_touch_move(Vector2.ZERO)
	_input_release_keyboard()
	await _ticks(12)
	var returned_chunk := controller.get_streamed_chunk(CLEARING_CELL)
	_check(returned_chunk != null and runner.is_on_floor()
		and runner.get_active_water() == null,
		"walking back streams the clearing before Chibi needs its collision")
	_assert_single_chunk(level, controller)
	_assert_no_section_recovery(level, controller, runner)
	_check(returned_chunk != null and returned_chunk.get_node_or_null(PEBBLE_PATH) == null
		and runner.inventory.get_quantity(PEBBLE_ITEM) == 3,
		"the saved gather stays in inventory and its authored source stays depleted after re-entry")

	# This begins just above the real fall boundary and lets normal physics cross it.
	var fall_limit := float(controller.get("fall_limit_y"))
	var fall_start := runner.global_position
	fall_start.y = fall_limit + 0.35
	runner.global_position = fall_start
	runner.velocity = Vector3(0.0, -6.0, 0.0)
	var recovered := false
	for _tick in 180:
		await physics_frame
		if safe_spawn != null and runner.global_position.distance_to(safe_spawn.global_position) < 1.0 \
				and runner.is_on_floor():
			recovered = true
			break
	_check(recovered and runner.is_on_floor()
		and is_equal_approx(camera.yaw, safe_spawn.global_rotation.y)
		and is_equal_approx(camera.pitch, -0.22),
		"a physical fall restores grounded Trailhead footing and the entrance camera")
	_check(await _wait_for_chunk(controller, CLEARING_CELL, 180),
		"fall recovery streams the clearing again from the Trailhead")
	var retry_chunk := controller.get_streamed_chunk(CLEARING_CELL)
	_check(_pip_in_chunk(retry_chunk) != null and _count_pips(retry_chunk) == 1,
		"fall recovery leaves exactly one Pip with the loaded clearing")
	_check(runner.inventory.get_quantity(PEBBLE_ITEM) == 3
		and controller.colony_session.world.source_remaining_count(PEBBLE_SOURCE_ID, 3) == 0,
		"fall recovery keeps the saved colony inventory and source record intact")
	_assert_no_section_recovery(level, controller, runner)
	var position_after_fall := runner.global_position
	await _move_forward(input, 24)
	_check(Vector2(runner.global_position.x - position_after_fall.x,
		runner.global_position.z - position_after_fall.z).length() > 0.35,
		"player controls continue after automatic Trailhead fall recovery")
	input.set_touch_move(Vector2.ZERO)
	_input_release_keyboard()

	await _finish_scene()
	level = await _open_through_atlas()
	if level != null:
		controller = level as FirstStepsValleyController
		var reopened_runner := level.get_node_or_null("ChibiRunner") as ParkourController
		await _wait_for_chunk(controller, CLEARING_CELL, 180)
		var reopened_chunk := controller.get_streamed_chunk(CLEARING_CELL)
		_check(controller.colony_session != null and reopened_runner != null
			and reopened_chunk != null and reopened_runner.inventory.get_quantity(PEBBLE_ITEM) == 3
			and reopened_chunk.get_node_or_null(PEBBLE_PATH) == null,
			"a real save reopens through Startup and Atlas with the gathered state restored")
		_assert_single_chunk(level, controller)
		var new_pip := _pip_in_chunk(reopened_chunk)
		_check(not is_instance_valid(pip) and new_pip != null
			and _count_pips(reopened_chunk) == 1,
			"Atlas return releases the old clearing Pip and rebuilds exactly one fresh NPC")
		_assert_no_section_recovery(level, controller, reopened_runner)
	await _finish_scene()
	_finish()


func _pip_in_chunk(chunk: Node) -> Node3D:
	return chunk.get_node_or_null("Pip") as Node3D if chunk != null else null


func _count_pips(chunk: Node) -> int:
	return chunk.find_children("Pip", "Node3D", true, false).size() if chunk != null else 0


func _open_through_atlas() -> FirstStepsValleyController:
	var startup_path := String(ProjectSettings.get_setting("application/run/main_scene", ""))
	if startup_path.is_empty() or change_scene_to_file(startup_path) != OK:
		_check(false, "the configured startup scene loads")
		return null
	await scene_changed
	var title_deadline := Time.get_ticks_msec() + 25_000
	while Time.get_ticks_msec() < title_deadline:
		if current_scene != null and current_scene.scene_file_path == TITLE_SCENE:
			break
		await process_frame
	if current_scene == null or current_scene.scene_file_path != TITLE_SCENE:
		_check(false, "configured Startup reaches the interactive Title")
		return null
	var title := current_scene
	var title_controls := title.get_node_or_null("ArtworkCanvas/TitleControls")
	if title_controls == null:
		_check(false, "Title exposes the Play action")
		return null
	title_controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var atlas := title.get_node_or_null("AtlasPreview") as Control
	var postcard := atlas.get_node_or_null("DesignCanvas/Postcard") as Control if atlas != null else null
	var launch := postcard.get_node_or_null("LaunchButton") as BaseButton \
		if postcard != null else null
	if atlas == null or StringName(atlas.get("selected_destination_id")) != &"first_steps" \
			or launch == null or launch.disabled:
		_check(false, "the real Atlas selects an available First Steps destination")
		return null
	_check(true, "the configured Startup and Title lead to the real First Steps Atlas postcard")
	launch.pressed.emit()
	var valley_deadline := Time.get_ticks_msec() + 25_000
	while Time.get_ticks_msec() < valley_deadline:
		if current_scene != null and current_scene.scene_file_path == VALLEY_SCENE \
				and root.get_node_or_null("AtlasCloudTransition") == null:
			break
		await process_frame
	if current_scene == null or current_scene.scene_file_path != VALLEY_SCENE \
			or root.get_node_or_null("AtlasCloudTransition") != null:
		_check(false, "Atlas launch opens the First Steps Valley")
		return null
	_check(true, "the Atlas transition reveals the playable Valley")
	return current_scene as FirstStepsValleyController


func _wait_for_scene(path: String, max_frames: int) -> bool:
	for _frame in max_frames:
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await process_frame
	return current_scene != null and current_scene.scene_file_path == path


func _exercise_pause_resume(runner: ParkourController) -> void:
	var hud := runner.touch_hud
	hud.set_menu_open(true)
	await process_frame
	_check(paused and hud.menu_open,
		"opening the pause journal pauses the normal Atlas-launched game")
	var resume := hud.find_child("ResumeButton", true, false) as BaseButton
	if resume != null:
		resume.pressed.emit()
		await process_frame
		_check(not paused and not hud.menu_open,
			"Resume returns the player to the same Valley session")
	else:
		_check(false, "the pause journal exposes Resume")


func _gather_pebbles(controller: FirstStepsValleyController, runner: ParkourController,
		input: ChibiInput, camera: ChibiCameraController) -> void:
	var chunk := controller.get_streamed_chunk(CLEARING_CELL)
	var source := chunk.get_node_or_null(PEBBLE_PATH) as Node3D if chunk != null else null
	if not _check(source != null, "the streamed clearing includes its authored pebble source"):
		return
	var target := source.global_position + Vector3(-0.65, 0.0, 0.0)
	if not _check(await _drive_to_point(runner, input, camera, target, 0.30, 240),
			"Chibi walks to the authored pebble source"):
		return
	await _ticks(4)
	if _touch:
		input.trigger_touch_pickup()
	else:
		Input.action_press(&"pick_up")
	await _ticks(2)
	if not _touch:
		Input.action_release(&"pick_up")
	await _ticks(6)
	_check(not is_instance_valid(source) and runner.inventory.get_quantity(PEBBLE_ITEM) == 3,
		"one player pickup collects the three clearing pebbles")


func _drive_to_point(runner: CharacterBody3D, input: ChibiInput,
		camera: ChibiCameraController, target: Vector3, tolerance: float, max_ticks: int) -> bool:
	for _tick in max_ticks:
		var delta := Vector2(target.x - runner.global_position.x,
			target.z - runner.global_position.z)
		if delta.length() <= tolerance:
			input.set_touch_move(Vector2.ZERO)
			_input_release_keyboard()
			await _ticks(4)
			return true
		_set_world_move(input, camera, Vector3(delta.x, 0.0, delta.y))
		await physics_frame
		if runner.global_position.y < -5.0:
			break
	input.set_touch_move(Vector2.ZERO)
	_input_release_keyboard()
	return Vector2(target.x - runner.global_position.x,
		target.z - runner.global_position.z).length() <= tolerance


func _set_world_move(input: ChibiInput, camera: ChibiCameraController, direction: Vector3) -> void:
	var planar := Vector3(direction.x, 0.0, direction.z)
	if planar.length_squared() < 0.0001:
		input.set_touch_move(Vector2.ZERO)
		_input_release_keyboard()
		return
	planar = planar.normalized()
	var basis := Basis(Vector3.UP, camera.yaw)
	var move := Vector2(planar.dot(basis.x), -planar.dot(-basis.z))
	if _touch:
		input.set_touch_move(move)
		return
	_input_release_keyboard()
	if move.x < -0.25:
		Input.action_press(&"move_left")
	if move.x > 0.25:
		Input.action_press(&"move_right")
	if move.y < -0.25:
		Input.action_press(&"move_forward")
	if move.y > 0.25:
		Input.action_press(&"move_back")


func _move_forward(input: ChibiInput, ticks: int) -> void:
	if _touch:
		input.set_touch_move(Vector2(0.0, -1.0))
	else:
		Input.action_press(&"move_forward")
	await _ticks(ticks)
	input.set_touch_move(Vector2.ZERO)
	_input_release_keyboard()


func _input_release_keyboard() -> void:
	for action in [&"move_left", &"move_right", &"move_forward", &"move_back", &"pick_up"]:
		Input.action_release(action)


func _assert_single_chunk(level: Node, controller: FirstStepsValleyController) -> void:
	var cells := controller.get_streamed_chunk_cells()
	var chunk := controller.get_streamed_chunk(CLEARING_CELL)
	var chunks_root := level.get_node_or_null("RuntimeChunks") as Node3D
	var scene_instances := 0
	if chunks_root != null:
		for child in chunks_root.get_children():
			if child.scene_file_path == CLEARING_PATH:
				scene_instances += 1
	_check(cells.count(CLEARING_CELL) == 1 and chunk != null and scene_instances == 1,
		"automatic interest owns one ready clearing scene instance")


func _assert_no_section_recovery(level: Node, controller: Object,
		runner: ParkourController) -> void:
	var hud := runner.touch_hud if runner != null else null
	_check(get_nodes_in_group(&"first_steps_section_checkpoints").is_empty()
		and level.find_child("CheckpointArea", true, false) == null,
		"the Valley has no invisible checkpoint recovery Areas")
	_check(hud != null and hud.find_child("SectionRetryPrompt", true, false) == null
		and hud.find_child("RetryButton", true, false) == null
		and not _has_method(controller, &"retry_section"),
		"the player HUD and controller expose no section Retry action")


func _has_method(node: Object, method: StringName) -> bool:
	for descriptor: Dictionary in node.get_method_list():
		if StringName(descriptor.get("name", "")) == method:
			return true
	return false


func _ray_hits_prop(chunk: Node3D) -> bool:
	var prop := chunk.get_node_or_null("Trees/WestBirch") as StaticBody3D
	if prop == null:
		return false
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(25.0, 8.0, 19.0), Vector3(25.0, 3.0, 19.0), 1
	)
	var hit := chunk.get_world_3d().direct_space_state.intersect_ray(query)
	var collider := hit.get("collider") as Node
	return collider != null and (collider == prop or prop.is_ancestor_of(collider))


func _wait_for_chunk(controller: FirstStepsValleyController, cell: Vector2i,
		max_frames: int) -> bool:
	for _frame in max_frames:
		if controller.get_streamed_chunk(cell) != null:
			return true
		await process_frame
	return controller.get_streamed_chunk(cell) != null


func _finish_scene() -> void:
	if current_scene != null:
		unload_current_scene()
	await process_frame
	await process_frame


func _capture_argument() -> String:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			return argument.trim_prefix("--capture=")
	return ""


func _capture() -> void:
	if _capture_path.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image := root.get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_check(false, "rendered route viewport provides a capture image")
		return
	var directory_error := DirAccess.make_dir_recursive_absolute(_capture_path.get_base_dir())
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		_check(false, "rendered route capture directory is available")
		return
	_check(image.save_png(_capture_path) == OK,
		"rendered route capture saved to %s" % _capture_path)


func _ticks(count: int) -> void:
	for _frame in count:
		await physics_frame
		await process_frame


func _check(condition: bool, description: String) -> bool:
	if condition:
		_passed += 1
		print("[PASS] ", description)
	else:
		_failed += 1
		printerr("[FAIL] ", description)
	return condition


func _finish() -> void:
	paused = false
	_input_release_keyboard()
	for suffix in ["", ".pending", ".previous"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	ProjectSettings.set_setting(SAVE_OVERRIDE, "")
	print("=== First Steps streamed clearing: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
