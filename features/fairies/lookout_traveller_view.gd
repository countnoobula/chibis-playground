class_name LookoutTravellerView
extends Node3D

## Restores the local fairy presentation from ColonyWorld's shared stage.

const RESTING_STAGE: StringName = &"resting"
const BENCH_SEAT_OFFSET := Vector3(0.0, 0.565, 0.02)

@onready var _fairy: FairyVisual = get_node_or_null("FairyVisual") as FairyVisual

var _authored_transform := Transform3D.IDENTITY
var _resting := false


func _ready() -> void:
	_authored_transform = transform


func set_stage(stage: StringName, bench: Node3D) -> void:
	if stage == RESTING_STAGE and is_instance_valid(bench):
		_resting = true
		global_transform = Transform3D(
			bench.global_basis,
			bench.global_transform * BENCH_SEAT_OFFSET
		)
		if is_instance_valid(_fairy):
			_fairy.set_resting_pose(true)
		return
	if _resting:
		transform = _authored_transform
	_resting = false
	if is_instance_valid(_fairy):
		_fairy.set_resting_pose(false)
