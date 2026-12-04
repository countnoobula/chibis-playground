extends SceneTree

const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const CELL := Vector2i.ZERO
const EXPECTED_SPECIES_COUNTS := {
	"forked_birch": 2,
	"woodland_fir": 2,
	"berry_rowan": 2,
	"tiered_hazel": 2,
	"hollow_oak": 1,
	"broad_elder": 1,
	"leaning_creek_tree": 1,
	"weeping_willow": 1,
}
const ROOT_X_MIN := 49.0
const ROOT_X_MAX := 61.5
const ROOT_Z_MIN := 1.0
const ROOT_Z_MAX := 31.0
const ROOT_BOUND_TOLERANCE := 0.05
const WALK_LANE_CENTER_X := 56.0
const MIN_WALK_LANE_TRUNK_CLEARANCE_M := 1.5

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProjectSettings.set_setting("chibi/colony/save_path_override", "")
	# Keep parallel baseline/current probes from competing for the default LAN port.
	ProjectSettings.set_setting("chibi/lan/port", 20000 + OS.get_process_id() % 40000)
	var level := (load(VALLEY) as PackedScene).instantiate() as FirstStepsValleyController
	root.add_child(level)
	if not _check(await level.ensure_streamed_cell_ready(CELL), "normal Valley streams the mixed grove's cell"):
		quit(1)
		return
	var grove := level.get_streamed_chunk(CELL).get_node_or_null("FirstStepsMixedGrove") as Node3D
	if not _check(grove != null, "the mixed grove remains at its streamed clearing path"):
		quit(1)
		return
	# Reuse the fixed camera views on an isolated checkout with a different grove layout.
	var capture_only := _has_argument("--grove-capture-only")
	if not capture_only:
		_check_grove_structure(grove, level.get_node("CreekTerrain") as Terrain3D)
	var capture_directory := _argument_value("--grove-capture=")
	if not capture_directory.is_empty():
		if DisplayServer.get_name() == "headless":
			_check(false, "fixed Grove views require a rendering display")
		else:
			await _capture_views(level, capture_directory)
	level.queue_free()
	await process_frame
	quit(0 if _failures == 0 else 1)


func _check_grove_structure(grove: Node3D, terrain: Terrain3D) -> void:
	var tree_children: Array[Node] = []
	for child: Node in grove.get_children():
		if child is ProceduralTree3D:
			tree_children.append(child)
	_check(tree_children.size() == 12,
		"the streamed grove root contains exactly 12 independent ProceduralTree3D instances")
	_check(not _contains_editor_terrain_context(grove), "editor terrain placement context is absent from the runtime grove")
	if terrain == null:
		_check(false, "Valley terrain is available for root and collision checks")
		return

	var species_counts: Dictionary = {}
	var all_bakes_match := true
	var roots_inside_legacy_footprint := true
	var roots_grounded := true
	var every_trunk_reachable := true
	var minimum_lane_clearance := INF
	for child: Node in tree_children:
		var tree := child as ProceduralTree3D
		if tree == null:
			all_bakes_match = false
			roots_inside_legacy_footprint = false
			roots_grounded = false
			every_trunk_reachable = false
			continue
		var mesh_instance := tree.get_node_or_null("TreeMesh") as MeshInstance3D
		var baked_species := _species_id(tree.baked_mesh)
		var visible_species := _species_id(mesh_instance.mesh if mesh_instance != null else null)
		all_bakes_match = all_bakes_match and tree.baked_mesh != null \
			and mesh_instance != null and mesh_instance.mesh == tree.baked_mesh \
			and not baked_species.is_empty() and baked_species == visible_species
		if not baked_species.is_empty():
			species_counts[baked_species] = int(species_counts.get(baked_species, 0)) + 1

		var root_local := grove.to_local(tree.global_position)
		roots_inside_legacy_footprint = roots_inside_legacy_footprint \
			and root_local.x >= ROOT_X_MIN - ROOT_BOUND_TOLERANCE \
			and root_local.x <= ROOT_X_MAX + ROOT_BOUND_TOLERANCE \
			and root_local.z >= ROOT_Z_MIN - ROOT_BOUND_TOLERANCE \
			and root_local.z <= ROOT_Z_MAX + ROOT_BOUND_TOLERANCE
		var terrain_height := terrain.data.get_height(tree.global_position)
		roots_grounded = roots_grounded and is_finite(terrain_height) \
			and absf(terrain_height - tree.global_position.y) < 0.12

		var trunk := tree.get_node_or_null("TrunkCollision") as CollisionShape3D
		var collision_ready := trunk != null and trunk.shape is CylinderShape3D \
			and not trunk.disabled and (tree.collision_layer & 1) != 0
		if collision_ready:
			var trunk_shape := trunk.shape as CylinderShape3D
			var trunk_radius := trunk_shape.radius * tree.global_basis.x.length()
			minimum_lane_clearance = minf(minimum_lane_clearance,
				absf(root_local.x - WALK_LANE_CENTER_X) - trunk_radius)
		every_trunk_reachable = every_trunk_reachable and collision_ready \
			and _hits_tree_trunk(tree.global_position, tree)

	_check(species_counts == EXPECTED_SPECIES_COUNTS,
		"the grove contains all eight woodland species at the authored 2/2/2/2/1/1/1/1 counts")
	_check(all_bakes_match, "each tree displays its own native bake and the bake identifies the tree species")
	_check(roots_inside_legacy_footprint, "all tree roots remain inside the original clearing footprint")
	_check(roots_grounded, "each individual root matches its Terrain3D height")
	_check(every_trunk_reachable, "each individual tree has reachable, terrain-aligned trunk collision")
	_check(minimum_lane_clearance >= MIN_WALK_LANE_TRUNK_CLEARANCE_M,
		"the central walking lane keeps at least 1.5 m of clearance from every trunk")
	print("GROVE_STRUCTURE: %d trees, %d species, %d independent bodies, %d trunk shapes" % [
		tree_children.size(), species_counts.size(), tree_children.size(), tree_children.size(),
	])


func _species_id(mesh: Mesh) -> String:
	if mesh == null:
		return ""
	return String(mesh.get_meta("species_id", ""))


func _contains_editor_terrain_context(node: Node) -> bool:
	for child: Node in node.get_children():
		if child.name == "ValleyTerrainEditorContext" or child is Terrain3D:
			return true
		if _contains_editor_terrain_context(child):
			return true
	return false


func _hits_tree_trunk(position: Vector3, tree: ProceduralTree3D) -> bool:
	var height := position + Vector3.UP * 0.75
	var ray := PhysicsRayQueryParameters3D.create(height + Vector3.LEFT, height + Vector3.RIGHT, 1)
	return tree.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == tree


func _capture_views(level: FirstStepsValleyController, directory: String) -> void:
	var camera := Camera3D.new()
	camera.name = "GroveRegressionCamera"
	root.add_child(camera)
	camera.fov = 57.0
	var overview_stats := await _sample_view(
		camera,
		"overview",
		Vector3(29, 28, 43),
		Vector3(54, 8, 16),
		directory,
		"grove-overview.png"
	)
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	var eye_ground := terrain.data.get_height(Vector3(45, 0, 28))
	if not _check(is_finite(eye_ground), "the eye-level camera stand has valid terrain height"):
		return
	var eye_stats := await _sample_view(
		camera,
		"chibi-eye",
		Vector3(45, eye_ground + 1.6, 28),
		Vector3(55, 8, 16),
		directory,
		"grove-chibi-eye.png"
	)
	print("GROVE_RENDER %s / %s @ %dx%d" % [
		RenderingServer.get_current_rendering_method(),
		RenderingServer.get_current_rendering_driver_name(),
		root.size.x,
		root.size.y,
	])
	print("GROVE_VIEW overview: %s" % overview_stats)
	print("GROVE_VIEW chibi-eye: %s" % eye_stats)


func _sample_view(
	camera: Camera3D,
	view_name: String,
	position: Vector3,
	target: Vector3,
	directory: String,
	filename: String
) -> Dictionary:
	camera.global_position = position
	camera.look_at(target, Vector3.UP)
	camera.make_current()
	for frame in range(10):
		await RenderingServer.frame_post_draw
	var stats := {
		"draw_calls": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objects": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		"primitives": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
	}
	DirAccess.make_dir_recursive_absolute(directory)
	var image := root.get_texture().get_image()
	_check(image.save_png(directory.path_join(filename)) == OK, "captured Grove %s view" % view_name)
	return stats


func _argument_value(prefix: String) -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with(prefix):
			return argument.trim_prefix(prefix)
	return ""


func _has_argument(value: String) -> bool:
	return value in OS.get_cmdline_user_args()


func _check(condition: bool, description: String) -> bool:
	print("PASS: " if condition else "FAIL: ", description)
	if not condition:
		_failures += 1
	return condition
