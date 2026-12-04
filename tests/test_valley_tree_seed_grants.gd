extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const BONUS_SEEDS: Array[ItemDefinition] = preload("res://features/items/inventory/valley_tree_seeds.gd").BONUS_SEEDS
const GRANT_KEY := "item_grants"
const GRANT_ID := "first_steps_valley_tree_seeds_v1"
const ACTOR_ID: StringName = &"legacy_tree_player"
const SEED_IDS: Array[StringName] = [
	&"seed.oak", &"seed.fir", &"seed.rowan", &"seed.elder",
	&"seed.creek_tree", &"seed.hazel", &"seed.willow",
]

class FailingStore extends ColonySaveStore:
	var fail_writes := false

	func write(snapshot: Dictionary) -> Error:
		if fail_writes:
			return ERR_FILE_CANT_WRITE
		return super.write(snapshot)

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var save_path := "user://test-valley-tree-seed-grants-%d.save" % OS.get_process_id()
	_cleanup_save(save_path)
	var store := FailingStore.new(save_path)
	var seed_test_world := ColonyWorldScript.new()
	_check(seed_test_world.configure(store, Callable(self, "_validate_placement")),
		"the authority opens a save store for tree seed grant coverage")
	var seed_test_inventory := PlayerInventory.new()
	var seed_test_hotbar := PlayerHotbar.new()
	var seed_test_body := Node3D.new()
	root.add_child(seed_test_body)
	_check(seed_test_world.register_actor(ACTOR_ID, seed_test_inventory, seed_test_body, seed_test_hotbar),
		"a new authority player binds normally")
	var all_new_seeds_present := seed_test_inventory.get_quantity(&"seed.birch") == 3
	var catalog_ids: Array[StringName] = []
	for seed_id: StringName in SEED_IDS:
		all_new_seeds_present = all_new_seeds_present \
			and seed_test_inventory.get_quantity(seed_id) == 1 \
			and seed_test_inventory.get_definition(seed_id) != null
	for definition: ItemDefinition in BONUS_SEEDS:
		catalog_ids.append(definition.id)
		all_new_seeds_present = all_new_seeds_present \
			and seed_test_inventory.get_definition(definition.id) == definition
	_check(all_new_seeds_present,
		"a fresh player keeps three Birch starters and receives one of each catalog bonus seed")
	_check(catalog_ids == SEED_IDS, "the grant catalog uses the approved species order")

	for item_id: StringName in [&"strawberry", &"material.river_pebble", &"material.branch_wood"]:
		var definition := seed_test_inventory.get_definition(item_id)
		seed_test_inventory.try_add(definition, 2)
	seed_test_hotbar.assign(0, &"seed.birch")
	_check(seed_test_world.save_now() == OK,
		"the fresh record can be saved before constructing its legacy form")
	var legacy_snapshot := seed_test_world.snapshot()
	var legacy_record: Dictionary = legacy_snapshot.players[ACTOR_ID].duplicate(true)
	var legacy_inventory: Dictionary = legacy_record.inventory.duplicate(true)
	legacy_inventory["quantities"] = {
		&"seed.birch": 3,
		&"strawberry": 2,
		&"material.river_pebble": 2,
		&"material.branch_wood": 2,
	}
	legacy_inventory["revision"] = 41
	legacy_record["inventory"] = legacy_inventory
	legacy_record.erase(GRANT_KEY)
	legacy_record["legacy_sentinel"] = {"keep": true}
	legacy_snapshot.players[ACTOR_ID] = legacy_record
	_check(store.write(legacy_snapshot) == OK,
		"the test store can represent an old save without a grant marker")
	seed_test_world.free()
	seed_test_body.free()

	store.fail_writes = true
	var failed_bind_world := ColonyWorldScript.new()
	_check(failed_bind_world.configure(store, Callable(self, "_validate_placement")),
		"the old host save remains playable while writes fail")
	var failed_bind_inventory := PlayerInventory.new()
	failed_bind_inventory.max_slots = 5
	var failed_bind_hotbar := PlayerHotbar.new()
	var failed_bind_body := Node3D.new()
	root.add_child(failed_bind_body)
	_check(failed_bind_world.register_actor(ACTOR_ID, failed_bind_inventory,
		failed_bind_body, failed_bind_hotbar),
		"an existing player can bind even when its bonus grant cannot be persisted")
	var disk_after_failure: Dictionary = store.read().get("snapshot", {})
	var disk_player_after_failure: Dictionary = disk_after_failure.get("players", {}).get(ACTOR_ID, {})
	_check(failed_bind_inventory.get_quantity(&"seed.oak") == 0
		and disk_player_after_failure.get(GRANT_KEY, {}).get(GRANT_ID, []).is_empty()
		and failed_bind_inventory.get_quantity(&"seed.birch") == 3
		and failed_bind_inventory.get_quantity(&"strawberry") == 2
		and failed_bind_inventory.get_quantity(&"material.river_pebble") == 2
		and failed_bind_inventory.get_quantity(&"material.branch_wood") == 2,
		"a failed write applies neither a partial seed nor its marker and keeps old inventory intact")

	store.fail_writes = false
	var concurrent_id: StringName = &"concurrent_player"
	var concurrent_inventory := PlayerInventory.new()
	var concurrent_hotbar := PlayerHotbar.new()
	var concurrent_body := Node3D.new()
	root.add_child(concurrent_body)
	_check(failed_bind_world.register_actor(concurrent_id, concurrent_inventory,
		concurrent_body, concurrent_hotbar),
		"a second player can join the same authority while an old save is loaded")
	concurrent_inventory.try_add(concurrent_inventory.get_definition(&"strawberry"), 4)
	concurrent_hotbar.assign(0, &"seed.oak")

	failed_bind_world.unregister_actor(ACTOR_ID)
	var retry_inventory := PlayerInventory.new()
	retry_inventory.max_slots = 5
	var retry_hotbar := PlayerHotbar.new()
	var retry_body := Node3D.new()
	root.add_child(retry_body)
	_check(failed_bind_world.register_actor(ACTOR_ID, retry_inventory, retry_body, retry_hotbar),
		"a later bind retries the previously undelivered tree seeds")
	var record_after_bind: Dictionary = failed_bind_world.snapshot().players[ACTOR_ID]
	var delivered_after_bind: Array = record_after_bind.get(GRANT_KEY, {}).get(GRANT_ID, [])
	_check(retry_inventory.get_quantity(&"seed.oak") == 1
		and delivered_after_bind == [&"seed.oak"]
		and record_after_bind.get("legacy_sentinel", {}).get("keep", false)
		and retry_hotbar.slots[0] == &"seed.birch",
		"one available slot grants only the first species and preserves old player fields and shortcuts")
	var concurrent_record: Dictionary = failed_bind_world.snapshot().players[concurrent_id]
	_check(concurrent_record.inventory.quantities.get(&"strawberry", 0) == 4
		and concurrent_record.hotbar.slots[0] == &"seed.oak",
		"a seed grant save also syncs other bound players’ pending inventory and hotbar state")

	var stale_revision := retry_inventory.revision - 1
	var stale_placement := failed_bind_world.request_placement(ACTOR_ID, &"stale-oak",
		&"seed.oak", Vector3(3.0, 0.0, 5.0), stale_revision)
	_check(not stale_placement.ok and stale_placement.reason == &"stale_inventory_revision"
		and retry_inventory.get_quantity(&"seed.fir") == 0,
		"a stale placement cannot trigger a grant or change the current inventory")
	var plant_revision := retry_inventory.revision
	var planted_oak := failed_bind_world.request_placement(ACTOR_ID, &"plant-oak",
		&"seed.oak", Vector3(3.0, 0.0, 5.0), plant_revision)
	var record_after_plant: Dictionary = failed_bind_world.snapshot().players[ACTOR_ID]
	var delivered_after_plant: Array = record_after_plant.get(GRANT_KEY, {}).get(GRANT_ID, [])
	_check(planted_oak.ok and retry_inventory.get_quantity(&"seed.oak") == 0
		and retry_inventory.get_quantity(&"seed.fir") == 1
		and delivered_after_plant == [&"seed.oak", &"seed.fir"],
		"the successful planting transaction spends Oak and atomically fills its freed slot with Fir")
	var replayed_plant := failed_bind_world.request_placement(ACTOR_ID, &"plant-oak",
		&"seed.oak", Vector3(3.0, 0.0, 5.0), plant_revision)
	_check(replayed_plant.ok and replayed_plant.replayed
		and retry_inventory.get_quantity(&"seed.fir") == 1
		and failed_bind_world.snapshot().players[ACTOR_ID][GRANT_KEY][GRANT_ID].size() == 2,
		"retrying the accepted planting receipt does not repeat the grant")

	var replica_world := ColonyWorldScript.new()
	var replica_inventory := PlayerInventory.new()
	var replica_hotbar := PlayerHotbar.new()
	var replica_body := Node3D.new()
	root.add_child(replica_body)
	var replica_ready := replica_world.configure_readonly_replica(
		ACTOR_ID, replica_inventory, replica_body, replica_hotbar)
	var replica_cells: Dictionary = {}
	for placement: Dictionary in failed_bind_world.snapshot().world.placements:
		var cell: Vector2i = placement.get("cell", Vector2i.ZERO)
		if not replica_cells.has(cell):
			replica_cells[cell] = {
				"placements": [], "sources": [], "bin_counts": {}, "jobs": {},
				"gather_patch_stock": {},
			}
		replica_cells[cell].placements.append(placement)
	var late_join_state := {
		"tick": failed_bind_world.world_clock_tick,
		"cells": replica_cells,
		"player": failed_bind_world.private_player_snapshot(ACTOR_ID),
		"lookout_bench": failed_bind_world.lookout_bench_snapshot(),
		"lookout_traveller_stage": failed_bind_world.lookout_traveller_stage(),
	}
	_check(replica_ready and replica_inventory.get_definition(&"seed.fir") != null
		and replica_world.apply_readonly_replica_state(late_join_state)
		and replica_inventory.get_quantity(&"seed.fir") == 1
		and replica_inventory.get_quantity(&"seed.oak") == 0,
		"a late LAN replica accepts the host inventory and planted record using the shared seed catalog")

	failed_bind_world.unregister_actor(ACTOR_ID)
	var expanded_inventory := PlayerInventory.new()
	expanded_inventory.max_slots = 16
	var expanded_hotbar := PlayerHotbar.new()
	var expanded_body := Node3D.new()
	root.add_child(expanded_body)
	_check(failed_bind_world.register_actor(ACTOR_ID, expanded_inventory, expanded_body, expanded_hotbar),
		"a later larger inventory can receive the remaining undelivered species")
	var completed_record: Dictionary = failed_bind_world.snapshot().players[ACTOR_ID]
	var completed_ids: Array = completed_record.get(GRANT_KEY, {}).get(GRANT_ID, [])
	var all_remaining_present := completed_ids == SEED_IDS
	for seed_id: StringName in SEED_IDS.slice(1):
		all_remaining_present = all_remaining_present and expanded_inventory.get_quantity(seed_id) == 1
	_check(all_remaining_present and expanded_inventory.get_quantity(&"seed.oak") == 0
		and expanded_inventory.get_quantity(&"seed.birch") == 3
		and expanded_inventory.get_quantity(&"material.branch_wood") == 2,
		"undelivered entries arrive later while the spent Oak is never duplicated and legacy items remain")

	var host_player_state := failed_bind_world.private_player_snapshot(ACTOR_ID)
	var reopened_world := ColonyWorldScript.new()
	_check(reopened_world.configure(store, Callable(self, "_validate_placement")),
		"the host can reopen after the completed seed grant")
	var reopened_inventory := PlayerInventory.new()
	reopened_inventory.max_slots = 16
	var reopened_hotbar := PlayerHotbar.new()
	var reopened_body := Node3D.new()
	root.add_child(reopened_body)
	_check(reopened_world.register_actor(ACTOR_ID, reopened_inventory, reopened_body, reopened_hotbar)
		and reopened_inventory.get_quantity(&"seed.oak") == 0
		and reopened_inventory.get_quantity(&"seed.fir") == 1
		and reopened_inventory.get_quantity(&"seed.willow") == 1
		and reopened_world.snapshot().players[ACTOR_ID][GRANT_KEY][GRANT_ID] == SEED_IDS,
		"reopen keeps the delivered-and-spent marker and does not grant those seeds again")
	_check(host_player_state.inventory == reopened_inventory.snapshot(),
		"the host’s completed inventory snapshot is stable across reopen")
	var malformed_path := "user://test-valley-tree-seed-grants-malformed-%d.save" % OS.get_process_id()
	_cleanup_save(malformed_path)
	var malformed_snapshot := failed_bind_world.snapshot()
	malformed_snapshot.players[ACTOR_ID][GRANT_KEY][GRANT_ID] = [&"seed.oak", &"seed.invalid"]
	var malformed_store := ColonySaveStoreScript.new(malformed_path)
	var malformed_world := ColonyWorldScript.new()
	_check(malformed_store.write(malformed_snapshot) == OK
		and not malformed_world.configure(malformed_store),
		"startup rejects a grant marker that names a non-catalog tree seed")

	replica_world.free()
	malformed_world.free()
	reopened_world.free()
	failed_bind_world.free()
	replica_body.free()
	failed_bind_body.free()
	retry_body.free()
	expanded_body.free()
	reopened_body.free()
	concurrent_body.free()
	_cleanup_save(save_path)
	_cleanup_save(malformed_path)
	_finish()


func _validate_placement(
		_actor_position: Vector3,
		target: Vector3,
		_definition: ColonyPlaceableDefinition,
		_occupied_records: Array
	) -> Dictionary:
	return {
		"ok": true,
		"position": Vector3(target.x, 0.0, target.z),
		"cell": Vector2i(roundi(target.x), roundi(target.z)),
		"chunk_id": &"seed_grant_test",
	}


func _cleanup_save(path: String) -> void:
	for suffix in ["", ".previous", ".pending"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if condition:
		print("[PASS] ", description)
	else:
		_failures += 1
		printerr("[FAIL] ", description)
	return condition


func _finish() -> void:
	print("=== VALLEY TREE SEED GRANTS: %d passed, %d failed ===" % [_checks - _failures, _failures])
	quit(0 if _failures == 0 else 1)
