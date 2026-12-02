extends Control
class_name PaperDialog
## Shared modal surface. The host routes Back and owns actions and focus restoration.

const MENU_THEME: Theme = preload("res://ui/menu/berry_journal_theme.tres")
const BUTTON_STYLE := preload("res://ui/menu/journal/journal_button_style.gd")
const SAFE_AREA := preload("res://ui/layout/safe_area.gd")

var dialog_title := ""
var preferred_width := 620.0
var panel: PanelContainer
var body: VBoxContainer
var actions: HFlowContainer
var _contents: VBoxContainer


func _ready() -> void:
	theme = MENU_THEME
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	z_index = 1000
	var scrim := ColorRect.new()
	scrim.color = Color("#271527bc")
	scrim.mouse_filter = MOUSE_FILTER_STOP
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)

	panel = PanelContainer.new()
	panel.theme_type_variation = &"PaperDialog"
	add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	panel.add_child(scroll)
	_contents = VBoxContainer.new()
	_contents.size_flags_horizontal = SIZE_EXPAND_FILL
	_contents.add_theme_constant_override(&"separation", 16)
	scroll.add_child(_contents)
	var heading := Label.new()
	heading.text = dialog_title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.theme_type_variation = &"PageTitle"
	_contents.add_child(heading)
	body = VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 10)
	_contents.add_child(body)
	actions = HFlowContainer.new()
	actions.alignment = FlowContainer.ALIGNMENT_END
	actions.add_theme_constant_override(&"h_separation", 10)
	actions.add_theme_constant_override(&"v_separation", 8)
	_contents.add_child(actions)
	_contents.minimum_size_changed.connect(_queue_layout)
	resized.connect(_queue_layout)
	visibility_changed.connect(_queue_layout)
	SAFE_AREA.watch(self, _queue_layout)
	_queue_layout()


func add_action(control_name: String, caption: String) -> Button:
	var button := Button.new()
	button.name = control_name
	button.text = caption
	button.custom_minimum_size = Vector2(168, 48)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.add_theme_font_size_override(&"font_size", 18)
	actions.add_child(button)
	BUTTON_STYLE.apply(button, BUTTON_STYLE.Role.ACTION)
	return button


func trap_focus(controls: Array[Control]) -> void:
	for index in controls.size():
		var control := controls[index]
		var previous := control.get_path_to(controls[posmod(index - 1, controls.size())])
		var next := control.get_path_to(controls[(index + 1) % controls.size()])
		control.focus_previous = previous
		control.focus_next = next
		control.focus_neighbor_top = previous
		control.focus_neighbor_bottom = next
		control.focus_neighbor_left = previous
		control.focus_neighbor_right = next


func _queue_layout() -> void:
	if is_visible_in_tree():
		_layout.call_deferred()


func _layout() -> void:
	var to_local := get_global_transform_with_canvas().affine_inverse()
	var bounds := (to_local * SAFE_AREA.view_bounds(get_viewport())).intersection(Rect2(Vector2.ZERO, size))
	var padded := bounds.grow(-16.0)
	if not padded.has_area():
		return
	var dialog_width := minf(preferred_width, padded.size.x)
	var dialog_height := minf(_contents.get_combined_minimum_size().y + 47.0, padded.size.y)
	panel.size = Vector2(dialog_width, dialog_height)
	panel.position = padded.get_center() - panel.size * 0.5
