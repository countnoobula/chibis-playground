class_name FirstStepsLookoutTravellerControls
extends CanvasLayer

## Local affordance for the world-owned Lookout discovery request.

signal attention_cue_requested

const INTERACTION_RANGE_M := 4.0
const ATTENTION_CUE_RANGE_M := 9.0
const PICK_UP_ACTION: StringName = &"pick_up"
const JOURNAL_FONT := preload("res://ui/menu/berry_journal_font.tres")

var runner: ParkourController
var discover_request: Callable
var traveller: Node3D
var stage: StringName = &"undiscovered"
var _panel: PanelContainer
var _title: Label
var _message: Label
var _button: Button
var _touch_index := -1
var _menu_open := false
var _attention_cued := false
var _toast := ""
var _toast_time := 0.0
var _refresh_elapsed := 0.0


func configure(player: ParkourController, request: Callable) -> void:
	runner = player
	discover_request = request
	_refresh()


func _ready() -> void:
	layer = 22
	_panel = PanelContainer.new()
	_panel.name = "LookoutTravellerPrompt"
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.position.y = 66.0
	_panel.hide()

	var content := HBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 14)
	_panel.add_child(content)

	var labels := VBoxContainer.new()
	labels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.add_theme_constant_override("separation", 2)
	content.add_child(labels)
	_title = Label.new()
	_title.name = "LookoutTravellerTitle"
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.add_theme_font_override("font", JOURNAL_FONT)
	_title.add_theme_font_size_override("font_size", 16)
	_title.add_theme_color_override("font_color", Color("#4f1939"))
	labels.add_child(_title)
	_message = Label.new()
	_message.name = "LookoutTravellerStatus"
	_message.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.add_theme_font_override("font", JOURNAL_FONT)
	_message.add_theme_font_size_override("font_size", 13)
	_message.add_theme_color_override("font_color", Color("#523b48"))
	labels.add_child(_message)

	_button = Button.new()
	_button.name = "DiscoverLookoutTraveller"
	_button.focus_mode = Control.FOCUS_ALL
	_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_button.add_theme_font_override("font", JOURNAL_FONT)
	_button.add_theme_font_size_override("font_size", 14)
	for color in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_button.add_theme_color_override(color, Color("#4f1939"))
	_button.add_theme_stylebox_override("normal", _button_style(Color("#d8e8bb")))
	_button.add_theme_stylebox_override("hover", _button_style(Color("#c6df9f")))
	_button.add_theme_stylebox_override("pressed", _button_style(Color("#bfdc96")))
	_button.add_theme_stylebox_override("focus", _button_style(Color("#fff8ee"), Color("#4f1939"), 3))
	_button.pressed.connect(_send_request)
	content.add_child(_button)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_refresh()


func _process(delta: float) -> void:
	_toast_time = maxf(_toast_time - delta, 0.0)
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.16:
		_refresh_elapsed = 0.0
		_refresh()


func bind_traveller(view: Node3D) -> void:
	traveller = view
	_attention_cued = false
	_refresh()


func set_stage(next_stage: StringName) -> void:
	stage = next_stage if next_stage in [&"undiscovered", &"discovered", &"resting"] else &"undiscovered"
	_refresh()


func _layout() -> void:
	if _panel == null:
		return
	var viewport_width := get_viewport().get_visible_rect().size.x
	_panel.custom_minimum_size.x = minf(520.0, maxf(280.0, viewport_width - 24.0))
	var touch_controls := runner != null and runner.touch_hud != null and runner.touch_hud.touch_visible
	_button.custom_minimum_size = Vector2(136.0, 50.0) if touch_controls else Vector2(128.0, 42.0)


func _refresh() -> void:
	if _panel == null:
		return
	var active := is_instance_valid(runner) and is_instance_valid(traveller) \
		and not _menu_open and not runner.chibi_input.is_menu_open()
	var distance := INF
	if active:
		distance = runner.global_position.distance_to(traveller.global_position)
	if active and stage == &"undiscovered" and not _attention_cued \
			and distance <= ATTENTION_CUE_RANGE_M:
		_attention_cued = true
		attention_cue_requested.emit()
	_panel.visible = active and distance <= INTERACTION_RANGE_M
	if not _panel.visible:
		return
	_layout()
	_button.visible = stage == &"undiscovered"
	var touch_controls := runner.touch_hud != null and runner.touch_hud.touch_visible
	_button.text = "Check in" if touch_controls else "Check in · E"
	_button.tooltip_text = "Ask the tired traveller if they need help (E or the pickup button)."
	if _toast_time > 0.0:
		_message.text = _toast
	elif stage == &"undiscovered":
		_title.text = "A tired traveller"
		_message.text = "They could use a little rest."
	else:
		_title.text = "Traveller found"
		_message.text = "A little rest would help."


func _send_request() -> void:
	if not _panel.visible or not _button.visible or not discover_request.is_valid():
		return
	var result: Dictionary = discover_request.call()
	if bool(result.get("ok", false)):
		_toast = "You found someone who could use a rest."
		_toast_time = 2.4
	else:
		_toast = str(result.get("reason_text", "Move a little closer to check in."))
		_toast_time = 2.2
	_refresh()


func _input(event: InputEvent) -> void:
	if not _panel.visible or _menu_open or runner.chibi_input.is_menu_open():
		return
	if event.is_action_pressed(PICK_UP_ACTION) \
			and not (event is InputEventKey and (event as InputEventKey).echo):
		_send_request()
		get_viewport().set_input_as_handled()


func handle_touch(event: InputEvent) -> bool:
	if event is InputEventScreenDrag:
		return event.index == _touch_index
	if not event is InputEventScreenTouch:
		return false
	var touch := event as InputEventScreenTouch
	var over_button := _panel.visible and _button.visible \
		and _button.get_global_rect().has_point(touch.position)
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


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fff1e1")
	style.border_color = Color("#ae775f")
	style.set_border_width_all(2)
	style.set_corner_radius_all(13)
	style.content_margin_left = 13.0
	style.content_margin_right = 11.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


func _button_style(color: Color, border: Color = Color("#ae775f"), border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	style.content_margin_left = 9.0
	style.content_margin_right = 9.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	return style
