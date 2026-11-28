extends Control

signal character_selected(id: String)
signal dismissed

const Wardrobe := preload("res://features/runner/runner_appearance.gd")
const FONT := preload("res://ui/menu/berry_journal_font.tres")
const INK := Color("#62304b")
const ART_DIRECTORY := "res://ui/menu/art/atlas/characters/"
const PAPER := Color("#fff2df")
const CARD_SIZE := Vector2(210, 305)

var _cards: Array[Button] = []
var _close: Button


static func portrait(id: String) -> Texture2D:
	return load(ART_DIRECTORY + id + "-portrait.png") as Texture2D


static func style(fill: Color, border: Color, radius: int, thickness: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_corner_radius_all(radius)
	box.set_border_width_all(thickness)
	return box


func _ready() -> void:
	z_index = 20
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scrim := ColorRect.new()
	scrim.color = Color("#291727aa")
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.gui_input.connect(_on_scrim_input)

	var panel := Panel.new()
	panel.position = Vector2(169, 135)
	panel.size = Vector2(942, 450)
	add_child(panel)
	var paper := style(PAPER, Color("#a25b71"), 26, 3)
	paper.shadow_color = Color("#28132670")
	paper.shadow_size = 13
	paper.shadow_offset = Vector2(0, 6)
	panel.add_theme_stylebox_override("panel", paper)
	_label(panel, "Choose a Chibi", Rect2(30, 21, 882, 52), 36)

	_close = Button.new()
	_close.text = "×"
	_close.accessibility_name = "Close character picker"
	_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_close.position = Vector2(876, 18)
	_close.size = Vector2(44, 44)
	_close.add_theme_font_size_override("font_size", 30)
	_close.add_theme_color_override("font_color", INK)
	_close.add_theme_color_override("font_hover_color", INK)
	_close.add_theme_stylebox_override("normal", style(Color("#f8dfce"), Color("#deab9d"), 22, 1))
	_close.add_theme_stylebox_override("hover", style(Color("#fff8eb"), Color("#a25b71"), 22, 2))
	_close.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, INK, 22, 3))
	_close.pressed.connect(dismissed.emit)
	panel.add_child(_close)

	var presets: Dictionary = Wardrobe.load_catalog().get("presets", {})
	for id: String in presets:
		_add_card(panel, id, presets[id]["label"], _cards.size())
	_add_card(panel, "", "New Chibi", _cards.size())
	_link_cards()


func focus_current() -> void:
	var id := Wardrobe.selected_preset()
	for card in _cards:
		if card.get_meta("preset") == id:
			card.grab_focus()
			return
	_close.grab_focus()


func _add_card(panel: Panel, id: String, caption: String, index: int) -> void:
	var card := Button.new()
	card.name = id.capitalize() + "Card" if not id.is_empty() else "NewChibi"
	card.set_meta("preset", id)
	card.accessibility_name = caption
	card.position = Vector2(30 + 224 * index, 100)
	card.size = CARD_SIZE
	panel.add_child(card)
	var selected: bool = id == Wardrobe.selected_preset()
	var placeholder := id.is_empty()
	var border := Color("#a25b71") if selected else Color("#e3b5a6")
	card.add_theme_stylebox_override("normal", style(Color("#f7e1d5") if selected else Color("#fff9ed"), border, 18, 2))
	card.add_theme_stylebox_override("hover", style(Color("#fcebdc"), Color("#a25b71"), 18, 2))
	card.add_theme_stylebox_override("pressed", style(Color("#f4d4ce"), Color("#a25b71"), 18, 2))
	card.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, INK, 18, 3))
	card.add_theme_stylebox_override("disabled", style(Color("#f8e9d9"), Color("#e3b5a6"), 18, 2))
	if placeholder:
		card.disabled = true
		card.accessibility_description = "Character customization will be available here."
		_label(card, "+", Rect2(0, 65, CARD_SIZE.x, 125), 82, Color("#ae7484"))
	else:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var art := TextureRect.new()
		art.position = Vector2(8, 7)
		art.size = Vector2(194, 245)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.texture = load(ART_DIRECTORY + id + "-standing.png") as Texture2D
		card.add_child(art)
		card.pressed.connect(character_selected.emit.bind(id))
		_cards.append(card)
	_label(card, caption, Rect2(5, 251, 200, 45), 25, Color("#946b78") if placeholder else INK)


func _link_cards() -> void:
	var focus_order := _cards.duplicate()
	focus_order.append(_close)
	for index in focus_order.size():
		var button: Button = focus_order[index]
		var previous: Button = focus_order[posmod(index - 1, focus_order.size())]
		var next: Button = focus_order[(index + 1) % focus_order.size()]
		button.focus_previous = button.get_path_to(previous)
		button.focus_next = button.get_path_to(next)
		button.focus_neighbor_left = button.get_path_to(previous)
		button.focus_neighbor_right = button.get_path_to(next)
		button.focus_neighbor_top = button.get_path_to(_close)
		button.focus_neighbor_bottom = button.get_path_to(_cards[0] if button == _close and not _cards.is_empty() else button)


func _label(parent: Control, caption: String, rect: Rect2, font_size: int, color := INK) -> void:
	var label := Label.new()
	label.text = caption
	label.position = rect.position
	label.size = rect.size
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _on_scrim_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and not event.canceled:
		dismissed.emit()
