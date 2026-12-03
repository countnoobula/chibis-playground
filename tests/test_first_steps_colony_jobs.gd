extends SceneTree

const VALLEY_PATH := "res://levels/first_steps/first_steps_valley.tscn"
const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const CELL := Vector2i.ZERO
const PLAYER := &"local_player"
const FERN := &"fern"
const WOOD := &"material.branch_wood"
const BIN := &"colony.supply_bin"
const WOOD_APPROACH := Vector3(33.65, 4.68, 17.3)
const BUILD_APPROACH := Vector3(33.25, 4.62, 15.5)
const FERN_APPROACH := Vector3(37.1, 5.43, 17.6)

var _checks := 0
var _failures := 0
var _save_path := ""
var _capture_dir := ""
var _touch := false
var _controller := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_save_path = "user://worlds/test-fairy-%d.save" % OS.get_process_id()
	ProjectSettings.set_setting("chibi/lan/port", 31000 + OS.get_process_id() % 20000)
	ProjectSettings.set_setting("chibi/colony/save_path_override", _save_path)
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--colony-capture="):
			_capture_dir = argument.trim_prefix("--colony-capture=")
		_touch = _touch or argument == "--mobile-menu"
		_controller = _controller or argument == "--gamepad-colony"
	var level := await _launch_valley()
	if not _expect(level != null and level.colony_session != null, "Title and Atlas enter the saved Valley"):
		await _finish()
		return
	var session := level.colony_session
	var world := session.world
	world.set_process(false)
	var runner := level.get_node("ChibiRunner") as ParkourController
	_expect(await level.ensure_streamed_cell_ready(CELL), "the clearing and its authored branch source are ready")
	var chunk := level.get_streamed_chunk(CELL)
	_expect(chunk != null and chunk.get_node_or_null("Fern") is FairyGatherWorkerView,
		"the streamed cell presents the one fairy worker")

	await _move_runner(runner, WOOD_APPROACH)
	runner.chibi_input.trigger_touch_pickup()
	await _ticks(6)
	_expect(runner.inventory.get_quantity(WOOD) == 6 and not chunk.has_node("BranchWoodPickup"),
		"Chibi gathers the six-wood source through the ordinary pickup")
	runner.hotbar.assign(0, WOOD)
	await _move_runner(runner, BUILD_APPROACH)
	var placement := session.find_child("ColonyPlacementPreview", true, false) as ColonyPlacementPreview
	var placement_status := placement.find_child("PlacementStatus", true, false) as Label
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	var outside_start := Vector3(41.0, 0.0, 17.0)
	outside_start.y = terrain.data.get_height(outside_start) + 0.1
	await _move_runner(runner, outside_start)
	runner.camera_ctrl.yaw = -PI * 0.5
	runner.camera_ctrl.reset_after_teleport()
	await _ticks(12)
	_expect(placement._last_preview.get("reason", &"") == &"outside_clearing"
		and placement_status.text.contains("Supply Bin · 3 Branch Wood")
		and placement_status.text.contains("within the marked clearing"),
		"an invalid bin target keeps its data-driven three-wood cost and explains where to build")
	var build_button := placement.find_child("PlantButton", true, false) as Button
	_expect(build_button.disabled, "an invalid bin target cannot be confirmed")
	await _move_runner(runner, BUILD_APPROACH)
	await _ticks(12)
	_action(level, KEY_Q, JOY_BUTTON_RIGHT_SHOULDER, "CancelButton")
	await _ticks(2)
	_expect(build_button.text == "Resume" and not placement._ghost_root.visible,
		"placement Cancel pauses the preview without spending wood")
	_action(level, KEY_F, JOY_BUTTON_Y, "PlantButton")
	await _ticks(12)
	_expect(build_button.text == "Build" and placement._ghost_root.visible
		and world.placements_for_cell(CELL).is_empty() and runner.inventory.get_quantity(WOOD) == 6,
		"Resume restores the preview and leaves materials unchanged")
	await _capture("bin-preview.png")
	_action(level, KEY_F, JOY_BUTTON_Y, "PlantButton")
	await _ticks(12)
	var placements := world.placements_for_cell(CELL)
	if not _expect(placements.size() == 1 and placements[0].definition_id == BIN
			and runner.inventory.get_quantity(WOOD) == 3,
			"Build places the accepted supply bin and charges three wood exactly once"):
		await _finish()
		return
	var bin_id := StringName(placements[0].object_id)
	var bin_view := _bin_view(session, bin_id)
	_expect(bin_view != null and bin_view.get_wood_count() == 0, "the new bin shows an empty stock count")
	await _capture("bin-built.png")
	runner.hotbar.select(1)

	await _move_runner(runner, FERN_APPROACH)
	await create_timer(0.2).timeout
	var fern_controls := session.find_child("FernGatherControls", true, false) as FirstStepsGatherControls
	var fern_panel := fern_controls.find_child("FernPrompt", true, false) as Control
	var fern_status := fern_controls.find_child("FernStatus", true, false) as Label
	var viewport_rect := root.get_viewport().get_visible_rect()
	_expect(fern_panel.get_global_rect().position.x >= 0.0
		and fern_panel.get_global_rect().end.x <= viewport_rect.end.x
		and fern_panel.get_global_rect().position.y >= 42.0,
		"Fern's prompt remains inside the viewport and below the LAN status line")
	_expect(fern_status.text.contains("Fern · Gatherer · Ready to gather"),
		"Fern is identified as the clearing's gatherer in the prompt")
	var invalid := world.request_gather_order(PLAYER, &"missing-bin", FERN, &"missing")
	_expect(not invalid.ok and world.gather_job_for_worker(FERN).is_empty(),
		"a job with an invalid destination never starts")
	_action(level, KEY_H, JOY_BUTTON_LEFT_SHOULDER, "FernOrderButton")
	await _ticks(4)
	var first := world.gather_job_for_worker(FERN)
	if not _expect(first.get("phase") == &"pending", "Fern accepts the real gather action from her perch"):
		await _finish()
		return
	_action(level, KEY_H, JOY_BUTTON_LEFT_SHOULDER, "FernOrderButton")
	await _ticks(4)
	_expect(world.gather_job_for_worker(FERN).phase == &"cancelled" and world.get_bin_delivered_count(bin_id) == 0,
		"cancel releases a pending job with the supply bin unchanged")
	world.advance_ticks(1)
	await create_timer(0.22).timeout
	_action(level, KEY_H, JOY_BUTTON_LEFT_SHOULDER, "FernOrderButton")
	await _ticks(4)
	var second := world.gather_job_for_worker(FERN)
	if not _expect(second.get("phase") == &"pending" and second.job_id != first.job_id,
			"Fern accepts a fresh order after cancellation"):
		await _finish()
		return
	var replay := world.request_gather_order(PLAYER, second.request_id, FERN, bin_id)
	_expect(replay.ok and replay.replayed and replay.job_id == second.job_id,
		"resending the gather request returns its original durable receipt")
	world.advance_ticks(1)
	await create_timer(0.6).timeout
	var worker := chunk.get_node_or_null("Fern") as Node3D
	_expect(world.gather_job_for_worker(FERN).phase == &"outbound" and worker != null
		and worker.global_position.distance_to(FirstStepsColonySession.WORKER_HOME) > 0.2,
		"the shared fairy model flies toward the authored patch")
	await _capture("fern-outbound.png")
	var launched_job_id := StringName(second.job_id)

	level = await _launch_valley()
	if not _expect(level != null and level.colony_session != null, "reopen enters the same colony during the order"):
		await _finish()
		return
	session = level.colony_session
	world = session.world
	fern_controls = session.find_child("FernGatherControls", true, false) as FirstStepsGatherControls
	fern_status = fern_controls.find_child("FernStatus", true, false) as Label
	world.set_process(false)
	runner = level.get_node("ChibiRunner") as ParkourController
	var recovered := world.gather_job_for_worker(FERN)
	_expect(recovered.get("job_id") == launched_job_id and recovered.get("phase") in [&"outbound", &"working"],
		"the active order keeps its identity and phase across restart")
	_expect(await level.ensure_streamed_cell_ready(CELL), "the restored job displays its worker before the next trip")
	var retreat := Vector3(-59.0, 0.0, 34.0)
	var ground := level.get_node("CreekTerrain") as Terrain3D
	retreat.y = ground.data.get_height(retreat) + 0.1
	await _move_runner(runner, retreat)
	for frame in 180:
		await physics_frame
		if level.get_streamed_chunk(CELL) == null:
			break
	_expect(level.get_streamed_chunk(CELL) == null, "the fairy and bin views retire with their chunk")
	_expect(world.advance_ticks(30) == OK and world.gather_job_for_worker(FERN).phase == &"delivered"
		and world.get_bin_delivered_count(bin_id) == 3, "the saved world completes exactly one delivery with the chunk absent")
	await _move_runner(runner, FERN_APPROACH)
	_expect(await level.ensure_streamed_cell_ready(CELL), "returning to Fern restores the clearing")
	chunk = level.get_streamed_chunk(CELL)
	bin_view = _bin_view(session, bin_id)
	_expect(chunk != null and chunk.get_node_or_null("Fern") != null and bin_view != null
		and bin_view.get_wood_count() == 3 and runner.inventory.get_quantity(WOOD) == 3,
		"the returned bin shows three stored wood and worker delivery leaves Chibi's inventory unchanged")
	await _capture("fern-delivered.png")
	world.advance_ticks(20)
	_expect(world.get_bin_delivered_count(bin_id) == 3, "later world ticks never repeat a settled delivery")
	_expect(fern_status.text.contains(
		"Fern delivered 3 Branch Wood to the Supply Bin."),
		"the live delivery gets a short player-facing confirmation")
	await _finish()


func _launch_valley() -> FirstStepsValleyController:
	if change_scene_to_file(TITLE_SCENE_PATH) != OK:
		return null
	await scene_changed
	var title_controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if title_controls == null:
		return null
	title_controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var launch := current_scene.get_node_or_null("AtlasPreview/DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	var deadline := Time.get_ticks_msec() + 10_000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if current_scene != null and current_scene.scene_file_path == VALLEY_PATH \
				and root.get_node_or_null("AtlasCloudTransition") == null:
			return current_scene as FirstStepsValleyController
	return null


func _move_runner(runner: ParkourController, position: Vector3) -> void:
	runner.reset_for_respawn(position)
	runner.global_rotation.y = PI
	runner.camera_ctrl.yaw = PI
	runner.camera_ctrl.pitch = -0.25
	runner.camera_ctrl.reset_after_teleport()
	await _ticks(14)


func _bin_view(session: FirstStepsColonySession, id: StringName) -> SupplyBinCounter:
	var view := session.get_placement_view(id)
	return view.get_child(0) as SupplyBinCounter if view != null else null


func _action(level: FirstStepsValleyController, key: Key, button: JoyButton, control_name: String) -> void:
	if _touch:
		var control := level.find_child(control_name, true, false) as BaseButton
		if not _expect(control != null and control.is_visible_in_tree(), control_name + " is available for touch"):
			return
		var point := control.get_global_transform_with_canvas() * (control.size * 0.5)
		for pressed in [true, false]:
			var touch := InputEventScreenTouch.new()
			touch.position = point
			touch.index = 5
			touch.pressed = pressed
			root.push_input(touch, true)
	elif _controller:
		for pressed in [true, false]:
			var pad := InputEventJoypadButton.new()
			pad.button_index = button
			pad.pressed = pressed
			root.push_input(pad, true)
	else:
		for pressed in [true, false]:
			var keyboard := InputEventKey.new()
			keyboard.keycode = key
			keyboard.physical_keycode = key
			keyboard.pressed = pressed
			root.push_input(keyboard, true)


func _ticks(count: int) -> void:
	for frame in count:
		await physics_frame


func _capture(file_name: String) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	if not _expect(DirAccess.make_dir_recursive_absolute(_capture_dir) == OK, "capture directory is available"):
		return
	await RenderingServer.frame_post_draw
	_expect(root.get_texture().get_image().save_png(_capture_dir.path_join(file_name)) == OK,
		"captured " + file_name)


func _expect(condition: bool, message: String) -> bool:
	if condition:
		_checks += 1
		print("PASS: ", message)
	else:
		_failures += 1
		printerr("FAIL: ", message)
	return condition


func _finish() -> void:
	if current_scene != null:
		unload_current_scene()
	await process_frame
	await process_frame
	for suffix in ["", ".pending", ".previous"]:
		if FileAccess.file_exists(_save_path + suffix):
			DirAccess.remove_absolute(_save_path + suffix)
	print("FIRST_STEPS_COLONY_JOBS: %d passed, %d failed" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
