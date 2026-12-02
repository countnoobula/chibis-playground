extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const ColonyCommandHostScript := preload("res://features/colony/session/colony_command_host.gd")
const ColonyClientStateScript := preload("res://features/colony/session/colony_client_state.gd")
const PebbleDefinition: ItemDefinition = preload("res://features/items/inventory/river_pebble.tres")
const BranchWoodDefinition: ItemDefinition = preload("res://features/items/branch_wood/branch_wood.tres")

const PLAYER_A := &"two_client_a"
const PLAYER_B := &"two_client_b"
const PEER_A := 41
const PEER_B := 42
const SOURCE_CELL := Vector2i(0, 0)
const BIN_CELL := Vector2i(5, 5)
const PEBBLE_SOURCE := &"test.shared.pebble"
const WOOD_SOURCE := &"test.shared.branch_wood"

var _passed := 0
var _failed := 0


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
	var save_path := "user://test-colony-two-client.save"
	_cleanup_save(save_path)
	var world := _make_world(save_path)
	var inventory_a := PlayerInventory.new()
	var inventory_b := PlayerInventory.new()
	var body_a := _make_actor_body(Vector3(38.0, 6.22, 17.6))
	var body_b := _make_actor_body(Vector3(38.0, 6.22, 17.6))
	_check(world.register_actor(PLAYER_A, inventory_a, body_a)
		and world.register_actor(PLAYER_B, inventory_b, body_b),
		"The host restores two distinct private actor records")
	_check(world.configure_gather_worker(&"fern", Vector3(38.0, 6.22, 17.6),
		Vector3(34.0, 5.54, 20.5), 3, 3)
		and world.register_pickup_source(PEBBLE_SOURCE, PebbleDefinition, 1,
			Callable(self, "_validate_reach"), SOURCE_CELL)
		and world.register_pickup_source(WOOD_SOURCE, BranchWoodDefinition, 3,
			Callable(self, "_validate_reach"), SOURCE_CELL),
		"The loaded host registers Fern and stable cell-scoped pickup sources")
	var host := ColonyCommandHostScript.new(world, {&"fern": BIN_CELL})
	var preconnect := host.submit(PEER_A, _intent({}, &"pickup", &"too-early"))
	var packet_a: Dictionary = host.connect_peer(PEER_A, PLAYER_A, [SOURCE_CELL])
	var packet_b: Dictionary = host.connect_peer(PEER_B, PLAYER_B, [BIN_CELL])
	var client_a := ColonyClientStateScript.new()
	var client_b := ColonyClientStateScript.new()
	var initial_roundtrip := _round_trip(packet_a)
	_check(not initial_roundtrip.is_empty() and client_a.apply(initial_roundtrip)
		and client_b.apply(_round_trip(packet_b)),
		"Full peer snapshots survive var_to_bytes/bytes_to_var and initialize both clients")
	_check(client_a.snapshot().cells.has(SOURCE_CELL) and not client_a.snapshot().cells.has(BIN_CELL)
		and client_b.snapshot().cells.has(BIN_CELL) and not client_b.snapshot().cells.has(SOURCE_CELL)
		and not client_b.snapshot().player.inventory.quantities.has(PebbleDefinition.id)
		and not preconnect.ok and preconnect.reason == &"peer_unauthorized",
		"Initial snapshots honor cell interest and keep the other player's inventory private")
	var denied_peer := host.submit(999, _intent(packet_a, &"pickup", &"unauthorized"))
	var spoof_intent := _intent(packet_a, &"pickup", &"pick-pebble")
	spoof_intent["source_id"] = PEBBLE_SOURCE
	spoof_intent["inventory_revision"] = inventory_a.revision
	spoof_intent["actor_id"] = PLAYER_B
	var picked := host.submit(PEER_A, spoof_intent)
	var pebble_revision := int(spoof_intent.inventory_revision)
	var patch_pickup_a: Dictionary = host.poll(PEER_A)
	var patch_uninterested_b := host.poll(PEER_B)
	_check(not denied_peer.ok and denied_peer.reason == &"peer_unauthorized"
		and picked.ok and picked.accepted_count == 1 and not picked.replayed
		and not patch_pickup_a.is_empty() and patch_uninterested_b.is_empty()
		and inventory_a.get_quantity(PebbleDefinition.id) == 1
		and inventory_b.get_quantity(PebbleDefinition.id) == 0,
		"A spoofed actor field cannot redirect a peer command, and unrelated interest receives no patch")
	var losing_pickup_intent := _intent(packet_b, &"pickup", &"pick-pebble-loser")
	losing_pickup_intent["source_id"] = PEBBLE_SOURCE
	losing_pickup_intent["inventory_revision"] = inventory_b.revision
	var losing_pickup := host.submit(PEER_B, losing_pickup_intent)
	_check(not losing_pickup.ok and losing_pickup.reason == &"pickup_source_empty"
		and inventory_b.get_quantity(PebbleDefinition.id) == 0
		and world.progression_snapshot(PLAYER_B).xp == 0,
		"The second client loses the source race without inventory or XP changes")

	var plant_intent := _intent(packet_a, &"place", &"plant-once")
	plant_intent["item_id"] = &"seed.birch"
	plant_intent["target"] = Vector3(0.1, 0.0, 0.1)
	plant_intent["inventory_revision"] = inventory_a.revision
	var plant_revision := int(plant_intent.inventory_revision)
	var planted := host.submit(PEER_A, plant_intent)
	var plant_replay := host.submit(PEER_A, plant_intent)
	var conflicting_plant := _intent(packet_b, &"place", &"plant-conflict")
	conflicting_plant["item_id"] = &"seed.birch"
	conflicting_plant["target"] = Vector3(0.1, 0.0, 0.1)
	conflicting_plant["inventory_revision"] = inventory_b.revision
	var plant_loser := host.submit(PEER_B, conflicting_plant)
	var patch_plant_a: Dictionary = host.poll(PEER_A)
	_check(planted.ok and planted.record.object_id == &"object:two_client_a:plant-once"
		and plant_replay.ok and plant_replay.replayed and not plant_loser.ok
		and plant_loser.reason == &"occupied"
		and world.placements_for_cell(SOURCE_CELL).size() == 1
		and world.progression_snapshot(PLAYER_A).xp == 10
		and world.progression_snapshot(PLAYER_B).xp == 0,
		"Conflicting placements produce one shared record and one private planting award")
	_check(not client_a.apply(_round_trip(patch_plant_a))
		and client_a.needs_snapshot
		and not client_a.apply(_round_trip(patch_pickup_a)),
		"A dropped patch followed by an out-of-order patch forces resynchronization")
	var recovered_snapshot: Dictionary = host.snapshot_for_peer(PEER_A)
	_check(client_a.apply(_round_trip(recovered_snapshot))
		and not client_a.needs_snapshot
		and client_a.snapshot().cells[SOURCE_CELL].placements.size() == 1
		and client_a.snapshot().player.inventory.quantities.get(PebbleDefinition.id, 0) == 1
		and not client_a.apply(_round_trip(patch_pickup_a)),
		"A fresh scoped snapshot repairs a patch gap and stale patches cannot roll it back")
	var b_interest: Dictionary = host.set_interest(PEER_B, [SOURCE_CELL, BIN_CELL])
	_check(client_b.apply(_round_trip(b_interest))
		and client_b.snapshot().cells[SOURCE_CELL].placements.size() == 1
		and client_b.snapshot().player.inventory.quantities.get(PebbleDefinition.id, 0) == 0
		and client_b.snapshot().player.progression.xp == 0,
		"A later subscriber sees the shared planting but only its own private state")

	var wood_intent := _intent(packet_a, &"pickup", &"pick-wood")
	wood_intent["source_id"] = WOOD_SOURCE
	wood_intent["inventory_revision"] = inventory_a.revision
	var wood_revision := int(wood_intent.inventory_revision)
	var picked_wood := host.submit(PEER_A, wood_intent)
	_check(picked_wood.ok and picked_wood.accepted_count == 3
		and inventory_a.get_quantity(BranchWoodDefinition.id) == 3,
		"A second accepted source provides the exact supply-bin material cost")
	var wood_patch_a: Dictionary = host.poll(PEER_A)
	var wood_patch_b: Dictionary = host.poll(PEER_B)
	_check(client_a.apply(_round_trip(wood_patch_a)) and client_b.apply(_round_trip(wood_patch_b))
		and _source_remaining(client_a.snapshot().cells[SOURCE_CELL].sources, WOOD_SOURCE) == 0
		and _source_remaining(client_b.snapshot().cells[SOURCE_CELL].sources, WOOD_SOURCE) == 0,
		"Both interested clients converge on the same depleted wood source")
	var bin_intent := _intent(packet_a, &"place", &"build-bin")
	bin_intent["item_id"] = BranchWoodDefinition.id
	bin_intent["target"] = Vector3(5.0, 0.0, 5.0)
	bin_intent["inventory_revision"] = inventory_a.revision
	var bin_revision := int(bin_intent.inventory_revision)
	var built_bin := host.submit(PEER_A, bin_intent)
	_check(built_bin.ok and built_bin.record.object_id == &"object:two_client_a:build-bin"
		and inventory_a.get_quantity(BranchWoodDefinition.id) == 0,
		"The host commits the supply-bin placement and material debit")
	var bin_intent_replay := host.submit(PEER_A, bin_intent)
	_check(bin_intent_replay.ok and bin_intent_replay.replayed
		and world.placements_for_cell(BIN_CELL).size() == 1,
		"A repeated build request replays the stable placement receipt")
	var bin_interest_a: Dictionary = host.set_interest(PEER_A, [SOURCE_CELL, BIN_CELL])
	var bin_interest_b: Dictionary = host.set_interest(PEER_B, [SOURCE_CELL, BIN_CELL])
	_check(client_a.apply(_round_trip(bin_interest_a)) and client_b.apply(_round_trip(bin_interest_b))
		and client_a.snapshot().cells[BIN_CELL].placements.size() == 1
		and client_b.snapshot().cells[BIN_CELL].placements.size() == 1,
		"Both clients rebuild the same committed bin from their cell snapshots")
	var order_intent := _intent(packet_a, &"order", &"fern-order")
	order_intent["worker_id"] = &"fern"
	order_intent["bin_id"] = built_bin.record.object_id
	var order_result := host.submit(PEER_A, order_intent)
	_check(order_result.ok and order_result.record.phase == &"pending",
		"The authenticated client order enters the shared worker authority")
	var original_epoch := int(packet_a.epoch)
	var original_pickup_intent := spoof_intent.duplicate(true)
	var original_plant_intent := plant_intent.duplicate(true)
	var original_bin_intent := bin_intent.duplicate(true)
	var original_order_intent := order_intent.duplicate(true)
	_check(world.advance_ticks(7) == OK and world.gather_job_for_worker(&"fern").phase == &"delivering"
		and world.source_remaining_count(&"gather.branch_patch.fern") == 0,
		"The authoritative clock records patch work and starts the in-flight delivery")
	world.unregister_pickup_source(PEBBLE_SOURCE)
	world.unregister_pickup_source(WOOD_SOURCE)
	host.disconnect_peer(PEER_A)
	host.disconnect_peer(PEER_B)
	world.unregister_actor(PLAYER_A)
	world.unregister_actor(PLAYER_B)
	_check(world.save_now() == OK, "The host flushes a consistent snapshot before restart")
	world.free()

	var reopened_world := _make_world(save_path)
	var restored_inventory_a := PlayerInventory.new()
	var restored_inventory_b := PlayerInventory.new()
	var restored_body_a := _make_actor_body(Vector3(38.0, 6.22, 17.6))
	var restored_body_b := _make_actor_body(Vector3(38.0, 6.22, 17.6))
	_check(reopened_world.register_actor(PLAYER_A, restored_inventory_a, restored_body_a)
		and reopened_world.register_actor(PLAYER_B, restored_inventory_b, restored_body_b)
		and reopened_world.configure_gather_worker(&"fern", Vector3(38.0, 6.22, 17.6),
			Vector3(34.0, 5.54, 20.5), 3, 3)
		and reopened_world.register_pickup_source(PEBBLE_SOURCE, PebbleDefinition, 1,
			Callable(self, "_validate_reach"), SOURCE_CELL)
		and reopened_world.register_pickup_source(WOOD_SOURCE, BranchWoodDefinition, 3,
			Callable(self, "_validate_reach"), SOURCE_CELL),
		"The host reopens with private records, source ledger, worker and views rebound")
	var reopened_host := ColonyCommandHostScript.new(reopened_world, {&"fern": BIN_CELL})
	var reconnect_a: Dictionary = reopened_host.connect_peer(PEER_A, PLAYER_A, [SOURCE_CELL, BIN_CELL])
	var reconnect_b: Dictionary = reopened_host.connect_peer(PEER_B, PLAYER_B, [SOURCE_CELL, BIN_CELL])
	var new_epoch := int(reconnect_a.epoch)
	_check(new_epoch > original_epoch and client_a.apply(_round_trip(reconnect_a))
		and client_b.apply(_round_trip(reconnect_b))
		and client_a.epoch == new_epoch,
		"Late reconnects receive fresh snapshots under a newer session epoch")
	var old_epoch_intent := original_pickup_intent.duplicate(true)
	var stale_epoch_result := reopened_host.submit(PEER_A, old_epoch_intent)
	_check(not stale_epoch_result.ok and stale_epoch_result.reason == &"session_stale"
		and not client_a.apply(_round_trip(packet_a)),
		"Pre-reconnect intents and snapshots are ignored after the epoch changes")
	var current_pickup_intent := original_pickup_intent.duplicate(true)
	var current_plant_intent := original_plant_intent.duplicate(true)
	var current_bin_intent := original_bin_intent.duplicate(true)
	var current_order_intent := original_order_intent.duplicate(true)
	for intent: Dictionary in [current_pickup_intent, current_plant_intent, current_bin_intent, current_order_intent]:
		intent["epoch"] = new_epoch
	var replay_pickup := reopened_host.submit(PEER_A, current_pickup_intent)
	var replay_plant := reopened_host.submit(PEER_A, current_plant_intent)
	var replay_bin := reopened_host.submit(PEER_A, current_bin_intent)
	var replay_order := reopened_host.submit(PEER_A, current_order_intent)
	_check(replay_pickup.ok and replay_pickup.replayed and replay_plant.ok and replay_plant.replayed
		and replay_bin.ok and replay_bin.replayed and replay_order.ok and replay_order.replayed
		and restored_inventory_a.get_quantity(PebbleDefinition.id) == 1
		and restored_inventory_a.get_quantity(BranchWoodDefinition.id) == 0
		and reopened_world.placements_for_cell(SOURCE_CELL).size() == 1
		and reopened_world.placements_for_cell(BIN_CELL).size() == 1,
		"Pickup, planting, bin and worker IDs replay across host restart without duplicate effects")
	var reopened_plant_tick := int(reopened_world.placements_for_cell(SOURCE_CELL)[0].planted_tick)
	var reopened_tick := reopened_world.world_clock_tick
	_check(reopened_tick == 7 and reopened_plant_tick == 0
		and reopened_world.advance_ticks(30) == OK
		and reopened_world.gather_job_for_worker(&"fern").phase == &"delivered"
		and reopened_world.get_bin_delivered_count(built_bin.record.object_id) == 3,
		"World time resumes after reopen and completes one durable worker delivery")
	var delivered_patch_a: Dictionary = reopened_host.poll(PEER_A)
	_check(client_a.apply(_round_trip(delivered_patch_a))
		and client_a.snapshot().cells[BIN_CELL].bin_counts.get(built_bin.record.object_id, 0) == 3
		and client_a.snapshot().cells[BIN_CELL].jobs[&"fern"].phase == &"delivered",
		"Interested clients receive the durable delivery and bin count")
	reopened_host.disconnect_peer(PEER_A)
	reopened_host.disconnect_peer(PEER_B)
	reopened_world.unregister_actor(PLAYER_A)
	reopened_world.unregister_actor(PLAYER_B)
	reopened_world.free()

	var final_world := _make_world(save_path)
	var final_inventory_a := PlayerInventory.new()
	var final_inventory_b := PlayerInventory.new()
	var final_body_a := _make_actor_body(Vector3(38.0, 6.22, 17.6))
	var final_body_b := _make_actor_body(Vector3(38.0, 6.22, 17.6))
	_check(final_world.register_actor(PLAYER_A, final_inventory_a, final_body_a)
		and final_world.register_actor(PLAYER_B, final_inventory_b, final_body_b)
		and final_world.configure_gather_worker(&"fern", Vector3(38.0, 6.22, 17.6),
			Vector3(34.0, 5.54, 20.5), 3, 3),
		"A second reopen restores the delivered worker state and both player records")
	_check(final_world.gather_job_for_worker(&"fern").phase == &"delivered"
		and final_world.get_bin_delivered_count(built_bin.record.object_id) == 3
		and final_world.progression_snapshot(PLAYER_A).xp == 24
		and final_world.progression_snapshot(PLAYER_B).xp == 0
		and final_inventory_a.get_quantity(PebbleDefinition.id) == 1
		and final_inventory_b.get_quantity(PebbleDefinition.id) == 0,
		"Final reload retains one shared delivery and isolated XP/inventory")
	final_world.unregister_actor(PLAYER_A)
	final_world.unregister_actor(PLAYER_B)
	final_world.free()
	for actor_body in [body_a, body_b, restored_body_a, restored_body_b, final_body_a, final_body_b]:
		actor_body.queue_free()
	_cleanup_save(save_path)
	print("=== COLONY TWO CLIENT: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _make_world(save_path: String) -> ColonyWorld:
	var world := ColonyWorldScript.new()
	if not world.configure(ColonySaveStoreScript.new(save_path), Callable(self, "_validate_placement")):
		return null
	return world


func _make_actor_body(position: Vector3) -> Node3D:
	var body := Node3D.new()
	body.position = position
	body.set_meta("pickup_reachable", true)
	root.add_child(body)
	return body


func _intent(packet: Dictionary, command: StringName, request_id: StringName) -> Dictionary:
	return {
		"version": ColonyCommandHostScript.PROTOCOL_VERSION,
		"epoch": int(packet.get("epoch", 0)),
		"command": command,
		"request_id": request_id,
	}


func _round_trip(packet: Dictionary) -> Dictionary:
	var decoded: Variant = bytes_to_var(var_to_bytes(packet))
	return decoded as Dictionary if decoded is Dictionary else {}


func _validate_reach(actor_body: Node3D) -> bool:
	return bool(actor_body.get_meta("pickup_reachable", false))


func _source_remaining(sources: Array[Dictionary], source_id: StringName) -> int:
	for source: Dictionary in sources:
		if source.get("source_id", &"") == source_id:
			return int(source.get("remaining_count", -1))
	return -1


func _validate_placement(
	_actor_position: Vector3,
	target: Vector3,
	_definition: ColonyPlaceableDefinition,
	occupied_records: Array
) -> Dictionary:
	var position := Vector3(target.x, 2.0, target.z)
	var cell := Vector2i(roundi(target.x), roundi(target.z))
	for record: Dictionary in occupied_records:
		if record.get("cell", Vector2i.ZERO) == cell:
			return {"ok": false, "reason": &"occupied", "position": position}
	return {"ok": true, "position": position, "cell": cell, "chunk_id": &"harness"}


func _cleanup_save(path: String) -> void:
	for suffix in ["", ".previous", ".pending"]:
		var candidate: String = path + suffix
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
