class_name ColonyPlacementView
extends Node3D

## A streamed view of an already accepted world placement.

var definition: ColonyPlaceableDefinition
var object_id: StringName
var planted_tick: int
var _tree: ProceduralTree3D


func populate(placement: Dictionary, placeable: ColonyPlaceableDefinition, world_tick: int) -> bool:
	if placeable == null or placeable.feature_scene == null:
		return false
	var feature := placeable.feature_scene.instantiate() as Node3D
	if feature == null:
		return false
	definition = placeable
	object_id = StringName(placement.object_id)
	planted_tick = int(placement.planted_tick)
	_tree = feature as ProceduralTree3D
	refresh_age(world_tick)
	add_child(feature)
	return true


func refresh_age(world_tick: int) -> void:
	if _tree == null:
		return
	var mesh := definition.mesh_at_tick(planted_tick, world_tick)
	if mesh != null and _tree.baked_mesh != mesh:
		_tree.baked_mesh = mesh
