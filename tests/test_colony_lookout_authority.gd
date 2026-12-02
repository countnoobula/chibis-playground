extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const ColonyCommandHostScript := preload("res://features/colony/session/colony_command_host.gd")
const ColonyClientStateScript := preload("res://features/colony/session/colony_client_state.gd")
const BranchWoodDefinition: ItemDefinition = preload("res://features/items/branch_wood/branch_wood.tres")
const PebbleDefinition: ItemDefinition = preload("res://features/items/inventory/river_pebble.tres")

const ACTOR := &"lookout_authority_player"
const TRAVELLER_ID := &"first_steps.creek_lookout.tired_traveller"
const UNDISCOVERED := &"undiscovered"
const DISCOVERED := &"discovered"
const RESTING := &"resting"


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

	await _verify_lookout_build_and_host(save_path + ".build")
	await _verify_lookout_transaction_failures(save_path + ".transactions")
	await _verify_lookout_recovery_and_legacy_migration(save_path + ".recovery")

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


func _verify_lookout_build_and_host(path: String) -> void:
	_cleanup_save(path)
	var world := ColonyWorldScript.new()
	var store := ColonySaveStoreScript.new(path)
	_check(world.configure(store, Callable(self, "_validate_placement")),
		"The CP4 authority configures with the existing placement validator")
	var observer_body := Node3D.new()
	var builder_body := Node3D.new()
	root.add_child(observer_body)
	root.add_child(builder_body)
	observer_body.global_position = Vector3.ZERO
	builder_body.global_position = Vector3(3.0, 0.0, 0.0)
	var observer_inventory := PlayerInventory.new()
	var builder_inventory := PlayerInventory.new()
	_check(world.register_actor(ACTOR, observer_inventory, observer_body)
		and world.register_actor(&"lookout_builder", builder_inventory, builder_body),
		"The lookout observer and builder register private player records")
	observer_inventory.try_add(BranchWoodDefinition, 3)
	builder_inventory.try_add(BranchWoodDefinition, 1)
	builder_inventory.try_add(PebbleDefinition, 2)
	_check(_award_twenty_xp(world, &"lookout_builder", &"lookout-build-xp")
		and world.progression_snapshot(&"lookout_builder").unlocked_ids.has(&"colony.trail_bench"),
		"The builder earns the existing 20 XP Trail Bench unlock before the project")
	_check(world.configure_gather_worker(&"fern", Vector3.ZERO, Vector3(6.0, 0.0, 0.0), 3, 3),
		"Fern registers a three-wood patch for the ordinary saved job pipeline")
	world.register_lookout_traveller(Vector3.ZERO)
	world.register_lookout_bench(Vector3(3.0, 0.0, 0.0))
	var stage_events: Array[StringName] = []
	world.lookout_traveller_stage_changed.connect(func(stage: StringName) -> void: stage_events.append(stage))
	var discovered := world.request_discover_lookout_traveller(ACTOR, &"cp4-discover")
	var bin_placement := _place_supply_bin(world, ACTOR, observer_inventory, Vector3.ZERO, &"cp4-bin")
	var bin_id := StringName(str(bin_placement.get("record", {}).get("object_id", "")))
	_check(discovered.get("ok", false) and bin_placement.get("ok", false) and not bin_id.is_empty(),
		"The observer discovers the traveller and places Fern's Supply Bin")

	var host := ColonyCommandHostScript.new(world, {&"fern": Vector2i.ZERO})
	var observer_packet: Dictionary = host.connect_peer(101, ACTOR, [Vector2i.ZERO])
	var builder_packet: Dictionary = host.connect_peer(102, &"lookout_builder", [Vector2i.ZERO])
	var observer_client := ColonyClientStateScript.new()
	var builder_client := ColonyClientStateScript.new()
	_check(observer_client.apply(observer_packet) and builder_client.apply(builder_packet),
		"Both co-op clients receive initial shared Lookout state and private player snapshots")
	var order := world.request_gather_order(ACTOR, &"cp4-fern-order", &"fern", bin_id)
	_check(order.get("ok", false) and not order.get("recovery_delivery", true)
		and world.advance_ticks(16) == OK and world.get_bin_delivered_count(bin_id) == 3,
		"Fern uses the normal job phases and deposits the exhausted patch's final batch")
	var blocked_readiness := world.gather_order_readiness(ACTOR, &"fern", bin_id)
	_check(not blocked_readiness.get("ok", false)
		and blocked_readiness.get("reason") == &"patch_depleted"
		and blocked_readiness.get("branch_wood_in_bin", false),
		"Recovery stays unavailable while any usable bin still has Branch Wood")
	var epoch_observer := int(observer_packet.get("epoch", 0))
	var withdrawal_intent := _command_intent(epoch_observer, &"cp4-withdraw", &"withdraw_fern_wood", {
		"bin_id": bin_id,
	})
	var withdrawal := host.submit(101, withdrawal_intent)
	_check(withdrawal.get("ok", false) and withdrawal.get("count") == 1
		and withdrawal.get("bin_delivered_count") == 2
		and observer_inventory.get_quantity(BranchWoodDefinition.id) == 1
		and world.lookout_bench_snapshot().get("first_withdrawal_recorded", false),
		"One explicit withdrawal atomically moves Fern's wood into private inventory and opens the shared gate")
	var observer_patch := host.poll(101)
	var builder_patch := host.poll(102)
	_check(observer_client.apply(observer_patch) and builder_client.apply(builder_patch)
		and observer_client.snapshot().lookout_bench.first_withdrawal_recorded
		and builder_client.snapshot().lookout_bench.first_withdrawal_recorded,
		"Both peers receive the saved shared withdrawal gate through ordered patches")
	observer_body.global_position = Vector3(100.0, 0.0, 0.0)
	var withdrawal_replay := host.submit(101, withdrawal_intent)
	_check(withdrawal_replay.get("ok", false) and withdrawal_replay.get("replayed", false)
		and observer_inventory.get_quantity(BranchWoodDefinition.id) == 1
		and world.get_bin_delivered_count(bin_id) == 2,
		"An accepted withdrawal retry returns its receipt without needing reach or spending twice")
	observer_body.global_position = Vector3.ZERO
	var awards: Array[Dictionary] = []
	world.progression_awarded.connect(func(actor_id: StringName, award: Dictionary) -> void:
		if actor_id == &"lookout_builder":
			awards.append(award))
	var builder_epoch := int(builder_packet.get("epoch", 0))
	var build_intent := _command_intent(builder_epoch, &"cp4-build", &"build_lookout_bench")
	var observer_xp_before_bench := int(world.progression_snapshot(ACTOR).xp)
	var build_result := host.submit(102, build_intent)
	_check(build_result.get("ok", false) and build_result.get("stage") == RESTING
		and build_result.get("record", {}).get("position") == Vector3(3.0, 0.0, 0.0)
		and world.lookout_traveller_stage() == RESTING,
		"The builder commits the shared resting state at the registered authored site")
	_check(builder_inventory.get_quantity(BranchWoodDefinition.id) == 0
		and builder_inventory.get_quantity(PebbleDefinition.id) == 0
		and observer_inventory.get_quantity(BranchWoodDefinition.id) == 1
		and world.progression_snapshot(&"lookout_builder").xp == 30
		and world.progression_snapshot(ACTOR).xp == observer_xp_before_bench
		and awards.size() == 1 and awards[0].amount == 10,
		"The co-op builder alone spends 1 wood + 2 pebbles and receives exactly 10 building XP")
	var target_spoof := build_intent.duplicate(true)
	target_spoof["request_id"] = &"cp4-build-target-spoof"
	target_spoof["target"] = Vector3.ZERO
	var rejected_target := host.submit(102, target_spoof)
	_check(not rejected_target.get("ok", false) and rejected_target.get("reason") == &"request_invalid",
		"The command host rejects client-supplied Lookout build targets")
	builder_body.global_position = Vector3(100.0, 0.0, 0.0)
	var build_replay := host.submit(102, build_intent)
	_check(build_replay.get("ok", false) and build_replay.get("replayed", false)
		and world.progression_snapshot(&"lookout_builder").xp == 30 and awards.size() == 1,
		"Build replay after moving away returns the original result without a second debit or award")
	var observer_resting_patch := host.poll(101)
	var builder_resting_patch := host.poll(102)
	_check(observer_client.apply(observer_resting_patch) and builder_client.apply(builder_resting_patch)
		and observer_client.snapshot().lookout_traveller_stage == RESTING
		and builder_client.snapshot().lookout_traveller_stage == RESTING
		and observer_client.snapshot().lookout_bench.built
		and builder_client.snapshot().lookout_bench.built
		and stage_events == [DISCOVERED, RESTING],
		"Both peers receive one durable resting transition and shared bench record")
	world.free()
	observer_body.queue_free()
	builder_body.queue_free()
	await process_frame
	_cleanup_save(path)


func _verify_lookout_transaction_failures(path: String) -> void:
	_cleanup_save(path)
	var store := FailingStore.new(path)
	var world := ColonyWorldScript.new()
	_check(world.configure(store, Callable(self, "_validate_placement")),
		"The CP4 transaction-failure world configures")
	var body := Node3D.new()
	root.add_child(body)
	var inventory := PlayerInventory.new()
	_check(world.register_actor(&"lookout_failure_builder", inventory, body),
		"The transaction-failure builder registers")
	inventory.try_add(BranchWoodDefinition, 3)
	inventory.try_add(PebbleDefinition, 2)
	_check(_award_twenty_xp(world, &"lookout_failure_builder", &"lookout-failure-xp")
		and world.configure_gather_worker(&"fern", Vector3.ZERO, Vector3(6.0, 0.0, 0.0), 3, 3),
		"The failure fixture has the existing Trail Bench unlock and Fern's normal patch")
	var bin_placement := _place_supply_bin(world, &"lookout_failure_builder", inventory, Vector3.ZERO, &"failure-bin")
	var bin_id := StringName(str(bin_placement.get("record", {}).get("object_id", "")))
	world.register_lookout_traveller(Vector3.ZERO)
	world.register_lookout_bench(Vector3(3.0, 0.0, 0.0))
	var discovered := world.request_discover_lookout_traveller(&"lookout_failure_builder", &"failure-discover")
	var order := world.request_gather_order(&"lookout_failure_builder", &"failure-order", &"fern", bin_id)
	_check(bin_placement.get("ok", false) and discovered.get("ok", false) and order.get("ok", false)
		and world.advance_ticks(16) == OK and world.get_bin_delivered_count(bin_id) == 3,
		"The failure fixture saves a complete Fern deposit before testing withdrawals")
	var max_slots_before := inventory.max_slots
	inventory.max_slots = 1
	var full_withdrawal := world.request_withdraw_fern_wood(
		&"lookout_failure_builder", &"full-inventory-withdraw", bin_id
	)
	_check(not full_withdrawal.get("ok", false) and full_withdrawal.get("reason") == &"inventory_full"
		and world.get_bin_delivered_count(bin_id) == 3
		and inventory.get_quantity(BranchWoodDefinition.id) == 0
		and not world.lookout_bench_snapshot().first_withdrawal_recorded,
		"A full private inventory cannot debit bin stock or open the shared withdrawal gate")
	inventory.max_slots = max_slots_before
	body.global_position = Vector3(100.0, 0.0, 0.0)
	var distant_withdrawal := world.request_withdraw_fern_wood(
		&"lookout_failure_builder", &"distant-withdraw", bin_id
	)
	_check(not distant_withdrawal.get("ok", false)
		and distant_withdrawal.get("reason") == &"supply_bin_out_of_reach"
		and world.get_bin_delivered_count(bin_id) == 3,
		"The Supply Bin withdrawal checks the registered actor's server-side distance")
	body.global_position = Vector3.ZERO
	store.fail_writes = true
	var failed_withdrawal := world.request_withdraw_fern_wood(
		&"lookout_failure_builder", &"failure-withdraw", bin_id
	)
	_check(not failed_withdrawal.get("ok", false) and failed_withdrawal.get("reason") == &"save_failed"
		and world.get_bin_delivered_count(bin_id) == 3
		and inventory.get_quantity(BranchWoodDefinition.id) == 0
		and not world.lookout_bench_snapshot().first_withdrawal_recorded,
		"A failed withdrawal save changes neither the bin, private inventory, nor shared gate")
	store.fail_writes = false
	var successful_withdrawal := world.request_withdraw_fern_wood(
		&"lookout_failure_builder", &"failure-withdraw", bin_id
	)
	_check(successful_withdrawal.get("ok", false) and successful_withdrawal.get("bin_delivered_count") == 2,
		"Retrying the same withdrawal identity commits one unit after storage recovers")
	body.global_position = Vector3(100.0, 0.0, 0.0)
	var distant_build := world.request_build_lookout_bench(
		&"lookout_failure_builder", &"distant-build"
	)
	_check(not distant_build.get("ok", false)
		and distant_build.get("reason") == &"lookout_bench_out_of_reach"
		and inventory.get_quantity(BranchWoodDefinition.id) == 1
		and inventory.get_quantity(PebbleDefinition.id) == 2,
		"The authored bench build checks the registered actor's server-side reach")
	body.global_position = Vector3(3.0, 0.0, 0.0)
	var xp_before_bench := int(world.progression_snapshot(&"lookout_failure_builder").xp)
	store.fail_writes = true
	var failed_build := world.request_build_lookout_bench(&"lookout_failure_builder", &"failure-build")
	_check(not failed_build.get("ok", false) and failed_build.get("reason") == &"save_failed"
		and world.lookout_traveller_stage() == DISCOVERED
		and inventory.get_quantity(BranchWoodDefinition.id) == 1
		and inventory.get_quantity(PebbleDefinition.id) == 2
		and world.progression_snapshot(&"lookout_failure_builder").xp == xp_before_bench,
		"A failed build save leaves the site, stage, recipe, and builder XP untouched")
	store.fail_writes = false
	var successful_build := world.request_build_lookout_bench(&"lookout_failure_builder", &"failure-build")
	_check(successful_build.get("ok", false) and world.lookout_traveller_stage() == RESTING
		and inventory.get_quantity(BranchWoodDefinition.id) == 0
		and inventory.get_quantity(PebbleDefinition.id) == 0
		and world.progression_snapshot(&"lookout_failure_builder").xp == xp_before_bench + 10,
		"Retrying the same build identity commits the recipe, resting stage, and XP together")
	world.free()
	body.queue_free()
	await process_frame
	_cleanup_save(path)


func _verify_lookout_recovery_and_legacy_migration(path: String) -> void:
	_cleanup_save(path)
	var store := ColonySaveStoreScript.new(path)
	var world := ColonyWorldScript.new()
	_check(world.configure(store, Callable(self, "_validate_placement")),
		"The legacy migration fixture configures an older colony save")
	var body := Node3D.new()
	root.add_child(body)
	var inventory := PlayerInventory.new()
	_check(world.register_actor(&"lookout_legacy_builder", inventory, body),
		"The legacy save actor registers before its older state is written")
	inventory.try_add(BranchWoodDefinition, 3)
	inventory.try_add(PebbleDefinition, 4)
	_check(_award_twenty_xp(world, &"lookout_legacy_builder", &"legacy-lookout-xp")
		and world.configure_gather_worker(&"fern", Vector3.ZERO, Vector3(6.0, 0.0, 0.0), 3, 3),
		"The legacy actor has the existing unlock and other obtainable project materials")
	var bin_placement := _place_supply_bin(
		world, &"lookout_legacy_builder", inventory, Vector3.ZERO, &"legacy-bin"
	)
	var bin_id := StringName(str(bin_placement.get("record", {}).get("object_id", "")))
	world.register_lookout_traveller(Vector3.ZERO)
	world.register_lookout_bench(Vector3(3.0, 0.0, 0.0))
	var discovered := world.request_discover_lookout_traveller(
		&"lookout_legacy_builder", &"legacy-discover"
	)
	var normal_order := world.request_gather_order(
		&"lookout_legacy_builder", &"legacy-order", &"fern", bin_id
	)
	_check(bin_placement.get("ok", false) and discovered.get("ok", false) and normal_order.get("ok", false)
		and world.advance_ticks(16) == OK and world.get_bin_delivered_count(bin_id) == 3,
		"The legacy patch is exhausted by one ordinary Fern batch through saved phases")
	for index in 3:
		var withdrawal := world.request_withdraw_fern_wood(
			&"lookout_legacy_builder", StringName("legacy-empty-%d" % index), bin_id
		)
		_check(withdrawal.get("ok", false), "A Fern delivery can be explicitly withdrawn once per request")
	var legacy_snapshot: Dictionary = world.snapshot()
	legacy_snapshot.world.erase("lookout_bench")
	legacy_snapshot.world.bin_delivered_counts[bin_id] = 0
	var legacy_player: Dictionary = legacy_snapshot.players[&"lookout_legacy_builder"].duplicate(true)
	var legacy_inventory: Dictionary = legacy_player.inventory.duplicate(true)
	var legacy_quantities: Dictionary = legacy_inventory.quantities.duplicate(true)
	legacy_quantities[BranchWoodDefinition.id] = 1
	legacy_inventory["quantities"] = legacy_quantities
	legacy_inventory["revision"] = int(legacy_inventory.revision) + 1
	legacy_player["inventory"] = legacy_inventory
	legacy_snapshot.players[&"lookout_legacy_builder"] = legacy_player
	_check(store.write(legacy_snapshot) == OK,
		"The test writes a pre-CP4 snapshot with an exhausted patch, empty bin, and generic held wood")
	world.free()

	var failing_store := FailingStore.new(path)
	var migrated := ColonyWorldScript.new()
	var migrated_body := Node3D.new()
	root.add_child(migrated_body)
	var migrated_inventory := PlayerInventory.new()
	_check(migrated.configure(failing_store, Callable(self, "_validate_placement"))
		and migrated.register_actor(&"lookout_legacy_builder", migrated_inventory, migrated_body)
		and migrated.configure_gather_worker(&"fern", Vector3.ZERO, Vector3(6.0, 0.0, 0.0), 3, 3),
		"An older save without a checkpoint record migrates and reopens the worker")
	migrated.register_lookout_traveller(Vector3.ZERO)
	migrated.register_lookout_bench(Vector3(3.0, 0.0, 0.0))
	var readiness := migrated.gather_order_readiness(&"lookout_legacy_builder", &"fern", bin_id)
	_check(not migrated.lookout_bench_snapshot().first_withdrawal_recorded
		and migrated_inventory.get_quantity(BranchWoodDefinition.id) == 1
		and readiness.get("ok", false) and readiness.get("recovery_delivery", false),
		"Legacy migration allows one recovery even with generic Branch Wood because no shared withdrawal is recorded")
	failing_store.fail_writes = true
	var failed_recovery := migrated.request_gather_order(
		&"lookout_legacy_builder", &"legacy-recovery", &"fern", bin_id
	)
	_check(not failed_recovery.get("ok", false) and failed_recovery.get("reason") == &"save_failed"
		and migrated.lookout_bench_snapshot().recovery_status == &"available"
		and migrated.snapshot().world.gather_jobs.size() == 1,
		"A failed recovery-order save does not reserve a delivery or create a job")
	failing_store.fail_writes = false
	var recovery_order := migrated.request_gather_order(
		&"lookout_legacy_builder", &"legacy-recovery", &"fern", bin_id
	)
	var recovery_job: Dictionary = recovery_order.get("record", {})
	_check(recovery_order.get("ok", false) and recovery_order.get("recovery_delivery", false)
		and recovery_job.get("recovery_delivery", false)
		and migrated.lookout_bench_snapshot().recovery_status == &"reserved",
		"The accepted fallback reserves one recovery batch as a normal saved Fern job")
	migrated.free()

	var resumed := ColonyWorldScript.new()
	var resumed_body := Node3D.new()
	root.add_child(resumed_body)
	var resumed_inventory := PlayerInventory.new()
	_check(resumed.configure(failing_store, Callable(self, "_validate_placement"))
		and resumed.register_actor(&"lookout_legacy_builder", resumed_inventory, resumed_body)
		and resumed.configure_gather_worker(&"fern", Vector3.ZERO, Vector3(6.0, 0.0, 0.0), 3, 3)
		and resumed.lookout_bench_snapshot().recovery_status == &"reserved"
		and resumed.gather_job_for_worker(&"fern").recovery_delivery,
		"Reconnect restores the reserved one-use recovery marker with the active saved job")
	var readiness_while_busy := resumed.gather_order_readiness(
		&"lookout_legacy_builder", &"fern", bin_id
	)
	var event_order: Array[String] = []
	var recovery_job_id := StringName(str(recovery_job.get("job_id", "")))
	resumed.gather_order_updated.connect(func(record: Dictionary) -> void:
		if StringName(str(record.get("job_id", ""))) == recovery_job_id:
			event_order.append("job:%s" % StringName(str(record.get("phase", ""))))
	)
	resumed.bin_supplies_changed.connect(func(object_id: StringName, count: int) -> void:
		if object_id == bin_id:
			event_order.append("bin:%d" % count)
	)
	var recovery_xp_before_delivery := int(resumed.progression_snapshot(&"lookout_legacy_builder").xp)
	_check(not readiness_while_busy.get("ok", false)
		and readiness_while_busy.get("reason") == &"worker_busy"
		and resumed.advance_ticks(16) == OK
		and resumed.lookout_bench_snapshot().recovery_status == &"used"
		and resumed.get_bin_delivered_count(bin_id) == 3
		and resumed.progression_snapshot(&"lookout_legacy_builder").xp == recovery_xp_before_delivery
		and event_order.has("job:delivered") and event_order.has("bin:3")
		and event_order.find("job:delivered") < event_order.find("bin:3"),
		"The recovery job delivers one normal batch after reconnect with no extra XP")
	# Verify the job record carries the same delivery target used by Fern's movement view.
	var delivered_job: Dictionary = resumed.gather_job_for_worker(&"fern")
	var expected_bin_position: Vector3 = bin_placement.record.transform.origin + Vector3.UP * 0.8
	_check(delivered_job.phase == &"delivered" and delivered_job.delivery_applied
		and delivered_job.to_position == expected_bin_position,
		"The persisted delivery record retains the Supply Bin target for its arrival cue")
	for index in 3:
		var withdrawal := resumed.request_withdraw_fern_wood(
			&"lookout_legacy_builder", StringName("recover-withdraw-%d" % index), bin_id
		)
		_check(withdrawal.get("ok", false), "The player can withdraw Fern's recovery stock one unit at a time")
	var new_bin := _place_supply_bin(
		resumed, &"lookout_legacy_builder", resumed_inventory, Vector3(10.0, 0.0, 0.0), &"spend-recovery-wood"
	)
	var free_bench := resumed.request_placement(
		&"lookout_legacy_builder", &"ordinary-free-bench", PebbleDefinition.id,
		Vector3(20.0, 0.0, 0.0), resumed_inventory.revision
	)
	var spent_ready := resumed.gather_order_readiness(&"lookout_legacy_builder", &"fern", bin_id)
	_check(new_bin.get("ok", false) and free_bench.get("ok", false)
		and resumed_inventory.get_quantity(BranchWoodDefinition.id) == 0
		and resumed.get_bin_delivered_count(bin_id) == 0
		and not spent_ready.get("ok", false) and spent_ready.get("reason") == &"recovery_delivery_used"
		and resumed.lookout_traveller_stage() == DISCOVERED,
		"After spending recovered stock, one-use state still blocks a second recovery while free placement remains available")
	resumed.free()

	var reopened := ColonyWorldScript.new()
	var reopened_body := Node3D.new()
	root.add_child(reopened_body)
	var reopened_inventory := PlayerInventory.new()
	_check(reopened.configure(failing_store, Callable(self, "_validate_placement"))
		and reopened.register_actor(&"lookout_legacy_builder", reopened_inventory, reopened_body)
		and reopened.configure_gather_worker(&"fern", Vector3.ZERO, Vector3(6.0, 0.0, 0.0), 3, 3)
		and reopened.lookout_bench_snapshot().recovery_status == &"used"
		and reopened_inventory.get_quantity(BranchWoodDefinition.id) == 0
		and reopened.gather_order_readiness(&"lookout_legacy_builder", &"fern", bin_id).get("reason") == &"recovery_delivery_used",
		"The spent recovery marker and private inventory survive a second reload")
	reopened.free()
	body.queue_free()
	migrated_body.queue_free()
	resumed_body.queue_free()
	reopened_body.queue_free()
	await process_frame
	_cleanup_save(path)


func _award_twenty_xp(world: ColonyWorld, actor_id: StringName, source_id: StringName) -> bool:
	for remaining in [4, 3, 2, 1, 0]:
		if world.record_source_remaining(actor_id, source_id, remaining, 1) != OK:
			return false
	return int(world.progression_snapshot(actor_id).get("xp", -1)) >= 20 \
		and world.progression_snapshot(actor_id).get("unlocked_ids", []).has(&"colony.trail_bench")


func _place_supply_bin(
		world: ColonyWorld, actor_id: StringName, inventory: PlayerInventory,
		target: Vector3, request_id: StringName) -> Dictionary:
	return world.request_placement(
		actor_id, request_id, BranchWoodDefinition.id, target, inventory.revision
	)


func _command_intent(
		epoch: int, request_id: StringName, command: StringName, fields: Dictionary = {}) -> Dictionary:
	var intent := {
		"version": ColonyCommandHostScript.PROTOCOL_VERSION,
		"epoch": epoch,
		"request_id": request_id,
		"command": command,
	}
	for key: Variant in fields:
		intent[key] = fields[key]
	return intent


func _validate_placement(
		_actor_position: Vector3, target: Vector3, _definition: ColonyPlaceableDefinition,
		_occupied_records: Array) -> Dictionary:
	return {
		"ok": true,
		"position": target,
		"transform": Transform3D(Basis.IDENTITY, target),
		"cell": Vector2i(roundi(target.x), roundi(target.z)),
		"chunk_id": &"authority_test",
	}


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
