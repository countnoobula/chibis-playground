class_name SupplyBinCounter
extends Node3D

## Small scene-side presentation hook for the bin's stored wood quantity.

@export_range(0, 999, 1) var wood_count := 0:
	set(value):
		wood_count = maxi(value, 0)
		_update_label()

var _count_label: Label3D
var _active_deposit_cue: Label3D


func _ready() -> void:
	_count_label = get_node_or_null("WoodCountLabel") as Label3D
	_update_label()


func set_wood_count(count: int) -> void:
	wood_count = count


func get_wood_count() -> int:
	return wood_count


## A committed Fern delivery gets one short, local deposit cue. Chunk restore
## only updates the count and does not call this method, so reloads stay quiet.
func show_deposit_cue(count: int, recovery_delivery: bool = false) -> void:
	if count <= 0 or not is_inside_tree() or is_instance_valid(_active_deposit_cue):
		return
	var cue := Label3D.new()
	cue.name = "FernDepositCue"
	cue.text = "Fern · +%d Branch Wood" % count
	if recovery_delivery:
		cue.text = "Fern · Reserve +%d Branch Wood" % count
	cue.position = Vector3(0.0, 1.25, 0.0)
	cue.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	cue.font_size = 25
	cue.pixel_size = 0.0042
	cue.outline_size = 6
	cue.modulate = Color("#fff1c9")
	cue.outline_modulate = Color("#382c3b")
	cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(cue)
	_active_deposit_cue = cue
	var tween := create_tween()
	tween.tween_property(cue, "position:y", 1.85, 1.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(cue, "modulate:a", 0.0, 1.15).set_delay(0.15)
	tween.tween_callback(_finish_deposit_cue.bind(cue))


func _finish_deposit_cue(cue: Label3D) -> void:
	if is_instance_valid(cue):
		cue.queue_free()
	if _active_deposit_cue == cue:
		_active_deposit_cue = null


func _update_label() -> void:
	if _count_label == null:
		return
	_count_label.text = "Branch Wood · %d" % wood_count
