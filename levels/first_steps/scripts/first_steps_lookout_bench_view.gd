class_name FirstStepsLookoutBenchView
extends Node3D

## Level-local gate for the already-authored Trail Bench at the Lookout site.

var _collider: StaticBody3D


func _ready() -> void:
	_collider = get_node_or_null("StaticBody3D") as StaticBody3D
	set_built(false)


func set_built(built: bool) -> void:
	visible = built
	if _collider == null:
		_collider = get_node_or_null("StaticBody3D") as StaticBody3D
	if _collider == null:
		return
	_collider.collision_layer = 1 if built else 0
	_collider.collision_mask = 1 if built else 0
