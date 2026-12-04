extends SceneTree

const TREE_SCENE := "res://features/trees/procedural/procedural_tree.tscn"
const BAKES := "res://features/trees/procedural/baked/"
const ROOFTOP := "res://levels/rooftop_gym/rooftop_parkour_gym.tscn"
const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const PLACEMENT_ACTION := preload("res://addons/scene_builder/scene_builder_placement.gd")
const VARIANTS := [
	"forked_birch_11_sapling", "forked_birch_11_young", "forked_birch_11_mature",
	"forked_birch_29_mature", "forked_birch_47_mature",
	"hollow_oak_11_mature", "woodland_fir_11_mature",
	"berry_rowan_11_mature", "broad_elder_11_mature", "leaning_creek_tree_11_mature",
	"tiered_hazel_11_mature", "weeping_willow_11_mature",
]

var _failures := 0
var _checks := 0
var _meshes: Dictionary[String, ArrayMesh] = {}
var _capture_dir := ""
var _capture_no_hud := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_capture_dir = argument.trim_prefix("--capture-dir=")
		elif argument == "--capture-no-hud":
			_capture_no_hud = true
	_check_native_bakes()
	_check_scene_builder_entry()
	var tree_scene := load(TREE_SCENE) as PackedScene
	if tree_scene != null:
		_check_scene_builder_age_preview(tree_scene)
		_check_age_preview_save_reload(tree_scene)
		await _check_colony_birch_age_override(tree_scene)
	var rooftop := await _open_rooftop()
	_check(rooftop != null and tree_scene != null, "Title and Atlas launch Rooftop and the tree scene loads")
	if rooftop != null and tree_scene != null and _meshes.size() == VARIANTS.size():
		await _exercise_fixture(rooftop, tree_scene)
	print("PROCEDURAL_TREE_PIPELINE %s: %d checks, %d failures" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check_native_bakes() -> void:
	for id: String in VARIANTS:
		var baked := load(BAKES + id + ".res") as ArrayMesh
		if not _check(baked != null and baked.get_surface_count() == 2, id + " has native wood and foliage surfaces"):
			continue
		_meshes[id] = baked
		var bounds := baked.get_aabb()
		var radius := float(baked.get_meta("trunk_radius_m", 0.0))
		var wood := baked.surface_get_arrays(0)
		var leaves := baked.surface_get_arrays(1)
		_check(absf(bounds.position.y) < maxf(0.2, radius) and bounds.size.y > 0.4
			and radius > 0.0
			and float(baked.get_meta("trunk_height_m", 0.0)) > 0.0,
			id + " stays rooted and carries stage collision metadata")
		_check(wood[Mesh.ARRAY_NORMAL] is PackedVector3Array and wood[Mesh.ARRAY_TEX_UV] is PackedVector2Array
			and leaves[Mesh.ARRAY_NORMAL] is PackedVector3Array and leaves[Mesh.ARRAY_COLOR] is PackedColorArray,
			id + " bakes normals, wood UVs, and foliage colors")
	if _meshes.size() != VARIANTS.size():
		return
	var sapling: ArrayMesh = _meshes["forked_birch_11_sapling"]
	var young: ArrayMesh = _meshes["forked_birch_11_young"]
	var mature: ArrayMesh = _meshes["forked_birch_11_mature"]
	_check(sapling.get_aabb().size.y < young.get_aabb().size.y and young.get_aabb().size.y < mature.get_aabb().size.y,
		"the same birch seed grows through three native stages")
	var seed_hashes := {}
	for seed in [11, 29, 47]:
		var variant: ArrayMesh = _meshes["forked_birch_%d_mature" % seed]
		seed_hashes[hash(variant.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])] = true
	_check(seed_hashes.size() == 3, "the three mature birch seeds vary in geometry")
	var oak: ArrayMesh = _meshes["hollow_oak_11_mature"]
	var fir: ArrayMesh = _meshes["woodland_fir_11_mature"]
	_check(oak.get_aabb().size.x > fir.get_aabb().size.x, "oak's crown spans wider than the fir")
	var mature_shapes := {}
	for id: String in VARIANTS:
		if id.ends_with("_11_mature"):
			var mature_mesh := _meshes[id]
			mature_shapes[hash(mature_mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX])] = true
	_check(mature_shapes.size() == 8, "the eight species have distinct mature crown geometry")
	var rowan := _meshes["berry_rowan_11_mature"]
	_check(rowan.has_meta("fruit_palette") and not (rowan.get_meta("fruit_palette") as Array).is_empty(),
		"Berry Rowan preserves its fruit palette in the native mesh")


func _check_scene_builder_entry() -> void:
	var database := load("res://Data/scene_builder/scene_builder_database.tres") as SceneBuilderDatabase
	const SPECIES_SCENE := "res://features/trees/procedural/species/forked_birch.tscn"
	if not _check(database != null and database.has_item("Procedural Trees", "Forked Birch"),
			"Scene Builder indexes Forked Birch in the shared species collection"):
		return
	var entry := database.get_item("Procedural Trees", "Forked Birch")
	var id := ResourceUID.text_to_id(entry.get("uid", ""))
	_check(ResourceUID.has_id(id) and ResourceUID.get_id_path(id) == SPECIES_SCENE,
		"the catalog UID resolves to the shared Forked Birch species scene")


func _check_scene_builder_age_preview(tree_scene: PackedScene) -> void:
	var preview := tree_scene.instantiate() as ProceduralTree3D
	if not _check(preview != null, "Scene Builder tree can be instantiated for Inspector preview"):
		return
	var age_property_found := false
	for property: Dictionary in preview.get_property_list():
		if StringName(property.get("name", "")) == &"birch_age_preview":
			age_property_found = true
			break
	_check(age_property_found, "the tree Inspector exposes baked birch age choices")
	_check(preview.birch_age_preview == "Use Baked Mesh"
		and preview.baked_mesh == _meshes.get("forked_birch_29_mature"),
		"the default preview preserves the catalog's seed 29 baked mesh")
	preview.free()


func _check_age_preview_save_reload(tree_scene: PackedScene) -> void:
	var preview := tree_scene.instantiate() as ProceduralTree3D
	if not _check(preview != null, "a disposable tree scene is available for age preview persistence"):
		return
	var tree_mesh := preview.get_node("TreeMesh") as MeshInstance3D
	preview.baked_mesh = _meshes["hollow_oak_11_mature"]
	preview.birch_age_preview = "Sapling"
	_check(preview.baked_mesh == _meshes["hollow_oak_11_mature"]
		and tree_mesh.mesh == _meshes["forked_birch_11_sapling"]
		and preview.stage == "sapling",
		"a birch age preview leaves the baked mesh override intact while showing a sapling")
	preview.birch_age_preview = "Use Baked Mesh"
	_check(tree_mesh.mesh == _meshes["hollow_oak_11_mature"] and preview.stage == "mature",
		"Use Baked Mesh restores the selected oak override")
	preview.free()

	var disposable_scene := Node3D.new()
	disposable_scene.name = "DisposableTreePreviewScene"
	root.add_child(disposable_scene)
	var placed_tree := tree_scene.instantiate() as ProceduralTree3D
	placed_tree.name = "ProceduralTreePreview"
	placed_tree.baked_mesh = _meshes["forked_birch_29_mature"]
	placed_tree.birch_age_preview = "Young"
	var placed_transform := Transform3D(
		Basis(Vector3.UP, deg_to_rad(37.0)).scaled(Vector3.ONE * 1.08),
		Vector3(2.0, 0.1, -3.0))
	var undo_redo := UndoRedo.new()
	PLACEMENT_ACTION.commit_item_placement(undo_redo, disposable_scene, disposable_scene,
		placed_tree, placed_transform)
	_check(placed_tree.get_parent() == disposable_scene and placed_tree.owner == disposable_scene
		and placed_tree.global_transform.is_equal_approx(placed_transform)
		and (placed_tree.get_node("TreeMesh") as MeshInstance3D).mesh == _meshes["forked_birch_11_young"],
		"Scene Builder commit places the selected age under the scene owner at its full transform")
	var undo_succeeded := undo_redo.undo()
	_check(undo_succeeded and placed_tree.get_parent() == null and placed_tree.owner == null,
		"Scene Builder undo removes the disposable tree and clears ownership")
	var redo_succeeded := undo_redo.redo()
	_check(redo_succeeded and placed_tree.get_parent() == disposable_scene
		and placed_tree.owner == disposable_scene
		and placed_tree.global_transform.is_equal_approx(placed_transform),
		"Scene Builder redo restores the selected tree at the same transform")

	var packed := PackedScene.new()
	var pack_error := packed.pack(disposable_scene)
	var save_path := "user://procedural-tree-preview-%d.tscn" % OS.get_process_id()
	var save_error := ResourceSaver.save(packed, save_path) if pack_error == OK else ERR_INVALID_DATA
	var saved_scene := ResourceLoader.load(save_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene \
		if save_error == OK else null
	var reopened_scene := saved_scene.instantiate() as Node3D if saved_scene != null else null
	if reopened_scene != null:
		root.add_child(reopened_scene)
		await process_frame
		var reopened := reopened_scene.get_node_or_null("ProceduralTreePreview") as ProceduralTree3D
		_check(reopened != null and reopened.birch_age_preview == "Young"
			and reopened.baked_mesh == _meshes["forked_birch_29_mature"]
			and reopened.owner == reopened_scene
			and reopened.global_transform.is_equal_approx(placed_transform)
			and (reopened.get_node("TreeMesh") as MeshInstance3D).mesh == _meshes["forked_birch_11_young"],
			"the placed preview reopens with ownership, transform, age, and original mesh override")
	else:
		_check(false, "the disposable Scene Builder placement scene saves and reopens")
	if reopened_scene != null:
		reopened_scene.free()
	undo_redo.clear_history()
	undo_redo.free()
	disposable_scene.free()
	await process_frame
	if save_error == OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))


func _check_colony_birch_age_override(tree_scene: PackedScene) -> void:
	var definition := load("res://features/colony/placeables/forked_birch.tres") as ColonyPlaceableDefinition
	var view_script := load("res://features/colony/colony_placement_view.gd") as Script
	if not _check(definition != null and view_script != null and definition.feature_scene == tree_scene,
		"the plantable birch definition still uses the shared procedural tree scene"):
		return
	var view := view_script.new() as Node3D
	var placement := {"object_id": "checkpoint-4-preview", "planted_tick": 240}
	var populated := bool(view.call("populate", placement, definition, 240))
	if not _check(populated, "the saved seed 11 planting record creates a tree view"):
		view.free()
		return
	root.add_child(view)
	await process_frame
	var tree := view.get_child(0) as ProceduralTree3D
	var growth_mesh_instance := tree.get_node("TreeMesh") as MeshInstance3D if tree != null else null
	var growth_phases: PackedFloat32Array = definition.growth_mesh.get_meta("growth_pose_parameters")
	var young_pose_index := -1
	for index in range(growth_phases.size()):
		if is_equal_approx(float(growth_phases[index]), 1.0):
			young_pose_index = index
			break
	_check(tree != null and tree.birch_age_preview == "Use Baked Mesh"
		and tree.has_growth_mesh() and tree.growth_phase == 0.0
		and growth_mesh_instance.mesh == definition.growth_mesh and tree.stage == "sapling",
		"a saved colony planting uses the continuous bake at its seed 11 sapling pose")
	view.call("refresh_age", 285)
	_check(growth_mesh_instance.mesh == definition.growth_mesh and tree.stage == "young"
		and young_pose_index >= 0
		and is_equal_approx(growth_mesh_instance.get_blend_shape_value(young_pose_index), 1.0),
		"the colony age refresh selects the authored young pose")
	view.call("refresh_age", 360)
	_check(growth_mesh_instance.mesh == definition.growth_mesh and tree.stage == "mature"
		and _active_growth_pose_weight_sum(growth_mesh_instance) == 0.0,
		"the colony age refresh restores the mature base pose")
	view.queue_free()
	await process_frame


func _active_growth_pose_weight_sum(mesh_instance: MeshInstance3D) -> float:
	var total := 0.0
	for index in range(mesh_instance.get_blend_shape_count()):
		total += mesh_instance.get_blend_shape_value(index)
	return total


func _open_rooftop() -> Node3D:
	if change_scene_to_file(TITLE_SCENE_PATH) != OK:
		return null
	await scene_changed
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var atlas := current_scene.get_node_or_null("AtlasPreview")
	if atlas == null:
		return null
	atlas.call("_on_pin_activated", &"rooftop_gym")
	var launch := atlas.get_node_or_null("DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	var deadline := Time.get_ticks_msec() + 10_000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if (current_scene != null and current_scene.scene_file_path == ROOFTOP
				and root.get_node_or_null("AtlasCloudTransition") == null):
			return current_scene as Node3D
	return null


func _exercise_fixture(rooftop: Node3D, tree_scene: PackedScene) -> void:
	var origin := Vector3(1.0, 0.0, 23.0)
	var capture_origin := Vector3(-11.0, 0.0, 13.0)
	var tree := _place(tree_scene, rooftop, "forked_birch_11_mature", origin)
	var runner := rooftop.get_node_or_null("ChibiRunner") as ParkourController
	await physics_frame
	await physics_frame
	for variant: String in [
		"forked_birch_11_sapling", "forked_birch_11_young", "forked_birch_11_mature",
		"hollow_oak_11_mature", "woodland_fir_11_mature",
	]:
		tree.baked_mesh = _meshes[variant]
		await physics_frame
		await physics_frame
		var baked := _meshes[variant]
		var trunk := tree.get_node("TrunkCollision") as CollisionShape3D
		var cylinder := trunk.shape as CylinderShape3D
		var expected_radius := float(baked.get_meta("trunk_radius_m", 0.0))
		var expected_height := float(baked.get_meta("trunk_height_m", 0.0))
		_check(is_equal_approx(cylinder.radius, expected_radius)
			and is_equal_approx(cylinder.height, expected_height),
			variant + " sizes its solid trunk shape from baked metadata")
		var ray_y := clampf(expected_height * 0.35, 0.08, 0.5)
		var ray := PhysicsRayQueryParameters3D.create(
			origin + Vector3(-1.5, ray_y, 0), origin + Vector3(1.5, ray_y, 0), 1)
		var collider: Variant = rooftop.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
		_check(collider == tree, variant + " trunk answers a physics ray")
		if runner != null:
			runner.global_position = origin + Vector3(-1.5, 0.1, 0)
			runner.velocity = Vector3.ZERO
			var hit := runner.move_and_collide(Vector3(3.0, 0, 0), true)
			_check(hit != null and hit.get_collider() == tree,
				"Chibi stops at the " + variant + " trunk")
	tree.baked_mesh = _meshes["forked_birch_11_mature"]
	await physics_frame
	await physics_frame
	if runner != null:
		runner.global_position = origin + Vector3(-1.5, 0.1, 0.8)
		var around := runner.move_and_collide(Vector3(3.0, 0, 0), true)
		_check(around == null, "Chibi has open clearance beside the mature trunk")
	_check(tree.has_method("set_season") and tree.has_method("set_wind_preview"),
		"the placed scene provides independent season and wind controls")
	tree.birch_age_preview = "Sapling"
	_check(tree.baked_mesh == _meshes["forked_birch_11_mature"]
		and (tree.get_node("TreeMesh") as MeshInstance3D).mesh == _meshes["forked_birch_11_sapling"]
		and tree.stage == "sapling",
		"the Inspector age selector previews a sapling without replacing the baked mesh override")
	tree.birch_age_preview = "Young"
	_check((tree.get_node("TreeMesh") as MeshInstance3D).mesh == _meshes["forked_birch_11_young"]
		and tree.stage == "young", "the Inspector age selector previews the young bake")
	tree.birch_age_preview = "Mature"
	_check((tree.get_node("TreeMesh") as MeshInstance3D).mesh == _meshes["forked_birch_11_mature"]
		and tree.stage == "mature", "the Inspector age selector previews the mature bake")
	tree.birch_age_preview = "Use Baked Mesh"

	var autumn_tree := _place(tree_scene, rooftop, "forked_birch_11_young", origin + Vector3(5, 0, 0))
	var fir := _place(tree_scene, rooftop, "woodland_fir_11_mature", origin + Vector3(10, 0, 0))
	var leaves := _foliage_material(tree)
	var second_leaves := _foliage_material(autumn_tree)
	var needles := _foliage_material(fir)
	tree.set_season(&"autumn")
	_check(_material_color_matches(leaves, _meshes["forked_birch_11_mature"], "autumn")
		and bool(leaves.get_shader_parameter("foliage_visible")),
		"the birch applies its current autumn foliage palette")
	_check(_material_color_matches(second_leaves, _meshes["forked_birch_11_young"], "summer")
		and leaves != second_leaves,
		"season materials are per instance and an untouched young tree stays in summer")
	autumn_tree.set_season(&"autumn")
	fir.set_season(&"winter")
	tree.set_season(&"winter")
	_check(not bool(leaves.get_shader_parameter("foliage_visible"))
		and bool(needles.get_shader_parameter("foliage_visible")),
		"winter removes deciduous foliage and keeps evergreen fir needles")
	tree.set_season(&"summer")
	tree.set_wind_preview(0.0)
	autumn_tree.set_wind_preview(2.0)
	_check(is_zero_approx(float(leaves.get_shader_parameter("wind_amplitude")))
		and float(second_leaves.get_shader_parameter("wind_amplitude")) > 0.0,
		"calm and gust strengths remain independent between tree instances")
	autumn_tree.queue_free()
	fir.queue_free()
	await process_frame
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	if DirAccess.make_dir_recursive_absolute(_capture_dir) != OK:
		_check(false, "capture directory could be created")
		return
	# Keep capture-only trees on the open MainDeck, away from the south parapet;
	# the physics checks above deliberately retain their original origin.
	tree.global_position = capture_origin
	tree.reset_physics_interpolation()
	RenderingServer.global_shader_parameter_set(&"first_steps_breeze_phase", 0.73)
	_enable_fixed_wind_phase(tree)
	if _capture_no_hud:
		if runner != null:
			runner.visual_pivot.hide()
		var hidden_layers := 0
		for canvas_layer: CanvasLayer in rooftop.find_children("*", "CanvasLayer", true, false):
			canvas_layer.hide()
			hidden_layers += 1
		var all_hidden := true
		for canvas_layer: CanvasLayer in rooftop.find_children("*", "CanvasLayer", true, false):
			all_hidden = all_hidden and not canvas_layer.visible
		_check(hidden_layers > 0 and all_hidden,
			"--capture-no-hud hides the gameplay and expression CanvasLayer overlays")
	var camera := Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rooftop.add_child(camera)
	camera.make_current()
	tree.set_season(&"summer")
	tree.set_wind_preview(0.0)
	_aim_camera(camera, capture_origin + Vector3(0.0, 3.0, 10.0), capture_origin + Vector3(0.0, 2.7, 0.0))
	await _capture("birch-mature-front-calm.png")
	tree.set_wind_preview(2.0)
	await create_timer(0.2).timeout
	await _capture("birch-mature-front-gust.png")
	tree.call("set_season", &"autumn")
	await _capture("birch-autumn-front.png")
	tree.call("set_season", &"winter")
	await _capture("birch-winter-front.png")
	tree.call("set_season", &"summer")
	tree.set_wind_preview(0.0)
	_aim_camera(camera, capture_origin + Vector3(6.0, 3.5, 8.0), capture_origin + Vector3(0.0, 2.7, 0.0))
	await _capture("birch-mature-three-quarter.png")
	_aim_camera(camera, capture_origin + Vector3(0.0, 1.45, 11.5), capture_origin + Vector3(0.0, 1.45, 0.0))
	await _capture("birch-mature-eye-level.png")
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 6.0
	_aim_camera(camera, capture_origin + Vector3(0.0, 2.6, 7.0), capture_origin + Vector3(0.0, 2.25, 0.0))
	await _capture("forked-birch-rooted-body-detail.png")
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	tree.queue_free()
	await process_frame
	var gallery := Node3D.new()
	rooftop.add_child(gallery)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var growth_bounds := AABB()
	var has_growth_bounds := false
	var growth_spacing := 10.0
	for index in 3:
		var age_variant: String = [
			"forked_birch_11_sapling", "forked_birch_11_young", "forked_birch_11_mature",
		][index]
		var growth_tree := _place(tree_scene, gallery, age_variant,
			capture_origin + Vector3((index - 1) * growth_spacing, 0, 0))
		_enable_fixed_wind_phase(growth_tree)
		var stage_bounds: AABB = _meshes[age_variant].get_aabb()
		stage_bounds.position += growth_tree.global_position
		growth_bounds = stage_bounds if not has_growth_bounds else growth_bounds.merge(stage_bounds)
		has_growth_bounds = true
	var growth_center := growth_bounds.get_center()
	var viewport_size: Vector2i = root.get_viewport().size
	var aspect_ratio := float(viewport_size.x) / maxf(1.0, float(viewport_size.y))
	camera.size = maxf(growth_bounds.size.y, growth_bounds.size.x / aspect_ratio) * 1.22
	_aim_camera(camera, growth_center + Vector3(0.0, 0.0, 12.0), growth_center)
	await _capture("birch-growth-front.png")
	gallery.queue_free()
	await process_frame
	gallery = Node3D.new()
	rooftop.add_child(gallery)
	for index in 3:
		var seed_variant: String = [
			"forked_birch_11_mature", "forked_birch_29_mature", "forked_birch_47_mature",
		][index]
		_enable_fixed_wind_phase(_place(tree_scene, gallery, seed_variant,
			capture_origin + Vector3((index - 1) * 7.0, 0, 0)))
	await _capture("birch-seeds-front.png")
	gallery.queue_free()
	await process_frame
	gallery = Node3D.new()
	rooftop.add_child(gallery)
	var species_spacing := 11.0
	var species_gallery_size := 26.0
	var species_camera_position := capture_origin + Vector3(0.0, 8.0, 12.0)
	var species_camera_target := capture_origin + Vector3(0.0, 3.5, 0.0)
	for index in 3:
		var species_variant: String = [
			"forked_birch_11_mature", "hollow_oak_11_mature", "woodland_fir_11_mature",
		][index]
		_enable_fixed_wind_phase(_place(tree_scene, gallery, species_variant,
			capture_origin + Vector3((index - 1) * species_spacing, 0, 0)))
	camera.size = species_gallery_size
	_aim_camera(camera, species_camera_position, species_camera_target)
	await _capture("tree-species-front.png")
	gallery.queue_free()
	await process_frame
	var oak := _place(tree_scene, rooftop, "hollow_oak_11_mature", capture_origin)
	_enable_fixed_wind_phase(oak)
	camera.size = 4.8
	_aim_camera(camera, capture_origin + Vector3(0.0, 0.78, 8.0), capture_origin + Vector3(0.0, 0.72, 0.0))
	await _capture("hollow-oak-hollow-front-detail.png")
	camera.size = 5.2
	_aim_camera(camera, capture_origin + Vector3(1.5, 1.15, 8.0), capture_origin + Vector3(0.0, 0.68, 0.0))
	await _capture("hollow-oak-hollow-oblique.png")
	camera.size = 6.0
	_aim_camera(camera, capture_origin + Vector3(0.0, 2.6, 7.0), capture_origin + Vector3(0.0, 2.25, 0.0))
	await _capture("hollow-oak-rooted-body-detail.png")
	oak.queue_free()
	await process_frame
	fir = _place(tree_scene, rooftop, "woodland_fir_11_mature", capture_origin)
	_enable_fixed_wind_phase(fir)
	fir.set_season(&"winter")
	fir.set_wind_preview(0.0)
	camera.size = 16.0
	_aim_camera(camera, capture_origin + Vector3(0.0, 9.0, 11.0), capture_origin + Vector3(0.0, 7.0, 0.0))
	await _capture("woodland-fir-winter-front.png")
	camera.size = 6.0
	_aim_camera(camera, capture_origin + Vector3(0.0, 2.6, 7.0), capture_origin + Vector3(0.0, 2.25, 0.0))
	await _capture("woodland-fir-rooted-body-detail.png")
	fir.queue_free()
	await process_frame
	var approved_oak_scene := load("res://assets/environment/woodland/valley_trees/approved/hollow_oak.glb") as PackedScene
	var approved_oak := approved_oak_scene.instantiate() as Node3D if approved_oak_scene != null else null
	if approved_oak != null:
		rooftop.add_child(approved_oak)
		approved_oak.global_position = capture_origin
		approved_oak.reset_physics_interpolation()
		camera.size = 4.8
		_aim_camera(camera, capture_origin + Vector3(0.0, 0.78, 8.0), capture_origin + Vector3(0.0, 0.72, 0.0))
		await _capture("approved-hollow-oak-hollow-front-detail.png")
		approved_oak.queue_free()
		await process_frame
	else:
		_check(false, "the approved Hollow Oak loads for a matched detail capture")
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = species_gallery_size
	_aim_camera(camera, species_camera_position, species_camera_target)
	for index in range(3):
		var species: String = ["forked_birch", "hollow_oak", "woodland_fir"][index]
		var reference_path := "res://assets/environment/woodland/valley_trees/approved/" + species + ".glb"
		var reference := load(reference_path) as PackedScene
		var reference_tree := reference.instantiate() as Node3D
		rooftop.add_child(reference_tree)
		reference_tree.global_position = capture_origin + Vector3((index - 1) * species_spacing, 0, 0)
		reference_tree.reset_physics_interpolation()
	await _capture("approved-tree-species-front.png")


func _foliage_material(tree: ProceduralTree3D) -> ShaderMaterial:
	var mesh_instance := tree.get_node("TreeMesh") as MeshInstance3D
	return mesh_instance.get_surface_override_material(1) as ShaderMaterial


func _material_color_matches(material: ShaderMaterial, mesh: ArrayMesh, season_id: String) -> bool:
	var palettes: Dictionary = mesh.get_meta("season_colors", {})
	var expected: Variant = palettes.get(season_id, null)
	if expected is String:
		expected = Color.html(expected)
	if not expected is Color:
		return false
	var actual: Color = material.get_shader_parameter("base_color")
	return actual.is_equal_approx(expected)


func _enable_fixed_wind_phase(tree: ProceduralTree3D) -> void:
	var foliage := _foliage_material(tree)
	if foliage != null:
		foliage.set_shader_parameter("use_ambient_wind_phase", true)


func _aim_camera(camera: Camera3D, position: Vector3, target: Vector3) -> void:
	camera.global_position = position
	camera.look_at(target, Vector3.UP)
	camera.reset_physics_interpolation()


func _place(scene: PackedScene, parent: Node3D, variant: String, position: Vector3) -> ProceduralTree3D:
	var tree := scene.instantiate() as ProceduralTree3D
	tree.set("baked_mesh", _meshes[variant])
	parent.add_child(tree)
	tree.global_position = position
	tree.reset_physics_interpolation()
	return tree


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	_check(image.save_png(_capture_dir.path_join(filename)) == OK, "saved " + filename)


func _check(passed: bool, label: String) -> bool:
	_checks += 1
	if passed:
		print("PASS: ", label)
	else:
		_failures += 1
		printerr("FAIL: ", label)
	return passed
