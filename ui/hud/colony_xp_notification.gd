class_name ColonyXPNotification
extends Control

## Safe-corner, non-modal feedback for committed colony XP awards.

const INK := Color("#4f1939")
const PLUM := Color("#562644")
const ROSE := Color("#bd6b89")
const GOLD := Color("#e5b35e")
const JOURNAL_FONT: Font = preload("res://ui/menu/berry_journal_font.tres")

const DISPLAY_SECONDS := 3.4
const LEVEL_UP_SECONDS := 5.2
const UNLOCK_NOTICE_SECONDS := 6.4

var _snapshot: Dictionary = {}
var _amount := 0
var _activity_names: Array[String] = []
var _leveled_up := false
var _unlocked := false
var _unlock_name := ""
var _queued_awards: Array[Dictionary] = []
var _touch_hint := false
var _timer: Timer
var _card: PaperStatusCard
var _badge: Label
var _heading: Label
var _activity: Label
var _progress: PaperProgress
var _level: Label
var _detail: Label
var _hint: Label
var _icon: Control
var _chip: PanelContainer
var _safe_top_offset := 76.0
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


## Keep the visible shortcut aligned with the active input layout.
func set_touch_hint(enabled: bool) -> void:
	if _touch_hint == enabled:
		return
	_touch_hint = enabled
	_refresh_hint()


## Show or merge a committed award. Ordinary adjacent awards can group, while
## level and unlock notices keep their own amount and visible time.
func show_award(award: Dictionary) -> void:
	var was_visible := visible and _timer != null and _timer.time_left > 0.0
	if not was_visible:
		_start_award(award)
		return
	if _leveled_up or _unlocked:
		_queue_award(award)
		return
	if _award_is_milestone(award):
		_start_award(award)
		return
	_add_award(award)
	_refresh_card()
	_layout()
	_timer.start(DISPLAY_SECONDS)


func _start_award(award: Dictionary) -> void:
	_amount = 0
	_activity_names.clear()
	_leveled_up = false
	_unlocked = false
	_unlock_name = ""
	_snapshot.clear()
	_add_award(award)
	_refresh_card()
	_layout()
	show()
	var display_seconds := UNLOCK_NOTICE_SECONDS if _unlocked else LEVEL_UP_SECONDS if _leveled_up else DISPLAY_SECONDS
	_timer.start(display_seconds)


func _add_award(award: Dictionary) -> void:
	var incoming_snapshot: Variant = award.get("snapshot", award.get("display_snapshot", {}))
	if incoming_snapshot is Dictionary and not incoming_snapshot.is_empty():
		_snapshot = incoming_snapshot.duplicate(true)
	_amount += maxi(0, int(award.get("amount", 0)))
	_add_activity_name(String(award.get("activity_label", award.get("activity", "Colony Craft"))))
	_leveled_up = _leveled_up or bool(award.get("leveled_up", false))
	_unlocked = _unlocked or bool(award.get("unlocked", false))
	if _unlocked:
		_unlock_name = String(award.get("unlock_name", _snapshot.get("unlock_name", ""))).strip_edges()


func _add_activity_name(value: String) -> void:
	var activity_name := value.strip_edges()
	if not activity_name.is_empty() and not _activity_names.has(activity_name):
		_activity_names.append(activity_name)


func _queue_award(award: Dictionary) -> void:
	if not _queued_awards.is_empty() and not _award_is_milestone(award) \
			and not _award_is_milestone(_queued_awards.back()):
		var queued: Dictionary = _queued_awards.back()
		queued["amount"] = int(queued.get("amount", 0)) + maxi(0, int(award.get("amount", 0)))
		var queued_activity := String(queued.get("activity_label", queued.get("activity", "Colony Craft"))).strip_edges()
		var incoming_activity := String(award.get("activity_label", award.get("activity", "Colony Craft"))).strip_edges()
		if not incoming_activity.is_empty() and incoming_activity != queued_activity:
			queued["activity_label"] = incoming_activity if queued_activity.is_empty() \
				else "%s · %s" % [queued_activity, incoming_activity]
		var snapshot: Variant = award.get("snapshot", award.get("display_snapshot", {}))
		if snapshot is Dictionary and not snapshot.is_empty():
			queued["snapshot"] = snapshot.duplicate(true)
		return
	_queued_awards.append(award.duplicate(true))


func _award_is_milestone(award: Dictionary) -> bool:
	return bool(award.get("leveled_up", false)) or bool(award.get("unlocked", false))


func _build_card() -> void:
	_card = PaperStatusCard.new()
	_card.name = "ColonyXPAwardCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	_activity.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_activity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(_activity)
	_progress = PaperProgress.new()
	_progress.name = "XPProgress"
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.show_percentage = false
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.custom_minimum_size = Vector2(0.0, 8.0)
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
	_detail.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.add_child(_detail)
	_hint = _label("Tap or press K to open Skills", 10, PLUM)
	_hint.name = "SkillsShortcutHint"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.add_child(_hint)


func _refresh_card() -> void:
	if _heading == null:
		return
	var skill_name := String(_snapshot.get("skill_name", "Colony Craft"))
	var level := maxi(1, int(_snapshot.get("level", 1)))
	var xp := maxi(0, int(_snapshot.get("xp", 0)))
	var authored_threshold := int(_snapshot.get("next_threshold", 20))
	var at_max_level := authored_threshold < 0
	var threshold := maxi(xp, authored_threshold) if not at_max_level else xp
	var unlock_name := _unlock_name if not _unlock_name.is_empty() \
		else String(_snapshot.get("unlock_name", "")).strip_edges()
	_heading.text = skill_name
	_badge.text = "+%d XP%s" % [_amount, "  ·  LEVEL UP" if _leveled_up else ""]
	_activity.text = " · ".join(_activity_names)
	var progress_text := "%d XP" % xp if at_max_level else "%d/%d XP" % [xp, threshold]
	_progress.report(xp, threshold, progress_text)
	_level.text = "Lv. %d · %s" % [level, progress_text]
	var snapshot_unlocked := bool(_snapshot.get("unlocked", false))
	if _unlocked:
		_detail.text = "%s unlocked" % unlock_name if not unlock_name.is_empty() else "New unlock earned"
	elif snapshot_unlocked:
		_detail.text = "Progress saved"
	elif not at_max_level:
		_detail.text = "%s · %d XP" % [unlock_name, threshold] if not unlock_name.is_empty() \
			else "Next unlock · %d XP" % threshold
	else:
		_detail.text = unlock_name if not unlock_name.is_empty() else "Progress recorded"
	_detail.add_theme_color_override("font_color", Color("#618354") if _unlocked else INK)
	_detail.tooltip_text = _detail.text
	_refresh_hint()
	_card.set_emphasis(_leveled_up or _unlocked)


func _refresh_hint() -> void:
	if _hint == null:
		return
	_hint.text = "Tap to open Skills" if _touch_hint else "Press K to open Skills"
	_hint.accessibility_description = _hint.text


func _layout() -> void:
	if _card == null:
		return
	var viewport_rect := _safe_bounds if _safe_bounds.has_area() else get_viewport_rect()
	var viewport_size := viewport_rect.size
	var scale := clampf(viewport_size.x / 1280.0, 0.82, 1.0)
	var width := minf(365.0 * scale, maxf(250.0, viewport_size.x - 32.0))
	var height := 120.0 * scale
	position = viewport_rect.position + Vector2(16.0, _safe_top_offset)
	size = Vector2(width, height)
	_card.position = Vector2.ZERO
	_card.size = size
	_icon.custom_minimum_size = Vector2(48, 48) * scale
	_heading.add_theme_font_size_override("font_size", roundi(18.0 * scale))
	_badge.add_theme_font_size_override("font_size", roundi(12.0 * scale))
	_activity.add_theme_font_size_override("font_size", roundi(12.0 * scale))
	_detail.add_theme_font_size_override("font_size", roundi(18.0 * scale))
	_level.add_theme_font_size_override("font_size", roundi(10.0 * scale))
	_hint.add_theme_font_size_override("font_size", roundi(18.0 * scale))
	_chip.custom_minimum_size = Vector2(68, 25) * scale
	_badge.custom_minimum_size = Vector2(68, 24) * scale
	_progress.custom_minimum_size = Vector2(0.0, 8.0 * scale)


func _on_timeout() -> void:
	hide()
	_timer.stop()
	_amount = 0
	_activity_names.clear()
	_leveled_up = false
	_unlocked = false
	_unlock_name = ""
	if not _queued_awards.is_empty():
		var next_award: Dictionary = _queued_awards.pop_front()
		_start_award(next_award)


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


func _gold_chip() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#f0d394")
	style.set_corner_radius_all(12)
	style.content_margin_left = 5
	style.content_margin_right = 5
	return style
