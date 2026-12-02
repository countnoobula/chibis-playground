class_name LookoutTravellerView
extends Node3D

## Restores the local fairy presentation from ColonyWorld's shared stage.

const RESTING_STAGE: StringName = &"resting"
const BENCH_SEAT_OFFSET := Vector3(0.0, 0.565, 0.02)
const REST_TRANSITION_DURATION := 1.8
const REST_TRANSITION_ARC_HEIGHT := 0.22
const REST_CHIME: AudioStream = preload("res://assets/audio/SFX_FlowChime.wav")

@onready var _fairy: FairyVisual = get_node_or_null("FairyVisual") as FairyVisual

var _authored_transform := Transform3D.IDENTITY
var _resting := false
var _rest_tween: Tween
var _rest_chime_player: AudioStreamPlayer3D


func _ready() -> void:
	_authored_transform = transform
	_rest_chime_player = AudioStreamPlayer3D.new()
	_rest_chime_player.name = "RestTransitionChime"
	_rest_chime_player.stream = REST_CHIME
	_rest_chime_player.volume_db = -17.0
	_rest_chime_player.unit_size = 4.0
	_rest_chime_player.max_distance = 12.0
	add_child(_rest_chime_player)


func set_stage(stage: StringName, bench: Node3D, play_transition: bool = false) -> void:
	if stage == RESTING_STAGE:
		if _resting:
			return
		_resting = true
		if not is_instance_valid(bench):
			if is_instance_valid(_fairy):
				_fairy.set_resting_pose(true)
			return
		var target := Transform3D(
			bench.global_basis,
			bench.global_transform * BENCH_SEAT_OFFSET
		)
		if play_transition:
			_start_rest_transition(target)
		else:
			_cancel_rest_transition()
			global_transform = target
			if is_instance_valid(_fairy):
				_fairy.set_resting_pose(true)
		return
	if _resting or (is_instance_valid(_rest_tween) and _rest_tween.is_running()):
		_cancel_rest_transition()
		transform = _authored_transform
	_resting = false
	if is_instance_valid(_fairy):
		_fairy.set_resting_pose(false)


func _start_rest_transition(target: Transform3D) -> void:
	_cancel_rest_transition()
	if is_instance_valid(_fairy):
		_fairy.play_behavior_cue(&"celebrate")
	if is_instance_valid(_rest_chime_player):
		_rest_chime_player.global_position = global_position
		_rest_chime_player.play()

	var start_position := global_position
	var start_basis := global_basis
	var update_position := func(progress: float) -> void:
		var position := start_position.lerp(target.origin, progress)
		position.y += sin(progress * PI) * REST_TRANSITION_ARC_HEIGHT
		global_transform = Transform3D(
			start_basis.slerp(target.basis, progress),
			position
		)
	_rest_tween = create_tween().bind_node(self)
	_rest_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_rest_tween.tween_method(
		update_position,
		0.0,
		1.0,
		REST_TRANSITION_DURATION
	)
	_rest_tween.tween_callback(_finish_rest_transition)


func _finish_rest_transition() -> void:
	_rest_tween = null
	if not _resting:
		return
	if is_instance_valid(_fairy):
		_fairy.set_resting_pose(true)


func _cancel_rest_transition() -> void:
	if is_instance_valid(_rest_tween) and _rest_tween.is_running():
		_rest_tween.kill()
	_rest_tween = null
	if is_instance_valid(_rest_chime_player):
		_rest_chime_player.stop()
