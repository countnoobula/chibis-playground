extends SceneTree

const TERRAIN := preload("res://levels/first_steps/terrain/creek_terrain.tscn")
const PATCH := "res://levels/first_steps/terrain/creek_grass.scn"
const GRASS := preload("res://addons/simplegrasstextured/grass.gd")
const CENTER := Vector2(-21.0, -8.0)
const CUSHION_CENTER := Vector2(-20.72, -8.03)
const CUSHION_CLEARING := Vector2(0.61, 0.55)
const BELLFLOWER_CENTER := Vector2(-19.55, -8.30)


func _initialize() -> void:
	call_deferred("_build")


func _build() -> void:
	var camera := Camera3D.new()
	camera.position = Vector3(CENTER.x, 8.0, CENTER.y)
	root.add_child(camera)
	var terrain := TERRAIN.instantiate() as Terrain3D
	root.add_child(terrain)
	for tick in range(8):
		await physics_frame
	var grass := GRASS.new()
	grass.name = "CreekGrass"
	grass.collision_mask = 1
	grass.scale_h = 0.48
	grass.scale_w = 0.62
	grass.interactive_level_xz = 3.0
	grass.interactive_level_y = 0.45
	grass.albedo = Color(0.71, 0.83, 0.53)
	grass.interactive = false
	var random := RandomNumberGenerator.new()
	random.seed = 1771
	var transforms: Array[Transform3D] = []
	var min_y := INF
	var max_y := -INF
	var space := terrain.get_world_3d().direct_space_state
	for j in range(19):
		for i in range(25):
			var x := CENTER.x + (float(i) + random.randf()) * 4.0 / 25.0 - 2.0
			var z := CENTER.y + (float(j) + random.randf()) * 3.0 / 19.0 - 1.5
			var seed_scale := random.randf_range(0.83, 1.19)
			var seed_rotation := random.randf_range(0.0, TAU)
			var site := Vector2(x, z)
			if ((site - CUSHION_CENTER) / CUSHION_CLEARING).length_squared() < 1.0 \
					or site.distance_squared_to(BELLFLOWER_CENTER) < 0.055:
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				Vector3(x, 12.0, z), Vector3(x, -1.0, z), 1))
			if hit.is_empty() or (hit.collider != terrain and hit.collider.get_parent() != terrain):
				continue
			var point: Vector3 = hit.position
			min_y = minf(min_y, point.y)
			max_y = maxf(max_y, point.y)
			transforms.append(grass.eval_grass_transform(point, Vector3.UP,
				Vector3.ONE * seed_scale, seed_rotation))
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = grass._default_mesh
	mesh.instance_count = transforms.size()
	for i in transforms.size():
		mesh.set_instance_transform(i, transforms[i])
	grass.multimesh = mesh
	grass.baked_height_map = grass._create_height_map_image(false)
	var packed := PackedScene.new()
	var error := packed.pack(grass)
	if error == OK:
		error = ResourceSaver.save(packed, PATCH)
	print("PATCH %d tufts, terrain Y %.3f to %.3f, bake %s, result %s" % [
		transforms.size(), min_y, max_y, grass.baked_height_map.get_size(), error_string(error)])
	grass.free()
	quit(0 if error == OK and transforms.size() > 0 else 1)
