extends SceneTree

## Two-region world streaming fixture. Run with:
## Godot --headless --path . --script res://tests/test_world_chunk_streaming.gd
## Add -- --eager to run the same two chunk scenes as an eager-load control.

const FIXTURE := "res://tests/fixtures/chunk_streaming/world_fixture.tscn"
const INDEX := "res://tests/fixtures/chunk_streaming/index.json"
const FAILURE := "res://tests/fixtures/chunk_streaming/chunks/failure_control.tscn"
const STREAMER_SCRIPT := "res://features/world_streaming/world_chunk_streamer.gd"

var _passed := 0
var _failed := 0
var _peak_chunks := 0
var _failure_seen := false
var _save_path := "user://chunk_stream_fixture_%s.cfg" % OS.get_process_id()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var fixture_scene := load(FIXTURE) as PackedScene
	_check(fixture_scene != null, "isolated fixture scene loads")
	if fixture_scene == null:
		quit(1)
		return
	var fixture := fixture_scene.instantiate() as Node3D
	root.add_child(fixture)
	await physics_frame
	var runner := fixture.get_node_or_null("ChibiRunner")
	var terrain := fixture.get_node_or_null("FixtureTerrain")
	_check(runner is CharacterBody3D and terrain != null,
		"fixture has the playable runner and continuous Terrain3D scene")
	_check(FileAccess.file_exists("res://tests/fixtures/chunk_streaming/terrain_data/terrain3d-01_00.res")
		and FileAccess.file_exists("res://tests/fixtures/chunk_streaming/terrain_data/terrain3d_00_00.res"),
		"fixture owns two adjacent Valley terrain regions")

	_check_cell_mapping()
	if _has_user_arg("--eager"):
		_save_fixture_state()
		_check_persistence_reopen()
		await _run_eager_control(fixture)
	else:
		await _run_streaming(fixture)

	print("WORLD_CHUNK_STREAMING %s: %d passed, %d failed" % ["PASS" if _failed == 0 else "FAIL", _passed, _failed])
	fixture.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)


func _check_cell_mapping() -> void:
	var script := load(STREAMER_SCRIPT)
	if script == null:
		_check(false, "WorldChunkStreamer script is available")
		return
	var probe = script.new()
	_check(probe.cell_for_position(Vector3(-0.001, 0, 0)) == Vector2i(-1, 0)
		and probe.cell_for_position(Vector3(0, 0, 0)) == Vector2i(0, 0)
		and probe.cell_for_position(Vector3(-64, 0, -64)) == Vector2i(-1, -1)
		and probe.cell_for_position(Vector3(64, 0, -64)) == Vector2i(1, -1),
		"cell mapping floors negative coordinates and assigns exact boundaries consistently")
	probe.free()


func _run_streaming(fixture: Node3D) -> void:
	var script := load(STREAMER_SCRIPT)
	if script == null:
		_check(false, "streamer script loads")
		return
	var chunk_root := fixture.get_node("ChunkRoot") as Node3D
	var paths := _fixture_paths()
	var streamer = script.new()
	streamer.load_distance = 72.0
	streamer.unload_distance = 150.0
	streamer.configure(chunk_root, paths, 64.0)
	fixture.add_child(streamer)
	var runner := fixture.get_node("ChibiRunner") as CharacterBody3D
	runner.set_collision_mask_value(2, true)
	var start_ms := Time.get_ticks_msec()
	streamer.update_interest(runner.global_position)
	var west_ready := await _wait_ready(streamer, Vector2i(-1, 0), 240, chunk_root)
	var first_ready_ms := Time.get_ticks_msec() - start_ms
	var first_stats: Dictionary = streamer.get_chunk_stats(Vector2i(-1, 0))
	_check(west_ready and streamer.get_chunk(Vector2i(-1, 0)) != null,
		"west chunk reaches ready state at the starting route")

	var east_ready := await _wait_ready(streamer, Vector2i(0, 0), 240, chunk_root)
	_check(east_ready, "east chunk is ready before the runner reaches the boundary")
	await _exercise_route(runner as ParkourController, streamer)

	_sample_peak(chunk_root)

	_save_fixture_state()
	streamer.update_interest(Vector3(512, 0, 512))
	await _ticks(6)
	_check(chunk_root.get_child_count() == 0,
		"leaving the fixture radius retires transient gameplay chunk nodes")
	streamer.update_interest(Vector3(-0.5, 0, 32))
	var reopened_west_ready := await _wait_ready(streamer, Vector2i(-1, 0), 240, chunk_root)
	_check(reopened_west_ready and _check_persistence_reopen(streamer.get_chunk(Vector2i(-1, 0))),
		"reentering rebuilds the saved edit and applies the tombstone and world clock")

	# An unavailable adjacent scene must not evict the last known safe route.
	var failure_paths := {Vector2i(0, 0): paths[Vector2i(0, 0)], Vector2i(1, 0): FAILURE}
	var failure_root := Node3D.new()
	failure_root.name = "FailureChunkRoot"
	fixture.add_child(failure_root)
	var failure_streamer = script.new()
	failure_streamer.load_distance = 72.0
	failure_streamer.unload_distance = 180.0
	fixture.add_child(failure_streamer)
	failure_streamer.configure(failure_root, failure_paths, 64.0)
	failure_streamer.chunk_failed.connect(_on_chunk_failed)
	failure_streamer.update_interest(Vector3(4, 0, 20))
	var safe_ready := await _wait_ready(failure_streamer, Vector2i(0, 0), 240, failure_root)
	failure_streamer.update_interest(Vector3(68, 0, 20))
	var failure_seen := await _wait_failure(240)
	_check(safe_ready and failure_seen and failure_streamer.is_chunk_ready(Vector2i(0, 0))
		and failure_root.get_child_count() == 1,
		"failed neighbor request leaves the previous safe route active")
	_sample_peak(chunk_root)
	print("STREAMED_METRICS first_ready_ms=%d request_ms=%.2f attachment_ms=%.2f ready_ms=%.2f peak_live_chunks=%d" % [first_ready_ms, float(first_stats.get("request_ms", -1.0)), float(first_stats.get("attachment_ms", -1.0)), float(first_stats.get("ready_ms", -1.0)), _peak_chunks])
	failure_streamer.queue_free()
	streamer.queue_free()
	await process_frame


func _run_eager_control(fixture: Node3D) -> void:
	var chunk_root := fixture.get_node("ChunkRoot") as Node3D
	var start_ms := Time.get_ticks_msec()
	var eager_cells := [Vector2i(-1, 0), Vector2i(0, 0)]
	var eager_paths := _fixture_paths()
	for cell: Vector2i in eager_cells:
		var packed := load(eager_paths[cell]) as PackedScene
		if packed != null:
			var chunk := packed.instantiate() as Node3D
			chunk.position = Vector3(cell.x * 64.0, 0.0, cell.y * 64.0)
			chunk_root.add_child(chunk)
	var attachment_ms := Time.get_ticks_msec() - start_ms
	await physics_frame
	await physics_frame
	var ready_ms := Time.get_ticks_msec() - start_ms
	_sample_peak(chunk_root)
	_check(chunk_root.get_child_count() == 2, "eager control attaches the same two chunk scenes")
	_check(_has_chunk_collision(chunk_root, Vector3(-32, 8, 32))
		and _has_chunk_collision(chunk_root, Vector3(32, 8, 32)),
		"eager control collision is queryable on both fixture chunks")
	await _exercise_route(fixture.get_node("ChibiRunner") as ParkourController)
	print("EAGER_METRICS attachment_ms=%d ready_ms=%d peak_live_chunks=%d" % [attachment_ms, ready_ms, _peak_chunks])


func _exercise_route(runner: ParkourController, streamer: Node = null) -> void:
	# Use the chunk-box collision; the terrain remains resident below the route.
	runner.collision_mask = 2
	runner.global_position = Vector3(-4, 4.15, 32)
	runner.velocity = Vector3.ZERO
	runner.camera_ctrl.yaw = 0.0
	await _ticks(16)
	_check(runner.is_on_floor(), "playable runner lands on chunk collision")
	if not runner.is_on_floor():
		return
	var frames: Array[float] = []
	var last_frame: Array[int] = [Time.get_ticks_usec()]
	var collect_interval := func() -> void:
		var now := Time.get_ticks_usec()
		frames.append(float(now - last_frame[0]) / 1000.0)
		last_frame[0] = now
	process_frame.connect(collect_interval)
	var east := await _walk_to_x(runner, streamer, &"move_right", 3.0, 0.7)
	process_frame.disconnect(collect_interval)
	if east:
		await _capture_boundary()
	last_frame[0] = Time.get_ticks_usec()
	process_frame.connect(collect_interval)
	var west := await _walk_to_x(runner, streamer, &"move_left", -3.0, 1.0)
	process_frame.disconnect(collect_interval)
	_check(east and west, "runner walks east and runs west with floor contact across x=0")
	if not frames.is_empty():
		frames.sort()
		print("ROUTE_METRICS frames=%d p95_ms=%.2f p99_ms=%.2f max_ms=%.2f" % [
			frames.size(), frames[int((frames.size() - 1) * 0.95)],
			frames[int((frames.size() - 1) * 0.99)], frames.back()])


func _walk_to_x(runner: ParkourController, streamer: Node, action: StringName, target: float, strength: float) -> bool:
	Input.action_press(action, strength)
	var reached := false
	for _tick in range(240):
		await physics_frame
		if streamer != null:
			streamer.update_interest(runner.global_position)
		if not runner.is_on_floor():
			break
		var rightward := action == &"move_right"
		if (rightward and runner.global_position.x >= target) or (not rightward and runner.global_position.x <= target):
			reached = true
			break
	Input.action_release(action)
	return reached


func _capture_boundary() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			_check(image.save_png(argument.trim_prefix("--capture=")) == OK,
				"saved the boundary camera capture")
			return


func _save_fixture_state() -> void:
	var save := ConfigFile.new()
	save.set_value("world", "tick", 100)
	save.set_value("records", "placed/stable-lantern-01", {"kind": "lantern", "cell_x": -1, "cell_z": 0, "placed_at": 80})
	save.set_value("records", "deleted/stable-stone-02", {"deleted_at": 92})
	_check(save.save(_save_path) == OK, "fixture edit, tombstone and simple clock save to disk")


func _check_persistence_reopen(chunk: Node3D = null) -> bool:
	var reopened := ConfigFile.new()
	var load_error := reopened.load(_save_path)
	var placement: Dictionary = reopened.get_value("records", "placed/stable-lantern-01", {})
	var tombstone: Dictionary = reopened.get_value("records", "deleted/stable-stone-02", {})
	var restored: bool = (load_error == OK and reopened.get_value("world", "tick", 0) == 100
		and placement.get("kind") == "lantern" and int(placement.get("cell_x", 99)) == -1
		and int(tombstone.get("deleted_at", 0)) == 92)
	_check(restored, "reopening fixture save preserves stable edit, tombstone and simple world clock")
	if restored and chunk != null:
		var stone := chunk.get_node_or_null("AuthoredStone")
		restored = stone != null and stone.get_meta("object_id") == "stable-stone-02"
		if restored:
			stone.free()
			var lantern := Marker3D.new()
			lantern.name = "SavedLantern"
			lantern.set_meta("object_id", "stable-lantern-01")
			lantern.set_meta("age_ticks", int(reopened.get_value("world", "tick")) - int(placement["placed_at"]))
			chunk.add_child(lantern)
			restored = lantern.get_meta("age_ticks") == 20 and not chunk.has_node("AuthoredStone")
	if FileAccess.file_exists(_save_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path))
	return restored


func _wait_ready(streamer: Object, cell: Vector2i, max_frames: int, chunk_root: Node) -> bool:
	for _frame in range(max_frames):
		await physics_frame
		_sample_peak(chunk_root)
		if streamer.is_chunk_ready(cell):
			return true
	return false


func _wait_failure(max_frames: int) -> bool:
	for _frame in range(max_frames):
		await process_frame
		if _failure_seen:
			return true
	return false


func _fixture_paths() -> Dictionary:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var chunks: Dictionary = index["gameplay_chunks"]
	return {
		Vector2i(-1, 0): INDEX.get_base_dir().path_join(chunks["-1,0"]),
		Vector2i(0, 0): INDEX.get_base_dir().path_join(chunks["0,0"]),
	}


func _on_chunk_failed(cell: Vector2i, _reason: String) -> void:
	if cell == Vector2i(1, 0):
		_failure_seen = true


func _has_chunk_collision(chunk_root: Node3D, origin: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(origin, origin + Vector3.DOWN * 12.0)
	query.collision_mask = 2
	var hit: Dictionary = chunk_root.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider") is StaticBody3D


func _sample_peak(chunk_root: Node) -> void:
	_peak_chunks = maxi(_peak_chunks, chunk_root.get_child_count())


func _ticks(count: int) -> void:
	for _i in range(count):
		await physics_frame


func _has_user_arg(value: String) -> bool:
	return value in OS.get_cmdline_user_args()


func _check(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("PASS: ", label)
	else:
		_failed += 1
		push_error("FAIL: " + label)
