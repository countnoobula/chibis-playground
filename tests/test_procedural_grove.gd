extends SceneTree

const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const CELL := Vector2i.ZERO

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	ProjectSettings.set_setting("chibi/colony/save_path_override", "")
	var level := (load(VALLEY) as PackedScene).instantiate() as FirstStepsValleyController
	root.add_child(level)
	if not _check(await level.ensure_streamed_cell_ready(CELL), "normal Valley streams the mixed grove's cell"):
		quit(1)
		return
	var grove := level.get_streamed_chunk(CELL).get_node_or_null("FirstStepsMixedGrove") as Node3D
	if not _check(grove != null, "the authored mixed grove belongs to the loaded clearing"):
		quit(1)
		return
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	var trunks := grove.get_node("TrunkCollisions") as StaticBody3D
	var rendered := DisplayServer.get_name() != "headless"
	var separate := Node3D.new()
	separate.name = "ComparisonTreeNodes"
	grove.add_child(separate)
	var batches: Array[Node] = grove.find_children("*", "MultiMeshInstance3D", true, false)
	var species := {}
	var grounded := true
	var every_trunk_hits := true
	var instances := 0
	for node: MultiMeshInstance3D in batches:
		var multimesh := node.multimesh
		var mesh := multimesh.mesh as ArrayMesh
		species[mesh.get_meta("species_id")] = true
		instances += multimesh.instance_count
		for index in range(multimesh.instance_count):
			var position: Vector3
			if rendered:
				var world_transform := node.global_transform * multimesh.get_instance_transform(index)
				var individual := MeshInstance3D.new()
				individual.mesh = mesh
				individual.cast_shadow = node.cast_shadow
				separate.add_child(individual)
				individual.global_transform = world_transform
				position = world_transform.origin
			else:
				# The dummy renderer exposes raw rows and returns identity from get_instance_transform().
				var buffer := multimesh.buffer
				var offset := index * 12
				if buffer.size() < offset + 12:
					grounded = false
					every_trunk_hits = false
					break
				position = node.global_transform * Vector3(buffer[offset + 3], buffer[offset + 7], buffer[offset + 11])
			grounded = grounded and _is_grounded(terrain, position)
			every_trunk_hits = every_trunk_hits and _hits_trunk(trunks, position)
	_check(species.size() == 8 and instances > batches.size(), "eight distinct species include repeated trees for batching")
	_check(grounded, "the root of each tree matches its authored terrain height")
	_check(every_trunk_hits and trunks.get_child_count() == instances, "each individual trunk has reachable terrain-aligned collision")
	print("GROVE_STRUCTURE: %d trees, %d visual batches, %d static bodies, %d trunk shapes" % [
		instances, batches.size(), 1, trunks.get_child_count(),
	])
	separate.hide()

	if rendered:
		var camera := Camera3D.new()
		root.add_child(camera)
		camera.position = Vector3(29, 28, 43)
		camera.look_at(Vector3(54, 8, 16))
		camera.fov = 57.0
		camera.make_current()
		var batched := await _sample("grove-batched.png")
		for node: Node3D in batches:
			node.hide()
		separate.show()
		var individual := await _sample("grove-individual.png")
		print("GROVE_RENDER %s %s: batched %s, individual %s" % [
			RenderingServer.get_current_rendering_method(),
			RenderingServer.get_current_rendering_driver_name(), batched, individual,
		])
		_check(batched.draw_calls <= individual.draw_calls, "batched production layout does not increase matched visible draw calls")
		_check(batched.primitives == individual.primitives, "matched camera sees the same primitive count in both layouts")
	level.queue_free()
	await process_frame
	quit(0 if _failures == 0 else 1)


func _is_grounded(terrain: Terrain3D, position: Vector3) -> bool:
	var height := terrain.data.get_height(position)
	return is_finite(height) and absf(height - position.y) < 0.12


func _hits_trunk(trunks: StaticBody3D, position: Vector3) -> bool:
	var height := position + Vector3.UP * 0.75
	var ray := PhysicsRayQueryParameters3D.create(height + Vector3.LEFT, height + Vector3.RIGHT, 1)
	return trunks.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == trunks


func _sample(filename: String) -> Dictionary:
	for frame in range(10):
		await RenderingServer.frame_post_draw
	var stats := {
		"draw_calls": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
		"objects": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME),
		"primitives": root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),
	}
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--grove-capture="):
			var directory := argument.trim_prefix("--grove-capture=")
			DirAccess.make_dir_recursive_absolute(directory)
			_check(root.get_texture().get_image().save_png(directory.path_join(filename)) == OK, "captured " + filename)
	return stats


func _check(condition: bool, description: String) -> bool:
	print("PASS: " if condition else "FAIL: ", description)
	if not condition:
		_failures += 1
	return condition
