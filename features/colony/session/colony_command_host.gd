class_name ColonyCommandHost
extends RefCounted

## Trusted transport adapter for a single ColonyWorld. The transport owns peer
## authentication, current interest selection, and delivery of these packets.

const PROTOCOL_VERSION := 1
const MAX_REQUEST_ID_LENGTH := 96


class PeerSession:
	var actor_id: StringName
	var epoch: int
	var revision := 0
	var cells: Array[Vector2i] = []
	var advertised: Dictionary = {}


var _world: ColonyWorld
var _worker_cells: Dictionary[StringName, Vector2i] = {}
var _peers: Dictionary[int, PeerSession] = {}
static var _next_epoch := 1


func _init(world: ColonyWorld, worker_cells: Dictionary[StringName, Vector2i] = {}) -> void:
	_world = world
	_worker_cells.assign(worker_cells)


## Called by the trusted transport after mapping the peer to its saved player.
func connect_peer(peer_id: int, actor_id: StringName, cells: Array[Vector2i]) -> Dictionary:
	if peer_id <= 0 or _peers.has(peer_id) or _world.private_player_snapshot(actor_id).is_empty():
		return {}
	for connected: PeerSession in _peers.values():
		if connected.actor_id == actor_id:
			return {}
	var session := PeerSession.new()
	session.actor_id = actor_id
	session.epoch = _next_epoch
	_next_epoch += 1
	_peers[peer_id] = session
	return set_interest(peer_id, cells)


func disconnect_peer(peer_id: int) -> void:
	_peers.erase(peer_id)


## The authority supplies the interest set separately from gameplay intents.
func set_interest(peer_id: int, cells: Array[Vector2i]) -> Dictionary:
	var session := _peers.get(peer_id) as PeerSession
	if session == null:
		return {}
	session.cells.clear()
	for cell: Vector2i in cells:
		if not session.cells.has(cell):
			session.cells.append(cell)
	session.cells.sort()
	return snapshot_for_peer(peer_id)


func submit(peer_id: int, intent: Dictionary) -> Dictionary:
	var session := _peers.get(peer_id) as PeerSession
	if session == null or _world.private_player_snapshot(session.actor_id).is_empty():
		return _rejected(&"peer_unauthorized")
	if intent.get("version", 0) != PROTOCOL_VERSION or intent.get("epoch", 0) != session.epoch:
		return _rejected(&"session_stale")
	var request_id := _read_id(intent.get("request_id"))
	if request_id.is_empty() or "/" in String(request_id) or ":" in String(request_id):
		return _rejected(&"request_invalid")
	var revision: Variant = intent.get("inventory_revision", -1)
	match intent.get("command"):
		&"pickup":
			var source_id := _read_id(intent.get("source_id"))
			if not source_id.is_empty() and revision is int and revision >= 0:
				return _world.request_pickup(session.actor_id, request_id, source_id, revision)
		&"place":
			var item_id := _read_id(intent.get("item_id"))
			var target: Variant = intent.get("target")
			if not item_id.is_empty() and revision is int and revision >= 0 and target is Vector3 and target.is_finite():
				return _world.request_placement(session.actor_id, request_id, item_id, target, revision).to_dictionary()
		&"order":
			var worker_id := _read_id(intent.get("worker_id"))
			var bin_id := _read_id(intent.get("bin_id"))
			if not worker_id.is_empty() and not bin_id.is_empty():
				return _world.request_gather_order(session.actor_id, request_id, worker_id, bin_id).to_dictionary()
		&"cancel":
			var job_id := _read_id(intent.get("job_id"))
			if not job_id.is_empty():
				return _world.request_cancel_job(session.actor_id, request_id, job_id).to_dictionary()
		&"discover_lookout_traveller":
			if intent.has("target") or intent.has("traveller_id"):
				return _rejected(&"request_invalid")
			return _world.request_discover_lookout_traveller(session.actor_id, request_id)
		&"withdraw_fern_wood":
			if intent.has("target") or intent.has("item_id") or intent.has("count"):
				return _rejected(&"request_invalid")
			var bin_id := _read_id(intent.get("bin_id"))
			if not bin_id.is_empty():
				return _world.request_withdraw_fern_wood(session.actor_id, request_id, bin_id)
		&"build_lookout_bench":
			if intent.has("target") or intent.has("item_id") or intent.has("bin_id"):
				return _rejected(&"request_invalid")
			return _world.request_build_lookout_bench(session.actor_id, request_id)
		&"hotbar":
			var operation := _read_id(intent.get("operation"))
			var slot: Variant = intent.get("slot")
			var item_id := _read_id(intent.get("item_id", ""))
			if not operation.is_empty() and slot is int:
				return _world.request_hotbar_change(session.actor_id, request_id, operation, slot, item_id)
	return _rejected(&"request_invalid")


func snapshot_for_peer(peer_id: int) -> Dictionary:
	var session := _peers.get(peer_id) as PeerSession
	if session == null:
		return {}
	var state := _scoped_state(session)
	if state != session.advertised:
		session.revision += 1
		session.advertised = state
	return _packet(session, &"snapshot", -1, state)


## Ordered patches replace only changed sections; dropped patches require a snapshot.
func poll(peer_id: int) -> Dictionary:
	var session := _peers.get(peer_id) as PeerSession
	if session == null:
		return {}
	var state := _scoped_state(session)
	var changes := {}
	for key: String in state:
		if state[key] != session.advertised.get(key):
			changes[key] = state[key]
	if changes.is_empty():
		return {}
	var base_revision := session.revision
	session.revision += 1
	session.advertised = state
	return _packet(session, &"patch", base_revision, changes)


func _scoped_state(session: PeerSession) -> Dictionary:
	var world_cells := {}
	for cell: Vector2i in session.cells:
		var placements := _world.placements_for_cell(cell)
		var bins := {}
		for record: Dictionary in placements:
			if record.definition_id == &"colony.supply_bin":
				var object_id := StringName(record.object_id)
				bins[object_id] = _world.get_bin_delivered_count(object_id)
		var jobs := {}
		var gather_patch_stock := {}
		for worker_id: StringName in _worker_cells:
			if _worker_cells[worker_id] != cell:
				continue
			var patch_stock := _world.gather_worker_patch_stock(worker_id)
			if patch_stock >= 0:
				gather_patch_stock[worker_id] = patch_stock
			var job := _world.gather_job_for_worker(worker_id)
			if not job.is_empty():
				jobs[worker_id] = job
		world_cells[cell] = {
			"placements": placements,
			"sources": _world.pickup_sources_for_cell(cell),
			"bin_counts": bins,
			"jobs": jobs,
			"gather_patch_stock": gather_patch_stock,
		}
	return {
		"tick": _world.world_clock_tick,
		"cells": world_cells,
		"player": _world.private_player_snapshot(session.actor_id),
		"lookout_traveller_stage": _world.lookout_traveller_stage(),
		"lookout_bench": _world.lookout_bench_snapshot(),
	}


func _packet(session: PeerSession, kind: StringName, base_revision: int, state: Dictionary) -> Dictionary:
	return {
		"version": PROTOCOL_VERSION,
		"epoch": session.epoch,
		"kind": kind,
		"base_revision": base_revision,
		"revision": session.revision,
		"state": state.duplicate(true),
	}


func _read_id(value: Variant) -> StringName:
	if (value is String or value is StringName) and String(value).length() <= MAX_REQUEST_ID_LENGTH:
		return StringName(value)
	return &""


func _rejected(reason: StringName) -> Dictionary:
	return {"ok": false, "reason": reason}
