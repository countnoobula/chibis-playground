class_name ColonyPlacementResult
extends RefCounted

## Typed outcome of a placement command. Dictionaries crossing the save or
## transport boundary are copied so callers cannot mutate world-owned records.

var ok: bool = false
var replayed: bool = false
var _reason: StringName = &""
var reason: StringName:
	get:
		return _reason
	set(value):
		_reason = value
		_has_reason = true
var _record: Dictionary = {}
var record: Dictionary:
	get:
		return _record.duplicate(true)
	set(value):
		_record = value.duplicate(true)
		_has_record = true
var _position: Vector3 = Vector3.ZERO
var position: Vector3:
	get:
		return _position
	set(value):
		_position = value
		_has_position = true
var _reason_text: String = ""
var reason_text: String:
	get:
		return _reason_text
	set(value):
		_reason_text = value
		_has_reason_text = true
var _award: Dictionary = {}
var award: Dictionary:
	get:
		return _award.duplicate(true)
	set(value):
		_award = value.duplicate(true)
		_has_award = true

var _has_reason := false
var _has_record := false
var _has_position := false
var _has_reason_text := false
var _has_award := false


static func from_dictionary(data: Dictionary) -> ColonyPlacementResult:
	var result := ColonyPlacementResult.new()
	result.ok = bool(data.get("ok", false))
	result.replayed = bool(data.get("replayed", false))
	if data.has("reason"):
		result.reason = StringName(str(data["reason"]))
	if data.get("record") is Dictionary:
		result.record = data["record"]
	if data.get("position") is Vector3:
		result.position = data["position"]
	if data.has("reason_text"):
		result.reason_text = str(data["reason_text"])
	if data.get("award") is Dictionary:
		result.award = data["award"]
	return result


func to_dictionary() -> Dictionary:
	var result := {"ok": ok}
	if _has_reason:
		result["reason"] = reason
	if _has_record:
		result["record"] = _record.duplicate(true)
	if _has_position:
		result["position"] = position
	if _has_reason_text:
		result["reason_text"] = reason_text
	if _has_award:
		result["award"] = _award.duplicate(true)
	result["replayed"] = replayed
	return result
