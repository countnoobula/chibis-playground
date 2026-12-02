extends SceneTree

## Offline generator for the fixed First Steps clearing grove.
## Run: godot --headless --path . --script res://tools/trees/build_first_steps_grove.gd
const TERRAIN_SCENE := "res://levels/first_steps/terrain/creek_terrain.tscn"
const OUTPUT_SCENE := "res://levels/first_steps/chunks/colony_clearing/first_steps_mixed_grove.tscn"
const SPECIES := [
	{"id": "forked_birch", "path": "res://features/trees/procedural/baked/forked_birch_11_mature.res"},
	{"id": "woodland_fir", "path": "res://features/trees/procedural/baked/woodland_fir_11_mature.res"},
	{"id": "berry_rowan", "path": "res://features/trees/procedural/baked/berry_rowan_11_mature.res"},
	{"id": "tiered_hazel", "path": "res://features/trees/procedural/baked/tiered_hazel_11_mature.res"},
	{"id": "hollow_oak", "path": "res://features/trees/procedural/baked/hollow_oak_11_mature.res"},
	{"id": "broad_elder", "path": "res://features/trees/procedural/baked/broad_elder_11_mature.res"},
	{"id": "leaning_creek_tree", "path": "res://features/trees/procedural/baked/leaning_creek_tree_11_mature.res"},
	{"id": "weeping_willow", "path": "res://features/trees/procedural/baked/weeping_willow_11_mature.res"},
]

# Fixed authored roots, uniform scales and yaw (radians), chunk-local x/z.
# The first eight preserve the initial layout; four common species get a
# second individual to form real MultiMesh batches.
const PLACEMENTS := [
	{"species": "forked_birch", "x": 49.0, "z": 26.0, "scale": 0.82, "yaw": 0.12},
	{"species": "woodland_fir", "x": 58.0, "z": 26.0, "scale": 0.82, "yaw": 1.15},
	{"species": "berry_rowan", "x": 49.5, "z": 17.0, "scale": 0.80, "yaw": 2.4},
	{"species": "tiered_hazel", "x": 58.5, "z": 17.0, "scale": 0.76, "yaw": 0.7},
	{"species": "hollow_oak", "x": 49.5, "z": 8.0, "scale": 0.62, "yaw": 2.8},
	{"species": "broad_elder", "x": 58.5, "z": 8.0, "scale": 0.62, "yaw": 1.6},
	{"species": "leaning_creek_tree", "x": 49.5, "z": 1.0, "scale": 0.74, "yaw": -0.3},
	{"species": "weeping_willow", "x": 58.0, "z": 1.0, "scale": 0.78, "yaw": 3.1},
	{"species": "forked_birch", "x": 53.8, "z": 31.0, "scale": 0.72, "yaw": 2.0},
	{"species": "woodland_fir", "x": 61.5, "z": 21.5, "scale": 0.70, "yaw": -0.6},
	{"species": "berry_rowan", "x": 54.2, "z": 12.0, "scale": 0.72, "yaw": 0.95},
	{"species": "tiered_hazel", "x": 61.5, "z": 3.0, "scale": 0.68, "yaw": 2.1},
]

func _initialize() -> void:
	call_deferred("_build")

func _build() -> void:
	var terrain_pack := load(TERRAIN_SCENE) as PackedScene
	assert(terrain_pack != null, "Missing First Steps terrain scene")
	var terrain := terrain_pack.instantiate() as Terrain3D
	root.add_child(terrain)
	await process_frame
	assert(terrain.data != null, "Terrain data must be ready before sampling grove roots")

	var root_node := Node3D.new()
	root_node.name = "FirstStepsMixedGrove"
	root_node.set_meta("grove_id", &"first_steps.mixed_grove.01")
	root_node.set_meta("species_count", SPECIES.size())
	root_node.set_meta("tree_count", PLACEMENTS.size())
	var batches := Node3D.new()
	batches.name = "SpeciesBatches"
	root_node.add_child(batches)
	batches.owner = root_node
	var collisions := StaticBody3D.new()
	collisions.name = "TrunkCollisions"
	root_node.add_child(collisions)
	collisions.owner = root_node

	var placements_by_id: Dictionary = {}
	for species: Dictionary in SPECIES:
		var mesh := load(species.path) as ArrayMesh
		assert(mesh != null, "Missing baked tree mesh: " + species.path)
		assert(String(mesh.get_meta("species_id")) == species.id, "Baked species metadata mismatch")
		placements_by_id[species.id] = []
	for placement: Dictionary in PLACEMENTS:
		var height := terrain.data.get_height(Vector3(placement.x, 0.0, placement.z))
		assert(is_finite(height), "No terrain height at authored grove root")
		var placed := placement.duplicate()
		placed["y"] = height
		(placements_by_id[placement.species] as Array).append(placed)

	for species: Dictionary in SPECIES:
		var id: String = species.id
		var mesh := load(species.path) as ArrayMesh
		var placements: Array = placements_by_id[id]
		if placements.is_empty():
			continue
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.mesh = mesh
		multimesh.instance_count = placements.size()
		var packed_transforms := PackedFloat32Array()
		var grove_bounds := AABB()
		var has_bounds := false
		for index in range(placements.size()):
			var placed: Dictionary = placements[index]
			var scale := float(placed.scale)
			var basis := Basis(Vector3.UP, float(placed.yaw)).scaled(Vector3.ONE * scale)
			var origin := Vector3(placed.x, placed.y, placed.z)
			# MultiMesh packs three transform rows, with origin as the fourth
			# component in each row (not one contiguous origin vector).
			packed_transforms.append_array(PackedFloat32Array([
				basis.x.x, basis.y.x, basis.z.x, origin.x,
				basis.x.y, basis.y.y, basis.z.y, origin.y,
				basis.x.z, basis.y.z, basis.z.z, origin.z,
			]))
			var transform := Transform3D(basis, origin)
			var source_aabb := mesh.get_aabb()
			for corner_index in range(8):
				var corner := Vector3(
					source_aabb.position.x if (corner_index & 1) == 0 else source_aabb.end.x,
					source_aabb.position.y if (corner_index & 2) == 0 else source_aabb.end.y,
					source_aabb.position.z if (corner_index & 4) == 0 else source_aabb.end.z,
				)
				var world_corner := transform * corner
				if has_bounds:
					grove_bounds = grove_bounds.expand(world_corner)
				else:
					grove_bounds = AABB(world_corner, Vector3.ZERO)
					has_bounds = true
		multimesh.buffer = packed_transforms
		# Keep the resource API in sync with its packed representation for editor
		# inspection and tooling that reads transforms by index.
		for index in range(placements.size()):
			var placed: Dictionary = placements[index]
			var basis := Basis(Vector3.UP, float(placed.yaw)).scaled(Vector3.ONE * float(placed.scale))
			multimesh.set_instance_transform(index, Transform3D(basis, Vector3(placed.x, placed.y, placed.z)))
		# Leave room for the baked wind shader's vertex displacement.
		multimesh.custom_aabb = grove_bounds.grow(1.0)
		var batch := MultiMeshInstance3D.new()
		batch.name = id.capitalize().replace("_", " ") + "Batch"
		batch.multimesh = multimesh
		batch.set_meta("species_id", id)
		batch.set_meta("bake_path", species.path)
		batch.set_meta("instance_count", placements.size())
		batches.add_child(batch)
		batch.owner = root_node

		for index in range(placements.size()):
			var placed: Dictionary = placements[index]
			var scale := float(placed.scale)
			var trunk := CollisionShape3D.new()
			trunk.name = "Trunk_%s_%02d" % [id, index + 1]
			var shape := CylinderShape3D.new()
			shape.radius = float(mesh.get_meta("trunk_radius_m")) * scale
			shape.height = float(mesh.get_meta("trunk_height_m")) * scale
			trunk.shape = shape
			trunk.position = Vector3(placed.x, placed.y + shape.height * 0.5, placed.z)
			trunk.set_meta("species_id", StringName(id))
			trunk.set_meta("source_trunk_radius_m", float(mesh.get_meta("trunk_radius_m")))
			trunk.set_meta("source_trunk_height_m", float(mesh.get_meta("trunk_height_m")))
			trunk.set_meta("instance_scale", scale)
			collisions.add_child(trunk)
			trunk.owner = root_node

	var packed := PackedScene.new()
	assert(packed.pack(root_node) == OK, "Failed to pack generated grove")
	assert(ResourceSaver.save(packed, OUTPUT_SCENE) == OK, "Failed to save generated grove")
	print("Generated %s: %d trees across %d species batches" % [OUTPUT_SCENE, PLACEMENTS.size(), SPECIES.size()])
	root_node.free()
	terrain.free()
	await process_frame
	quit()
