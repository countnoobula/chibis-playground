extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")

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
	var memory_world := ColonyWorldScript.new()
	_check(memory_world.configure(ColonySaveStoreScript.new("")),
		"A world can configure with an isolated memory-only save store")
	var unavailable_preview := memory_world.preview_placement(&"missing.actor", &"seed.birch", Vector3(3, 0, 5))
	_check(not unavailable_preview.ok and unavailable_preview.reason == &"actor_unregistered"
		and unavailable_preview.position == Vector3(3, 0, 5),
		"An unavailable actor gets a stable preview reason and target position for its ghost")
	var clock_events: Array[int] = []
	memory_world.clock_advanced.connect(func(tick: int) -> void: clock_events.append(tick))
	_check(memory_world.advance_ticks(4) == OK and memory_world.world_clock_tick == 4
		and clock_events == [4], "Controlled ticks advance and publish the shared world clock")
	var memory_snapshot := memory_world.snapshot()
	_check(memory_snapshot.schema_version == 1 and memory_snapshot.world.placements.is_empty()
		and memory_snapshot.players.is_empty(), "The versioned snapshot separates world and player records")
	memory_world.free()

	var save_path := "user://test-colony-world-core.save"
	_cleanup_save(save_path)
	var first_world := ColonyWorldScript.new()
	var save_store := FailingStore.new(save_path)
	var validator := Callable(self, "_validate_placement")
	_check(first_world.configure(save_store, validator),
		"A custom-path world configures with its live validation seam")
	var inventory := PlayerInventory.new()
	var hotbar := PlayerHotbar.new()
	var actor_body := Node3D.new()
	root.add_child(actor_body)
	var seed_definition := ItemDefinition.new()
	seed_definition.id = &"test.sapling_seed"
	seed_definition.display_name = "Test Sapling"
	seed_definition.max_stack = 8
	var fiber_definition := ItemDefinition.new()
	fiber_definition.id = &"test.fiber"
	fiber_definition.display_name = "Test Fiber"
	fiber_definition.max_stack = 20
	var placeable_definition := ColonyPlaceableDefinition.new()
	placeable_definition.definition_id = &"test.forked_birch"
	placeable_definition.version = 2
	placeable_definition.seed = 29
	placeable_definition.footprint_radius_m = 0.7
	placeable_definition.material_costs = {seed_definition.id: 1, fiber_definition.id: 2}
	seed_definition.placeable_definition = placeable_definition
	_check(inventory.register_definition(seed_definition) and inventory.register_definition(fiber_definition)
		and first_world.register_actor(&"test_player", inventory, actor_body, hotbar)
		and inventory.get_quantity(&"seed.birch") == 3
		and hotbar.slots == PlayerHotbar.empty_slots()
		and first_world.snapshot().players[&"test_player"].hotbar.slots == PlayerHotbar.empty_slots(),
		"A new actor receives starter seeds and saves a six-slot empty hotbar once")
	_check(inventory.try_add(seed_definition, 1) == 1
		and hotbar.assign(0, seed_definition.id)
		and hotbar.assign(PlayerHotbar.SLOT_COUNT - 1, seed_definition.id)
		and hotbar.select(PlayerHotbar.SLOT_COUNT - 1),
		"An actor can gather a placeable seed and assign it to a shortcut")
	var preview_position := Vector3(4, 0, 7)
	var material_preview := first_world.preview_placement(&"test_player", seed_definition.id, Vector3(8, 0, 8))
	_check(not material_preview.ok and material_preview.reason == &"insufficient_materials"
		and material_preview.position == Vector3(8, 2, 8) and not material_preview.reason_text.is_empty(),
		"An insufficient-material preview keeps its ghost position and friendly reason")
	_check(inventory.try_add(fiber_definition, 2) == 2,
		"The actor can gather the second required construction material")
	var valid_preview := first_world.preview_placement(&"test_player", seed_definition.id, preview_position)
	_check(valid_preview.ok and valid_preview.position == Vector3(4, 2, 7),
		"A valid preview returns the validator's snapped ground position")
	var invalid_request := first_world.request_placement(&"test_player", &"invalid", seed_definition.id,
		Vector3(-1, 0, 0), inventory.revision)
	_check(invalid_request is ColonyPlacementResult and not invalid_request.ok
		and invalid_request.reason == &"path_clearance" and invalid_request.position == Vector3(-1, 2, 0)
		and inventory.get_quantity(seed_definition.id) == 1
		and first_world.snapshot().world.placements.is_empty(),
		"A typed invalid-ground result preserves its reason and snapped target without a debit or record")
	var stale_request := first_world.request_placement(&"test_player", &"stale", seed_definition.id,
		preview_position, inventory.revision - 1)
	_check(not stale_request.ok and stale_request.reason == &"stale_inventory_revision",
		"A stale confirmation is rejected before committing")
	var accepted_records: Array[Dictionary] = []
	first_world.placement_committed.connect(func(record: Dictionary) -> void: accepted_records.append(record))
	var committed := first_world.request_placement(&"test_player", &"plant-29", seed_definition.id,
		preview_position, inventory.revision)
	_check(committed is ColonyPlacementResult and committed.ok and inventory.get_quantity(seed_definition.id) == 0
		and committed.record.object_id == &"object:test_player:plant-29"
		and committed.record.definition_version == 2 and committed.record.seed == 29
		and committed.record.footprint_radius_m == 0.7 and committed.record.planted_tick == 0
		and committed.to_dictionary().get("record", {}) == committed.record,
		"Placement saves the versioned tree record and seed debit as one operation")
	var replayed := first_world.request_placement(&"test_player", &"plant-29", seed_definition.id,
		preview_position, inventory.revision - 1)
	var reused := first_world.request_placement(&"test_player", &"plant-29", seed_definition.id,
		Vector3(5, 0, 7), inventory.revision - 1)
	_check(replayed is ColonyPlacementResult and replayed.ok and replayed.replayed
		and replayed.to_dictionary().get("replayed", false)
		and replayed.record == committed.record
		and not reused.ok and reused.reason == &"request_id_reused"
		and accepted_records.size() == 1,
		"Exact retries replay once while a changed request payload is rejected")
	_check(first_world.advance_ticks(3) == OK and first_world.record_source_remaining(&"test_player", &"gather.pebble.01", 2) == OK,
		"Clock and gathering state commit to the same world save")
	var live_clock_events: Array[int] = []
	first_world.clock_advanced.connect(func(tick: int) -> void: live_clock_events.append(tick))
	save_store.fail_writes = true
	var failed_clock_write := first_world.advance_ticks(2)
	var saved_before_live_clock := ColonySaveStoreScript.new(save_path).read()
	_check(failed_clock_write == ERR_FILE_CANT_WRITE and first_world.world_clock_tick == 5
		and live_clock_events == [5]
		and int(saved_before_live_clock.get("snapshot", {}).get("world", {}).get("world_clock_tick", -1)) == 3,
		"A failed clock save still emits the live tick while disk keeps its older saved tick")
	var pebble_definition := inventory.get_definition(&"material.river_pebble")
	inventory.try_add(pebble_definition, 2)
	save_store.fail_writes = true
	var failed_source_save := first_world.record_source_remaining(&"test_player", &"gather.pebble.01", 1)
	var paired_memory := first_world.snapshot()
	var paired_player: Dictionary = paired_memory.players.test_player
	_check(failed_source_save == ERR_FILE_CANT_WRITE and paired_memory.world.source_remaining_counts[&"gather.pebble.01"] == 1
		and paired_player.inventory.quantities[&"material.river_pebble"] == 2,
		"A failed source write keeps accepted inventory and remaining source paired in memory")
	save_store.fail_writes = false
	_check(first_world.save_now() == OK, "A later periodic or exit retry writes the paired gathering snapshot")
	first_world.free()
	var reopened_world := ColonyWorldScript.new()
	_check(reopened_world.configure(ColonySaveStoreScript.new(save_path), validator)
		and reopened_world.world_clock_tick == 5
		and reopened_world.placements_for_cell(Vector2i(4, 7)).size() == 1
		and reopened_world.source_remaining_count(&"gather.pebble.01") == 1,
		"A reopened world restores its clock, placement, and last accepted gathered source count")
	var restored_inventory := PlayerInventory.new()
	restored_inventory.register_definition(seed_definition)
	restored_inventory.register_definition(fiber_definition)
	var restored_hotbar := PlayerHotbar.new()
	_check(reopened_world.register_actor(&"test_player", restored_inventory, actor_body, restored_hotbar)
		and restored_inventory.get_quantity(&"seed.birch") == 3
		and restored_inventory.get_quantity(seed_definition.id) == 0
		and restored_inventory.get_quantity(&"material.river_pebble") == 2
		and restored_hotbar.slots == PlayerHotbar.empty_slots()
		and restored_hotbar.selected_slot == PlayerHotbar.SLOT_COUNT - 1,
		"Reopening restores private inventory and clears all depleted shortcuts while preserving selection")
	var malformed_hotbar_path := "user://test-colony-world-malformed-hotbar.save"
	_cleanup_save(malformed_hotbar_path)
	var malformed_hotbar_snapshot := reopened_world.snapshot()
	malformed_hotbar_snapshot.players[&"test_player"]["hotbar"] = {
		"version": PlayerHotbar.SNAPSHOT_VERSION,
		"slots": [&"", &"", &"", &"", &""],
		"selected_slot": 0,
	}
	var malformed_hotbar_world := ColonyWorldScript.new()
	_check(ColonySaveStoreScript.new(malformed_hotbar_path).write(malformed_hotbar_snapshot) == OK
		and not malformed_hotbar_world.configure(ColonySaveStoreScript.new(malformed_hotbar_path)),
		"World startup rejects a malformed five-slot hotbar before registering an actor")
	malformed_hotbar_world.free()
	reopened_world.free()
	actor_body.queue_free()
	_cleanup_save(save_path)
	_cleanup_save(malformed_hotbar_path)

	var corrupt_path := "user://test-colony-world-corrupt.save"
	_cleanup_save(corrupt_path)
	var duplicate_placement := {
		"object_id": &"duplicate.object",
		"actor_id": &"test_player",
		"definition_id": &"tree.forked_birch",
		"definition_version": 1,
		"footprint_radius_m": 0.7,
		"cell": Vector2i(4, 7),
		"transform": Transform3D.IDENTITY,
		"planted_tick": 0,
	}
	var invalid_snapshot := {
		"schema_version": 1,
		"world": {
			"world_clock_tick": 0,
			"placements": [duplicate_placement, duplicate_placement.duplicate(true)],
			"placement_receipts": {},
			"reclaimed_object_ids": [],
			"source_remaining_counts": {},
		},
		"players": {},
	}
	var corrupt_store := ColonySaveStoreScript.new(corrupt_path)
	var corrupt_world := ColonyWorldScript.new()
	_check(corrupt_store.write(invalid_snapshot) == OK and not corrupt_world.configure(corrupt_store),
		"World startup rejects snapshots with duplicated object IDs")
	corrupt_world.free()
	_cleanup_save(corrupt_path)

	print("=== COLONY WORLD CORE: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _cleanup_save(path: String) -> void:
	for suffix in ["", ".previous", ".pending"]:
		var absolute_path := ProjectSettings.globalize_path(path + suffix)
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(absolute_path)


func _validate_placement(
	_actor_position: Vector3,
	target: Vector3,
	_definition: ColonyPlaceableDefinition,
	occupied_records: Array
) -> Dictionary:
	var snapped := Vector3(target.x, 2.0, target.z)
	if target.x < 0.0:
		return {"ok": false, "reason": &"path_clearance", "position": snapped}
	var cell := Vector2i(roundi(target.x), roundi(target.z))
	for record: Dictionary in occupied_records:
		if record.get("cell", Vector2i.ZERO) == cell:
			return {"ok": false, "reason": &"occupied", "position": snapped}
	return {"ok": true, "position": snapped, "cell": cell, "chunk_id": &"test_chunk"}
