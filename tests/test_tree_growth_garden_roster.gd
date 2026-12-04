extends SceneTree

const ROSTER_PATH := "res://features/trees/procedural/growth/tree_growth_garden_roster.tres"
const BIRCH_ID: StringName = &"tree.forked_birch"
const SEED_CATALOG := preload("res://features/items/inventory/valley_tree_seeds.gd")
const EXPECTED_SEED_IDS := [
	&"seed.oak", &"seed.fir", &"seed.rowan", &"seed.elder",
	&"seed.creek_tree", &"seed.hazel", &"seed.willow",
]
const EXPECTED_SEED_BY_TREE := {
	&"tree.hollow_oak": &"seed.oak",
	&"tree.woodland_fir": &"seed.fir",
	&"tree.berry_rowan": &"seed.rowan",
	&"tree.broad_elder": &"seed.elder",
	&"tree.leaning_creek_tree": &"seed.creek_tree",
	&"tree.tiered_hazel": &"seed.hazel",
	&"tree.weeping_willow": &"seed.willow",
}
const EXPECTED_TREE_BY_SEED := {
	&"seed.oak": &"tree.hollow_oak",
	&"seed.fir": &"tree.woodland_fir",
	&"seed.rowan": &"tree.berry_rowan",
	&"seed.elder": &"tree.broad_elder",
	&"seed.creek_tree": &"tree.leaning_creek_tree",
	&"seed.hazel": &"tree.tiered_hazel",
	&"seed.willow": &"tree.weeping_willow",
}

const EXPECTED_IDS := [
	&"tree.forked_birch",
	&"tree.hollow_oak",
	&"tree.woodland_fir",
	&"tree.berry_rowan",
	&"tree.broad_elder",
	&"tree.leaning_creek_tree",
	&"tree.tiered_hazel",
	&"tree.weeping_willow",
]

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var roster := load(ROSTER_PATH) as TreeGrowthGardenRoster
	if not _check(roster != null, "the reusable garden roster resource loads"):
		_finish()
		return
	var actual_ids: Array[StringName] = []
	for definition: ColonyPlaceableDefinition in roster.definitions:
		actual_ids.append(definition.definition_id)
	_check(actual_ids == EXPECTED_IDS,
		"the roster preserves the shared Birch, Oak, Fir, Rowan, Elder, Creek Tree, Hazel, Willow order")
	_check(roster.definitions.size() == 8, "the test roster contains exactly eight tree definitions")
	var catalog_ids: Array[StringName] = []
	for seed: ItemDefinition in SEED_CATALOG.BONUS_SEEDS:
		catalog_ids.append(seed.id)
		_check(seed.is_valid() and seed.icon != null and seed.carry_scene != null,
			"%s has its own inventory icon and carry model" % seed.display_name)
		var placeable := seed.get_placeable_definition()
		_check(placeable != null
			and placeable.definition_id == EXPECTED_TREE_BY_SEED.get(seed.id, &""),
			"%s resolves to its shared species planting definition" % seed.display_name)
	_check(catalog_ids == EXPECTED_SEED_IDS, "the Valley bonus seed catalog preserves the approved order and IDs")
	for definition: ColonyPlaceableDefinition in roster.definitions:
		await _check_species(definition)
	_finish()


func _check_species(definition: ColonyPlaceableDefinition) -> void:
	var label := definition.display_name
	if not _check(definition.feature_scene != null and definition.growth_mesh != null,
			"%s binds its shared feature scene and native growth bake" % label):
		return
	var mesh := definition.growth_mesh
	var raw_phases: Variant = mesh.get_meta("growth_pose_parameters") \
		if mesh.has_meta("growth_pose_parameters") else null
	var valid_phases: bool = raw_phases is PackedFloat32Array \
		and raw_phases.size() == mesh.get_blend_shape_count() \
		and raw_phases.size() == 4 \
		and is_zero_approx(float(raw_phases[0])) \
		and is_equal_approx(float(raw_phases[1]), 0.5) \
		and is_equal_approx(float(raw_phases[2]), 1.0) \
		and is_equal_approx(float(raw_phases[3]), 1.5)
	_check(mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED and valid_phases,
		"%s retains four normalized age poses over its mature base" % label)
	_check(definition.young_after_ticks == 45 and definition.mature_after_ticks == 120,
		"%s uses the shared 45/120 active-second landmarks" % label)
	_check(definition.mature_mesh != null and definition.mature_mesh.get_meta("stage", "") == "mature",
		"%s retains its published mature mesh as the discrete fallback" % label)
	if definition.definition_id != BIRCH_ID:
		_check(definition.sapling_mesh == definition.mature_mesh
			and definition.young_mesh == definition.mature_mesh
			and definition.material_costs.size() == 1
			and definition.material_costs.get(EXPECTED_SEED_BY_TREE.get(definition.definition_id, &""), 0) == 1
			and definition.required_unlock.is_empty()
			and definition.activity_id == &"planting",
			"%s keeps a mature fallback and costs its own seed for the existing planting credit" % label)
		var raw_points: Variant = mesh.get_meta("maturity_sparkle_points") \
			if mesh.has_meta("maturity_sparkle_points") else null
		_check(raw_points is PackedVector3Array and raw_points.size() == 14,
			"%s bake supplies 14 offline-sampled mature foliage points" % label)
	else:
		_check(not mesh.has_meta("maturity_sparkle_points"),
			"Birch keeps its original scene-authored sparkle points")
	_check(definition.maturity_sparkle_scene != null,
		"%s reuses the one-shot maturity sparkle scene" % label)

	var world := ColonyWorld.new()
	if not _check(world.configure(ColonySaveStore.new("")),
			"%s reload check configures an isolated clock" % label):
		return
	world.world_clock_tick = 219
	root.add_child(world)
	world.set_process(false)
	var record := {
		"object_id": "growth-garden/%s" % definition.definition_id,
		"planted_tick": 100,
	}
	var view := ColonyPlacementView.new()
	if not _check(view.populate(record, definition, world.world_clock_tick),
			"%s reconstructs from a normal object ID and planting tick" % label):
		world.queue_free()
		await process_frame
		return
	root.add_child(view)
	await physics_frame
	view.bind_world_clock(world)
	var tree := view.get_child(0) as ProceduralTree3D
	var tree_mesh := tree.get_node_or_null("TreeMesh") as MeshInstance3D if tree != null else null
	var reopened_age := maxf(0.0, float(world.world_clock_tick - view.planted_tick)
		+ world.clock_tick_fraction())
	_check(tree != null and tree.has_growth_mesh()
		and tree_mesh != null and tree_mesh.mesh == mesh
		and is_equal_approx(tree.growth_phase, definition.growth_phase_at_age(reopened_age))
		and tree.stage == "young",
		"%s record reopens with its species mesh at the saved pre-maturity age" % label)
	var started: Array[Node3D] = []
	view.maturity_sparkle_started.connect(func(effect: Node3D) -> void: started.append(effect))
	world.world_clock_tick = 220
	view.observe_world_tick(220)
	_check(started.size() == 1,
		"%s starts one maturity shower on its loaded live 120th tick" % label)
	if started.size() == 1:
		var sparkle := started[0] as ForkedBirchMaturitySparkle
		var source_points: PackedVector3Array
		if definition.definition_id == BIRCH_ID:
			var authored_effect := definition.maturity_sparkle_scene.instantiate() as ForkedBirchMaturitySparkle
			source_points = authored_effect.mature_foliage_points
			authored_effect.free()
		else:
			source_points = mesh.get_meta("maturity_sparkle_points")
		_check(sparkle != null and sparkle.active_glint_count > 0
			and sparkle.mature_foliage_points == source_points,
			"%s shower starts visibly from its own authored mature canopy points" % label)
	view.observe_world_tick(220)
	world.world_clock_tick = 221
	view.observe_world_tick(221)
	_check(started.size() == 1, "%s duplicate and later ticks cannot replay its cue" % label)
	view.queue_free()
	await process_frame

	var mature_view := ColonyPlacementView.new()
	world.world_clock_tick = 220
	_check(mature_view.populate(record, definition, world.world_clock_tick),
		"%s saved record can reopen directly at maturity" % label)
	root.add_child(mature_view)
	await physics_frame
	mature_view.bind_world_clock(world)
	var reopened_sparkles: Array[Node3D] = []
	mature_view.maturity_sparkle_started.connect(
		func(effect: Node3D) -> void: reopened_sparkles.append(effect))
	world.world_clock_tick = 221
	mature_view.observe_world_tick(221, true)
	_check(reopened_sparkles.is_empty()
		and (mature_view.get_child(0) as ProceduralTree3D).stage == "mature",
		"%s mature save/reload restores quietly without replaying the effect" % label)
	mature_view.queue_free()
	world.queue_free()
	await process_frame


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		printerr("FAIL: ", message)
	return condition


func _finish() -> void:
	print("TREE_GROWTH_GARDEN_ROSTER: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
