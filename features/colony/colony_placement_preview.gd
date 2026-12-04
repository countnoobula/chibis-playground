class_name ColonyPlacementPreview
extends Node3D

## Player-facing placement ghost and input shell. ColonyWorld owns every decision
## and commit; this node only proposes a snapped target and presents the result.

enum TouchAction { NONE, PLANT, CANCEL }

const AIM_DISTANCE_M := 3.25
const GRID_STEP_M := 0.25
const PREVIEW_INTERVAL_S := 0.12
const UNLOCK_REFRESH_INTERVAL_S := 0.35
const SAFE_AREA := preload("res://ui/layout/safe_area.gd")
const GOOD_TINT := Color(0.40, 0.95, 0.62, 0.55)
const BAD_TINT := Color(1.0, 0.36, 0.37, 0.58)

var runner: ParkourController
var world: ColonyWorld
var actor_id: StringName

var _canvas: CanvasLayer
var _hud_root: Control
var _status: Label
var _status_card: PaperStatusCard
var _hint: HudInputHint
var _plant_button: Button
var _cancel_button: Button
var _ghost_root: Node3D
var _ghost_mesh: MeshInstance3D
var _footprint: MeshInstance3D
var _selected_item_id: StringName = &""
var _definition: ColonyPlaceableDefinition
var _target := Vector3.ZERO
var _last_placed_tile := Vector2.INF
var _last_preview: Dictionary = {}
var _preview_enabled := false
var _cancelled := false
var _preview_timer := 0.0
var _unlock_refresh_timer := 0.0
var _feedback_timer := 0.0
var _request_counter := 0
var _status_lock_timer := 0.0
var _status_lock_text := ""
var _owned_touch_index := -1
var _owned_touch_action := TouchAction.NONE
var _submit_placement: Callable
var _pending_remote_placements: Dictionary[StringName, Dictionary] = {}
var _resolved_remote_placements: Dictionary[StringName, bool] = {}


func bind(player_runner: ParkourController, colony_world: ColonyWorld, player_actor_id: StringName,
		submit_placement: Callable = Callable()) -> void:
	runner = player_runner
	world = colony_world
	actor_id = player_actor_id
	_submit_placement = submit_placement
	if is_inside_tree():
		_bind_hotbar()
		_build_hud()
		_refresh_selection(true)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_ghost()
	if runner != null:
		_bind_hotbar()
	_build_hud()
	_refresh_selection(true)


func _exit_tree() -> void:
	if get_viewport() != null and get_viewport().size_changed.is_connected(_layout_hud):
		get_viewport().size_changed.disconnect(_layout_hud)
	if runner != null and runner.hotbar != null and runner.hotbar.selection_changed.is_connected(_on_hotbar_selection_changed):
		runner.hotbar.selection_changed.disconnect(_on_hotbar_selection_changed)
	cancel_active_touches()


func _bind_hotbar() -> void:
	if runner == null or runner.hotbar == null:
		return
	if not runner.hotbar.selection_changed.is_connected(_on_hotbar_selection_changed):
		runner.hotbar.selection_changed.connect(_on_hotbar_selection_changed)


func _build_ghost() -> void:
	if _ghost_root != null:
		return
	_ghost_root = Node3D.new()
	_ghost_root.name = "PlacementGhost"
	_ghost_root.visible = false
	add_child(_ghost_root)
	_ghost_mesh = MeshInstance3D.new()
	_ghost_mesh.name = "SaplingGhost"
	_ghost_root.add_child(_ghost_mesh)
	_footprint = MeshInstance3D.new()
	_footprint.name = "PlacementFootprint"
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	cylinder.height = 0.022
	cylinder.radial_segments = 40
	_footprint.mesh = cylinder
	_footprint.position.y = 0.018
	_ghost_root.add_child(_footprint)


func _build_hud() -> void:
	if _canvas != null or not is_inside_tree():
		return
	_canvas = CanvasLayer.new()
	_canvas.name = "PlacementHUD"
	_canvas.layer = 22
	add_child(_canvas)
	_hud_root = Control.new()
	_hud_root.name = "PlacementHUDRoot"
	_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.add_child(_hud_root)
	_hint = HudInputHint.new()
	_hud_root.add_child(_hint)
	_status_card = PaperStatusCard.new()
	_hud_root.add_child(_status_card)
	_status = Label.new()
	_status.name = "PlacementStatus"
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.add_theme_font_size_override("font_size", 18)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_card.add_child(_status)
	_plant_button = _make_action_button("PlantButton", "Plant")
	_cancel_button = _make_action_button("CancelButton", "Cancel")
	_plant_button.pressed.connect(_on_plant_pressed)
	_cancel_button.pressed.connect(_on_cancel_pressed)
	_hud_root.add_child(_plant_button)
	_hud_root.add_child(_cancel_button)
	get_viewport().size_changed.connect(_layout_hud)
	SAFE_AREA.watch(self, _layout_hud)
	_layout_hud()
	_sync_hud_visibility()


func _make_action_button(control_name: String, caption: String) -> Button:
	var button := Button.new()
	button.name = control_name
	button.text = caption
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	PaperStatusCard.style_action(button, 17)
	return button


func _layout_hud() -> void:
	if _hud_root == null:
		return
	var bounds := SAFE_AREA.view_bounds(get_viewport())
	var scale := clampf(minf(bounds.size.x / 760.0, bounds.size.y / 540.0), 0.78, 1.0)
	var button_size := Vector2(116.0 * scale, maxf(48.0 * scale, 48.0))
	var gap := 10.0 * scale
	var row_width := button_size.x * 2.0 + gap
	var top := bounds.end.y - button_size.y - gap - 58.0 - 14.0 - 12.0
	var center_x := bounds.get_center().x
	_plant_button.position = Vector2(center_x - row_width * 0.5, top)
	_plant_button.size = button_size
	_cancel_button.position = Vector2(center_x + gap * 0.5, top)
	_cancel_button.size = button_size
	var card_width := minf(560.0, maxf(1.0, bounds.size.x - 24.0))
	var needs_two_lines := is_instance_valid(_status) and _needs_two_lines(_status.text)
	var card_height := (82.0 if needs_two_lines else 56.0) * scale
	_status_card.position = Vector2(center_x - card_width * 0.5, top - card_height - 8.0 * scale)
	_status_card.size = Vector2(card_width, card_height)
	_status.add_theme_font_size_override("font_size", 17 if scale > 0.86 else 15)


func _resize_status_card_if_needed(previous_text: String) -> void:
	if not is_instance_valid(_status):
		return
	if _needs_two_lines(previous_text) != _needs_two_lines(_status.text):
		_layout_hud()


func _needs_two_lines(value: String) -> bool:
	return value.contains("\n") or value.length() > 72 or value.begins_with("Couldn't place:")


func _physics_process(delta: float) -> void:
	if runner == null or world == null or _is_modal_open():
		_feedback_timer = maxf(0.0, _feedback_timer - delta)
		_sync_hud_visibility()
		return
	_status_lock_timer = maxf(0.0, _status_lock_timer - delta)
	_feedback_timer = maxf(0.0, _feedback_timer - delta)
	if runner.hotbar != null and runner.hotbar.selected_item_id != _selected_item_id:
		_refresh_selection(true)
	elif _definition != null and not _preview_enabled and not _definition.required_unlock.is_empty():
		_unlock_refresh_timer -= delta
		if _unlock_refresh_timer <= 0.0:
			_unlock_refresh_timer = UNLOCK_REFRESH_INTERVAL_S
			_refresh_selection(false)
	if not _preview_enabled or _cancelled:
		_sync_hud_visibility()
		return
	_preview_timer -= delta
	if _preview_timer > 0.0:
		return
	_preview_timer = PREVIEW_INTERVAL_S
	_update_preview()
	_sync_hud_visibility()


func _refresh_selection(force: bool) -> void:
	if runner == null or runner.hotbar == null or runner.inventory == null:
		_set_inactive()
		return
	var selected_id := runner.hotbar.selected_item_id
	var item_definition := runner.inventory.get_definition(selected_id)
	var next_definition := item_definition.get_placeable_definition() if item_definition != null else null
	var next_enabled := next_definition != null and _is_unlocked(next_definition)
	if not force and selected_id == _selected_item_id and next_definition == _definition and next_enabled == _preview_enabled:
		return
	var previous_status := _status.text if is_instance_valid(_status) else ""
	if selected_id != _selected_item_id or next_definition != _definition or next_enabled != _preview_enabled:
		_status_lock_timer = 0.0
		_last_placed_tile = Vector2.INF
		_feedback_timer = 0.0
	_selected_item_id = selected_id
	_definition = next_definition
	_preview_enabled = next_enabled
	_cancelled = false
	_preview_timer = 0.0
	_unlock_refresh_timer = UNLOCK_REFRESH_INTERVAL_S
	if _preview_enabled:
		_prepare_ghost()
		_status.text = "%s · aim at a spot in the clearing" % _placeable_name()
	else:
		_last_preview.clear()
		_ghost_root.visible = false
	_sync_hud_visibility()
	_resize_status_card_if_needed(previous_status)


func _is_unlocked(definition: ColonyPlaceableDefinition) -> bool:
	if definition == null or definition.required_unlock.is_empty():
		return definition != null
	if world == null or actor_id.is_empty():
		return false
	var progress := world.progression_snapshot(actor_id)
	var unlocked_ids: Variant = progress.get("unlocked_ids", [])
	return (unlocked_ids is Array or unlocked_ids is PackedStringArray) \
		and unlocked_ids.has(definition.required_unlock)


func _prepare_ghost() -> void:
	if _definition == null:
		return
	_ghost_mesh.transform = Transform3D.IDENTITY
	var growth_mesh := _definition.growth_mesh
	var growth_poses: Variant = growth_mesh.get_meta("growth_pose_parameters", null) \
		if growth_mesh != null else null
	var has_sapling_growth_pose: bool = growth_mesh != null \
		and growth_mesh.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED \
		and growth_poses is PackedFloat32Array \
		and growth_poses.size() == growth_mesh.get_blend_shape_count() \
		and growth_poses.size() >= 2 \
		and is_zero_approx(float(growth_poses[0]))
	if has_sapling_growth_pose:
		_ghost_mesh.mesh = growth_mesh
		for index in range(growth_mesh.get_blend_shape_count()):
			_ghost_mesh.set_blend_shape_value(index, 1.0 if index == 0 else 0.0)
	else:
		_ghost_mesh.mesh = _definition.sapling_mesh
	if _ghost_mesh.mesh == null and _definition.feature_scene != null:
		var preview := _definition.feature_scene.instantiate() as Node3D
		if preview != null:
			var mesh_instance := _find_mesh_instance(preview)
			if mesh_instance != null:
				_ghost_mesh.mesh = mesh_instance.mesh
				_ghost_mesh.transform = mesh_instance.transform
			preview.free()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = GOOD_TINT
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_ghost_mesh.material_override = material
	var radius := maxf(_definition.footprint_radius_m, 0.25)
	_footprint.scale = Vector3(radius, 1.0, radius)
	var ring_material := StandardMaterial3D.new()
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.albedo_color = GOOD_TINT
	_footprint.material_override = ring_material


func _find_mesh_instance(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D:
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_instance(child)
		if found != null:
			return found
	return null


func _update_preview() -> void:
	if runner == null or runner.camera_ctrl == null or _definition == null:
		return
	var previous_status := _status.text
	var forward := runner.camera_ctrl.get_forward_xz().normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD
	_target = runner.global_position + forward * AIM_DISTANCE_M
	_target.x = snappedf(_target.x, GRID_STEP_M)
	_target.z = snappedf(_target.z, GRID_STEP_M)
	if Vector2(_target.x, _target.z) == _last_placed_tile:
		_last_preview.clear()
		_ghost_root.hide()
		if _status_lock_timer <= 0.0:
			_status.text = "Aim at another spot to place again"
		_update_plant_button()
		_resize_status_card_if_needed(previous_status)
		return
	_last_preview = world.preview_placement(actor_id, _selected_item_id, _target)
	var resolved_position: Vector3 = _last_preview.get("position", _target)
	_ghost_root.global_position = resolved_position
	_ghost_root.visible = _ghost_mesh.mesh != null
	var valid := bool(_last_preview.get("ok", false))
	var ghost_material := _ghost_mesh.material_override as StandardMaterial3D
	var ring_material := _footprint.material_override as StandardMaterial3D
	if ghost_material != null:
		ghost_material.albedo_color = GOOD_TINT if valid else BAD_TINT
	if ring_material != null:
		ring_material.albedo_color = GOOD_TINT if valid else BAD_TINT
	if _status_lock_timer > 0.0:
		_status.text = _status_lock_text
	elif valid:
		_status.text = "%s · %s%s" % [_placeable_name(), _cost_caption(), _action_hint()]
	else:
		var reason := StringName(str(_last_preview.get("reason", "placement_rejected")))
		var supplied_text := String(_last_preview.get("reason_text", ""))
		var reason_caption := supplied_text if not supplied_text.is_empty() else _reason_text(reason)
		if reason == &"outside_clearing":
			reason_caption = _reason_text(reason)
		elif reason == &"insufficient_materials":
			reason_caption = _insufficient_cost_caption(_definition, _selected_item_id)
		_status.text = "%s · %s\nCan't %s here: %s%s" % [
			_placeable_name(), _cost_caption(), _confirm_caption().to_lower(), reason_caption, _action_hint()
		]
	_update_plant_button()
	_resize_status_card_if_needed(previous_status)


func _on_hotbar_selection_changed(_slot: int, _item_id: StringName) -> void:
	_refresh_selection(true)


func _input(event: InputEvent) -> void:
	if not _preview_enabled or _is_modal_open():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_F and not _has_command_modifier(event):
			_plant_action()
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_Q and not _has_command_modifier(event):
			_cancel_action()
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_Y:
			_plant_action()
			get_viewport().set_input_as_handled()
		elif event.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_cancel_action()
			get_viewport().set_input_as_handled()


func _has_command_modifier(event: InputEventKey) -> bool:
	return event.alt_pressed or event.ctrl_pressed or event.meta_pressed or event.shift_pressed


func _on_plant_pressed() -> void:
	_plant_action()


func _plant_action() -> void:
	if not _preview_enabled or _is_modal_open():
		return
	if _cancelled:
		_cancelled = false
		_preview_timer = 0.0
		_status.text = "%s · preview resumed" % _placeable_name()
		_update_plant_button()
		return
	if not bool(_last_preview.get("ok", false)):
		_update_preview()
		return
	var attempted_item_id := _selected_item_id
	var attempted_definition := _definition
	_request_counter += 1
	var request_id := StringName("%s/place/%d/%d" % [actor_id, Time.get_ticks_usec(), _request_counter])
	if not _pending_remote_placements.is_empty():
		return
	if _submit_placement.is_valid():
		var remote_result: Dictionary = _submit_placement.call(
			request_id, attempted_item_id, _target, runner.inventory.revision
		)
		if bool(remote_result.get("pending", false)):
			_pending_remote_placements[_request_key(request_id)] = {
				"item_id": attempted_item_id,
				"definition": attempted_definition,
				"target": _target,
			}
		_finish_plant_action(remote_result, attempted_item_id, attempted_definition, _target)
	else:
		var local_result := world.request_placement(
			actor_id, request_id, attempted_item_id, _target, runner.inventory.revision
		)
		_finish_plant_action(local_result, attempted_item_id, attempted_definition, _target)


func _finish_plant_action(
		result: Variant,
		attempted_item_id: StringName,
		attempted_definition: ColonyPlaceableDefinition,
		attempted_target: Vector3
) -> void:
	if result is Dictionary and bool(result.get("pending", false)):
		_status_lock_text = "Waiting for the Valley host…"
		_status_lock_timer = 30.0
		_status.text = _status_lock_text
	elif (result is ColonyPlacementResult and result.ok) \
			or (result is Dictionary and bool(result.get("ok", false))):
		_last_placed_tile = Vector2(attempted_target.x, attempted_target.z)
		if _ghost_root != null:
			_ghost_root.hide()
		_last_preview.clear()
		var remaining := runner.inventory.get_quantity(attempted_item_id)
		var item_name := _item_display_name(attempted_item_id)
		var placeable_name := attempted_definition.display_name if not attempted_definition.display_name.is_empty() else item_name
		if result is Dictionary:
			var replayed := bool(result.get("replayed", false))
			if replayed:
				_status_lock_text = "%s was already placed." % placeable_name
			elif attempted_definition.activity_id == &"planting":
				_status_lock_text = "Sapling planted."
			elif attempted_definition.activity_id == &"building":
				_status_lock_text = "%s built." % placeable_name
			else:
				_status_lock_text = "%s placed." % placeable_name
		elif attempted_definition.activity_id == &"planting":
			_status_lock_text = "Sapling planted · %d seed%s left" % [remaining, "" if remaining == 1 else "s"]
		elif attempted_definition.activity_id == &"building":
			_status_lock_text = "%s built · %d %s left" % [placeable_name, remaining, item_name]
		else:
			_status_lock_text = "%s placed · %d %s left" % [placeable_name, remaining, item_name]
		_status_lock_timer = 1.8 if remaining > 0 else 0.0
		_feedback_timer = 1.8 if remaining <= 0 else 0.0
		_status.text = _status_lock_text
		_preview_timer = 0.0
		_sync_hud_visibility()
	else:
		var reason: StringName = &"placement_rejected"
		var supplied_text := ""
		if result is ColonyPlacementResult:
			reason = result.reason
			supplied_text = result.reason_text
		elif result is Dictionary:
			reason = StringName(str(result.get("reason", "placement_rejected")))
			supplied_text = String(result.get("reason_text", ""))
		if reason == &"outside_clearing":
			supplied_text = "%s within the marked clearing." % _confirm_caption_for(attempted_definition)
		elif reason == &"insufficient_materials":
			supplied_text = _insufficient_cost_caption(attempted_definition, attempted_item_id)
		var placeable_name := attempted_definition.display_name if not attempted_definition.display_name.is_empty() else _item_display_name(attempted_item_id)
		var cost_caption := _cost_caption_for(attempted_definition)
		_status_lock_text = "%s · %s\nCouldn't place: %s" % [
			placeable_name, cost_caption,
			supplied_text if not supplied_text.is_empty() else _reason_text(reason)
		]
		_status_lock_text += _action_hint_for(attempted_definition)
		_status_lock_timer = 2.4
		_status.text = _status_lock_text
		_preview_timer = 0.0
		_update_preview()
	_update_plant_button()
	_layout_hud()


## Resolve a host receipt only when this view submitted its matching command.
## The saved target and item keep later camera or hotbar changes out of feedback.
func resolve_remote_result(request_id: StringName, result: Dictionary) -> bool:
	var key := _request_key(request_id)
	if _resolved_remote_placements.has(key):
		return true
	if not _pending_remote_placements.has(key):
		return false
	var attempt: Dictionary = _pending_remote_placements[key]
	_pending_remote_placements.erase(key)
	_remember_resolved_remote_placement(key)
	_finish_plant_action(
		result,
		StringName(str(attempt.get("item_id", ""))),
		attempt.get("definition") as ColonyPlaceableDefinition,
		attempt.get("target", _target)
	)
	return true


func _remember_resolved_remote_placement(key: StringName) -> void:
	_resolved_remote_placements[key] = true
	while _resolved_remote_placements.size() > 128:
		_resolved_remote_placements.erase(_resolved_remote_placements.keys()[0])


func _request_key(request_id: StringName) -> StringName:
	return StringName(String(request_id).replace("/", "-").replace(":", "-"))


func _on_cancel_pressed() -> void:
	_cancel_action()


func _cancel_action() -> void:
	if not _preview_enabled:
		return
	var previous_status := _status.text
	_cancelled = true
	_ghost_root.visible = false
	_status.text = "Placement paused · Resume to preview this item"
	_update_plant_button()
	_resize_status_card_if_needed(previous_status)
	_layout_hud()


## Called by TouchControlsHUD before it assigns a gameplay finger to MOVE/LOOK.
func handle_touch(event: InputEvent) -> bool:
	if not _preview_enabled or _is_modal_open() or not _hud_is_visible():
		return false
	if event is InputEventScreenTouch:
		if event.pressed and not event.canceled:
			if _owned_touch_index != -1:
				return false
			var action := _action_at(event.position)
			if action == TouchAction.NONE:
				return false
			_owned_touch_index = event.index
			_owned_touch_action = action
			return true
		if event.index != _owned_touch_index:
			return false
		var action_on_release := _action_at(event.position)
		var activated_action := _owned_touch_action
		cancel_active_touches()
		if not event.canceled and action_on_release == activated_action:
			_dispatch_action(activated_action)
		return true
	if event is InputEventScreenDrag and event.index == _owned_touch_index:
		return true
	return false


func cancel_active_touches() -> void:
	_owned_touch_index = -1
	_owned_touch_action = TouchAction.NONE


func set_menu_open(open: bool) -> void:
	if open:
		cancel_active_touches()
	_sync_hud_visibility()


func _action_at(point: Vector2) -> int:
	if _plant_button != null and _plant_button.get_global_rect().has_point(point):
		return TouchAction.PLANT
	if _cancel_button != null and _cancel_button.get_global_rect().has_point(point):
		return TouchAction.CANCEL
	return TouchAction.NONE


func _dispatch_action(action: int) -> void:
	if action == TouchAction.PLANT:
		_plant_action()
	elif action == TouchAction.CANCEL:
		_cancel_action()


func _set_inactive() -> void:
	_selected_item_id = &""
	_definition = null
	_preview_enabled = false
	_cancelled = false
	_last_preview.clear()
	if _ghost_root != null:
		_ghost_root.visible = false
	_sync_hud_visibility()


func _sync_hud_visibility() -> void:
	if _hud_root == null:
		return
	var modal_visible := not _is_modal_open()
	var preview_visible := _preview_enabled and modal_visible
	var feedback_visible := _feedback_timer > 0.0 and modal_visible
	var visible_now := preview_visible or feedback_visible
	_hud_root.visible = visible_now
	_plant_button.visible = preview_visible
	_cancel_button.visible = preview_visible
	_status_card.visible = preview_visible or feedback_visible
	_update_plant_button()


func _update_plant_button() -> void:
	if _plant_button == null:
		return
	_plant_button.text = "Resume" if _cancelled else _confirm_caption()
	_plant_button.disabled = not _cancelled and (
		not bool(_last_preview.get("ok", false)) or not _pending_remote_placements.is_empty()
	)


func _hud_is_visible() -> bool:
	return _hud_root != null and _hud_root.visible


func _is_modal_open() -> bool:
	return runner == null or runner.chibi_input == null or runner.chibi_input.is_menu_open() or get_tree().paused


func _confirm_caption() -> String:
	return _confirm_caption_for(_definition)


func _confirm_caption_for(definition: ColonyPlaceableDefinition) -> String:
	if definition != null and definition.activity_id == &"planting":
		return "Plant"
	return "Build" if definition != null and definition.activity_id == &"building" else "Place"


func _placeable_name() -> String:
	if _definition != null and not _definition.display_name.is_empty():
		return _definition.display_name
	return _item_display_name(_selected_item_id)


func _cost_caption() -> String:
	return _cost_caption_for(_definition)


func _cost_caption_for(definition: ColonyPlaceableDefinition) -> String:
	var parts := PackedStringArray()
	if definition == null:
		return "No materials"
	for item_id: StringName in definition.material_costs:
		parts.append("%d %s" % [definition.material_costs[item_id], _item_display_name(item_id)])
	return ", ".join(parts) if not parts.is_empty() else "No materials"


func _insufficient_cost_caption(
		definition: ColonyPlaceableDefinition = null,
		item_id: StringName = &""
) -> String:
	var shortages := PackedStringArray()
	var cost_definition := definition if definition != null else _definition
	if cost_definition == null:
		return "Gather the required materials first."
	for cost_item_id: StringName in cost_definition.material_costs:
		var required := int(cost_definition.material_costs[cost_item_id])
		var have := runner.inventory.get_quantity(cost_item_id) if runner.inventory != null else 0
		if have < required:
			var name := _item_display_name(cost_item_id)
			if cost_item_id == item_id and name.is_empty():
				name = String(item_id)
			shortages.append("Need %d %s; you have %d" % [required, name, have])
	return "; ".join(shortages) if not shortages.is_empty() else "Gather the listed materials first."


func _action_hint() -> String:
	return _action_hint_for(_definition)


func _action_hint_for(definition: ColonyPlaceableDefinition) -> String:
	return _hint.for_device(
		" · %s F · Cancel Q" % _confirm_caption_for(definition),
		" · %s North · Cancel Right shoulder" % _confirm_caption_for(definition),
		"")


func _item_display_name(item_id: StringName) -> String:
	if runner != null and runner.inventory != null:
		var item_definition := runner.inventory.get_definition(item_id)
		if item_definition != null:
			return item_definition.display_name
	return String(item_id)


func _reason_text(reason: StringName) -> String:
	match reason:
		&"ground_unavailable", &"invalid_ground", &"too_steep", &"steep_ground":
			return "Choose firm, flatter ground."
		&"too_close":
			return "Step back to give the build some room."
		&"water":
			return "Choose dry ground away from water."
		&"path_clearance":
			return "Leave the walking path clear."
		&"occupied", &"object_id_reclaimed":
			return "This spot is already occupied."
		&"insufficient_materials":
			return "Gather the listed materials."
		&"selected_item_not_a_cost":
			return "Select one of the listed materials."
		&"required_unlock_missing":
			return "Earn the required Colony Craft unlock."
		&"out_of_reach":
			return "Move closer to %s here." % _confirm_caption().to_lower()
		&"outside_clearing":
			return "%s within the marked clearing." % _confirm_caption()
		&"chunk_loading":
			return "Wait for this part of the clearing to load."
		&"invalid_target", &"definition_invalid", &"placement_validation_unavailable":
			return "Choose another spot in the clearing."
		_:
			return String(reason).replace("_", " ").capitalize()
