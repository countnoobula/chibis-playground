extends SceneTree

## Repeatable orthographic bake of the actual playable Rooftop Gym scene.
## Run from the project root with Godot 4.7.2 and a normal renderer:
##   Godot_v4.7.2-stable_win64_console.exe --path . --script res://tools/bake_rooftop_gym_map.gd
## Do not pass --headless: this bake reads the rendered SubViewport texture.

const SCENE_PATH := "res://levels/rooftop_gym/rooftop_parkour_gym.tscn"
const OUTPUT_PATH := "res://levels/rooftop_gym/map/rooftop_gym_map.png"
const OUTPUT_SIZE := Vector2i(2160, 1600)
const MAP_PROJECTION = preload("res://levels/rooftop_gym/map/rooftop_map_projection.gd")
# Clear only the space outside the rooftop so the pause map can show its cloud
# backdrop through the margins while keeping the original projection and light.
const MAP_BACKGROUND := Color(0.0, 0.0, 0.0, 0.0)


func _initialize() -> void:
	call_deferred("_bake")


func _bake() -> void:
	var packed_scene := load(SCENE_PATH) as PackedScene
	if packed_scene == null:
		push_error("Could not load the playable Rooftop Gym scene: " + SCENE_PATH)
		quit(1)
		return

	var gym := packed_scene.instantiate() as Node3D
	if gym == null:
		push_error("The playable Rooftop Gym scene root is not Node3D.")
		quit(1)
		return

	_strip_gameplay_only_nodes(gym)
	_prepare_scene_environment(gym)
	gym.process_mode = Node.PROCESS_MODE_DISABLED

	var viewport := SubViewport.new()
	viewport.name = "RooftopGymMapBakeViewport"
	viewport.size = OUTPUT_SIZE
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)

	var stage := Node3D.new()
	stage.name = "RooftopGymMapBakeStage"
	viewport.add_child(stage)
	stage.add_child(gym)

	var camera := Camera3D.new()
	camera.name = "MapBakeCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = MAP_PROJECTION.WORLD_SIZE_XZ.y
	camera.near = 0.1
	camera.far = 180.0
	camera.position = Vector3(
		MAP_PROJECTION.WORLD_CENTER_XZ.x,
		110.0,
		MAP_PROJECTION.WORLD_CENTER_XZ.y
	)
	camera.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	camera.current = true
	stage.add_child(camera)

	# Allow the complete 3D scene, shaders, and orthographic camera to draw twice.
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw

	var image := viewport.get_texture().get_image()
	if image == null or image.is_empty():
		push_error("Rooftop map viewport rendered no image.")
		quit(1)
		return
	image.convert(Image.FORMAT_RGBA8)
	var error := image.save_png(OUTPUT_PATH)
	if error != OK:
		push_error("Could not save rooftop map PNG: %s (error %d)" % [OUTPUT_PATH, error])
		quit(1)
		return

	print("[RooftopMapBake] Saved %s (%d x %d)." % [OUTPUT_PATH, image.get_width(), image.get_height()])
	print("[RooftopMapBake] Source: %s; Godot %s; Mobile renderer." % [SCENE_PATH, Engine.get_version_info().string])
	print("[RooftopMapBake] Orthographic bounds: center XZ %s, size XZ %s; camera straight down; -Z at image top." % [MAP_PROJECTION.WORLD_CENTER_XZ, MAP_PROJECTION.WORLD_SIZE_XZ])
	print("[RooftopMapBake] Lighting: original ambient fill; bake sun pitch -70 degrees, energy 0.47, soft shadows enabled with 1.4 blur; fog and sky disabled.")
	print("[RooftopMapBake] Removed ChibiRunner, TowerFallMeter, Label3D signs, and particle effects; retained rooftop and landmark geometry.")
	quit(0)


func _strip_gameplay_only_nodes(node: Node) -> void:
	for child in node.get_children():
		if child.name in ["ChibiRunner", "TowerFallMeter"] or child is Label3D or child.has_method("is_reachable"):
			child.free()
			continue
		if child is GPUParticles3D:
			(child as GPUParticles3D).emitting = false
			child.visible = false
		elif child is CPUParticles3D:
			(child as CPUParticles3D).emitting = false
			child.visible = false
		elif child is CanvasItem:
			(child as CanvasItem).visible = false
		_strip_gameplay_only_nodes(child)


func _prepare_scene_environment(gym: Node3D) -> void:
	var environment_node := gym.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if environment_node != null and environment_node.environment != null:
		var environment := environment_node.environment.duplicate(true) as Environment
		environment.background_mode = Environment.BG_COLOR
		environment.background_color = MAP_BACKGROUND
		environment.fog_enabled = false
		environment_node.environment = environment

	var sun := gym.get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		# A steeper sun keeps landmark shadows short enough for the tight map frame.
		# Scale the direct light by the steeper incidence angle to preserve the
		# scene's original brightness on the horizontal deck without changing its
		# materials or ambient fill.
		sun.rotation_degrees.x = -70.0
		sun.light_energy = 0.47
		sun.shadow_enabled = true
		sun.shadow_blur = 1.4
		sun.directional_shadow_max_distance = 110.0
