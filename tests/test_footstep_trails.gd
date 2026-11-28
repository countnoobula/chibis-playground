extends "res://tests/test_first_steps_full_journey.gd"

## Exercises the actual planted-foot signals and level receivers. Pass a writable
## CHIBI_FOOTSTEP_CAPTURE_DIR to collect chase and matched low-angle screenshots.


func _run() -> void:
	Engine.physics_ticks_per_second = 60
	_capture_dir = OS.get_environment("CHIBI_FOOTSTEP_CAPTURE_DIR").strip_edges()
	var fallback := OS.get_cmdline_user_args().has("--footprint-fallback")
	if fallback:
		var valley := (load(FIRST_STEPS_SCENE) as PackedScene).instantiate() as FirstStepsValleyController
		valley.relief_enabled = false
		root.add_child(valley)
		current_scene = valley
	elif not await _launch_from_atlas(&"first_steps", FIRST_STEPS_SCENE):
		quit(1)
		return
	await _ticks(16)
	await _check_valley(fallback)
	if not fallback and await _launch_from_atlas(&"rooftop_gym", ROOFTOP_GYM_SCENE):
		await _ticks(16)
		await _check_roof()
	await _clean_teardown()
	print("Footstep trails: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _launch_from_atlas(destination: StringName, path: String) -> bool:
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(entry) != OK:
		_check(false, "Configured title opens")
		return false
	await scene_changed
	var title := current_scene
	var play := title.get_node("ArtworkCanvas/TitleControls/PlayButton") as BaseButton
	play.pressed.emit()
	await _ticks(26)
	var atlas := title.get_node_or_null("AtlasPreview")
	if atlas == null:
		_check(false, "Title Play opens the Atlas")
		return false
	atlas.call("_on_pin_activated", destination)
	var launch := atlas.get_node("DesignCanvas/Postcard/LaunchButton") as BaseButton
	launch.pressed.emit()
	var deadline := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline and (current_scene == null or current_scene.scene_file_path != path):
		# Fixed-FPS headless runs can otherwise outpace the Atlas's threaded load.
		if DisplayServer.get_name() == "headless":
			OS.delay_msec(1)
		await process_frame
	var opened := current_scene != null and current_scene.scene_file_path == path
	_check(opened, "%s opens through the Atlas" % destination)
	if opened:
		await _ticks(42)
	return opened


func _check_valley(fallback: bool) -> void:
	var player := current_scene.get_node("ChibiRunner") as ParkourController
	var terrain := current_scene.get_node("CreekTerrain") as Terrain3D
	var trail := current_scene.get_node_or_null("ValleyFootsteps/FootprintTrail")
	_check(trail != null and (terrain.tessellation_level == 0) == fallback, "Valley initializes the requested terrain detail and footprint receiver")
	if trail == null:
		return
	var contacts: Array[StringName] = []
	player.ground_footstep_planted.connect(func(side: StringName, _position: Vector3, _normal: Vector3, _forward: Vector3, _support: Node3D, _rid: RID) -> void:
		contacts.append(side))
	player.chibi_input.set_touch_mode(true)
	var start := player.global_position
	_check(int(trail.get("_count")) == 0, "Standing at the valley spawn creates no prints")
	_set_world_move(player.chibi_input, player.camera_ctrl, Vector3.RIGHT)
	await _ticks(28)
	await _capture_frame("valley_path_chase" if not fallback else "valley_fallback_chase")
	if not fallback:
		await _check_rendered_depth(terrain, trail, "Dirt")
		var chase := root.get_camera_3d()
		var dirt_camera := _make_footprint_camera(trail, terrain)
		if dirt_camera != null:
			await _capture_frame("valley_dirt_low_fresh")
			if chase != null:
				chase.make_current()
			dirt_camera.queue_free()
	for _tick in 90:
		if player.global_position.x - start.x >= 7.0:
			break
		_set_world_move(player.chibi_input, player.camera_ctrl, Vector3.RIGHT)
		await _ticks(1)
	player.chibi_input.set_touch_move(Vector2.ZERO)
	var count: int = trail.get("_count")
	var styles: PackedVector4Array = trail.get("_styles")
	var grass := false
	var dirt := false
	for i in count:
		grass = grass or (styles[i].w == 1.0 and styles[i].y > 0.0)
		dirt = dirt or (styles[i].w == 0.0 and styles[i].y > 0.0)
	var alternating := contacts.size() >= 3
	for i in range(1, contacts.size()):
		alternating = alternating and contacts[i] != contacts[i - 1]
	_check(grass and dirt and alternating, "Real alternating steps select both painted surfaces (%d stamps, %d contacts)" % [count, contacts.size()])
	await _capture_frame("valley_grass_chase" if not fallback else "valley_fallback_grass")
	if not fallback:
		await _check_rendered_depth(terrain, trail, "Grass")
	var close_camera := _make_footprint_camera(trail, terrain)
	if close_camera != null:
		await _capture_frame("valley_low_fresh" if not fallback else "valley_fallback_low_fresh")
	await _check_expiry(trail)
	if close_camera != null:
		await _capture_frame("valley_low_expired" if not fallback else "valley_fallback_low_expired")
		close_camera.queue_free()
	_set_world_move(player.chibi_input, player.camera_ctrl, Vector3.LEFT)
	await _ticks(35)
	_check(int(trail.get("_count")) > 0, "Returning across the meadow leaves a fresh trail")
	player.chibi_input.set_touch_move(Vector2.ZERO)
	player.reset_for_respawn(start)
	_check(int(trail.get("_count")) == 0, "Valley respawn immediately clears the trail")


func _check_roof() -> void:
	var player := current_scene.get_node("ChibiRunner") as ParkourController
	var trail := current_scene.find_child("FootprintTrail", true, false)
	_check(trail != null, "Rooftop initializes its footprint receiver")
	if trail == null:
		return
	player.reset_for_respawn(Vector3(4.0, 0.06, 21.0))
	player.chibi_input.set_touch_mode(true)
	await _ticks(8)
	_set_world_move(player.chibi_input, player.camera_ctrl, Vector3.FORWARD)
	await _ticks(52)
	player.chibi_input.set_touch_move(Vector2.ZERO)
	var count: int = trail.get("_count")
	var styles: PackedVector4Array = trail.get("_styles")
	var flat := count >= 2
	for i in count:
		flat = flat and styles[i].y == 0.0
	_check(flat, "Rooftop running lays a flat trail (%d stamps)" % count)
	await _capture_frame("rooftop_chase")
	var close_camera := _make_footprint_camera(trail)
	if close_camera != null:
		await _capture_frame("rooftop_low_fresh")
	await _check_expiry(trail)
	if close_camera != null:
		await _capture_frame("rooftop_low_expired")
		close_camera.queue_free()
	var ramp := current_scene.get_node("Zone1_FlowAndSlides/SlideSlopeRamp") as StaticBody3D
	await _check_roof_object(player, ramp, 2.4, 46, false)
	var platform := current_scene.get_node("Zone1_FlowAndSlides/RollDropTower") as StaticBody3D
	await _check_roof_object(player, platform, 1.5, 40, true)


func _check_roof_object(player: ParkourController, surface: StaticBody3D, start_z: float,
	ticks: int, move_receiver: bool) -> void:
	var cap := surface.get_node("RouteCap") as MeshInstance3D
	var previous_overlay := cap.material_overlay
	var base_material := cap.material_override
	var collision := surface.get_node("CollisionShape3D") as CollisionShape3D
	var shape := collision.shape as BoxShape3D
	var spawn := surface.to_global(Vector3(0.0, shape.size.y * 0.5 + 0.09, start_z))
	player.reset_for_respawn(spawn)
	await _ticks(12)
	var soles: Array[Vector3] = []
	var record_step := func(_side: StringName, position: Vector3, _normal: Vector3,
		_forward: Vector3, support: Node3D, _rid: RID) -> void:
		if support == surface:
			soles.append(surface.to_local(position))
	player.ground_footstep_planted.connect(record_step)
	for _tick in ticks:
		_set_world_move(player.chibi_input, player.camera_ctrl, -surface.global_basis.z)
		await _ticks(1)
	player.chibi_input.set_touch_move(Vector2.ZERO)
	player.ground_footstep_planted.disconnect(record_step)
	var stamp_overlay := cap.material_overlay
	_check(soles.size() >= 2 and stamp_overlay != null and stamp_overlay != previous_overlay
		and cap.material_override == base_material,
		"Running on %s applies dirty marks to its visible cap (%d contacts)" % [surface.name, soles.size()])
	if soles.size() < 2 or stamp_overlay == null or stamp_overlay == previous_overlay:
		return
	var contact := soles[0]
	var original_transform := surface.global_transform
	var render := not _capture_dir.is_empty() and DisplayServer.get_name() != "headless"
	var chase := root.get_camera_3d()
	var camera: Camera3D
	if render:
		camera = Camera3D.new()
		camera.fov = 48.0
		current_scene.add_child(camera)
		_aim_at_roof_object(camera, surface, contact)
		await _capture_frame("rooftop_" + str(surface.name).to_snake_case())
	if not move_receiver:
		if camera != null:
			chase.make_current()
			camera.queue_free()
		await _ticks(138)
		_check(cap.material_overlay == previous_overlay, "%s restores its original overlay after the trail expires" % surface.name)
		return

	if camera != null:
		var edge_contact := Vector3(shape.size.x * 0.5 - 0.025, contact.y, -0.5)
		player.ground_footstep_planted.emit(&"foot_r", surface.to_global(edge_contact),
			surface.global_basis.y, -surface.global_basis.z, surface, surface.get_rid())
		_aim_at_roof_object(camera, surface, edge_contact)
		await _capture_frame("rooftop_platform_edge")
	paused = true
	surface.global_position += Vector3(2.0, 0.25, 0.5)
	surface.rotate_y(deg_to_rad(38.0))
	surface.reset_physics_interpolation()
	_check(cap.material_overlay == stamp_overlay and surface.to_global(contact).distance_to(original_transform * contact) > 1.0,
		"The live footprint receiver remains bound after the platform translates and rotates")
	if camera != null:
		_aim_at_roof_object(camera, surface, contact)
		await _capture_frame("rooftop_platform_moved")
		var sample := Vector2i(camera.unproject_position(surface.to_global(contact)))
		var marked := root.get_texture().get_image().get_pixelv(sample)
		player.reset_for_respawn(Vector3(4.0, 0.06, 21.0))
		await _capture_frame("rooftop_platform_moved_clear")
		var clear := root.get_texture().get_image().get_pixelv(sample)
		_check(clear.get_luminance() - marked.get_luminance() > 0.03,
			"Rendered dirt remains at the same local contact on the moved platform")
		chase.make_current()
		camera.queue_free()
	else:
		player.reset_for_respawn(Vector3(4.0, 0.06, 21.0))
	_check(cap.material_overlay == previous_overlay, "The moved platform restores its original overlay on respawn")
	surface.global_transform = original_transform
	surface.reset_physics_interpolation()
	paused = false


func _aim_at_roof_object(camera: Camera3D, surface: StaticBody3D, contact: Vector3) -> void:
	camera.global_position = surface.to_global(contact + Vector3(0.34, 0.62, 0.40))
	camera.look_at(surface.to_global(contact), surface.global_basis.y)
	camera.make_current()


func _check_expiry(trail: Node) -> void:
	await _ticks(48)
	var count: int = trail.get("_count")
	var styles: PackedVector4Array = trail.get("_styles")
	var fading := count > 0
	for i in count:
		fading = fading and styles[i].x > 0.0 and styles[i].x < 1.0
	_check(fading, "Every remaining print fades while Chibi stands still")
	await _ticks(100)
	_check(int(trail.get("_count")) == 0 and not trail.is_processing(), "Prints expire and the trail stops processing")


func _capture_frame(label: String) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(_capture_dir)
	var output := _capture_dir.path_join(label + ".png")
	_check(root.get_texture().get_image().save_png(output) == OK, "Saved %s" % output)


func _make_footprint_camera(trail: Node, terrain: Terrain3D = null) -> Camera3D:
	var count: int = trail.get("_count")
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless" or count == 0:
		return null
	var poses: PackedVector4Array = trail.get("_poses")
	var pose := poses[maxi(0, count - 2)]
	var point := Vector3(pose.x, 0.0, pose.y)
	if terrain != null:
		point.y = terrain.data.get_surface_height(point)
	var camera := Camera3D.new()
	camera.fov = 49.0
	camera.near = 0.035
	current_scene.add_child(camera)
	var forward := Vector3(pose.z, 0.0, pose.w)
	var right := Vector3(-pose.w, 0.0, pose.z)
	camera.global_position = point - 0.42 * forward + 0.47 * right + 0.29 * Vector3.UP
	camera.look_at(point - 0.03 * forward, Vector3.UP)
	camera.make_current()
	return camera


func _check_rendered_depth(terrain: Terrain3D, trail: Node, surface: String) -> void:
	if _capture_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	var count: int = trail.get("_count")
	var poses: PackedVector4Array = trail.get("_poses")
	var styles: PackedVector4Array = trail.get("_styles")
	var index := count - 1
	while index >= 0 and (styles[index].w > 0.5) != (surface == "Grass"):
		index -= 1
	_check(index >= 0, "%s has a real stamp for the geometry check" % surface)
	if index < 0:
		return
	var pose := poses[index]
	var point := Vector3(pose.x, 0.0, pose.y)
	point.y = terrain.data.get_surface_height(point)
	var original_height := point.y
	var material := terrain.material
	var shader := material.shader_override
	var original_code := shader.code
	const PROJECTION := "\tVERTEX = (VIEW_MATRIX * vec4(v_vertex + displacement, 1.0)).xyz;"
	if not original_code.contains(PROJECTION):
		_check(false, "%s has the Terrain3D displacement projection" % surface)
		return
	var probe_code := original_code.replace("render_mode ", "render_mode unshaded, fog_disabled, ")
	probe_code = probe_code.replace("void vertex() {", "varying float probe_world_height;\nvoid vertex() {")
	probe_code = probe_code.replace(PROJECTION, "\tprobe_world_height = v_vertex.y + displacement.y;\n" + PROJECTION)
	var probe_output := "\n\tALBEDO = vec3(clamp(0.5 + (probe_world_height - %.7f) * 4.0, 0.0, 1.0));\n\tEMISSION = vec3(0.0);\n" % point.y
	probe_code = probe_code.insert(probe_code.rfind("}"), probe_output)
	paused = true
	# Keep the probe pixel on the ground even when a fresh burst overlaps the sole.
	var masked_bursts: Array[GPUParticles3D] = []
	for child in trail.get_parent().get_children():
		if child is GPUParticles3D and child.visible:
			masked_bursts.append(child)
			child.hide()
	var viewport := SubViewport.new()
	viewport.world_3d = root.world_3d
	viewport.size = Vector2i(64, 64)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 0.16
	camera.near = 0.35
	camera.far = 1.2
	camera.environment = Environment.new()
	viewport.add_child(camera)
	camera.position = point + Vector3.UP * 0.8
	camera.look_at(point, Vector3.FORWARD)
	camera.make_current()
	shader.code = probe_code
	var material_rid := material.get_material_rid()
	RenderingServer.material_set_param(material_rid, &"footprint_pose", poses)
	RenderingServer.material_set_param(material_rid, &"footprint_style", styles)
	RenderingServer.material_set_param(material_rid, &"footprint_count", count)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var depressed := viewport.get_texture().get_image().get_pixel(32, 32).srgb_to_linear().r
	RenderingServer.material_set_param(material_rid, &"footprint_count", 0)
	await RenderingServer.frame_post_draw
	var baseline := viewport.get_texture().get_image().get_pixel(32, 32).srgb_to_linear().r
	shader.code = original_code
	RenderingServer.material_set_param(material_rid, &"footprint_pose", poses)
	RenderingServer.material_set_param(material_rid, &"footprint_style", styles)
	RenderingServer.material_set_param(material_rid, &"footprint_count", count)
	viewport.queue_free()
	for burst in masked_bursts:
		if is_instance_valid(burst):
			burst.show()
	paused = false
	var depth := (baseline - depressed) / 4.0
	_check(depth > 0.001 and depth <= styles[index].y + 0.002 and is_equal_approx(original_height, terrain.data.get_surface_height(point)),
		"%s rendered mesh measures %.1f mm lower at the shoe while base height stays steady" % [surface, depth * 1000.0])
