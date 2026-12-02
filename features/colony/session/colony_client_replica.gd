class_name ColonyClientReplica
extends RefCounted

## Applies accepted host state to the scene's read-only ColonyWorld mirror.

signal state_applied(state: Dictionary, changed_cells: Array[Vector2i])

var world: ColonyWorld
var actor_id: StringName = &""
var _last_state: Dictionary = {}
var _configured := false


func configure(
		colony_world: ColonyWorld, guest_actor_id: StringName,
		inventory: PlayerInventory, actor_body: Node3D, hotbar: PlayerHotbar,
		validator: Callable = Callable()) -> bool:
	if _configured or colony_world == null or guest_actor_id.is_empty():
		return false
	if not colony_world.configure_readonly_replica(
			guest_actor_id, inventory, actor_body, hotbar, validator):
		return false
	world = colony_world
	actor_id = guest_actor_id
	_configured = true
	return true


## `state` must be ColonyClientState.snapshot() after that cache accepted the
## packet. Patches are already merged there, so the world mirror always gets a
## complete view and never accepts an unsequenced network delta.
func apply_state(state: Dictionary) -> bool:
	if not _configured or not is_instance_valid(world) or state.is_empty():
		return false
	if not world.apply_readonly_replica_state(state):
		return false
	var previous_cells: Dictionary = _last_state.get("cells", {})
	var next_cells: Dictionary = state.get("cells", {})
	var changed_by_cell: Dictionary[Vector2i, bool] = {}
	for raw_cell: Variant in previous_cells:
		if not next_cells.has(raw_cell) or previous_cells[raw_cell] != next_cells[raw_cell]:
			if raw_cell is Vector2i:
				changed_by_cell[raw_cell] = true
	for raw_cell: Variant in next_cells:
		if not previous_cells.has(raw_cell) or previous_cells[raw_cell] != next_cells[raw_cell]:
			if raw_cell is Vector2i:
				changed_by_cell[raw_cell] = true
	var changed_cells: Array[Vector2i] = []
	for cell: Vector2i in changed_by_cell:
		changed_cells.append(cell)
	_last_state = state.duplicate(true)
	state_applied.emit(_last_state.duplicate(true), changed_cells)
	return true


func snapshot() -> Dictionary:
	return _last_state.duplicate(true)
