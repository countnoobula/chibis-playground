@tool
extends Node3D
class_name TreeGrowthGarden

signal maturity_shower_started(species_id: StringName, effect: Node3D)

const ColonySaveStoreScript := preload("res://features/colony/colony_save_store.gd")
const GARDEN_ROSTER: Resource = preload("res://features/trees/procedural/growth/tree_growth_garden_roster.tres")
const GARDEN_WIDTH := 4
const COLUMN_SPACING_M := 23.0
const ROW_SPACING_M := 23.0
const OVERVIEW_CAMERA_SIZE := 52.0
const FOCUSED_CAMERA_SIZE := 22.0
const AGE_MILESTONES := [0, 45, 120]
const DEFAULT_SPECIES_ID: StringName = &"tree.forked_birch"
const GARDEN_GROUND_SIZE := Vector2(102.0, 60.0)
const PLOT_RADIUS_M := 8.4

var world_clock: ColonyWorld
var world_clock_tick: int:
	get:
		return world_clock.world_clock_tick if is_instance_valid(world_clock) else 0

var camera: Camera3D
var _definitions: Array[ColonyPlaceableDefinition] = []
var _roster_override: Resource
var _definition_by_id: Dictionary[StringName, ColonyPlaceableDefinition] = {}
var _views: Dictionary[StringName, ColonyPlacementView] = {}
var _positions: Dictionary[StringName, Vector3] = {}
var _selected_species_id: StringName = DEFAULT_SPECIES_ID
var _status_text := ""
var _camera_focus := Vector3.ZERO
var _camera_focus_target := Vector3.ZERO
var _camera_position_target := Vector3.ZERO
var _camera_size_target := OVERVIEW_CAMERA_SIZE
var _age_status_label: Label
var _selection_status_label: Label
var _species_buttons: Dictionary[StringName, Button] = {}


func _ready() -> void:
	if not _load_roster():
		return
	if Engine.is_editor_hint():
		_build_editor_preview()
		return
	var editor_preview := get_node_or_null("EditorPreview")
	if editor_preview != null:
		editor_preview.free()
	_build_environment()
	_build_ground()
	_build_clock()
	_build_camera()
	_rebuild_views_at_age(0)
	_build_controls()
	select_species(DEFAULT_SPECIES_ID)
	show_overview()


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or camera == null:
		return
	var blend := 1.0 - exp(-maxf(0.0, delta) * 3.2)
	_camera_focus = _camera_focus.lerp(_camera_focus_target, blend)
	camera.global_position = camera.global_position.lerp(_camera_position_target, blend)
	camera.look_at(_camera_focus, Vector3.UP)
	camera.size = lerpf(camera.size, _camera_size_target, blend)
	_update_control_labels()


func get_species_view(species_id: StringName) -> ColonyPlacementView:
	return _views.get(species_id) as ColonyPlacementView


func get_species_definition(species_id: StringName) -> ColonyPlaceableDefinition:
	return _definition_by_id.get(species_id) as ColonyPlaceableDefinition


func get_species_position(species_id: StringName) -> Vector3:
	return _positions.get(species_id, Vector3.ZERO) as Vector3


func get_species_age_seconds(species_id: StringName) -> int:
	var view := get_species_view(species_id)
	if view == null:
		return 0
	return maxi(0, world_clock_tick - view.planted_tick)


func get_species_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for definition in _definitions:
		result.append(definition.definition_id)
	return result


func select_species(species_id: StringName) -> bool:
	var definition := get_species_definition(species_id)
	var view := get_species_view(species_id)
	if definition == null or view == null or camera == null:
		return false
	_selected_species_id = species_id
	var focus := view.global_position + Vector3(0.0, 1.5, 0.0)
	_camera_focus_target = focus
	_camera_position_target = focus + Vector3(0.0, 14.0, 25.0)
	_camera_size_target = FOCUSED_CAMERA_SIZE
	_status_text = "Focused on %s · age %ds" % [definition.display_name, get_species_age_seconds(species_id)]
	_update_control_labels()
	return true


func show_overview() -> void:
	if camera == null:
		return
	_camera_focus_target = Vector3(0.0, 0.0, 0.0)
	_camera_position_target = Vector3(0.0, 62.0, 77.0)
	_camera_size_target = OVERVIEW_CAMERA_SIZE
	_status_text = "Overview · 8 species · 45s young · 120s mature"
	_update_control_labels()


## Recreate each synthetic planting at the requested age. The authoritative
## clock continues normally and no save store path is opened by this fixture.
func set_garden_age(age_seconds: int) -> void:
	var sample_age := clampi(age_seconds, 0, 120)
	_rebuild_views_at_age(sample_age)
	_status_text = "All trees sampled at %ds · live clock continues" % sample_age
	_update_control_labels()


## Quietly reconstruct seven mature specimens and one selected tree at 119s.
## The real next ColonyWorld tick triggers just that tree's approved effect.
func start_maturity_shower(species_id: StringName = &"") -> bool:
	var target_id := species_id if not species_id.is_empty() else _selected_species_id
	if not _definition_by_id.has(target_id):
		return false
	_rebuild_views_at_age(120)
	_replace_species_view_at_age(target_id, 119)
	_selected_species_id = target_id
	_status_text = "%s · gold shower on the next live tick" % get_species_definition(target_id).display_name
	_update_control_labels()
	return true


func focus_species(species_id: StringName) -> bool:
	return select_species(species_id)


func _load_roster() -> bool:
	_definitions.clear()
	_definition_by_id.clear()
	_positions.clear()
	var roster := _roster_override if _roster_override != null else GARDEN_ROSTER
	if roster == null:
		push_error("Tree Growth Garden could not load its checked-in species roster.")
		return false
	var raw_definitions: Variant = roster.get("definitions")
	if not raw_definitions is Array:
		push_error("Tree Growth Garden roster must expose an ordered `definitions` array.")
		return false
	for raw_definition: Variant in raw_definitions:
		var definition := raw_definition as ColonyPlaceableDefinition
		if definition == null or definition.definition_id.is_empty() \
				or definition.feature_scene == null or _definition_by_id.has(definition.definition_id):
			push_error("Tree Growth Garden roster contains an invalid or duplicate species definition.")
			return false
		var index := _definitions.size()
		var column := index % GARDEN_WIDTH
		var row := floori(float(index) / float(GARDEN_WIDTH))
		var position := Vector3(
			(float(column) - 1.5) * COLUMN_SPACING_M,
			0.0,
			(float(row) - 0.5) * ROW_SPACING_M
		)
		_positions[definition.definition_id] = position
		_definitions.append(definition)
		_definition_by_id[definition.definition_id] = definition
	if _definitions.size() != 8:
		push_error("Tree Growth Garden needs eight roster definitions; found %d." % _definitions.size())
		return false
	if not _definition_by_id.has(DEFAULT_SPECIES_ID):
		push_error("Tree Growth Garden roster must include the planted Forked Birch.")
		return false
	return true


func _build_editor_preview() -> void:
	var preview := get_node_or_null("EditorPreview") as Node3D
	if preview == null:
		preview = Node3D.new()
		preview.name = "EditorPreview"
		add_child(preview)
	for child in preview.get_children():
		child.free()
	var ground := MeshInstance3D.new()
	ground.name = "GardenFloorPreview"
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = Vector3(GARDEN_GROUND_SIZE.x, 0.4, GARDEN_GROUND_SIZE.y)
	ground.mesh = ground_mesh
	ground.position.y = -0.2
	ground.material_override = _make_material(Color("78916b"))
	preview.add_child(ground)
	for definition in _definitions:
		var tree := definition.feature_scene.instantiate() as ProceduralTree3D
		if tree == null:
			continue
		if definition.growth_mesh != null:
			tree.set_growth_mesh(definition.growth_mesh)
			tree.set_growth_phase(2.0)
		elif definition.mature_mesh != null:
			tree.baked_mesh = definition.mature_mesh
		preview.add_child(tree)
		tree.position = _positions[definition.definition_id]


func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	world_environment.name = "GardenWorldEnvironment"
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("8bb8c5")
	sky_material.sky_horizon_color = Color("e6d4ad")
	sky_material.ground_bottom_color = Color("52634c")
	sky_material.ground_horizon_color = Color("b3ae8a")
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.8
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment.environment = environment
	add_child(world_environment)
	var sunlight := DirectionalLight3D.new()
	sunlight.name = "GardenSunlight"
	sunlight.rotation_degrees = Vector3(-48.0, -28.0, 0.0)
	sunlight.light_color = Color("fff0d6")
	sunlight.light_energy = 1.65
	sunlight.shadow_enabled = true
	add_child(sunlight)


func _build_ground() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "GardenGroundCollision"
	ground_body.position.y = -0.2
	add_child(ground_body)
	var ground := MeshInstance3D.new()
	ground.name = "GardenFloor"
	var ground_mesh := BoxMesh.new()
	ground_mesh.size = Vector3(GARDEN_GROUND_SIZE.x, 0.4, GARDEN_GROUND_SIZE.y)
	ground.mesh = ground_mesh
	ground.material_override = _make_material(Color("526c4b"))
	ground_body.add_child(ground)
	var ground_collider := CollisionShape3D.new()
	ground_collider.name = "FloorCollision"
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(GARDEN_GROUND_SIZE.x, 0.4, GARDEN_GROUND_SIZE.y)
	ground_collider.shape = ground_shape
	ground_body.add_child(ground_collider)
	for definition in _definitions:
		var plot := MeshInstance3D.new()
		plot.name = "%sPlot" % definition.definition_id.get_slice(".", 1).capitalize()
		var plot_mesh := CylinderMesh.new()
		plot_mesh.top_radius = PLOT_RADIUS_M
		plot_mesh.bottom_radius = PLOT_RADIUS_M
		plot_mesh.height = 0.08
		plot.mesh = plot_mesh
		plot.position = _positions[definition.definition_id]
		plot.material_override = _make_material(Color("627b56"))
		add_child(plot)


func _build_clock() -> void:
	world_clock = ColonyWorld.new()
	world_clock.name = "IsolatedGardenClock"
	if not world_clock.configure(ColonySaveStoreScript.new("")):
		push_error("Tree Growth Garden could not configure its in-memory colony clock.")
		world_clock.free()
		world_clock = null
		return
	add_child(world_clock)
	world_clock.clock_advanced.connect(_on_world_clock_advanced)


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "GardenReviewCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = OVERVIEW_CAMERA_SIZE
	camera.position = Vector3(0.0, 62.0, 77.0)
	add_child(camera)
	camera.make_current()
	_camera_position_target = camera.global_position
	_camera_focus = Vector3.ZERO
	_camera_focus_target = Vector3.ZERO
	_camera_size_target = OVERVIEW_CAMERA_SIZE
	camera.look_at(Vector3.ZERO, Vector3.UP)


func _rebuild_views_at_age(age_seconds: int) -> void:
	for view in _views.values():
		var current := view as ColonyPlacementView
		if is_instance_valid(current):
			current.free()
	_views.clear()
	for definition in _definitions:
		_add_species_view(definition, age_seconds)


func _replace_species_view_at_age(species_id: StringName, age_seconds: int) -> void:
	var old_view := get_species_view(species_id)
	if old_view != null and is_instance_valid(old_view):
		old_view.free()
	_views.erase(species_id)
	_add_species_view(get_species_definition(species_id), age_seconds)


func _add_species_view(definition: ColonyPlaceableDefinition, age_seconds: int) -> void:
	if definition == null or world_clock == null:
		return
	var view := ColonyPlacementView.new()
	view.name = "GrowthView_%s" % definition.definition_id.get_slice(".", 1).capitalize()
	var placement := {
		"object_id": "tree-growth-garden/%s" % definition.definition_id,
		"planted_tick": world_clock_tick - age_seconds,
	}
	if not view.populate(placement, definition, world_clock_tick):
		view.free()
		push_error("Tree Growth Garden could not instantiate %s." % definition.display_name)
		return
	view.position = _positions[definition.definition_id]
	view.maturity_sparkle_started.connect(_on_view_maturity_sparkle_started.bind(definition.definition_id))
	add_child(view)
	view.bind_world_clock(world_clock)
	_views[definition.definition_id] = view


func _on_world_clock_advanced(tick: int) -> void:
	for view: ColonyPlacementView in _views.values():
		view.observe_world_tick(tick)
	_update_control_labels()


func _on_view_maturity_sparkle_started(effect: Node3D, species_id: StringName) -> void:
	maturity_shower_started.emit(species_id, effect)
	_status_text = "%s released its gold shower at %ds" % [
		get_species_definition(species_id).display_name,
		get_species_age_seconds(species_id),
	]
	_update_control_labels()


func _build_controls() -> void:
	var layer := CanvasLayer.new()
	layer.name = "GardenReviewControls"
	add_child(layer)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margins.add_theme_constant_override("margin_left", 24)
	margins.add_theme_constant_override("margin_top", 18)
	margins.add_theme_constant_override("margin_right", 24)
	margins.add_theme_constant_override("margin_bottom", 18)
	layer.add_child(margins)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	margins.add_child(layout)

	var header := PanelContainer.new()
	header.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.15, 0.14, 0.91)))
	layout.add_child(header)
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 18)
	header.add_child(header_row)
	var title_stack := VBoxContainer.new()
	header_row.add_child(title_stack)
	var title := Label.new()
	title.text = "Tree Growth Garden"
	title.add_theme_font_size_override("font_size", 23)
	title.add_theme_color_override("font_color", Color("fff1cf"))
	title_stack.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Eight woodland species · young at 45s · mature at 120s"
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color("d3dfd1"))
	title_stack.add_child(subtitle)
	var header_spacer := Control.new()
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_row.add_child(header_spacer)
	_age_status_label = Label.new()
	_age_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_age_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_age_status_label.add_theme_font_size_override("font_size", 15)
	_age_status_label.add_theme_color_override("font_color", Color("ffe6a9"))
	header_row.add_child(_age_status_label)

	var flex := Control.new()
	flex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(flex)

	var selector_panel := PanelContainer.new()
	var selector_panel_style := _make_panel_style(Color(0.09, 0.15, 0.14, 0.88))
	selector_panel_style.set_content_margin_all(7.0)
	selector_panel.add_theme_stylebox_override("panel", selector_panel_style)
	layout.add_child(selector_panel)
	var selector := GridContainer.new()
	selector.columns = GARDEN_WIDTH
	selector.add_theme_constant_override("h_separation", 7)
	selector.add_theme_constant_override("v_separation", 4)
	selector_panel.add_child(selector)
	for index in range(_definitions.size()):
		var definition := _definitions[index]
		var button := Button.new()
		button.custom_minimum_size = Vector2(0.0, 35.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.toggle_mode = true
		button.text = definition.display_name
		button.add_theme_font_size_override("font_size", 13)
		button.add_theme_stylebox_override("normal", _make_button_style(false))
		button.add_theme_stylebox_override("hover", _make_button_style(true))
		button.add_theme_stylebox_override("pressed", _make_button_style(true))
		button.add_theme_color_override("font_color", Color("e6ebdc"))
		button.pressed.connect(select_species.bind(definition.definition_id))
		selector.add_child(button)
		_species_buttons[definition.definition_id] = button

	var footer := PanelContainer.new()
	var footer_style := _make_panel_style(Color(0.09, 0.15, 0.14, 0.91))
	footer_style.set_content_margin_all(7.0)
	footer.add_theme_stylebox_override("panel", footer_style)
	layout.add_child(footer)
	var footer_row := HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 8)
	footer.add_child(footer_row)
	var overview_button := _make_control_button("Overview", 104.0)
	overview_button.pressed.connect(show_overview)
	footer_row.add_child(overview_button)
	for milestone in AGE_MILESTONES:
		var label := "Seedling · 0s" if milestone == 0 else ("Young · 45s" if milestone == 45 else "Mature · 120s")
		var button := _make_control_button(label, 126.0)
		button.pressed.connect(set_garden_age.bind(milestone))
		footer_row.add_child(button)
	var shower_button := _make_control_button("Replay gold shower", 178.0)
	shower_button.add_theme_stylebox_override("normal", _make_button_style(true))
	shower_button.add_theme_stylebox_override("hover", _make_button_style(true))
	shower_button.add_theme_stylebox_override("pressed", _make_button_style(true))
	shower_button.pressed.connect(start_maturity_shower)
	footer_row.add_child(shower_button)
	var footer_spacer := Control.new()
	footer_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_row.add_child(footer_spacer)
	_selection_status_label = Label.new()
	_selection_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_selection_status_label.add_theme_font_size_override("font_size", 14)
	_selection_status_label.add_theme_color_override("font_color", Color("d3dfd1"))
	footer_row.add_child(_selection_status_label)
	_update_control_labels()


func _make_control_button(label: String, minimum_width: float) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(minimum_width, 39.0)
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color("fff1cf"))
	button.add_theme_stylebox_override("normal", _make_button_style(false))
	button.add_theme_stylebox_override("hover", _make_button_style(true))
	button.add_theme_stylebox_override("pressed", _make_button_style(true))
	return button


func _update_control_labels() -> void:
	if not is_instance_valid(_age_status_label):
		return
	_age_status_label.text = "WORLD %03ds\n%s" % [world_clock_tick, _status_text]
	if is_instance_valid(_selection_status_label):
		var definition := get_species_definition(_selected_species_id)
		_selection_status_label.text = "Focus: %s" % definition.display_name if definition != null else ""
	for definition in _definitions:
		var button := _species_buttons.get(definition.definition_id) as Button
		if button == null:
			continue
		button.text = definition.display_name
		button.button_pressed = definition.definition_id == _selected_species_id


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	material.metallic = 0.0
	return material


func _make_panel_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = Color(0.61, 0.70, 0.58, 0.78)
	style.set_border_width_all(1)
	style.set_corner_radius_all(13)
	style.set_content_margin_all(12.0)
	return style


func _make_button_style(highlighted: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.26, 0.38, 0.30, 0.98) if highlighted else Color(0.16, 0.25, 0.21, 0.96)
	style.border_color = Color("d5bd76") if highlighted else Color(0.49, 0.60, 0.48, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(9)
	style.set_content_margin_all(8.0)
	return style
