@tool
extends EditorPlugin

const PLACEMENT_SCRIPT: Script = preload("res://features/water/river/river_placement_3d.gd")
const SECTION_SCRIPT: Script = preload("res://features/water/river/river_section_3d.gd")
const RIVER_GIZMO_SCRIPT: Script = preload("res://addons/chibi_river/river_gizmo.gd")

var river_gizmo: EditorNode3DGizmoPlugin
var placement_panel: VBoxContainer
var status_label: Label
var place_button: Button
var finish_button: Button
var add_point_button: Button
var remove_point_button: Button
var refit_button: Button

var _placement: Node3D
var _terrain: Node3D
var _placing_points: bool = false
var _finish_after_next_point: bool = false


func _enter_tree() -> void:
	river_gizmo = RIVER_GIZMO_SCRIPT.new()
	river_gizmo.undo_redo = get_undo_redo()
	add_node_3d_gizmo_plugin(river_gizmo)
	_build_panel()
	add_control_to_dock(DOCK_SLOT_RIGHT_BL, placement_panel)
	get_editor_interface().get_selection().selection_changed.connect(_on_selection_changed)
	get_editor_interface().get_selection().selection_changed.connect(_refresh_panel)
	scene_changed.connect(_on_scene_changed)
	_refresh_selection()
	_refresh_panel()


func _exit_tree() -> void:
	if get_editor_interface().get_selection().selection_changed.is_connected(_on_selection_changed):
		get_editor_interface().get_selection().selection_changed.disconnect(_on_selection_changed)
	if get_editor_interface().get_selection().selection_changed.is_connected(_refresh_panel):
		get_editor_interface().get_selection().selection_changed.disconnect(_refresh_panel)
	if scene_changed.is_connected(_on_scene_changed):
		scene_changed.disconnect(_on_scene_changed)
	if placement_panel != null:
		remove_control_from_docks(placement_panel)
		placement_panel.queue_free()
	if river_gizmo != null:
		remove_node_3d_gizmo_plugin(river_gizmo)


func _build_panel() -> void:
	placement_panel = VBoxContainer.new()
	placement_panel.name = "Chibi River"
	placement_panel.custom_minimum_size = Vector2(190.0, 0.0)

	var heading := Label.new()
	heading.text = "River Placement"
	heading.add_theme_font_size_override("font_size", 16)
	placement_panel.add_child(heading)

	status_label = Label.new()
	status_label.name = "Status"
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(190.0, 58.0)
	placement_panel.add_child(status_label)

	place_button = Button.new()
	place_button.name = "Place River"
	place_button.text = "Place River"
	place_button.pressed.connect(_on_place_pressed)
	placement_panel.add_child(place_button)

	finish_button = Button.new()
	finish_button.name = "Finish"
	finish_button.text = "Finish"
	finish_button.pressed.connect(finish_placement)
	placement_panel.add_child(finish_button)

	add_point_button = Button.new()
	add_point_button.name = "Add Point"
	add_point_button.text = "Add Point at Click"
	add_point_button.pressed.connect(_on_add_point_pressed)
	placement_panel.add_child(add_point_button)

	remove_point_button = Button.new()
	remove_point_button.name = "Remove Point"
	remove_point_button.text = "Remove Point"
	remove_point_button.pressed.connect(remove_selected_point)
	placement_panel.add_child(remove_point_button)

	refit_button = Button.new()
	refit_button.name = "Refit to Terrain"
	refit_button.text = "Refit to Terrain"
	refit_button.tooltip_text = "Recompute each waterline from the current Terrain3D surface and the saved bed offset."
	refit_button.pressed.connect(refit_to_terrain)
	placement_panel.add_child(refit_button)

	var hint := Label.new()
	hint.text = "Click along the channel to add points. Escape finishes placement. Drag center, bank, and waterline handles to refine the path."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(190.0, 64.0)
	placement_panel.add_child(hint)


func _on_place_pressed() -> void:
	begin_placement()


func _on_add_point_pressed() -> void:
	if not _is_live_placement(_placement):
		_set_status("Select a river path before adding a point.")
		return
	_placing_points = true
	_finish_after_next_point = true
	_set_status("Click the terrain once to add a point.")


func _on_selection_changed() -> void:
	_refresh_selection()
	_refresh_panel()


func _on_scene_changed(_root: Node) -> void:
	_placement = null
	_terrain = null
	_placing_points = false
	_finish_after_next_point = false
	_refresh_selection()
	_refresh_panel()


func _handles(object: Object) -> bool:
	return _is_placement(object) or (_is_section(object) and _is_placement(object.get_parent()))


func _edit(object: Object) -> void:
	if _is_section(object) and _is_placement(object.get_parent()):
		_placement = object.get_parent()
		_terrain = _get_terrain_for_placement(_placement)
	elif _is_placement(object):
		_placement = object
		_terrain = _get_terrain_for_placement(_placement)
	else:
		_placement = null
		_terrain = null
	_refresh_panel()


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> AfterGUIInput:
	if not _placing_points or not _is_live_placement(_placement):
		return AFTER_GUI_INPUT_PASS
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		finish_placement()
		return AFTER_GUI_INPUT_STOP
	if not (event is InputEventMouseButton):
		return AFTER_GUI_INPUT_PASS
	var mouse_event := event as InputEventMouseButton
	if not mouse_event.pressed or mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return AFTER_GUI_INPUT_PASS
	if Input.is_key_pressed(KEY_ALT):
		return AFTER_GUI_INPUT_PASS

	var position := _terrain_intersection(camera, mouse_event.position)
	if position == null:
		_set_status("No Terrain3D surface at that click. Move over a loaded terrain region.")
		return AFTER_GUI_INPUT_STOP
	if add_point_at(position) == null:
		return AFTER_GUI_INPUT_STOP
	if _finish_after_next_point:
		_finish_after_next_point = false
		finish_placement()
	else:
		_set_status("Point added. Continue clicking, or choose Finish.")
	return AFTER_GUI_INPUT_STOP


## Public entry point used by the placement dock and editor harnesses.
func begin_placement(terrain: Node = null) -> Node3D:
	if terrain == null:
		for selected in get_editor_interface().get_selection().get_selected_nodes():
			if _is_section(selected) and _is_placement(selected.get_parent()):
				_placement = selected.get_parent()
				_terrain = _get_terrain_for_placement(_placement)
				_placing_points = true
				_finish_after_next_point = false
				_set_status("Click the terrain to add ordered river points.")
				return _placement
			if _is_placement(selected):
				_placement = selected
				_terrain = _get_terrain_for_placement(selected)
				_placing_points = true
				_finish_after_next_point = false
				_set_status("Click the terrain to add ordered river points.")
				return _placement
			if _is_terrain(selected):
				terrain = selected
				break
	if not _is_terrain(terrain):
		_set_status("Select a Terrain3D node to place a river.")
		return null
	var scene_root := get_editor_interface().get_edited_scene_root()
	if scene_root == null or not scene_root.is_ancestor_of(terrain):
		_set_status("The selected Terrain3D node must belong to the open scene.")
		return null

	var created: Node3D = PLACEMENT_SCRIPT.new()
	created.name = "RiverPlacement"
	created.set("terrain_path", NodePath("../" + str(scene_root.get_path_to(terrain))))
	var parent := scene_root
	var undo_redo := get_undo_redo()
	undo_redo.create_action("Create river placement", UndoRedo.MERGE_DISABLE, scene_root)
	undo_redo.add_do_method(parent, "add_child", created, true)
	undo_redo.add_do_property(created, "owner", scene_root)
	undo_redo.add_undo_method(parent, "remove_child", created)
	undo_redo.add_do_reference(created)
	undo_redo.commit_action()
	_placement = created
	_terrain = terrain
	get_editor_interface().get_selection().clear()
	get_editor_interface().get_selection().add_node(created)
	_placing_points = true
	_finish_after_next_point = false
	_set_status("Click the terrain to add ordered river points.")
	return created


func finish_placement() -> void:
	_placing_points = false
	_finish_after_next_point = false
	if _is_live_placement(_placement):
		_set_status(_placement_status("Placement finished."))
	else:
		_set_status("Placement finished. Select Terrain3D to start another path.")
	_refresh_panel()


## Adds a path point at a world-space Terrain3D hit.
func add_point_at(world_position: Vector3) -> Node3D:
	if not _is_live_placement(_placement) or not world_position.is_finite():
		return null
	var river := _placement as RiverPlacement3D
	var waterline := river.get_fitted_waterline(world_position)
	if not is_finite(waterline):
		_set_status("No Terrain3D surface data at that point. The path point was skipped.")
		return null
	var sections := river.get_sections()
	var section := RiverSection3D.new()
	section.name = "Section_%02d" % sections.size()
	var index := sections.size()
	if _finish_after_next_point and sections.size() >= 2:
		var point := Vector2(world_position.x, world_position.z)
		index = _nearest_segment(sections, point) + 1
		var start := sections[index - 1]
		var end := sections[index]
		var start_xz := Vector2(start.global_position.x, start.global_position.z)
		var segment := Vector2(end.global_position.x, end.global_position.z) - start_xz
		var fraction := 0.5
		if not segment.is_zero_approx():
			fraction = clampf((point - start_xz).dot(segment) / segment.length_squared(), 0.0, 1.0)
		waterline = lerpf(start.global_position.y, end.global_position.y, fraction)
		section.left_width = lerpf(start.left_width, end.left_width, fraction)
		section.right_width = lerpf(start.right_width, end.right_width, fraction)
		section.bed_offset = lerpf(start.bed_offset, end.bed_offset, fraction)
		section.speed = lerpf(start.speed, end.speed, fraction)
	world_position.y = waterline
	section.position = river.to_local(world_position)
	var undo_redo := get_undo_redo()
	undo_redo.create_action("Add river point", UndoRedo.MERGE_DISABLE, get_editor_interface().get_edited_scene_root())
	undo_redo.add_do_method(river, "insert_section", index, section)
	undo_redo.add_undo_method(river, "remove_section", section)
	undo_redo.add_do_reference(section)
	undo_redo.commit_action()
	_refresh_panel()
	return section


func _nearest_segment(sections: Array[RiverSection3D], point: Vector2) -> int:
	var best_index := 0
	var best_distance := INF
	for index in range(sections.size() - 1):
		var a := sections[index].global_position
		var b := sections[index + 1].global_position
		var closest := Geometry2D.get_closest_point_to_segment(point, Vector2(a.x, a.z), Vector2(b.x, b.z))
		var distance := point.distance_squared_to(closest)
		if distance < best_distance:
			best_distance = distance
			best_index = index
	return best_index

func remove_selected_point() -> bool:
	if not _is_live_placement(_placement):
		_set_status("Select a river path before removing a point.")
		return false
	var sections: Array = _placement.call("get_sections")
	if sections.is_empty():
		_set_status("This river path has no points to remove.")
		return false
	var section: Node3D = _selected_section(sections)
	var index: int = _placement.call("get_section_index", section)
	var undo_redo := get_undo_redo()
	undo_redo.create_action("Remove river point", UndoRedo.MERGE_DISABLE, get_editor_interface().get_edited_scene_root())
	undo_redo.add_do_method(_placement, "remove_section", section)
	undo_redo.add_do_method(_placement, "notify_path_changed")
	undo_redo.add_undo_method(_placement, "insert_section", index, section)
	undo_redo.add_undo_method(_placement, "notify_path_changed")
	undo_redo.add_undo_reference(section)
	undo_redo.commit_action()
	_set_status("Removed point %d. Undo restores it in the same place." % (index + 1))
	_refresh_panel()
	return true


func refit_to_terrain() -> bool:
	if not _is_live_placement(_placement):
		_set_status("Select a river path before refitting.")
		return false
	var before := _capture_snapshot(_placement)
	var refit_result: Dictionary = _placement.call("refit_to_terrain")
	var after := _capture_snapshot(_placement)
	var diagnostics: PackedStringArray = refit_result.get("messages", PackedStringArray())
	var undo_redo := get_undo_redo()
	undo_redo.create_action("Refit river to terrain", UndoRedo.MERGE_DISABLE, get_editor_interface().get_edited_scene_root())
	undo_redo.add_do_method(self, "_apply_snapshot", _placement, after)
	undo_redo.add_undo_method(self, "_apply_snapshot", _placement, before)
	undo_redo.commit_action(false)
	if diagnostics.is_empty():
		_set_status("Refit complete. The saved bed offset and water depth were preserved.")
	else:
		_set_status("Refit complete with notes: %s" % "; ".join(diagnostics))
	_refresh_panel()
	return true


func _apply_snapshot(placement: Node3D, snapshot: Array[Dictionary]) -> void:
	var sections: Array = placement.call("get_sections")
	for i in mini(sections.size(), snapshot.size()):
		var section: Node3D = sections[i]
		section.global_position = snapshot[i].position
		section.set("left_width", snapshot[i].left_width)
		section.set("right_width", snapshot[i].right_width)
		section.set("bed_offset", snapshot[i].bed_offset)
		section.set("speed", snapshot[i].speed)
	placement.call("notify_path_changed")


func _capture_snapshot(placement: Node3D) -> Array[Dictionary]:
	var snapshot: Array[Dictionary] = []
	for section in placement.call("get_sections"):
		snapshot.append({
			"position": section.global_position,
			"left_width": float(section.get("left_width")),
			"right_width": float(section.get("right_width")),
			"bed_offset": float(section.get("bed_offset")),
			"speed": float(section.get("speed")),
		})
	return snapshot


func _selected_section(sections: Array) -> Node3D:
	for selected in get_editor_interface().get_selection().get_selected_nodes():
		if _is_section(selected) and selected.get_parent() == _placement:
			return selected
	return sections[sections.size() - 1]


func _terrain_intersection(camera: Camera3D, screen_position: Vector2) -> Variant:
	if not _is_live_placement(_placement):
		return null
	var terrain := _get_terrain_for_placement(_placement) as Terrain3D
	if terrain == null or terrain.data == null:
		_set_status("Set the river's Terrain Path to a loaded Terrain3D node.")
		return null
	var origin := camera.project_ray_origin(screen_position)
	var direction := camera.project_ray_normal(screen_position)
	# GPU intersections return the previous frame's result. A click needs a hit on this ray.
	var contact := terrain.get_intersection(origin, direction, false)
	if not contact.is_finite() or contact.z > 3.4e38:
		return null
	# Terrain3D's CPU intersection advances in one-metre steps. Refine the final step.
	var above := contact - direction
	for _refinement in 8:
		var midpoint := above.lerp(contact, 0.5)
		var ground_height := terrain.data.get_surface_height(midpoint)
		if is_finite(ground_height) and midpoint.y <= ground_height:
			contact = midpoint
		else:
			above = midpoint
	return contact


func _refresh_selection() -> void:
	var selected_placement: Node3D
	var selected_terrain: Node3D
	for selected in get_editor_interface().get_selection().get_selected_nodes():
		if _is_placement(selected):
			selected_placement = selected
			break
		if _is_section(selected) and _is_placement(selected.get_parent()):
			selected_placement = selected.get_parent()
			break
		if _is_terrain(selected):
			selected_terrain = selected
	if selected_placement != null:
		_placement = selected_placement
		_terrain = _get_terrain_for_placement(_placement)
	elif selected_terrain != null:
		_terrain = selected_terrain
		_placement = null
		_placing_points = false
		_finish_after_next_point = false
	else:
		_placement = null
		_terrain = null
		_placing_points = false
		_finish_after_next_point = false


func _refresh_panel() -> void:
	if placement_panel == null:
		return
	var has_placement := _is_live_placement(_placement)
	var has_terrain := _is_terrain(_terrain)
	place_button.disabled = not has_terrain and not has_placement
	finish_button.disabled = not _placing_points
	add_point_button.disabled = not has_placement or _placing_points
	remove_point_button.disabled = not has_placement or _placement.call("get_sections").is_empty()
	refit_button.disabled = not has_placement
	if _placing_points:
		_set_status("Click Terrain3D to add points. Escape finishes placement.")
	elif has_placement:
		_set_status(_placement_status("River path selected."))
	elif has_terrain:
		_set_status("Terrain3D selected. Choose Place River to start a saved path.")
	else:
		_set_status("Select Terrain3D or an existing RiverPlacement3D node.")


func _placement_status(prefix: String) -> String:
	if not _is_live_placement(_placement):
		return prefix
	var diagnostics: PackedStringArray = _placement.call("get_diagnostics")
	if diagnostics.is_empty():
		return "%s\nSections: %d" % [prefix, _placement.call("get_sections").size()]
	return "%s\n%s" % [prefix, "; ".join(diagnostics)]


func _set_status(message: String) -> void:
	if status_label != null:
		status_label.text = message


func _get_terrain_for_placement(placement: Node) -> Node3D:
	if not _is_live_placement(placement):
		return null
	var path: NodePath = placement.get("terrain_path")
	if path.is_empty():
		return null
	var resolved := placement.get_node_or_null(path)
	if _is_terrain(resolved):
		return resolved
	return null


func _is_placement(node: Object) -> bool:
	return node is Node3D and node.get_script() == PLACEMENT_SCRIPT


func _is_section(node: Object) -> bool:
	return node is Node3D and node.get_script() == SECTION_SCRIPT


func _is_live_placement(node: Object) -> bool:
	return _is_placement(node) and node.is_inside_tree()


func _is_terrain(node: Object) -> bool:
	return node is Node3D and node.get_class() == "Terrain3D"
