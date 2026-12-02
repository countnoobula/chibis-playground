extends Control

signal resume_requested
signal quit_to_main_menu_requested
signal toggle_touch_requested
signal toggle_inspector_requested

enum Page { GEAR, MAP, JOURNAL, OPTIONS, SKILLS }

const DESKTOP_SIZE := Vector2(1280.0, 720.0)
const MOBILE_SIZE := Vector2(923.0, 426.0)
const JOURNAL_FONT: Font = preload("res://ui/menu/berry_journal_font.tres")
const SAFE_AREA_SCRIPT := preload("res://ui/layout/safe_area.gd")
const LOOKOUT_TRAVELLER_SCENE_PATH := "res://features/fairies/lookout_traveller.tscn"
const SCARF_PREVIEW_SCRIPT := preload("res://ui/menu/journal/journal_scarf_preview.gd")
const SETTINGS_SCRIPT := preload("res://ui/menu/journal/journal_settings.gd")
const CATEGORY_TABS_SCRIPT := preload("res://ui/menu/journal/journal_category_tabs.gd")
const SKILLS_PAGE_SCRIPT := preload("res://ui/menu/journal/colony_skills_page.gd")
const LevelProgressProvider := preload("res://ui/hud/journal_level_progress_provider.gd")

const DESKTOP_ART_PATHS := [
	"res://ui/menu/art/pause_journal/desktop_gear.png",
	"res://ui/menu/art/pause_journal/desktop_map.png",
	"res://ui/menu/art/pause_journal/desktop_journal.png",
	"res://ui/menu/art/pause_journal/desktop_options.png",
]
const MOBILE_ART_PATHS := [
	"res://ui/menu/art/pause_journal/mobile_gear.png",
	"res://ui/menu/art/pause_journal/mobile_map.png",
	"res://ui/menu/art/pause_journal/mobile_journal.png",
	"res://ui/menu/art/pause_journal/mobile_options.png",
]
const DESKTOP_PAPER_TILE := "res://ui/menu/art/pause_journal/desktop_paper_tile.png"
const MOBILE_PAPER_TILE := "res://ui/menu/art/pause_journal/mobile_paper_tile.png"
const GEAR_TITLES := ["Peach Scarf", "Underwater Snorkel", "Lantern"]
const GEAR_DESCRIPTIONS := [
	"Glide while falling.",
	"Breathe underwater while swimming.",
	"Bring the lantern to Pip.",
]

const INK := Color("#4f1939")
const HOVER_FILL := Color(1.0, 0.97, 0.86, 0.22)
const FOCUS_EDGE := Color("#9c427e")

var _mobile := false
var _active_page := Page.GEAR
var _touch_enabled := false
var _inspector_enabled := false

var _design_canvas: Control
var _background: TextureRect
var _tab_buttons: Array[Button] = []
var _resume_button: Button

var _gear_overlay: Control
var _gear_preview: Control
var _gear_details_title: Label
var _gear_details_body: Label
var _selected_gear := 0
var _show_glide_preview := false
var _gear_buttons: Array[Button] = []
var _inventory_grid: Control
var _inventory_backing: TextureRect
var _inventory_title_cover: ColorRect
var _inventory_title_label: Label
var _inventory_hint: Label
var _hotbar_slot_buttons: Array[Button] = []
var _inventory_item_buttons: Array[Button] = []
var _selected_inventory_id: StringName = &""
var _restore_focus_item_id: StringName = &""
var _inventory: PlayerInventory
var _hotbar: PlayerHotbar
var _gear_selection: Panel
var _show_keyboard_focus := false


var _map_overlay: Control
var _map_title_label: Label
var _map_route_label: Label
var _map_start_label: Label

var _journal_overlay: Control
var _journal_title_cover: ColorRect
var _journal_heading_label: Label
var _journal_area_label: Label
var _pip_field_note_label: Label
var _lookout_traveller_stage: StringName = &"undiscovered"
var _lookout_traveller_guidance := ""
var _lookout_traveller_entry: PanelContainer
var _lookout_traveller_portrait: SubViewportContainer
var _lookout_traveller_portrait_viewport: SubViewport
var _lookout_traveller_portrait_camera: Camera3D
var _lookout_traveller_portrait_actor: LookoutTravellerView
var _lookout_traveller_title: Label
var _lookout_traveller_body: Label
var _lookout_traveller_next_action: Label
var _skills_page: ColonySkillsPage
var _colony_skills_snapshot: Dictionary = {
	"skill_name": "Colony Craft",
	"xp": 0,
	"level": 1,
	"next_threshold": 20,
	"unlock_name": "Trail Bench",
	"unlocked": false,
}

var _category_tabs: Control
var _skills_tab_patch: TextureRect
var _settings_control: Control
var _viewport: Viewport
var _level_progress_provider: LevelProgressProvider


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewport = get_viewport()
	var journal_theme := Theme.new()
	journal_theme.default_font = JOURNAL_FONT
	journal_theme.default_font_size = 22
	journal_theme.set_color("font_color", "Label", INK)
	journal_theme.set_color("font_color", "Button", INK)
	theme = journal_theme
	_build_canvas()
	_build_gear_page()
	_build_map_page()
	_build_journal_page()
	_build_skills_page()
	_build_settings_page()
	_build_navigation()
	if not _viewport.size_changed.is_connected(_fit_canvas):
		_viewport.size_changed.connect(_fit_canvas)
	SAFE_AREA_SCRIPT.watch(self, _fit_canvas)
	_update_content()
	_fit_canvas()
	call_deferred("_focus_active_tab")


func _exit_tree() -> void:
	if _viewport != null and _viewport.size_changed.is_connected(_fit_canvas):
		_viewport.size_changed.disconnect(_fit_canvas)


## Set the layout before first display, and refresh the data when reopening.
func configure(mobile: bool) -> void:
	_mobile = mobile
	if not is_node_ready():
		return
	if _settings_control != null and _settings_control.has_method("configure"):
		_settings_control.call("configure", _mobile)
	if _skills_page != null:
		_skills_page.configure(_mobile)
	_fit_canvas()
	_update_content()
	_focus_active_tab.call_deferred()


## The gameplay HUD supplies the active level's explicit progress provider.
func bind_level_progress_provider(provider: LevelProgressProvider) -> void:
	if _level_progress_provider == provider:
		return
	_level_progress_provider = provider
	if _journal_overlay != null:
		_update_content()


## Show the saved Lookout visitor stage without making the journal authoritative.
func set_lookout_traveller_stage(stage: StringName) -> void:
	match stage:
		&"discovered", &"resting":
			_lookout_traveller_stage = stage
		_:
			_lookout_traveller_stage = &"undiscovered"
	_update_lookout_traveller_entry()


## Show the active Valley player's next useful action in the traveller entry.
## The session owns the context; this view only formats and presents it.
func set_lookout_traveller_guidance(text: String) -> void:
	_lookout_traveller_guidance = text.strip_edges()
	_update_lookout_traveller_entry()


## Gear and the gameplay hotbar share the runner-owned inventory and shortcuts.
func bind_player_inventory(inventory: PlayerInventory, hotbar: PlayerHotbar) -> void:
	if _inventory != null and _inventory.changed.is_connected(_on_inventory_changed):
		_inventory.changed.disconnect(_on_inventory_changed)
	if _hotbar != null and _hotbar.changed.is_connected(_on_hotbar_changed):
		_hotbar.changed.disconnect(_on_hotbar_changed)
	_inventory = inventory
	_hotbar = hotbar
	if _inventory != null:
		_inventory.changed.connect(_on_inventory_changed)
	if _hotbar != null:
		_hotbar.changed.connect(_on_hotbar_changed)
	_refresh_inventory()


## Supply a player's durable Colony Craft display facts. Missing progress uses
## the default level-one, zero-XP track on levels without colony progression.
func set_colony_skills_snapshot(snapshot: Dictionary) -> void:
	_colony_skills_snapshot = snapshot.duplicate(true)
	if _skills_page != null:
		_skills_page.apply_snapshot(_colony_skills_snapshot)


## Forward current HUD toggles so the Options controls guide shows live state.
func set_hud_state(touch_enabled: bool, inspector_enabled: bool) -> void:
	_touch_enabled = touch_enabled
	_inspector_enabled = inspector_enabled
	if _settings_control != null and _settings_control.has_method("set_hud_state"):
		_settings_control.call("set_hud_state", touch_enabled, inspector_enabled)


## The HUD calls this before resuming, giving an open controls guide first chance to close.
func close_guide() -> bool:
	if _active_page != Page.OPTIONS or _settings_control == null:
		return false
	if not _settings_control.has_method("close_guide"):
		return false
	return bool(_settings_control.call("close_guide"))


func _build_canvas() -> void:
	_design_canvas = Control.new()
	_design_canvas.name = "DesignCanvas"
	_design_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design_canvas.position = Vector2.ZERO
	_design_canvas.size = DESKTOP_SIZE
	add_child(_design_canvas)

	_background = TextureRect.new()
	_background.name = "JournalArtwork"
	_background.position = Vector2.ZERO
	_background.size = DESKTOP_SIZE
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_SCALE
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design_canvas.add_child(_background)


func _build_gear_page() -> void:
	_gear_overlay = _new_overlay("GearContent")
	_gear_preview = SCARF_PREVIEW_SCRIPT.new() as Control
	_gear_preview.name = "ScarfPreview"
	_gear_overlay.add_child(_gear_preview)

	_inventory_title_cover = ColorRect.new()
	_inventory_title_cover.name = "InventoryTitleCover"
	_inventory_title_cover.color = Color("#fff0df")
	_inventory_title_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_overlay.add_child(_inventory_title_cover)
	_inventory_title_label = _new_label(_gear_overlay, "InventoryTitleLabel", 42)
	_inventory_title_label.text = "Inventory"

	_gear_details_title = _new_label(_gear_overlay, "GearDetailsTitle", 27)
	_gear_details_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear_details_body = _new_label(_gear_overlay, "GearDetailsBody", 20)
	_gear_details_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	for index in 3:
		var equipment_button := _new_button("EquipmentSlot%d" % index, _gear_overlay, "Inspect " + GEAR_TITLES[index])
		equipment_button.text = ["Scarf", "Snorkel", "Lantern"][index]
		equipment_button.flat = false
		equipment_button.add_theme_color_override("font_color", INK)
		equipment_button.add_theme_color_override("font_hover_color", INK)
		equipment_button.add_theme_color_override("font_focus_color", INK)
		equipment_button.add_theme_font_size_override("font_size", 13 if not _mobile else 10)
		equipment_button.add_theme_stylebox_override("normal", _highlight_style(Color("#fff2df"), Color("#d59c70"), 1, 11))
		equipment_button.add_theme_stylebox_override("pressed", _highlight_style(Color("#f1d5c6"), FOCUS_EDGE, 2, 11))
		equipment_button.pressed.connect(_select_gear.bind(index))
		_gear_buttons.append(equipment_button)
		_connect_dashed_outline(equipment_button, false)

	_inventory_grid = Control.new()
	_inventory_grid.name = "InventoryGrid"
	_inventory_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inventory_backing = TextureRect.new()
	_inventory_backing.name = "InventoryBacking"
	_inventory_backing.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_inventory_backing.stretch_mode = TextureRect.STRETCH_SCALE
	_inventory_backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_overlay.add_child(_inventory_backing)
	_gear_overlay.move_child(_inventory_backing, _inventory_title_cover.get_index())
	_gear_overlay.add_child(_inventory_grid)
	for slot_index in 24:
		var item_button := Button.new()
		item_button.name = "InventorySlot%02d" % (slot_index + 1)
		item_button.focus_mode = Control.FOCUS_ALL
		item_button.mouse_filter = Control.MOUSE_FILTER_STOP
		item_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		item_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		item_button.add_theme_constant_override("icon_max_width", 36 if not _mobile else 26)
		item_button.expand_icon = true
		item_button.custom_minimum_size = Vector2.ZERO
		item_button.add_theme_font_size_override("font_size", 13)
		item_button.add_theme_color_override("font_color", INK)
		item_button.add_theme_stylebox_override("normal", _highlight_style(Color("#fff5e866"), Color("#d6aa8a66"), 1, 8))
		item_button.add_theme_stylebox_override("hover", _highlight_style(Color("#ffefd0"), FOCUS_EDGE, 2, 8))
		item_button.add_theme_stylebox_override("focus", _highlight_style(Color("#ffefd0"), FOCUS_EDGE, 2, 8))
		item_button.pressed.connect(_select_inventory_slot.bind(slot_index))
		item_button.focus_entered.connect(_remember_inventory_focus.bind(slot_index), CONNECT_DEFERRED)
		_inventory_grid.add_child(item_button)
		_inventory_item_buttons.append(item_button)
	_inventory_hint = _new_label(_gear_overlay, "InventoryHint", 17)
	_inventory_hint.text = "Choose an item, then assign it to a shortcut"
	_inventory_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for slot in 3:
		var slot_button := _new_button("GearHotbarSlot%d" % (slot + 1), _gear_overlay, "Hotbar slot %d" % (slot + 1))
		slot_button.flat = false
		slot_button.add_theme_color_override("font_color", INK)
		slot_button.add_theme_color_override("font_hover_color", INK)
		slot_button.add_theme_color_override("font_pressed_color", INK)
		slot_button.add_theme_color_override("font_focus_color", INK)
		slot_button.add_theme_stylebox_override("normal", _highlight_style(Color("#fff3e3"), Color("#d59c70"), 1, 10))
		slot_button.add_theme_stylebox_override("hover", _highlight_style(Color("#ffefd0"), FOCUS_EDGE, 2, 10))
		slot_button.add_theme_stylebox_override("pressed", _highlight_style(Color("#f1d5c6"), FOCUS_EDGE, 2, 10))
		slot_button.add_theme_stylebox_override("focus", _highlight_style(Color("#fff3e3"), FOCUS_EDGE, 2, 10))
		slot_button.pressed.connect(_assign_selected_to_slot.bind(slot))
		_hotbar_slot_buttons.append(slot_button)

	_gear_selection = Panel.new()
	_gear_selection.name = "GearSelection"
	_gear_selection.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_overlay.add_child(_gear_selection)


func _build_journal_page() -> void:
	_journal_overlay = _new_overlay("JournalContent")
	_journal_title_cover = ColorRect.new()
	_journal_title_cover.name = "JournalTitleCover"
	_journal_title_cover.color = Color("#fff0df")
	_journal_title_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_journal_overlay.add_child(_journal_title_cover)
	_journal_heading_label = _new_label(_journal_overlay, "JournalHeadingLabel", 42)
	_journal_heading_label.text = "Field Notes"
	_journal_area_label = _new_label(_journal_overlay, "JournalAreaLabel", 18)
	_journal_area_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_journal_area_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pip_field_note_label = _new_label(_journal_overlay, "PipFieldNoteLabel", 27)
	_pip_field_note_label.text = "Pip Field Note"
	_build_lookout_traveller_entry()


func _build_lookout_traveller_entry() -> void:
	_lookout_traveller_entry = PanelContainer.new()
	_lookout_traveller_entry.name = "LookoutTravellerEntry"
	_lookout_traveller_entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lookout_traveller_entry.hide()
	_set_accessibility_name(_lookout_traveller_entry, "Creek Lookout visitor journal entry")
	_lookout_traveller_entry.accessibility_description = "A visitor at Creek Lookout needs a place to rest."
	var entry_style := _highlight_style(Color("#fff0db"), Color("#d895a3"), 1, 12)
	entry_style.content_margin_left = 9
	entry_style.content_margin_right = 9
	entry_style.content_margin_top = 7
	entry_style.content_margin_bottom = 7
	_lookout_traveller_entry.add_theme_stylebox_override("panel", entry_style)
	_journal_overlay.add_child(_lookout_traveller_entry)

	var entry_row := HBoxContainer.new()
	entry_row.name = "LookoutTravellerEntryRow"
	entry_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lookout_traveller_entry.add_child(entry_row)

	var portrait_frame := PanelContainer.new()
	portrait_frame.name = "LookoutTravellerPortraitFrame"
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style := _highlight_style(Color("#f4dfd8"), Color("#d895a3"), 1, 10)
	frame_style.content_margin_left = 2
	frame_style.content_margin_right = 2
	frame_style.content_margin_top = 2
	frame_style.content_margin_bottom = 2
	portrait_frame.add_theme_stylebox_override("panel", frame_style)
	entry_row.add_child(portrait_frame)

	_lookout_traveller_portrait = SubViewportContainer.new()
	_lookout_traveller_portrait.name = "LookoutTravellerPortrait"
	_lookout_traveller_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lookout_traveller_portrait.stretch = true
	_lookout_traveller_portrait.stretch_shrink = 2
	_set_accessibility_name(_lookout_traveller_portrait, "Tired traveller illustration")
	_lookout_traveller_portrait.accessibility_description = "The traveller waiting at Creek Lookout."
	portrait_frame.add_child(_lookout_traveller_portrait)

	_lookout_traveller_portrait_viewport = SubViewport.new()
	_lookout_traveller_portrait_viewport.name = "LookoutTravellerPortraitViewport"
	_lookout_traveller_portrait_viewport.size = Vector2i(192, 256)
	_lookout_traveller_portrait_viewport.transparent_bg = true
	_lookout_traveller_portrait_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_lookout_traveller_portrait.add_child(_lookout_traveller_portrait_viewport)

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#fff0db")
	environment.ambient_light_energy = 0.8
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	_lookout_traveller_portrait_viewport.add_child(world_environment)

	var key_light := DirectionalLight3D.new()
	key_light.name = "LookoutTravellerPortraitLight"
	key_light.position = Vector3(0.55, 0.9, 1.15)
	key_light.light_color = Color("#fff1df")
	key_light.light_energy = 1.0
	key_light.shadow_enabled = false
	_lookout_traveller_portrait_viewport.add_child(key_light)
	key_light.look_at(Vector3(0.0, 0.35, 0.0), Vector3.UP)

	_lookout_traveller_portrait_camera = Camera3D.new()
	_lookout_traveller_portrait_camera.name = "LookoutTravellerPortraitCamera"
	_lookout_traveller_portrait_camera.fov = 38.0
	_lookout_traveller_portrait_camera.near = 0.01
	_lookout_traveller_portrait_camera.far = 20.0
	_lookout_traveller_portrait_camera.current = true
	_lookout_traveller_portrait_viewport.add_child(_lookout_traveller_portrait_camera)

	var details := VBoxContainer.new()
	details.name = "LookoutTravellerDetails"
	details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry_row.add_child(details)

	_lookout_traveller_title = _new_label(details, "LookoutTravellerTitle", 24)
	_lookout_traveller_title.text = "Tired traveller"
	_lookout_traveller_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_set_accessibility_name(_lookout_traveller_title, "Tired traveller")
	_lookout_traveller_body = _new_label(details, "LookoutTravellerBody", 18)
	_lookout_traveller_body.text = "At the Lookout oak, build a Trail Bench with 1 Branch Wood and 2 River Pebbles."
	_lookout_traveller_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lookout_traveller_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lookout_traveller_next_action = _new_label(details, "LookoutTravellerNextAction", 18)
	_lookout_traveller_next_action.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lookout_traveller_next_action.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lookout_traveller_next_action.add_theme_color_override("font_color", Color("#8f3c68"))
	_set_accessibility_name(_lookout_traveller_next_action, "Next action")
	_update_lookout_traveller_entry()


func _frame_lookout_traveller_portrait() -> void:
	if not is_instance_valid(_lookout_traveller_portrait_actor) or not is_instance_valid(_lookout_traveller_portrait_camera):
		return
	var bounds := AABB()
	var has_mesh := false
	for child in _lookout_traveller_portrait_actor.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		if mesh_instance.mesh == null:
			continue
		var mesh_bounds := mesh_instance.global_transform * mesh_instance.get_aabb()
		bounds = mesh_bounds if not has_mesh else bounds.merge(mesh_bounds)
		has_mesh = true
	if not has_mesh:
		bounds = AABB(Vector3(-0.24, 0.0, -0.1), Vector3(0.48, 0.8, 0.2))
	var target := bounds.get_center() + Vector3(0.0, bounds.size.y * 0.03, 0.0)
	var half_height := maxf(bounds.size.y * 0.5, 0.28)
	var distance := half_height / tan(deg_to_rad(_lookout_traveller_portrait_camera.fov * 0.5)) * 1.16
	_lookout_traveller_portrait_camera.position = target + Vector3(0.0, 0.0, distance)
	_lookout_traveller_portrait_camera.look_at(target, Vector3.UP)


func _ensure_lookout_traveller_portrait_actor() -> void:
	if is_instance_valid(_lookout_traveller_portrait_actor) or not ResourceLoader.exists(LOOKOUT_TRAVELLER_SCENE_PATH):
		return
	var traveller_scene := load(LOOKOUT_TRAVELLER_SCENE_PATH) as PackedScene
	if traveller_scene == null:
		return
	_lookout_traveller_portrait_actor = traveller_scene.instantiate() as LookoutTravellerView
	if _lookout_traveller_portrait_actor == null:
		return
	_lookout_traveller_portrait_actor.name = "LookoutTravellerPortraitActor"
	_lookout_traveller_portrait_viewport.add_child(_lookout_traveller_portrait_actor)
	_lookout_traveller_portrait_actor.set_stage(_lookout_traveller_stage, null)
	call_deferred("_frame_lookout_traveller_portrait")


func _update_lookout_traveller_entry() -> void:
	if _lookout_traveller_entry == null:
		return
	var discovered := _lookout_traveller_stage == &"discovered" or _lookout_traveller_stage == &"resting"
	_lookout_traveller_entry.visible = discovered
	if not discovered:
		return
	_ensure_lookout_traveller_portrait_actor()
	if is_instance_valid(_lookout_traveller_portrait_actor):
		_lookout_traveller_portrait_actor.set_stage(_lookout_traveller_stage, null)
	if _lookout_traveller_stage == &"resting":
		_lookout_traveller_title.text = "A place to rest"
		_lookout_traveller_title.accessibility_description = "A place to rest"
		_lookout_traveller_body.text = "With Fern’s Branch Wood and two River Pebbles, you built a Trail Bench beneath the Lookout oak. The traveller can rest here."
		_lookout_traveller_next_action.hide()
		_lookout_traveller_entry.accessibility_description = "With Fern’s Branch Wood and two River Pebbles, you built a Trail Bench beneath the Lookout oak. The traveller can rest here."
		_lookout_traveller_portrait.accessibility_description = "The traveller resting beneath the Lookout oak."
	else:
		_lookout_traveller_title.text = "Tired traveller"
		_lookout_traveller_title.accessibility_description = "Tired traveller"
		_lookout_traveller_body.text = "At the Lookout oak, build a Trail Bench with 1 Branch Wood and 2 River Pebbles."
		var guidance := _lookout_traveller_guidance
		_lookout_traveller_next_action.visible = not guidance.is_empty()
		if not guidance.is_empty():
			_lookout_traveller_next_action.text = "Next · %s" % guidance
			_lookout_traveller_next_action.accessibility_description = "Next action: %s" % guidance
			_lookout_traveller_entry.accessibility_description = "%s Build a Trail Bench at the Lookout oak with one Branch Wood and two River Pebbles." % guidance
		else:
			_lookout_traveller_entry.accessibility_description = "The tired traveller is waiting at Creek Lookout. The Trail Bench needs one Branch Wood and two River Pebbles."
		_lookout_traveller_portrait.accessibility_description = "The tired traveller waiting at Creek Lookout."


func _build_skills_page() -> void:
	_skills_tab_patch = TextureRect.new()
	_skills_tab_patch.name = "SkillsActiveTabPatch"
	_skills_tab_patch.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_skills_tab_patch.stretch_mode = TextureRect.STRETCH_SCALE
	_skills_tab_patch.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skills_tab_patch.hide()
	_design_canvas.add_child(_skills_tab_patch)
	_skills_page = SKILLS_PAGE_SCRIPT.new() as ColonySkillsPage
	_skills_page.name = "SkillsPage"
	_skills_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design_canvas.add_child(_skills_page)
	_skills_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_skills_page.configure(_mobile)
	_skills_page.apply_snapshot(_colony_skills_snapshot)


func _build_map_page() -> void:
	_map_overlay = _new_overlay("MapContent")
	_map_title_label = _new_label(_map_overlay, "MapTitleLabel", 40)
	_map_title_label.text = "Woodland Field Guide"
	_map_route_label = _new_label(_map_overlay, "MapRouteLabel", 27)
	_map_route_label.text = "Pip’s lantern route"
	_map_route_label.position = Vector2(672, 452)
	_map_route_label.size = Vector2(397, 46)
	_map_start_label = _new_label(_map_overlay, "MapStartLabel", 22)
	_map_start_label.text = "Trail start"
	_map_start_label.position = Vector2(735, 529)
	_map_start_label.size = Vector2(104, 42)



func _build_settings_page() -> void:
	_settings_control = SETTINGS_SCRIPT.new() as Control
	_settings_control.name = "SettingsPage"
	_settings_control.mouse_filter = Control.MOUSE_FILTER_STOP
	_design_canvas.add_child(_settings_control)
	_settings_control.connect("quit_to_main_menu_requested", quit_to_main_menu_requested.emit)
	if _settings_control.has_signal("toggle_touch_requested"):
		_settings_control.connect("toggle_touch_requested", _forward_touch_toggle)
	if _settings_control.has_signal("toggle_inspector_requested"):
		_settings_control.connect("toggle_inspector_requested", _forward_inspector_toggle)
	if _settings_control.has_method("set_modal_host"):
		_settings_control.call("set_modal_host", self)
	var categories := CATEGORY_TABS_SCRIPT.new() as Control
	categories.name = "CategoryTabs"
	_settings_control.add_child(categories)
	_category_tabs = categories
	if categories.has_signal("section_selected"):
		categories.connect("section_selected", _on_category_section_selected)
	if _settings_control.has_method("configure"):
		_settings_control.call("configure", _mobile)
	if _settings_control.has_method("set_hud_state"):
		_settings_control.call("set_hud_state", _touch_enabled, _inspector_enabled)


func _build_navigation() -> void:
	var names := ["GearTabButton", "MapTabButton", "JournalTabButton", "OptionsTabButton", "SkillsTabButton"]
	var accessible_names := ["Gear", "Map", "Journal", "Options", "Skills"]
	for index in Page.size():
		var tab := _new_button(names[index], _design_canvas, accessible_names[index])
		if index == Page.SKILLS:
			_configure_skills_tab(tab)
		tab.pressed.connect(_on_tab_pressed.bind(index))
		_connect_dashed_outline(tab, true)
		_tab_buttons.append(tab)
	_resume_button = _new_button("ResumeButton", _design_canvas, "Resume game")
	_resume_button.pressed.connect(_on_resume_pressed)

	for index in _tab_buttons.size():
		var button := _tab_buttons[index]
		button.focus_neighbor_left = button.get_path_to(_tab_buttons[(index - 1 + _tab_buttons.size()) % _tab_buttons.size()])
		button.focus_neighbor_right = button.get_path_to(_tab_buttons[(index + 1) % _tab_buttons.size()])
	_tab_buttons[0].focus_neighbor_bottom = _tab_buttons[0].get_path_to(_gear_buttons[0])
	_gear_buttons[0].focus_neighbor_top = _gear_buttons[0].get_path_to(_tab_buttons[0])
	_gear_buttons[0].focus_neighbor_right = _gear_buttons[0].get_path_to(_gear_buttons[1])
	_gear_buttons[1].focus_neighbor_left = _gear_buttons[1].get_path_to(_gear_buttons[0])
	_gear_buttons[1].focus_neighbor_bottom = _gear_buttons[1].get_path_to(_gear_buttons[2])
	_gear_buttons[2].focus_neighbor_top = _gear_buttons[2].get_path_to(_gear_buttons[0])
	_gear_buttons[2].focus_neighbor_right = _gear_buttons[2].get_path_to(_gear_buttons[1])
	_gear_buttons[2].focus_neighbor_left = _gear_buttons[2].get_path_to(_gear_buttons[0])
	_tab_buttons.back().focus_neighbor_right = _tab_buttons.back().get_path_to(_resume_button)
	var options_tab: Button = _tab_buttons[Page.OPTIONS]
	var quit_button := _settings_control.get_node("QuitToMainMenuButton") as Button
	options_tab.focus_neighbor_bottom = options_tab.get_path_to(quit_button)
	quit_button.focus_neighbor_top = quit_button.get_path_to(options_tab)
	_resume_button.focus_neighbor_left = _resume_button.get_path_to(_tab_buttons[Page.SKILLS])
	_resume_button.focus_neighbor_right = _resume_button.get_path_to(_tab_buttons[0])
	_tab_buttons[Page.SKILLS].focus_neighbor_bottom = _tab_buttons[Page.SKILLS].get_path_to(_resume_button)
	_resume_button.focus_neighbor_top = _resume_button.get_path_to(_tab_buttons[Page.SKILLS])


func _configure_skills_tab(tab: Button) -> void:
	tab.text = "Skills"
	tab.flat = false
	tab.add_theme_font_override("font", JOURNAL_FONT)
	tab.add_theme_font_size_override("font_size", 19 if not _mobile else 14)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		tab.add_theme_color_override(state, INK)
	tab.add_theme_stylebox_override("pressed", _highlight_style(Color("#ebc3ce"), Color("#8f3c68"), 3, 14))
	_set_accessibility_name(tab, "Skills · Colony Craft progress and Trail Bench unlock")
	_set_skills_tab_active(tab, false)


func _set_skills_tab_active(tab: Button, active: bool) -> void:
	var fill := Color("#d8c9ec") if active else Color("#fff0db")
	var edge := Color("#795c9f") if active else Color("#be6c8e")
	var width := 3 if active else 2
	tab.add_theme_stylebox_override("normal", _highlight_style(fill, edge, width, 14))
	tab.add_theme_stylebox_override("hover", _highlight_style(Color("#f3d6d8"), FOCUS_EDGE, 2, 14))


func _new_overlay(overlay_name: String) -> Control:
	var overlay := Control.new()
	overlay.name = overlay_name
	overlay.position = Vector2.ZERO
	overlay.size = DESKTOP_SIZE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_design_canvas.add_child(overlay)
	return overlay


func _new_label(parent: Control, label_name: String, font_size: int) -> Label:
	var label := Label.new()
	label.name = label_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", INK)
	label.add_theme_font_size_override("font_size", font_size)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _new_button(button_name: String, parent: Control, accessible_name: String) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = ""
	button.flat = true
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("hover", _highlight_style(HOVER_FILL, Color.TRANSPARENT, 0, 17))
	button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	button.add_theme_stylebox_override("disabled", StyleBoxEmpty.new())
	var focus := _highlight_style(Color.TRANSPARENT, FOCUS_EDGE, 2, 12)
	focus.set_expand_margin_all(-5.0)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", Color.TRANSPARENT)
	button.add_theme_color_override("font_hover_color", Color.TRANSPARENT)
	button.add_theme_color_override("font_pressed_color", Color.TRANSPARENT)
	button.add_theme_color_override("font_focus_color", Color.TRANSPARENT)
	_set_accessibility_name(button, accessible_name)
	parent.add_child(button)
	return button


func _connect_dashed_outline(button: Button, is_tab: bool) -> void:
	var empty := StyleBoxEmpty.new()
	button.add_theme_stylebox_override("focus", empty)
	button.add_theme_stylebox_override("hover", empty)
	button.focus_entered.connect(button.queue_redraw)
	button.focus_exited.connect(button.queue_redraw)
	button.mouse_entered.connect(button.queue_redraw)
	button.mouse_exited.connect(button.queue_redraw)
	button.draw.connect(_draw_dashed_outline.bind(button, is_tab))


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventJoypadButton and event.button_index == JOY_BUTTON_A and not event.is_action(&"ui_accept"):
		var confirm := InputEventAction.new()
		confirm.action = &"ui_accept"
		confirm.pressed = event.pressed
		get_viewport().set_input_as_handled()
		get_viewport().push_input(confirm, true)
		return
	var keyboard_focus := _show_keyboard_focus
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed):
		keyboard_focus = false
	elif event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev") \
			or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") \
			or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		keyboard_focus = true
	if keyboard_focus == _show_keyboard_focus:
		return
	_show_keyboard_focus = keyboard_focus
	for button in _gear_buttons + _tab_buttons:
		button.queue_redraw()


func _draw_dashed_outline(button: Button, is_tab: bool) -> void:
	var emphasized := not button.disabled and (button.has_focus() if _show_keyboard_focus else button.is_hovered())
	if not is_tab and not emphasized:
		return
	var outline := _trace_tab_stitching(button) if is_tab else _trace_gear_rim(button.size)
	var thread_color := FOCUS_EDGE if emphasized else Color("#fff0da")
	var perimeter := outline.get_baked_length()
	var count := maxi(1, roundi(perimeter / (12.0 if is_tab else 11.0)))
	var pitch := perimeter / count
	for dash in count:
		var points := PackedVector2Array()
		for sample in range(4):
			points.append(outline.sample_baked(pitch * (dash + 0.18 + 0.19 * sample)))
		if is_tab:
			button.draw_polyline(points, Color("#8e513d66"), 4.2, true)
		button.draw_polyline(points, thread_color, 2.6, true)


func _trace_tab_stitching(button: Button) -> Curve2D:
	# Trace the thread along the tab cutout, leaving more cloth above Gear
	# and to the left of Journal. Hover only changes the thread color.
	var index := _tab_buttons.find(button)
	var outer_radius := Vector2(19.0, 19.0) if _mobile else Vector2(22.8, 24.37)
	var top := 4.0 if _mobile else 0.0
	var binding := 49.0 if _mobile else 56.0
	var edge_inset := 8.0 if _mobile else 9.0
	var left_inset := edge_inset + (3.0 if index == Page.JOURNAL else 0.0)
	var top_inset := edge_inset + (3.0 if index == Page.GEAR else 0.0)
	var left_center := Vector2(outer_radius.x, top + outer_radius.y)
	var right_center := Vector2(button.size.x - outer_radius.x, top + outer_radius.y)
	var left_radius := outer_radius - Vector2(left_inset, top_inset)
	var right_radius := outer_radius - Vector2(edge_inset, top_inset)
	var outline := Curve2D.new()
	outline.bake_interval = 1.0
	outline.add_point(Vector2(left_inset, binding))
	for step in range(13):
		var angle := PI + step * PI / 24.0
		outline.add_point(left_center + Vector2.from_angle(angle) * left_radius)
	for step in range(13):
		var angle := -PI * 0.5 + step * PI / 24.0
		outline.add_point(right_center + Vector2.from_angle(angle) * right_radius)
	outline.add_point(Vector2(button.size.x - edge_inset, binding))
	return outline


func _trace_gear_rim(size: Vector2) -> Curve2D:
	var inset := 6.0
	var rect := Rect2(Vector2.ZERO, size).grow(-inset)
	var radius := _gear_corner_radius() - inset
	var centers := [
		rect.position + Vector2(radius, radius),
		Vector2(rect.end.x - radius, rect.position.y + radius),
		rect.end - Vector2(radius, radius),
		Vector2(rect.position.x + radius, rect.end.y - radius),
	]
	var outline := Curve2D.new()
	outline.bake_interval = 1.0
	for corner in centers.size():
		var start_angle := PI + corner * PI * 0.5
		for step in range(7):
			var angle := start_angle + step * PI / 12.0
			outline.add_point(centers[corner] + Vector2.from_angle(angle) * radius)
	outline.add_point(outline.get_point_position(0))
	return outline


func _gear_corner_radius() -> int:
	return 18 if _mobile else 25


func _highlight_style(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	return style


func _set_accessibility_name(control: Control, accessible_name: String) -> void:
	for property in control.get_property_list():
		if StringName(property.get("name", "")) == &"accessibility_name":
			control.set("accessibility_name", accessible_name)
			return


func _layout_controls() -> void:
	if _design_canvas == null:
		return
	var design_size := MOBILE_SIZE if _mobile else DESKTOP_SIZE
	_design_canvas.size = design_size
	_background.size = design_size
	for overlay in [_gear_overlay, _map_overlay, _journal_overlay]:
		overlay.size = design_size
		overlay.position = Vector2.ZERO
	_skills_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	call_deferred("_configure_skills_page_after_layout")

	if _mobile:
		_gear_preview.position = Vector2(518.0, 60.0)
		_gear_preview.size = Vector2(274.0, 246.0)
		_journal_area_label.position = Vector2(133.0, 180.0)
		_journal_area_label.size = Vector2(315.0, 25.0)
		_journal_area_label.add_theme_font_size_override("font_size", 16)
		_journal_heading_label.position = Vector2(168.0, 73.0)
		_journal_heading_label.size = Vector2(242.0, 62.0)
		_journal_heading_label.add_theme_font_size_override("font_size", 29)
		_journal_title_cover.position = Vector2(158.0, 65.0)
		_journal_title_cover.size = Vector2(274.0, 79.0)
		_pip_field_note_label.position = Vector2(505.0, 297.0)
		_pip_field_note_label.size = Vector2(326.0, 34.0)
		_pip_field_note_label.add_theme_font_size_override("font_size", 19)
		_map_title_label.text = "Woodland Field Guide · Lantern Cottage"
		_map_title_label.position = Vector2(146.0, 344.0)
		_map_title_label.size = Vector2(586.0, 38.0)
		_map_title_label.add_theme_font_size_override("font_size", 20)
	else:
		_gear_preview.position = Vector2(671.0, 107.0)
		_gear_preview.size = Vector2(404.0, 350.0)
		_journal_area_label.position = Vector2(164.0, 288.0)
		_journal_area_label.size = Vector2(434.0, 42.0)
		_journal_area_label.add_theme_font_size_override("font_size", 18)
		_journal_heading_label.position = Vector2(219.0, 132.0)
		_journal_heading_label.size = Vector2(424.0, 88.0)
		_journal_heading_label.add_theme_font_size_override("font_size", 42)
		_journal_title_cover.position = Vector2(180.0, 119.0)
		_journal_title_cover.size = Vector2(520.0, 115.0)
		_pip_field_note_label.position = Vector2(654.0, 479.0)
		_pip_field_note_label.size = Vector2(431.0, 48.0)
		_pip_field_note_label.add_theme_font_size_override("font_size", 27)
		_map_title_label.text = "Woodland Field Guide"
		_map_title_label.position = Vector2(214.0, 130.0)
		_map_title_label.size = Vector2(391.0, 70.0)
		_map_title_label.add_theme_font_size_override("font_size", 34)

	_layout_lookout_traveller_entry()
	_map_route_label.visible = not _mobile
	_map_start_label.visible = not _mobile
	var equipment_rects := [
		Rect2(Vector2(713, 325), Vector2(112, 38)),
		Rect2(Vector2(868, 232), Vector2(126, 38)),
		Rect2(Vector2(883, 383), Vector2(120, 38)),
	]
	if _mobile:
		equipment_rects = [Rect2(Vector2(516, 230), Vector2(83, 30)), Rect2(Vector2(692, 143), Vector2(97, 30)), Rect2(Vector2(696, 255), Vector2(92, 30))]
	for index in _gear_buttons.size():
		_gear_buttons[index].position = equipment_rects[index].position
		_gear_buttons[index].size = equipment_rects[index].size
	_inventory_grid.position = Vector2(142, 114) if _mobile else Vector2(170, 251)
	_inventory_grid.size = Vector2(310, 204) if _mobile else Vector2(425, 240)
	_inventory_backing.texture = load(MOBILE_PAPER_TILE if _mobile else DESKTOP_PAPER_TILE) as Texture2D
	_inventory_backing.position = Vector2(132, 72) if _mobile else Vector2(150, 236)
	_inventory_backing.size = Vector2(327, 326) if _mobile else Vector2(458, 344)
	for slot_index in _inventory_item_buttons.size():
		var cell := _inventory_grid.size / Vector2(6.0, 4.0)
		_inventory_item_buttons[slot_index].position = Vector2(slot_index % 6, slot_index / 6) * cell
		_inventory_item_buttons[slot_index].size = cell - Vector2(2.0, 2.0)
	_inventory_title_cover.position = Vector2(145, 76) if _mobile else Vector2(209, 126)
	_inventory_title_cover.size = Vector2(300, 34) if _mobile else Vector2(390, 82)
	_inventory_title_label.position = _inventory_title_cover.position
	_inventory_title_label.size = _inventory_title_cover.size
	_inventory_title_label.add_theme_font_size_override("font_size", 20 if _mobile else 42)
	_inventory_hint.position = Vector2(139, 324) if _mobile else Vector2(167, 490)
	_inventory_hint.size = Vector2(310, 22) if _mobile else Vector2(428, 24)
	_inventory_hint.add_theme_font_size_override("font_size", 15 if _mobile else 17)
	for slot in 3:
		_hotbar_slot_buttons[slot].position = Vector2(143 + slot * 103, 348) if _mobile else Vector2(154 + slot * 140, 518)
		_hotbar_slot_buttons[slot].size = Vector2(95, 44) if _mobile else Vector2(130, 49)
		_hotbar_slot_buttons[slot].add_theme_font_size_override("font_size", 12 if _mobile else 15)
		_hotbar_slot_buttons[slot].expand_icon = true
		_hotbar_slot_buttons[slot].add_theme_constant_override("icon_max_width", 22 if _mobile else 30)
	var selection_style := _highlight_style(Color.TRANSPARENT, Color("#ad529d"), 3, _gear_corner_radius())
	selection_style.set_expand_margin_all(1.0)
	_gear_selection.add_theme_stylebox_override("panel", selection_style)

	for index in _tab_buttons.size():
		var rect := _tab_rect(index)
		_tab_buttons[index].position = rect.position
		_tab_buttons[index].size = rect.size
	if _skills_tab_patch != null:
		var journal_tab_rect := _tab_rect(Page.JOURNAL)
		var options_art_paths: Array = MOBILE_ART_PATHS if _mobile else DESKTOP_ART_PATHS
		var art_patch := AtlasTexture.new()
		art_patch.atlas = load(options_art_paths[Page.OPTIONS]) as Texture2D
		art_patch.region = journal_tab_rect
		_skills_tab_patch.texture = art_patch
		_skills_tab_patch.position = journal_tab_rect.position
		_skills_tab_patch.size = journal_tab_rect.size
	if _tab_buttons.size() > Page.SKILLS:
		_tab_buttons[Page.SKILLS].add_theme_font_size_override("font_size", 19 if not _mobile else 14)
	var resume_rect := Rect2(950.0, 609.0, 292.0, 90.0)
	if _mobile:
		resume_rect = Rect2(742.0, 342.0, 169.0, 68.0)
	_resume_button.position = resume_rect.position
	_resume_button.size = resume_rect.size
	if _settings_control != null:
		_settings_control.position = Vector2(0.0, 64.0) if _mobile else Vector2(168.0, 145.0)
		_settings_control.size = Vector2(923.0, 300.0) if _mobile else Vector2(945.0, 474.0)
	if _category_tabs != null:
		_category_tabs.visible = _mobile and _active_page == Page.OPTIONS
	_update_hotbar_slot_buttons()
	_update_gear_details()


func _layout_lookout_traveller_entry() -> void:
	if _lookout_traveller_entry == null:
		return
	if _mobile:
		_lookout_traveller_entry.position = Vector2(133.0, 200.0)
		_lookout_traveller_entry.size = Vector2(360.0, 158.0)
		_lookout_traveller_portrait.custom_minimum_size = Vector2(66.0, 140.0)
		_lookout_traveller_title.add_theme_font_size_override("font_size", 17)
		_lookout_traveller_body.add_theme_font_size_override("font_size", 14)
		_lookout_traveller_next_action.add_theme_font_size_override("font_size", 14)
		_lookout_traveller_entry.get_node("LookoutTravellerEntryRow").add_theme_constant_override("separation", 8)
		_lookout_traveller_entry.get_node("LookoutTravellerEntryRow/LookoutTravellerDetails").add_theme_constant_override("separation", 2)
	else:
		_lookout_traveller_entry.position = Vector2(160.0, 350.0)
		_lookout_traveller_entry.size = Vector2(440.0, 190.0)
		_lookout_traveller_portrait.custom_minimum_size = Vector2(112.0, 150.0)
		_lookout_traveller_title.add_theme_font_size_override("font_size", 24)
		_lookout_traveller_body.add_theme_font_size_override("font_size", 18)
		_lookout_traveller_next_action.add_theme_font_size_override("font_size", 18)
		_lookout_traveller_entry.get_node("LookoutTravellerEntryRow").add_theme_constant_override("separation", 14)
		_lookout_traveller_entry.get_node("LookoutTravellerEntryRow/LookoutTravellerDetails").add_theme_constant_override("separation", 6)


func _layout_gear_details() -> void:
	var portrait_rect := _gear_preview.get_rect()
	var center_x := portrait_rect.get_center().x
	var title_width := 224.0 if _mobile else 370.0
	var body_width := 370.0
	var bottom := 571.0
	if _mobile:
		# Wrapped lines stay inside the page to the left of Resume.
		body_width = (_resume_button.position.x - center_x - 1.0) * 2.0
		bottom = 386.0
	_gear_details_title.add_theme_font_size_override("font_size", 19 if _mobile else 27)
	_gear_details_body.add_theme_font_size_override("font_size", 15 if _mobile else 19)

	# Give each Label its final wrap width before measuring the selected text.
	_gear_details_title.size = Vector2(title_width, 0.0)
	_gear_details_body.size = Vector2(body_width, 0.0)
	_gear_details_title.text = GEAR_TITLES[_selected_gear]
	_gear_details_body.text = GEAR_DESCRIPTIONS[_selected_gear]
	var title_height := _gear_details_title.get_minimum_size().y
	var body_height := _gear_details_body.get_minimum_size().y
	_gear_details_title.size = Vector2(title_width, title_height)
	_gear_details_body.size = Vector2(body_width, body_height)

	var gap := 4.0
	var top := portrait_rect.end.y + 4.0
	var caption_height := title_height + gap + body_height
	var caption_top := top + maxf(bottom - top - caption_height, 0.0) * 0.5
	_gear_details_title.position = Vector2(center_x - title_width * 0.5, caption_top)
	_gear_details_body.position = Vector2(center_x - body_width * 0.5, caption_top + title_height + gap)


func _tab_rect(index: int) -> Rect2:
	if _mobile:
		if index == Page.SKILLS:
			return Rect2(824.0, 4.0, 94.0, 53.0)
		var mobile_rects := [
			Rect2(145.0, 0.0, 156.0, 72.0),
			Rect2(320.0, 0.0, 151.0, 72.0),
			Rect2(491.0, 0.0, 153.0, 72.0),
			Rect2(665.0, 0.0, 156.0, 72.0),
		]
		return mobile_rects[index]
	if index == Page.SKILLS:
		return Rect2(1040.0, 44.0, 166.0, 59.0)
	var desktop_rects := [
		Rect2(277.0, 44.0, 187.0, 59.0),
		Rect2(470.0, 44.0, 181.0, 59.0),
		Rect2(657.0, 44.0, 184.0, 59.0),
		Rect2(847.0, 44.0, 187.0, 59.0),
	]
	return desktop_rects[index]


func _fit_canvas() -> void:
	if _design_canvas == null or _viewport == null:
		return
	var safe_bounds: Rect2 = SAFE_AREA_SCRIPT.view_bounds(_viewport)
	var design_size := MOBILE_SIZE if _mobile else DESKTOP_SIZE
	var fit_scale := minf(safe_bounds.size.x / design_size.x, safe_bounds.size.y / design_size.y)
	_design_canvas.scale = Vector2.ONE * fit_scale
	_design_canvas.position = safe_bounds.position + (safe_bounds.size - design_size * fit_scale) * 0.5
	_layout_controls()


func _update_content() -> void:
	if _background == null:
		return
	var art_paths: Array = MOBILE_ART_PATHS if _mobile else DESKTOP_ART_PATHS
	var art_index := Page.JOURNAL if _active_page == Page.SKILLS else _active_page
	_background.texture = load(art_paths[art_index]) as Texture2D
	_update_page_visibility()
	if _active_page == Page.JOURNAL:
		_update_journal_content()
	elif _active_page == Page.SKILLS and _skills_page != null:
		_skills_page.apply_snapshot(_colony_skills_snapshot)
	_update_gear_details()


func _configure_skills_page_after_layout() -> void:
	if _skills_page != null:
		_skills_page.configure(_mobile)


func _update_page_visibility() -> void:
	if _gear_overlay != null:
		_gear_overlay.visible = _active_page == Page.GEAR
	if _map_overlay != null:
		_map_overlay.visible = _active_page == Page.MAP
	if _journal_overlay != null:
		_journal_overlay.visible = _active_page == Page.JOURNAL
	if _skills_page != null:
		_skills_page.visible = _active_page == Page.SKILLS
	if _skills_tab_patch != null:
		_skills_tab_patch.visible = _active_page == Page.SKILLS
	if _tab_buttons.size() > Page.SKILLS:
		_set_skills_tab_active(_tab_buttons[Page.SKILLS], _active_page == Page.SKILLS)
	if _resume_button != null:
		_configure_resume_button(_active_page == Page.SKILLS)
	if _settings_control != null:
		_settings_control.visible = _active_page == Page.OPTIONS
		_settings_control.mouse_filter = Control.MOUSE_FILTER_STOP if _active_page == Page.OPTIONS else Control.MOUSE_FILTER_IGNORE
	if _category_tabs != null:
		_category_tabs.visible = _mobile and _active_page == Page.OPTIONS


func _configure_resume_button(skills_active: bool) -> void:
	if not skills_active:
		_resume_button.text = ""
		_resume_button.flat = true
		_resume_button.add_theme_color_override("font_color", Color.TRANSPARENT)
		_resume_button.add_theme_color_override("font_hover_color", Color.TRANSPARENT)
		_resume_button.add_theme_color_override("font_pressed_color", Color.TRANSPARENT)
		_resume_button.add_theme_color_override("font_focus_color", Color.TRANSPARENT)
		_resume_button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		_resume_button.add_theme_stylebox_override("hover", _highlight_style(HOVER_FILL, Color.TRANSPARENT, 0, 17))
		_resume_button.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		return
	_resume_button.text = "Resume"
	_resume_button.flat = false
	_resume_button.add_theme_font_override("font", JOURNAL_FONT)
	_resume_button.add_theme_font_size_override("font_size", 21 if not _mobile else 16)
	_resume_button.add_theme_color_override("font_color", INK)
	_resume_button.add_theme_color_override("font_hover_color", INK)
	_resume_button.add_theme_color_override("font_pressed_color", INK)
	_resume_button.add_theme_color_override("font_focus_color", INK)
	_resume_button.add_theme_stylebox_override("normal", _highlight_style(Color("#fff0d4"), Color("#d59c70"), 2, 18))
	_resume_button.add_theme_stylebox_override("hover", _highlight_style(Color("#f5d9c7"), FOCUS_EDGE, 2, 18))
	_resume_button.add_theme_stylebox_override("pressed", _highlight_style(Color("#ebc3ce"), Color("#8f3c68"), 3, 18))
	_resume_button.add_theme_stylebox_override("focus", _highlight_style(Color("#fff0d4"), FOCUS_EDGE, 3, 18))


func _update_journal_content() -> void:
	var area_name := LevelProgressProvider.EMPTY_AREA_NAME
	if _level_progress_provider != null:
		area_name = _level_progress_provider.get_area_name()
	_journal_area_label.text = area_name


func _refresh_inventory() -> void:
	if _inventory_grid == null:
		return
	var stacks: Array[Dictionary] = []
	if _inventory != null:
		stacks = _inventory.get_stacks()
	for slot_index in _inventory_item_buttons.size():
		var button := _inventory_item_buttons[slot_index]
		button.icon = null
		button.text = ""
		button.tooltip_text = "Empty inventory slot %d" % (slot_index + 1)
		button.set_meta("item_id", &"")
		button.set_meta("stack_index", -1)
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_theme_stylebox_override("disabled", _highlight_style(Color("#fff5e866"), Color("#d6aa8a66"), 1, 8))
	if stacks.is_empty():
		_inventory_hint.text = "No supplies yet · Pick up items in the world"
		_update_hotbar_slot_buttons()
		return
	_inventory_hint.text = "Choose an item, then assign it to shortcut 1, 2 or 3"
	for index in mini(stacks.size(), _inventory_item_buttons.size()):
		var stack: Dictionary = stacks[index]
		var item_id := StringName(stack.get("item_id", &""))
		var definition: ItemDefinition = _inventory.get_definition(item_id)
		var quantity := int(stack.get("count", 0))
		var title := definition.display_name if definition != null else String(item_id)
		var button := _inventory_item_buttons[index]
		button.disabled = false
		button.focus_mode = Control.FOCUS_ALL
		button.mouse_filter = Control.MOUSE_FILTER_STOP
		button.icon = definition.icon if definition != null else null
		button.add_theme_constant_override("icon_max_width", 36 if not _mobile else 26)
		button.expand_icon = true
		button.text = "×%d" % quantity if button.icon != null else "%s\n×%d" % [title.left(6), quantity]
		button.tooltip_text = "%s · %d in this stack" % [title, quantity]
		_set_accessibility_name(button, "%s, stack %d, quantity %d" % [title, int(stack.get("stack_index", 0)) + 1, quantity])
		button.set_meta("item_id", item_id)
		button.set_meta("stack_index", int(stack.get("stack_index", 0)))
		button.set_meta("quantity", quantity)
		button.add_theme_stylebox_override("normal", _highlight_style(Color("#fff2dc"), Color("#d59c70"), 1, 8))
	for index in _inventory_item_buttons.size():
		var button := _inventory_item_buttons[index]
		button.focus_neighbor_left = _focus_neighbor_for_slot(index, Vector2i.LEFT)
		button.focus_neighbor_right = _focus_neighbor_for_slot(index, Vector2i.RIGHT)
		button.focus_neighbor_top = _focus_neighbor_for_slot(index, Vector2i.UP)
		button.focus_neighbor_bottom = _focus_neighbor_for_slot(index, Vector2i.DOWN)
	_connect_gear_focus_routes()
	_update_hotbar_slot_buttons()
	if _restore_focus_item_id != &"":
		call_deferred("_restore_inventory_focus", _restore_focus_item_id)
		_restore_focus_item_id = &""


func _on_inventory_changed() -> void:
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null and focus_owner.has_meta("item_id"):
		_restore_focus_item_id = StringName(focus_owner.get_meta("item_id"))
	_refresh_inventory()


func _on_hotbar_changed() -> void:
	_update_hotbar_slot_buttons()


func _remember_inventory_focus(slot_index: int) -> void:
	if slot_index >= 0 and slot_index < _inventory_item_buttons.size():
		_restore_focus_item_id = StringName(_inventory_item_buttons[slot_index].get_meta("item_id", &""))


func _restore_inventory_focus(item_id: StringName) -> void:
	for button in _inventory_item_buttons:
		if not button.disabled and StringName(button.get_meta("item_id", &"")) == item_id:
			button.grab_focus()
			return
	if not _inventory_item_buttons.is_empty() and not _inventory_item_buttons[0].disabled:
		_inventory_item_buttons[0].grab_focus()


func _select_inventory_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= _inventory_item_buttons.size():
		return
	var item_id := StringName(_inventory_item_buttons[slot_index].get_meta("item_id", &""))
	if item_id.is_empty():
		return
	_selected_inventory_id = item_id
	var definition: ItemDefinition = _inventory.get_definition(item_id) if _inventory != null else null
	var item_name := definition.display_name if definition != null else String(item_id)
	var quantity := int(_inventory_item_buttons[slot_index].get_meta("quantity", 0))
	_inventory_hint.text = "%s ×%d selected · same slot toggles clear" % [item_name, quantity]


func _focus_neighbor_for_slot(slot_index: int, direction: Vector2i) -> NodePath:
	var col := slot_index % 6
	var row := slot_index / 6
	var next_col := col + direction.x
	var next_row := row + direction.y
	while next_col >= 0 and next_col < 6 and next_row >= 0 and next_row < 4:
		var candidate := next_row * 6 + next_col
		if not _inventory_item_buttons[candidate].disabled:
			return _inventory_item_buttons[slot_index].get_path_to(_inventory_item_buttons[candidate])
		next_col += direction.x
		next_row += direction.y
	return _inventory_item_buttons[slot_index].get_path_to(_inventory_item_buttons[slot_index])


func _connect_gear_focus_routes() -> void:
	var occupied_slots: Array[int] = []
	for index in _inventory_item_buttons.size():
		if not _inventory_item_buttons[index].disabled:
			occupied_slots.append(index)
	if occupied_slots.is_empty():
		return
	var first_index: int = occupied_slots[0]
	var last_index: int = occupied_slots.back()
	var last_row := last_index / 6
	for index in occupied_slots:
		if index / 6 == last_row:
			_inventory_item_buttons[index].focus_neighbor_bottom = _inventory_item_buttons[index].get_path_to(_hotbar_slot_buttons[0])
	_tab_buttons[Page.GEAR].focus_neighbor_bottom = _tab_buttons[Page.GEAR].get_path_to(_inventory_item_buttons[first_index])
	_inventory_item_buttons[first_index].focus_neighbor_top = _inventory_item_buttons[first_index].get_path_to(_tab_buttons[Page.GEAR])
	_hotbar_slot_buttons[0].focus_neighbor_left = _hotbar_slot_buttons[0].get_path_to(_inventory_item_buttons[last_index])
	_hotbar_slot_buttons[0].focus_neighbor_top = _hotbar_slot_buttons[0].get_path_to(_inventory_item_buttons[last_index])
	for slot in _hotbar_slot_buttons.size():
		var button := _hotbar_slot_buttons[slot]
		button.focus_neighbor_left = button.get_path_to(_hotbar_slot_buttons[maxi(slot - 1, 0)])
		button.focus_neighbor_right = button.get_path_to(_hotbar_slot_buttons[mini(slot + 1, _hotbar_slot_buttons.size() - 1)])
	_hotbar_slot_buttons[2].focus_neighbor_right = _hotbar_slot_buttons[2].get_path_to(_gear_buttons[0])
	_gear_buttons[0].focus_neighbor_left = _gear_buttons[0].get_path_to(_hotbar_slot_buttons[2])
	_gear_buttons[0].focus_neighbor_right = _gear_buttons[0].get_path_to(_gear_buttons[1])
	_gear_buttons[1].focus_neighbor_left = _gear_buttons[1].get_path_to(_gear_buttons[0])
	_gear_buttons[1].focus_neighbor_bottom = _gear_buttons[1].get_path_to(_gear_buttons[2])
	_gear_buttons[2].focus_neighbor_top = _gear_buttons[2].get_path_to(_gear_buttons[1])


func _assign_selected_to_slot(slot: int) -> void:
	if _hotbar == null:
		return
	var occupied_id := _hotbar.slots[slot] if slot < _hotbar.slots.size() else StringName()
	if _selected_inventory_id == &"" or occupied_id == _selected_inventory_id:
		_hotbar.clear(slot)
		_update_hotbar_slot_buttons()
		return
	if _inventory == null:
		return
	_hotbar.assign(slot, _selected_inventory_id, _inventory)
	_update_hotbar_slot_buttons()


func _update_hotbar_slot_buttons() -> void:
	for slot in _hotbar_slot_buttons.size():
		var button := _hotbar_slot_buttons[slot]
		var item_id := StringName()
		if _hotbar != null and slot < _hotbar.slots.size():
			item_id = _hotbar.slots[slot]
		var display_name := "Empty"
		var quantity := 0
		button.icon = null
		if item_id != &"" and _inventory != null:
			quantity = _inventory.get_quantity(item_id)
			var definition: ItemDefinition = _inventory.get_definition(item_id)
			display_name = definition.display_name if definition != null else String(item_id)
			if definition != null:
				button.icon = definition.icon
		if item_id != &"" and button.icon != null:
			button.text = "%d ×%d" % [slot + 1, quantity]
		elif item_id != &"":
			button.text = "%d %s ×%d" % [slot + 1, display_name.left(5), quantity]
		else:
			button.text = "%d Empty" % (slot + 1)
		button.tooltip_text = "%s · %d in inventory. Select it and press this shortcut again to clear." % [display_name, quantity] if item_id != &"" else "Empty shortcut %d. Select an inventory item, then press to assign." % (slot + 1)
		var selected := _hotbar != null and _hotbar.selected_slot == slot
		button.add_theme_stylebox_override("normal", _highlight_style(Color("#fff0d4"), FOCUS_EDGE if selected else Color("#d59c70"), 2 if selected else 1, 12))
		button.queue_redraw()


func _update_gear_details() -> void:
	var selected := _gear_buttons[_selected_gear]
	var slot := selected.get_rect()
	_gear_selection.position = slot.position
	_gear_selection.size = slot.size
	_gear_details_title.visible = true
	_gear_details_body.visible = true
	_layout_gear_details()
	if _gear_preview != null and _gear_preview.has_method("set_selected_item"):
		_gear_preview.call("set_selected_item", _selected_gear, _show_glide_preview)


func _select_gear(index: int) -> void:
	_selected_gear = clampi(index, 0, 2)
	_show_glide_preview = _selected_gear == 0
	_update_gear_details()


func _on_tab_pressed(page: int) -> void:
	_active_page = page
	_update_content()
	_layout_controls()
	call_deferred("_focus_active_tab")


func _focus_active_tab() -> void:
	if _tab_buttons.size() > 0:
		_tab_buttons[_active_page].grab_focus()


func _on_category_section_selected(section: Variant) -> void:
	if _settings_control != null and _settings_control.has_method("set_section"):
		_settings_control.call("set_section", section)


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _forward_touch_toggle() -> void:
	toggle_touch_requested.emit()


func _forward_inspector_toggle() -> void:
	toggle_inspector_requested.emit()
