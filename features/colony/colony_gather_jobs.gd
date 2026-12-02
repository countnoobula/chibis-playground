class_name ColonyGatherJobs
extends RefCounted

## Pure record and timing helpers for the first authored branch-gather job.

const PHASE_PENDING := &"pending"
const PHASE_OUTBOUND := &"outbound"
const PHASE_WORKING := &"working"
const PHASE_DELIVERING := &"delivering"
const PHASE_DELIVERED := &"delivered"
const PHASE_CANCELLED := &"cancelled"
const WORK_TYPE := &"gather_branch_wood"
const SUPPLY_ITEM_ID := &"material.branch_wood"
const TRAVEL_METERS_PER_TICK := 2.0
const WORK_DURATION_TICKS := 3


static func create_record(
	actor_id: StringName,
	request_id: StringName,
	worker_id: StringName,
	source_id: StringName,
	bin_object_id: StringName,
	batch_count: int,
	home: Vector3,
	patch: Vector3,
	delivery: Vector3,
	tick: int
) -> Dictionary:
	return {
		"job_id": job_id_for(actor_id, request_id),
		"request_id": request_id,
		"actor_id": actor_id,
		"worker_id": worker_id,
		"work_type": WORK_TYPE,
		"source_id": source_id,
		"bin_object_id": bin_object_id,
		"supply_item_id": SUPPLY_ITEM_ID,
		"batch_count": batch_count,
		"gathered_count": 0,
		"delivered_count": 0,
		"phase": PHASE_PENDING,
		"phase_start_tick": tick,
		"phase_end_tick": tick + 1,
		"from_position": home,
		"to_position": home,
		"home_position": home,
		"patch_position": patch,
		"delivery_position": delivery,
		"created_tick": tick,
		"updated_tick": tick,
		"delivery_applied": false,
		"completion_id": job_id_for(actor_id, request_id),
	}


static func job_id_for(actor_id: StringName, request_id: StringName) -> StringName:
	return StringName("gather:%s:%s" % [actor_id, request_id])


static func is_active(record: Dictionary) -> bool:
	return StringName(str(record.get("phase", ""))) in [
		PHASE_PENDING,
		PHASE_OUTBOUND,
		PHASE_WORKING,
		PHASE_DELIVERING,
	]


static func travel_ticks(from_position: Vector3, to_position: Vector3) -> int:
	return maxi(1, ceili(from_position.distance_to(to_position) / TRAVEL_METERS_PER_TICK))


static func position_at_tick(record: Dictionary, tick: int) -> Vector3:
	var from_position: Vector3 = record.get("from_position", Vector3.ZERO)
	var to_position: Vector3 = record.get("to_position", from_position)
	var start_tick := int(record.get("phase_start_tick", tick))
	var end_tick := int(record.get("phase_end_tick", start_tick))
	if end_tick <= start_tick or tick >= end_tick:
		return to_position
	if tick <= start_tick:
		return from_position
	var weight := float(tick - start_tick) / float(end_tick - start_tick)
	return from_position.lerp(to_position, clampf(weight, 0.0, 1.0))


static func set_phase(
	record: Dictionary,
	phase: StringName,
	from_position: Vector3,
	to_position: Vector3,
	start_tick: int,
	duration_ticks: int
) -> Dictionary:
	var updated := record.duplicate(true)
	updated["phase"] = phase
	updated["phase_start_tick"] = start_tick
	updated["phase_end_tick"] = start_tick + maxi(duration_ticks, 0)
	updated["from_position"] = from_position
	updated["to_position"] = to_position
	updated["updated_tick"] = start_tick
	return updated
