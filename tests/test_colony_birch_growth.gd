extends SceneTree

const BIRCH_DEFINITION := "res://features/colony/placeables/forked_birch.tres"

var _checks := 0
var _failures := 0
var _finished_sparkle_count := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var source_definition := load(BIRCH_DEFINITION) as ColonyPlaceableDefinition
	if not _check(source_definition != null and source_definition.feature_scene != null,
			"Forked Birch has a shared placeable definition and feature scene"):
		_finish()
		return
	var definition := source_definition.duplicate(true) as ColonyPlaceableDefinition
	var growth_mesh := definition.growth_mesh
	if not _check(growth_mesh != null, "the placeable definition binds the checked-in growth bake"):
		_finish()
		return
	var growth_phases: Variant = growth_mesh.get_meta("growth_pose_parameters", PackedFloat32Array())
	if not _check(growth_mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED
			and growth_phases is PackedFloat32Array
			and growth_phases.size() == growth_mesh.get_blend_shape_count(),
			"the authored growth bake carries normalized blend poses"):
		_finish()
		return
	var phases: PackedFloat32Array = growth_phases
	_check_clock_fraction_source()

	var view := ColonyPlacementView.new()
	var record := {"object_id": "growth-regression-birch", "planted_tick": 100}
	if not _check(view.populate(record, definition, 100), "a planting record creates its growth view"):
		view.free()
		_finish()
		return
	root.add_child(view)
	await physics_frame
	var tree := view.get_child(0) as ProceduralTree3D
	var mesh_instance := tree.get_node("TreeMesh") as MeshInstance3D if tree != null else null
	var collision := tree.get_node("TrunkCollision") as CollisionShape3D if tree != null else null
	if not _check(tree != null and mesh_instance != null and collision != null and tree.has_growth_mesh(),
			"the optional blend bake is active on the placed tree"):
		view.queue_free()
		await process_frame
		_finish()
		return
	var base_radius := float(growth_mesh.get_meta("trunk_radius_m"))
	var base_height := float(growth_mesh.get_meta("trunk_height_m"))
	_check(tree.stage == "sapling" and is_zero_approx(tree.growth_phase)
		and _active_pose_weight_sum(mesh_instance) > 0.999,
		"planting starts on the sapling pose with the public sapling stage")
	_check(await _refresh_and_check_trunk(collision, base_radius, base_height, 0.34),
		"sapling trunk collision follows the first growth pose")

	view.refresh_age(122, 0.5)
	await process_frame
	var interpolated_phase := definition.growth_phase_at_age(22.5)
	_check(is_equal_approx(tree.growth_phase, interpolated_phase) and tree.stage == "sapling"
		and _nonzero_pose_count(mesh_instance) >= 1 and _active_pose_weight_sum(mesh_instance) > 0.999,
		"fractional world ticks interpolate blend poses while preserving the stage label")
	_check(await _refresh_and_check_trunk(collision, base_radius, base_height,
		lerpf(0.34, 0.68, interpolated_phase)),
		"fractional growth applies the same curve to trunk collision")

	view.refresh_age(145, 0.0)
	await process_frame
	var young_index := _phase_index(phases, 1.0)
	_check(tree.stage == "young" and is_equal_approx(tree.growth_phase, 1.0)
		and young_index >= 0 and is_equal_approx(mesh_instance.get_blend_shape_value(young_index), 1.0),
		"the 45 tick landmark selects the authored young pose")
	_check(await _refresh_and_check_trunk(collision, base_radius, base_height, 0.68),
		"young trunk collision matches its authored landmark")
	var young_ray := PhysicsRayQueryParameters3D.create(
		tree.global_position + Vector3(-1.0, collision.position.y, 0.0),
		tree.global_position + Vector3(1.0, collision.position.y, 0.0), 1)
	var young_hit: Dictionary = tree.get_world_3d().direct_space_state.intersect_ray(young_ray)
	_check(young_hit.get("collider") == tree,
		"the updated growth trunk remains present in the physics broad phase")

	view.refresh_age(182, 0.5)
	await process_frame
	var mid_maturity_phase := definition.growth_phase_at_age(82.5)
	_check(tree.stage == "young" and is_equal_approx(tree.growth_phase, mid_maturity_phase)
		and _nonzero_pose_count(mesh_instance) > 0
		and _active_pose_weight_sum(mesh_instance) > 0.0
		and _active_pose_weight_sum(mesh_instance) <= 1.0,
		"growth interpolates its normalized poses toward the mature base between landmarks")
	_check(await _refresh_and_check_trunk(collision, base_radius, base_height,
		lerpf(0.68, 1.0, mid_maturity_phase - 1.0)),
		"late growth uses the same interpolated trunk curve")

	view.refresh_age(220, 0.0)
	await process_frame
	_check(tree.stage == "mature" and is_equal_approx(tree.growth_phase, 2.0)
		and is_zero_approx(_active_pose_weight_sum(mesh_instance)),
		"the 120 tick landmark returns to the mature base with the mature stage")
	_check(await _refresh_and_check_trunk(collision, base_radius, base_height, 1.0),
		"maturity restores the baked trunk collision dimensions")

	view.refresh_age(120, 0.0)
	await process_frame
	_check(tree.stage == "sapling" and is_equal_approx(tree.growth_phase, 20.0 / 45.0),
		"a chunk or LAN tick jump recomputes age directly from the observed tick")
	view.refresh_age(144, 0.999999)
	_check(tree.stage == "sapling", "the pose just below 45 ticks retains the sapling stage")
	view.refresh_age(145, 0.0)
	_check(tree.stage == "young", "crossing 45 ticks updates stage at the exact landmark")
	view.queue_free()
	await process_frame
	await _check_replica_tick_easing(definition, record)
	await _check_live_maturity_sparkle(definition)
	await _check_baked_sparkle_points_override(definition)
	await _check_maturity_sparkle_suppression(definition)
	_finish()


func _check_clock_fraction_source() -> void:
	var authority := ColonyWorld.new()
	_check(authority.configure(ColonySaveStore.new("")),
		"a memory world configures as the authoritative clock source")
	authority.set("_clock_accumulator", 0.375)
	_check(is_equal_approx(authority.clock_tick_fraction(), 0.375),
		"the public fraction reads the existing active world clock accumulator")
	authority.set("_clock_accumulator", 1.25)
	_check(is_zero_approx(authority.clock_tick_fraction()),
		"a stalled tick backlog cannot interpolate growth ahead of its integer tick")
	authority.free()


func _check_replica_tick_easing(
		definition: ColonyPlaceableDefinition, record: Dictionary) -> void:
	var replica := ColonyWorld.new()
	var inventory := PlayerInventory.new()
	var actor_body := Node3D.new()
	var hotbar := PlayerHotbar.new()
	_check(replica.configure_readonly_replica(&"growth-guest", inventory, actor_body, hotbar),
		"a read-only LAN replica accepts its local player view")
	replica.set("_clock_accumulator", 0.875)
	_check(is_zero_approx(replica.clock_tick_fraction()),
		"a LAN replica never invents a fractional world tick from local time")
	replica.world_clock_tick = 100
	root.add_child(replica)
	var view := ColonyPlacementView.new()
	_check(view.populate(record, definition, replica.world_clock_tick),
		"a guest chunk view builds from the observed host tick")
	root.add_child(view)
	await physics_frame
	view.bind_world_clock(replica)
	var tree := view.get_child(0) as ProceduralTree3D
	_check(tree != null and tree.stage == "sapling" and is_zero_approx(tree.growth_phase),
		"a guest enters the chunk at the exact observed age")

	replica.world_clock_tick = 101
	view.observe_world_tick(101)
	_check(is_zero_approx(tree.growth_phase),
		"a newly confirmed adjacent tick starts from the current display pose")
	view.call("_process", 0.1)
	var half_tick_phase := definition.growth_phase_at_age(0.5)
	_check(is_equal_approx(tree.growth_phase, half_tick_phase)
		and tree.growth_phase <= definition.growth_phase_at_age(1.0),
		"guest presentation eases toward the tick without exceeding the confirmed age")
	view.call("_process", 0.1)
	var confirmed_tick_phase := definition.growth_phase_at_age(1.0)
	_check(is_equal_approx(tree.growth_phase, confirmed_tick_phase),
		"guest presentation converges to the confirmed tick within 0.2 seconds")
	view.call("_process", 3.0)
	_check(is_equal_approx(tree.growth_phase, confirmed_tick_phase),
		"a stale host tick freezes at its confirmed age instead of extrapolating")

	replica.world_clock_tick = 104
	view.observe_world_tick(104)
	_check(is_equal_approx(tree.growth_phase, definition.growth_phase_at_age(4.0)),
		"reconnect or a multi-tick jump snaps directly to the latest host age")
	view.queue_free()
	replica.queue_free()
	actor_body.free()
	await process_frame


func _check_live_maturity_sparkle(definition: ColonyPlaceableDefinition) -> void:
	var world := ColonyWorld.new()
	_check(world.configure(ColonySaveStore.new("")),
		"the sparkle regression can observe a local authoritative Valley clock")
	world.world_clock_tick = 219
	root.add_child(world)
	var placement := {"object_id": "maturity-sparkle-live", "planted_tick": 100}
	var view := ColonyPlacementView.new()
	_check(view.populate(placement, definition, world.world_clock_tick),
		"the live sparkle view loads one tick before maturity")
	root.add_child(view)
	await physics_frame
	view.bind_world_clock(world)
	var started: Array[Node3D] = []
	view.maturity_sparkle_started.connect(func(effect: Node3D) -> void: started.append(effect))
	world.world_clock_tick = 220
	view.observe_world_tick(220)
	_check(started.size() == 1,
		"an adjacent live 120th active tick starts exactly one maturity sparkle")
	if started.size() == 1:
		var effect := started[0] as ForkedBirchMaturitySparkle
		_check(effect.get_parent() == view.get_child(0)
			and int(effect.get("active_glint_count")) > 0,
			"the cue is a visible visual child of the loaded Birch")
		var authored_effect := definition.maturity_sparkle_scene.instantiate() as ForkedBirchMaturitySparkle
		_check(effect.mature_foliage_points == authored_effect.mature_foliage_points,
			"Birch keeps its existing authored foliage points when no bake override is present")
		authored_effect.free()
		effect.connect("finished", Callable(self, "_on_sparkle_finished"))
	view.observe_world_tick(220)
	world.world_clock_tick = 221
	view.observe_world_tick(221)
	_check(started.size() == 1,
		"a duplicate or later observed tick never repeats the maturity shower")
	if started.size() == 1:
		var effect := started[0]
		effect.call("_process", float(effect.get("total_duration_seconds")) + 0.05)
		_check(int(effect.get("active_glint_count")) == 0 and effect.is_queued_for_deletion(),
			"all glints wink out and the one-shot effect frees itself after its bounded fall")
		_check(_finished_sparkle_count == 1,
			"the effect reports one completion after the falling glints finish")
	_check(world.world_clock_tick == 221,
		"the presentation cue does not advance or replace the shared world clock")
	view.queue_free()
	world.queue_free()
	await process_frame


func _check_baked_sparkle_points_override(definition: ColonyPlaceableDefinition) -> void:
	var growth_mesh := definition.growth_mesh.duplicate(true) as ArrayMesh
	var sampled_points := PackedVector3Array([Vector3(1.25, 6.5, -0.75), Vector3(-2.0, 7.25, 1.5)])
	growth_mesh.set_meta("maturity_sparkle_points", sampled_points)
	var test_definition := definition.duplicate(true) as ColonyPlaceableDefinition
	test_definition.growth_mesh = growth_mesh
	var world := ColonyWorld.new()
	_check(world.configure(ColonySaveStore.new("")),
		"the baked-point override regression creates an isolated world clock")
	world.world_clock_tick = 219
	root.add_child(world)
	var placement := {"object_id": "maturity-sparkle-baked-points", "planted_tick": 100}
	var view := ColonyPlacementView.new()
	_check(view.populate(placement, test_definition, world.world_clock_tick),
		"a growth definition with sampled canopy points creates the same placeable view")
	root.add_child(view)
	await physics_frame
	view.bind_world_clock(world)
	var started: Array[Node3D] = []
	view.maturity_sparkle_started.connect(func(effect: Node3D) -> void: started.append(effect))
	world.world_clock_tick = 220
	view.observe_world_tick(220)
	_check(started.size() == 1
		and (started[0] as ForkedBirchMaturitySparkle).mature_foliage_points == sampled_points,
		"the effect uses baked, offline-sampled canopy points when metadata is available")
	view.queue_free()
	world.queue_free()
	await process_frame


func _check_maturity_sparkle_suppression(definition: ColonyPlaceableDefinition) -> void:
	var world := ColonyWorld.new()
	_check(world.configure(ColonySaveStore.new("")),
		"the suppression regression creates an initial/rejoin clock")
	world.world_clock_tick = 219
	root.add_child(world)
	var placement := {"object_id": "maturity-sparkle-rejoin", "planted_tick": 100}
	var view := ColonyPlacementView.new()
	_check(view.populate(placement, definition, world.world_clock_tick),
		"a rejoining Birch is reconstructed from its saved planting tick")
	root.add_child(view)
	await physics_frame
	view.bind_world_clock(world)
	var started: Array[Node3D] = []
	view.maturity_sparkle_started.connect(func(effect: Node3D) -> void: started.append(effect))
	view.observe_world_tick(220, false)
	view.observe_world_tick(221, true)
	_check(started.is_empty(),
		"a reconnect snapshot crossing maturity resolves quietly and cannot replay later")
	view.queue_free()
	world.queue_free()
	await process_frame

	var mature_world := ColonyWorld.new()
	_check(mature_world.configure(ColonySaveStore.new("")),
		"an already mature save can bind a world clock")
	mature_world.world_clock_tick = 220
	root.add_child(mature_world)
	var mature_view := ColonyPlacementView.new()
	_check(mature_view.populate(placement, definition, mature_world.world_clock_tick),
		"a chunk re-entering after unloaded growth loads its mature Birch")
	root.add_child(mature_view)
	await physics_frame
	mature_view.bind_world_clock(mature_world)
	var mature_started: Array[Node3D] = []
	mature_view.maturity_sparkle_started.connect(
		func(effect: Node3D) -> void: mature_started.append(effect))
	mature_world.world_clock_tick = 221
	mature_view.observe_world_tick(221, true)
	_check(mature_started.is_empty(),
		"opening or re-entering a chunk with an already mature Birch stays quiet")
	mature_view.queue_free()
	mature_world.queue_free()
	await process_frame


func _on_sparkle_finished() -> void:
	_finished_sparkle_count += 1


func _phase_index(phases: PackedFloat32Array, target: float) -> int:
	for index in range(phases.size()):
		if is_equal_approx(float(phases[index]), target):
			return index
	return -1


func _active_pose_weight_sum(mesh_instance: MeshInstance3D) -> float:
	var total := 0.0
	for index in range(mesh_instance.get_blend_shape_count()):
		total += mesh_instance.get_blend_shape_value(index)
	return total


func _nonzero_pose_count(mesh_instance: MeshInstance3D) -> int:
	var count := 0
	for index in range(mesh_instance.get_blend_shape_count()):
		if mesh_instance.get_blend_shape_value(index) > 0.00001:
			count += 1
	return count


func _refresh_and_check_trunk(
		collision: CollisionShape3D,
		base_radius: float,
		base_height: float,
		scale: float) -> bool:
	await process_frame
	await physics_frame
	var cylinder := collision.shape as CylinderShape3D
	return cylinder != null \
		and is_equal_approx(cylinder.radius, base_radius * scale) \
		and is_equal_approx(cylinder.height, base_height * scale) \
		and is_equal_approx(collision.position.y, base_height * scale * 0.5)


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		printerr("FAIL: ", message)
	return condition


func _finish() -> void:
	print("COLONY_BIRCH_GROWTH: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
