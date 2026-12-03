@tool
extends VBoxContainer

const BAKE_SERVICE_SCRIPT: Script = preload("res://addons/chibi_tree_authoring/procedural_tree_bake_service.gd")

var _tree: ProceduralTree3D
var _undo_redo: EditorUndoRedoManager
var _service: RefCounted
var _species_option: OptionButton
var _seed_field: LineEdit
var _stage_option: OptionButton
var _bake_button: Button
var _apply_button: Button
var _status_label: Label
var _preview_viewport: SubViewport
var _preview_mesh_instance: MeshInstance3D
var _prepared_mesh: ArrayMesh
var _prepared_key := ""
var _is_baking := false
var _last_preview_season := ""
var _last_preview_wind := -1.0


func setup(tree: ProceduralTree3D, undo_redo: EditorUndoRedoManager) -> void:
	_tree = tree
	_undo_redo = undo_redo
	_service = BAKE_SERVICE_SCRIPT.new()
	_build_controls()
	_initialize_from_tree()
	set_process(true)


func _build_controls() -> void:
	add_theme_constant_override("separation", 6)
	var separator := HSeparator.new()
	add_child(separator)
	var heading := Label.new()
	heading.text = "Procedural Tree Authoring"
	add_child(heading)

	var help := Label.new()
	help.text = "Bake and preview. Apply changes only the selected tree."
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(help)

	_species_option = OptionButton.new()
	_species_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var species_ids: Array[String] = _service.list_species()
	for species_id in species_ids:
		_species_option.add_item(_species_label(species_id))
		_species_option.set_item_metadata(_species_option.item_count - 1, species_id)
	_species_option.item_selected.connect(_on_request_changed)
	_add_labeled_control("Species", _species_option)

	_seed_field = LineEdit.new()
	_seed_field.placeholder_text = "Integer seed"
	_seed_field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_field.text_changed.connect(_on_seed_changed)
	_add_labeled_control("Seed", _seed_field)

	_stage_option = OptionButton.new()
	_stage_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for stage_id in ["sapling", "young", "mature"]:
		_stage_option.add_item(_stage_label(stage_id))
		_stage_option.set_item_metadata(_stage_option.item_count - 1, stage_id)
	_stage_option.item_selected.connect(_on_request_changed)
	_add_labeled_control("Stage", _stage_option)

	var action_row := HBoxContainer.new()
	action_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	action_row.add_theme_constant_override("separation", 6)
	_bake_button = Button.new()
	_bake_button.text = "Bake Mesh"
	_bake_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bake_button.custom_minimum_size.y = 34.0
	_bake_button.pressed.connect(_on_bake_pressed)
	action_row.add_child(_bake_button)
	_apply_button = Button.new()
	_apply_button.text = "Apply Mesh"
	_apply_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_apply_button.custom_minimum_size.y = 34.0
	_apply_button.disabled = true
	_apply_button.pressed.connect(_on_apply_pressed)
	action_row.add_child(_apply_button)
	add_child(action_row)

	var preview_heading := Label.new()
	preview_heading.text = "Baked Result Preview"
	add_child(preview_heading)
	var preview_container := SubViewportContainer.new()
	preview_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_container.custom_minimum_size = Vector2(0, 170)
	preview_container.stretch = true
	add_child(preview_container)
	_preview_viewport = SubViewport.new()
	_preview_viewport.size = Vector2i(320, 190)
	_preview_viewport.own_world_3d = true
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	preview_container.add_child(_preview_viewport)
	_build_preview_world()

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.text = "Ready. Season and wind remain available in the properties below."
	add_child(_status_label)


func _add_labeled_control(label_text: String, control: Control) -> void:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var label := Label.new()
	label.text = label_text
	label.custom_minimum_size.x = 56.0
	row.add_child(label)
	row.add_child(control)
	add_child(row)


func _build_preview_world() -> void:
	var world_root := Node3D.new()
	world_root.name = "TreeBakePreviewWorld"
	_preview_viewport.add_child(world_root)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.72, 0.79, 0.69)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.88, 0.91, 0.83)
	environment.ambient_light_energy = 0.72
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world_root.add_child(world_environment)

	var ground := MeshInstance3D.new()
	ground.name = "PreviewGround"
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(30.0, 30.0)
	ground.mesh = ground_mesh
	var ground_material := StandardMaterial3D.new()
	ground_material.albedo_color = Color(0.31, 0.40, 0.28)
	ground_material.roughness = 1.0
	ground.material_override = ground_material
	world_root.add_child(ground)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-38.0, -32.0, 0.0)
	light.light_energy = 1.15
	world_root.add_child(light)

	_preview_mesh_instance = MeshInstance3D.new()
	_preview_mesh_instance.name = "BakedTreePreview"
	world_root.add_child(_preview_mesh_instance)

	var camera := Camera3D.new()
	camera.name = "TreePreviewCamera"
	camera.fov = 38.0
	camera.current = true
	world_root.add_child(camera)


func _initialize_from_tree() -> void:
	if _tree == null or not is_instance_valid(_tree):
		return
	var initial_mesh := _tree.baked_mesh
	var metadata: Dictionary = _service.inspect_mesh(initial_mesh)
	var species_id := String(metadata.get("species_id", "forked_birch"))
	if not _service.list_species().has(species_id):
		species_id = "forked_birch"
	_select_metadata_value(_species_option, species_id)
	var seed_value := int(metadata.get("seed", 11))
	if seed_value < 0 and metadata.get("species_id", "") == "":
		seed_value = 11
	_seed_field.text = str(seed_value)
	var stage_id := String(metadata.get("stage", "mature"))
	if not ["sapling", "young", "mature"].has(stage_id):
		stage_id = "mature"
	_select_metadata_value(_stage_option, stage_id)
	var tree_mesh := _tree.get_node_or_null("TreeMesh") as MeshInstance3D
	var visible_mesh := tree_mesh.mesh if tree_mesh != null else initial_mesh
	if visible_mesh != null:
		_set_preview_mesh(visible_mesh)


func _on_bake_pressed() -> void:
	if _is_baking:
		return
	var request := _current_request()
	if not bool(request.get("ok", false)):
		_status_label.text = String(request.get("error", "Could not validate this tree bake."))
		return
	_is_baking = true
	_bake_button.disabled = true
	_apply_button.disabled = true
	var species_id := String(request.get("species_id", ""))
	var seed_value := int(request.get("seed", 0))
	var stage_id := String(request.get("stage", ""))
	if bool(request.get("reused", false)):
		_status_label.text = "Loading existing %s · seed %d · %s…" % [_species_label(species_id), seed_value, _stage_label(stage_id)]
	else:
		_status_label.text = "Baking %s · seed %d · %s…" % [_species_label(species_id), seed_value, _stage_label(stage_id)]
	await get_tree().process_frame
	var result: Dictionary = await _service.bake_or_reuse(species_id, seed_value, stage_id)
	_is_baking = false
	if not is_inside_tree():
		return
	_bake_button.disabled = false
	if not bool(result.get("ok", false)):
		_status_label.text = String(result.get("error", "Tree bake failed."))
		_refresh_apply_button()
		return
	_prepared_mesh = result.get("mesh") as ArrayMesh
	_prepared_key = _request_key(result)
	if _prepared_mesh == null:
		_status_label.text = "Bake finished without a loadable ArrayMesh."
		_refresh_apply_button()
		return
	_set_preview_mesh(_prepared_mesh)
	_status_label.text = "%s %s bake ready at %s." % [
		"Reused" if bool(result.get("reused", false)) else "Baked",
		_species_label(species_id),
		String(result.get("path", "")),
	]
	_refresh_apply_button()


func _on_apply_pressed() -> void:
	if _prepared_mesh == null or _tree == null or not is_instance_valid(_tree):
		return
	if _request_key(_current_request()) != _prepared_key:
		_status_label.text = "The selected bake settings changed. Bake again before applying."
		_refresh_apply_button()
		return
	var result: Dictionary = _service.apply_mesh(_tree, _prepared_mesh, _undo_redo)
	if not bool(result.get("ok", false)):
		_status_label.text = String(result.get("error", "Could not apply this tree bake."))
		return
	_status_label.text = "Applied. Undo restores the previous mesh and Birch age preview."
	_set_preview_mesh(_prepared_mesh)
	_refresh_apply_button()


func _current_request() -> Dictionary:
	if _tree == null or not is_instance_valid(_tree):
		return {"ok": false, "error": "Select a procedural tree to bake."}
	var request: Dictionary = _service.validate_request(_selected_species(), _seed_field.text, _selected_stage())
	return request


func _on_seed_changed(_new_text: String) -> void:
	_on_request_changed()


func _on_request_changed(_index: int = -1) -> void:
	if _prepared_mesh != null:
		_status_label.text = "Settings changed. Bake again to preview and apply this request."
	_refresh_apply_button()


func _refresh_apply_button() -> void:
	if _apply_button == null:
		return
	var request: Dictionary = _current_request()
	var unchanged := _prepared_mesh != null and bool(request.get("ok", false)) and _request_key(request) == _prepared_key
	var already_applied := _tree != null and is_instance_valid(_tree) and _tree.baked_mesh == _prepared_mesh and _tree.birch_age_preview == "Use Baked Mesh"
	_apply_button.disabled = _is_baking or not unchanged or already_applied


func _request_key(request: Dictionary) -> String:
	if not bool(request.get("ok", false)):
		return ""
	return "%s|%d|%s" % [
		String(request.get("species_id", "")),
		int(request.get("seed", 0)),
		String(request.get("stage", "")),
	]


func _selected_species() -> String:
	if _species_option == null or _species_option.selected < 0:
		return ""
	return String(_species_option.get_item_metadata(_species_option.selected))


func _selected_stage() -> String:
	if _stage_option == null or _stage_option.selected < 0:
		return ""
	return String(_stage_option.get_item_metadata(_stage_option.selected))


func _select_metadata_value(option: OptionButton, metadata_value: String) -> void:
	for index in option.item_count:
		if String(option.get_item_metadata(index)) == metadata_value:
			option.select(index)
			return


func _set_preview_mesh(mesh: ArrayMesh) -> void:
	if _preview_mesh_instance == null:
		return
	_preview_mesh_instance.mesh = mesh
	_preview_mesh_instance.set_surface_override_material(0, null)
	_preview_mesh_instance.set_surface_override_material(1, null)
	if mesh != null and mesh.get_surface_count() > 1:
		var baked_material := mesh.surface_get_material(1) as ShaderMaterial
		if baked_material != null:
			var preview_material := baked_material.duplicate(false) as ShaderMaterial
			_preview_mesh_instance.set_surface_override_material(1, preview_material)
			_update_preview_material(preview_material, mesh)
	_frame_preview(mesh)


func _frame_preview(mesh: ArrayMesh) -> void:
	if mesh == null:
		return
	var bounds := mesh.get_aabb()
	var target := bounds.position + bounds.size * 0.5
	var span := maxf(bounds.size.y, maxf(bounds.size.x, bounds.size.z))
	span = maxf(span, 1.0)
	var camera := _preview_viewport.get_node_or_null("TreeBakePreviewWorld/TreePreviewCamera") as Camera3D
	if camera == null:
		return
	camera.position = target + Vector3(span * 0.52, span * 0.18, span * 1.62)
	camera.transform = Transform3D(
		Basis.looking_at(target - camera.position, Vector3.UP),
		camera.position
	)


func _update_preview_material(material: ShaderMaterial, mesh: ArrayMesh) -> void:
	if material == null or mesh == null:
		return
	var baked_material := mesh.surface_get_material(1) as ShaderMaterial
	if baked_material == null:
		return
	var base_wind := float(baked_material.get_shader_parameter("wind_amplitude"))
	var wind_strength := _tree.wind_preview_strength if _tree != null and is_instance_valid(_tree) else 1.0
	var season_id := _tree.season if _tree != null and is_instance_valid(_tree) else "summer"
	material.set_shader_parameter("wind_amplitude", base_wind * wind_strength)
	var palettes: Variant = mesh.get_meta("season_colors", {})
	var palette_value: Variant = palettes.get(season_id, null) if palettes is Dictionary else null
	if palette_value is Color:
		material.set_shader_parameter("base_color", palette_value)
	elif palette_value is String:
		material.set_shader_parameter("base_color", Color.html(palette_value))
	material.set_shader_parameter("foliage_visible", season_id != "winter" or bool(mesh.get_meta("evergreen", false)))
	_last_preview_season = season_id
	_last_preview_wind = wind_strength


func _process(_delta: float) -> void:
	if _preview_mesh_instance == null or _tree == null or not is_instance_valid(_tree):
		return
	if _tree.season != _last_preview_season or not is_equal_approx(_tree.wind_preview_strength, _last_preview_wind):
		var mesh := _preview_mesh_instance.mesh as ArrayMesh
		var material := _preview_mesh_instance.get_surface_override_material(1) as ShaderMaterial
		_update_preview_material(material, mesh)


func _species_label(species_id: String) -> String:
	var words := species_id.replace("_", " ").split(" ")
	for index in words.size():
		words[index] = String(words[index]).capitalize()
	return " ".join(words)


func _stage_label(stage_id: String) -> String:
	return stage_id.capitalize()
