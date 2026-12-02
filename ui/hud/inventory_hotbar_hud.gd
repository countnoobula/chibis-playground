class_name InventoryHotbarHUD
extends Control

## Small, safe-area anchored view of the runner-owned three-slot hotbar.

const INK := Color("4f1939")
const SELECTED := Color("d88a72")

var inventory: PlayerInventory
var hotbar: PlayerHotbar
var _buttons: Array[Button] = []
var _icons: Array[TextureRect] = []
var _numbers: Array[Label] = []
var _quantities: Array[Label] = []
var _slot_size := Vector2(58.0, 58.0)
var _gap := 7.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for slot in 3:
		var button := Button.new()
		button.name = "HotbarSlot%d" % (slot + 1)
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_color_override("font_color", Color.TRANSPARENT)
		button.add_theme_color_override("font_hover_color", Color.TRANSPARENT)
		var icon := TextureRect.new()
		icon.name = "ItemIcon"
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(icon)
		_icons.append(icon)
		var number := Label.new()
		number.name = "SlotNumber"
		number.text = str(slot + 1)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		number.add_theme_color_override("font_color", INK)
		number.add_theme_font_size_override("font_size", 10)
		number.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(number)
		_numbers.append(number)
		var quantity := Label.new()
		quantity.name = "Quantity"
		quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		quantity.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		quantity.add_theme_color_override("font_color", INK)
		quantity.add_theme_font_size_override("font_size", 11)
		quantity.add_theme_color_override("font_outline_color", Color("fff4e6"))
		quantity.add_theme_constant_override("outline_size", 3)
		quantity.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(quantity)
		_quantities.append(quantity)
		button.add_theme_color_override("font_color", INK)
		button.add_theme_color_override("font_hover_color", INK)
		button.add_theme_color_override("font_pressed_color", INK)
		button.add_theme_stylebox_override("normal", _style(Color("fff4e6"), Color("b88a70"), 1))
		button.add_theme_stylebox_override("hover", _style(Color("fff0d4"), Color("8f3c68"), 2))
		button.add_theme_stylebox_override("focus", _style(Color("fff0d4"), Color("8f3c68"), 3))
		button.add_theme_font_size_override("font_size", 13)
		button.pressed.connect(select_slot.bind(slot))
		add_child(button)
		_buttons.append(button)
	layout_slots()


func bind_data(player_inventory: PlayerInventory, player_hotbar: PlayerHotbar) -> void:
	if hotbar != null and hotbar.changed.is_connected(refresh):
		hotbar.changed.disconnect(refresh)
	if hotbar != null and hotbar.selection_changed.is_connected(_on_selection_changed):
		hotbar.selection_changed.disconnect(_on_selection_changed)
	if inventory != null and inventory.changed.is_connected(refresh):
		inventory.changed.disconnect(refresh)
	inventory = player_inventory
	hotbar = player_hotbar
	if hotbar != null:
		hotbar.changed.connect(refresh)
		hotbar.selection_changed.connect(_on_selection_changed)
	if inventory != null:
		inventory.changed.connect(refresh)
	refresh()


func layout_slots(bounds: Rect2 = Rect2()) -> void:
	if _buttons.is_empty():
		return
	if not bounds.has_area():
		bounds = Rect2(Vector2.ZERO, get_viewport_rect().size)
	var scale := clampf(minf(bounds.size.x / 760.0, bounds.size.y / 420.0), 0.82, 1.0)
	_slot_size = Vector2(58.0, 58.0) * scale
	_gap = 7.0 * scale
	var width := 3.0 * _slot_size.x + 2.0 * _gap
	var origin := Vector2(bounds.get_center().x - width * 0.5, bounds.end.y - _slot_size.y - 14.0 * scale)
	position = origin
	size = Vector2(width, _slot_size.y)
	for slot in _buttons.size():
		_buttons[slot].position = Vector2(slot * (_slot_size.x + _gap), 0.0)
		_buttons[slot].size = _slot_size
		_icons[slot].position = _slot_size * Vector2(0.16, 0.14)
		_icons[slot].size = _slot_size * Vector2(0.68, 0.68)
		_numbers[slot].position = Vector2(2.0, 1.0)
		_numbers[slot].size = Vector2(15.0, 15.0)
		_quantities[slot].position = Vector2(_slot_size.x - 30.0, _slot_size.y - 19.0)
		_quantities[slot].size = Vector2(27.0, 16.0)


func refresh() -> void:
	for slot in _buttons.size():
		var button := _buttons[slot]
		var item_id := StringName()
		var selected := false
		if hotbar != null:
			if slot < hotbar.slots.size():
				item_id = hotbar.slots[slot]
			selected = hotbar.selected_slot == slot
		_icons[slot].texture = null
		var amount := 0
		if item_id != &"" and inventory != null:
			amount = inventory.get_quantity(item_id)
			var definition: ItemDefinition = inventory.get_definition(item_id)
			if definition != null:
				_icons[slot].texture = definition.icon
		_quantities[slot].text = "×%d" % amount if amount > 0 else ""
		button.text = ""
		button.tooltip_text = "%s · quantity %d" % [String(item_id), amount] if item_id != &"" else "Empty hotbar slot %d" % (slot + 1)
		button.add_theme_stylebox_override("normal", _style(Color("fff4e6"), SELECTED if selected else Color("b88a70"), 3 if selected else 1))


func select_slot(slot: int) -> void:
	if hotbar != null:
		hotbar.select(slot)
		refresh()


func _on_selection_changed(_slot: int, _item_id: StringName) -> void:
	refresh()


func _style(fill: Color, edge: Color, width: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(11)
	return style
