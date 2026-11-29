extends SceneTree

const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const MEADOW := NodePath("Dressing/Bend/CreekVegetation/InteractiveMeadow")
const CENTER := Vector3(-21.0, 0.0, -8.0)
const MEADOW_ID := 4
const EARTH_ID := 2

class UndoBridge:
	extends Node
	var ui := Node.new()
	var history := UndoRedo.new()

	func _ready() -> void:
		add_child(ui)

	func create_undo_action(action_name: String) -> void:
		history.create_action(action_name)

	func add_undo_method(action: Callable) -> void:
		history.add_undo_method(action)

	func add_do_method(action: Callable) -> void:
		history.add_do_method(action)

	func commit_action(execute: bool) -> void:
		history.commit_action(execute)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var valley := (load(VALLEY) as PackedScene).instantiate()
	var terrain := valley.get_node("CreekTerrain") as Terrain3D
	terrain.free_editor_textures = false
	root.add_child(valley)
	current_scene = valley
	await _preview_frames()
	var meadow := current_scene.get_node(MEADOW)
	var point := CENTER
	point.y = terrain.data.get_height(point)
	var grass_before: PackedVector3Array = meadow.grass_positions.duplicate()
	var flowers_before: PackedVector3Array = meadow.flower_positions.duplicate()
	var before_control: int = terrain.data.get_control(point)
	var swatch := terrain.assets.get_texture_asset(MEADOW_ID)
	print("BRUSH setup slots=", terrain.assets.texture_list, " grass=", grass_before.size(), " control=", before_control)
	if (swatch == null or swatch.name != "Interactive Meadow" or grass_before.is_empty()
			or flowers_before.is_empty() or terrain.data.get_control_base_id(point) != MEADOW_ID):
		_fail("The saved paint and swatch did not load.")
		return
	var plugin := UndoBridge.new()
	root.add_child(plugin)
	var editor := Terrain3DEditor.new()
	terrain.set_plugin(plugin)
	terrain.set_editor(editor)
	editor.set_terrain(terrain)
	editor.set_tool(Terrain3DEditor.TEXTURE)
	editor.set_operation(Terrain3DEditor.REPLACE)
	var image := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var texture := ImageTexture.create_from_image(image)
	_paint(editor, image, texture, point, EARTH_ID)
	await _preview_frames()
	var grass_erased: PackedVector3Array = meadow.grass_positions.duplicate()
	if grass_erased.size() >= grass_before.size() or terrain.data.get_control_base_id(point) != EARTH_ID:
		_fail("A native Creek Earth stroke did not clear meadow growth.")
		return
	_paint(editor, image, texture, point, MEADOW_ID)
	await _preview_frames()
	if meadow.grass_positions.size() <= grass_erased.size() or terrain.data.get_control_base_id(point) != MEADOW_ID:
		_fail("A native Interactive Meadow stroke did not restore growth.")
		return
	if not plugin.history.undo():
		_fail("Undo did not replay the earth stroke.")
		return
	await _preview_frames()
	if meadow.grass_positions != grass_erased or not plugin.history.undo():
		_fail("Undo did not restore the earth coverage.")
		return
	await _preview_frames()
	if (meadow.grass_positions != grass_before or meadow.flower_positions != flowers_before
			or terrain.data.get_control(point) != before_control or not plugin.history.redo()):
		_fail("Undo did not restore the original scatter and control data.")
		return
	await _preview_frames()
	if meadow.grass_positions != grass_erased:
		_fail("Redo did not restore the cleared area.")
		return
	print("BRUSH native_erase=true native_repaint=true undo=true redo=true saved_paint_grass=",
		grass_before.size(), " erased_grass=", grass_erased.size())
	terrain.set_editor(null)
	terrain.set_plugin(null)
	editor.set_terrain(null)
	editor.free()
	plugin.free()
	change_scene_to_file(VALLEY)
	await scene_changed
	await _preview_frames()
	meadow = current_scene.get_node(MEADOW)
	if meadow.grass_positions != grass_before or meadow.flower_positions != flowers_before:
		_fail("Reopening the saved region did not regenerate its scatter.")
		return
	print("REOPEN saved_grass=", meadow.grass_positions.size(),
		" saved_flowers=", meadow.flower_positions.size(), " identical=true")
	quit()


func _paint(editor: Terrain3DEditor, image: Image, texture: Texture2D, point: Vector3, id: int) -> void:
	editor.set_brush_data({"brush": [image, texture], "size": 2.2, "strength": 100.0,
		"mouse_pressure": 1.0, "enable_texture": true, "texture_asset_ids": [id], "gamma": 1.0,
		"enable_angle": false, "enable_scale": false, "auto_regions": false})
	editor.start_operation(point)
	editor.operate(point, 0.0)
	editor.stop_operation()


func _preview_frames() -> void:
	for tick in range(25):
		await physics_frame


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
