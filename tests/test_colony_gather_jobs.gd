extends SceneTree

const ColonyWorldScript := preload("res://features/colony/colony_world.gd")
const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const BranchWoodDefinition: ItemDefinition = preload("res://features/items/branch_wood/branch_wood.tres")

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
	var fallback_item := ItemDefinition.new()
	fallback_item.placeable_definition = Resource.new()
	fallback_item.placeable_definition_path = "res://features/colony/placeables/supply_bin.tres"
	var fallback_placeable := fallback_item.get_placeable_definition()
	_check(fallback_placeable != null and fallback_placeable.definition_id == &"colony.supply_bin",
		"An explicit placeable path repairs an untyped nested Resource in an exported item")
	var save_path := "user://test-colony-gather-jobs.save"
	_cleanup_save(save_path)
	var world := ColonyWorldScript.new()
	_check(world.configure(ColonySaveStoreScript.new(save_path), Callable(self, "_validate_placement")),
		"Gather authority configures with an isolated durable store")
	var inventory := PlayerInventory.new()
	var hotbar := PlayerHotbar.new()
	var actor_body := Node3D.new()
	actor_body.position = Vector3(38.0, 6.22, 17.6)
	root.add_child(actor_body)
	_check(world.register_actor(&"worker_owner", inventory, actor_body, hotbar)
		and inventory.try_add(BranchWoodDefinition, 6) == 6
		and world.configure_gather_worker(&"fern", Vector3(38.0, 6.22, 17.6), Vector3(34.0, 5.54, 20.5), 3, 6),
		"A registered actor owns six wood and Fern's authored patch has two batches")
	var bin := world.request_placement(&"worker_owner", &"build-bin", BranchWoodDefinition.id,
		Vector3(39.0, 0.0, 18.0), inventory.revision)
	var bin_id: StringName = bin.record.get("object_id", &"")
	_check(bin is ColonyPlacementResult and bin.ok and bin_id == &"object:worker_owner:build-bin"
		and inventory.get_quantity(BranchWoodDefinition.id) == 3,
		"The committed bin costs three wood and supplies a stable job destination")
	_check(world.request_gather_order(&"worker_owner", &"bad-worker", &"missing", bin_id).reason == &"worker_unavailable"
		and world.request_gather_order(&"worker_owner", &"bad-bin", &"fern", &"missing.bin").reason == &"supply_bin_unavailable",
		"Orders reject an unknown worker and an uncommitted or wrong bin")
	actor_body.global_position = Vector3(100.0, 0.0, 100.0)
	var out_of_range := world.request_gather_order(&"worker_owner", &"far-away", &"fern", bin_id)
	actor_body.global_position = Vector3(38.0, 6.22, 17.6)
	_check(out_of_range.reason == &"actor_out_of_range" and not out_of_range.reason_text.is_empty(),
		"The authority rejects distant orders with friendly guidance")
	var cancel_order := world.request_gather_order(&"worker_owner", &"cancel-me", &"fern", bin_id)
	var replay_cancel_order := world.request_gather_order(&"worker_owner", &"cancel-me", &"fern", bin_id)
	var reused_order := world.request_gather_order(&"worker_owner", &"cancel-me", &"fern", &"other.bin")
	_check(cancel_order is ColonyGatherJobResult and replay_cancel_order is ColonyGatherJobResult
		and cancel_order.ok and replay_cancel_order.ok and replay_cancel_order.replayed
		and replay_cancel_order.record == cancel_order.record
		and not reused_order.ok and reused_order.reason == &"request_id_reused",
		"Accepted gather orders replay idempotently and reject changed payloads")
	_check(world.request_gather_order(&"worker_owner", &"busy", &"fern", bin_id).reason == &"worker_busy",
		"A worker cannot accept concurrent orders")
	var cancel_id: StringName = cancel_order.job_id
	var cancelled := world.request_cancel_job(&"worker_owner", &"cancel-request", cancel_id)
	var cancelled_replay := world.request_cancel_job(&"worker_owner", &"cancel-request", cancel_id)
	_check(cancelled.ok and cancelled.record.phase == &"cancelled" and cancelled_replay.replayed
		and world.source_remaining_count(&"gather.branch_patch.fern") == 6,
		"A pending job can be cancelled once without consuming patch capacity")
	_check(world.advance_ticks(1) == OK and world.gather_job_for_worker(&"fern").phase == &"cancelled",
		"The cancelled job remains queryable after its return segment completes")

	var accepted := world.request_gather_order(&"worker_owner", &"gather-one", &"fern", bin_id)
	_check(accepted is ColonyGatherJobResult and accepted.ok and accepted.record.phase == &"pending",
		"Fern accepts a new order after the cancelled return completes")
	_check(world.advance_ticks(1) == OK and world.gather_job_for_worker(&"fern").phase == &"outbound",
		"The shared clock advances the job from pending to outbound")
	_check(world.advance_ticks(3) == OK and world.gather_job_for_worker(&"fern").phase == &"working",
		"Outbound travel lasts its recorded ticks before work starts")
	_check(world.advance_ticks(3) == OK and world.gather_job_for_worker(&"fern").phase == &"delivering"
		and world.gather_job_for_worker(&"fern").gathered_count == 3
		and world.source_remaining_count(&"gather.branch_patch.fern") == 3,
		"Completing work debits the finite patch exactly when delivery begins")
	var in_flight := world.gather_job_for_worker(&"fern")
	_check(world.gather_worker_position(&"fern", in_flight.phase_start_tick) == in_flight.from_position
		and world.gather_worker_position(&"fern", in_flight.phase_end_tick) == in_flight.to_position,
		"Worker position is a deterministic interpolation from saved phase endpoints")
	world.unregister_actor(&"worker_owner")
	world.free()

	var resumed_world := ColonyWorldScript.new()
	var resumed_inventory := PlayerInventory.new()
	var resumed_hotbar := PlayerHotbar.new()
	var resumed_body := Node3D.new()
	resumed_body.position = Vector3(38.0, 6.22, 17.6)
	root.add_child(resumed_body)
	_check(resumed_world.configure(ColonySaveStoreScript.new(save_path), Callable(self, "_validate_placement"))
		and resumed_world.configure_gather_worker(&"fern", Vector3(38.0, 6.22, 17.6), Vector3(34.0, 5.54, 20.5), 3, 6)
		and resumed_world.register_actor(&"worker_owner", resumed_inventory, resumed_body, resumed_hotbar)
		and resumed_world.gather_job_for_worker(&"fern").phase == &"delivering"
		and resumed_world.source_remaining_count(&"gather.branch_patch.fern") == 3,
		"Reopening restores an in-flight delivery, patch debit, and private actor state")
	var bin_events: Array[int] = []
	var job_events: Array[StringName] = []
	resumed_world.bin_supplies_changed.connect(func(_bin_id: StringName, count: int) -> void: bin_events.append(count))
	resumed_world.gather_order_updated.connect(func(record: Dictionary) -> void: job_events.append(record.phase))
	_check(resumed_world.advance_ticks(4) == OK
		and resumed_world.get_bin_delivered_count(bin_id) == 3
		and bin_events == [3] and job_events == [&"delivered"],
		"Delivery atomically credits the bin once and publishes committed state")
	var terminal := resumed_world.gather_job_for_worker(&"fern")
	_check(terminal.phase == &"delivered" and terminal.delivered_count == 3 and terminal.delivery_applied
		and resumed_world.request_gather_order(&"worker_owner", &"gather-one", &"fern", bin_id).replayed,
		"Completed work and its idempotency receipt survive delivery and replay")
	var second_batch := resumed_world.request_gather_order(&"worker_owner", &"gather-two", &"fern", bin_id)
	_check(second_batch is ColonyGatherJobResult and second_batch.ok and resumed_world.advance_ticks(11) == OK
		and resumed_world.get_bin_delivered_count(bin_id) == 6
		and resumed_world.source_remaining_count(&"gather.branch_patch.fern") == 0,
		"The finite patch can fund its second batch and the bin accumulates both deliveries")
	var exhausted := resumed_world.request_gather_order(&"worker_owner", &"patch-empty", &"fern", bin_id)
	var exhausted_blob := exhausted.to_dictionary()
	_check(exhausted is ColonyGatherJobResult and exhausted.reason == &"patch_depleted"
		and not exhausted.reason_text.is_empty() and exhausted_blob.has("reason_text")
		and exhausted_blob.get("branch_wood_in_bin", false),
		"A depleted patch result keeps friendly guidance and legacy bin stock context when serialized")
	resumed_world.unregister_actor(&"worker_owner")
	resumed_world.free()
	var reopened_again := ColonyWorldScript.new()
	_check(reopened_again.configure(ColonySaveStoreScript.new(save_path), Callable(self, "_validate_placement"))
		and reopened_again.get_bin_delivered_count(bin_id) == 6
		and reopened_again.gather_job_for_worker(&"fern").phase == &"delivered",
		"A second reopen retains the terminal job and both delivered bin batches")
	reopened_again.free()
	actor_body.queue_free()
	resumed_body.queue_free()
	_cleanup_save(save_path)
	print("=== COLONY GATHER JOBS: %d passed, %d failed ===" % [_passed, _failed])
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
	return {"ok": true, "position": position, "cell": cell, "chunk_id": &"gather_test"}
