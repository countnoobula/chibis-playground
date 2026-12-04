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
## Optional continuous growth bake. Its normalized blend shapes use the
## `growth_pose_parameters` ArrayMesh metadata to identify each saved age pose.
@export var growth_mesh: ArrayMesh
## Optional visual-only scene emitted on a live maturity crossing.
@export var maturity_sparkle_scene: PackedScene
@export_range(1, 86400, 1) var young_after_ticks := 45
@export_range(2, 86400, 1) var mature_after_ticks := 120


func mesh_at_tick(planted_tick: int, current_tick: int) -> ArrayMesh:
	var age := current_tick - planted_tick
	if mature_mesh != null and age >= mature_after_ticks:
		return mature_mesh
	if young_mesh != null and age >= young_after_ticks:
		return young_mesh
	return sapling_mesh


## Map active world age to the continuous phase shared by growth meshes and
## collision. Phase 0 is the sapling, 1 is young, and 2 is mature.
func growth_phase_at_age(age_ticks: float) -> float:
	if age_ticks <= 0.0:
		return 0.0
	if age_ticks < young_after_ticks:
		return age_ticks / float(young_after_ticks)
	if age_ticks < mature_after_ticks:
		var mature_duration := maxi(1, mature_after_ticks - young_after_ticks)
		return 1.0 + (age_ticks - float(young_after_ticks)) / float(mature_duration)
	return 2.0
