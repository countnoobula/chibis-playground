class_name ColonyWorld
extends Node

## Authority for the loaded world's clock, private player records, shared edits,
## and replay receipts. The solo session and in-process peer adapter share these commands.

signal placement_committed(record: Dictionary)
signal clock_advanced(tick: int)
signal source_remaining_changed(source_id: StringName, remaining_count: int)
signal gather_order_updated(record: Dictionary)
signal bin_supplies_changed(object_id: StringName, count: int)
signal progression_awarded(actor_id: StringName, award: Dictionary)
signal pickup_committed(actor_id: StringName, result: Dictionary)
signal lookout_traveller_stage_changed(stage: StringName)
signal lookout_bench_state_changed(state: Dictionary)

const ColonySaveStore := preload("res://features/colony/colony_save_store.gd")
const GatherJobs := preload("res://features/colony/colony_gather_jobs.gd")
const ColonyCraftTrack: ColonySkillTrackDefinition = preload("res://features/colony/progression/colony_craft.tres")
const LOOKOUT_BENCH_DEFINITION: ColonyPlaceableDefinition = preload("res://features/colony/placeables/trail_bench.tres")
const BRANCH_WOOD_DEFINITION: ItemDefinition = preload("res://features/items/branch_wood/branch_wood.tres")
const ValleyTreeSeedsScript := preload("res://features/items/inventory/valley_tree_seeds.gd")
const ITEM_DEFINITIONS: Array[ItemDefinition] = [
	preload("res://features/items/inventory/strawberry.tres"),
	preload("res://features/items/inventory/river_pebble.tres"),
	preload("res://features/items/inventory/birch_seed.tres"),
	preload("res://features/items/branch_wood/branch_wood.tres"),
	preload("res://features/items/inventory/oak_seed.tres"),
	preload("res://features/items/inventory/fir_seed.tres"),
	preload("res://features/items/inventory/rowan_seed.tres"),
	preload("res://features/items/inventory/elder_seed.tres"),
	preload("res://features/items/inventory/creek_tree_seed.tres"),
	preload("res://features/items/inventory/hazel_seed.tres"),
	preload("res://features/items/inventory/willow_seed.tres"),
]
const SAVE_SCHEMA_VERSION := 1
const CLOCK_TICKS_PER_SECOND := 1.0
const LOOKOUT_TRAVELLER_ID := &"first_steps.creek_lookout.tired_traveller"
const LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED := &"undiscovered"
const LOOKOUT_TRAVELLER_STAGE_DISCOVERED := &"discovered"
const LOOKOUT_TRAVELLER_STAGE_RESTING := &"resting"
const LOOKOUT_TRAVELLER_REACH_M := 4.0
const LOOKOUT_BENCH_ID := &"first_steps.creek_lookout.trail_bench"
const LOOKOUT_BENCH_REACH_M := 4.0
const LOOKOUT_BIN_WITHDRAW_REACH_M := 3.1
const LOOKOUT_RECOVERY_AVAILABLE := &"available"
const LOOKOUT_RECOVERY_RESERVED := &"reserved"
const LOOKOUT_RECOVERY_USED := &"used"
const SEED_ITEM_ID := &"seed.birch"
const STARTER_SEED_COUNT := 3
const PLAYER_ITEM_GRANTS_KEY := "item_grants"
const VALLEY_TREE_SEED_GRANT_ID := "first_steps_valley_tree_seeds_v1"

var placement_validator: Callable
var world_clock_tick: int = 0
var _save_store: ColonySaveStore
var _snapshot: Dictionary = {}
var _actors: Dictionary[StringName, Dictionary] = {}
var _placeable_definitions: Dictionary[StringName, ColonyPlaceableDefinition] = {}
var _clock_accumulator: float = 0.0
var _configured: bool = false
var _readonly_replica := false
var _readonly_replica_actor_id: StringName = &""
var _committing: bool = false
var _dirty: bool = false
var _last_periodic_save_tick: int = 0
var _gather_workers: Dictionary[StringName, Dictionary] = {}
var _pending_gather_job_events: Array[Dictionary] = []
var _pending_bin_events: Array[Dictionary] = []
var _pending_progression_events: Array[Dictionary] = []
var _pending_lookout_bench_state_event := false
var _pickup_sources: Dictionary[StringName, Dictionary] = {}
var _lookout_traveller_registration: Dictionary = {}
var _lookout_bench_registration: Dictionary = {}
var _replica_private_players: Dictionary[StringName, Dictionary] = {}
var _replica_progression_snapshots: Dictionary[StringName, Dictionary] = {}


func configure(save_store: ColonySaveStore, validator: Callable = Callable()) -> bool:
	if save_store == null:
		return false
	_save_store = save_store
	placement_validator = validator
	var saved := _save_store.read()
	if int(saved.get("error", ERR_FILE_NOT_FOUND)) == OK:
		var candidate: Variant = saved.get("snapshot")
		if not candidate is Dictionary or not _is_supported_snapshot(candidate):
			return false
		_snapshot = candidate.duplicate(true)
	else:
		if int(saved.get("error", ERR_FILE_NOT_FOUND)) != ERR_FILE_NOT_FOUND:
			return false
		_snapshot = _new_snapshot()
	world_clock_tick = int(_snapshot.world.world_clock_tick)
	_register_item_placeables()
	_configured = true
	return true


## Configure a non-authoritative mirror for a remote player's accepted snapshots.
## This instance never opens a local save or advances the shared world clock.
func configure_readonly_replica(
		actor_id: StringName, inventory: PlayerInventory, actor_body: Node3D,
		hotbar: PlayerHotbar, validator: Callable = Callable()) -> bool:
	if _configured or actor_id.is_empty() or inventory == null or actor_body == null or hotbar == null:
		return false
	_readonly_replica = true
	_readonly_replica_actor_id = actor_id
	placement_validator = validator
	_snapshot = _new_snapshot()
	world_clock_tick = 0
	_clock_accumulator = 0.0
	_register_item_placeables()
	for item_definition in ITEM_DEFINITIONS:
		inventory.register_definition(item_definition)
	hotbar.bind_inventory(inventory)
	_actors[actor_id] = {
		"inventory": inventory,
		"actor_body": actor_body,
		"hotbar": hotbar,
	}
	_configured = true
	return true


## Replace the scoped client mirror atomically after ColonyClientState has
## accepted a complete snapshot or contiguous patch. The client never imports
## host receipts and cannot use this state to write back into its local save.
func apply_readonly_replica_state(state: Dictionary) -> bool:
	if not _readonly_replica or not _configured:
		return false
	var raw_tick: Variant = state.get("tick")
	var raw_cells: Variant = state.get("cells")
	var raw_player: Variant = state.get("player")
	var raw_bench: Variant = state.get("lookout_bench")
	var raw_stage: Variant = state.get("lookout_traveller_stage")
	if typeof(raw_tick) != TYPE_INT or int(raw_tick) < 0 \
			or not raw_cells is Dictionary or not raw_player is Dictionary \
			or not raw_bench is Dictionary or not _is_valid_lookout_traveller_stage(raw_stage):
		return false
	var actor_id := _readonly_replica_actor_id
	if actor_id.is_empty() or not _actors.has(actor_id):
		return false
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.get("inventory") as PlayerInventory
	var hotbar := actor_data.get("hotbar") as PlayerHotbar
	if inventory == null or hotbar == null:
		return false
	var inventory_data: Variant = raw_player.get("inventory")
	var hotbar_data: Variant = raw_player.get("hotbar", _empty_hotbar_snapshot())
	var progression: Variant = raw_player.get("progression")
	if not inventory_data is Dictionary or not hotbar_data is Dictionary or not progression is Dictionary:
		return false
	# Validate both private snapshots against the local catalog before touching
	# the runner's live inventory or hotbar.
	var inventory_probe := PlayerInventory.new()
	for item_definition in ITEM_DEFINITIONS:
		inventory_probe.register_definition(item_definition)
	if not inventory_probe.restore_snapshot(inventory_data, ITEM_DEFINITIONS, false):
		return false
	var hotbar_probe := PlayerHotbar.new()
	hotbar_probe.bind_inventory(inventory_probe)
	if not hotbar_probe.restore_snapshot(hotbar_data, inventory_probe, false):
		return false
	var previous_inventory_snapshot := inventory.snapshot()
	var previous_hotbar_snapshot := hotbar.snapshot()
	var previous_selected_item := hotbar.selected_item_id
	var previous_tick := world_clock_tick
	var previous_stage := lookout_traveller_stage()
	var previous_bench := lookout_bench_snapshot()
	var previous_world: Dictionary = _snapshot.get("world", {})
	var previous_placements: Dictionary[StringName, Dictionary] = {}
	for record: Dictionary in previous_world.get("placements", []):
		previous_placements[StringName(str(record.get("object_id", "")))] = record
	var previous_source_counts: Dictionary = previous_world.get("source_remaining_counts", {})
	var previous_bin_counts: Dictionary = previous_world.get("bin_delivered_counts", {})
	var previous_jobs: Dictionary = previous_world.get("gather_jobs", {})
	var next_snapshot := _new_snapshot()
	var next_world: Dictionary = next_snapshot["world"]
	next_world["world_clock_tick"] = int(raw_tick)
	var next_placements: Array[Dictionary] = []
	var placement_ids: Dictionary[StringName, bool] = {}
	var next_pickup_sources: Dictionary[StringName, Dictionary] = {}
	var next_saved_sources: Dictionary[StringName, Dictionary] = {}
	var next_source_counts: Dictionary[StringName, int] = {}
	var next_bin_counts: Dictionary[StringName, int] = {}
	var next_gather_jobs: Dictionary[StringName, Dictionary] = {}
	var next_runtime_sources: Dictionary[StringName, Dictionary] = {}
	for raw_cell: Variant in raw_cells:
		if not raw_cell is Vector2i or not raw_cells[raw_cell] is Dictionary:
			return false
		var cell: Vector2i = raw_cell
		var cell_state: Dictionary = raw_cells[raw_cell]
		var raw_placements: Variant = cell_state.get("placements", [])
		var raw_sources: Variant = cell_state.get("sources", [])
		var raw_bins: Variant = cell_state.get("bin_counts", {})
		var raw_jobs: Variant = cell_state.get("jobs", {})
		var raw_gather_patch_stock: Variant = cell_state.get("gather_patch_stock", {})
		if not raw_placements is Array or not raw_sources is Array \
				or not raw_bins is Dictionary or not raw_jobs is Dictionary \
				or not raw_gather_patch_stock is Dictionary:
			return false
		for raw_record: Variant in raw_placements:
			if not raw_record is Dictionary:
				return false
			var record: Dictionary = raw_record
			var object_id := StringName(str(record.get("object_id", "")))
			if object_id.is_empty() or record.get("cell", Vector2i.ZERO) != cell \
					or placement_ids.has(object_id):
				return false
			placement_ids[object_id] = true
			next_placements.append(record.duplicate(true))
		for raw_source: Variant in raw_sources:
			if not raw_source is Dictionary:
				return false
			var source: Dictionary = raw_source
			var source_id := StringName(str(source.get("source_id", "")))
			var item_id := StringName(str(source.get("item_id", "")))
			var authored_count := int(source.get("authored_count", 0))
			var remaining_count := int(source.get("remaining_count", -1))
			if source_id.is_empty() or item_id.is_empty() or authored_count <= 0 \
					or remaining_count < 0 or remaining_count > authored_count \
					or source.get("cell", cell) != cell or next_pickup_sources.has(source_id):
				return false
			var saved_source := {
				"item_id": item_id,
				"authored_count": authored_count,
				"cell": cell,
				"revision": maxi(0, int(source.get("revision", 0))),
			}
			next_saved_sources[source_id] = saved_source
			next_pickup_sources[source_id] = saved_source
			next_source_counts[source_id] = remaining_count
			var definition := _replica_item_definition(item_id, inventory)
			if definition == null:
				return false
			next_runtime_sources[source_id] = {
				"source_id": source_id,
				"item_id": item_id,
				"item_definition": definition,
				"authored_count": authored_count,
				"cell": cell,
				"reach_validator": Callable(),
			}
		for raw_bin_id: Variant in raw_bins:
			var bin_id := StringName(str(raw_bin_id))
			var count: Variant = raw_bins[raw_bin_id]
			if bin_id.is_empty() or typeof(count) != TYPE_INT or int(count) < 0:
				return false
			next_bin_counts[bin_id] = int(count)
		for raw_worker_id: Variant in raw_jobs:
			var worker_id := StringName(str(raw_worker_id))
			var job: Variant = raw_jobs[raw_worker_id]
			if worker_id.is_empty() or not job is Dictionary:
				return false
			var job_id := StringName(str(job.get("job_id", "")))
			if job_id.is_empty() or StringName(str(job.get("worker_id", ""))) != worker_id:
				return false
			next_gather_jobs[job_id] = job.duplicate(true)
		for raw_worker_id: Variant in raw_gather_patch_stock:
			var worker_id := StringName(str(raw_worker_id))
			var remaining: Variant = raw_gather_patch_stock[raw_worker_id]
			if worker_id.is_empty() or typeof(remaining) != TYPE_INT or int(remaining) < 0:
				return false
			if not _gather_workers.has(worker_id):
				continue
			var worker: Dictionary = _gather_workers[worker_id]
			var source_id := StringName(str(worker.get("source_id", "")))
			if source_id.is_empty():
				return false
			next_source_counts[source_id] = int(remaining)
	var bench_record: Variant = raw_bench.get("record", {})
	var recovery_status: Variant = raw_bench.get("recovery_status", LOOKOUT_RECOVERY_AVAILABLE)
	var first_withdrawal_recorded: Variant = raw_bench.get("first_withdrawal_recorded", false)
	var built: Variant = raw_bench.get("built", false)
	if not bench_record is Dictionary or not _is_valid_lookout_recovery_status(recovery_status) \
			or typeof(first_withdrawal_recorded) != TYPE_BOOL or typeof(built) != TYPE_BOOL \
			or bool(built) != (StringName(str(raw_stage)) == LOOKOUT_TRAVELLER_STAGE_RESTING):
		return false
	var next_bench := _new_lookout_bench_record()
	next_bench["first_withdrawal_recorded"] = first_withdrawal_recorded
	next_bench["recovery_status"] = StringName(str(recovery_status))
	next_bench["record"] = bench_record.duplicate(true)
	var next_traveller := _new_lookout_traveller_record()
	next_traveller["stage"] = StringName(str(raw_stage))
	next_world["placements"] = next_placements
	next_world["pickup_sources"] = next_saved_sources
	next_world["source_remaining_counts"] = next_source_counts
	next_world["bin_delivered_counts"] = next_bin_counts
	next_world["gather_jobs"] = next_gather_jobs
	next_world["lookout_bench"] = next_bench
	next_world["lookout_travellers"] = {LOOKOUT_TRAVELLER_ID: next_traveller}
	var next_player := {
		"inventory": inventory_data.duplicate(true),
		"hotbar": hotbar_data.duplicate(true),
		"progression": {},
		"pickup_receipts": {},
		"hotbar_receipts": {},
	}
	next_snapshot["players"][actor_id] = next_player
	if not inventory.restore_snapshot(inventory_data, ITEM_DEFINITIONS, false):
		return false
	if not hotbar.restore_snapshot(hotbar_data, inventory, false):
		return false
	_replica_private_players[actor_id] = {
		"inventory": inventory_data.duplicate(true),
		"hotbar": hotbar_data.duplicate(true),
		"progression": progression.duplicate(true),
	}
	_replica_progression_snapshots[actor_id] = progression.duplicate(true)
	_snapshot = next_snapshot
	world_clock_tick = int(raw_tick)
	_pickup_sources = next_runtime_sources
	_dirty = false
	_pending_gather_job_events.clear()
	_pending_bin_events.clear()
	_pending_progression_events.clear()
	_pending_lookout_bench_state_event = false
	var inventory_changed: bool = previous_inventory_snapshot != inventory.snapshot()
	var hotbar_slots_changed: bool = previous_hotbar_snapshot.get("slots", []) != hotbar.slots
	var hotbar_selection_changed: bool = int(previous_hotbar_snapshot.get("selected_slot", 0)) != hotbar.selected_slot \
		or previous_selected_item != hotbar.selected_item_id
	if inventory_changed:
		inventory.changed.emit()
	if hotbar_slots_changed:
		hotbar.changed.emit()
	if hotbar_selection_changed:
		hotbar.selection_changed.emit(hotbar.selected_slot, hotbar.selected_item_id)
	if previous_tick != world_clock_tick:
		clock_advanced.emit(world_clock_tick)
	for record: Dictionary in next_placements:
		var object_id := StringName(str(record.get("object_id", "")))
		if previous_placements.get(object_id, {}) != record:
			placement_committed.emit(record.duplicate(true))
	for source_id: StringName in next_source_counts:
		if int(previous_source_counts.get(source_id, -1)) != int(next_source_counts[source_id]):
			source_remaining_changed.emit(source_id, int(next_source_counts[source_id]))
	for bin_id: StringName in next_bin_counts:
		if int(previous_bin_counts.get(bin_id, -1)) != int(next_bin_counts[bin_id]):
			bin_supplies_changed.emit(bin_id, int(next_bin_counts[bin_id]))
	for job_id: StringName in next_gather_jobs:
		if previous_jobs.get(job_id, {}) != next_gather_jobs[job_id]:
			gather_order_updated.emit(next_gather_jobs[job_id].duplicate(true))
	var next_stage := lookout_traveller_stage()
	if next_stage != previous_stage:
		lookout_traveller_stage_changed.emit(next_stage)
	var next_bench_snapshot := lookout_bench_snapshot()
	if next_bench_snapshot != previous_bench:
		lookout_bench_state_changed.emit(next_bench_snapshot)
	return true


func register_placeable_definition(definition: ColonyPlaceableDefinition) -> bool:
	if definition == null:
		return false
	var definition_id := definition.definition_id
	var version := definition.version
	if definition_id.is_empty() or version <= 0:
		return false
	var existing := _placeable_definitions.get(definition_id) as ColonyPlaceableDefinition
	if existing != null:
		return existing == definition and existing.version == version
	_placeable_definitions[definition_id] = definition
	return true


func definition_for_id(definition_id: StringName) -> ColonyPlaceableDefinition:
	return _placeable_definitions.get(definition_id) as ColonyPlaceableDefinition


func register_pickup_source(
	source_id: StringName,
	item_definition: ItemDefinition,
	authored_count: int,
	reach_validator: Callable,
	cell: Vector2i = Vector2i.ZERO,
	award_gather_xp: bool = true
) -> bool:
	if not _configured or source_id.is_empty() or item_definition == null \
		or not item_definition.is_valid() or authored_count <= 0 or not reach_validator.is_valid():
		return false
	var saved_sources: Dictionary = _snapshot.world.get("pickup_sources", {})
	if saved_sources.has(source_id):
		var saved: Dictionary = saved_sources[source_id]
		if StringName(str(saved.get("item_id", ""))) != item_definition.id \
			or int(saved.get("authored_count", -1)) != authored_count \
			or saved.get("cell", Vector2i.ZERO) != cell:
			return false
	if _readonly_replica and not saved_sources.has(source_id):
		return false
	if _pickup_sources.has(source_id) and not _readonly_replica:
		return false
	for actor_data: Dictionary in _actors.values():
		var inventory := actor_data.get("inventory") as PlayerInventory
		if inventory == null:
			return false
		var existing_definition := inventory.get_definition(item_definition.id)
		if existing_definition != null and existing_definition.max_stack != item_definition.max_stack:
			return false
		if not inventory.register_definition(item_definition):
			return false
	_pickup_sources[source_id] = {
		"source_id": source_id,
		"item_id": item_definition.id,
		"item_definition": item_definition,
		"authored_count": authored_count,
		"cell": cell,
		"reach_validator": reach_validator,
		"award_gather_xp": award_gather_xp,
	}
	return true


func unregister_pickup_source(source_id: StringName) -> void:
	_pickup_sources.erase(source_id)


func pickup_sources_for_cell(cell: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _configured:
		return result
	for source_id: StringName in _pickup_sources:
		var registered: Dictionary = _pickup_sources[source_id]
		if registered.cell != cell:
			continue
		var saved: Dictionary = _snapshot.world.get("pickup_sources", {}).get(source_id, {})
		var authored_count := int(registered.authored_count)
		result.append({
			"source_id": source_id,
			"item_id": registered.item_id,
			"authored_count": authored_count,
			"remaining_count": source_remaining_count(source_id, authored_count),
			"cell": cell,
			"revision": int(saved.get("revision", 0)),
		})
	return result


func request_pickup(
	actor_id: StringName,
	request_id: StringName,
	source_id: StringName,
	expected_inventory_revision: int
) -> Dictionary:
	if _readonly_replica:
		return _rejection(&"read_only_replica")
	if not _configured:
		return _rejection(&"world_unavailable")
	if _committing:
		return _rejection(&"transaction_in_progress")
	if actor_id.is_empty() or not _actors.has(actor_id):
		return _rejection(&"actor_unregistered")
	if request_id.is_empty() or source_id.is_empty():
		return _rejection(&"request_identity_missing")
	var player_record: Dictionary = _snapshot.players.get(actor_id, {})
	var receipt_key := _receipt_key(actor_id, request_id)
	var receipts: Dictionary = player_record.get("pickup_receipts", {})
	var payload := {"source_id": source_id, "expected_inventory_revision": expected_inventory_revision}
	if receipts.has(receipt_key):
		var prior: Dictionary = receipts[receipt_key]
		if prior.get("payload", {}) == payload:
			var replay: Dictionary = prior.get("result", {}).duplicate(true)
			replay["replayed"] = true
			return replay
		return _rejection(&"request_id_reused")
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.inventory as PlayerInventory
	if inventory == null:
		return _rejection(&"actor_unregistered")
	if inventory.revision != expected_inventory_revision:
		return _rejection(&"stale_inventory_revision")
	if not _pickup_sources.has(source_id):
		if source_remaining_count(source_id, -1) == 0:
			return _rejection(&"pickup_source_empty")
		return _rejection(&"pickup_source_unavailable")
	var source: Dictionary = _pickup_sources[source_id]
	var remaining_count := source_remaining_count(source_id, int(source.authored_count))
	if remaining_count <= 0:
		return _rejection(&"pickup_source_empty")
	var validator: Callable = source.reach_validator
	var actor_body := actor_data.actor_body as Node3D
	if actor_body == null or not validator.is_valid() or not bool(validator.call(actor_body)):
		return _rejection(&"pickup_out_of_reach")
	var world_data: Dictionary = _snapshot.world
	var source_records: Dictionary = world_data.get("pickup_sources", {})
	var source_record: Dictionary = source_records.get(source_id, {
		"item_id": source.item_id,
		"authored_count": source.authored_count,
		"cell": source.cell,
		"revision": 0,
	}).duplicate(true)
	if StringName(str(source_record.get("item_id", ""))) != source.item_id \
		or int(source_record.get("authored_count", -1)) != int(source.authored_count) \
		or source_record.get("cell", Vector2i.ZERO) != source.cell:
		return _rejection(&"pickup_source_mismatch")
	var staged_inventory_result := _simulate_pickup_add(inventory, source.item_definition as ItemDefinition, remaining_count)
	var accepted_count := int(staged_inventory_result.get("accepted_count", 0))
	if accepted_count <= 0:
		return _rejection(&"inventory_full")
	var remaining_after := remaining_count - accepted_count
	var next_source_revision := int(source_record.get("revision", 0)) + 1
	source_record["revision"] = next_source_revision
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var staged_sources: Dictionary = staged_world.source_remaining_counts.duplicate(true)
	staged_sources[source_id] = remaining_after
	staged_world["source_remaining_counts"] = staged_sources
	var staged_source_records: Dictionary = staged_world.get("pickup_sources", {}).duplicate(true)
	staged_source_records[source_id] = source_record
	staged_world["pickup_sources"] = staged_source_records
	_sync_registered_actor_records(staged)
	var staged_players: Dictionary = staged.players.duplicate(true)
	player_record = staged_players.get(actor_id, {}).duplicate(true)
	var staged_inventory: Dictionary = staged_inventory_result.inventory
	player_record["inventory"] = staged_inventory
	var progression_result: Dictionary = {"applied": false}
	if bool(source.get("award_gather_xp", true)):
		progression_result = _apply_progression_to_record(
			actor_id,
			player_record,
			&"gathering",
			StringName("gather:%s:%d:%d" % [source_id, remaining_count, remaining_after])
		)
	var result := {
		"ok": true,
		"request_id": request_id,
		"source_id": source_id,
		"item_id": source.item_id,
		"accepted_count": accepted_count,
		"remaining_count": remaining_after,
		"inventory_revision": int(staged_inventory.revision),
		"source_revision": next_source_revision,
		"world_tick": world_clock_tick,
		"replayed": false,
	}
	if bool(progression_result.get("applied", false)):
		result["award"] = progression_result.award
	var staged_receipts: Dictionary = player_record.get("pickup_receipts", {}).duplicate(true)
	staged_receipts[receipt_key] = {"payload": payload, "result": result.duplicate(true)}
	player_record["pickup_receipts"] = staged_receipts
	staged_players[actor_id] = player_record
	staged["players"] = staged_players
	var previous_snapshot := _snapshot
	_committing = true
	var save_error := _write_snapshot(staged)
	if save_error != OK:
		_committing = false
		return _rejection(&"save_failed")
	_snapshot = staged
	if not _install_inventory_snapshot(inventory, staged_inventory):
		_snapshot = previous_snapshot
		var rollback_error := _write_snapshot(previous_snapshot)
		_committing = false
		if rollback_error != OK:
			push_error("Pickup inventory install failed and save rollback also failed: %s" % rollback_error)
		return _rejection(&"inventory_commit_failed")
	inventory.item_accepted.emit(source.item_id, accepted_count)
	inventory.changed.emit()
	_committing = false
	_dirty = false
	if bool(progression_result.get("applied", false)):
		_queue_progression_notification(actor_id, progression_result.award)
	source_remaining_changed.emit(source_id, remaining_after)
	pickup_committed.emit(actor_id, result.duplicate(true))
	_flush_gather_notifications()
	return result


func configure_gather_worker(
	worker_id: StringName,
	home: Vector3,
	patch: Vector3,
	batch_count: int = 3,
	patch_capacity: int = -1
) -> bool:
	if not _configured or worker_id.is_empty() or batch_count <= 0 or patch_capacity == 0:
		return false
	var source_id := StringName("gather.branch_patch.%s" % worker_id)
	if _readonly_replica:
		_gather_workers[worker_id] = {
			"worker_id": worker_id,
			"home_position": home,
			"patch_position": patch,
			"batch_count": batch_count,
			"source_id": source_id,
		}
		return true
	var source_counts: Dictionary = _snapshot.world.source_remaining_counts
	if not source_counts.has(source_id):
		var staged := _snapshot.duplicate(true)
		var staged_sources: Dictionary = staged.world.source_remaining_counts.duplicate(true)
		staged_sources[source_id] = patch_capacity if patch_capacity > 0 else batch_count
		staged.world["source_remaining_counts"] = staged_sources
		_snapshot = staged
		_dirty = true
		if save_now() != OK:
			return false
	_gather_workers[worker_id] = {
		"worker_id": worker_id,
		"home_position": home,
		"patch_position": patch,
		"batch_count": batch_count,
		"source_id": source_id,
	}
	return true


func register_actor(
	actor_id: StringName,
	inventory: PlayerInventory,
	actor_body: Node3D,
	hotbar: PlayerHotbar = null
) -> bool:
	if _readonly_replica or not _configured or actor_id.is_empty() or inventory == null or actor_body == null:
		return false
	if _actors.has(actor_id):
		var current: Dictionary = _actors[actor_id]
		return current.inventory == inventory and current.actor_body == actor_body
	for definition in ITEM_DEFINITIONS:
		inventory.register_definition(definition)
	for registered_source: Dictionary in _pickup_sources.values():
		inventory.register_definition(registered_source.item_definition)
	var players: Dictionary = _snapshot.players.duplicate(true)
	var player_record: Dictionary
	if players.has(actor_id):
		player_record = players[actor_id].duplicate(true)
		if not _restore_actor_record(inventory, hotbar, player_record):
			return false
		_try_grant_valley_tree_seeds_on_bind(actor_id, inventory, player_record)
	else:
		if not inventory.get_item_ids().is_empty():
			return false
		var inventory_data := inventory.snapshot()
		var quantities: Dictionary = inventory_data.get("quantities", {}).duplicate(true)
		quantities[SEED_ITEM_ID] = STARTER_SEED_COUNT
		inventory_data["quantities"] = quantities
		player_record = {
			"inventory": inventory_data,
			"hotbar": _empty_hotbar_snapshot(),
			"hotbar_receipts": {},
			PLAYER_ITEM_GRANTS_KEY: {},
		}
		player_record["progression"] = {}
		player_record["pickup_receipts"] = {}
		player_record["hotbar_receipts"] = {}
		var seed_grant_plan := _plan_valley_tree_seed_grant(
			inventory_data, inventory.max_slots, inventory, player_record,
			int(inventory_data.get("revision", inventory.revision))
		)
		if bool(seed_grant_plan.get("changed", false)):
			inventory_data = seed_grant_plan.inventory
		player_record["inventory"] = inventory_data
		players[actor_id] = player_record
		var staged := _snapshot.duplicate(true)
		staged["players"] = players
		_sync_registered_actor_records(staged)
		var previous_snapshot := _snapshot
		var save_error := _write_snapshot(staged)
		if save_error != OK:
			return false
		_snapshot = staged
		_dirty = false
		if not _install_inventory_snapshot(inventory, inventory_data):
			_snapshot = previous_snapshot
			var rollback_error := _write_snapshot(previous_snapshot)
			if rollback_error != OK:
				push_error("Starter inventory install failed and save rollback also failed: %s" % rollback_error)
			return false
		inventory.changed.emit()
		if hotbar != null:
			hotbar.bind_inventory(inventory)
			if not hotbar.restore_snapshot(player_record.hotbar, inventory):
				return false
	var actor_data := {"inventory": inventory, "actor_body": actor_body, "hotbar": hotbar}
	_actors[actor_id] = actor_data
	if not inventory.changed.is_connected(_on_actor_inventory_changed.bind(actor_id)):
		inventory.changed.connect(_on_actor_inventory_changed.bind(actor_id))
	if hotbar != null and not hotbar.changed.is_connected(_on_actor_hotbar_changed.bind(actor_id)):
		hotbar.changed.connect(_on_actor_hotbar_changed.bind(actor_id))
	return true


func unregister_actor(actor_id: StringName) -> void:
	if not _actors.has(actor_id):
		return
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.inventory as PlayerInventory
	var hotbar := actor_data.hotbar as PlayerHotbar
	var inventory_callback := _on_actor_inventory_changed.bind(actor_id)
	if inventory != null and inventory.changed.is_connected(inventory_callback):
		inventory.changed.disconnect(inventory_callback)
	var hotbar_callback := _on_actor_hotbar_changed.bind(actor_id)
	if hotbar != null and hotbar.changed.is_connected(hotbar_callback):
		hotbar.changed.disconnect(hotbar_callback)
	_actors.erase(actor_id)


## The registered position belongs to the active Lookout chunk view. It is
## runtime-only; the saved visitor record contains stable world state only.
func register_lookout_traveller(position: Vector3) -> void:
	if not position.is_finite():
		_lookout_traveller_registration.clear()
		return
	_lookout_traveller_registration = {"position": position}


func unregister_lookout_traveller() -> void:
	_lookout_traveller_registration.clear()


## The designated site belongs to the active Lookout chunk view. It is
## runtime-only; the shared saved bench record stores its stable completion.
func register_lookout_bench(position: Vector3) -> void:
	if not position.is_finite():
		_lookout_bench_registration.clear()
		return
	_lookout_bench_registration = {"position": position}


func unregister_lookout_bench() -> void:
	_lookout_bench_registration.clear()


func lookout_traveller_stage() -> StringName:
	if not _configured:
		return LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED
	var traveller_records: Dictionary = _snapshot.world.get("lookout_travellers", {})
	var traveller: Dictionary = traveller_records.get(LOOKOUT_TRAVELLER_ID, {})
	return StringName(str(traveller.get("stage", LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED)))


## Public shared project state. Receipts stay in the authority save; peers only
## need the durable gate, recovery status, and authored bench record.
func lookout_bench_snapshot() -> Dictionary:
	if not _configured:
		return {
			"built": false,
			"first_withdrawal_recorded": false,
			"recovery_status": LOOKOUT_RECOVERY_AVAILABLE,
			"record": {},
		}
	var bench: Dictionary = _snapshot.world.get("lookout_bench", _new_lookout_bench_record())
	return {
		"built": lookout_traveller_stage() == LOOKOUT_TRAVELLER_STAGE_RESTING,
		"first_withdrawal_recorded": bool(bench.get("first_withdrawal_recorded", false)),
		"recovery_status": StringName(str(bench.get("recovery_status", LOOKOUT_RECOVERY_AVAILABLE))),
		"record": bench.get("record", {}).duplicate(true),
	}


## Discovery is a world-scoped durable fact. The request deliberately has no
## target input: the authority uses the one traveller registered by the live
## Lookout chunk, and a saved receipt makes accepted retries idempotent.
func request_discover_lookout_traveller(actor_id: StringName, request_id: StringName) -> Dictionary:
	if _readonly_replica:
		return _rejection(&"read_only_replica")
	if not _configured:
		return _rejection(&"world_unavailable")
	if _committing:
		return _rejection(&"transaction_in_progress")
	if actor_id.is_empty() or not _actors.has(actor_id):
		return _rejection(&"actor_unregistered")
	if request_id.is_empty():
		return _rejection(&"request_identity_missing")
	var receipt_key := _receipt_key(actor_id, request_id)
	var world_data: Dictionary = _snapshot.world
	var traveller_records: Dictionary = world_data.get("lookout_travellers", {})
	var traveller: Dictionary = traveller_records.get(LOOKOUT_TRAVELLER_ID, _new_lookout_traveller_record())
	var receipts: Dictionary = traveller.get("discovery_receipts", {})
	var payload := {"traveller_id": LOOKOUT_TRAVELLER_ID}
	if receipts.has(receipt_key):
		var prior: Dictionary = receipts[receipt_key]
		if prior.get("payload", {}) == payload:
			var replay: Dictionary = prior.get("result", {}).duplicate(true)
			replay["replayed"] = true
			return replay
		return _rejection(&"request_id_reused")
	if not _lookout_traveller_registration.get("position", null) is Vector3:
		return _rejection(&"lookout_traveller_chunk_unavailable")
	var actor_data: Dictionary = _actors[actor_id]
	var actor_body := actor_data.get("actor_body") as Node3D
	if actor_body == null or not actor_body.is_inside_tree():
		return _rejection(&"actor_unregistered")
	var traveller_position: Vector3 = _lookout_traveller_registration.position
	if actor_body.global_position.distance_to(traveller_position) > LOOKOUT_TRAVELLER_REACH_M:
		return _rejection(&"lookout_traveller_out_of_reach")
	var previous_stage := StringName(str(traveller.get("stage", LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED)))
	var next_stage := LOOKOUT_TRAVELLER_STAGE_DISCOVERED \
		if previous_stage == LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED else previous_stage
	var result := {
		"ok": true,
		"traveller_id": LOOKOUT_TRAVELLER_ID,
		"stage": next_stage,
		"replayed": false,
	}
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var staged_travellers: Dictionary = staged_world.lookout_travellers.duplicate(true)
	var staged_traveller: Dictionary = staged_travellers.get(
		LOOKOUT_TRAVELLER_ID, _new_lookout_traveller_record()
	).duplicate(true)
	var staged_receipts: Dictionary = staged_traveller.get("discovery_receipts", {}).duplicate(true)
	staged_receipts[receipt_key] = {"payload": payload, "result": result.duplicate(true)}
	staged_traveller["stage"] = next_stage
	staged_traveller["discovery_receipts"] = staged_receipts
	staged_travellers[LOOKOUT_TRAVELLER_ID] = staged_traveller
	staged_world["lookout_travellers"] = staged_travellers
	_sync_registered_actor_records(staged)
	_committing = true
	var save_error := _write_snapshot(staged)
	_committing = false
	if save_error != OK:
		return _rejection(&"save_failed")
	_snapshot = staged
	_dirty = false
	if previous_stage != next_stage:
		lookout_traveller_stage_changed.emit(next_stage)
	return result


## Moves one Fern-delivered Branch Wood from a reachable Supply Bin into the
## requesting player's private inventory. Bin stock, inventory, the shared
## first-withdrawal gate, and this replay receipt are saved together.
func request_withdraw_fern_wood(
		actor_id: StringName, request_id: StringName, bin_id: StringName) -> Dictionary:
	if _readonly_replica:
		return _rejection(&"read_only_replica")
	if not _configured:
		return _rejection(&"world_unavailable")
	if _committing:
		return _rejection(&"transaction_in_progress")
	if actor_id.is_empty() or not _actors.has(actor_id):
		return _rejection(&"actor_unregistered")
	if request_id.is_empty() or bin_id.is_empty():
		return _rejection(&"request_identity_missing")
	var receipt_key := _receipt_key(actor_id, request_id)
	var current_bench: Dictionary = _snapshot.world.get("lookout_bench", _new_lookout_bench_record())
	var current_receipts: Dictionary = current_bench.get("withdrawal_receipts", {})
	var payload := {"bin_id": bin_id, "item_id": BRANCH_WOOD_DEFINITION.id, "count": 1}
	if current_receipts.has(receipt_key):
		var prior: Dictionary = current_receipts[receipt_key]
		if prior.get("payload", {}) == payload:
			var replay: Dictionary = prior.get("result", {}).duplicate(true)
			replay["replayed"] = true
			return replay
		return _rejection(&"request_id_reused")
	if lookout_traveller_stage() != LOOKOUT_TRAVELLER_STAGE_DISCOVERED:
		return _rejection(&"lookout_traveller_not_ready")
	var bin_record := _placement_for_object(bin_id)
	if bin_record.is_empty() or bin_record.get("definition_id", &"") != &"colony.supply_bin" \
			or _is_object_reclaimed(bin_id):
		return _rejection(&"supply_bin_unavailable")
	var bin_count := get_bin_delivered_count(bin_id)
	if bin_count <= 0:
		return _rejection(&"supply_bin_empty")
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.get("inventory") as PlayerInventory
	var actor_body := actor_data.get("actor_body") as Node3D
	if inventory == null or actor_body == null or not actor_body.is_inside_tree():
		return _rejection(&"actor_unregistered")
	var bin_transform: Transform3D = bin_record.get("transform", Transform3D.IDENTITY)
	if actor_body.global_position.distance_to(bin_transform.origin) > LOOKOUT_BIN_WITHDRAW_REACH_M:
		return _rejection(&"supply_bin_out_of_reach")
	var simulated := _simulate_pickup_add(inventory, BRANCH_WOOD_DEFINITION, 1)
	if int(simulated.get("accepted_count", 0)) != 1:
		return _rejection(&"inventory_full")
	var staged_inventory: Dictionary = simulated.inventory
	var next_bin_count := bin_count - 1
	var result := {
		"ok": true,
		"request_id": request_id,
		"bin_id": bin_id,
		"item_id": BRANCH_WOOD_DEFINITION.id,
		"count": 1,
		"bin_delivered_count": next_bin_count,
		"inventory_revision": int(staged_inventory.revision),
		"first_withdrawal_recorded": true,
		"replayed": false,
	}
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var staged_counts: Dictionary = staged_world.bin_delivered_counts.duplicate(true)
	staged_counts[bin_id] = next_bin_count
	staged_world["bin_delivered_counts"] = staged_counts
	var staged_bench: Dictionary = staged_world.get("lookout_bench", _new_lookout_bench_record()).duplicate(true)
	var staged_receipts: Dictionary = staged_bench.get("withdrawal_receipts", {}).duplicate(true)
	staged_receipts[receipt_key] = {"payload": payload, "result": result.duplicate(true)}
	staged_bench["first_withdrawal_recorded"] = true
	staged_bench["withdrawal_receipts"] = staged_receipts
	staged_world["lookout_bench"] = staged_bench
	_sync_registered_actor_records(staged)
	var staged_players: Dictionary = staged.players.duplicate(true)
	var player_record: Dictionary = staged_players.get(actor_id, {}).duplicate(true)
	player_record["inventory"] = staged_inventory
	staged_players[actor_id] = player_record
	staged["players"] = staged_players
	var previous_snapshot := _snapshot
	_committing = true
	var save_error := _write_snapshot(staged)
	if save_error != OK:
		_committing = false
		return _rejection(&"save_failed")
	_snapshot = staged
	if not _install_inventory_snapshot(inventory, staged_inventory):
		_snapshot = previous_snapshot
		var rollback_error := _write_snapshot(previous_snapshot)
		_committing = false
		if rollback_error != OK:
			push_error("Fern wood withdrawal restore failed and save rollback also failed: %s" % rollback_error)
		return _rejection(&"inventory_commit_failed")
	inventory.item_accepted.emit(BRANCH_WOOD_DEFINITION.id, 1)
	inventory.changed.emit()
	_committing = false
	_dirty = false
	bin_supplies_changed.emit(bin_id, next_bin_count)
	lookout_bench_state_changed.emit(lookout_bench_snapshot())
	return result


## Builds the single authored Trail Bench at the currently registered oak site.
## No target is accepted from the caller, so normal free placement stays on its
## existing preview/validation path.
func request_build_lookout_bench(actor_id: StringName, request_id: StringName) -> Dictionary:
	if _readonly_replica:
		return _rejection(&"read_only_replica")
	if not _configured:
		return _rejection(&"world_unavailable")
	if _committing:
		return _rejection(&"transaction_in_progress")
	if actor_id.is_empty() or not _actors.has(actor_id):
		return _rejection(&"actor_unregistered")
	if request_id.is_empty():
		return _rejection(&"request_identity_missing")
	var receipt_key := _receipt_key(actor_id, request_id)
	var current_bench: Dictionary = _snapshot.world.get("lookout_bench", _new_lookout_bench_record())
	var current_receipts: Dictionary = current_bench.get("build_receipts", {})
	var payload := {"site_id": LOOKOUT_BENCH_ID, "definition_id": LOOKOUT_BENCH_DEFINITION.definition_id}
	if current_receipts.has(receipt_key):
		var prior: Dictionary = current_receipts[receipt_key]
		if prior.get("payload", {}) == payload:
			var replay: Dictionary = prior.get("result", {}).duplicate(true)
			replay["replayed"] = true
			return replay
		return _rejection(&"request_id_reused")
	if lookout_traveller_stage() != LOOKOUT_TRAVELLER_STAGE_DISCOVERED:
		return _rejection(&"lookout_traveller_not_ready")
	if not bool(current_bench.get("first_withdrawal_recorded", false)):
		return _rejection(&"fern_wood_withdrawal_required")
	if not _lookout_bench_registration.get("position", null) is Vector3:
		return _rejection(&"lookout_bench_chunk_unavailable")
	var site_position: Vector3 = _lookout_bench_registration.position
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.get("inventory") as PlayerInventory
	var actor_body := actor_data.get("actor_body") as Node3D
	if inventory == null or actor_body == null or not actor_body.is_inside_tree():
		return _rejection(&"actor_unregistered")
	if actor_body.global_position.distance_to(site_position) > LOOKOUT_BENCH_REACH_M:
		return _rejection(&"lookout_bench_out_of_reach")
	var bench_definition := definition_for_id(LOOKOUT_BENCH_DEFINITION.definition_id)
	if bench_definition == null or bench_definition.version != LOOKOUT_BENCH_DEFINITION.version:
		return _rejection(&"definition_not_registered")
	if not bench_definition.required_unlock.is_empty() \
			and not progression_snapshot(actor_id).get("unlocked_ids", []).has(bench_definition.required_unlock):
		return _rejection(&"required_unlock_missing")
	if _lookout_bench_site_occupied(site_position, bench_definition.footprint_radius_m):
		return _rejection(&"occupied")
	var costs: Dictionary = bench_definition.material_costs.duplicate(true)
	if costs.is_empty():
		return _rejection(&"definition_costs_missing")
	for cost_item_id: Variant in costs:
		var cost_id := StringName(str(cost_item_id))
		var count := int(costs[cost_item_id])
		if cost_id.is_empty() or count <= 0:
			return _rejection(&"definition_costs_invalid")
		if inventory.get_quantity(cost_id) < count:
			return _rejection(&"insufficient_materials")
	var staged_inventory: Dictionary = inventory.snapshot().duplicate(true)
	var staged_quantities: Dictionary = staged_inventory.get("quantities", {}).duplicate(true)
	for cost_item_id: Variant in costs:
		var cost_id := StringName(str(cost_item_id))
		var remaining := int(staged_quantities.get(cost_id, 0)) - int(costs[cost_item_id])
		if remaining <= 0:
			staged_quantities.erase(cost_id)
		else:
			staged_quantities[cost_id] = remaining
	staged_inventory["quantities"] = staged_quantities
	staged_inventory["revision"] = inventory.revision + 1
	var completion_id := StringName("lookout-bench:%s" % LOOKOUT_BENCH_ID)
	var record := {
		"object_id": LOOKOUT_BENCH_ID,
		"site_id": LOOKOUT_BENCH_ID,
		"request_id": request_id,
		"actor_id": actor_id,
		"definition_id": bench_definition.definition_id,
		"definition_version": bench_definition.version,
		"position": site_position,
		"transform": Transform3D(Basis.IDENTITY, site_position),
		"built_tick": world_clock_tick,
		"completion_id": completion_id,
	}
	var result := {
		"ok": true,
		"request_id": request_id,
		"record": record.duplicate(true),
		"stage": LOOKOUT_TRAVELLER_STAGE_RESTING,
		"inventory_revision": int(staged_inventory.revision),
		"replayed": false,
	}
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var staged_bench: Dictionary = staged_world.get("lookout_bench", _new_lookout_bench_record()).duplicate(true)
	var staged_build_receipts: Dictionary = staged_bench.get("build_receipts", {}).duplicate(true)
	staged_build_receipts[receipt_key] = {"payload": payload, "result": result.duplicate(true)}
	staged_bench["record"] = record.duplicate(true)
	staged_bench["build_receipts"] = staged_build_receipts
	staged_world["lookout_bench"] = staged_bench
	var traveller_records: Dictionary = staged_world.lookout_travellers.duplicate(true)
	var traveller: Dictionary = traveller_records.get(
		LOOKOUT_TRAVELLER_ID, _new_lookout_traveller_record()
	).duplicate(true)
	traveller["stage"] = LOOKOUT_TRAVELLER_STAGE_RESTING
	traveller_records[LOOKOUT_TRAVELLER_ID] = traveller
	staged_world["lookout_travellers"] = traveller_records
	_sync_registered_actor_records(staged)
	var staged_players: Dictionary = staged.players.duplicate(true)
	var player_record: Dictionary = staged_players.get(actor_id, {}).duplicate(true)
	player_record["inventory"] = staged_inventory
	player_record["hotbar"] = _hotbar_snapshot_for_inventory(actor_data, staged_inventory)
	var progression_result := _apply_progression_to_record(
		actor_id, player_record, bench_definition.activity_id, completion_id
	)
	if not bool(progression_result.get("applied", false)):
		return _rejection(&"build_completion_already_applied")
	result["award"] = progression_result.award.duplicate(true)
	staged_build_receipts[receipt_key] = {"payload": payload, "result": result.duplicate(true)}
	staged_bench["build_receipts"] = staged_build_receipts
	staged_world["lookout_bench"] = staged_bench
	staged_players[actor_id] = player_record
	staged["players"] = staged_players
	var previous_snapshot := _snapshot
	_committing = true
	var save_error := _write_snapshot(staged)
	if save_error != OK:
		_committing = false
		return _rejection(&"save_failed")
	_snapshot = staged
	if not _install_inventory_snapshot(inventory, staged_inventory):
		_snapshot = previous_snapshot
		var rollback_error := _write_snapshot(previous_snapshot)
		_committing = false
		if rollback_error != OK:
			push_error("Lookout bench restore failed and save rollback also failed: %s" % rollback_error)
		return _rejection(&"inventory_commit_failed")
	inventory.changed.emit()
	_committing = false
	_dirty = false
	lookout_traveller_stage_changed.emit(LOOKOUT_TRAVELLER_STAGE_RESTING)
	_queue_progression_notification(actor_id, progression_result.award)
	lookout_bench_state_changed.emit(lookout_bench_snapshot())
	_flush_gather_notifications()
	return result


func request_placement(
	actor_id: StringName,
	request_id: StringName,
	item_id: StringName,
	target: Vector3,
	expected_inventory_revision: int
) -> ColonyPlacementResult:
	if _readonly_replica:
		return ColonyPlacementResult.from_dictionary(_rejection(&"read_only_replica"))
	if not _configured:
		return ColonyPlacementResult.from_dictionary(_rejection(&"world_unavailable"))
	if _committing:
		return ColonyPlacementResult.from_dictionary(_rejection(&"transaction_in_progress"))
	if actor_id.is_empty() or not _actors.has(actor_id):
		return ColonyPlacementResult.from_dictionary(_rejection(&"actor_unregistered"))
	if request_id.is_empty() or item_id.is_empty():
		return ColonyPlacementResult.from_dictionary(_rejection(&"request_identity_missing"))
	var key := _receipt_key(actor_id, request_id)
	var receipts: Dictionary = _snapshot.world.placement_receipts
	var payload := {
		"item_id": item_id,
		"target": target,
		"expected_inventory_revision": expected_inventory_revision,
	}
	if receipts.has(key):
		var prior: Dictionary = receipts[key]
		if prior.get("payload", {}) == payload:
			var replay := ColonyPlacementResult.from_dictionary(prior.get("result", {}))
			replay.replayed = true
			return replay
		return ColonyPlacementResult.from_dictionary(_rejection(&"request_id_reused"))

	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.inventory as PlayerInventory
	if inventory.revision != expected_inventory_revision:
		return ColonyPlacementResult.from_dictionary(_rejection(&"stale_inventory_revision"))
	var evaluation := _evaluate_placement(actor_id, item_id, target)
	if not bool(evaluation.get("ok", false)):
		return ColonyPlacementResult.from_dictionary(_rejection_with_position(
			StringName(str(evaluation.get("reason", "placement_rejected"))),
			Vector3(evaluation.get("position", target)),
			String(evaluation.get("reason_text", ""))
		))
	var placeable_definition := evaluation.definition as ColonyPlaceableDefinition
	var definition_id := placeable_definition.definition_id
	var definition_version := placeable_definition.version
	var object_id := _object_id(actor_id, request_id)
	if _is_object_reclaimed(object_id) or _has_object_id(object_id):
		return ColonyPlacementResult.from_dictionary(_rejection(&"object_id_reclaimed"))
	var validation: Dictionary = evaluation.validation
	var costs: Dictionary = evaluation.costs
	var validated_position: Vector3 = validation.get("position", target)
	var transform: Transform3D = validation.get("transform", Transform3D(Basis.IDENTITY, validated_position))
	if not validation.has("transform"):
		transform.origin = validated_position
	var cell: Vector2i = validation.get("cell", Vector2i.ZERO)
	var record := {
		"object_id": object_id,
		"request_id": request_id,
		"actor_id": actor_id,
		"definition_id": definition_id,
		"definition_version": definition_version,
		"footprint_radius_m": placeable_definition.footprint_radius_m,
		"seed": placeable_definition.seed,
		"transform": transform,
		"cell": cell,
		"chunk_id": StringName(str(validation.get("chunk_id", ""))),
		"planted_tick": world_clock_tick,
	}
	var result := ColonyPlacementResult.new()
	result.ok = true
	result.record = record
	result.replayed = false
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var staged_placements: Array = staged_world.placements.duplicate(true)
	staged_placements.append(record)
	staged_world["placements"] = staged_placements
	var staged_receipts: Dictionary = staged_world.placement_receipts.duplicate(true)
	_sync_registered_actor_records(staged)
	var staged_players: Dictionary = staged.players.duplicate(true)
	var player_record: Dictionary = staged_players.get(actor_id, {"inventory": inventory.snapshot(), "hotbar": _empty_hotbar_snapshot()}).duplicate(true)
	var staged_inventory: Dictionary = inventory.snapshot().duplicate(true)
	var staged_quantities: Dictionary = staged_inventory.get("quantities", {}).duplicate(true)
	for cost_item_id: Variant in costs:
		var id := StringName(str(cost_item_id))
		var remaining := int(staged_quantities.get(id, 0)) - int(costs[cost_item_id])
		if remaining <= 0:
			staged_quantities.erase(id)
		else:
			staged_quantities[id] = remaining
	staged_inventory["quantities"] = staged_quantities
	staged_inventory["revision"] = inventory.revision + 1
	player_record["inventory"] = staged_inventory
	player_record["hotbar"] = _hotbar_snapshot_for_inventory(actor_data, staged_inventory)
	var seed_grant_plan := _plan_valley_tree_seed_grant(
		staged_inventory, inventory.max_slots, inventory, player_record, inventory.revision + 1
	)
	if bool(seed_grant_plan.get("changed", false)):
		staged_inventory = seed_grant_plan.inventory
		player_record["inventory"] = staged_inventory
		player_record["hotbar"] = _hotbar_snapshot_for_inventory(actor_data, staged_inventory)
	var progression_result := _apply_progression_to_record(
		actor_id, player_record, placeable_definition.activity_id,
		StringName("placement:%s" % object_id)
	)
	if bool(progression_result.get("applied", false)):
		result.award = progression_result.award
	staged_receipts[key] = {"payload": payload, "result": result.to_dictionary()}
	staged_world["placement_receipts"] = staged_receipts
	staged_players[actor_id] = player_record
	staged["players"] = staged_players
	var previous_snapshot := _snapshot
	var save_error := _write_snapshot(staged)
	if save_error != OK:
		return ColonyPlacementResult.from_dictionary(_rejection(&"save_failed"))
	_snapshot = staged
	_committing = true
	if not _install_inventory_snapshot(inventory, staged_inventory):
		_snapshot = previous_snapshot
		var rollback_error := _write_snapshot(previous_snapshot)
		_committing = false
		if rollback_error != OK:
			push_error("Colony placement restore failed and save rollback also failed: %s" % rollback_error)
		return ColonyPlacementResult.from_dictionary(_rejection(&"inventory_commit_failed"))
	inventory.changed.emit()
	_committing = false
	_dirty = false
	placement_committed.emit(record.duplicate(true))
	if bool(progression_result.get("applied", false)):
		_queue_progression_notification(actor_id, progression_result.award)
	_flush_gather_notifications()
	return result


func preview_placement(actor_id: StringName, item_id: StringName, target: Vector3) -> Dictionary:
	if not _configured:
		return _preview_rejection(&"world_unavailable", target)
	var evaluation := _evaluate_placement(actor_id, item_id, target)
	if not bool(evaluation.get("ok", false)):
		return _preview_rejection(
			StringName(str(evaluation.get("reason", "placement_rejected"))),
			Vector3(evaluation.get("position", target)),
			String(evaluation.get("reason_text", ""))
		)
	var result: Dictionary = evaluation.validation.duplicate(true)
	result["ok"] = true
	result["reason"] = &""
	result["reason_text"] = ""
	result["position"] = result.get("position", target)
	result["definition_id"] = evaluation.definition.definition_id
	result["definition_version"] = evaluation.definition.version
	return result


func _evaluate_placement(actor_id: StringName, item_id: StringName, target: Vector3) -> Dictionary:
	if not _actors.has(actor_id):
		return {"ok": false, "reason": &"actor_unregistered", "position": target}
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.inventory as PlayerInventory
	var actor_body := actor_data.actor_body as Node3D
	var item_definition := inventory.get_definition(item_id)
	if item_definition == null:
		return {"ok": false, "reason": &"item_not_placeable", "position": target}
	var placeable_definition := item_definition.get_placeable_definition()
	if placeable_definition == null:
		var invalid_resource := item_definition.placeable_definition != null or not item_definition.placeable_definition_path.is_empty()
		return {
			"ok": false,
			"reason": &"definition_invalid" if invalid_resource else &"item_not_placeable",
			"position": target,
		}
	if placeable_definition.definition_id.is_empty() or placeable_definition.version <= 0:
		return {"ok": false, "reason": &"definition_invalid", "position": target}
	if not placeable_definition.required_unlock.is_empty():
		var earned_unlocks: Array = progression_snapshot(actor_id).get("unlocked_ids", [])
		if not earned_unlocks.has(placeable_definition.required_unlock):
			return {"ok": false, "reason": &"required_unlock_missing", "position": target}
	if not _placeable_definitions.has(placeable_definition.definition_id):
		if not register_placeable_definition(placeable_definition):
			return {"ok": false, "reason": &"definition_not_registered", "position": target}
	var registered_definition := definition_for_id(placeable_definition.definition_id)
	if registered_definition == null or registered_definition.version != placeable_definition.version:
		return {"ok": false, "reason": &"definition_version_mismatch", "position": target}
	if registered_definition != placeable_definition:
		return {"ok": false, "reason": &"definition_not_canonical", "position": target}
	placeable_definition = registered_definition
	if not placement_validator.is_valid():
		return {"ok": false, "reason": &"placement_validation_unavailable", "position": target}
	var validation: Variant = placement_validator.call(
		actor_body.global_position,
		target,
		placeable_definition,
		(_snapshot.world.placements as Array).duplicate(true)
	)
	if not validation is Dictionary:
		return {"ok": false, "reason": &"placement_rejected", "position": target}
	var position: Vector3 = validation.get("position", target)
	if not bool(validation.get("ok", false)):
		return {
			"ok": false,
			"reason": StringName(str(validation.get("reason", "placement_rejected"))),
			"reason_text": String(validation.get("reason_text", "")),
			"position": position,
			"validation": validation,
		}
	var costs := _material_costs(placeable_definition, item_id)
	if costs.is_empty():
		return {"ok": false, "reason": &"definition_costs_missing", "position": position}
	for cost_item_id: Variant in costs:
		if StringName(str(cost_item_id)).is_empty() or int(costs[cost_item_id]) <= 0:
			return {"ok": false, "reason": &"definition_costs_invalid", "position": position}
	if int(costs.get(item_id, 0)) <= 0:
		return {"ok": false, "reason": &"selected_item_not_a_cost", "position": position}
	for cost_item_id: Variant in costs:
		if inventory.get_quantity(StringName(str(cost_item_id))) < int(costs[cost_item_id]):
			return {
				"ok": false,
				"reason": &"insufficient_materials",
				"reason_text": _friendly_reason(&"insufficient_materials"),
				"position": position,
				"validation": validation,
			}
	return {"ok": true, "definition": placeable_definition, "validation": validation, "costs": costs}


func advance_ticks(tick_count: int) -> Error:
	if _readonly_replica:
		return ERR_UNAUTHORIZED
	if not _configured or tick_count <= 0:
		return ERR_INVALID_PARAMETER
	for _tick in tick_count:
		world_clock_tick += 1
		_snapshot.world["world_clock_tick"] = world_clock_tick
		_advance_gather_jobs_for_tick(world_clock_tick)
		_dirty = true
	clock_advanced.emit(world_clock_tick)
	return save_now()


func save_now() -> Error:
	if _readonly_replica:
		return ERR_UNAUTHORIZED
	if not _configured:
		return ERR_UNCONFIGURED
	if not _dirty:
		return OK
	_sync_registered_actor_records(_snapshot)
	var save_error := _write_snapshot(_snapshot)
	if save_error == OK:
		_dirty = false
		_last_periodic_save_tick = world_clock_tick
		_flush_gather_notifications()
	return save_error


func placements_for_cell(cell: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _configured:
		return result
	for record: Dictionary in _snapshot.world.placements:
		if record.get("cell", Vector2i.ZERO) == cell:
			result.append(record.duplicate(true))
	return result


func record_source_remaining(
	actor_id: StringName,
	source_id: StringName,
	remaining_count: int,
	accepted_count: int = 0
) -> Error:
	if _readonly_replica:
		return ERR_UNAUTHORIZED
	if not _configured or source_id.is_empty() or remaining_count < 0 or accepted_count < 0:
		return ERR_INVALID_PARAMETER
	var actor_data: Dictionary = _actors.get(actor_id, {})
	var inventory := actor_data.get("inventory") as PlayerInventory
	if inventory == null:
		return ERR_DOES_NOT_EXIST
	var staged := _snapshot.duplicate(true)
	var world_data: Dictionary = staged.world
	var source_counts: Dictionary = world_data.source_remaining_counts.duplicate(true)
	var source_was_known := source_counts.has(source_id)
	var prior_remaining := int(source_counts.get(source_id, remaining_count + accepted_count))
	var effective_remaining := mini(prior_remaining, remaining_count) if source_was_known else remaining_count
	var source_changed := not source_was_known or effective_remaining != prior_remaining
	if source_changed:
		source_counts[source_id] = effective_remaining
	world_data["source_remaining_counts"] = source_counts
	# Sync every loaded actor once so a failed write retains a coherent shared/private snapshot.
	_sync_registered_actor_records(staged)
	var player_record: Dictionary = staged.players.get(actor_id, {"inventory": inventory.snapshot(), "hotbar": _empty_hotbar_snapshot(), "progression": {}}).duplicate(true)
	var progression_result: Dictionary = {"applied": false, "award": {}}
	if accepted_count > 0:
		var previous_remaining := remaining_count + accepted_count
		var completion_id := StringName("gather:%s:%d:%d" % [source_id, previous_remaining, remaining_count])
		progression_result = _apply_progression_to_record(actor_id, player_record, &"gathering", completion_id)
		staged.players[actor_id] = player_record
	var save_error := _write_snapshot(staged)
	if save_error != OK:
		# Keep the accepted pickup's source remainder and inventory snapshot paired
		# in memory; periodic or close-time retry must write both together.
		_snapshot = staged
		_dirty = true
		if bool(progression_result.get("applied", false)):
			_queue_progression_notification(actor_id, progression_result.award)
		return save_error
	_snapshot = staged
	_dirty = false
	if source_changed:
		source_remaining_changed.emit(source_id, effective_remaining)
	if bool(progression_result.get("applied", false)):
		_queue_progression_notification(actor_id, progression_result.award)
	_flush_gather_notifications()
	return OK


func source_remaining_count(source_id: StringName, default_count: int = -1) -> int:
	if not _configured:
		return default_count
	return int(_snapshot.world.source_remaining_counts.get(source_id, default_count))


func private_player_snapshot(actor_id: StringName) -> Dictionary:
	if _readonly_replica:
		return _replica_private_players.get(actor_id, {}).duplicate(true)
	if not _configured or not _actors.has(actor_id):
		return {}
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.get("inventory") as PlayerInventory
	if inventory == null:
		return {}
	return {
		"inventory": inventory.snapshot(),
		"hotbar": (actor_data.get("hotbar") as PlayerHotbar).snapshot()
			if actor_data.get("hotbar") is PlayerHotbar else _empty_hotbar_snapshot(),
		"progression": progression_snapshot(actor_id),
	}


func progression_snapshot(actor_id: StringName) -> Dictionary:
	if _readonly_replica:
		return _replica_progression_snapshots.get(actor_id, {}).duplicate(true)
	if not _configured or actor_id.is_empty():
		return _progression_snapshot_for_record(actor_id, {})
	var record: Dictionary = _snapshot.players.get(actor_id, {})
	return _progression_snapshot_for_record(actor_id, record)


## Host-side private shortcut update. PlayerHotbar enforces the same inventory
## membership checks as local Gear, and the updated snapshot is saved before it
## is acknowledged to the requesting peer.
func request_hotbar_change(
		actor_id: StringName, request_id: StringName, operation: StringName,
		slot: int, item_id: StringName = &"") -> Dictionary:
	if _readonly_replica:
		return _rejection(&"read_only_replica")
	if not _configured or _committing:
		return _rejection(&"world_unavailable" if not _configured else &"transaction_in_progress")
	if actor_id.is_empty() or not _actors.has(actor_id):
		return _rejection(&"actor_unregistered")
	if request_id.is_empty() or slot < 0 or slot >= PlayerHotbar.SLOT_COUNT:
		return _rejection(&"request_identity_missing")
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.get("inventory") as PlayerInventory
	var hotbar := actor_data.get("hotbar") as PlayerHotbar
	if inventory == null or hotbar == null:
		return _rejection(&"hotbar_unavailable")
	var payload := {"operation": operation, "slot": slot, "item_id": item_id}
	var player_record: Dictionary = _snapshot.players.get(actor_id, {})
	var receipts: Dictionary = player_record.get("hotbar_receipts", {})
	var receipt_key := _receipt_key(actor_id, request_id)
	if receipts.has(receipt_key):
		var prior: Dictionary = receipts[receipt_key]
		if prior.get("payload", {}) != payload:
			return _rejection(&"request_id_reused")
		var replay: Dictionary = prior.get("result", {}).duplicate(true)
		replay["replayed"] = true
		return replay
	var candidate := PlayerHotbar.new()
	candidate.bind_inventory(inventory)
	if not candidate.restore_snapshot(hotbar.snapshot(), inventory, false):
		return _rejection(&"hotbar_unavailable")
	var changed := false
	match operation:
		&"assign":
			changed = candidate.assign(slot, item_id, inventory)
		&"clear":
			changed = item_id.is_empty() and candidate.clear(slot)
		&"select":
			changed = item_id.is_empty() and candidate.select(slot)
		_:
			return _rejection(&"request_invalid")
	if not changed:
		return _rejection(&"hotbar_item_unavailable")
	var next_hotbar := candidate.snapshot()
	var staged := _snapshot.duplicate(true)
	_sync_registered_actor_records(staged)
	var staged_players: Dictionary = staged.get("players", {}).duplicate(true)
	var staged_player: Dictionary = staged_players.get(actor_id, {}).duplicate(true)
	staged_player["hotbar"] = next_hotbar
	var staged_receipts: Dictionary = staged_player.get("hotbar_receipts", {}).duplicate(true)
	var result := {"ok": true, "hotbar": next_hotbar.duplicate(true), "replayed": false}
	staged_receipts[receipt_key] = {"payload": payload, "result": result.duplicate(true)}
	staged_player["hotbar_receipts"] = staged_receipts
	staged_players[actor_id] = staged_player
	staged["players"] = staged_players
	if _write_snapshot(staged) != OK:
		return _rejection(&"save_failed")
	_snapshot = staged
	_dirty = false
	_last_periodic_save_tick = world_clock_tick
	if not hotbar.restore_snapshot(next_hotbar, inventory, true):
		push_error("Saved hotbar update could not be installed on its registered actor.")
		return _rejection(&"hotbar_unavailable")
	_dirty = false
	return result


func request_gather_order(actor_id: StringName, request_id: StringName, worker_id: StringName, bin_object_id: StringName) -> ColonyGatherJobResult:
	if _readonly_replica:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"read_only_replica"))
	if not _configured:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"world_unavailable"))
	if _committing:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"transaction_in_progress"))
	if actor_id.is_empty() or not _actors.has(actor_id):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"actor_unregistered"))
	if request_id.is_empty() or worker_id.is_empty() or bin_object_id.is_empty():
		return ColonyGatherJobResult.from_dictionary(_rejection(&"request_identity_missing"))
	var receipt_key := _receipt_key(actor_id, request_id)
	var receipts: Dictionary = _snapshot.world.gather_order_receipts
	var payload := {"worker_id": worker_id, "bin_object_id": bin_object_id}
	if receipts.has(receipt_key):
		var prior: Dictionary = receipts[receipt_key]
		if prior.get("payload", {}) == payload:
			var replay := ColonyGatherJobResult.from_dictionary(prior.get("result", {}))
			replay.replayed = true
			return replay
		return ColonyGatherJobResult.from_dictionary(_rejection(&"request_id_reused"))
	if not _gather_workers.has(worker_id):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"worker_unavailable"))
	var worker: Dictionary = _gather_workers[worker_id]
	if not _actor_within_worker_range(actor_id, worker):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"actor_out_of_range"))
	var bin_record := _placement_for_object(bin_object_id)
	if bin_record.is_empty() or bin_record.get("definition_id", &"") != &"colony.supply_bin" \
		or _is_object_reclaimed(bin_object_id):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"supply_bin_unavailable"))
	if not _active_gather_job_for_worker(worker_id).is_empty():
		return ColonyGatherJobResult.from_dictionary(_rejection(&"worker_busy"))
	var readiness := _gather_order_readiness(actor_id, worker_id, bin_object_id)
	if not bool(readiness.get("ok", false)):
		return ColonyGatherJobResult.from_dictionary(readiness)
	var recovery_delivery := bool(readiness.get("recovery_delivery", false))
	var batch_count := int(readiness.get("batch_count", worker.batch_count))
	var delivery_position := _bin_delivery_position(bin_record)
	var job_record := GatherJobs.create_record(
		actor_id,
		request_id,
		worker_id,
		worker.source_id,
		bin_object_id,
		batch_count,
		worker.home_position,
		worker.patch_position,
		delivery_position,
		world_clock_tick
	)
	job_record["recovery_delivery"] = recovery_delivery
	var world_data: Dictionary = _snapshot.world
	job_record["sequence"] = int(world_data.get("next_gather_sequence", 1))
	var job_id: StringName = job_record.job_id
	var result := ColonyGatherJobResult.new()
	result.ok = true
	result.job_id = job_id
	result.record = job_record
	result.recovery_delivery = recovery_delivery
	result.replayed = false
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var jobs: Dictionary = staged_world.gather_jobs.duplicate(true)
	jobs[job_id] = job_record
	staged_world["gather_jobs"] = jobs
	var staged_receipts: Dictionary = staged_world.gather_order_receipts.duplicate(true)
	staged_receipts[receipt_key] = {"payload": payload, "result": result.to_dictionary()}
	staged_world["gather_order_receipts"] = staged_receipts
	staged_world["next_gather_sequence"] = int(job_record.sequence) + 1
	if recovery_delivery:
		var staged_bench: Dictionary = staged_world.get("lookout_bench", _new_lookout_bench_record()).duplicate(true)
		staged_bench["recovery_status"] = LOOKOUT_RECOVERY_RESERVED
		staged_bench["recovery_job_id"] = job_id
		staged_world["lookout_bench"] = staged_bench
	_sync_registered_actor_records(staged)
	_committing = true
	var save_error := _write_snapshot(staged)
	_committing = false
	if save_error != OK:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"save_failed"))
	_snapshot = staged
	_dirty = false
	gather_order_updated.emit(job_record.duplicate(true))
	if recovery_delivery:
		lookout_bench_state_changed.emit(lookout_bench_snapshot())
	_flush_gather_notifications()
	return result


func request_cancel_job(actor_id: StringName, request_id: StringName, job_id: StringName) -> ColonyGatherJobResult:
	if _readonly_replica:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"read_only_replica"))
	if not _configured:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"world_unavailable"))
	if _committing:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"transaction_in_progress"))
	if actor_id.is_empty() or not _actors.has(actor_id):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"actor_unregistered"))
	if request_id.is_empty() or job_id.is_empty():
		return ColonyGatherJobResult.from_dictionary(_rejection(&"request_identity_missing"))
	var receipt_key := _receipt_key(actor_id, request_id)
	var receipts: Dictionary = _snapshot.world.gather_cancel_receipts
	var payload := {"job_id": job_id}
	if receipts.has(receipt_key):
		var prior: Dictionary = receipts[receipt_key]
		if prior.get("payload", {}) == payload:
			var replay := ColonyGatherJobResult.from_dictionary(prior.get("result", {}))
			replay.replayed = true
			return replay
		return ColonyGatherJobResult.from_dictionary(_rejection(&"request_id_reused"))
	var jobs: Dictionary = _snapshot.world.gather_jobs
	if not jobs.has(job_id):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"job_not_found"))
	var current: Dictionary = jobs[job_id]
	if current.get("actor_id", &"") != actor_id:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"job_not_owned"))
	var worker_id: StringName = current.get("worker_id", &"")
	if not _gather_workers.has(worker_id):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"worker_unavailable"))
	var worker: Dictionary = _gather_workers[worker_id]
	if not _actor_within_worker_range(actor_id, worker):
		return ColonyGatherJobResult.from_dictionary(_rejection(&"actor_out_of_range"))
	if StringName(str(current.get("phase", ""))) not in [
		GatherJobs.PHASE_PENDING, GatherJobs.PHASE_OUTBOUND, GatherJobs.PHASE_WORKING,
	]:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"job_not_cancellable"))
	var current_position := GatherJobs.position_at_tick(current, world_clock_tick)
	var cancelled := GatherJobs.set_phase(
		current,
		GatherJobs.PHASE_CANCELLED,
		current_position,
		Vector3(current.home_position),
		world_clock_tick,
		GatherJobs.travel_ticks(current_position, current.home_position)
	)
	var result := ColonyGatherJobResult.new()
	result.ok = true
	result.job_id = job_id
	result.record = cancelled
	result.replayed = false
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var staged_jobs: Dictionary = staged_world.gather_jobs.duplicate(true)
	staged_jobs[job_id] = cancelled
	staged_world["gather_jobs"] = staged_jobs
	var recovery_released := false
	if bool(current.get("recovery_delivery", false)):
		var staged_bench: Dictionary = staged_world.get("lookout_bench", _new_lookout_bench_record()).duplicate(true)
		if StringName(str(staged_bench.get("recovery_status", ""))) == LOOKOUT_RECOVERY_RESERVED \
				and StringName(str(staged_bench.get("recovery_job_id", ""))) == job_id:
			staged_bench["recovery_status"] = LOOKOUT_RECOVERY_AVAILABLE
			staged_bench["recovery_job_id"] = &""
			staged_world["lookout_bench"] = staged_bench
			recovery_released = true
	var staged_receipts: Dictionary = staged_world.gather_cancel_receipts.duplicate(true)
	staged_receipts[receipt_key] = {"payload": payload, "result": result.to_dictionary()}
	staged_world["gather_cancel_receipts"] = staged_receipts
	_sync_registered_actor_records(staged)
	_committing = true
	var save_error := _write_snapshot(staged)
	_committing = false
	if save_error != OK:
		return ColonyGatherJobResult.from_dictionary(_rejection(&"save_failed"))
	_snapshot = staged
	_dirty = false
	gather_order_updated.emit(cancelled.duplicate(true))
	if recovery_released:
		lookout_bench_state_changed.emit(lookout_bench_snapshot())
	_flush_gather_notifications()
	return result


func gather_job_for_worker(worker_id: StringName) -> Dictionary:
	var active := _active_gather_job_for_worker(worker_id)
	if not active.is_empty():
		return active
	var latest: Dictionary = {}
	for candidate: Dictionary in _snapshot.world.gather_jobs.values():
		if candidate.get("worker_id", &"") == worker_id and int(candidate.get("sequence", -1)) > int(latest.get("sequence", -1)):
			latest = candidate
	return latest.duplicate(true)


## Patch stock is shared world state. A read-only replica learns it only from
## the host's scoped cell snapshot; it never invents or persists the count.
func gather_worker_patch_stock(worker_id: StringName) -> int:
	if not _configured or not _gather_workers.has(worker_id):
		return -1
	var worker: Dictionary = _gather_workers[worker_id]
	return source_remaining_count(StringName(str(worker.get("source_id", ""))), -1)


func gather_worker_position(worker_id: StringName, tick: int = -1) -> Vector3:
	var job := gather_job_for_worker(worker_id)
	if job.is_empty():
		return Vector3(_gather_workers.get(worker_id, {}).get("home_position", Vector3.ZERO))
	return GatherJobs.position_at_tick(job, world_clock_tick if tick < 0 else tick)


func get_bin_delivered_count(object_id: StringName) -> int:
	if not _configured:
		return 0
	return int(_snapshot.world.bin_delivered_counts.get(object_id, 0))


## Read-only preflight shared by Fern's prompt and the authoritative order path.
## Normal orders remain unchanged; the fallback advertises only a viable,
## one-use delivery under the same conditions it will accept.
func gather_order_readiness(
		actor_id: StringName, worker_id: StringName, bin_object_id: StringName) -> Dictionary:
	if not _configured:
		return _rejection(&"world_unavailable")
	return _gather_order_readiness(actor_id, worker_id, bin_object_id)


func snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


## Fraction of the current authoritative world tick for visual interpolation.
## A replica has only the host's observed integer tick, so it never predicts
## growth from its own wall time.
func clock_tick_fraction() -> float:
	if not _configured or _readonly_replica:
		return 0.0
	var tick_duration := 1.0 / CLOCK_TICKS_PER_SECOND
	# During a catch-up loop, each clock signal is emitted before pending ticks
	# are consumed. Keep the interpolation fraction at zero until the authority
	# reaches its current tick instead of letting a view run ahead after a stall.
	if _clock_accumulator >= tick_duration:
		return 0.0
	return clampf(_clock_accumulator / tick_duration, 0.0, 0.999999)


func is_readonly_replica() -> bool:
	return _readonly_replica


func _process(delta: float) -> void:
	if not _configured or _readonly_replica:
		return
	_clock_accumulator += delta
	while _clock_accumulator >= 1.0 / CLOCK_TICKS_PER_SECOND:
		_clock_accumulator -= 1.0 / CLOCK_TICKS_PER_SECOND
		world_clock_tick += 1
		_snapshot.world["world_clock_tick"] = world_clock_tick
		var gather_changed := _advance_gather_jobs_for_tick(world_clock_tick)
		_dirty = true
		clock_advanced.emit(world_clock_tick)
		if gather_changed:
			save_now()
	if _dirty and world_clock_tick - _last_periodic_save_tick >= 15:
		_last_periodic_save_tick = world_clock_tick
		save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _configured and not _readonly_replica:
		save_now()


func _restore_actor_record(inventory: PlayerInventory, hotbar: PlayerHotbar, player_record: Dictionary) -> bool:
	var inventory_data: Variant = player_record.get("inventory", {})
	if not inventory_data is Dictionary or not _install_inventory_snapshot(inventory, inventory_data):
		return false
	inventory.changed.emit()
	if hotbar != null:
		hotbar.bind_inventory(inventory)
		if not hotbar.restore_snapshot(player_record.get("hotbar", _empty_hotbar_snapshot()), inventory):
			return false
	return true


func _try_grant_valley_tree_seeds_on_bind(
		actor_id: StringName, inventory: PlayerInventory, player_record: Dictionary) -> bool:
	var plan := _plan_valley_tree_seed_grant(
		inventory.snapshot(), inventory.max_slots, inventory, player_record, inventory.revision + 1
	)
	if not bool(plan.get("changed", false)):
		return false
	var staged := _snapshot.duplicate(true)
	_sync_registered_actor_records(staged)
	var staged_players: Dictionary = staged.get("players", {})
	var staged_record: Dictionary = staged_players.get(actor_id, player_record)
	staged_record["inventory"] = plan.inventory
	staged_record[PLAYER_ITEM_GRANTS_KEY] = player_record.get(PLAYER_ITEM_GRANTS_KEY, {})
	staged_players[actor_id] = staged_record
	staged["players"] = staged_players
	var previous_snapshot := _snapshot
	if _write_snapshot(staged) != OK:
		return false
	_snapshot = staged
	if not _install_inventory_snapshot(inventory, plan.inventory):
		_snapshot = previous_snapshot
		var rollback_error := _write_snapshot(previous_snapshot)
		if rollback_error != OK:
			push_error("Tree seed grant install failed and save rollback also failed: %s" % rollback_error)
		return false
	inventory.changed.emit()
	_dirty = false
	_last_periodic_save_tick = world_clock_tick
	return true


func _plan_valley_tree_seed_grant(
		base_inventory_data: Dictionary,
		max_slots: int,
		definition_source: PlayerInventory,
		player_record: Dictionary,
		resulting_revision: int
	) -> Dictionary:
	var grants_value: Variant = player_record.get(PLAYER_ITEM_GRANTS_KEY, {})
	if not grants_value is Dictionary:
		return {"changed": false}
	var grants: Dictionary = grants_value.duplicate(true)
	var raw_delivered: Variant = grants.get(VALLEY_TREE_SEED_GRANT_ID, [])
	if not raw_delivered is Array:
		return {"changed": false}
	var delivered: Array[StringName] = []
	var delivered_set: Dictionary[StringName, bool] = {}
	for raw_id: Variant in raw_delivered:
		var item_id := StringName(str(raw_id))
		if item_id.is_empty() or delivered_set.has(item_id):
			return {"changed": false}
		delivered.append(item_id)
		delivered_set[item_id] = true
	var all_delivered := true
	for definition: ItemDefinition in ValleyTreeSeedsScript.BONUS_SEEDS:
		if not delivered_set.has(definition.id):
			all_delivered = false
			break
	if all_delivered:
		return {"changed": false}

	var staged_inventory := PlayerInventory.new()
	staged_inventory.max_slots = max_slots
	for definition in ITEM_DEFINITIONS:
		if not staged_inventory.register_definition(definition):
			return {"changed": false}
	if definition_source != null:
		var base_quantities: Variant = base_inventory_data.get("quantities", {})
		if base_quantities is Dictionary:
			for raw_item_id: Variant in base_quantities:
				var source_definition := definition_source.get_definition(StringName(str(raw_item_id)))
				if source_definition != null and not staged_inventory.register_definition(source_definition):
					return {"changed": false}
	if not staged_inventory.restore_snapshot(base_inventory_data, ITEM_DEFINITIONS, false):
		return {"changed": false}

	for definition: ItemDefinition in ValleyTreeSeedsScript.BONUS_SEEDS:
		if delivered_set.has(definition.id):
			continue
		if staged_inventory.try_add(definition, 1) != 1:
			continue
		delivered.append(definition.id)
		delivered_set[definition.id] = true
	if delivered.size() != raw_delivered.size():
		grants[VALLEY_TREE_SEED_GRANT_ID] = delivered
		player_record[PLAYER_ITEM_GRANTS_KEY] = grants
		var inventory_snapshot := staged_inventory.snapshot()
		inventory_snapshot["revision"] = resulting_revision
		return {
			"changed": true,
			"inventory": inventory_snapshot,
		}
	return {"changed": false}


func _install_inventory_snapshot(inventory: PlayerInventory, data: Dictionary) -> bool:
	return inventory.restore_snapshot(data, ITEM_DEFINITIONS, false)


func _sync_registered_actor_records(target_snapshot: Dictionary) -> void:
	var players: Dictionary = target_snapshot.players.duplicate(true)
	for actor_id: StringName in _actors:
		var actor_data: Dictionary = _actors[actor_id]
		var inventory := actor_data.inventory as PlayerInventory
		if inventory == null:
			continue
		var player_record: Dictionary = players.get(actor_id, {
			"inventory": {}, "hotbar": _empty_hotbar_snapshot(), "progression": {},
			"pickup_receipts": {}, "hotbar_receipts": {},
		}).duplicate(true)
		player_record["inventory"] = inventory.snapshot()
		var hotbar := actor_data.hotbar as PlayerHotbar
		if hotbar != null:
			player_record["hotbar"] = hotbar.snapshot()
		players[actor_id] = player_record
	target_snapshot["players"] = players


func _hotbar_snapshot_for_inventory(actor_data: Dictionary, inventory_snapshot: Dictionary) -> Dictionary:
	var hotbar := actor_data.get("hotbar") as PlayerHotbar
	if hotbar == null:
		return _empty_hotbar_snapshot()
	return hotbar.snapshot_for_inventory(inventory_snapshot)


func _on_actor_inventory_changed(actor_id: StringName) -> void:
	if _committing or not _configured or not _actors.has(actor_id):
		return
	_dirty = true


func _on_actor_hotbar_changed(actor_id: StringName) -> void:
	_on_actor_inventory_changed(actor_id)


func _advance_gather_jobs_for_tick(tick: int) -> bool:
	var world_data: Dictionary = _snapshot.world
	var jobs: Dictionary = world_data.gather_jobs
	var changed_jobs := false
	for job_id: StringName in jobs.keys():
		var current: Dictionary = jobs[job_id]
		var phase := StringName(str(current.get("phase", "")))
		if not GatherJobs.is_active(current) or tick < int(current.get("phase_end_tick", tick + 1)):
			continue
		var updated: Dictionary
		match phase:
			GatherJobs.PHASE_PENDING:
				updated = GatherJobs.set_phase(
					current, GatherJobs.PHASE_OUTBOUND,
					current.home_position, current.patch_position, tick,
					GatherJobs.travel_ticks(current.home_position, current.patch_position)
				)
			GatherJobs.PHASE_OUTBOUND:
				updated = GatherJobs.set_phase(
					current, GatherJobs.PHASE_WORKING,
					current.patch_position, current.patch_position, tick,
					GatherJobs.WORK_DURATION_TICKS
				)
			GatherJobs.PHASE_WORKING:
				var batch_count := int(current.batch_count)
				if bool(current.get("recovery_delivery", false)):
					updated = GatherJobs.set_phase(
						current, GatherJobs.PHASE_DELIVERING,
						current.patch_position, current.delivery_position, tick,
						GatherJobs.travel_ticks(current.patch_position, current.delivery_position)
					)
					updated["gathered_count"] = batch_count
				else:
					var source_id: StringName = current.source_id
					var sources: Dictionary = world_data.source_remaining_counts.duplicate(true)
					var available := int(sources.get(source_id, 0))
					if available < batch_count:
						updated = GatherJobs.set_phase(
							current, GatherJobs.PHASE_CANCELLED,
							current.patch_position, current.home_position, tick,
							GatherJobs.travel_ticks(current.patch_position, current.home_position)
						)
						updated["cancel_reason"] = &"patch_depleted"
					else:
						sources[source_id] = available - batch_count
						world_data["source_remaining_counts"] = sources
						updated = GatherJobs.set_phase(
							current, GatherJobs.PHASE_DELIVERING,
							current.patch_position, current.delivery_position, tick,
							GatherJobs.travel_ticks(current.patch_position, current.delivery_position)
						)
						updated["gathered_count"] = batch_count
			GatherJobs.PHASE_DELIVERING:
				var bin_id: StringName = current.bin_object_id
				var delivered_counts: Dictionary = world_data.bin_delivered_counts.duplicate(true)
				if not bool(current.get("delivery_applied", false)):
					var new_count := int(delivered_counts.get(bin_id, 0)) + int(current.batch_count)
					delivered_counts[bin_id] = new_count
					world_data["bin_delivered_counts"] = delivered_counts
					_pending_bin_events.append({"object_id": bin_id, "count": new_count})
					if bool(current.get("recovery_delivery", false)):
						var bench: Dictionary = world_data.get("lookout_bench", _new_lookout_bench_record()).duplicate(true)
						if StringName(str(bench.get("recovery_status", ""))) == LOOKOUT_RECOVERY_RESERVED \
								and StringName(str(bench.get("recovery_job_id", ""))) == StringName(str(current.get("job_id", ""))):
							bench["recovery_status"] = LOOKOUT_RECOVERY_USED
							world_data["lookout_bench"] = bench
							_pending_lookout_bench_state_event = true
				updated = GatherJobs.set_phase(
					current, GatherJobs.PHASE_DELIVERED,
					current.delivery_position, current.delivery_position, tick, 0
				)
				updated["delivery_applied"] = true
				updated["delivered_count"] = int(current.batch_count)
				updated["delivery_completion_id"] = current.completion_id
			_:
				continue
		jobs[job_id] = updated
		_queue_gather_job_notification(updated)
		changed_jobs = true
	world_data["gather_jobs"] = jobs
	return changed_jobs


func _queue_gather_job_notification(record: Dictionary) -> void:
	_pending_gather_job_events.append(record.duplicate(true))


func _flush_gather_notifications() -> void:
	for record: Dictionary in _pending_gather_job_events:
		gather_order_updated.emit(record)
	for event: Dictionary in _pending_bin_events:
		bin_supplies_changed.emit(event.object_id, int(event.count))
	if _pending_lookout_bench_state_event:
		lookout_bench_state_changed.emit(lookout_bench_snapshot())
	for event: Dictionary in _pending_progression_events:
		progression_awarded.emit(event.actor_id, event.award)
	_pending_gather_job_events.clear()
	_pending_bin_events.clear()
	_pending_progression_events.clear()
	_pending_lookout_bench_state_event = false


func _queue_progression_notification(actor_id: StringName, award: Dictionary) -> void:
	var completion_id := StringName(str(award.get("completion_id", "")))
	for pending: Dictionary in _pending_progression_events:
		if pending.get("actor_id", &"") == actor_id \
			and pending.get("award", {}).get("completion_id", &"") == completion_id:
			return
	_pending_progression_events.append({"actor_id": actor_id, "award": award.duplicate(true)})


func _active_gather_job_for_worker(worker_id: StringName) -> Dictionary:
	if not _configured:
		return {}
	for record: Dictionary in _snapshot.world.gather_jobs.values():
		if record.get("worker_id", &"") != worker_id:
			continue
		if GatherJobs.is_active(record):
			return record.duplicate(true)
		if StringName(str(record.get("phase", ""))) == GatherJobs.PHASE_CANCELLED \
			and world_clock_tick < int(record.get("phase_end_tick", world_clock_tick)):
			return record.duplicate(true)
	return {}


func _actor_within_worker_range(actor_id: StringName, worker: Dictionary) -> bool:
	var actor_data: Dictionary = _actors.get(actor_id, {})
	var actor_body := actor_data.get("actor_body") as Node3D
	return actor_body != null and actor_body.global_position.distance_to(worker.home_position) <= 4.0


func _gather_order_readiness(
		actor_id: StringName, worker_id: StringName, bin_object_id: StringName) -> Dictionary:
	if _committing:
		return _rejection(&"transaction_in_progress")
	if actor_id.is_empty() or not _actors.has(actor_id):
		return _rejection(&"actor_unregistered")
	if worker_id.is_empty() or bin_object_id.is_empty():
		return _rejection(&"request_identity_missing")
	if not _gather_workers.has(worker_id):
		return _rejection(&"worker_unavailable")
	var worker: Dictionary = _gather_workers[worker_id]
	if not _actor_within_worker_range(actor_id, worker):
		return _rejection(&"actor_out_of_range")
	var bin_record := _placement_for_object(bin_object_id)
	if bin_record.is_empty() or bin_record.get("definition_id", &"") != &"colony.supply_bin" \
			or _is_object_reclaimed(bin_object_id):
		return _rejection(&"supply_bin_unavailable")
	if not _active_gather_job_for_worker(worker_id).is_empty():
		return _rejection(&"worker_busy")
	var batch_count := int(worker.batch_count)
	var remaining := source_remaining_count(worker.source_id)
	if _readonly_replica and remaining < 0:
		return _rejection(&"patch_stock_unavailable")
	if remaining >= batch_count:
		return {"ok": true, "recovery_delivery": false, "batch_count": batch_count}
	if remaining > 0:
		return _rejection(&"patch_depleted")
	if _has_usable_branch_wood_in_any_bin():
		var patch_rejection := _rejection(&"patch_depleted")
		patch_rejection["branch_wood_in_bin"] = true
		return patch_rejection
	if lookout_traveller_stage() != LOOKOUT_TRAVELLER_STAGE_DISCOVERED:
		return _rejection(&"lookout_traveller_not_ready")
	var bench: Dictionary = _snapshot.world.get("lookout_bench", _new_lookout_bench_record())
	var recovery_status := StringName(str(bench.get("recovery_status", LOOKOUT_RECOVERY_AVAILABLE)))
	if recovery_status == LOOKOUT_RECOVERY_USED:
		return _rejection(&"recovery_delivery_used")
	if recovery_status == LOOKOUT_RECOVERY_RESERVED:
		return _rejection(&"recovery_delivery_reserved")
	if recovery_status != LOOKOUT_RECOVERY_AVAILABLE:
		return _rejection(&"recovery_state_invalid")
	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.get("inventory") as PlayerInventory
	if inventory == null:
		return _rejection(&"actor_unregistered")
	if bool(bench.get("first_withdrawal_recorded", false)) \
			and inventory.get_quantity(BRANCH_WOOD_DEFINITION.id) > 0:
		return _rejection(&"branch_wood_already_available")
	if not progression_snapshot(actor_id).get("unlocked_ids", []).has(LOOKOUT_BENCH_DEFINITION.required_unlock):
		return _rejection(&"required_unlock_missing")
	var pebble_definition := inventory.get_definition(&"material.river_pebble")
	if pebble_definition == null or inventory.get_quantity(&"material.river_pebble") < int(
			LOOKOUT_BENCH_DEFINITION.material_costs.get(&"material.river_pebble", 2)):
		return _rejection(&"insufficient_materials")
	return {"ok": true, "recovery_delivery": true, "batch_count": batch_count}


func _has_usable_branch_wood_in_any_bin() -> bool:
	var reclaimed: Array = _snapshot.world.get("reclaimed_object_ids", [])
	var delivered_counts: Dictionary = _snapshot.world.get("bin_delivered_counts", {})
	for record: Dictionary in _snapshot.world.get("placements", []):
		var object_id := StringName(str(record.get("object_id", "")))
		if object_id.is_empty() or reclaimed.has(object_id) \
				or StringName(str(record.get("definition_id", ""))) != &"colony.supply_bin":
			continue
		if int(delivered_counts.get(object_id, 0)) > 0:
			return true
	return false


func _lookout_bench_site_occupied(position: Vector3, footprint_radius_m: float) -> bool:
	var point := Vector2(position.x, position.z)
	for record: Dictionary in _snapshot.world.get("placements", []):
		var transform: Transform3D = record.get("transform", Transform3D.IDENTITY)
		var other := Vector2(transform.origin.x, transform.origin.z)
		var other_radius := float(record.get("footprint_radius_m", 0.0))
		if point.distance_to(other) < footprint_radius_m + other_radius:
			return true
	return false


func _placement_for_object(object_id: StringName) -> Dictionary:
	if not _configured:
		return {}
	for record: Dictionary in _snapshot.world.placements:
		if StringName(str(record.get("object_id", ""))) == object_id:
			return record.duplicate(true)
	return {}


func _bin_delivery_position(record: Dictionary) -> Vector3:
	var transform: Transform3D = record.get("transform", Transform3D.IDENTITY)
	return transform.origin + Vector3.UP * 0.8


func _write_snapshot(snapshot_data: Dictionary) -> Error:
	if _readonly_replica or _save_store == null:
		return ERR_UNCONFIGURED
	return _save_store.write(snapshot_data)


func _simulate_pickup_add(
	inventory: PlayerInventory,
	item_definition: ItemDefinition,
	requested_count: int
) -> Dictionary:
	var staged_inventory := PlayerInventory.new()
	staged_inventory.max_slots = inventory.max_slots
	var definitions: Array[ItemDefinition] = []
	for definition in ITEM_DEFINITIONS:
		definitions.append(definition)
	for item_id: StringName in inventory.get_item_ids():
		var definition := inventory.get_definition(item_id)
		if definition != null and not definitions.has(definition):
			definitions.append(definition)
	if item_definition != null and not definitions.has(item_definition):
		definitions.append(item_definition)
	for definition in definitions:
		if not staged_inventory.register_definition(definition):
			return {"accepted_count": 0, "inventory": {}}
	if not staged_inventory.restore_snapshot(inventory.snapshot(), definitions, false):
		return {"accepted_count": 0, "inventory": {}}
	var accepted_count := staged_inventory.try_add(item_definition, requested_count)
	return {"accepted_count": accepted_count, "inventory": staged_inventory.snapshot()}


func _new_snapshot() -> Dictionary:
	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"world": {
			"world_clock_tick": 0,
			"placements": [],
			"placement_receipts": {},
			"reclaimed_object_ids": [],
			"source_remaining_counts": {},
			"pickup_sources": {},
			"gather_jobs": {},
			"gather_order_receipts": {},
			"gather_cancel_receipts": {},
			"bin_delivered_counts": {},
			"next_gather_sequence": 1,
			"lookout_bench": _new_lookout_bench_record(),
			"lookout_travellers": {
				LOOKOUT_TRAVELLER_ID: _new_lookout_traveller_record(),
			},
		},
		"players": {},
	}


func _is_supported_snapshot(snapshot_data: Dictionary) -> bool:
	if int(snapshot_data.get("schema_version", 0)) != SAVE_SCHEMA_VERSION:
		return false
	var world_data: Variant = snapshot_data.get("world")
	var players_data: Variant = snapshot_data.get("players")
	if not world_data is Dictionary or not players_data is Dictionary:
		return false
	if not world_data.get("placements", []) is Array or not world_data.get("placement_receipts", {}) is Dictionary:
		return false
	if not world_data.get("reclaimed_object_ids", []) is Array:
		return false
	world_data.get_or_add("source_remaining_counts", {})
	world_data.get_or_add("pickup_sources", {})
	world_data.get_or_add("gather_jobs", {})
	world_data.get_or_add("gather_order_receipts", {})
	world_data.get_or_add("gather_cancel_receipts", {})
	world_data.get_or_add("bin_delivered_counts", {})
	world_data.get_or_add("next_gather_sequence", 1)
	world_data.get_or_add("lookout_bench", _new_lookout_bench_record())
	world_data.get_or_add("lookout_travellers", {})
	if not world_data.get("source_remaining_counts", {}) is Dictionary:
		return false
	if not world_data.get("pickup_sources", {}) is Dictionary:
		return false
	if not world_data.get("gather_jobs", {}) is Dictionary \
		or not world_data.get("gather_order_receipts", {}) is Dictionary \
		or not world_data.get("gather_cancel_receipts", {}) is Dictionary \
		or not world_data.get("bin_delivered_counts", {}) is Dictionary:
		return false
	if not world_data.get("lookout_travellers", {}) is Dictionary:
		return false
	if not world_data.get("lookout_bench", {}) is Dictionary:
		return false
	var bench: Dictionary = world_data.lookout_bench
	bench.get_or_add("version", 1)
	bench.get_or_add("first_withdrawal_recorded", false)
	bench.get_or_add("withdrawal_receipts", {})
	bench.get_or_add("build_receipts", {})
	bench.get_or_add("record", {})
	bench.get_or_add("recovery_status", LOOKOUT_RECOVERY_AVAILABLE)
	bench.get_or_add("recovery_job_id", &"")
	if int(bench.get("version", 0)) != 1 \
			or typeof(bench.get("first_withdrawal_recorded")) != TYPE_BOOL \
			or not bench.get("withdrawal_receipts", {}) is Dictionary \
			or not bench.get("build_receipts", {}) is Dictionary \
			or not bench.get("record", {}) is Dictionary \
			or not _is_valid_lookout_recovery_status(bench.get("recovery_status")):
		return false
	var recovery_job_id := StringName(str(bench.get("recovery_job_id", "")))
	if (StringName(str(bench.get("recovery_status", ""))) == LOOKOUT_RECOVERY_AVAILABLE) \
			!= recovery_job_id.is_empty():
		return false
	for receipts_key in ["withdrawal_receipts", "build_receipts"]:
		for receipt_key: Variant in bench[receipts_key]:
			var receipt: Variant = bench[receipts_key][receipt_key]
			if StringName(str(receipt_key)).is_empty() or not receipt is Dictionary \
					or not receipt.get("payload", {}) is Dictionary \
					or not receipt.get("result", {}) is Dictionary \
					or not bool(receipt.result.get("ok", false)):
				return false
	if not bench.record.is_empty():
		if StringName(str(bench.record.get("object_id", ""))) != LOOKOUT_BENCH_ID \
				or StringName(str(bench.record.get("definition_id", ""))) != LOOKOUT_BENCH_DEFINITION.definition_id \
				or StringName(str(bench.record.get("actor_id", ""))).is_empty() \
				or not bench.record.get("position", null) is Vector3 \
				or not Vector3(bench.record.position).is_finite():
			return false
	var traveller_records: Dictionary = world_data.lookout_travellers
	if not traveller_records.has(LOOKOUT_TRAVELLER_ID):
		traveller_records[LOOKOUT_TRAVELLER_ID] = _new_lookout_traveller_record()
	for raw_traveller_id: Variant in traveller_records:
		var traveller_id := StringName(str(raw_traveller_id))
		var traveller_value: Variant = traveller_records[raw_traveller_id]
		if traveller_id.is_empty() or not traveller_value is Dictionary:
			return false
		var traveller: Dictionary = traveller_value
		traveller.get_or_add("version", 1)
		traveller.get_or_add("stage", LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED)
		traveller.get_or_add("discovery_receipts", {})
		if int(traveller.get("version", 0)) != 1 \
			or not _is_valid_lookout_traveller_stage(traveller.get("stage")) \
			or not traveller.get("discovery_receipts", {}) is Dictionary:
			return false
		var traveller_receipts: Dictionary = traveller.discovery_receipts
		for receipt_key: Variant in traveller_receipts:
			var receipt: Variant = traveller_receipts[receipt_key]
			if StringName(str(receipt_key)).is_empty() or not receipt is Dictionary \
				or not receipt.get("payload", {}) is Dictionary \
				or not receipt.get("result", {}) is Dictionary:
				return false
			var receipt_payload: Dictionary = receipt.payload
			var receipt_result: Dictionary = receipt.result
			if StringName(str(receipt_payload.get("traveller_id", ""))) != traveller_id \
				or not bool(receipt_result.get("ok", false)) \
				or not _is_valid_lookout_traveller_stage(receipt_result.get("stage")):
				return false
	var lookout_traveller: Dictionary = traveller_records[LOOKOUT_TRAVELLER_ID]
	if StringName(str(lookout_traveller.get("stage", ""))) == LOOKOUT_TRAVELLER_STAGE_RESTING \
			and bench.get("record", {}).is_empty():
		return false
	if int(world_data.get("world_clock_tick", -1)) < 0:
		return false
	for source_id: Variant in world_data.source_remaining_counts:
		if StringName(str(source_id)).is_empty() or int(world_data.source_remaining_counts[source_id]) < 0:
			return false
	for source_id: Variant in world_data.pickup_sources:
		var pickup_source: Variant = world_data.pickup_sources[source_id]
		if StringName(str(source_id)).is_empty() or not pickup_source is Dictionary:
			return false
		if StringName(str(pickup_source.get("item_id", ""))).is_empty() \
			or int(pickup_source.get("authored_count", 0)) <= 0 \
			or int(pickup_source.get("revision", -1)) < 0 \
			or not pickup_source.get("cell", null) is Vector2i:
			return false
	var seen_ids: Dictionary = {}
	for record: Variant in world_data.get("placements", []):
		if not record is Dictionary:
			return false
		var object_id := StringName(str(record.get("object_id", "")))
		if object_id.is_empty() or seen_ids.has(object_id):
			return false
		seen_ids[object_id] = true
		if not record.get("transform", Transform3D.IDENTITY) is Transform3D:
			return false
		if StringName(str(record.get("definition_id", ""))).is_empty():
			return false
		if StringName(str(record.get("actor_id", ""))).is_empty():
			return false
		if int(record.get("definition_version", 0)) <= 0 or int(record.get("planted_tick", -1)) < 0:
			return false
		if float(record.get("footprint_radius_m", 0.0)) <= 0.0:
			return false
		if not record.get("cell", Vector2i.ZERO) is Vector2i:
			return false
	for raw_object_id: Variant in world_data.reclaimed_object_ids:
		var reclaimed_id := StringName(str(raw_object_id))
		if reclaimed_id.is_empty() or seen_ids.has(reclaimed_id):
			return false
		seen_ids[reclaimed_id] = true
	for receipt_key: Variant in world_data.placement_receipts:
		var receipt: Variant = world_data.placement_receipts[receipt_key]
		if StringName(str(receipt_key)).is_empty() or not receipt is Dictionary:
			return false
		if not receipt.get("payload", {}) is Dictionary or not receipt.get("result", {}) is Dictionary:
			return false
	var gather_sequences: Dictionary = {}
	var max_gather_sequence := 0
	for job_id: Variant in world_data.gather_jobs:
		var job: Variant = world_data.gather_jobs[job_id]
		if not job is Dictionary or StringName(str(job_id)).is_empty():
			return false
		if StringName(str(job.get("job_id", ""))) != StringName(str(job_id)):
			return false
		for key in ["actor_id", "worker_id", "source_id", "bin_object_id", "request_id"]:
			if StringName(str(job.get(key, ""))).is_empty():
				return false
		if StringName(str(job.get("work_type", ""))) != GatherJobs.WORK_TYPE \
			or StringName(str(job.get("supply_item_id", ""))) != GatherJobs.SUPPLY_ITEM_ID:
			return false
		if StringName(str(job.get("phase", ""))) not in [
			GatherJobs.PHASE_PENDING, GatherJobs.PHASE_OUTBOUND, GatherJobs.PHASE_WORKING,
			GatherJobs.PHASE_DELIVERING, GatherJobs.PHASE_DELIVERED, GatherJobs.PHASE_CANCELLED,
		]:
			return false
		if int(job.get("batch_count", 0)) <= 0 or int(job.get("sequence", 0)) <= 0:
			return false
		if typeof(job.get("recovery_delivery", false)) != TYPE_BOOL:
			return false
		if int(job.get("phase_start_tick", -1)) < 0 \
			or int(job.get("phase_end_tick", -1)) < int(job.get("phase_start_tick", -1)):
			return false
		for key in ["from_position", "to_position", "home_position", "patch_position", "delivery_position"]:
			if not job.get(key, null) is Vector3:
				return false
		var worker_key := StringName(str(job.worker_id))
		if gather_sequences.has(worker_key) and gather_sequences[worker_key] == int(job.sequence):
			return false
		gather_sequences[worker_key] = int(job.sequence)
		max_gather_sequence = maxi(max_gather_sequence, int(job.sequence))
		var job_phase := StringName(str(job.phase))
		var gathered_count := int(job.get("gathered_count", 0))
		var delivered_count := int(job.get("delivered_count", 0))
		if gathered_count < 0 or delivered_count < 0 or gathered_count > int(job.batch_count) \
			or delivered_count > gathered_count:
			return false
		if job_phase in [GatherJobs.PHASE_DELIVERING, GatherJobs.PHASE_DELIVERED] \
			and gathered_count != int(job.batch_count):
			return false
		if StringName(str(job.phase)) == GatherJobs.PHASE_DELIVERED \
			and (not bool(job.get("delivery_applied", false)) or int(job.get("delivered_count", 0)) != int(job.batch_count)):
			return false
		if StringName(str(job.phase)) != GatherJobs.PHASE_DELIVERED \
			and (bool(job.get("delivery_applied", false)) or int(job.get("delivered_count", 0)) != 0):
			return false
	if StringName(str(bench.get("recovery_status", ""))) != LOOKOUT_RECOVERY_AVAILABLE:
		var recovery_job: Variant = world_data.gather_jobs.get(recovery_job_id, null)
		if not recovery_job is Dictionary or not bool(recovery_job.get("recovery_delivery", false)):
			return false
		if StringName(str(bench.get("recovery_status", ""))) == LOOKOUT_RECOVERY_RESERVED \
				and not GatherJobs.is_active(recovery_job):
			return false
		if StringName(str(bench.get("recovery_status", ""))) == LOOKOUT_RECOVERY_USED \
				and StringName(str(recovery_job.get("phase", ""))) != GatherJobs.PHASE_DELIVERED:
			return false
	for receipts_key in ["gather_order_receipts", "gather_cancel_receipts"]:
		for receipt_key: Variant in world_data[receipts_key]:
			var receipt: Variant = world_data[receipts_key][receipt_key]
			if StringName(str(receipt_key)).is_empty() or not receipt is Dictionary:
				return false
			if not receipt.get("payload", {}) is Dictionary or not receipt.get("result", {}) is Dictionary:
				return false
	for bin_id: Variant in world_data.bin_delivered_counts:
		if StringName(str(bin_id)).is_empty() or int(world_data.bin_delivered_counts[bin_id]) < 0:
			return false
	if int(world_data.get("next_gather_sequence", 0)) <= max_gather_sequence:
		return false
	for player_id: Variant in players_data:
		var player_record: Variant = players_data[player_id]
		if StringName(str(player_id)).is_empty() or not player_record is Dictionary:
			return false
		player_record.get_or_add("progression", {})
		if not player_record.get("progression", {}) is Dictionary:
			return false
		player_record.get_or_add("pickup_receipts", {})
		if not player_record.get("pickup_receipts", {}) is Dictionary:
			return false
		player_record.get_or_add("hotbar_receipts", {})
		if not player_record.get("hotbar_receipts", {}) is Dictionary:
			return false
		player_record.get_or_add(PLAYER_ITEM_GRANTS_KEY, {})
		if not player_record.get(PLAYER_ITEM_GRANTS_KEY, {}) is Dictionary:
			return false
		var bonus_seed_ids: Dictionary[StringName, bool] = {}
		for definition: ItemDefinition in ValleyTreeSeedsScript.BONUS_SEEDS:
			bonus_seed_ids[definition.id] = true
		for grant_id: Variant in player_record[PLAYER_ITEM_GRANTS_KEY]:
			var grant_value: Variant = player_record[PLAYER_ITEM_GRANTS_KEY][grant_id]
			if StringName(str(grant_id)).is_empty() or not grant_value is Array:
				return false
			var seen_granted_ids: Dictionary[StringName, bool] = {}
			for raw_item_id: Variant in grant_value:
				var granted_item_id := StringName(str(raw_item_id))
				if granted_item_id.is_empty() or seen_granted_ids.has(granted_item_id):
					return false
				if String(grant_id) == VALLEY_TREE_SEED_GRANT_ID \
						and not bonus_seed_ids.has(granted_item_id):
					return false
				seen_granted_ids[granted_item_id] = true
		for pickup_receipt_key: Variant in player_record.pickup_receipts:
			var pickup_receipt: Variant = player_record.pickup_receipts[pickup_receipt_key]
			if StringName(str(pickup_receipt_key)).is_empty() or not pickup_receipt is Dictionary \
				or not pickup_receipt.get("payload", {}) is Dictionary \
				or not pickup_receipt.get("result", {}) is Dictionary:
				return false
		for receipt_key: Variant in player_record.pickup_receipts:
			var pickup_receipt: Variant = player_record.pickup_receipts[receipt_key]
			if StringName(str(receipt_key)).is_empty() or not pickup_receipt is Dictionary \
				or not pickup_receipt.get("payload", {}) is Dictionary \
				or not pickup_receipt.get("result", {}) is Dictionary:
				return false
		for receipt_key: Variant in player_record.hotbar_receipts:
			var hotbar_receipt: Variant = player_record.hotbar_receipts[receipt_key]
			if StringName(str(receipt_key)).is_empty() or not hotbar_receipt is Dictionary \
				or not hotbar_receipt.get("payload", {}) is Dictionary \
				or not hotbar_receipt.get("result", {}) is Dictionary \
				or not bool(hotbar_receipt.result.get("ok", false)):
				return false
		for skill_id: Variant in player_record.progression:
			var skill_progress: Variant = player_record.progression[skill_id]
			if StringName(str(skill_id)).is_empty() or not skill_progress is Dictionary:
				return false
		if not _is_valid_progression_record(player_record.progression):
			return false
		var inventory_data: Variant = player_record.get("inventory", {})
		if not inventory_data is Dictionary or not inventory_data.get("quantities", {}) is Dictionary:
			return false
		if int(inventory_data.get("version", PlayerInventory.SNAPSHOT_VERSION)) != PlayerInventory.SNAPSHOT_VERSION:
			return false
		if int(inventory_data.get("revision", -1)) < 0:
			return false
		for item_id: Variant in inventory_data.quantities:
			if StringName(str(item_id)).is_empty() or int(inventory_data.quantities[item_id]) <= 0:
				return false
		if player_record.has("hotbar"):
			var hotbar_data: Variant = player_record.hotbar
			if not PlayerHotbar.is_valid_snapshot_shape(hotbar_data, true):
				return false
	return true


func _register_item_placeables() -> void:
	for item_definition in ITEM_DEFINITIONS:
		var placeable := item_definition.get_placeable_definition()
		if placeable != null:
			register_placeable_definition(placeable)


func _apply_progression_to_record(
	actor_id: StringName,
	player_record: Dictionary,
	activity_id: StringName,
	completion_id: StringName
) -> Dictionary:
	var progression: Dictionary = player_record.get("progression", {}).duplicate(true)
	var current_progress: Dictionary = progression.get(ColonyCraftTrack.skill_id, {}).duplicate(true)
	var completion := ColonyCraftTrack.apply_completion(current_progress, activity_id, completion_id)
	if not bool(completion.get("applied", false)):
		return completion
	progression[ColonyCraftTrack.skill_id] = completion.progress
	player_record["progression"] = progression
	var award: Dictionary = completion.award.duplicate(true)
	award["activity_id"] = activity_id
	award["completion_id"] = completion_id
	award["snapshot"] = _progression_snapshot_for_record(actor_id, player_record)
	completion["award"] = award
	return completion


func _progression_snapshot_for_record(actor_id: StringName, player_record: Dictionary) -> Dictionary:
	var progression: Dictionary = player_record.get("progression", {})
	var progress: Dictionary = progression.get(ColonyCraftTrack.skill_id, {})
	var skill_snapshot := ColonyCraftTrack.display_snapshot(progress)
	skill_snapshot["skill_id"] = ColonyCraftTrack.skill_id
	skill_snapshot["data_version"] = ColonyCraftTrack.data_version
	skill_snapshot["player_id"] = actor_id
	var unlocked_ids: Array[StringName] = []
	var raw_unlocked: Variant = progress.get(ColonySkillTrackDefinition.UNLOCKS_KEY, [])
	if raw_unlocked is Array or raw_unlocked is PackedStringArray:
		for raw_unlock: Variant in raw_unlocked:
			var unlock_id := StringName(str(raw_unlock))
			if not unlock_id.is_empty() and not unlocked_ids.has(unlock_id):
				unlocked_ids.append(unlock_id)
	skill_snapshot["unlocked_ids"] = unlocked_ids
	return skill_snapshot


func _is_valid_progression_record(progression: Dictionary) -> bool:
	for skill_id: Variant in progression:
		var progress: Variant = progression[skill_id]
		if StringName(str(skill_id)).is_empty() or not progress is Dictionary:
			return false
		if int(progress.get("data_version", 0)) < 0 or int(progress.get("xp", 0)) < 0 \
			or int(progress.get("level", 1)) < 1:
			return false
		var raw_ids: Variant = progress.get(ColonySkillTrackDefinition.COMPLETION_IDS_KEY, [])
		var raw_results: Variant = progress.get(ColonySkillTrackDefinition.COMPLETION_RESULTS_KEY, {})
		var raw_unlocks: Variant = progress.get(ColonySkillTrackDefinition.UNLOCKS_KEY, [])
		if not (raw_ids is Array or raw_ids is PackedStringArray) \
			or not raw_results is Dictionary \
			or not (raw_unlocks is Array or raw_unlocks is PackedStringArray):
			return false
		var unique_ids: Dictionary = {}
		for raw_id: Variant in raw_ids:
			var completion_id := StringName(str(raw_id))
			if completion_id.is_empty() or unique_ids.has(completion_id):
				return false
			unique_ids[completion_id] = true
			if raw_results.has(completion_id) and not raw_results[completion_id] is Dictionary:
				return false
		for unlock_id: Variant in raw_unlocks:
			if StringName(str(unlock_id)).is_empty():
				return false
	return true


func _material_costs(definition: Resource, selected_item_id: StringName) -> Dictionary:
	var raw_costs: Variant = definition.get("material_costs")
	if raw_costs is Dictionary and not raw_costs.is_empty():
		return raw_costs.duplicate(true)
	return {selected_item_id: 1}


func _empty_hotbar_snapshot() -> Dictionary:
	return {"version": PlayerHotbar.SNAPSHOT_VERSION,
		"slots": PlayerHotbar.empty_slots(), "selected_slot": 0}


func _replica_item_definition(item_id: StringName, inventory: PlayerInventory) -> ItemDefinition:
	if inventory != null:
		var registered := inventory.get_definition(item_id)
		if registered != null:
			return registered
	for definition in ITEM_DEFINITIONS:
		if definition.id == item_id:
			return definition
	return null


func _new_lookout_traveller_record() -> Dictionary:
	return {
		"version": 1,
		"stage": LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED,
		"discovery_receipts": {},
	}


func _new_lookout_bench_record() -> Dictionary:
	return {
		"version": 1,
		"first_withdrawal_recorded": false,
		"withdrawal_receipts": {},
		"build_receipts": {},
		"record": {},
		"recovery_status": LOOKOUT_RECOVERY_AVAILABLE,
		"recovery_job_id": &"",
	}


func _is_valid_lookout_traveller_stage(stage: Variant) -> bool:
	if typeof(stage) not in [TYPE_STRING, TYPE_STRING_NAME]:
		return false
	return StringName(str(stage)) in [
		LOOKOUT_TRAVELLER_STAGE_UNDISCOVERED,
		LOOKOUT_TRAVELLER_STAGE_DISCOVERED,
		LOOKOUT_TRAVELLER_STAGE_RESTING,
	]


func _is_valid_lookout_recovery_status(status: Variant) -> bool:
	if typeof(status) not in [TYPE_STRING, TYPE_STRING_NAME]:
		return false
	return StringName(str(status)) in [
		LOOKOUT_RECOVERY_AVAILABLE,
		LOOKOUT_RECOVERY_RESERVED,
		LOOKOUT_RECOVERY_USED,
	]


func _receipt_key(actor_id: StringName, request_id: StringName) -> StringName:
	return StringName("%s/%s" % [actor_id, request_id])


func _object_id(actor_id: StringName, request_id: StringName) -> StringName:
	return StringName("object:%s:%s" % [actor_id, request_id])


func _is_object_reclaimed(object_id: StringName) -> bool:
	return (_snapshot.world.reclaimed_object_ids as Array).has(object_id)


func _has_object_id(object_id: StringName) -> bool:
	for record: Dictionary in _snapshot.world.placements:
		if StringName(str(record.get("object_id", ""))) == object_id:
			return true
	return false


func _rejection(reason: StringName) -> Dictionary:
	return {"ok": false, "reason": reason, "reason_text": _friendly_reason(reason), "replayed": false}


func _rejection_with_position(reason: StringName, position: Vector3, reason_text: String = "") -> Dictionary:
	var result := _rejection(reason)
	result["position"] = position
	if not reason_text.is_empty():
		result["reason_text"] = reason_text
	return result


func _preview_rejection(reason: StringName, position: Vector3, reason_text: String = "") -> Dictionary:
	return {
		"ok": false,
		"reason": reason,
		"reason_text": reason_text if not reason_text.is_empty() else _friendly_reason(reason),
		"position": position,
	}


func _friendly_reason(reason: StringName) -> String:
	match reason:
		&"insufficient_materials":
			return "Gather the required materials first."
		&"selected_item_not_a_cost":
			return "Select a material required by this plant."
		&"item_not_placeable":
			return "This item cannot be planted."
		&"outside_clearing":
			return "Plant within the clearing."
		&"path_clearance":
			return "Leave room clear around the path."
		&"too_steep":
			return "Choose flatter ground."
		&"water":
			return "Plant on dry ground."
		&"occupied":
			return "This spot is already in use."
		&"invalid_ground":
			return "Choose suitable ground."
		&"worker_unavailable":
			return "Fern is not available right now."
		&"worker_busy":
			return "Fern is already carrying out an order."
		&"patch_depleted":
			return "The branch patch needs time to recover."
		&"actor_out_of_range":
			return "Move closer to Fern to give this order."
		&"supply_bin_unavailable":
			return "Build a supply bin before giving this order."
		&"supply_bin_empty":
			return "Fern has not delivered any wood to this bin yet."
		&"supply_bin_out_of_reach":
			return "Move closer to the Supply Bin."
		&"supply_bin_stock_available":
			return "Use the Branch Wood already stored in a Supply Bin."
		&"lookout_traveller_not_ready":
			return "Check on the tired traveller first."
		&"fern_wood_withdrawal_required":
			return "Collect one Branch Wood from Fern's bin first."
		&"lookout_bench_chunk_unavailable":
			return "The Lookout oak is not loaded right now."
		&"lookout_bench_out_of_reach":
			return "Move closer to the oak bench."
		&"recovery_delivery_used":
			return "Fern has already made her one recovery delivery."
		&"recovery_delivery_reserved":
			return "Fern is already bringing the recovery wood."
		&"branch_wood_already_available":
			return "You already have Branch Wood to use."
		&"required_unlock_missing":
			return "Reach Colony Craft level 2 first."
		&"supply_bin_empty":
			return "Fern has not delivered any wood to this bin yet."
		&"supply_bin_out_of_reach":
			return "Move closer to the Supply Bin."
		&"supply_bin_stock_available":
			return "Use the Branch Wood already stored in a Supply Bin."
		&"lookout_traveller_not_ready":
			return "Check on the tired traveller first."
		&"fern_wood_withdrawal_required":
			return "Collect one Branch Wood from Fern's bin first."
		&"lookout_bench_chunk_unavailable":
			return "The Lookout oak is not loaded right now."
		&"lookout_bench_out_of_reach":
			return "Move closer to the oak bench."
		&"recovery_delivery_used":
			return "Fern has already made her one recovery delivery."
		&"recovery_delivery_reserved":
			return "Fern is already bringing the recovery wood."
		&"branch_wood_already_available":
			return "You already have Branch Wood to use."
		&"required_unlock_missing":
			return "Reach Colony Craft level 2 first."
		&"job_not_cancellable":
			return "This order has already reached its delivery stage."
		&"job_not_found":
			return "That gather order is no longer available."
		&"job_not_owned":
			return "That order belongs to another player."
		&"save_failed":
			return "The order could not be saved. Please try again."
		&"request_id_reused":
			return "This order request was already used for different details."
		&"transaction_in_progress":
			return "Another world change is being saved. Try again shortly."
		&"pickup_source_unavailable":
			return "This gathering source is no longer available."
		&"pickup_source_mismatch":
			return "This gathering source changed. Refresh the area and try again."
		&"pickup_source_empty":
			return "This source has already been gathered."
		&"pickup_out_of_reach":
			return "Move closer and make sure the source is visible."
		&"inventory_full":
			return "Make room in your inventory before gathering."
		_:
			return String(reason).replace("_", " ").capitalize()
