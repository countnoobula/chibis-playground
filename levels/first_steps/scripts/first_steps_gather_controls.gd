class_name FirstStepsGatherControls
extends CanvasLayer

## The local interaction prompt sends requests and displays the resulting job state.

const CLEARING_CELL := Vector2i.ZERO
const SUPPLY_BIN := &"colony.supply_bin"
const RANGE_M := 3.1
const ACTIVE_PHASES := [&"pending", &"outbound", &"working", &"delivering"]
const JOURNAL_FONT := preload("res://ui/menu/berry_journal_font.tres")

var runner: ParkourController
var world: ColonyWorld
var actor_id: StringName
var worker_id: StringName
var home: Vector3
var _panel: PanelContainer
var _label: Label
var _button: Button
var _job: Dictionary = {}
var _bin_id := &""
var _request_prefix := ""
var _sequence := 0
var _refresh_elapsed := 0.0
var _touch_index := -1
var _menu_open := false
var _toast := ""
var _toast_time := 0.0


func configure(player: ParkourController, colony: ColonyWorld, player_id: StringName,
		fairy_id: StringName, perch: Vector3) -> void:
	runner = player
	world = colony
	actor_id = player_id
	worker_id = fairy_id
	home = perch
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

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	_panel.add_child(row)
	_label = Label.new()
	_label.name = "FernStatus"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_override("font", JOURNAL_FONT)
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color("#4f1939"))
	row.add_child(_label)
	_button = Button.new()
	_button.name = "FernOrderButton"
	_button.custom_minimum_size = Vector2(126, 38)
	_button.add_theme_font_override("font", JOURNAL_FONT)
	_button.add_theme_font_size_override("font_size", 14)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_button.add_theme_color_override(color, Color("#4f1939"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#d8e8bb")
	normal.set_corner_radius_all(9)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#c6df9f")
	_button.add_theme_stylebox_override("normal", normal)
	_button.add_theme_stylebox_override("hover", hover)
	_button.add_theme_stylebox_override("pressed", hover)
	_button.pressed.connect(_send_request)
	row.add_child(_button)


func _process(delta: float) -> void:
	_toast_time = maxf(_toast_time - delta, 0.0)
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.16:
		_refresh_elapsed = 0.0
		_refresh()


func _refresh() -> void:
	if _panel == null:
		return
	_panel.visible = runner != null and world != null and not _menu_open \
		and runner.global_position.distance_to(home) <= RANGE_M
	if not _panel.visible:
		return
	_bin_id = _closest_bin()
	var phase := StringName(_job.get("phase", &""))
	var has_job := phase in ACTIVE_PHASES
	var returning := phase == &"cancelled" and world.world_clock_tick < int(_job.phase_end_tick)
	_button.visible = not returning and ((has_job and phase != &"delivering") or (not has_job and not _bin_id.is_empty()))
	var touch_controls := runner.touch_hud != null and runner.touch_hud.touch_visible
	var target_size := Vector2(136.0, 48.0) if touch_controls else Vector2(126.0, 38.0)
	if _button.custom_minimum_size != target_size:
		_button.custom_minimum_size = target_size
	_button.tooltip_text = "Cancel Fern's wood gathering order" if has_job else "Ask Fern to gather wood"
	var controls := "" if touch_controls else " · H / LB"
	_button.text = ("Cancel order" if has_job else "Gather wood") + controls
	if _toast_time > 0.0:
		_label.text = _toast
	elif has_job:
		_label.text = _phase_caption(phase)
	elif returning:
		_label.text = "Fern · Returning to the perch"
	elif _bin_id.is_empty():
		_label.text = "Fern · Place a supply bin first"
	elif phase == &"delivered":
		_label.text = "Fern · Wood delivered"
	else:
		_label.text = "Fern · Ready to gather"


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


func _phase_caption(phase: StringName) -> String:
	match phase:
		&"pending": return "Fern · Order accepted"
		&"outbound": return "Fern · Flying to the patch"
		&"working": return "Fern · Gathering wood"
		&"delivering": return "Fern · Carrying wood to the bin"
	return "Fern · Ready to gather"


func _send_request() -> void:
	if not _button.is_visible_in_tree():
		return
	_sequence += 1
	var request := StringName("%s-%d" % [_request_prefix, _sequence])
	var phase := StringName(_job.get("phase", &""))
	var result: Dictionary
	if phase in ACTIVE_PHASES:
		result = world.request_cancel_job(actor_id, request, StringName(_job.job_id))
	else:
		result = world.request_gather_order(actor_id, request, worker_id, _bin_id)
	if not bool(result.get("ok", false)):
		_toast = String(result.get("reason_text", "Fern couldn't take that order."))
		_toast_time = 2.2
		_refresh()


func _on_order_updated(record: Dictionary) -> void:
	if record.get("worker_id", &"") != worker_id:
		return
	_job = record
	_refresh()


func _input(event: InputEvent) -> void:
	if _button == null or not _button.is_visible_in_tree():
		return
	var keyboard_order: bool = event is InputEventKey and event.pressed and not event.echo \
		and event.physical_keycode == KEY_H and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed)
	var controller_order: bool = event is InputEventJoypadButton and event.pressed \
		and event.button_index == JOY_BUTTON_LEFT_SHOULDER
	if keyboard_order or controller_order:
		get_viewport().set_input_as_handled()
		_send_request()


func handle_touch(event: InputEvent) -> bool:
	if event is InputEventScreenDrag:
		return event.index == _touch_index
	if not event is InputEventScreenTouch:
		return false
	var visible_button := _button != null and _button.is_visible_in_tree()
	var over_button := visible_button and _button.get_global_rect().has_point(event.position)
	if event.index == _touch_index:
		if not event.pressed or event.canceled:
			_touch_index = -1
			if over_button and not event.canceled:
				_send_request()
		return true
	if event.pressed and _touch_index < 0 and over_button:
		_touch_index = event.index
		return true
	return false


func set_menu_open(open: bool) -> void:
	_menu_open = open
	cancel_active_touches()
	_refresh()


func cancel_active_touches() -> void:
	_touch_index = -1
