class_name FairyGatherWorkerView
extends Node3D
## Streams Fern's visible presentation from authoritative gather-order records.
## This node never changes orders, resources, inventory, or world position authority.

const FAIRY_SCENE: PackedScene = preload("res://features/fairies/fairy_visual.tscn")
const BRANCH_SCENE: PackedScene = preload("res://features/items/branch_wood/branch_wood_carry.tscn")
const IDLE_PHASE: StringName = &"idle"
const RETURN_DURATION := 0.9
const IDLE_DRIFT_AMPLITUDE := Vector3(0.035, 0.045, 0.025)
const DEPOSIT_DURATION := 1.05
const DEPOSIT_ARC_HEIGHT := 0.42

var _home_position := Vector3(38.0, 6.22, 17.6)
var _fairy: FairyVisual
var _branch: Node3D
var _status_label: Label3D
var _record: Dictionary = {}
var _phase: StringName = IDLE_PHASE
var _job_id: StringName = &""
var _last_world_tick := 0
var _subtick_elapsed := 0.0
var _idle_time := 0.0
var _return_from := Vector3.ZERO
var _return_elapsed := 0.0
var _returning_home := false
var _has_order_record := false
var _pending_announce_completion := false
var _deposit_tween: Tween
var _deposit_status_time := 0.0
var _last_deposit_cue_job_id: StringName = &""


func configure(home: Vector3) -> void:
	_home_position = home
	if is_inside_tree():
		global_position = home


## Apply a read-only copy of ColonyWorld.gather_job_for_worker(). `world_tick`
## determines durable phase progress; local delta only smooths movement between ticks.
## Set announce_completion=false when reconstructing a streamed actor.
func apply_order(record: Dictionary, world_tick: int, announce_completion: bool = true) -> void:
	var normalized := record.duplicate(true)
	var next_phase := StringName(str(normalized.get("phase", IDLE_PHASE)))
	if normalized.is_empty():
		next_phase = IDLE_PHASE
	var next_job_id := StringName(str(normalized.get("job_id", "")))
	var changed := next_phase != _phase or next_job_id != _job_id
	if changed:
		_subtick_elapsed = 0.0
		_returning_home = false
		_return_elapsed = 0.0
		if _fairy != null:
			_on_phase_changed(next_phase, announce_completion)
	elif world_tick < _last_world_tick:
		_subtick_elapsed = 0.0
	elif world_tick > _last_world_tick:
		_subtick_elapsed = 0.0

	_record = normalized
	_phase = next_phase
	_job_id = next_job_id
	_last_world_tick = world_tick
	_has_order_record = not normalized.is_empty()
	_pending_announce_completion = announce_completion
	_update_status()
	_update_branch_visibility()
	if changed and next_phase != &"delivered":
		_cancel_deposit_cue()


func _ready() -> void:
	global_position = _home_position
	_fairy = FAIRY_SCENE.instantiate() as FairyVisual
	_fairy.name = "FairyVisual"
	add_child(_fairy)
	_branch = BRANCH_SCENE.instantiate() as Node3D
	_branch.name = "BranchCarryProp"
	_branch.position = Vector3(0.0, 0.34, -0.11)
	_branch.visible = false
	add_child(_branch)
	_status_label = Label3D.new()
	_status_label.name = "NameAndOrderLabel"
	_status_label.position = Vector3(0.0, 0.86, 0.0)
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 22
	_status_label.pixel_size = 0.004
	_status_label.outline_size = 6
	_status_label.modulate = Color(1.0, 0.96, 0.82, 1.0)
	_status_label.outline_modulate = Color(0.12, 0.18, 0.12, 0.92)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_status_label)
	_update_status()
	_update_branch_visibility()
	if _has_order_record:
		_on_phase_changed(_phase, _pending_announce_completion)


func _process(delta: float) -> void:
	if _fairy == null:
		return
	if _deposit_status_time > 0.0:
		_deposit_status_time = maxf(_deposit_status_time - delta, 0.0)
		if _deposit_status_time <= 0.0:
			_update_status()
	_subtick_elapsed += delta
	if _returning_home:
		_return_elapsed = minf(_return_elapsed + delta, RETURN_DURATION)
		var progress := clampf(_return_elapsed / RETURN_DURATION, 0.0, 1.0)
		var eased := progress * progress * (3.0 - 2.0 * progress)
		global_position = _return_from.lerp(_home_position, eased)
		if progress >= 1.0:
			_returning_home = false
		return
	match _phase:
		&"outbound", &"delivering", &"cancelled":
			global_position = _phase_position()
		&"working":
			global_position = _record.get("patch_position", _home_position)
		&"pending":
			global_position = _record.get("home_position", _home_position)
		&"delivered":
			global_position = _home_position
		_:
			_idle_time += delta
			global_position = _home_position + Vector3(
				 sin(_idle_time * 0.71) * IDLE_DRIFT_AMPLITUDE.x,
				 sin(_idle_time * 1.19) * IDLE_DRIFT_AMPLITUDE.y,
				 cos(_idle_time * 0.53) * IDLE_DRIFT_AMPLITUDE.z
			)


func _on_phase_changed(next_phase: StringName, announce_completion: bool) -> void:
	match next_phase:
		&"outbound":
			_fairy.play_behavior_cue(&"traveling")
		&"working":
			_fairy.play_behavior_cue(&"working")
		&"delivering":
			_fairy.play_behavior_cue(&"carrying")
		&"delivered":
			_fairy.play_behavior_cue(&"delivered" if announce_completion else &"idle")
			_start_return_if_announced(announce_completion)
		&"cancelled", &"rejected":
			_fairy.play_behavior_cue(next_phase)
		&"pending":
			_fairy.play_behavior_cue(&"accepted")
		_:
			_fairy.play_behavior_cue(&"idle")
	_update_status()
	_update_branch_visibility()


func _phase_position() -> Vector3:
	var from_position: Vector3 = _record.get("from_position", _home_position)
	var to_position: Vector3 = _record.get("to_position", _home_position)
	var start_tick := int(_record.get("phase_start_tick", _last_world_tick))
	var end_tick := int(_record.get("phase_end_tick", start_tick))
	var duration := maxi(1, end_tick - start_tick)
	var elapsed := maxf(0.0, float(_last_world_tick - start_tick) + _subtick_elapsed)
	return from_position.lerp(to_position, clampf(elapsed / float(duration), 0.0, 1.0))


func _start_return_if_announced(announce_completion: bool) -> void:
	if not announce_completion:
		global_position = _home_position
		return
	_return_from = global_position
	_return_elapsed = 0.0
	_returning_home = _return_from.distance_squared_to(_home_position) > 0.0025
	if not _returning_home:
		global_position = _home_position


func _update_branch_visibility() -> void:
	if _branch != null:
		_branch.visible = _phase == &"delivering"


## Called only for the live accepted `delivered` phase, never for chunk restore.
func show_accepted_deposit(target: Vector3, count: int, recovery_delivery: bool = false) -> void:
	if _branch == null or count <= 0:
		return
	if not _job_id.is_empty() and _job_id == _last_deposit_cue_job_id:
		return
	_last_deposit_cue_job_id = _job_id
	_cancel_deposit_cue()
	var branch_transform := _branch.global_transform
	_branch.top_level = true
	_branch.global_transform = branch_transform
	_branch.visible = true
	_branch.scale = Vector3.ONE
	_deposit_status_time = 3.2
	if _status_label != null:
		_status_label.text = "Fern · Gatherer\nReserve: %d Branch Wood" % count if recovery_delivery \
			else "Fern · Gatherer\nDelivered %d Branch Wood" % count
	var start_position := _branch.global_position
	var end_position := target + Vector3.UP * 0.12
	var update_deposit := func(progress: float) -> void:
		var position := start_position.lerp(end_position, progress)
		position.y += sin(progress * PI) * DEPOSIT_ARC_HEIGHT
		_branch.global_position = position
	_deposit_tween = create_tween().bind_node(self)
	_deposit_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_deposit_tween.tween_method(
		update_deposit,
		0.0,
		1.0,
		DEPOSIT_DURATION
	)
	_deposit_tween.parallel().tween_property(
		_branch, "scale", Vector3.ONE * 0.58, DEPOSIT_DURATION
	)
	_deposit_tween.tween_callback(_finish_deposit_cue)


func _cancel_deposit_cue() -> void:
	if is_instance_valid(_deposit_tween) and _deposit_tween.is_running():
		_deposit_tween.kill()
	_deposit_tween = null
	if _branch != null and _branch.top_level:
		_branch.top_level = false
		_branch.position = Vector3(0.0, 0.34, -0.11)
		_branch.scale = Vector3.ONE
		_branch.visible = _phase == &"delivering"


func _finish_deposit_cue() -> void:
	if _branch == null:
		return
	_branch.top_level = false
	_branch.position = Vector3(0.0, 0.34, -0.11)
	_branch.scale = Vector3.ONE
	_branch.visible = false
	_deposit_tween = null


func _update_status() -> void:
	if _status_label == null:
		return
	if _deposit_status_time > 0.0:
		return
	var detail := "Ready for an order"
	match _phase:
		&"pending":
			detail = "Order accepted"
		&"outbound":
			detail = "Flying reserve wood" if bool(_record.get("recovery_delivery", false)) else "Flying to gather"
		&"working":
			detail = "Gathering reserve wood" if bool(_record.get("recovery_delivery", false)) else "Gathering Branch Wood"
		&"delivering":
			detail = "Delivering reserve to Supply Bin" if bool(_record.get("recovery_delivery", false)) \
				else "Delivering to Supply Bin"
		&"delivered":
			detail = "Reserve delivered to Supply Bin" if bool(_record.get("recovery_delivery", false)) \
				else "Delivered to Supply Bin"
		&"cancelled":
			detail = "Order cancelled"
		&"rejected":
			detail = "Order rejected"
	_status_label.text = "Fern · Gatherer\n%s" % detail
