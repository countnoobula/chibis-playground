extends SceneTree

## Regression for the normal Valley entry into the streamed colony clearing.
## Run with Godot --path . --script res://tests/test_first_steps_streamed_clearing.gd
## Add `-- --capture=/absolute/path/clearing.png` for a rendered route capture.

const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const CLEARING_CELL := Vector2i(0, 0)
const CHECKPOINT_ID := "colony_clearing"
const PEBBLE_ITEM := &"material.river_pebble"
const PEBBLE_PATH := "RiverPebblePickup"
const CHECKPOINT_CENTER := Vector3(32.0, 4.42, 15.0)
const APPROACH := [Vector2(11.0, 24.0), Vector2(20.0, 18.0), Vector2(26.0, 15.0), Vector2(32.0, 15.0)]
const RETREAT := [Vector2(20.0, 18.0), Vector2(11.0, 24.0), Vector2(0.0, 34.0), Vector2(-45.0, 34.0)]

var _passed := 0
var _failed := 0
var _capture_path := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProjectSettings.set_setting("chibi/colony/save_path_override", "")
	Engine.physics_ticks_per_second = 60
	_capture_path = _capture_argument()
	var level := await _open_valley()
	if level == null:
		_finish()
		return
	var controller := level as FirstStepsValleyController
	var runner := level.get_node_or_null("ChibiRunner") as ParkourController
	var input: Node = runner.get("chibi_input") as Node if runner != null else null
	var camera: Node = runner.get("camera_ctrl") as Node if runner != null else null
	if controller == null or runner == null or input == null or camera == null:
		_check(false, "normal Valley scene exposes controller, runner, touch input, and camera")
		await _close_valley(level)
		_finish()
		return

	var safe_spawn := level.get_node_or_null("SafeSpawn") as Node3D
	_check(safe_spawn != null and runner.global_position.distance_to(safe_spawn.global_position) < 1.0,
		"route begins at the authored SafeSpawn in the normal Valley scene")
	input.call("set_touch_mode", true)
	_check(await controller.ensure_streamed_cell_ready(CLEARING_CELL),
		"clearing chunk reaches physics-ready state before the approach")
	_assert_single_registration(level, controller)
	var pip := controller.colony_session.get_node_or_null("PipFollower") as PipFollower
	_check(pip != null and pip.runner == runner and not controller.get_streamed_chunk(CLEARING_CELL).is_ancestor_of(pip),
		"one Pip follows the local runner outside the streamed clearing")

	var start := runner.global_position
	for point in APPROACH:
		var target := Vector3(point.x, runner.global_position.y, point.y)
		var reached := await _drive_to_point(runner, input, camera, target, 1.0, 1500)
		_check(reached, "continuous touch input reaches approach waypoint %s" % str(point))
		if not reached:
			await _close_valley(level)
			_finish()
			return
	input.call("set_touch_move", Vector2.ZERO)
	await _ticks(6)
	var area := controller.get_streamed_chunk(CLEARING_CELL).get_node_or_null("CheckpointArea") as Area3D \
		if controller.get_streamed_chunk(CLEARING_CELL) != null else null
	var spawn := area.get_node_or_null("Spawn") as Node3D if area != null else null
	var saved_checkpoint_transform := spawn.global_transform if spawn != null else Transform3D.IDENTITY
	_check(runner.global_position.distance_to(CHECKPOINT_CENTER) < 2.2
		and runner.is_on_floor() and runner.call("get_active_water") == null,
		"normal player movement enters the clearing on dry ground with collision support")
	_check(area != null and spawn != null and String(area.get_meta("checkpoint_id", "")) == CHECKPOINT_ID
		and controller.active_checkpoint_id == CHECKPOINT_ID
		and controller.get("_active_checkpoint_cell") == CLEARING_CELL
		and controller.active_checkpoint_name == "Colony Clearing"
		and controller.active_checkpoint_transform.is_equal_approx(spawn.global_transform),
		"real checkpoint collision records the authored ID, owning cell, and retry transform")
	_check(Vector2(runner.global_position.x - start.x, runner.global_position.z - start.z).length() > 30.0,
		"the checkpoint was reached by a sustained authored approach from the trailhead")
	await _capture()
	await _gather_pebbles(controller, runner, input, camera)

	# Walk back over the authored approach and along the supported Valley terrain
	# until the cell's 60 m unload radius is crossed.
	for point in RETREAT:
		var target := Vector3(point.x, runner.global_position.y, point.y)
		var reached := await _drive_to_point(runner, input, camera, target, 1.1, 1800)
		_check_retreat(reached, point)
		if not reached:
			break
	input.call("set_touch_move", Vector2.ZERO)
	var retired := false
	for _frame in 180:
		await physics_frame
		if controller.get_streamed_chunk(CLEARING_CELL) == null:
			retired = true
			break
	_check(retired, "retreating past the chunk boundary retires its transient scene nodes")
	_check(is_instance_valid(pip) and pip.global_position.distance_to(runner.global_position) < 3.0,
		"the same Pip keeps up beyond the retired clearing")
	_check(controller.active_checkpoint_id == CHECKPOINT_ID
		and controller.get("_active_checkpoint_cell") == CLEARING_CELL
		and controller.active_checkpoint_transform.is_equal_approx(saved_checkpoint_transform),
		"checkpoint ID and transform survive chunk retirement")
	_check(_count_clearing_checkpoints() == 0,
		"retiring the chunk disconnects and removes the clearing checkpoint trigger")

	# Trigger the same retry path used by the HUD. Its async loader must restore
	# collision before it moves Chibi back to the saved spawn.
	runner.velocity = Vector3.ZERO
	controller.retry_section()
	var retry_complete := false
	for _frame in 360:
		await physics_frame
		if controller.get_streamed_chunk(CLEARING_CELL) != null \
				and runner.global_position.distance_to(CHECKPOINT_CENTER) < 0.6:
			retry_complete = true
			break
	_check(retry_complete, "normal checkpoint retry reloads the unloaded chunk before teleporting")
	await _ticks(4)
	_check(is_instance_valid(pip) and pip.global_position.distance_to(runner.global_position) < 2.0,
		"checkpoint retry safely returns the same follower to Chibi")
	var reopened_chunk := controller.get_streamed_chunk(CLEARING_CELL)
	var reopened_area := reopened_chunk.get_node_or_null("CheckpointArea") as Area3D \
		if reopened_chunk != null else null
	var reopened_spawn := reopened_area.get_node_or_null("Spawn") as Node3D if reopened_area != null else null
	_check(reopened_area != null and reopened_spawn != null
		and controller.active_checkpoint_id == CHECKPOINT_ID
		and runner.global_position.distance_to(reopened_spawn.global_position) < 0.5
		and runner.is_on_floor(),
		"reloaded collision supports Chibi at the active clearing retry transform")
	_check(is_equal_approx(runner.global_rotation.y, reopened_spawn.global_rotation.y)
		and is_equal_approx(float(camera.get("yaw")), reopened_spawn.global_rotation.y)
		and is_equal_approx(float(camera.get("pitch")), -0.22),
		"retry restores the authored runner heading and camera framing")
	_assert_single_registration(level, controller)
	_check(reopened_chunk != null and reopened_chunk.get_node_or_null(PEBBLE_PATH) == null
		and runner.inventory.get_quantity(PEBBLE_ITEM) == 3,
		"returning to the chunk keeps gathered pebbles in inventory and does not respawn the source")

	await _close_valley(level)
	_check(not is_instance_valid(pip), "leaving the Valley releases Pip with its session")
	level = await _open_valley()
	if level != null:
		controller = level as FirstStepsValleyController
		var reopened_runner := level.get_node_or_null("ChibiRunner") as ParkourController
		_check(controller != null and reopened_runner != null
			and await controller.ensure_streamed_cell_ready(CLEARING_CELL),
			"reopening the Valley starts a fresh ready clearing chunk")
		if controller != null:
			_assert_single_registration(level, controller)
			var fresh_chunk := controller.get_streamed_chunk(CLEARING_CELL)
			_check(fresh_chunk != null and reopened_runner != null and fresh_chunk.has_node(PEBBLE_PATH)
				and reopened_runner.inventory.get_quantity(PEBBLE_ITEM) == 0,
				"a fresh visit starts with its authored source and a fresh player inventory")
		await _close_valley(level)
	_finish()


func _gather_pebbles(controller: FirstStepsValleyController, runner: ParkourController,
		input: Node, camera: Node) -> void:
	var chunk := controller.get_streamed_chunk(CLEARING_CELL)
	var source := chunk.get_node_or_null(PEBBLE_PATH) as Node3D if chunk != null else null
	if not _check(source != null, "the clearing has a reachable river pebble source"):
		return
	var target := source.global_position + Vector3(-0.65, 0, 0)
	if not _check(await _drive_to_point(runner, input, camera, target, 0.30, 240),
			"Chibi walks from the checkpoint to the pebble source"):
		return
	await _ticks(4)
	input.call("trigger_touch_pickup")
	await _ticks(4)
	input.call("trigger_touch_pickup")
	await _ticks(4)
	_check(not is_instance_valid(source) and runner.inventory.get_quantity(PEBBLE_ITEM) == 3,
		"one gather accepts the three pebbles, while a repeated press adds nothing")


func _open_valley() -> Node3D:
	var packed := load(VALLEY) as PackedScene
	_check(packed != null, "normal First Steps Valley entry scene loads")
	if packed == null:
		return null
	var level := packed.instantiate() as Node3D
	root.add_child(level)
	await _ticks(16)
	return level


func _close_valley(level: Node) -> void:
	if is_instance_valid(level):
		level.queue_free()
	await process_frame
	await process_frame


func _drive_to_point(runner: CharacterBody3D, input: Node, camera: Node,
		target: Vector3, tolerance: float, max_ticks: int) -> bool:
	for _tick in max_ticks:
		var delta := Vector2(target.x - runner.global_position.x, target.z - runner.global_position.z)
		if delta.length() <= tolerance:
			input.call("set_touch_move", Vector2.ZERO)
			await _ticks(4)
			return true
		_set_world_move(input, camera, Vector3(delta.x, 0.0, delta.y))
		await physics_frame
		if runner.global_position.y < -5.0 or not runner.is_on_floor():
			break
	input.call("set_touch_move", Vector2.ZERO)
	return Vector2(target.x - runner.global_position.x, target.z - runner.global_position.z).length() <= tolerance


func _set_world_move(input: Node, camera: Node, direction: Vector3) -> void:
	var planar := Vector3(direction.x, 0.0, direction.z)
	if planar.length_squared() < 0.0001:
		input.call("set_touch_move", Vector2.ZERO)
		return
	planar = planar.normalized()
	var basis := Basis(Vector3.UP, float(camera.get("yaw")))
	var forward := -basis.z
	var right := basis.x
	input.call("set_touch_move", Vector2(planar.dot(right), -planar.dot(forward)))


func _assert_single_registration(level: Node, controller: Node) -> bool:
	var cells: Array[Vector2i] = controller.get_streamed_chunk_cells()
	var chunk := controller.get_streamed_chunk(CLEARING_CELL) as Node3D
	var root_chunks := level.get_node_or_null("RuntimeChunks") as Node3D
	var matching := 0
	for area in get_nodes_in_group(&"first_steps_section_checkpoints"):
		if area is Area3D and String(area.get_meta("checkpoint_id", "")) == CHECKPOINT_ID:
			matching += 1
	var bound: Dictionary = controller.get("_bound_checkpoint_areas")
	var bound_matching := 0
	for area in bound:
		if is_instance_valid(area) and String(area.get_meta("checkpoint_id", "")) == CHECKPOINT_ID:
			bound_matching += 1
	var okay := cells.size() == 1 and cells.has(CLEARING_CELL) and chunk != null \
		and root_chunks != null and root_chunks.get_child_count() == 1 \
		and matching == 1 and bound_matching == 1
	_check(okay, "streamed cell list, scene nodes, and checkpoint registration contain no duplicates")
	return okay


func _count_clearing_checkpoints() -> int:
	var count := 0
	for area in get_nodes_in_group(&"first_steps_section_checkpoints"):
		if area is Area3D and String(area.get_meta("checkpoint_id", "")) == CHECKPOINT_ID:
			count += 1
	return count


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
	var error := image.save_png(_capture_path)
	_check(error == OK, "rendered route capture saved to %s" % _capture_path)


func _ticks(count: int) -> void:
	for _frame in count:
		await physics_frame


func _check(condition: bool, description: String) -> bool:
	if condition:
		_passed += 1
		print("[PASS] ", description)
	else:
		_failed += 1
		printerr("[FAIL] ", description)
	return condition


func _finish() -> void:
	print("=== First Steps streamed clearing: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _check_retreat(reached: bool, point: Vector2) -> void:
	_check(reached, "continuous return movement reaches supported waypoint %s" % str(point))
