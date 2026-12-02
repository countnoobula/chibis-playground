class_name WorldChunkStreamer
extends Node

signal chunk_activated(cell: Vector2i, chunk: Node3D)
signal chunk_retiring(cell: Vector2i, chunk: Node3D)
signal chunk_failed(cell: Vector2i, reason: String)

const DEFAULT_CELL_SIZE := 64.0

var load_distance: float = 96.0
var unload_distance: float = 128.0

var _chunk_root: Node3D
var _scene_paths: Dictionary = {}
var _cell_size: float = DEFAULT_CELL_SIZE
var _tree: SceneTree
var _has_interest := false
var _records: Dictionary = {}
var _failed_cells: Dictionary = {}
var _attach_queue: Array[Vector2i] = []
var _waiting_for_physics: Array[Vector2i] = []
var _peer_positions: Dictionary[int, Vector3] = {}
var _connected := false


## Configure the transient scene view. Durable world data remains with the caller.
func configure(chunk_root: Node3D, scene_paths: Dictionary, cell_size: float = DEFAULT_CELL_SIZE) -> void:
	_discard_pending_requests()
	_release_owned_chunks()
	_disconnect_tree()
	_chunk_root = chunk_root
	_scene_paths = scene_paths.duplicate()
	_cell_size = maxf(cell_size, 0.001)
	_tree = chunk_root.get_tree() if is_instance_valid(chunk_root) else null
	_records.clear()
	_failed_cells.clear()
	_attach_queue.clear()
	_waiting_for_physics.clear()
	_peer_positions.clear()
	_has_interest = false
	if _tree != null:
		_tree.process_frame.connect(_on_process_frame)
		_tree.physics_frame.connect(_on_physics_frame)
		_connected = true


func update_interest(world_position: Vector3) -> void:
	_has_interest = true
	if not is_instance_valid(_chunk_root) or _tree == null:
		return

	var position_cell := cell_for_position(world_position)
	var desired_now: Dictionary = {}
	for cell_variant in _scene_paths:
		if not (cell_variant is Vector2i):
			continue
		var cell: Vector2i = cell_variant
		var record: Dictionary = _records.get(cell, {})
		var distance := _distance_to_cell(world_position, cell)
		for peer_position: Vector3 in _peer_positions.values():
			distance = minf(distance, _distance_to_cell(peer_position, cell))
		var desired := distance <= load_distance
		if record.get("state", "") in ["requested", "queued", "attaching", "waiting_physics", "ready"]:
			desired = distance <= unload_distance
		if cell == position_cell and distance <= maxf(load_distance, _cell_size):
			desired = true
		if desired:
			desired_now[cell] = true
			if record.is_empty():
				_request_cell(cell)
			elif record.get("state") == "failed":
				pass # A failed request is not retried until the cell leaves interest.
			else:
				record["wanted"] = true
				_records[cell] = record
		else:
			_retire_if_present(cell)
			if _records.get(cell, {}).get("state", "") in ["requested", "queued"]:
				_records[cell]["wanted"] = false

	for cell in _failed_cells.keys():
		if not desired_now.has(cell):
			_failed_cells.erase(cell)
			if _records.get(cell, {}).get("state") == "failed":
				_records.erase(cell)


func set_peer_interest(peer_id: int, position: Vector3) -> void:
	if position.is_finite():
		_peer_positions[peer_id] = position


func remove_peer_interest(peer_id: int) -> void:
	_peer_positions.erase(peer_id)


func interested_cells(position: Vector3) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for cell: Vector2i in _scene_paths:
		if _distance_to_cell(position, cell) <= unload_distance:
			cells.append(cell)
	return cells


func cell_for_position(world_position: Vector3) -> Vector2i:
	return Vector2i(floori(world_position.x / _cell_size), floori(world_position.z / _cell_size))


func is_chunk_ready(cell: Vector2i) -> bool:
	return _records.get(cell, {}).get("state", "") == "ready"


func get_chunk(cell: Vector2i) -> Node3D:
	var record: Dictionary = _records.get(cell, {})
	if record.get("state", "") != "ready":
		return null
	var chunk: Node3D = record.get("chunk")
	return chunk if is_instance_valid(chunk) else null


## request_ms is threaded-load time, attachment_ms is main-thread instantiate+attach
## time, and ready_ms is total time through a completed physics step.
func get_chunk_stats(cell: Vector2i) -> Dictionary:
	var record: Dictionary = _records.get(cell, {})
	if record.is_empty():
		return {}
	return {
		"request_ms": record.get("request_ms", -1.0),
		"attachment_ms": record.get("attachment_ms", -1.0),
		"ready_ms": record.get("ready_ms", -1.0),
	}


func _request_cell(cell: Vector2i) -> void:
	var path_value: Variant = _scene_paths.get(cell)
	if not (path_value is String) or path_value.is_empty():
		_fail_cell(cell, "No scene path configured for cell %s." % cell)
		return
	var path: String = path_value
	var started := Time.get_ticks_usec()
	var err := ResourceLoader.load_threaded_request(path, "PackedScene")
	if err != OK:
		_fail_cell(cell, "Threaded request failed for %s (error %d)." % [path, err])
		return
	_records[cell] = {
		"state": "requested",
		"path": path,
		"started_usec": started,
		"request_ms": -1.0,
		"attachment_ms": -1.0,
		"ready_ms": -1.0,
		"wanted": true,
	}


func _on_process_frame() -> void:
	if not _has_interest or not is_instance_valid(_chunk_root):
		return
	_poll_requests()
	_attach_one_queued_chunk()


func _poll_requests() -> void:
	for cell_variant in _records.keys():
		var cell: Vector2i = cell_variant
		var record: Dictionary = _records.get(cell, {})
		if record.get("state", "") != "requested":
			continue
		var path: String = record["path"]
		var status := ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var resource := ResourceLoader.load_threaded_get(path)
			record["request_ms"] = _elapsed_ms(record["started_usec"])
			if not record.get("wanted", false):
				_records.erase(cell)
				continue
			if not (resource is PackedScene):
				_fail_cell(cell, "Loaded resource is not a PackedScene: %s" % path)
				continue
			record["packed_scene"] = resource
			record["state"] = "queued"
			_records[cell] = record
			if not _attach_queue.has(cell):
				_attach_queue.append(cell)
		elif status == ResourceLoader.THREAD_LOAD_FAILED or status == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			if status == ResourceLoader.THREAD_LOAD_FAILED:
				ResourceLoader.load_threaded_get(path)
			if not record.get("wanted", false):
				_records.erase(cell)
				continue
			_fail_cell(cell, "Threaded load failed for %s (status %d)." % [path, status])


func _attach_one_queued_chunk() -> void:
	while not _attach_queue.is_empty():
		var cell: Vector2i = _attach_queue.pop_front()
		var record: Dictionary = _records.get(cell, {})
		if record.get("state", "") != "queued":
			continue
		if not record.get("wanted", false):
			_records.erase(cell)
			continue
		var started := Time.get_ticks_usec()
		record["state"] = "attaching"
		var packed_scene: PackedScene = record.get("packed_scene")
		var instance := packed_scene.instantiate() if packed_scene != null else null
		if not (instance is Node3D):
			if is_instance_valid(instance):
				instance.queue_free()
			_fail_cell(cell, "Chunk root must be a Node3D.")
			return
		var chunk: Node3D = instance
		chunk.position = Vector3(float(cell.x) * _cell_size, 0.0, float(cell.y) * _cell_size)
		record["chunk"] = chunk
		_chunk_root.add_child(chunk)
		if _records.get(cell, {}).get("chunk") != chunk:
			return
		record["attachment_ms"] = float(Time.get_ticks_usec() - started) / 1000.0
		record["state"] = "waiting_physics"
		record["physics_frames_waited"] = 0
		_records[cell] = record
		if not _waiting_for_physics.has(cell):
			_waiting_for_physics.append(cell)
		return # One scene attachment per rendered frame.


func _on_physics_frame() -> void:
	if not is_instance_valid(_chunk_root):
		return
	var ready_cells := _waiting_for_physics.duplicate()
	_waiting_for_physics.clear()
	for cell in ready_cells:
		var record: Dictionary = _records.get(cell, {})
		if record.get("state", "") != "waiting_physics":
			continue
		record["physics_frames_waited"] = int(record.get("physics_frames_waited", 0)) + 1
		if record["physics_frames_waited"] < 2:
			_records[cell] = record
			_waiting_for_physics.append(cell)
			continue
		var chunk: Node3D = record.get("chunk")
		if not is_instance_valid(chunk):
			_fail_cell(cell, "Chunk was removed before physics readiness.")
			continue
		record["state"] = "ready"
		record["ready_ms"] = _elapsed_ms(record["started_usec"])
		_records[cell] = record
		chunk_activated.emit(cell, chunk)


func _retire_if_present(cell: Vector2i) -> void:
	var record: Dictionary = _records.get(cell, {})
	if record.get("state", "") not in ["ready", "waiting_physics", "attaching"]:
		return
	var chunk: Node3D = record.get("chunk")
	_records.erase(cell)
	_waiting_for_physics.erase(cell)
	if is_instance_valid(chunk):
		chunk_retiring.emit(cell, chunk)
		if is_instance_valid(chunk):
			chunk.queue_free()


func _fail_cell(cell: Vector2i, reason: String) -> void:
	var record: Dictionary = _records.get(cell, {})
	var chunk: Node3D = record.get("chunk")
	if is_instance_valid(chunk):
		chunk.queue_free()
	_records.erase(cell)
	_attach_queue.erase(cell)
	_waiting_for_physics.erase(cell)
	if _failed_cells.has(cell):
		return
	_failed_cells[cell] = true
	_records[cell] = {"state": "failed", "request_ms": record.get("request_ms", -1.0), "attachment_ms": record.get("attachment_ms", -1.0), "ready_ms": -1.0}
	chunk_failed.emit(cell, reason)


func _distance_to_cell(position: Vector3, cell: Vector2i) -> float:
	var center_x := (float(cell.x) + 0.5) * _cell_size
	var center_z := (float(cell.y) + 0.5) * _cell_size
	return Vector2(position.x - center_x, position.z - center_z).length()


func _elapsed_ms(started_usec: int) -> float:
	return float(Time.get_ticks_usec() - started_usec) / 1000.0


func _disconnect_tree() -> void:
	if _connected and is_instance_valid(_tree):
		if _tree.process_frame.is_connected(_on_process_frame):
			_tree.process_frame.disconnect(_on_process_frame)
		if _tree.physics_frame.is_connected(_on_physics_frame):
			_tree.physics_frame.disconnect(_on_physics_frame)
	_connected = false


func _release_owned_chunks() -> void:
	var old_records := _records
	_records = {}
	for cell_variant in old_records.keys():
		var cell: Vector2i = cell_variant
		var record: Dictionary = old_records[cell]
		var chunk: Node3D = record.get("chunk")
		if is_instance_valid(chunk):
			chunk_retiring.emit(cell, chunk)
			if is_instance_valid(chunk):
				chunk.queue_free()
	_attach_queue.clear()
	_waiting_for_physics.clear()


func _exit_tree() -> void:
	_discard_pending_requests()
	_release_owned_chunks()
	_disconnect_tree()


func _discard_pending_requests() -> void:
	var paths: Array[String] = []
	for record: Dictionary in _records.values():
		if record.get("state", "") == "requested":
			paths.append(record["path"])
	if not paths.is_empty() and is_instance_valid(_tree):
		_drain_requests(_tree, paths)


static func _drain_requests(tree: SceneTree, paths: Array[String]) -> void:
	# Each request has a corresponding get, including cells that use the same scene.
	# The drain lives with the tree so releasing a world never waits on its I/O.
	while not paths.is_empty():
		for index in range(paths.size() - 1, -1, -1):
			var path := paths[index]
			var status := ResourceLoader.load_threaded_get_status(path)
			if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			if status != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				ResourceLoader.load_threaded_get(path)
			paths.remove_at(index)
		if not paths.is_empty():
			await tree.process_frame
