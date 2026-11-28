extends SceneTree
## Run with Forward Mobile and --resolution 420x520 to refresh the atlas art.

const Wardrobe := preload("res://features/runner/runner_appearance.gd")
const RUNNER := preload("res://assets/characters/chibi_runner.glb")
const OUTPUT := "res://ui/menu/art/atlas/characters"


func _initialize() -> void:
	call_deferred("_render")


func _render() -> void:
	root.transparent_bg = true
	var stage := Node3D.new()
	root.add_child(stage)
	var ambient := WorldEnvironment.new()
	ambient.environment = Environment.new()
	ambient.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	ambient.environment.ambient_light_color = Color("#ffeddc")
	ambient.environment.ambient_light_energy = 0.65
	stage.add_child(ambient)
	_light(stage, Vector3(-1.6, 2.5, 2.9), Color("#fff1e3"), 0.86)
	_light(stage, Vector3(1.8, 1.3, -1.0), Color("#e5e8ff"), 0.54)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.make_current()
	var output := ProjectSettings.globalize_path(OUTPUT)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		quit(1)
		return
	for id: String in Wardrobe.load_catalog().get("presets", {}):
		var model := RUNNER.instantiate() as Node3D
		stage.add_child(model)
		var skeleton := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		if id == "chibi":
			var dive_gear := ChibiDiveGear.new()
			dive_gear.attach_to(skeleton)
		elif Wardrobe.apply(model, skeleton, id, {}, {}) == null:
			quit(1)
			return
		var views := [
			["standing", Vector3(0, 0.60, 0), Vector3(0.31, 0.06, 2.7), 1.31],
			["portrait", Vector3(0, 0.86, 0), Vector3(0, 0.02, 2.7), 0.68],
		]
		for view: Array in views:
			var target: Vector3 = view[1]
			camera.size = view[3]
			camera.position = target + view[2]
			camera.look_at(target)
			await process_frame
			await RenderingServer.frame_post_draw
			var image := root.get_texture().get_image()
			if view[0] == "portrait":
				var side := mini(image.get_width(), image.get_height())
				image = image.get_region(Rect2i((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side))
				image.resize(192, 192, Image.INTERPOLATE_LANCZOS)
			else:
				image.resize(336, 416, Image.INTERPOLATE_LANCZOS)
			if image.save_png(output.path_join(id + "-" + str(view[0]) + ".png")) != OK:
				quit(1)
				return
		model.free()
	quit()


func _light(stage: Node3D, from: Vector3, color: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	stage.add_child(light)
	light.position = from
	light.look_at(Vector3.ZERO)
	light.light_color = color
	light.light_energy = energy
