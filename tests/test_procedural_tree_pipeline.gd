extends SceneTree

const TREE_SCENE := "res://features/trees/procedural/procedural_tree.tscn"
const BAKES := "res://features/trees/procedural/baked/"
const ROOFTOP := "res://levels/rooftop_gym/rooftop_parkour_gym.tscn"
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


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-dir="):
			_capture_dir = argument.trim_prefix("--capture-dir=")
	_check_native_bakes()
	_check_scene_builder_entry()
	var rooftop := await _open_rooftop()
	var tree_scene := load(TREE_SCENE) as PackedScene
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
	if not _check(database != null and database.has_item("Gameplay", "Procedural Tree - Forked Birch"),
			"Scene Builder indexes the procedural birch as a gameplay item"):
		return
	var entry := database.get_item("Gameplay", "Procedural Tree - Forked Birch")
	var id := ResourceUID.text_to_id(entry.get("uid", ""))
	_check(ResourceUID.has_id(id) and ResourceUID.get_id_path(id) == TREE_SCENE,
		"the catalog UID resolves to the shared tree scene")


func _open_rooftop() -> Node3D:
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(entry) != OK:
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
	var tree := _place(tree_scene, rooftop, "forked_birch_11_mature", origin)
	var runner := rooftop.get_node_or_null("ChibiRunner") as ParkourController
	await physics_frame
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(origin + Vector3(-1.5, 0.5, 0), origin + Vector3(1.5, 0.5, 0), 1)
	var collider: Variant = rooftop.get_world_3d().direct_space_state.intersect_ray(ray).get("collider")
	_check(collider == tree, "the placed tree's trunk has active physics collision")
	if runner != null:
		runner.global_position = origin + Vector3(-1.5, 0.1, 0)
		runner.velocity = Vector3.ZERO
		var hit := runner.move_and_collide(Vector3(3.0, 0, 0), true)
		_check(hit != null and hit.get_collider() == tree, "Chibi's playable capsule stops at the tree trunk")
		runner.global_position = origin + Vector3(-1.5, 0.1, 0.8)
		var around := runner.move_and_collide(Vector3(3.0, 0, 0), true)
		_check(around == null, "Chibi has open clearance beside the trunk")
	_check(tree.has_method("set_season") and tree.has_method("set_wind_preview"),
		"the placed scene provides independent season and wind controls")
	var sapling := _place(tree_scene, rooftop, "forked_birch_11_sapling", origin + Vector3(4, 0, 0))
	var trunk := tree.get_node("TrunkCollision") as CollisionShape3D
	var young_trunk := sapling.get_node("TrunkCollision") as CollisionShape3D
	_check((trunk.shape as CylinderShape3D).height > (young_trunk.shape as CylinderShape3D).height,
		"stage collision keeps each tree's size independent")
	sapling.queue_free()
	var fir := _place(tree_scene, rooftop, "woodland_fir_11_mature", origin + Vector3(8, 0, 0))
	var leaves := (tree.get_node("TreeMesh") as MeshInstance3D).get_surface_override_material(1) as ShaderMaterial
	var needles := (fir.get_node("TreeMesh") as MeshInstance3D).get_surface_override_material(1) as ShaderMaterial
	tree.call("set_season", &"winter")
	fir.call("set_season", &"winter")
	_check(not leaves.get_shader_parameter("foliage_visible") and needles.get_shader_parameter("foliage_visible"),
		"winter clears deciduous foliage and keeps evergreen needles")
	fir.queue_free()
	tree.call("set_season", &"summer")
	tree.call("set_wind_preview", 0.0)
	_check(is_zero_approx(float(leaves.get_shader_parameter("wind_amplitude"))),
		"calm preview sets the placed foliage amplitude to zero")
	await process_frame
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	if DirAccess.make_dir_recursive_absolute(_capture_dir) != OK:
		_check(false, "capture directory could be created")
		return
	var camera := Camera3D.new()
	rooftop.add_child(camera)
	camera.global_position = origin + Vector3(8.0, 4.7, 14.0)
	camera.look_at(origin + Vector3(0, 2.4, 0))
	camera.make_current()
	tree.call("set_wind_preview", 0.0)
	await _capture("birch-summer-calm.png")
	tree.call("set_wind_preview", 2.0)
	await create_timer(0.2).timeout
	await _capture("birch-summer-gust.png")
	tree.call("set_season", &"autumn")
	await _capture("birch-autumn.png")
	tree.call("set_season", &"winter")
	await _capture("birch-winter.png")
	tree.queue_free()
	var gallery := Node3D.new()
	rooftop.add_child(gallery)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 19.0
	camera.global_position = origin + Vector3(0, 6.5, 26)
	camera.look_at(origin + Vector3(0, 3.5, 0))
	_place(tree_scene, gallery, "forked_birch_11_sapling", origin + Vector3(-9, 0, 0))
	_place(tree_scene, gallery, "forked_birch_11_young", origin)
	_place(tree_scene, gallery, "forked_birch_11_mature", origin + Vector3(9, 0, 0))
	await _capture("birch-growth.png")
	gallery.queue_free()
	await process_frame
	gallery = Node3D.new()
	rooftop.add_child(gallery)
	_place(tree_scene, gallery, "forked_birch_11_mature", origin + Vector3(-10, 0, 0))
	_place(tree_scene, gallery, "forked_birch_29_mature", origin)
	_place(tree_scene, gallery, "forked_birch_47_mature", origin + Vector3(10, 0, 0))
	await _capture("birch-seeds.png")
	gallery.queue_free()
	await process_frame
	gallery = Node3D.new()
	rooftop.add_child(gallery)
	_place(tree_scene, gallery, "forked_birch_11_mature", origin + Vector3(-10, 0, 0))
	_place(tree_scene, gallery, "hollow_oak_11_mature", origin)
	_place(tree_scene, gallery, "woodland_fir_11_mature", origin + Vector3(10, 0, 0))
	await _capture("tree-species.png")
	gallery.queue_free()
	await process_frame
	for index in range(3):
		var species: String = ["forked_birch", "hollow_oak", "woodland_fir"][index]
		var reference_path := "res://assets/environment/woodland/valley_trees/approved/" + species + ".glb"
		var reference := load(reference_path) as PackedScene
		var reference_tree := reference.instantiate() as Node3D
		rooftop.add_child(reference_tree)
		reference_tree.global_position = origin + Vector3((index - 1) * 10.0, 0, 0)
	await _capture("approved-tree-species.png")


func _place(scene: PackedScene, parent: Node3D, variant: String, position: Vector3) -> Node3D:
	var tree := scene.instantiate() as Node3D
	tree.set("baked_mesh", _meshes[variant])
	parent.add_child(tree)
	tree.global_position = position
	return tree


func _capture(filename: String) -> void:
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
