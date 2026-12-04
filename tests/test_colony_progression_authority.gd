extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const BranchWoodDefinition: ItemDefinition = preload("res://features/items/branch_wood/branch_wood.tres")
const PebbleDefinition: ItemDefinition = preload("res://features/items/inventory/river_pebble.tres")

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
	var save_path := "user://test-colony-progression-authority.save"
	_cleanup_save(save_path)
	var store := FailingStore.new(save_path)
	var world := ColonyWorldScript.new()
	_check(world.configure(store, Callable(self, "_validate_placement")),
		"Progression authority configures with a durable test store")
	var inventory := PlayerInventory.new()
	var hotbar := PlayerHotbar.new()
	var body := Node3D.new()
	root.add_child(body)
	_check(world.register_actor(&"progress_player", inventory, body, hotbar),
		"A stable player record is registered with default progression")
	var awards: Array[Dictionary] = []
	var placement_events: Array[Dictionary] = []
	world.progression_awarded.connect(func(actor_id: StringName, award: Dictionary) -> void:
		if actor_id == &"progress_player":
			awards.append(award))
	world.placement_committed.connect(func(record: Dictionary) -> void: placement_events.append(record))
	var initial := world.progression_snapshot(&"progress_player")
	_check(initial.xp == 0 and initial.level == 1 and initial.unlocked_ids.is_empty()
		and initial.activities.size() == 3,
		"The world exposes a flat complete level-one snapshot for a new player")

	var bench := world.definition_for_id(&"colony.trail_bench")
	_check(bench != null and bench.required_unlock == &"colony.trail_bench",
		"The trail bench definition is registered with its unlock requirement")
	inventory.try_add(PebbleDefinition, 2)
	inventory.try_add(BranchWoodDefinition, 6)
	var supply_bin_definition := world.definition_for_id(&"colony.supply_bin")
	var supply_bin_cost := 0
	if supply_bin_definition != null:
		supply_bin_cost = int(supply_bin_definition.material_costs.get(BranchWoodDefinition.id, 0))
	var supply_bin_preview := world.preview_placement(&"progress_player", BranchWoodDefinition.id, Vector3(10, 0, 10))
	_check(supply_bin_definition != null and supply_bin_definition.required_unlock.is_empty()
		and supply_bin_cost > 0 and inventory.get_quantity(BranchWoodDefinition.id) >= supply_bin_cost
		and world.progression_snapshot(&"progress_player").xp == 0
		and world.snapshot().world.placements.is_empty()
		and supply_bin_preview.ok and supply_bin_preview.definition_id == &"colony.supply_bin",
		"A fully funded Supply Bin previews at zero XP before any planting")
	var locked := world.request_placement(&"progress_player", &"locked-bench", PebbleDefinition.id,
		Vector3(8, 0, 8), inventory.revision)
	_check(not locked.ok and locked.reason == &"required_unlock_missing"
		and inventory.get_quantity(PebbleDefinition.id) == 2 and awards.is_empty(),
		"A locked build option is rejected without charging its materials or awarding XP")
	var seed_before_failed_save := inventory.get_quantity(&"seed.birch")
	var xp_before_failed_save := int(world.progression_snapshot(&"progress_player").xp)
	store.fail_writes = true
	var failed_placement := world.request_placement(&"progress_player", &"save-failed-plant", &"seed.birch",
		Vector3(4, 0, 4), inventory.revision)
	_check(failed_placement is ColonyPlacementResult and not failed_placement.ok
		and failed_placement.reason == &"save_failed"
		and inventory.get_quantity(&"seed.birch") == seed_before_failed_save
		and world.progression_snapshot(&"progress_player").xp == xp_before_failed_save
		and world.snapshot().world.placements.is_empty()
		and placement_events.is_empty() and awards.is_empty(),
		"A failed placement save emits no success and changes neither inventory nor XP")
	store.fail_writes = false

	_check(world.record_source_remaining(&"progress_player", &"progress.pebbles", 4, 0) == OK
		and inventory.try_add(PebbleDefinition, 2) == 2,
		"The gathering source is initialized and its accepted items enter inventory")
	store.fail_writes = true
	var failed_gather := world.record_source_remaining(&"progress_player", &"progress.pebbles", 2, 2)
	_check(failed_gather == ERR_FILE_CANT_WRITE and awards.is_empty()
		and world.progression_snapshot(&"progress_player").xp == 4
		and world.snapshot().world.source_remaining_counts[&"progress.pebbles"] == 2
		and world.snapshot().players.progress_player.inventory.quantities[&"material.river_pebble"] == 4,
		"A failed gather save stages XP, source remainder, and accepted inventory together without publishing")
	store.fail_writes = false
	_check(world.save_now() == OK and awards.size() == 1 and awards[0].amount == 4,
		"Retrying the accepted gather persists and publishes its award once")
	_check(world.record_source_remaining(&"progress_player", &"progress.pebbles", 2, 2) == OK
		and world.progression_snapshot(&"progress_player").xp == 4 and awards.size() == 1,
		"Repeating a source event cannot award gathering XP twice")

	var planted := world.request_placement(&"progress_player", &"plant-for-xp", &"seed.birch",
		Vector3(4, 0, 4), inventory.revision)
	_check(planted is ColonyPlacementResult and planted.ok and world.progression_snapshot(&"progress_player").xp == 10
		and awards.size() == 2 and awards[1].amount == 6
		and awards[1].completion_id == &"placement:object:progress_player:plant-for-xp",
		"A committed planting and seed debit award six XP under its stable placement ID")
	var built := world.request_placement(&"progress_player", &"build-bin-for-xp", BranchWoodDefinition.id,
		Vector3(7, 0, 7), inventory.revision)
	_check(built.ok and world.progression_snapshot(&"progress_player").xp == 20
		and world.progression_snapshot(&"progress_player").level == 2
		and world.progression_snapshot(&"progress_player").unlocked_ids.has(&"colony.trail_bench")
		and awards.size() == 3 and awards[2].amount == 10 and awards[2].unlocked
		and awards[2].snapshot.unlocked and awards[2].snapshot.xp == 20,
		"A committed build crosses the threshold and automatically unlocks the trail bench")
	var unlocked_preview := world.preview_placement(&"progress_player", PebbleDefinition.id, Vector3(9, 0, 9))
	_check(unlocked_preview.ok and unlocked_preview.definition_id == &"colony.trail_bench",
		"The first unlock is honored by authoritative placement validation")
	var bench_revision := inventory.revision
	var placed_bench := world.request_placement(&"progress_player", &"build-bench", PebbleDefinition.id,
		Vector3(9, 0, 9), bench_revision)
	var repeated_bench := world.request_placement(&"progress_player", &"build-bench", PebbleDefinition.id,
		Vector3(9, 0, 9), bench_revision)
	_check(placed_bench is ColonyPlacementResult and repeated_bench is ColonyPlacementResult
		and placed_bench.ok and repeated_bench.ok and repeated_bench.replayed
		and world.progression_snapshot(&"progress_player").xp == 30 and awards.size() == 4,
		"The unlocked bench commits once and request replay does not repeat its award")
	world.unregister_actor(&"progress_player")
	world.free()

	var reopened := ColonyWorldScript.new()
	var restored_inventory := PlayerInventory.new()
	var restored_hotbar := PlayerHotbar.new()
	var restored_body := Node3D.new()
	root.add_child(restored_body)
	_check(reopened.configure(ColonySaveStoreScript.new(save_path), Callable(self, "_validate_placement"))
		and reopened.register_actor(&"progress_player", restored_inventory, restored_body, restored_hotbar)
		and reopened.progression_snapshot(&"progress_player").xp == 30
		and reopened.progression_snapshot(&"progress_player").unlocked_ids.has(&"colony.trail_bench"),
		"Reopening restores XP and the earned unlock in the private player record")
	var replay_awards: Array[Dictionary] = []
	reopened.progression_awarded.connect(func(_actor_id: StringName, award: Dictionary) -> void: replay_awards.append(award))
	var replay_after_load := reopened.request_placement(&"progress_player", &"build-bench", PebbleDefinition.id,
		Vector3(9, 0, 9), bench_revision)
	_check(replay_after_load.ok and replay_after_load.replayed and replay_awards.is_empty()
		and reopened.record_source_remaining(&"progress_player", &"progress.pebbles", 2, 2) == OK
		and replay_awards.is_empty() and reopened.progression_snapshot(&"progress_player").xp == 30,
		"Reopened placement and gathering retries remain idempotent")
	reopened.unregister_actor(&"progress_player")
	reopened.free()
	restored_body.queue_free()
	body.queue_free()
	_cleanup_save(save_path)
	print("=== COLONY PROGRESSION AUTHORITY: %d passed, %d failed ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _cleanup_save(path: String) -> void:
	for suffix in ["", ".previous", ".pending"]:
		var candidate: String = path + suffix
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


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
	return {"ok": true, "position": position, "cell": cell, "chunk_id": &"progression_test"}
