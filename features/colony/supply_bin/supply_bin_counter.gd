class_name SupplyBinCounter
extends Node3D

## Small scene-side presentation hook for the bin's stored wood quantity.

@export_range(0, 999, 1) var wood_count := 0:
	set(value):
		wood_count = maxi(value, 0)
		_update_label()

var _count_label: Label3D


func _ready() -> void:
	_count_label = get_node_or_null("WoodCountLabel") as Label3D
	_update_label()


func set_wood_count(count: int) -> void:
	wood_count = count


func get_wood_count() -> int:
	return wood_count


func _update_label() -> void:
	if _count_label == null:
		return
	_count_label.text = "Wood · %d" % wood_count
