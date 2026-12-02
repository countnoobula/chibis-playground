class_name FirstStepsGatherControls
extends CanvasLayer

## Local prompts for asking Fern to gather and withdrawing accepted bin stock.
## ColonyWorld remains authoritative for every order, withdrawal, and delivery.

const CLEARING_CELL := Vector2i.ZERO
const SUPPLY_BIN := &"colony.supply_bin"
const FERN_RANGE_M := 4.0
const WITHDRAW_RANGE_M := 3.1
const ACTIVE_PHASES := [&"pending", &"outbound", &"working", &"delivering"]
const CANCELLABLE_PHASES := [&"pending", &"outbound", &"working"]
const PICK_UP_ACTION: StringName = &"pick_up"
const JOURNAL_FONT := preload("res://ui/menu/berry_journal_font.tres")
const SAFE_AREA_SCRIPT := preload("res://ui/layout/safe_area.gd")
const BRANCH_WOOD: StringName = &"material.branch_wood"
const SUPPLY_BIN_DEFINITION: ColonyPlaceableDefinition = preload("res://features/colony/placeables/supply_bin.tres")

var runner: ParkourController
var world: ColonyWorld
var actor_id: StringName
var worker_id: StringName
var home: Vector3
var withdraw_request: Callable
var gather_request: Callable
var cancel_request: Callable
var _panel: PanelContainer
var _label: Label
var _button: Button
var _layout_viewport: Viewport
var _job: Dictionary = {}
var _bin_id := &""
var _near_bin_id := &""
var _button_mode: StringName = &""
var _request_prefix := ""
var _sequence := 0
var _refresh_elapsed := 0.0
var _touch_index := -1
var _menu_open := false
var _toast := ""
var _toast_time := 0.0


func configure(
		player: ParkourController, colony: ColonyWorld, player_id: StringName,
		fairy_id: StringName, perch: Vector3, withdraw: Callable = Callable(),
		gather: Callable = Callable(), cancel: Callable = Callable()) -> void:
	runner = player
	world = colony
	actor_id = player_id
	worker_id = fairy_id
	home = perch
	withdraw_request = withdraw
	gather_request = gather
	cancel_request = cancel
	_job = world.gather_job_for_worker(worker_id)
	world.gather_order_updated.connect(_on_order_updated)
	_refresh()


func _ready() -> void:
	layer = 22
	_request_prefix = Crypto.new().generate_random_bytes(8).hex_encode()
	_panel = PanelContainer.new()
	_panel.name = "FernPrompt"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#fff1e1")
	panel_style.border_color = Color("#ae775f")
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(12)
	panel_style.content_margin_left = 12.0
	panel_style.content_margin_right = 9.0
	panel_style.content_margin_top = 6.0
	panel_style.content_margin_bottom = 6.0
	_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.position.y = 18.0
	_panel.hide()

	var content := VBoxContainer.new()
	content.name = "FernPromptContents"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	_panel.add_child(content)
	_label = Label.new()
	_label.name = "FernStatus"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", JOURNAL_FONT)
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Color("#4f1939"))
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	content.add_child(_label)
	var action_row := HBoxContainer.new()
	action_row.name = "FernActionRow"
	action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(action_row)
	_button = Button.new()
	_button.name = "FernOrderButton"
	_button.custom_minimum_size = Vector2(160, 48)
	_button.focus_mode = Control.FOCUS_ALL
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.add_theme_font_override("font", JOURNAL_FONT)
	_button.add_theme_font_size_override("font_size", 14)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		_button.add_theme_color_override(color, Color("#4f1939"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#d8e8bb")
	normal.set_corner_radius_all(9)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#c6df9f")
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color("#7b3158")
	focus.set_border_width_all(3)
	_button.add_theme_stylebox_override("normal", normal)
	_button.add_theme_stylebox_override("hover", hover)
	_button.add_theme_stylebox_override("pressed", hover)
	_button.add_theme_stylebox_override("focus", focus)
	var disabled_style := normal.duplicate() as StyleBoxFlat
	disabled_style.bg_color = Color("#e6dccd")
	_button.add_theme_stylebox_override("disabled", disabled_style)
	_button.pressed.connect(_send_request)
	action_row.add_child(_button)
	_layout_viewport = get_viewport()
	if is_instance_valid(_layout_viewport):
		_layout_viewport.size_changed.connect(_layout)
	SAFE_AREA_SCRIPT.watch(self, _layout)
	_layout()


func _exit_tree() -> void:
	if is_instance_valid(_layout_viewport) and _layout_viewport.size_changed.is_connected(_layout):
		_layout_viewport.size_changed.disconnect(_layout)
	_layout_viewport = null


func _layout() -> void:
	if not is_inside_tree() or not is_instance_valid(_panel):
		return
	var viewport := get_viewport()
	var viewport_rect := viewport.get_visible_rect()
	var safe_bounds: Rect2 = SAFE_AREA_SCRIPT.view_bounds(viewport)
	_panel.custom_minimum_size.x = minf(560.0, maxf(240.0, safe_bounds.size.x - 24.0))
	_panel.position.x = safe_bounds.get_center().x - viewport_rect.size.x * 0.5
	_panel.position.y = safe_bounds.position.y + 18.0


func _process(delta: float) -> void:
	_toast_time = maxf(_toast_time - delta, 0.0)
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.16:
		_refresh_elapsed = 0.0
		_refresh()


func _refresh() -> void:
	if _panel == null or not is_instance_valid(runner) or not is_instance_valid(world):
		return
	var fern_distance := runner.global_position.distance_to(home)
	var fern_near := fern_distance <= FERN_RANGE_M
	_bin_id = _closest_bin()
	_near_bin_id = _bin_id if _bin_id != &"" \
		and _bin_distance_squared(_bin_id) <= WITHDRAW_RANGE_M * WITHDRAW_RANGE_M else &""
	var near_bin := not _near_bin_id.is_empty()
	var can_show := not _menu_open and (fern_near or near_bin)
	_panel.visible = can_show
	if not can_show:
		_button.visible = false
		_button_mode = &""
		return

	var phase := StringName(str(_job.get("phase", "")))
	var has_active_job := phase in ACTIVE_PHASES
	var can_cancel := fern_near and phase in CANCELLABLE_PHASES
	var returning := phase == &"cancelled" and world.world_clock_tick < int(_job.get("phase_end_tick", 0))
	var bin_count := world.get_bin_delivered_count(_near_bin_id) if near_bin else 0
	var traveller_stage := world.lookout_traveller_stage()
	var touch_controls := runner.touch_hud != null and runner.touch_hud.touch_visible
	var button_size := Vector2(170.0, 52.0) if touch_controls else Vector2(160.0, 48.0)
	_button.custom_minimum_size = button_size
	_button.visible = false
	_button.disabled = false
	_button_mode = &""
	var status := ""

	if near_bin and bin_count > 0 and traveller_stage == &"discovered":
		_button_mode = &"withdraw"
		_button.visible = true
		_button.text = "Withdraw 1 wood" if touch_controls else "Withdraw 1 wood · E"
		_button.tooltip_text = "Take one Branch Wood from Fern’s Supply Bin."
		status = "Supply Bin · %d Branch Wood" % bin_count
	elif can_cancel:
		_button_mode = &"cancel"
		_button.visible = true
		_button.text = "Cancel order" if touch_controls else "Cancel · H"
		_button.tooltip_text = "Cancel Fern’s active gathering order."
		status = _phase_caption(phase)
	elif has_active_job or returning:
		status = _phase_caption(phase) if has_active_job else "Fern · Returning to the perch"
	elif fern_near and not _bin_id.is_empty():
		var readiness := world.gather_order_readiness(actor_id, worker_id, _bin_id)
		if bool(readiness.get("ok", false)):
			_button_mode = &"gather"
			_button.visible = true
			var recovery := bool(readiness.get("recovery_delivery", false))
			_button.text = "Recover wood" if recovery and touch_controls \
				else ("Gather wood" if touch_controls else "Gather · H")
			_button.tooltip_text = "Ask Fern to gather and deliver Branch Wood."
			status = "Fern · One-time recovery delivery" if recovery else "Fern · Ready to gather"
		else:
			status = "Withdraw Branch Wood from a Supply Bin before gathering again" \
				if bool(readiness.get("branch_wood_in_bin", false)) \
				else _readiness_caption(StringName(str(readiness.get("reason", ""))))
	elif near_bin:
		if bin_count <= 0:
			status = "Supply Bin · No Branch Wood to withdraw"
		elif traveller_stage == &"undiscovered":
			status = "Check in with the Lookout traveller first."
		else:
			status = "The traveller is resting · the bench project is complete"
	else:
		if _bin_id.is_empty():
			status = _supply_bin_guidance(touch_controls)
		else:
			status = "Fern · Approach to give an order"

	if _toast_time > 0.0:
		_label.text = _toast
	else:
		_label.text = status


func _supply_bin_guidance(touch_controls: bool) -> String:
	var required := int(SUPPLY_BIN_DEFINITION.material_costs.get(BRANCH_WOOD, 0))
	var have := runner.inventory.get_quantity(BRANCH_WOOD) if runner.inventory != null else 0
	var missing := maxi(required - have, 0)
	var collect_step := ""
	if missing > 0:
		collect_step = "Gather %d Branch Wood at the clearing sign, then " % missing
	if touch_controls:
		return "%sOpen Gear and assign Branch Wood to a shortcut. Tap its hotbar slot, aim near Fern, then tap Build to place a Supply Bin." % collect_step
	return "%sOpen Gear and assign Branch Wood to shortcut 1–3. Select it with 1–3, aim near Fern, then press F to place a Supply Bin." % collect_step


func _closest_bin() -> StringName:
	var closest := INF
	var object_id := &""
	for placement: Dictionary in world.placements_for_cell(CLEARING_CELL):
		if placement.get("definition_id", &"") != SUPPLY_BIN:
			continue
		var placed: Transform3D = placement.transform
		var distance := runner.global_position.distance_squared_to(placed.origin)
		if distance < closest:
			closest = distance
			object_id = StringName(placement.object_id)
	return object_id


func _bin_distance_squared(object_id: StringName) -> float:
	for placement: Dictionary in world.placements_for_cell(CLEARING_CELL):
		if placement.get("object_id", &"") == object_id:
			var placed: Transform3D = placement.transform
			return runner.global_position.distance_squared_to(placed.origin)
	return INF


func _phase_caption(phase: StringName) -> String:
	match phase:
		&"pending": return "Fern · Order accepted"
		&"outbound": return "Fern · Flying to the patch"
		&"working": return "Fern · Gathering wood"
		&"delivering": return "Fern · Carrying wood to the bin"
		&"cancelled": return "Fern · Returning to the perch"
		&"delivered": return "Fern · Wood delivered"
	return "Fern · Ready to gather"


func _readiness_caption(reason: StringName) -> String:
	match reason:
		&"patch_depleted": return "Fern · The branch patch needs time to recover"
		&"supply_bin_stock_available": return "Withdraw the Branch Wood already in a Supply Bin"
		&"lookout_traveller_not_ready": return "Check in with the Lookout traveller first"
		&"recovery_delivery_used": return "Fern · Her one recovery delivery has been used"
		&"recovery_delivery_reserved": return "Fern · Recovery wood is already on its way"
		&"branch_wood_already_available": return "You already have Branch Wood to use"
		&"required_unlock_missing": return "Reach Colony Craft level 2 first"
		&"insufficient_materials": return "Collect 2 River Pebbles before recovery"
		&"worker_busy": return "Fern is already carrying out an order"
		&"supply_bin_unavailable": return "Build a Supply Bin before giving this order"
		&"actor_out_of_range": return "Move closer to Fern to give this order"
	return "Fern · Not ready for a gathering order"


func _send_request() -> void:
	if not _button.is_visible_in_tree() or _button.disabled:
		return
	match _button_mode:
		&"withdraw":
			_send_withdrawal()
		&"cancel":
			_send_cancel()
		&"gather":
			_send_gather_order()


func _send_withdrawal() -> void:
	if _near_bin_id.is_empty() or not withdraw_request.is_valid():
		return
	var result: Dictionary = withdraw_request.call(_near_bin_id)
	if bool(result.get("pending", false)):
		_toast = "Waiting for host…"
		_toast_time = 1.0
	elif bool(result.get("ok", false)):
		_toast = "1 Branch Wood added to your pack."
		_toast_time = 2.3
	else:
		_toast = _reason_text(StringName(str(result.get("reason", ""))))
		_toast_time = 2.3
	_refresh()


func _send_gather_order() -> void:
	if _bin_id.is_empty():
		return
	_sequence += 1
	var request := StringName("%s-%d" % [_request_prefix, _sequence])
	var result: Dictionary
	if gather_request.is_valid():
		result = gather_request.call(request, worker_id, _bin_id)
	else:
		result = world.request_gather_order(actor_id, request, worker_id, _bin_id)
	if bool(result.get("pending", false)):
		_toast = "Waiting for host…"
		_toast_time = 1.0
	elif bool(result.get("ok", false)):
		_toast = "Fern has started her one-time recovery delivery." \
			if bool(result.get("recovery_delivery", false)) else "Fern accepted the gathering order."
		_toast_time = 2.4
	else:
		_toast = _reason_text(StringName(str(result.get("reason", ""))))
		_toast_time = 2.2
	_refresh()


func _send_cancel() -> void:
	var job_id := StringName(str(_job.get("job_id", "")))
	if job_id.is_empty():
		return
	_sequence += 1
	var request := StringName("%s-cancel-%d" % [_request_prefix, _sequence])
	var result: Dictionary
	if cancel_request.is_valid():
		result = cancel_request.call(request, job_id)
	else:
		result = world.request_cancel_job(actor_id, request, job_id)
	if bool(result.get("pending", false)):
		_toast = "Waiting for host…"
		_toast_time = 1.0
	elif not bool(result.get("ok", false)):
		_toast = _reason_text(StringName(str(result.get("reason", ""))))
		_toast_time = 2.2
	_refresh()


func _reason_text(reason: StringName) -> String:
	match reason:
		&"lookout_traveller_not_ready": return "Check in with the Lookout traveller first."
		&"supply_bin_empty": return "Fern has not delivered any wood to this bin yet."
		&"supply_bin_out_of_reach": return "Move closer to the Supply Bin."
		&"inventory_full": return "Make room in your pack before withdrawing wood."
		&"patch_depleted": return "The branch patch needs time to recover."
		&"worker_busy": return "Fern is already carrying out an order."
		&"recovery_delivery_used": return "Fern has already made her one recovery delivery."
		&"recovery_delivery_reserved": return "Fern is already bringing the recovery wood."
	return "Fern couldn't complete that request."


func _on_order_updated(record: Dictionary) -> void:
	if record.get("worker_id", &"") != worker_id:
		return
	_job = record
	_refresh()


func _input(event: InputEvent) -> void:
	if _button == null or not _button.is_visible_in_tree() or _button.disabled:
		return
	if _button_mode == &"withdraw" and event.is_action_pressed(PICK_UP_ACTION) \
			and not (event is InputEventKey and (event as InputEventKey).echo):
		get_viewport().set_input_as_handled()
		_send_request()
		return
	var keyboard_order: bool = event is InputEventKey and event.pressed and not event.echo \
		and event.physical_keycode == KEY_H and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed)
	var controller_order: bool = event is InputEventJoypadButton and event.pressed \
		and event.button_index == JOY_BUTTON_LEFT_SHOULDER
	if _button_mode != &"withdraw" and (keyboard_order or controller_order):
		get_viewport().set_input_as_handled()
		_send_request()


func handle_touch(event: InputEvent) -> bool:
	if event is InputEventScreenDrag:
		return event.index == _touch_index
	if not event is InputEventScreenTouch:
		return false
	var touch := event as InputEventScreenTouch
	var visible_button := _button != null and _button.is_visible_in_tree()
	var over_button := visible_button and _button.get_global_rect().has_point(touch.position)
	if touch.index == _touch_index:
		if not touch.pressed or touch.canceled:
			_touch_index = -1
			if over_button and not touch.canceled:
				_send_request()
		return true
	if touch.pressed and _touch_index < 0 and over_button:
		_touch_index = touch.index
		return true
	return false


func set_menu_open(open: bool) -> void:
	_menu_open = open
	cancel_active_touches()
	_refresh()


func cancel_active_touches() -> void:
	_touch_index = -1
