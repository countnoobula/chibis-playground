extends Node3D

## World source that a player can gather when it is visible and within reach.
## The ID/count identify accepted inventory work; source_id identifies this world source.
signal picked_up(picker: PhysicsBody3D, item_id: StringName, accepted_count: int, source_id: StringName)

const GROUP := &"parkour_pickups"
const BLOCKING_MASK := 1 | 4 # World and Climbable

@export var reach: float = 1.2
@export var item_definition: ItemDefinition
@export_range(1, 999, 1) var quantity: int = 1
## Authored per placed instance. Keep blank on reusable scene assets so duplicate
## placements cannot accidentally share one world source identity.
@export var source_id: StringName

var _taken := false
var _world_take: Callable

var remaining_count: int:
	get:
		return quantity


func _enter_tree() -> void:
	add_to_group(GROUP)


func is_reachable(picker: PhysicsBody3D, origin: Vector3) -> bool:
	if _taken or not is_visible_in_tree() or origin.distance_squared_to(global_position) > reach * reach:
		return false
	if origin.is_equal_approx(global_position):
		return true
	var ray := PhysicsRayQueryParameters3D.create(origin, global_position, BLOCKING_MASK, [picker.get_rid()])
	ray.hit_from_inside = true
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func take(picker: PhysicsBody3D, origin: Vector3) -> void:
	if _taken or item_definition == null or quantity <= 0:
		return
	if _world_take.is_valid():
		var accepted := int(_world_take.call(picker, source_id))
		if accepted > 0:
			picked_up.emit(picker, item_definition.id, accepted, source_id)
		return
	if not picker.has_method("accept_pickup") or not is_reachable(picker, origin):
		return
	_taken = true
	var accepted_count := int(picker.call("accept_pickup", item_definition, quantity))
	if accepted_count <= 0:
		_taken = false
		return
	accepted_count = mini(accepted_count, quantity)
	quantity -= accepted_count
	if quantity <= 0:
		_taken = true
		hide()
		queue_free()
	else:
		_taken = false
	picked_up.emit(picker, item_definition.id, accepted_count, source_id)


func bind_world_take(command: Callable) -> void:
	_world_take = command


func apply_world_remaining_count(count: int) -> void:
	restore_remaining_count(count)
	if remaining_count == 0:
		queue_free()


func restore_remaining_count(count: int) -> void:
	## Rebuild the source view from the current authoritative count.
	quantity = maxi(count, 0)
	_taken = quantity == 0
	visible = quantity > 0
