class_name ColonyGatherJobResult
extends RefCounted

## Typed outcome of Fern's gather-order and cancellation commands. The plain
## dictionary form remains the durable receipt and network representation.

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
var _job_id: StringName = &""
var job_id: StringName:
	get:
		return _job_id
	set(value):
		_job_id = value
		_has_job_id = true
var _reason_text: String = ""
var reason_text: String:
	get:
		return _reason_text
	set(value):
		_reason_text = value
		_has_reason_text = true
var _recovery_delivery := false
var recovery_delivery: bool:
	get:
		return _recovery_delivery
	set(value):
		_recovery_delivery = value
		_has_recovery_delivery = true
var _branch_wood_in_bin := false
var branch_wood_in_bin: bool:
	get:
		return _branch_wood_in_bin
	set(value):
		_branch_wood_in_bin = value
		_has_branch_wood_in_bin = true

var _has_reason := false
var _has_record := false
var _has_job_id := false
var _has_reason_text := false
var _has_recovery_delivery := false
var _has_branch_wood_in_bin := false


static func from_dictionary(data: Dictionary) -> ColonyGatherJobResult:
	var result := ColonyGatherJobResult.new()
	result.ok = bool(data.get("ok", false))
	result.replayed = bool(data.get("replayed", false))
	if data.has("reason"):
		result.reason = StringName(str(data["reason"]))
	if data.get("record") is Dictionary:
		result.record = data["record"]
	if data.has("job_id"):
		result.job_id = StringName(str(data["job_id"]))
	if data.has("reason_text"):
		result.reason_text = str(data["reason_text"])
	if data.has("recovery_delivery"):
		result.recovery_delivery = bool(data["recovery_delivery"])
	if data.has("branch_wood_in_bin"):
		result.branch_wood_in_bin = bool(data["branch_wood_in_bin"])
	return result


func to_dictionary() -> Dictionary:
	var result := {"ok": ok}
	if _has_reason:
		result["reason"] = reason
	if _has_job_id:
		result["job_id"] = job_id
	if _has_reason_text:
		result["reason_text"] = reason_text
	if _has_record:
		result["record"] = _record.duplicate(true)
	if _has_recovery_delivery:
		result["recovery_delivery"] = recovery_delivery
	if _has_branch_wood_in_bin:
		result["branch_wood_in_bin"] = branch_wood_in_bin
	result["replayed"] = replayed
	return result
