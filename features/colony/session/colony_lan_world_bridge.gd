extends RefCounted

## Adapts admitted LAN peers to the loaded Valley's existing command authority.

const MAX_COORDINATE_M := 192.0
const MAX_GUEST_SPEED_MPS := 36.0
const MINIMUM_POSE_STEP_M := 0.55

var _world: ColonyWorld
var _streamer: WorldChunkStreamer
var _body_parent: Node3D
var _spawn: Transform3D
var _commands: ColonyCommandHost
var _guests: Dictionary[int, Dictionary] = {}
var _resident_source_cells: Array[Vector2i] = []


func _init(world: ColonyWorld, streamer: WorldChunkStreamer, body_parent: Node3D,
		spawn: Transform3D, worker_cells: Dictionary[StringName, Vector2i],
		resident_source_cells: Array[Vector2i]) -> void:
	_world = world
	_streamer = streamer
	_body_parent = body_parent
	_spawn = spawn
	_commands = ColonyCommandHost.new(world, worker_cells)
	_resident_source_cells.assign(resident_source_cells)


func connect_guest(peer_id: int, actor_id: StringName) -> Dictionary:
	if not is_instance_valid(_world) or not is_instance_valid(_body_parent):
		return {"ok": false, "reason": &"world_unavailable"}
	for existing: Dictionary in _guests.values():
		if existing.actor_id == actor_id:
			return {"ok": false, "reason": &"already_connected"}
	var body := CharacterBody3D.new()
	body.name = "LanGuestBody%d" % peer_id
	body.collision_layer = 0
	body.collision_mask = 0
	_body_parent.add_child(body)
	body.global_transform = _spawn
	var inventory := PlayerInventory.new()
	var hotbar := PlayerHotbar.new()
	if not _world.register_actor(actor_id, inventory, body, hotbar):
		body.queue_free()
		return {"ok": false, "reason": &"player_unavailable"}
	var cells := _interest_cells(body.global_position)
	var packet := _commands.connect_peer(peer_id, actor_id, cells)
	if packet.is_empty():
		_world.unregister_actor(actor_id)
		body.queue_free()
		return {"ok": false, "reason": &"peer_unauthorized"}
	_guests[peer_id] = {"actor_id": actor_id, "body": body, "cells": cells,
		"inventory": inventory, "hotbar": hotbar,
		"updated_at": Time.get_ticks_usec(), "needs_snapshot": false}
	_streamer.set_peer_interest(peer_id, body.global_position)
	return {"ok": true, "snapshot": packet}


func disconnect_guest(peer_id: int) -> void:
	var guest: Dictionary = _guests.get(peer_id, {})
	if guest.is_empty():
		return
	_guests.erase(peer_id)
	_commands.disconnect_peer(peer_id)
	if is_instance_valid(_streamer):
		_streamer.remove_peer_interest(peer_id)
	if is_instance_valid(_world):
		_world.unregister_actor(guest.actor_id)
	if is_instance_valid(guest.body):
		guest.body.queue_free()


func submit_guest_intent(peer_id: int, intent: Dictionary) -> Dictionary:
	return _commands.submit(peer_id, intent)


func guest_carried_item(peer_id: int) -> StringName:
	var guest: Dictionary = _guests.get(peer_id, {})
	if guest.is_empty():
		return &""
	var hotbar: PlayerHotbar = guest.hotbar
	var inventory: PlayerInventory = guest.inventory
	var item := hotbar.selected_item_id
	return item if inventory.get_quantity(item) > 0 else &""


func update_guest_pose(peer_id: int, pose: Transform3D) -> Transform3D:
	var guest: Dictionary = _guests.get(peer_id, {})
	if guest.is_empty():
		return _spawn
	var body: CharacterBody3D = guest.body
	if not is_instance_valid(body):
		return _spawn
	if not pose.is_finite() or pose.origin.abs().length() > MAX_COORDINATE_M:
		return body.global_transform
	var now := Time.get_ticks_usec()
	var elapsed := clampf(float(now - int(guest.updated_at)) / 1000000.0, 0.0, 0.45)
	var step := maxf(elapsed * MAX_GUEST_SPEED_MPS, MINIMUM_POSE_STEP_M)
	var position := body.global_position.move_toward(pose.origin, step)
	var yaw := pose.basis.orthonormalized().get_euler().y
	if not is_finite(yaw):
		return body.global_transform
	body.global_transform = Transform3D(Basis(Vector3.UP, yaw), position)
	guest.updated_at = now
	_streamer.set_peer_interest(peer_id, position)
	var cells := _interest_cells(position)
	if cells != guest.cells:
		guest.cells = cells
		guest.needs_snapshot = true
	return body.global_transform


func snapshot_for_guest(peer_id: int) -> Dictionary:
	var guest: Dictionary = _guests.get(peer_id, {})
	if guest.is_empty():
		return {}
	if bool(guest.needs_snapshot):
		guest.needs_snapshot = false
		return _commands.set_interest(peer_id, guest.cells)
	return _commands.snapshot_for_peer(peer_id)


func poll_guest(peer_id: int) -> Dictionary:
	var guest: Dictionary = _guests.get(peer_id, {})
	if guest.is_empty():
		return {}
	if bool(guest.needs_snapshot):
		return snapshot_for_guest(peer_id)
	return _commands.poll(peer_id)


func _interest_cells(position: Vector3) -> Array[Vector2i]:
	var cells := _streamer.interested_cells(position)
	for cell in _resident_source_cells:
		if not cells.has(cell):
			cells.append(cell)
	cells.sort()
	return cells
