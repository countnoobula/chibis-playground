extends Control

## Hit regions and visual states sit over the illustrated category patches.
signal section_selected(section: int)

const BUTTON_STYLE := preload("res://ui/menu/journal/journal_button_style.gd")
const NAMES := ["Audio", "Camera", "Graphics"]
const PATCHES: Array[Rect2] = [
	Rect2(126, 32, 168, 64),
	Rect2(125, 110, 169, 62),
	Rect2(125, 187, 169, 62),
]
const INACTIVE_AUDIO := preload("res://ui/menu/art/mobile_options/tab_audio_inactive.png")
const OPTIONS_ART := preload("res://ui/menu/art/pause_journal/mobile_options.png")
# SettingsPage starts just below the journal tabs on the mobile spread.
const PAGE_OFFSET := Vector2(0, 64)

var _buttons: Array[Button] = []
var _selected := 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in NAMES.size():
		var button := Button.new()
		button.name = NAMES[index] + "SectionButton"
		button.accessibility_name = NAMES[index]
		button.position = PATCHES[index].position
		button.size = PATCHES[index].size
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.pressed.connect(_select.bind(index))
		add_child(button)
		_buttons.append(button)
		if index == 0:
			StitchedBorder.attach(button, StitchedBorder.Profile.AUDIO_PATCH, INACTIVE_AUDIO)
		else:
			var artwork := Rect2(PATCHES[index].position + PAGE_OFFSET, PATCHES[index].size)
			StitchedBorder.attach(button, StitchedBorder.Profile.CATEGORY, OPTIONS_ART, artwork)
	for index in _buttons.size():
		var tab := _buttons[index]
		tab.focus_neighbor_top = tab.get_path_to(_buttons[posmod(index - 1, _buttons.size())])
		tab.focus_neighbor_bottom = tab.get_path_to(_buttons[(index + 1) % _buttons.size()])
	set_selected(_selected)


func _select(index: int) -> void:
	section_selected.emit(index)


func set_selected(section: int) -> void:
	_selected = clampi(section, 0, NAMES.size() - 1)
	for index in _buttons.size():
		var selected := index == _selected
		BUTTON_STYLE.apply(_buttons[index], BUTTON_STYLE.Role.CATEGORY, selected)
		_buttons[index].accessibility_description = "Current section" if selected else ""


func _draw() -> void:
	draw_texture_rect(INACTIVE_AUDIO, PATCHES[0], false)
