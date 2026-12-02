class_name ColonyPlaceableDefinition
extends Resource

## Designer-authored scene and constraints for an item Chibi can place.

@export var definition_id: StringName
@export var display_name := ""
@export var version := 1
@export var feature_scene: PackedScene
@export_range(0.15, 8.0, 0.05) var footprint_radius_m := 0.6
@export_range(0.0, 45.0, 0.5) var max_slope_degrees := 18.0
@export var material_costs: Dictionary[StringName, int] = {}
@export var required_unlock: StringName
@export var activity_id: StringName
@export var seed := 0

@export_group("Growth")
@export var sapling_mesh: ArrayMesh
@export var young_mesh: ArrayMesh
@export var mature_mesh: ArrayMesh
@export_range(1, 86400, 1) var young_after_ticks := 45
@export_range(2, 86400, 1) var mature_after_ticks := 120


func mesh_at_tick(planted_tick: int, current_tick: int) -> ArrayMesh:
	var age := current_tick - planted_tick
	if mature_mesh != null and age >= mature_after_ticks:
		return mature_mesh
	if young_mesh != null and age >= young_after_ticks:
		return young_mesh
	return sapling_mesh
