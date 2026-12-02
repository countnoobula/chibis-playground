class_name ColonyWorld
extends Node

## Scene-scoped solo authority for the loaded world's clock, player material records,
## placement records and request receipts. Its save boundary contains plain data only.

signal placement_committed(record: Dictionary)
signal clock_advanced(tick: int)
signal source_remaining_changed(source_id: StringName, remaining_count: int)

const ColonySaveStore := preload("res://features/colony/colony_save_store.gd")
const ITEM_DEFINITIONS: Array[ItemDefinition] = [
	preload("res://features/items/inventory/strawberry.tres"),
	preload("res://features/items/inventory/river_pebble.tres"),
	preload("res://features/items/inventory/birch_seed.tres"),
]
const SAVE_SCHEMA_VERSION := 1
const CLOCK_TICKS_PER_SECOND := 1.0
const SEED_ITEM_ID := &"seed.birch"
const STARTER_SEED_COUNT := 3

var placement_validator: Callable
var world_clock_tick: int = 0
var _save_store: ColonySaveStore
var _snapshot: Dictionary = {}
var _actors: Dictionary[StringName, Dictionary] = {}
var _placeable_definitions: Dictionary[StringName, ColonyPlaceableDefinition] = {}
var _clock_accumulator: float = 0.0
var _configured: bool = false
var _committing: bool = false
var _dirty: bool = false
var _last_periodic_save_tick: int = 0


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


func register_actor(
	actor_id: StringName,
	inventory: PlayerInventory,
	actor_body: Node3D,
	hotbar: PlayerHotbar = null
) -> bool:
	if not _configured or actor_id.is_empty() or inventory == null or actor_body == null:
		return false
	if _actors.has(actor_id):
		var current: Dictionary = _actors[actor_id]
		return current.inventory == inventory and current.actor_body == actor_body
	for definition in ITEM_DEFINITIONS:
		inventory.register_definition(definition)
	var players: Dictionary = _snapshot.players.duplicate(true)
	var player_record: Dictionary
	if players.has(actor_id):
		player_record = players[actor_id].duplicate(true)
		if not _restore_actor_record(inventory, hotbar, player_record):
			return false
	else:
		if not inventory.get_item_ids().is_empty():
			return false
		var inventory_data := inventory.snapshot()
		var quantities: Dictionary = inventory_data.get("quantities", {}).duplicate(true)
		quantities[SEED_ITEM_ID] = STARTER_SEED_COUNT
		inventory_data["quantities"] = quantities
		player_record = {"inventory": inventory_data, "hotbar": _empty_hotbar_snapshot()}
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


func request_placement(
	actor_id: StringName,
	request_id: StringName,
	item_id: StringName,
	target: Vector3,
	expected_inventory_revision: int
) -> Dictionary:
	if not _configured:
		return _rejection(&"world_unavailable")
	if _committing:
		return _rejection(&"transaction_in_progress")
	if actor_id.is_empty() or not _actors.has(actor_id):
		return _rejection(&"actor_unregistered")
	if request_id.is_empty() or item_id.is_empty():
		return _rejection(&"request_identity_missing")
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
			var replay: Dictionary = prior.get("result", {}).duplicate(true)
			replay["replayed"] = true
			return replay
		return _rejection(&"request_id_reused")

	var actor_data: Dictionary = _actors[actor_id]
	var inventory := actor_data.inventory as PlayerInventory
	if inventory.revision != expected_inventory_revision:
		return _rejection(&"stale_inventory_revision")
	var evaluation := _evaluate_placement(actor_id, item_id, target)
	if not bool(evaluation.get("ok", false)):
		return _rejection_with_position(
			StringName(str(evaluation.get("reason", "placement_rejected"))),
			Vector3(evaluation.get("position", target)),
			String(evaluation.get("reason_text", ""))
		)
	var placeable_definition := evaluation.definition as ColonyPlaceableDefinition
	var definition_id := placeable_definition.definition_id
	var definition_version := placeable_definition.version
	var object_id := _object_id(actor_id, request_id)
	if _is_object_reclaimed(object_id) or _has_object_id(object_id):
		return _rejection(&"object_id_reclaimed")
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
	var result := {"ok": true, "record": record.duplicate(true), "replayed": false}
	var staged := _snapshot.duplicate(true)
	var staged_world: Dictionary = staged.world
	var staged_placements: Array = staged_world.placements.duplicate(true)
	staged_placements.append(record)
	staged_world["placements"] = staged_placements
	var staged_receipts: Dictionary = staged_world.placement_receipts.duplicate(true)
	staged_receipts[key] = {"payload": payload, "result": result}
	staged_world["placement_receipts"] = staged_receipts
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
	staged_players[actor_id] = player_record
	staged["players"] = staged_players
	var previous_snapshot := _snapshot
	var save_error := _write_snapshot(staged)
	if save_error != OK:
		return _rejection(&"save_failed")
	_snapshot = staged
	_committing = true
	if not _install_inventory_snapshot(inventory, staged_inventory):
		_snapshot = previous_snapshot
		var rollback_error := _write_snapshot(previous_snapshot)
		_committing = false
		if rollback_error != OK:
			push_error("Colony placement restore failed and save rollback also failed: %s" % rollback_error)
		return _rejection(&"inventory_commit_failed")
	inventory.changed.emit()
	_committing = false
	_dirty = false
	placement_committed.emit(record.duplicate(true))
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
	if item_definition == null or item_definition.placeable_definition == null:
		return {"ok": false, "reason": &"item_not_placeable", "position": target}
	var placeable_definition := item_definition.placeable_definition as ColonyPlaceableDefinition
	if placeable_definition == null or placeable_definition.definition_id.is_empty() or placeable_definition.version <= 0:
		return {"ok": false, "reason": &"definition_invalid", "position": target}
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
	if not _configured or tick_count <= 0:
		return ERR_INVALID_PARAMETER
	world_clock_tick += tick_count
	_snapshot.world["world_clock_tick"] = world_clock_tick
	_dirty = true
	clock_advanced.emit(world_clock_tick)
	return save_now()


func save_now() -> Error:
	if not _configured:
		return ERR_UNCONFIGURED
	if not _dirty:
		return OK
	_sync_registered_actor_records(_snapshot)
	var save_error := _write_snapshot(_snapshot)
	if save_error == OK:
		_dirty = false
		_last_periodic_save_tick = world_clock_tick
		_last_periodic_save_tick = world_clock_tick
	return save_error


func placements_for_cell(cell: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _configured:
		return result
	for record: Dictionary in _snapshot.world.placements:
		if record.get("cell", Vector2i.ZERO) == cell:
			result.append(record.duplicate(true))
	return result


func record_source_remaining(actor_id: StringName, source_id: StringName, remaining_count: int) -> Error:
	if not _configured or source_id.is_empty() or remaining_count < 0:
		return ERR_INVALID_PARAMETER
	var actor_data: Dictionary = _actors.get(actor_id, {})
	var inventory := actor_data.get("inventory") as PlayerInventory
	if inventory == null:
		return ERR_DOES_NOT_EXIST
	var staged := _snapshot.duplicate(true)
	var world_data: Dictionary = staged.world
	var source_counts: Dictionary = world_data.source_remaining_counts.duplicate(true)
	source_counts[source_id] = remaining_count
	world_data["source_remaining_counts"] = source_counts
	# Sync every loaded actor once so a failed write retains a coherent shared/private snapshot.
	_sync_registered_actor_records(staged)
	var save_error := _write_snapshot(staged)
	if save_error != OK:
		# Keep the accepted pickup's source remainder and inventory snapshot paired
		# in memory; periodic or close-time retry must write both together.
		_snapshot = staged
		_dirty = true
		return save_error
	_snapshot = staged
	_dirty = false
	source_remaining_changed.emit(source_id, remaining_count)
	return OK


func source_remaining_count(source_id: StringName, default_count: int = -1) -> int:
	if not _configured:
		return default_count
	return int(_snapshot.world.source_remaining_counts.get(source_id, default_count))


func snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


func _process(delta: float) -> void:
	if not _configured:
		return
	_clock_accumulator += delta
	while _clock_accumulator >= 1.0 / CLOCK_TICKS_PER_SECOND:
		_clock_accumulator -= 1.0 / CLOCK_TICKS_PER_SECOND
		world_clock_tick += 1
		_snapshot.world["world_clock_tick"] = world_clock_tick
		_dirty = true
		clock_advanced.emit(world_clock_tick)
	if _dirty and world_clock_tick - _last_periodic_save_tick >= 15:
		_last_periodic_save_tick = world_clock_tick
		save_now()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _configured:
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


func _install_inventory_snapshot(inventory: PlayerInventory, data: Dictionary) -> bool:
	return inventory.restore_snapshot(data, ITEM_DEFINITIONS, false)


func _sync_registered_actor_records(target_snapshot: Dictionary) -> void:
	var players: Dictionary = target_snapshot.players.duplicate(true)
	for actor_id: StringName in _actors:
		var actor_data: Dictionary = _actors[actor_id]
		var inventory := actor_data.inventory as PlayerInventory
		if inventory == null:
			continue
		var player_record: Dictionary = players.get(actor_id, {"inventory": {}, "hotbar": _empty_hotbar_snapshot()}).duplicate(true)
		player_record["inventory"] = inventory.snapshot()
		var hotbar := actor_data.hotbar as PlayerHotbar
		if hotbar != null:
			player_record["hotbar"] = hotbar.snapshot()
		players[actor_id] = player_record
	target_snapshot["players"] = players


func _on_actor_inventory_changed(actor_id: StringName) -> void:
	if _committing or not _configured or not _actors.has(actor_id):
		return
	_dirty = true


func _on_actor_hotbar_changed(actor_id: StringName) -> void:
	_on_actor_inventory_changed(actor_id)


func _write_snapshot(snapshot_data: Dictionary) -> Error:
	if _save_store == null:
		return ERR_UNCONFIGURED
	return _save_store.write(snapshot_data)


func _new_snapshot() -> Dictionary:
	return {
		"schema_version": SAVE_SCHEMA_VERSION,
		"world": {
			"world_clock_tick": 0,
			"placements": [],
			"placement_receipts": {},
			"reclaimed_object_ids": [],
			"source_remaining_counts": {},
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
	if not world_data.get("source_remaining_counts", {}) is Dictionary:
		return false
	if int(world_data.get("world_clock_tick", -1)) < 0:
		return false
	for source_id: Variant in world_data.source_remaining_counts:
		if StringName(str(source_id)).is_empty() or int(world_data.source_remaining_counts[source_id]) < 0:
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
	for player_id: Variant in players_data:
		var player_record: Variant = players_data[player_id]
		if StringName(str(player_id)).is_empty() or not player_record is Dictionary:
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
			if not hotbar_data is Dictionary or int(hotbar_data.get("version", 0)) != PlayerHotbar.SNAPSHOT_VERSION:
				return false
			if not hotbar_data.get("slots", null) is Array or hotbar_data.slots.size() != PlayerHotbar.SLOT_COUNT:
				return false
			var selected_slot: Variant = hotbar_data.get("selected_slot", null)
			if typeof(selected_slot) != TYPE_INT or int(selected_slot) < 0 or int(selected_slot) >= PlayerHotbar.SLOT_COUNT:
				return false
			for raw_slot: Variant in hotbar_data.slots:
				if typeof(raw_slot) not in [TYPE_STRING, TYPE_STRING_NAME]:
					return false
	return true


func _register_item_placeables() -> void:
	for item_definition in ITEM_DEFINITIONS:
		var placeable := item_definition.placeable_definition as ColonyPlaceableDefinition
		if placeable != null:
			register_placeable_definition(placeable)


func _material_costs(definition: Resource, selected_item_id: StringName) -> Dictionary:
	var raw_costs: Variant = definition.get("material_costs")
	if raw_costs is Dictionary and not raw_costs.is_empty():
		return raw_costs.duplicate(true)
	return {selected_item_id: 1}


func _empty_hotbar_snapshot() -> Dictionary:
	return {"version": 1, "slots": [&"", &"", &""], "selected_slot": 0}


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
			return "Gather the required materials before planting."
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
		_:
			return String(reason).replace("_", " ").capitalize()
