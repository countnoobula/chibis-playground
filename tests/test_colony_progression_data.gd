extends SceneTree

const TRACK: ColonySkillTrackDefinition = preload("res://features/colony/progression/colony_craft.tres")
const BENCH: ColonyPlaceableDefinition = preload("res://features/colony/placeables/trail_bench.tres")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_check(TRACK.data_version == 1 and TRACK.skill_name == "Colony Craft", "track has stable version and name")
	_check(TRACK.activity_xp == {&"gathering": 4, &"planting": 6, &"building": 10}, "track XP awards match approved values")
	var initial := TRACK.display_snapshot({})
	_check(initial.skill_name == "Colony Craft" and initial.xp == 0 and initial.level == 1 and initial.next_threshold == 20 and not initial.unlocked, "missing progress displays safe level one defaults")
	_check(initial.unlock_name == "Trail Bench", "snapshot names next unlock")
	var progress: Dictionary = {}
	var first := TRACK.apply_completion(progress, &"gathering", &"gather/1")
	_check(first.applied and first.award.amount == 4 and first.award.activity_label == "Gathering" and not first.award.leveled_up, "gathering completion grants four XP")
	_check(progress.is_empty(), "pure completion does not mutate input progress")
	progress = first.progress
	var duplicate := TRACK.apply_completion(progress, &"gathering", &"gather/1")
	_check(not duplicate.applied and duplicate.progress.xp == 4 and duplicate.award.replayed and duplicate.award.amount == 4, "duplicate returns prior result without advancing XP")
	var planting := TRACK.apply_completion(progress, &"planting", &"plant/1")
	_check(planting.applied and planting.progress.xp == 10 and planting.progress.level == 1, "planting adds six XP")
	var building := TRACK.apply_completion(planting.progress, &"building", &"build/1")
	_check(building.applied and building.progress.xp == 20 and building.progress.level == 2 and building.award.leveled_up, "building crosses level two threshold")
	_check(building.award.unlocked and building.award.snapshot.unlocked and building.award.snapshot.unlock_name == "Trail Bench", "threshold automatically unlocks trail bench")
	var later := TRACK.apply_completion(building.progress, &"building", &"bench_01")
	_check(later.applied and later.award.snapshot.unlocked and not later.award.unlocked,
		"later awards keep the unlock earned without repeating the unlock notification")
	_check(building.progress.unlocked_ids.has(&"colony.trail_bench"), "unlock ID persists in returned progress")
	var unknown := TRACK.apply_completion(building.progress, &"fishing", &"fish/1")
	_check(not unknown.applied and unknown.progress.xp == 20, "ineligible activity earns no XP")
	var bench := BENCH.feature_scene.instantiate() as Node3D
	_check(BENCH.definition_id == &"colony.trail_bench" and BENCH.required_unlock == &"colony.trail_bench" and BENCH.activity_id == &"building", "placeable definition identity, unlock and activity are set")
	_check(BENCH.material_costs.get(&"material.river_pebble", 0) == 2 and BENCH.material_costs.get(&"material.branch_wood", 0) == 1, "bench has pebble and branch costs")
	var preview := bench.get_node_or_null("PlacementPreviewMesh") as MeshInstance3D
	_check(preview != null and preview.mesh != null, "preview MeshInstance3D is first direct bench child")
	var body := bench.get_node_or_null("StaticBody3D") as StaticBody3D
	_check(body != null and body.get_child_count() >= 10, "bench has grounded static seat, backrest and four leg collisions")
	var foot := body.get_node("LeftStoneFootCollision") as CollisionShape3D
	_check(foot.position.y - (foot.shape as BoxShape3D).size.y * 0.5 == 0.0, "stone feet collision touches the ground plane")
	bench.free()
	print("Colony progression data checks: %d failures" % failures)
	quit(1 if failures > 0 else 0)

func _check(condition: bool, message: String) -> void:
	if condition:
		return
	failures += 1
	push_error(message)
