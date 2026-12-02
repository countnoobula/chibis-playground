extends Control

## Persistent checkpoint indicator. The valley owns the actual retry operation.
signal retry_requested

const SAFE_AREA := preload("res://ui/layout/safe_area.gd")

var _panel: PaperStatusCard
var _section_label: Label
var _retry_button: Button
var _hint: HudInputHint
var _checkpoint_available := false
var _mobile_ui := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	process_mode = PROCESS_MODE_ALWAYS
	_mobile_ui = OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--mobile-menu")
	_panel = PaperStatusCard.new()
	_panel.name = "CheckpointPanel"
	_panel.custom_minimum_size = Vector2(286, 116) if _mobile_ui else Vector2(246, 62)
	add_child(_panel)

	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override(&"separation", 12)
	_panel.add_child(row)
	var labels := VBoxContainer.new()
	labels.mouse_filter = MOUSE_FILTER_IGNORE
	labels.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(labels)

	var heading := Label.new()
	heading.text = "CHECKPOINT"
	heading.theme_type_variation = &"Caption"
	heading.add_theme_font_size_override(&"font_size", 11)
	labels.add_child(heading)
	_section_label = Label.new()
	_section_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_section_label.add_theme_font_size_override(&"font_size", 16)
	labels.add_child(_section_label)

	_hint = HudInputHint.new()
	add_child(_hint)
	_retry_button = Button.new()
	_retry_button.name = "RetryButton"
	_retry_button.text = "Retry"
	_retry_button.accessibility_name = "Retry from this checkpoint"
	_retry_button.custom_minimum_size = Vector2(104, 100) if _mobile_ui else Vector2(82, 45)
	_retry_button.size_flags_vertical = SIZE_SHRINK_CENTER
	_retry_button.pressed.connect(retry_requested.emit)
	row.add_child(_retry_button)
	PaperStatusCard.style_action(_retry_button, 15)
	_panel.minimum_size_changed.connect(_panel.reset_size)
	_hint.mode_changed.connect(_refresh_hint)
	_refresh_hint()
	get_viewport().size_changed.connect(_layout)
	SAFE_AREA.watch(self, _layout)
	_layout()
	_sync_visibility()


func get_checkpoint_card() -> Control:
	return _panel


func show_checkpoint(section_name: String) -> void:
	_section_label.text = section_name
	_checkpoint_available = true
	_sync_visibility()


func _process(_delta: float) -> void:
	_sync_visibility()


func _sync_visibility() -> void:
	visible = _checkpoint_available and not get_tree().paused


func _layout() -> void:
	var bounds := SAFE_AREA.view_bounds(get_viewport())
	_panel.position = bounds.position + Vector2(16.0, 16.0 if _mobile_ui else 68.0)


func _refresh_hint() -> void:
	_retry_button.text = _hint.caption("Retry", "R", "")
	_retry_button.tooltip_text = _hint.caption("Retry from this checkpoint", "R", "")


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or get_tree().paused or not event is InputEventKey:
		return
	if event.pressed and not event.echo and event.keycode == KEY_R:
		retry_requested.emit()
		get_viewport().set_input_as_handled()
