extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const ColonyCommandHostScript := preload("res://features/colony/session/colony_command_host.gd")
const ColonyClientStateScript := preload("res://features/colony/session/colony_client_state.gd")

const ACTOR := &"lookout_authority_player"
const TRAVELLER_ID := &"first_steps.creek_lookout.tired_traveller"
const UNDISCOVERED := &"undiscovered"
const DISCOVERED := &"discovered"


class FailingStore extends ColonySaveStore:
	var fail_writes := false

	func write(snapshot: Dictionary) -> Error:
		if fail_writes:
			return ERR_FILE_CANT_WRITE
		return super.write(snapshot)


var _passed := 0
var _failed := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var save_path := "user://test-colony-lookout-authority-%d.save" % OS.get_process_id()
	var legacy_path := save_path + ".legacy"
	var failure_path := save_path + ".failure"
	_cleanup_save(save_path)
	_cleanup_save(legacy_path)
	_cleanup_save(failure_path)

	var world := ColonyWorldScript.new()
	var store := ColonySaveStoreScript.new(save_path)
	_check(world.configure(store), "The traveller authority configures a versioned world save")
	_check(world.lookout_traveller_stage() == UNDISCOVERED,
		"A new world defaults the stable Lookout traveller to undiscovered")
	var actor_body := Node3D.new()
	root.add_child(actor_body)
	var inventory := PlayerInventory.new()
	_check(world.register_actor(ACTOR, inventory, actor_body),
		"The discovering player is registered with the world authority")
	var stage_events: Array[StringName] = []
	world.lookout_traveller_stage_changed.connect(func(stage: StringName) -> void: stage_events.append(stage))

	var host := ColonyCommandHostScript.new(world)
	var initial_packet: Dictionary = host.connect_peer(101, ACTOR, [])
	var client := ColonyClientStateScript.new()
	_check(client.apply(initial_packet)
		and client.snapshot().get("lookout_traveller_stage") == UNDISCOVERED,
		"Co-op snapshots carry the undiscovered shared traveller stage")
	var epoch := int(initial_packet.get("epoch", 0))
	var target_spoof := host.submit(101, _intent(epoch, &"target-spoof", true))
	_check(not target_spoof.get("ok", false) and target_spoof.get("reason") == &"request_invalid",
		"The command host rejects a client-supplied traveller target")
	var no_chunk := host.submit(101, _intent(epoch, &"no-lookout-chunk"))
	_check(not no_chunk.get("ok", false) and no_chunk.get("reason") == &"lookout_traveller_chunk_unavailable",
		"Discovery is rejected until the Lookout chunk registers its live traveller")

	world.register_lookout_traveller(Vector3.ZERO)
	actor_body.global_position = Vector3(4.01, 0.0, 0.0)
	var too_far := world.request_discover_lookout_traveller(ACTOR, &"too-far")
	_check(not too_far.get("ok", false) and too_far.get("reason") == &"lookout_traveller_out_of_reach",
		"Discovery uses the actor's registered body position for reach validation")
	actor_body.global_position = Vector3(3.99, 0.0, 0.0)
	var accepted := host.submit(101, _intent(epoch, &"discover-once"))
	_check(accepted.get("ok", false) and accepted.get("stage") == DISCOVERED
		and not accepted.get("replayed", true) and world.lookout_traveller_stage() == DISCOVERED
		and stage_events == [DISCOVERED],
		"A reachable command saves the discovered stage and emits one stage change")
	var saved_travellers: Dictionary = world.snapshot().world.lookout_travellers
	var saved_traveller: Dictionary = saved_travellers.get(TRAVELLER_ID, {})
	var discovery_receipt_key := StringName("%s/%s" % [ACTOR, &"discover-once"])
	_check(saved_traveller.get("stage") == DISCOVERED
		and saved_traveller.get("version") == 1
		and saved_traveller.get("discovery_receipts", {}).has(discovery_receipt_key),
		"The stable traveller ID owns a versioned stage and its request receipt")
	var patch := host.poll(101)
	_check(not patch.is_empty() and client.apply(patch)
		and client.snapshot().get("lookout_traveller_stage") == DISCOVERED,
		"Co-op clients receive the shared stage transition in an ordered patch")
	var idempotent_stage := world.request_discover_lookout_traveller(ACTOR, &"discover-again")
	_check(idempotent_stage.get("ok", false) and idempotent_stage.get("stage") == DISCOVERED
		and stage_events.size() == 1,
		"A new discovery intent after the transition keeps the saved stage and emits no second change")

	world.unregister_lookout_traveller()
	actor_body.global_position = Vector3(40.0, 0.0, 0.0)
	var replay := host.submit(101, _intent(epoch, &"discover-once"))
	_check(replay.get("ok", false) and replay.get("replayed", false)
		and replay.get("stage") == DISCOVERED and stage_events.size() == 1,
		"An accepted request replays its saved result after the chunk unloads without another signal")
	var unloaded := world.request_discover_lookout_traveller(ACTOR, &"new-after-unload")
	_check(not unloaded.get("ok", false) and unloaded.get("reason") == &"lookout_traveller_chunk_unavailable",
		"A new discovery request cannot commit while the Lookout chunk is unloaded")
	_check(world.progression_snapshot(ACTOR).get("xp", -1) == 0,
		"Discovery does not award Colony Craft XP")

	world.free()
	var reopened := ColonyWorldScript.new()
	_check(reopened.configure(ColonySaveStoreScript.new(save_path))
		and reopened.lookout_traveller_stage() == DISCOVERED,
		"The discovered stage survives a saved world reopen")
	var reopened_body := Node3D.new()
	root.add_child(reopened_body)
	var reopened_inventory := PlayerInventory.new()
	_check(reopened.register_actor(ACTOR, reopened_inventory, reopened_body),
		"The same player record reopens beside the saved traveller record")
	var saved_replay := reopened.request_discover_lookout_traveller(ACTOR, &"discover-once")
	_check(saved_replay.get("ok", false) and saved_replay.get("replayed", false)
		and saved_replay.get("stage") == DISCOVERED,
		"Discovery receipts survive reopen and return the original accepted result")

	var legacy_snapshot: Dictionary = reopened.snapshot()
	var legacy_world_data: Dictionary = legacy_snapshot.world
	legacy_world_data.erase("lookout_travellers")
	var legacy_store := ColonySaveStoreScript.new(legacy_path)
	var legacy_world := ColonyWorldScript.new()
	_check(legacy_store.write(legacy_snapshot) == OK and legacy_world.configure(legacy_store)
		and legacy_world.lookout_traveller_stage() == UNDISCOVERED,
		"An older snapshot without the visitor record migrates to undiscovered")

	var failing_store := FailingStore.new(failure_path)
	var failure_world := ColonyWorldScript.new()
	var failure_body := Node3D.new()
	root.add_child(failure_body)
	var failure_inventory := PlayerInventory.new()
	var failed_events: Array[StringName] = []
	_check(failure_world.configure(failing_store)
		and failure_world.register_actor(&"failure_player", failure_inventory, failure_body),
		"A separate failure fixture registers its actor before the transaction")
	failure_world.lookout_traveller_stage_changed.connect(func(stage: StringName) -> void: failed_events.append(stage))
	failure_world.register_lookout_traveller(Vector3.ZERO)
	failing_store.fail_writes = true
	var failed_commit := failure_world.request_discover_lookout_traveller(&"failure_player", &"fail-discovery")
	_check(not failed_commit.get("ok", false) and failed_commit.get("reason") == &"save_failed"
		and failure_world.lookout_traveller_stage() == UNDISCOVERED and failed_events.is_empty(),
		"A failed save leaves the stage undiscovered and emits no success signal")
	failing_store.fail_writes = false
	var recovered_commit := failure_world.request_discover_lookout_traveller(&"failure_player", &"fail-discovery")
	_check(recovered_commit.get("ok", false) and recovered_commit.get("stage") == DISCOVERED
		and failed_events == [DISCOVERED],
		"A later retry commits discovery once after save storage recovers")

	reopened.free()
	legacy_world.free()
	failure_world.free()
	actor_body.queue_free()
	reopened_body.queue_free()
	failure_body.queue_free()
	await process_frame
	for path: String in [save_path, legacy_path, failure_path]:
		_cleanup_save(path)
	print("=== COLONY LOOKOUT AUTHORITY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _intent(epoch: int, request_id: StringName, include_target: bool = false) -> Dictionary:
	var intent := {
		"version": ColonyCommandHostScript.PROTOCOL_VERSION,
		"epoch": epoch,
		"request_id": request_id,
		"command": &"discover_lookout_traveller",
	}
	if include_target:
		intent["target"] = Vector3.ZERO
	return intent


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", description)
	else:
		_failed += 1
		printerr("[FAIL] ", description)


func _cleanup_save(path: String) -> void:
	for suffix: String in ["", ".previous", ".pending"]:
		var full_path := path + suffix
		if FileAccess.file_exists(full_path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(full_path))
