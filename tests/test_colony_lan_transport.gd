extends SceneTree

const RuntimeScript := preload("res://features/colony/session/colony_lan_runtime.gd")
const TEST_PORT := 24779
const IDENTITY_TEST_PATH := "user://test-colony-lan-identity.bin"
const SECOND_IDENTITY_TEST_PATH := "user://test-colony-lan-identity-second.bin"


class FakeWorldBridge:
	extends RefCounted

	var actor_by_peer: Dictionary[int, StringName] = {}
	var connect_count := 0
	var disconnect_count := 0
	var last_intent: Dictionary = {}
	var last_pose := Transform3D.IDENTITY
	var last_actor_id: StringName = &""
	var carried_item: StringName = &"branch_wood"
	var revision := 0
	var tick := 0
	var pending_packet: Dictionary = {}

	func connect_guest(peer_id: int, actor_id: StringName) -> Dictionary:
		connect_count += 1
		last_actor_id = actor_id
		actor_by_peer[peer_id] = actor_id
		revision = 0
		tick = 0
		return {"ok": true, "snapshot": _snapshot(actor_id)}

	func disconnect_guest(peer_id: int) -> void:
		disconnect_count += 1
		actor_by_peer.erase(peer_id)

	func submit_guest_intent(peer_id: int, intent: Dictionary) -> Dictionary:
		last_intent = intent.duplicate(true)
		return {"ok": true, "reason": &"accepted", "actor_id": actor_by_peer.get(peer_id, &"")}

	func update_guest_pose(peer_id: int, pose: Transform3D) -> Transform3D:
		last_pose = pose
		return Transform3D(Basis(Vector3.UP, 0.25), pose.origin)

	func guest_carried_item(_peer_id: int) -> StringName:
		return carried_item

	func snapshot_for_guest(peer_id: int) -> Dictionary:
		return _snapshot(actor_by_peer.get(peer_id, &""))

	func poll_guest(_peer_id: int) -> Dictionary:
		var packet := pending_packet
		pending_packet = {}
		return packet

	func queue_tick() -> void:
		var base := revision
		revision += 1
		tick += 1
		pending_packet = _patch(base, revision)

	func queue_gap() -> void:
		revision += 4
		tick += 1
		pending_packet = _patch(revision - 3, revision)

	func _snapshot(actor_id: StringName) -> Dictionary:
		return {
			"version": 1,
			"epoch": 7,
			"kind": &"snapshot",
			"base_revision": -1,
			"revision": revision,
			"state": {
				"tick": tick,
				"cells": {
					Vector2i.ZERO: {
						"placements": [{
							"object_id": &"object:host_profile:fern-bin",
							"bin_id": &"object:host_profile:fern-bin",
							"actor_id": &"host_profile",
						}],
						"sources": [],
						"bin_counts": {},
						"jobs": {},
					},
				},
				"player": {
					"inventory": {"version": 1, "revision": 0, "quantities": {}},
					"progression": {"player_id": actor_id},
				},
				"lookout_traveller_stage": &"undiscovered",
				"lookout_bench": {"actor_id": &"host_profile"},
			},
		}

	func _patch(base_revision: int, packet_revision: int) -> Dictionary:
		return {
			"version": 1,
			"epoch": 7,
			"kind": &"patch",
			"base_revision": base_revision,
			"revision": packet_revision,
			"state": {"tick": tick},
		}


var _passed := 0
var _failed := 0
var _observed_guest: ColonyLanRuntime
var _observed_second_guest: ColonyLanRuntime
var _join_ready_count := 0
var _host_pose_peer := 0
var _host_pose_item: StringName = &""
var _guest_pose_peer := 0
var _guest_pose_item: StringName = &""
var _state_signal_tick := -1
var _saw_reconnecting := false
var _guest_last_state: StringName = &""
var _guest_last_reason: StringName = &""
var _second_guest_last_state: StringName = &""
var _second_guest_last_reason: StringName = &""
var _host_listener_available := false
var _host_availability_events := 0
var _results: Array[Dictionary] = []


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", description)
	else:
		_failed += 1
		printerr("[FAIL] ", description)


func _run() -> void:
	_remove_identity_file()
	_remove_second_identity_file()
	var host_scope := Node.new()
	host_scope.name = "HostRpcRoot"
	root.add_child(host_scope)
	var host_api := SceneMultiplayer.new()
	set_multiplayer(host_api, host_scope.get_path())
	var guest_scope := Node.new()
	guest_scope.name = "GuestRpcRoot"
	root.add_child(guest_scope)
	var guest_api := SceneMultiplayer.new()
	set_multiplayer(guest_api, guest_scope.get_path())
	var second_guest_scope := Node.new()
	second_guest_scope.name = "SecondGuestRpcRoot"
	root.add_child(second_guest_scope)
	var second_guest_api := SceneMultiplayer.new()
	set_multiplayer(second_guest_api, second_guest_scope.get_path())

	var bridge := FakeWorldBridge.new()
	var host: ColonyLanRuntime = RuntimeScript.new()
	host.name = "ColonyLan"
	host_scope.add_child(host, true)
	var guest: ColonyLanRuntime = RuntimeScript.new()
	guest.name = "ColonyLan"
	guest.identity_path_override = IDENTITY_TEST_PATH
	guest_scope.add_child(guest, true)
	var second_guest: ColonyLanRuntime = RuntimeScript.new()
	second_guest.name = "ColonyLan"
	second_guest.identity_path_override = SECOND_IDENTITY_TEST_PATH
	second_guest_scope.add_child(second_guest, true)
	_observed_guest = guest
	_observed_second_guest = second_guest
	host.host_availability_changed.connect(_on_host_availability_changed)
	host.remote_pose.connect(_on_host_pose)
	guest.remote_pose.connect(_on_guest_pose)
	guest.join_ready.connect(_on_join_ready)
	guest.guest_result.connect(_on_guest_result)
	guest.connection_state_changed.connect(_on_guest_connection_state)
	guest.state_packet_received.connect(_on_state_packet_received)
	second_guest.connection_state_changed.connect(_on_second_guest_connection_state)

	var blocker := ENetMultiplayerPeer.new()
	var blocker_error := blocker.create_server(TEST_PORT, ColonyLanRuntime.MAX_PEERS,
		ColonyLanRuntime.CHANNEL_COUNT)
	_check(blocker_error == OK, "A temporary listener occupies the test port")
	var host_error := host.host(bridge, TEST_PORT)
	_check(host_error != OK and not host.is_host() and host.host_mode == &"private",
		"Play keeps its Private host request when the LAN port is temporarily unavailable")
	blocker.close()
	var listener_retried := await _wait_for(func() -> bool:
		return host.is_host() and _host_listener_available, 360)
	_check(listener_retried and _host_availability_events == 1 and host.host_mode == &"private",
		"The same Valley listener becomes available after the port frees, without another host action")
	var join_error := guest.join("127.0.0.1", TEST_PORT)
	_check(join_error == OK and guest.is_guest(),
		"Explicit IP join begins while the host is Private")
	var refused_private_condition := func() -> bool:
		return _guest_last_state == &"failed" and _guest_last_reason == &"host_private"
	var refused_private := await _wait_for(refused_private_condition, 120)
	_check(refused_private and bridge.connect_count == 0 and guest.guest_snapshot().is_empty(),
		"Private refuses a new guest before the world bridge creates an actor or sends a snapshot")
	_check(host.set_host_mode(&"public"), "Host can explicitly open the Valley to one guest")
	_check(guest.join("127.0.0.1", TEST_PORT) == OK,
		"A refused guest can retry its IP join after the host opens the Valley")
	var connected := await _wait_for(func() -> bool: return guest.connection_state == &"connected", 240)
	_check(connected and _join_ready_count == 1 and not guest.guest_actor_id.is_empty(),
		"Public join readiness waits for the authenticated host snapshot")
	var first_actor_id := guest.guest_actor_id
	var token_bytes := FileAccess.get_file_as_bytes(IDENTITY_TEST_PATH)
	_check(token_bytes.size() == 32 and first_actor_id.begins_with("guest:"),
		"Client persists a cryptographic-length token and host derives its stable actor ID")
	_check(bridge.connect_count == 1,
		"Only an admitted Public guest reaches the world bridge and requests a snapshot")

	var second_join_error := second_guest.join("127.0.0.1", TEST_PORT)
	var refused_full_condition := func() -> bool:
		return _second_guest_last_state == &"failed" and _second_guest_last_reason == &"valley_full"
	var refused_full := await _wait_for(refused_full_condition, 120)
	_check(second_join_error == OK and refused_full and bridge.connect_count == 1,
		"A second IP guest receives Valley full before the world bridge or another snapshot")
	_check(host.set_host_mode(&"private") and host.is_host(),
		"Switching a live Valley to Private keeps the host authority running")
	var private_kick_condition := func() -> bool:
		return _guest_last_state == &"failed" and _guest_last_reason == &"host_private"
	var private_kick := await _wait_for(private_kick_condition, 120)
	_check(private_kick and guest.is_guest() and guest.connection_state == &"failed"
		and guest.get("_reconnect_timer") < 0.0 and host.is_host() and bridge.disconnect_count == 1,
		"Changing to Private marks the guest disconnected without retries and preserves the host Valley")
	_check(host.set_host_mode(&"public") and guest.join("127.0.0.1", TEST_PORT) == OK,
		"The same guest can manually rejoin after the host reopens the Valley")
	var manually_rejoined_condition := func() -> bool:
		return guest.connection_state == &"connected" and bridge.connect_count == 2
	var manually_rejoined := await _wait_for(manually_rejoined_condition, 240)
	_check(manually_rejoined and guest.guest_actor_id == first_actor_id,
		"Manual rejoin restores the same authenticated player identity")

	var snapshot := guest.guest_snapshot()
	var cell: Dictionary = snapshot.get("cells", {}).get(Vector2i.ZERO, {})
	var placement: Dictionary = cell.get("placements", [{}])[0]
	var aliased_bin := StringName(placement.get("bin_id", &""))
	_check(not String(aliased_bin).contains("host_profile")
		and String(aliased_bin).contains("remote_player_"),
		"Guest snapshot hides another player's actor ID while keeping a usable opaque bin reference")

	var request_id := guest.submit_guest({
		"command": &"order",
		"worker_id": &"fern",
		"bin_id": aliased_bin,
	})
	var got_result := await _wait_for(func() -> bool: return not _results.is_empty(), 120)
	_check(not request_id.is_empty() and got_result and _results[0].get("ok", false),
		"Reliable guest intent receives its host result")
	_check(bridge.last_intent.get("request_id", &"") == request_id
		and bridge.last_intent.get("version", 0) == 1
		and bridge.last_intent.get("bin_id", &"") == &"object:host_profile:fern-bin"
		and not bridge.last_intent.has("actor_id"),
		"Host injects request envelope, restores the opaque bin reference, and omits client identity claims")
	_check(guest.submit_guest({"command": &"order", "actor_id": &"forged"}).is_empty(),
		"Transport rejects client-supplied actor identity")

	bridge.queue_tick()
	var patch_arrived := await _wait_for(func() -> bool: return int(guest.guest_snapshot().get("tick", -1)) == 1, 120)
	_check(patch_arrived and _state_signal_tick == 1,
		"Reliable ordered state patch applies before the consumer signal")
	bridge.queue_gap()
	var snapshot_recovered := await _wait_for(func() -> bool: return int(guest.guest_snapshot().get("tick", -1)) == bridge.tick and int(guest.guest_snapshot().get("tick", -1)) == 2, 180)
	_check(snapshot_recovered,
		"A revision gap requests and applies a fresh snapshot")

	guest.send_pose(Transform3D(Basis(Vector3.UP, 0.8), Vector3(2.0, 1.0, 3.0)), &"forged_item")
	var host_presence_arrived := await _wait_for(func() -> bool: return _host_pose_peer > 1 and _host_pose_item == &"branch_wood", 120)
	_check(host_presence_arrived and bridge.last_pose.origin == Vector3(2.0, 1.0, 3.0),
		"Host clamps guest pose and derives carried item from its bridge, not the client claim")
	guest.send_pose(Transform3D(Basis.IDENTITY, Vector3(2.0, 1.0, 3.0)))
	var blank_presence_arrived := await _wait_for(func() -> bool: return _host_pose_peer > 1 and _host_pose_item.is_empty(), 120)
	_check(blank_presence_arrived, "Blank carried item remains blank for airborne visual state")
	host.send_pose(Transform3D(Basis(Vector3.UP, -0.5), Vector3(4.0, 2.0, 1.0)), &"river_pebble")
	var host_replica_arrived := await _wait_for(func() -> bool: return _guest_pose_peer == 1 and _guest_pose_item == &"river_pebble", 120)
	_check(host_replica_arrived, "Host presence sends its selected carried item to the guest")

	var ready_count_before_reconnect := _join_ready_count
	host.stop()
	for _frame in 15:
		await process_frame
	var restart_error := host.host(bridge, TEST_PORT)
	var restart_private_retry_condition := func() -> bool:
		return restart_error == OK and host.host_mode == &"private" \
			and _guest_last_state == &"reconnecting" and _guest_last_reason == &"host_private"
	var restart_private_retry := await _wait_for(restart_private_retry_condition, 360)
	_check(restart_private_retry,
		"An established guest keeps retrying when a restarted Valley first returns in its Private default")
	_check(host.set_host_mode(&"public"), "Restarted host can reopen its Valley without restarting the save")
	var reconnected := await _wait_for(func() -> bool: return guest.connection_state == &"connected" and bridge.connect_count >= 3, 360)
	_check(reconnected and guest.guest_actor_id == first_actor_id,
		"Guest automatically resumes with the same token-derived actor identity and a fresh snapshot")
	_check(_join_ready_count == ready_count_before_reconnect and _saw_reconnecting,
		"Reconnect state is observable without re-firing the initial menu launch signal")

	guest.stop()
	second_guest.stop()
	host.stop()
	host_scope.queue_free()
	guest_scope.queue_free()
	second_guest_scope.queue_free()
	_remove_identity_file()
	_remove_second_identity_file()
	for _frame in 2:
		await process_frame
	print("Colony LAN transport fixture: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _wait_for(predicate: Callable, frames: int) -> bool:
	for _frame in frames:
		if predicate.call():
			return true
		await process_frame
	return predicate.call()


func _on_join_ready(_actor_id: StringName, _packet: Dictionary) -> void:
	_join_ready_count += 1


func _on_guest_result(_request_id: StringName, result: Dictionary) -> void:
	_results.append(result)


func _on_guest_connection_state(state: StringName, reason: StringName) -> void:
	_guest_last_state = state
	_guest_last_reason = reason
	if state == &"reconnecting":
		_saw_reconnecting = true


func _on_second_guest_connection_state(state: StringName, reason: StringName) -> void:
	_second_guest_last_state = state
	_second_guest_last_reason = reason


func _on_host_availability_changed(available: bool, _port: int, _reason: StringName) -> void:
	if available:
		_host_listener_available = true
		_host_availability_events += 1


func _on_state_packet_received(_packet: Dictionary) -> void:
	_state_signal_tick = int(_observed_guest.guest_snapshot().get("tick", -1))


func _on_host_pose(peer_id: int, _pose: Transform3D, item_id: StringName) -> void:
	_host_pose_peer = peer_id
	_host_pose_item = item_id


func _on_guest_pose(peer_id: int, _pose: Transform3D, item_id: StringName) -> void:
	_guest_pose_peer = peer_id
	_guest_pose_item = item_id


func _remove_identity_file() -> void:
	var absolute_path := ProjectSettings.globalize_path(IDENTITY_TEST_PATH)
	if FileAccess.file_exists(IDENTITY_TEST_PATH):
		DirAccess.remove_absolute(absolute_path)


func _remove_second_identity_file() -> void:
	var absolute_path := ProjectSettings.globalize_path(SECOND_IDENTITY_TEST_PATH)
	if FileAccess.file_exists(SECOND_IDENTITY_TEST_PATH):
		DirAccess.remove_absolute(absolute_path)
