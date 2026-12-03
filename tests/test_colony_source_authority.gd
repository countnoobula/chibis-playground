extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const PebbleDefinition: ItemDefinition = preload("res://features/items/inventory/river_pebble.tres")
const BirchSeedDefinition: ItemDefinition = preload("res://features/items/inventory/birch_seed.tres")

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


func _check(condition: bool, description: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] ", description)
	else:
		_failed += 1
		printerr("[FAIL] ", description)


func _run() -> void:
	var save_path := "user://test-colony-source-authority.save"
	var legacy_path := "user://test-colony-source-legacy.save"
	_cleanup_save(save_path)
	_cleanup_save(legacy_path)
	var store := FailingStore.new(save_path)
	var world := ColonyWorldScript.new()
	_check(world.configure(store),
		"The shared source authority configures with an isolated save store")
	var inventory_a := PlayerInventory.new()
	var inventory_b := PlayerInventory.new()
	var hotbar_a := PlayerHotbar.new()
	var hotbar_b := PlayerHotbar.new()
	var body_a := Node3D.new()
	var body_b := Node3D.new()
	body_a.set_meta("pickup_reachable", true)
	body_b.set_meta("pickup_reachable", false)
	root.add_child(body_a)
	root.add_child(body_b)
	_check(world.register_actor(&"player_a", inventory_a, body_a, hotbar_a)
		and world.register_actor(&"player_b", inventory_b, body_b, hotbar_b)
		and hotbar_a.slots.size() == PlayerHotbar.SLOT_COUNT
		and hotbar_a.slots == PlayerHotbar.empty_slots(),
		"Two independent actors register private inventories with six empty shortcuts")
	var signal_awards: Array[Dictionary] = []
	var pickup_events: Array[Dictionary] = []
	var accepted_items_a: Array[Dictionary] = []
	inventory_a.item_accepted.connect(func(item_id: StringName, count: int) -> void:
		accepted_items_a.append({"item_id": item_id, "count": count}))
	world.progression_awarded.connect(func(actor_id: StringName, award: Dictionary) -> void:
		signal_awards.append({"actor_id": actor_id, "award": award}))
	world.pickup_committed.connect(func(actor_id: StringName, result: Dictionary) -> void:
		pickup_events.append({"actor_id": actor_id, "result": result}))
	var source_id := &"first_steps.pebbles.race"
	_check(world.register_pickup_source(source_id, PebbleDefinition, 1,
		Callable(self, "_validate_reach"), Vector2i(2, 3)),
		"A stable item source registers its count, scoped cell and host reach validator")
	var scoped_sources := world.pickup_sources_for_cell(Vector2i(2, 3))
	_check(scoped_sources.size() == 1 and scoped_sources[0].source_id == source_id
		and scoped_sources[0].item_id == PebbleDefinition.id
		and scoped_sources[0].authored_count == 1 and scoped_sources[0].remaining_count == 1
		and scoped_sources[0].revision == 0,
		"Cell snapshots expose serializable source identity and current remaining stock")
	_check(world.private_player_snapshot(&"unregistered").is_empty(),
		"The host cannot bind a private snapshot for an unregistered actor")
	var b_unreachable := world.request_pickup(&"player_b", &"take-before-race", source_id, inventory_b.revision)
	_check(not b_unreachable.ok and b_unreachable.reason == &"pickup_out_of_reach"
		and inventory_b.get_quantity(PebbleDefinition.id) == 0 and signal_awards.is_empty(),
		"The registered host reach validator rejects an out-of-reach take without mutation")
	body_b.set_meta("pickup_reachable", true)
	store.fail_writes = true
	var failed_take := world.request_pickup(&"player_a", &"race-take", source_id, inventory_a.revision)
	_check(not failed_take.ok and failed_take.reason == &"save_failed"
		and inventory_a.get_quantity(PebbleDefinition.id) == 0
		and world.source_remaining_count(source_id, 1) == 1
		and world.progression_snapshot(&"player_a").xp == 0
		and pickup_events.is_empty() and signal_awards.is_empty() and accepted_items_a.is_empty(),
		"A failed pickup save leaves source, private inventory, XP and signals unchanged")
	store.fail_writes = false
	var winner := world.request_pickup(&"player_a", &"race-take", source_id, inventory_a.revision)
	var loser := world.request_pickup(&"player_b", &"race-take", source_id, inventory_b.revision)
	_check(winner.ok and winner.accepted_count == 1 and winner.remaining_count == 0
		and winner.item_id == PebbleDefinition.id and winner.inventory_revision == 1
		and winner.source_revision == 1 and not loser.ok and loser.reason == &"pickup_source_empty",
		"Two players racing for the last item produce one accepted transaction")
	_check(inventory_a.get_quantity(PebbleDefinition.id) == 1 and inventory_b.get_quantity(PebbleDefinition.id) == 0
		and world.progression_snapshot(&"player_a").xp == 4
		and world.progression_snapshot(&"player_b").xp == 0
		and pickup_events.size() == 1 and signal_awards.size() == 1
		and accepted_items_a.size() == 1 and accepted_items_a[0].count == 1
		and pickup_events[0].actor_id == &"player_a" and signal_awards[0].actor_id == &"player_a",
		"Only the winner receives inventory, gathering XP and accepted signals")
	var replay := world.request_pickup(&"player_a", &"race-take", source_id, inventory_a.revision - 1)
	var reused := world.request_pickup(&"player_a", &"race-take", source_id, inventory_a.revision)
	var stale := world.request_pickup(&"player_a", &"stale-take", source_id, inventory_a.revision - 1)
	_check(replay.ok and replay.replayed and replay.accepted_count == 1
		and not reused.ok and reused.reason == &"request_id_reused"
		and not stale.ok and stale.reason == &"stale_inventory_revision"
		and inventory_a.get_quantity(PebbleDefinition.id) == 1 and signal_awards.size() == 1,
		"Accepted retries replay once, changed IDs conflict, and stale inventory is rejected")
	var private_a := world.private_player_snapshot(&"player_a")
	var private_b := world.private_player_snapshot(&"player_b")
	_check(private_a.inventory.quantities.get(PebbleDefinition.id, 0) == 1
		and private_a.progression.xp == 4 and private_b.inventory.quantities.get(PebbleDefinition.id, 0) == 0
		and private_b.progression.xp == 0 and not private_a.has("pickup_receipts"),
		"Private snapshots keep each player's inventory and XP separate without exposing receipts")
	world.unregister_pickup_source(source_id)
	_check(world.pickup_sources_for_cell(Vector2i(2, 3)).is_empty()
		and world.source_remaining_count(source_id) == 0
		and world.request_pickup(&"player_a", &"race-take", source_id, 0).replayed,
		"Unregistering a retired view preserves source state and permits receipt replay")
	world.unregister_actor(&"player_a")
	world.unregister_actor(&"player_b")
	var legacy_snapshot := world.snapshot()
	legacy_snapshot.world.erase("pickup_sources")
	for player_id: StringName in legacy_snapshot.players:
		legacy_snapshot.players[player_id].erase("pickup_receipts")
	legacy_snapshot.players[&"player_a"]["hotbar"] = {
		"version": PlayerHotbar.SNAPSHOT_VERSION,
		"slots": [PebbleDefinition.id, &"", PebbleDefinition.id],
		"selected_slot": 2,
	}
	legacy_snapshot.players[&"player_a"]["hotbar_receipts"] = {
		"player_a/legacy-replay": {
			"payload": {"operation": &"assign", "slot": 0, "item_id": PebbleDefinition.id},
			"result": {"ok": true, "hotbar": legacy_snapshot.players[&"player_a"].hotbar, "replayed": false},
		}
	}
	legacy_snapshot.players[&"player_b"]["hotbar"] = {
		"version": PlayerHotbar.SNAPSHOT_VERSION,
		"slots": [&"", &"", &""],
		"selected_slot": 2,
	}
	var legacy_store := ColonySaveStoreScript.new(legacy_path)
	_check(legacy_store.write(legacy_snapshot) == OK,
		"A pre-CP11 snapshot fixture retains its actor inventories and source ledger")
	world.free()

	var reopened := ColonyWorldScript.new()
	var restored_a := PlayerInventory.new()
	var restored_b := PlayerInventory.new()
	var restored_body_a := Node3D.new()
	var restored_body_b := Node3D.new()
	root.add_child(restored_body_a)
	root.add_child(restored_body_b)
	_check(reopened.configure(ColonySaveStoreScript.new(save_path))
		and reopened.register_actor(&"player_a", restored_a, restored_body_a)
		and reopened.register_actor(&"player_b", restored_b, restored_body_b),
		"Reopening restores player state after the accepted source transaction")
	var reopened_awards: Array[Dictionary] = []
	reopened.progression_awarded.connect(func(_actor_id: StringName, award: Dictionary) -> void: reopened_awards.append(award))
	_check(reopened.register_pickup_source(source_id, PebbleDefinition, 1,
		Callable(self, "_validate_reach"), Vector2i(2, 3))
		and reopened.pickup_sources_for_cell(Vector2i(2, 3))[0].remaining_count == 0
		and reopened.request_pickup(&"player_a", &"race-take", source_id, 0).replayed
		and restored_a.get_quantity(PebbleDefinition.id) == 1
		and reopened.progression_snapshot(&"player_a").xp == 4 and reopened_awards.is_empty(),
		"Reopen restores source state and private receipts without awarding a retry")
	reopened.free()

	var legacy_world := ColonyWorldScript.new()
	var legacy_inventory := PlayerInventory.new()
	var legacy_hotbar := PlayerHotbar.new()
	var legacy_body := Node3D.new()
	root.add_child(legacy_body)
	_check(legacy_world.configure(ColonySaveStoreScript.new(legacy_path))
		and legacy_world.register_actor(&"player_a", legacy_inventory, legacy_body, legacy_hotbar)
		and legacy_inventory.get_quantity(PebbleDefinition.id) == 1
		and legacy_hotbar.slots == [PebbleDefinition.id, &"", PebbleDefinition.id, &"", &"", &""]
		and legacy_hotbar.selected_slot == 2
		and legacy_world.source_remaining_count(source_id) == 0
		and legacy_world.register_pickup_source(source_id, PebbleDefinition, 1,
			Callable(self, "_validate_reach"), Vector2i(2, 3))
		and legacy_world.pickup_sources_for_cell(Vector2i(2, 3))[0].remaining_count == 0,
		"Opening a legacy three-slot save preserves its IDs and selection and defaults new source fields")
	var replayed_legacy := legacy_world.request_hotbar_change(&"player_a", &"legacy-replay",
		&"assign", 0, PebbleDefinition.id)
	_check(replayed_legacy.get("ok", false) and replayed_legacy.get("replayed", false)
		and replayed_legacy.get("hotbar", {}).get("slots", []).size() == PlayerHotbar.LEGACY_SLOT_COUNT,
		"A prior hotbar receipt replays its original three-slot result unchanged")
	var legacy_assign := legacy_world.request_hotbar_change(&"player_a", &"legacy-slot-six",
		&"assign", 5, PebbleDefinition.id)
	var legacy_selection := legacy_world.request_hotbar_change(&"player_a", &"legacy-select-six",
		&"select", 5)
	var legacy_clear := legacy_world.request_hotbar_change(&"player_a", &"legacy-clear-six",
		&"clear", 5)
	var migrated_record: Dictionary = legacy_world.snapshot().players[&"player_a"].hotbar
	var migrated_disk: Dictionary = legacy_store.read().get("snapshot", {}).get("players", {}).get(&"player_a", {}).get("hotbar", {})
	_check(legacy_assign.get("ok", false) and legacy_selection.get("ok", false)
		and legacy_clear.get("ok", false)
		and migrated_record.slots.size() == PlayerHotbar.SLOT_COUNT
		and migrated_record.slots == [PebbleDefinition.id, &"", PebbleDefinition.id, &"", &"", &""]
		and migrated_record.selected_slot == 5
		and migrated_record.slots[5].is_empty()
		and migrated_disk.slots.size() == PlayerHotbar.SLOT_COUNT
		and migrated_disk.selected_slot == 5
		and legacy_world.snapshot().players[&"player_b"].hotbar.slots.size() == PlayerHotbar.LEGACY_SLOT_COUNT,
		"An active legacy actor writes six slots on its next save while an untouched offline actor stays legacy-shaped")
	var dormant_inventory := PlayerInventory.new()
	var dormant_hotbar := PlayerHotbar.new()
	var dormant_body := Node3D.new()
	root.add_child(dormant_body)
	_check(legacy_world.register_actor(&"player_b", dormant_inventory, dormant_body, dormant_hotbar)
		and dormant_hotbar.slots == PlayerHotbar.empty_slots() and dormant_hotbar.selected_slot == 2,
		"An untouched offline legacy actor pads its shortcuts and preserves selection when it rejoins")
	legacy_world.free()
	dormant_body.queue_free()
	restored_body_a.queue_free()
	restored_body_b.queue_free()
	legacy_body.queue_free()
	body_a.queue_free()
	body_b.queue_free()
	_cleanup_save(save_path)
	_cleanup_save(legacy_path)
	_test_staged_hotbar_debit_save()
	print("=== COLONY SOURCE AUTHORITY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_staged_hotbar_debit_save() -> void:
	var save_path := "user://test-colony-hotbar-debit.save"
	_cleanup_save(save_path)
	var store := FailingStore.new(save_path)
	var world := ColonyWorldScript.new()
	var inventory := PlayerInventory.new()
	var hotbar := PlayerHotbar.new()
	var body := Node3D.new()
	root.add_child(body)
	var configured := world.configure(store, Callable(self, "_validate_test_placement"))
	var registered := configured and world.register_actor(&"debit_player", inventory, body, hotbar)
	_check(registered and inventory.get_quantity(BirchSeedDefinition.id) > 0,
		"A planting fixture registers the authoritative starter seed inventory")
	if not registered:
		world.free()
		body.queue_free()
		_cleanup_save(save_path)
		return
	var seed_count := inventory.get_quantity(BirchSeedDefinition.id)
	if seed_count > 1:
		inventory.try_remove(BirchSeedDefinition.id, seed_count - 1)
	var assigned := true
	var expected_seed_slots: Array[StringName] = []
	for slot in PlayerHotbar.SLOT_COUNT:
		assigned = hotbar.assign(slot, BirchSeedDefinition.id) and assigned
		expected_seed_slots.append(BirchSeedDefinition.id)
	hotbar.select(PlayerHotbar.SLOT_COUNT - 1)
	_check(assigned and hotbar.snapshot().slots == expected_seed_slots
		and hotbar.selected_slot == PlayerHotbar.SLOT_COUNT - 1,
		"All six shortcuts can reference the final seed while preserving selection")
	store.fail_writes = true
	var failed := world.request_placement(&"debit_player", &"plant-save-failure",
		BirchSeedDefinition.id, Vector3(1.0, 0.0, 1.0), inventory.revision)
	_check(not failed.ok and failed.reason == &"save_failed"
		and inventory.get_quantity(BirchSeedDefinition.id) == 1
		and hotbar.snapshot().slots == expected_seed_slots
		and hotbar.selected_slot == PlayerHotbar.SLOT_COUNT - 1,
		"A failed planting save preserves the last seed and all assigned shortcut duplicates")
	store.fail_writes = false
	var planted := world.request_placement(&"debit_player", &"plant-last-seed",
		BirchSeedDefinition.id, Vector3(1.0, 0.0, 1.0), inventory.revision)
	var saved_result := store.read()
	var saved_snapshot: Dictionary = saved_result.get("snapshot", {})
	var saved_player: Dictionary = saved_snapshot.get("players", {}).get(&"debit_player", {})
	var saved_hotbar: Dictionary = saved_player.get("hotbar", {})
	_check(planted.ok and inventory.get_quantity(BirchSeedDefinition.id) == 0
		and hotbar.slots == PlayerHotbar.empty_slots()
		and hotbar.selected_slot == PlayerHotbar.SLOT_COUNT - 1
		and saved_result.get("error", ERR_FILE_NOT_FOUND) == OK
		and saved_player.get("inventory", {}).get("quantities", {}).get(BirchSeedDefinition.id, 0) == 0
		and saved_hotbar.get("slots", []) == PlayerHotbar.empty_slots()
		and saved_hotbar.get("selected_slot", -1) == PlayerHotbar.SLOT_COUNT - 1,
		"The successful debit saves normalized shortcuts with inventory and keeps the selected index")
	world.free()
	var reopened := ColonyWorldScript.new()
	var restored_inventory := PlayerInventory.new()
	var restored_hotbar := PlayerHotbar.new()
	var restored_body := Node3D.new()
	root.add_child(restored_body)
	_check(reopened.configure(ColonySaveStoreScript.new(save_path))
		and reopened.register_actor(&"debit_player", restored_inventory, restored_body, restored_hotbar)
		and restored_inventory.get_quantity(BirchSeedDefinition.id) == 0
		and restored_hotbar.slots == PlayerHotbar.empty_slots()
		and restored_hotbar.selected_slot == PlayerHotbar.SLOT_COUNT - 1,
		"Reopening reads the debit and cleared shortcuts without a later save call")
	reopened.free()
	body.queue_free()
	restored_body.queue_free()
	_cleanup_save(save_path)


func _validate_reach(actor_body: Node3D) -> bool:
	return bool(actor_body.get_meta("pickup_reachable", false))


func _validate_test_placement(_actor_position: Vector3, target: Vector3,
		definition: ColonyPlaceableDefinition, _placements: Array) -> Dictionary:
	return {
		"ok": true,
		"position": target,
		"transform": Transform3D(Basis.IDENTITY, target),
		"cell": Vector2i.ZERO,
		"chunk_id": &"authority_test",
		"footprint_radius_m": definition.footprint_radius_m if definition != null else 0.0,
	}


func _cleanup_save(path: String) -> void:
	for suffix in ["", ".previous", ".pending"]:
		var candidate: String = path + suffix
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))
