class_name ColonyXPNotification
extends Control

## Safe-corner, non-interactive feedback for committed colony XP awards.

const INK := Color("#4f1939")
const PLUM := Color("#562644")
const ROSE := Color("#bd6b89")
const CREAM := Color("#ffebd0")
const GOLD := Color("#e5b35e")
const JOURNAL_FONT: Font = preload("res://ui/menu/berry_journal_font.tres")

const DISPLAY_SECONDS := 3.4
const LEVEL_UP_SECONDS := 5.2

var _snapshot: Dictionary = {}
var _amount := 0
var _activity_names: Array[String] = []
var _leveled_up := false
var _unlocked := false
var _timer: Timer
var _card: PanelContainer
var _badge: Label
var _heading: Label
var _activity: Label
var _progress: ProgressBar
var _level: Label
var _detail: Label
var _icon: Control
var _chip: PanelContainer
var _safe_top_offset := 75.0
var _safe_bounds := Rect2()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_build_card()
	_timer = Timer.new()
	_timer.name = "HideTimer"
	_timer.one_shot = true
	_timer.timeout.connect(_on_timeout)
	add_child(_timer)
	if not get_viewport().size_changed.is_connected(_layout):
		get_viewport().size_changed.connect(_layout)
	_layout()
	hide()


## Parent HUD can move the card below its safe-area checkpoint/status text.
func set_safe_top_offset(offset: float) -> void:
	_safe_top_offset = maxf(0.0, offset)
	if is_node_ready():
		_layout()


## Optional device-space safe bounds from TouchControlsHUD. An empty rect keeps
## the viewport-based fallback for desktop and automated tests.
func set_safe_bounds(bounds: Rect2) -> void:
	_safe_bounds = bounds if bounds.has_area() else Rect2()
	if is_node_ready():
		_layout()


## Show or merge a committed award. Expected keys: amount, activity_label,
## leveled_up, unlocked, and snapshot (or display_snapshot).
func show_award(award: Dictionary) -> void:
	var incoming_snapshot: Variant = award.get("snapshot", award.get("display_snapshot", {}))
	if incoming_snapshot is Dictionary and not incoming_snapshot.is_empty():
		_snapshot = incoming_snapshot.duplicate(true)
	var was_visible := visible and _timer != null and _timer.time_left > 0.0
	if not was_visible:
		_amount = 0
		_activity_names.clear()
		_leveled_up = false
		_unlocked = false
	_amount += maxi(0, int(award.get("amount", 0)))
	var activity_name := String(award.get("activity_label", award.get("activity", "Colony Craft"))).strip_edges()
	if not activity_name.is_empty() and not _activity_names.has(activity_name):
		_activity_names.append(activity_name)
	_leveled_up = _leveled_up or bool(award.get("leveled_up", false))
	_unlocked = _unlocked or bool(award.get("unlocked", false))
	_refresh_card()
	_layout()
	show()
	_timer.start(LEVEL_UP_SECONDS if _leveled_up or _unlocked else DISPLAY_SECONDS)


func _build_card() -> void:
	_card = PanelContainer.new()
	_card.name = "ColonyXPAwardCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", _card_style())
	add_child(_card)
	var frame := HBoxContainer.new()
	frame.name = "CardContents"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_constant_override("separation", 11)
	_card.add_child(frame)
	_icon = Control.new()
	_icon.name = "ColonyCraftGoldIcon"
	_icon.custom_minimum_size = Vector2(50, 50)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.draw.connect(_draw_icon)
	frame.add_child(_icon)
	var copy := VBoxContainer.new()
	copy.name = "AwardText"
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_theme_constant_override("separation", 3)
	frame.add_child(copy)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 6)
	copy.add_child(top)
	_heading = _label("Colony Craft", 18, PLUM)
	_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(_heading)
	_badge = _label("+0 XP", 13, Color("#6e4a21"))
	_badge.name = "XPBadge"
	_chip = PanelContainer.new()
	_chip.name = "XPChip"
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.custom_minimum_size = Vector2(68, 25)
	_chip.add_theme_stylebox_override("panel", _gold_chip())
	top.add_child(_chip)
	_chip.add_child(_badge)
	_activity = _label("Gathering", 12, INK)
	_activity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_activity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(_activity)
	_progress = ProgressBar.new()
	_progress.name = "XPProgress"
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.show_percentage = false
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.custom_minimum_size = Vector2(0.0, 8.0)
	_progress.add_theme_stylebox_override("background", _bar_style(Color("#e8c9b6")))
	_progress.add_theme_stylebox_override("fill", _bar_style(ROSE))
	copy.add_child(_progress)
	var footer := HBoxContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.add_theme_constant_override("separation", 6)
	copy.add_child(footer)
	_level = _label("Lv. 1", 11, PLUM)
	footer.add_child(_level)
	_detail = _label("Trail Bench · next unlock", 11, INK)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	footer.add_child(_detail)


func _refresh_card() -> void:
	if _heading == null:
		return
	var skill_name := String(_snapshot.get("skill_name", "Colony Craft"))
	var level := maxi(1, int(_snapshot.get("level", 1)))
	var xp := maxi(0, int(_snapshot.get("xp", 0)))
	var authored_threshold := int(_snapshot.get("next_threshold", 20))
	var at_max_level := authored_threshold < 0
	var threshold := maxi(xp, authored_threshold) if not at_max_level else xp
	var unlock_name := String(_snapshot.get("unlock_name", "Trail Bench"))
	_heading.text = skill_name
	_badge.text = "+%d XP%s" % [_amount, "  ·  LEVEL UP" if _leveled_up else ""]
	_activity.text = " · ".join(_activity_names)
	_progress.max_value = maxf(float(threshold), 1.0)
	_progress.value = float(threshold) if at_max_level else minf(float(xp), float(threshold))
	_level.text = "Lv. %d" % level
	var snapshot_unlocked := bool(_snapshot.get("unlocked", false))
	_detail.text = "%s unlocked" % unlock_name if snapshot_unlocked else "%s · next unlock" % unlock_name
	_detail.add_theme_color_override("font_color", Color("#618354") if snapshot_unlocked else INK)
	if _leveled_up or _unlocked:
		_card.add_theme_stylebox_override("panel", _level_up_style())
	else:
		_card.add_theme_stylebox_override("panel", _card_style())


func _layout() -> void:
	if _card == null:
		return
	var viewport_rect := _safe_bounds if _safe_bounds.has_area() else get_viewport_rect()
	var viewport_size := viewport_rect.size
	var scale := clampf(viewport_size.x / 1280.0, 0.82, 1.0)
	var width := minf(365.0 * scale, maxf(250.0, viewport_size.x - 32.0))
	var height := 104.0 * scale
	position = viewport_rect.position + Vector2(16.0, _safe_top_offset)
	size = Vector2(width, height)
	_card.position = Vector2.ZERO
	_card.size = size
	_card.add_theme_constant_override("margin_left", roundi(12.0 * scale))
	_card.add_theme_constant_override("margin_right", roundi(12.0 * scale))
	_card.add_theme_constant_override("margin_top", roundi(9.0 * scale))
	_card.add_theme_constant_override("margin_bottom", roundi(9.0 * scale))
	_icon.custom_minimum_size = Vector2(48, 48) * scale
	_heading.add_theme_font_size_override("font_size", roundi(18.0 * scale))
	_badge.add_theme_font_size_override("font_size", roundi(12.0 * scale))
	_activity.add_theme_font_size_override("font_size", roundi(12.0 * scale))
	_detail.add_theme_font_size_override("font_size", roundi(10.0 * scale))
	_level.add_theme_font_size_override("font_size", roundi(10.0 * scale))
	_chip.custom_minimum_size = Vector2(68, 25) * scale
	_badge.custom_minimum_size = Vector2(68, 24) * scale
	_progress.custom_minimum_size = Vector2(0.0, 8.0 * scale)


func _on_timeout() -> void:
	hide()
	_amount = 0
	_activity_names.clear()
	_leveled_up = false
	_unlocked = false


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", JOURNAL_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _draw_icon() -> void:
	var center := _icon.size * 0.5
	var radius := minf(_icon.size.x, _icon.size.y) * 0.47
	_icon.draw_circle(center, radius, GOLD)
	_icon.draw_circle(center, radius * 0.78, Color("#f6d99a"))
	_icon.draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -radius * 0.6),
		center + Vector2(radius * 0.19, -radius * 0.07),
		center + Vector2(radius * 0.6, 0.0),
		center + Vector2(radius * 0.19, radius * 0.16),
		center + Vector2(0.0, radius * 0.62),
		center + Vector2(-radius * 0.19, radius * 0.16),
		center + Vector2(-radius * 0.6, 0.0),
		center + Vector2(-radius * 0.19, -radius * 0.07),
	]), ROSE)


func _card_style() -> StyleBoxFlat:
	return _make_panel_style(ROSE, CREAM)


func _level_up_style() -> StyleBoxFlat:
	var style := _make_panel_style(GOLD, Color("#fff0cf"))
	style.set_border_width_all(4)
	return style


func _make_panel_style(border: Color, fill: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(3)
	style.set_corner_radius_all(16)
	style.shadow_color = Color("#29132677")
	style.shadow_size = 5
	return style


func _gold_chip() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#f0d394")
	style.set_corner_radius_all(12)
	style.content_margin_left = 5
	style.content_margin_right = 5
	return style


func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(5)
	return style
