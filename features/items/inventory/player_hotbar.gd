class_name PlayerHotbar
extends RefCounted

## Three ID-only shortcuts into a player's inventory. Slots never contain item counts.

const SLOT_COUNT := 3
const SNAPSHOT_VERSION := 1

signal changed
signal selection_changed(slot: int, item_id: StringName)
## Presentation changes use `changed`; this signal is reserved for an explicit
## player assignment or clear so inventory reconciliation cannot become a LAN intent.
signal shortcut_user_changed(operation: StringName, slot: int, item_id: StringName)

var slots: Array[StringName] = [&"", &"", &""]
var selected_slot: int = 0
var _inventory: PlayerInventory

var selected_item_id: StringName:
	get:
		return slots[selected_slot] if selected_slot >= 0 and selected_slot < slots.size() else &""


func bind_inventory(inventory: PlayerInventory) -> void:
	if _inventory == inventory:
		return
	if _inventory != null and _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.disconnect(_on_inventory_changed)
	_inventory = inventory
	if _inventory != null:
		_inventory.changed.connect(_on_inventory_changed)
	_reconcile()


func assign(slot: int, item_id: StringName, inventory: PlayerInventory = null) -> bool:
	if inventory != null and inventory != _inventory:
		bind_inventory(inventory)
	if slot < 0 or slot >= SLOT_COUNT or _inventory == null:
		return false
	if item_id.is_empty() or _inventory.get_quantity(item_id) <= 0 or _inventory.get_definition(item_id) == null:
		return false
	if slots[slot] == item_id:
		return true
	slots[slot] = item_id
	changed.emit()
	shortcut_user_changed.emit(&"assign", slot, item_id)
	if slot == selected_slot:
		selection_changed.emit(selected_slot, selected_item_id)
	return true


func clear(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	if slots[slot].is_empty():
		return true
	slots[slot] = &""
	changed.emit()
	shortcut_user_changed.emit(&"clear", slot, &"")
	if slot == selected_slot:
		selection_changed.emit(selected_slot, &"")
	return true


func select(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT:
		return false
	if selected_slot == slot:
		return true
	selected_slot = slot
	selection_changed.emit(selected_slot, selected_item_id)
	return true


func cycle(delta: int) -> void:
	if delta == 0:
		return
	select(posmod(selected_slot + delta, SLOT_COUNT))


func snapshot() -> Dictionary:
	return {
		"version": SNAPSHOT_VERSION,
		"slots": slots.duplicate(),
		"selected_slot": selected_slot,
	}


## Returns an ID-only shortcut snapshot reconciled against a staged inventory
## snapshot, without mutating live state or emitting presentation/network signals.
func snapshot_for_inventory(inventory_snapshot: Dictionary) -> Dictionary:
	var result := snapshot()
	var quantities: Variant = inventory_snapshot.get("quantities", {})
	if not quantities is Dictionary:
		return result
	var normalized_slots: Array = result.slots.duplicate()
	for slot in SLOT_COUNT:
		var item_id := StringName(str(normalized_slots[slot]))
		if not item_id.is_empty() and int(quantities.get(item_id, 0)) <= 0:
			normalized_slots[slot] = &""
	result["slots"] = normalized_slots
	return result


func restore_snapshot(data: Dictionary, inventory: PlayerInventory, emit_changed: bool = true) -> bool:
	if int(data.get("version", SNAPSHOT_VERSION)) != SNAPSHOT_VERSION or inventory == null:
		return false
	var raw_slots: Variant = data.get("slots", [])
	var raw_selected: Variant = data.get("selected_slot", 0)
	if not raw_slots is Array or raw_slots.size() != SLOT_COUNT or typeof(raw_selected) != TYPE_INT:
		return false
	var restored: Array[StringName] = [&"", &"", &""]
	for slot in SLOT_COUNT:
		var raw_id: Variant = raw_slots[slot]
		if typeof(raw_id) not in [TYPE_STRING, TYPE_STRING_NAME]:
			return false
		restored[slot] = StringName(str(raw_id))
		if not restored[slot].is_empty():
			if inventory.get_definition(restored[slot]) == null:
				return false
			if inventory.get_quantity(restored[slot]) <= 0:
				restored[slot] = &""
	var new_selected := int(raw_selected)
	if new_selected < 0 or new_selected >= SLOT_COUNT:
		return false
	var previous_selected_item := selected_item_id
	bind_inventory(inventory)
	slots = restored
	selected_slot = new_selected
	if emit_changed:
		changed.emit()
		if previous_selected_item != selected_item_id or not slots[new_selected].is_empty():
			selection_changed.emit(selected_slot, selected_item_id)
	return true


func _on_inventory_changed() -> void:
	_reconcile()


func _reconcile() -> void:
	var previous_selected_item := selected_item_id
	var slots_changed := false
	for slot in SLOT_COUNT:
		if not slots[slot].is_empty() and (
				_inventory == null
				or _inventory.get_definition(slots[slot]) == null
				or _inventory.get_quantity(slots[slot]) <= 0
		):
			slots[slot] = &""
			slots_changed = true
	if slots_changed:
		changed.emit()
	if previous_selected_item != selected_item_id:
		selection_changed.emit(selected_slot, selected_item_id)
