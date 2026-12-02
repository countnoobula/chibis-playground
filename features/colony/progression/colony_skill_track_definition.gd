class_name ColonySkillTrackDefinition
extends Resource
## Designer-authored XP rules plus pure helpers for one player's saved progress.

@export var data_version: int = 1
@export var skill_id: StringName = &"colony_craft"
@export var skill_name := "Colony Craft"
@export var activity_xp: Dictionary[StringName, int] = {}
@export var activity_labels: Dictionary[StringName, String] = {}
## Cumulative XP required for levels 1..N. Index zero is level 1.
@export var level_thresholds := PackedInt32Array([0])
@export var unlocks_by_level: Dictionary[int, StringName] = {}
@export var unlock_names: Dictionary[StringName, String] = {}

const COMPLETION_IDS_KEY := "applied_completion_ids"
const COMPLETION_RESULTS_KEY := "completion_results"
const UNLOCKS_KEY := "unlocked_ids"


## Apply one already-accepted activity completion. The input record and this shared
## Resource are never mutated; callers persist the returned `progress` atomically.
func apply_completion(
		progress: Dictionary, activity_id: StringName, completion_id: StringName) -> Dictionary:
	var unchanged := progress.duplicate(true)
	var amount := int(activity_xp.get(activity_id, 0))
	var label := String(activity_labels.get(activity_id, String(activity_id).capitalize()))
	if amount <= 0 or completion_id.is_empty():
		return _not_applied(unchanged, label, &"ineligible_or_missing_completion")

	var stored_version := int(progress.get("data_version", 0))
	if stored_version > data_version:
		return _not_applied(unchanged, label, &"unsupported_data_version")

	var completion_ids := _string_name_array(progress.get(COMPLETION_IDS_KEY, []))
	var prior_results: Dictionary = {}
	var stored_results: Variant = progress.get(COMPLETION_RESULTS_KEY, {})
	if stored_results is Dictionary:
		prior_results = stored_results.duplicate(true)
	if completion_ids.has(completion_id):
		var prior: Dictionary = prior_results.get(completion_id, {}).duplicate(true)
		if prior.is_empty():
			prior = _make_award(0, label, false, _display_for(progress), true)
		else:
			prior["replayed"] = true
		return {"applied": false, "progress": unchanged, "award": prior}

	var next := _normalized_progress(progress)
	var previous_level := int(next.level)
	var next_xp := int(next.xp) + amount
	var next_level := level_for_xp(next_xp)
	var unlocked_ids := _string_name_array(next.get(UNLOCKS_KEY, []))
	var previous_unlock_count := unlocked_ids.size()
	_add_threshold_unlocks(unlocked_ids, next_level)
	next["xp"] = next_xp
	next["level"] = next_level
	next[UNLOCKS_KEY] = unlocked_ids
	completion_ids.append(completion_id)
	next[COMPLETION_IDS_KEY] = completion_ids
	var snapshot := _display_for(next)
	var award := _make_award(amount, label, next_level > previous_level, snapshot, false)
	award["unlocked"] = unlocked_ids.size() > previous_unlock_count
	prior_results = next.get(COMPLETION_RESULTS_KEY, {}).duplicate(true)
	prior_results[completion_id] = award.duplicate(true)
	next[COMPLETION_RESULTS_KEY] = prior_results
	return {"applied": true, "progress": next, "award": award}


## Return UI-ready values without normalizing or mutating the saved record.
func display_snapshot(progress: Dictionary) -> Dictionary:
	return _display_for(progress)


func level_for_xp(xp: int) -> int:
	var level := 1
	for index in range(1, level_thresholds.size()):
		if xp >= int(level_thresholds[index]):
			level = index + 1
	return level


func _normalized_progress(progress: Dictionary) -> Dictionary:
	var next := progress.duplicate(true)
	var xp := maxi(0, int(next.get("xp", 0)))
	var level := level_for_xp(xp)
	var unlocks := _string_name_array(next.get(UNLOCKS_KEY, []))
	_add_threshold_unlocks(unlocks, level)
	var ids := _string_name_array(next.get(COMPLETION_IDS_KEY, []))
	var results: Dictionary = {}
	var results_value: Variant = next.get(COMPLETION_RESULTS_KEY, {})
	if results_value is Dictionary:
		results = results_value.duplicate(true)
	next["data_version"] = data_version
	next["skill_id"] = skill_id
	next["xp"] = xp
	next["level"] = level
	next[UNLOCKS_KEY] = unlocks
	next[COMPLETION_IDS_KEY] = ids
	next[COMPLETION_RESULTS_KEY] = results
	return next


func _display_for(progress: Dictionary) -> Dictionary:
	var xp := maxi(0, int(progress.get("xp", 0)))
	var level := level_for_xp(xp)
	var unlock_id := _next_or_current_unlock(level)
	var threshold := -1
	if level < level_thresholds.size():
		threshold = int(level_thresholds[level])
	var unlocked := false
	if not unlock_id.is_empty():
		unlocked = _string_name_array(progress.get(UNLOCKS_KEY, [])).has(unlock_id)
		var unlock_level := _level_for_unlock(unlock_id)
		if unlock_level > 0 and level >= unlock_level:
			unlocked = true
	var activities: Array[Dictionary] = []
	for activity_id: StringName in activity_xp:
		activities.append({
			"id": activity_id,
			"label": activity_labels.get(activity_id, String(activity_id).capitalize()),
			"xp": activity_xp[activity_id],
		})
	return {
		"skill_name": skill_name,
		"xp": xp,
		"level": level,
		"next_threshold": threshold,
		"unlock_name": String(unlock_names.get(unlock_id, String(unlock_id))),
		"unlocked": unlocked,
		"activities": activities,
	}


func _next_or_current_unlock(level: int) -> StringName:
	var best_level := 2147483647
	var best_id: StringName = &""
	for variant_level: Variant in unlocks_by_level:
		var unlock_level := int(variant_level)
		if unlock_level >= level and unlock_level < best_level:
			best_level = unlock_level
			best_id = StringName(str(unlocks_by_level[variant_level]))
	if not best_id.is_empty():
		return best_id
	var latest_level := -1
	for variant_level: Variant in unlocks_by_level:
		var unlock_level := int(variant_level)
		if unlock_level <= level and unlock_level > latest_level:
			latest_level = unlock_level
			best_id = StringName(str(unlocks_by_level[variant_level]))
	return best_id


func _level_for_unlock(unlock_id: StringName) -> int:
	for variant_level: Variant in unlocks_by_level:
		if StringName(str(unlocks_by_level[variant_level])) == unlock_id:
			return int(variant_level)
	return -1


func _add_threshold_unlocks(unlocks: Array[StringName], level: int) -> void:
	for variant_level: Variant in unlocks_by_level:
		if int(variant_level) > level:
			continue
		var unlock_id := StringName(str(unlocks_by_level[variant_level]))
		if not unlock_id.is_empty() and not unlocks.has(unlock_id):
			unlocks.append(unlock_id)


func _string_name_array(value: Variant) -> Array[StringName]:
	var result: Array[StringName] = []
	if value is Array or value is PackedStringArray:
		for entry: Variant in value:
			var item_id := StringName(str(entry))
			if not item_id.is_empty() and not result.has(item_id):
				result.append(item_id)
	return result


func _not_applied(progress: Dictionary, label: String, reason: StringName) -> Dictionary:
	var snapshot := _display_for(progress)
	return {
		"applied": false,
		"progress": progress,
		"award": _make_award(0, label, false, snapshot, false, reason),
	}


func _make_award(
		amount: int, label: String, leveled_up: bool, snapshot: Dictionary,
		replayed: bool, reason: StringName = &"") -> Dictionary:
	var award := {
		"amount": amount,
		"activity_label": label,
		"leveled_up": leveled_up,
		"unlocked": false,
		"snapshot": snapshot.duplicate(true),
		"replayed": replayed,
	}
	if not reason.is_empty():
		award["reason"] = reason
	return award
