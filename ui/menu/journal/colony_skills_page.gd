class_name ColonySkillsPage
extends Control

## Compact, read-only Skills book page for the First Steps colony skill track.

const INK := Color("#4f1939")
const PLUM := Color("#562644")
const ROSE := Color("#bd6b89")
const ROSE_PALE := Color("#f1d4d1")
const CREAM := Color("#ffebd0")
const GOLD := Color("#e5b35e")
const JOURNAL_FONT: Font = preload("res://ui/menu/berry_journal_font.tres")

var _snapshot: Dictionary = {
	"skill_name": "Colony Craft",
	"xp": 0,
	"level": 1,
	"next_threshold": 20,
	"unlock_name": "Trail Bench",
	"unlocked": false,
}
var _mobile := false
var _card: PanelContainer
var _track_title: Label
var _level_badge: Label
var _skill_card: PanelContainer
var _skill_card_name: Label
var _skill_card_level: Label
var _level_title: Label
var _xp_label: Label
var _progress: ProgressBar
var _activities: Label
var _unlock_title: Label
var _unlock_status: Label
var _middle_seam: ColorRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_page()
	if not resized.is_connected(_layout):
		resized.connect(_layout)
	_layout()
	apply_snapshot(_snapshot)


## The journal can select a narrower design canvas for landscape touch.
func configure(mobile: bool) -> void:
	_mobile = mobile
	if is_node_ready():
		_layout()
		apply_snapshot(_snapshot)


## Accepts the display facts supplied by the player progression record.
func apply_snapshot(snapshot: Dictionary) -> void:
	_snapshot = snapshot.duplicate(true)
	if _track_title == null:
		return
	var skill_name := String(_snapshot.get("skill_name", "Colony Craft"))
	var xp := maxi(0, int(_snapshot.get("xp", 0)))
	var level := maxi(1, int(_snapshot.get("level", 1)))
	var authored_threshold := int(_snapshot.get("next_threshold", 20))
	var at_max_level := authored_threshold < 0
	var next_threshold := maxi(xp, authored_threshold) if not at_max_level else xp
	var unlock_name := String(_snapshot.get("unlock_name", "Trail Bench"))
	var unlocked := bool(_snapshot.get("unlocked", false))
	_track_title.text = skill_name
	_track_title.accessibility_description = skill_name
	_skill_card_name.text = skill_name
	_skill_card_level.text = "Level %d" % level
	_skill_card_level.accessibility_description = "Colony Craft level %d" % level
	_level_title.text = "Current level · %d" % level
	_level_badge.text = "Lv. %d" % level
	_xp_label.text = "%d XP total" % xp if at_max_level else "%d / %d XP" % [xp, next_threshold]
	_xp_label.accessibility_description = "%d experience points total" % xp if at_max_level else "%d of %d experience points" % [xp, next_threshold]
	_progress.max_value = maxf(1.0, float(next_threshold))
	_progress.value = float(next_threshold) if at_max_level else minf(float(xp), float(next_threshold))
	_progress.accessibility_description = _xp_label.accessibility_description
	_unlock_title.text = unlock_name
	_unlock_status.text = "%s unlocked" % unlock_name if unlocked else "Next unlock · %d XP" % next_threshold
	_unlock_status.add_theme_color_override("font_color", Color("#618354") if unlocked else INK)
	_unlock_status.accessibility_description = "Unlocked" if unlocked else "Next unlock at %d experience points" % next_threshold
	_update_activity_path()


func _update_activity_path() -> void:
	var activities: Variant = _snapshot.get("activities", [])
	if not activities is Array or activities.is_empty():
		_activities.text = "Gathering  +4 XP\nPlanting  +6 XP\nBuilding  +10 XP"
		return
	var lines := PackedStringArray()
	for activity in activities:
		if not activity is Dictionary:
			continue
		var label := String(activity.get("label", "")).strip_edges()
		if label.is_empty():
			continue
		lines.append("%s  +%d XP" % [label, maxi(0, int(activity.get("xp", 0)))])
	_activities.text = "\n".join(lines) if not lines.is_empty() else "No activities yet"


func _build_page() -> void:
	_card = PanelContainer.new()
	_card.name = "SkillsBookCard"
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", _card_style())
	add_child(_card)

	var body := HBoxContainer.new()
	body.name = "SkillsBookColumns"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 24)
	_card.add_child(body)

	var left := VBoxContainer.new()
	left.name = "SkillList"
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 14)
	body.add_child(left)
	var list_title := _label("Your skills", 30, PLUM)
	list_title.name = "SkillsHeading"
	left.add_child(list_title)
	var heading_rule := ColorRect.new()
	heading_rule.color = Color("#d895a3")
	heading_rule.custom_minimum_size = Vector2(0.0, 2.0)
	heading_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.add_child(heading_rule)
	_skill_card = PanelContainer.new()
	_skill_card.name = "ColonyCraftSkillCard"
	_skill_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_card.add_theme_stylebox_override("panel", _skill_style())
	left.add_child(_skill_card)
	var skill_row := HBoxContainer.new()
	skill_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_row.add_theme_constant_override("separation", 11)
	_skill_card.add_child(skill_row)
	var icon := _make_skill_icon()
	skill_row.add_child(icon)
	var skill_text := VBoxContainer.new()
	skill_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skill_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skill_text.add_theme_constant_override("separation", 1)
	skill_row.add_child(skill_text)
	_skill_card_name = _label("Colony Craft", 19, PLUM)
	_skill_card_name.name = "SkillCardName"
	skill_text.add_child(_skill_card_name)
	_skill_card_level = _label("Level 1", 14, INK)
	skill_text.add_child(_skill_card_level)
	var path_heading := _label("Activity path", 18, PLUM)
	path_heading.name = "ActivityPathHeading"
	left.add_child(path_heading)
	_activities = _label("Gathering  +4 XP\nPlanting  +6 XP\nBuilding  +10 XP", 16, INK)
	_activities.name = "ActivityPathLabels"
	_activities.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_activities.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left.add_child(_activities)

	var right := VBoxContainer.new()
	right.name = "CurrentSkillDetails"
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 9)
	_middle_seam = ColorRect.new()
	_middle_seam.name = "BookGutterSeam"
	_middle_seam.color = Color("#d895a377")
	_middle_seam.custom_minimum_size = Vector2(2.0, 0.0)
	_middle_seam.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_middle_seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(_middle_seam)
	body.add_child(right)
	var title_row := HBoxContainer.new()
	title_row.name = "SkillTitleRow"
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(title_row)
	_track_title = _label("Colony Craft", 31, PLUM)
	_track_title.name = "SkillName"
	_track_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(_track_title)
	_level_badge = _label("Lv. 1", 14, PLUM)
	_level_badge.name = "LevelBadgeLabel"
	var badge_frame := PanelContainer.new()
	badge_frame.name = "LevelBadge"
	badge_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge_frame.custom_minimum_size = Vector2(58, 30)
	badge_frame.add_theme_stylebox_override("panel", _badge_style())
	title_row.add_child(badge_frame)
	badge_frame.add_child(_level_badge)
	_level_title = _label("Current level · 1", 16, INK)
	_level_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	right.add_child(_level_title)
	var progress_row := HBoxContainer.new()
	progress_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	progress_row.add_theme_constant_override("separation", 7)
	right.add_child(progress_row)
	_progress = ProgressBar.new()
	_progress.name = "ColonyCraftProgress"
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.show_percentage = false
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress.custom_minimum_size = Vector2(0.0, 15.0)
	_progress.add_theme_stylebox_override("background", _progress_style(Color("#e8c9b6")))
	_progress.add_theme_stylebox_override("fill", _progress_style(ROSE))
	progress_row.add_child(_progress)
	_xp_label = _label("0 / 20 XP", 14, PLUM)
	_xp_label.custom_minimum_size = Vector2(90.0, 22.0)
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	progress_row.add_child(_xp_label)
	var unlock_divider := ColorRect.new()
	unlock_divider.color = Color("#d895a3")
	unlock_divider.custom_minimum_size = Vector2(0.0, 1.0)
	unlock_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(unlock_divider)
	var unlock_row := HBoxContainer.new()
	unlock_row.name = "NextUnlockRow"
	unlock_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unlock_row.add_theme_constant_override("separation", 10)
	right.add_child(unlock_row)
	var unlock_icon := _make_unlock_icon()
	unlock_row.add_child(unlock_icon)
	var unlock_text := VBoxContainer.new()
	unlock_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	unlock_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unlock_text.add_theme_constant_override("separation", 2)
	unlock_row.add_child(unlock_text)
	_unlock_title = _label("Trail Bench", 17, PLUM)
	_unlock_title.name = "TrailBenchUnlockName"
	unlock_text.add_child(_unlock_title)
	_unlock_status = _label("Next unlock · 20 XP", 14, INK)
	_unlock_status.name = "UnlockStatus"
	_unlock_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	unlock_text.add_child(_unlock_status)


func _layout() -> void:
	if _card == null:
		return
	var vertical_pad := 10.0 if _mobile else 19.0
	var horizontal_pad := 16.0 if _mobile else 27.0
	var left_margin := maxf(42.0, size.x * 0.055)
	var right_margin := left_margin
	var top_margin := maxf(84.0, size.y * 0.20) if _mobile else maxf(64.0, size.y * 0.145)
	# Keep the journal's Resume control clear of the Skills card on both canvases.
	var bottom_margin := maxf(94.0, size.y * 0.22) if _mobile else maxf(90.0, size.y * 0.16)
	_card.add_theme_stylebox_override("panel", _card_style(horizontal_pad, vertical_pad))
	if _mobile:
		_track_title.add_theme_font_size_override("font_size", 25)
		_activities.add_theme_font_size_override("font_size", 15)
		body_compact(true)
	else:
		_track_title.add_theme_font_size_override("font_size", 31)
		_activities.add_theme_font_size_override("font_size", 16)
		body_compact(false)
	call_deferred("_apply_card_rect", left_margin, right_margin, top_margin, bottom_margin)


func _apply_card_rect(left_margin: float, right_margin: float, top_margin: float, bottom_margin: float) -> void:
	if _card == null:
		return
	_card.position = Vector2(left_margin, top_margin)
	_card.size = Vector2(maxf(1.0, size.x - left_margin - right_margin), maxf(1.0, size.y - top_margin - bottom_margin))


func body_compact(compact: bool) -> void:
	var body := _card.get_node_or_null("SkillsBookColumns") as HBoxContainer
	if body == null:
		return
	body.add_theme_constant_override("separation", 12 if compact else 24)
	var left := body.get_node_or_null("SkillList") as VBoxContainer
	if left != null:
		left.add_theme_constant_override("separation", 8 if compact else 14)
	var right := body.get_node_or_null("CurrentSkillDetails") as VBoxContainer
	if right != null:
		right.add_theme_constant_override("separation", 7 if compact else 9)
	var heading := _card.get_node_or_null("SkillsBookColumns/SkillList/SkillsHeading") as Label
	if heading != null:
		heading.add_theme_font_size_override("font_size", 24 if compact else 30)
	if _level_title != null:
		_level_title.add_theme_font_size_override("font_size", 14 if compact else 16)
	if _xp_label != null:
		_xp_label.add_theme_font_size_override("font_size", 14 if compact else 14)
	if _skill_card_name != null:
		_skill_card_name.add_theme_font_size_override("font_size", 17 if compact else 19)
	if _skill_card_level != null:
		_skill_card_level.add_theme_font_size_override("font_size", 14 if compact else 14)
	if _unlock_title != null:
		_unlock_title.add_theme_font_size_override("font_size", 16 if compact else 17)
	if _unlock_status != null:
		_unlock_status.add_theme_font_size_override("font_size", 14 if compact else 14)


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", JOURNAL_FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _make_skill_icon() -> Control:
	var icon := Control.new()
	icon.name = "ColonyCraftIcon"
	icon.custom_minimum_size = Vector2(43, 43)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		icon.draw_circle(icon.size * 0.5, minf(icon.size.x, icon.size.y) * 0.48, GOLD)
		icon.draw_circle(icon.size * 0.5, minf(icon.size.x, icon.size.y) * 0.4, Color("#f6d99a"))
		icon.draw_colored_polygon(PackedVector2Array([Vector2(icon.size.x * 0.34, icon.size.y * 0.57), Vector2(icon.size.x * 0.5, icon.size.y * 0.3), Vector2(icon.size.x * 0.66, icon.size.y * 0.57), Vector2(icon.size.x * 0.5, icon.size.y * 0.72)]), ROSE)
	)
	return icon


func _make_unlock_icon() -> Control:
	var icon := Control.new()
	icon.name = "TrailBenchUnlockIcon"
	icon.custom_minimum_size = Vector2(34, 34)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.draw.connect(func() -> void:
		icon.draw_circle(icon.size * 0.5, minf(icon.size.x, icon.size.y) * 0.48, Color("#e8d5bd"))
		icon.draw_line(Vector2(9, 13), Vector2(25, 13), PLUM, 2.5)
		icon.draw_line(Vector2(10, 17), Vector2(24, 17), PLUM, 2.5)
		icon.draw_line(Vector2(11, 21), Vector2(13, 26), PLUM, 2.0)
		icon.draw_line(Vector2(23, 21), Vector2(21, 26), PLUM, 2.0)
	)
	return icon


func _card_style(horizontal_pad: float = 24.0, vertical_pad: float = 18.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = CREAM
	style.border_color = Color("#d895a3")
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.shadow_color = Color("#33254266")
	style.shadow_size = 3
	style.content_margin_left = horizontal_pad
	style.content_margin_right = horizontal_pad
	style.content_margin_top = vertical_pad
	style.content_margin_bottom = vertical_pad
	return style


func _skill_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = ROSE_PALE
	style.border_color = Color("#d78ca0")
	style.set_border_width_all(1)
	style.set_corner_radius_all(13)
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	return style


func _badge_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#edc7d1")
	style.set_corner_radius_all(12)
	return style


func _progress_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(8)
	return style
