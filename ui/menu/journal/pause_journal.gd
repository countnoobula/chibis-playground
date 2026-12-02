extends Control

signal resume_requested
signal quit_to_main_menu_requested
signal toggle_touch_requested
signal toggle_inspector_requested

enum Page { GEAR, MAP, SKILLS, JOURNAL, OPTIONS }

const DESKTOP_SIZE := Vector2(1280.0, 720.0)
const MOBILE_SIZE := Vector2(923.0, 426.0)
const JOURNAL_FONT: Font = preload("res://ui/menu/berry_journal_font.tres")
const SAFE_AREA_SCRIPT := preload("res://ui/layout/safe_area.gd")
const LOOKOUT_TRAVELLER_SCENE := preload("res://features/fairies/lookout_traveller.tscn")
const BUTTON_STYLE := preload("res://ui/menu/journal/journal_button_style.gd")
const SCARF_PREVIEW_SCRIPT := preload("res://ui/menu/journal/journal_scarf_preview.gd")
const SETTINGS_SCRIPT := preload("res://ui/menu/journal/journal_settings.gd")
const CATEGORY_TABS_SCRIPT := preload("res://ui/menu/journal/journal_category_tabs.gd")
const SKILLS_PAGE_SCRIPT := preload("res://ui/menu/journal/colony_skills_page.gd")
const LevelProgressProvider := preload("res://ui/hud/journal_level_progress_provider.gd")

const DESKTOP_ART_PATHS := [
	"res://ui/menu/art/pause_journal/desktop_gear.png",
	"res://ui/menu/art/pause_journal/desktop_map.png",
	"res://ui/menu/art/pause_journal/desktop_gear.png",
	"res://ui/menu/art/pause_journal/desktop_journal.png",
	"res://ui/menu/art/pause_journal/desktop_options.png",
]
const MOBILE_ART_PATHS := [
	"res://ui/menu/art/pause_journal/mobile_gear.png",
	"res://ui/menu/art/pause_journal/mobile_map.png",
	"res://ui/menu/art/pause_journal/mobile_gear.png",
	"res://ui/menu/art/pause_journal/mobile_journal.png",
	"res://ui/menu/art/pause_journal/mobile_options.png",
]
const GEAR_NAMES := ["Scarf", "Snorkel", "Lantern"]
const GEAR_ICONS: Array[Texture2D] = [
	preload("res://ui/menu/art/pause_journal/gear_scarf.png"),
	preload("res://ui/menu/art/pause_journal/gear_snorkel.png"),
	preload("res://ui/menu/art/pause_journal/gear_lantern.png"),
]


const GEAR_TITLES := ["Peach Scarf", "Underwater Snorkel", "Lantern"]
const GEAR_DESCRIPTIONS := [
	"Glide while falling.",
	"Breathe underwater while swimming.",
	"Bring the lantern to Pip.",
]

const INK := Color("#4f1939")

var _mobile := false
var _show_tab_focus := true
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
var _inventory_title_label: Label
var _inventory_hint: Label
var _hotbar_slot_buttons: Array[Button] = []
var _inventory_item_icons: Array[TextureRect] = []
var _inventory_item_counts: Array[Label] = []
var _inventory_item_buttons: Array[Button] = []
var _selected_inventory_id: StringName = &""
var _restore_focus_item_id: StringName = &""
var _inventory: PlayerInventory
var _hotbar: PlayerHotbar


var _map_overlay: Control
var _map_title_label: Label
var _map_route_label: Label
var _map_start_label: Label

var _journal_overlay: Control
var _journal_heading_label: Label
var _journal_area_label: Label
var _pip_field_note_label: Label
var _lookout_traveller_stage: StringName = &"undiscovered"
var _lookout_traveller_guidance := ""
var _lookout_traveller_entry: Panel
var _lookout_traveller_frame: Panel
var _lookout_traveller_details: VBoxContainer
var _lookout_traveller_portrait: TextureRect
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
	_show_tab_focus = not mobile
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

	_inventory_title_label = _new_label(_gear_overlay, "InventoryTitleLabel", 42)
	_inventory_title_label.text = "Inventory"

	_gear_details_title = _new_label(_gear_overlay, "GearDetailsTitle", 27)
	_gear_details_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_gear_details_body = _new_label(_gear_overlay, "GearDetailsBody", 20)
	_gear_details_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	for index in GEAR_NAMES.size():
		var equipment_button := _new_button("EquipmentSlot%d" % index, _gear_overlay, "Preview " + GEAR_TITLES[index])
		equipment_button.text = GEAR_NAMES[index]
		equipment_button.icon = GEAR_ICONS[index]
		equipment_button.expand_icon = true
		equipment_button.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
		equipment_button.pressed.connect(_select_gear.bind(index))
		_gear_buttons.append(equipment_button)

	_inventory_grid = Control.new()
	_inventory_grid.name = "InventoryGrid"
	_inventory_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gear_overlay.add_child(_inventory_grid)
	for slot_index in 24:
		var item_button := _new_button("InventorySlot%02d" % (slot_index + 1), _inventory_grid, "Inventory slot %d" % (slot_index + 1))
		BUTTON_STYLE.apply(item_button, BUTTON_STYLE.Role.SLOT)
		item_button.add_theme_font_size_override("font_size", 11)
		item_button.pressed.connect(_select_inventory_slot.bind(slot_index))
		item_button.focus_entered.connect(_remember_inventory_focus.bind(slot_index), CONNECT_DEFERRED)
		_inventory_item_buttons.append(item_button)

		var icon := TextureRect.new()
		icon.name = "ItemIcon"
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		item_button.add_child(icon)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		icon.offset_left = 5.0
		icon.offset_right = -10.0
		icon.offset_top = 4.0
		icon.offset_bottom = -18.0
		_inventory_item_icons.append(icon)

		var count := _new_label(item_button, "StackCount", 11)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		count.offset_left = -29.0
		count.offset_right = -4.0
		count.offset_top = -18.0
		count.offset_bottom = -2.0
		_inventory_item_counts.append(count)

	_inventory_hint = _new_label(_gear_overlay, "InventoryHint", 17)
	_inventory_hint.text = "Choose an item, then a shortcut."
	_inventory_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	for slot in 3:
		var slot_button := _new_button("GearHotbarSlot%d" % (slot + 1), _gear_overlay, "Hotbar slot %d" % (slot + 1))
		slot_button.pressed.connect(_assign_selected_to_slot.bind(slot))
		_hotbar_slot_buttons.append(slot_button)


func _build_journal_page() -> void:
	_journal_overlay = _new_overlay("JournalContent")
	_journal_heading_label = _new_label(_journal_overlay, "JournalHeadingLabel", 42)
	_journal_heading_label.text = "Field Notes"
	_journal_area_label = _new_label(_journal_overlay, "JournalAreaLabel", 18)
	_journal_area_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_journal_area_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_pip_field_note_label = _new_label(_journal_overlay, "PipFieldNoteLabel", 27)
	_pip_field_note_label.text = "Pip Field Note"
	_build_lookout_traveller_entry()


func _build_lookout_traveller_entry() -> void:
	_lookout_traveller_entry = Panel.new()
	_lookout_traveller_entry.name = "LookoutTravellerEntry"
	_lookout_traveller_entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lookout_traveller_entry.hide()
	_set_accessibility_name(_lookout_traveller_entry, "Creek Lookout visitor journal entry")
	_lookout_traveller_entry.accessibility_description = "A visitor at Creek Lookout needs a place to rest."
	var entry_style := _highlight_style(Color("#fff0db"), Color("#d895a3"), 1, 12)
	_lookout_traveller_entry.add_theme_stylebox_override("panel", entry_style)
	_journal_overlay.add_child(_lookout_traveller_entry)

	_lookout_traveller_frame = Panel.new()
	_lookout_traveller_frame.name = "LookoutTravellerPortraitFrame"
	_lookout_traveller_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lookout_traveller_frame.add_theme_stylebox_override("panel", _highlight_style(Color("#f4dfd8"), Color("#d895a3"), 1, 10))
	_lookout_traveller_entry.add_child(_lookout_traveller_frame)

	_lookout_traveller_portrait = TextureRect.new()
	_lookout_traveller_portrait.name = "LookoutTravellerPortrait"
	_lookout_traveller_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lookout_traveller_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lookout_traveller_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_set_accessibility_name(_lookout_traveller_portrait, "Tired traveller illustration")
	_lookout_traveller_portrait.accessibility_description = "The traveller waiting at Creek Lookout."
	_lookout_traveller_frame.add_child(_lookout_traveller_portrait)
	_lookout_traveller_portrait.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	_lookout_traveller_portrait.visibility_changed.connect(_sync_lookout_traveller_portrait)

	_lookout_traveller_portrait_viewport = SubViewport.new()
	_lookout_traveller_portrait_viewport.name = "LookoutTravellerPortraitViewport"
	_lookout_traveller_portrait_viewport.size = Vector2i(192, 256)
	_lookout_traveller_portrait_viewport.transparent_bg = true
	_lookout_traveller_portrait_viewport.own_world_3d = true
	_lookout_traveller_portrait_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lookout_traveller_portrait.add_child(_lookout_traveller_portrait_viewport)
	_lookout_traveller_portrait.texture = _lookout_traveller_portrait_viewport.get_texture()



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
	key_light.position = Vector3(0.55, 0.9, -1.15)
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

	_lookout_traveller_details = VBoxContainer.new()
	_lookout_traveller_details.name = "LookoutTravellerDetails"
	_lookout_traveller_details.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lookout_traveller_entry.add_child(_lookout_traveller_details)
	_lookout_traveller_details.minimum_size_changed.connect(_fit_traveller_card_height, CONNECT_DEFERRED)

	_lookout_traveller_title = _new_label(_lookout_traveller_details, "LookoutTravellerTitle", 24)
	_lookout_traveller_title.text = "Tired traveller"
	_lookout_traveller_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_set_accessibility_name(_lookout_traveller_title, "Tired traveller")
	_lookout_traveller_body = _new_label(_lookout_traveller_details, "LookoutTravellerBody", 18)
	_lookout_traveller_body.text = "At the Lookout oak, build a Trail Bench with 1 Branch Wood and 2 River Pebbles."
	_lookout_traveller_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_lookout_traveller_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_lookout_traveller_next_action = _new_label(_lookout_traveller_details, "LookoutTravellerNextAction", 18)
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
	var half_height := maxf(0.28, maxf(bounds.size.y * 0.5, bounds.size.x * 2.0 / 3.0))
	var distance := half_height / tan(deg_to_rad(_lookout_traveller_portrait_camera.fov * 0.5)) * 1.16
	_lookout_traveller_portrait_camera.position = target + Vector3(distance * 0.12, distance * 0.04, -distance)
	_lookout_traveller_portrait_camera.look_at(target, Vector3.UP)


func _sync_lookout_traveller_portrait() -> void:
	if _lookout_traveller_portrait_viewport == null:
		return
	if not _lookout_traveller_portrait.is_visible_in_tree():
		_lookout_traveller_portrait_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if not is_instance_valid(_lookout_traveller_portrait_actor):
		_lookout_traveller_portrait_actor = LOOKOUT_TRAVELLER_SCENE.instantiate() as LookoutTravellerView
		_lookout_traveller_portrait_actor.name = "LookoutTravellerPortraitActor"
		_lookout_traveller_portrait_viewport.add_child(_lookout_traveller_portrait_actor)
	_lookout_traveller_portrait_actor.set_stage(_lookout_traveller_stage, null)
	_frame_lookout_traveller_portrait()
	_lookout_traveller_portrait_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _update_lookout_traveller_entry() -> void:
	if _lookout_traveller_entry == null:
		return
	var discovered := _lookout_traveller_stage == &"discovered" or _lookout_traveller_stage == &"resting"
	_lookout_traveller_entry.visible = discovered
	if not discovered:
		return
	_sync_lookout_traveller_portrait()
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
	_skills_page = SKILLS_PAGE_SCRIPT.new() as ColonySkillsPage
	_skills_page.name = "SkillsPage"
	_skills_page.configure(_mobile)
	_design_canvas.add_child(_skills_page)
	_skills_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	for label in ["Gear", "Map", "Skills", "Journal", "Options"]:
		var index := _tab_buttons.size()
		var tab := _new_button(label + "TabButton", _design_canvas, label)
		tab.text = label
		tab.pressed.connect(_on_tab_pressed.bind(index))
		tab.draw.connect(_draw_tab_stitching.bind(tab))
		tab.focus_entered.connect(tab.queue_redraw)
		tab.focus_exited.connect(tab.queue_redraw)
		tab.mouse_entered.connect(tab.queue_redraw)
		tab.mouse_exited.connect(tab.queue_redraw)
		_design_canvas.move_child(tab, _background.get_index())
		_tab_buttons.append(tab)
	_resume_button = _new_button("ResumeButton", _design_canvas, "Resume game")
	_resume_button.text = "Resume"
	BUTTON_STYLE.apply(_resume_button, BUTTON_STYLE.Role.RESUME)
	_resume_button.pressed.connect(_on_resume_pressed)

	var navigation: Array[Button] = _tab_buttons.duplicate()
	navigation.append(_resume_button)
	for index in navigation.size():
		var button := navigation[index]
		var previous := navigation[posmod(index - 1, navigation.size())]
		var next := navigation[(index + 1) % navigation.size()]
		button.focus_neighbor_left = button.get_path_to(previous)
		button.focus_neighbor_right = button.get_path_to(next)
		button.focus_previous = button.get_path_to(previous)
		button.focus_next = button.get_path_to(next)
	var options_tab: Button = _tab_buttons[Page.OPTIONS]
	var quit_button := _settings_control.get_node("QuitToMainMenuButton") as Button
	options_tab.focus_neighbor_bottom = options_tab.get_path_to(quit_button)
	quit_button.focus_neighbor_top = quit_button.get_path_to(options_tab)
	_resume_button.focus_neighbor_top = _resume_button.get_path_to(options_tab)
	_connect_gear_focus_routes()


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
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_set_accessibility_name(button, accessible_name)
	parent.add_child(button)
	return button


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var focus_on := _show_tab_focus
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		focus_on = false
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") \
			or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_focus_prev"):
		focus_on = true
	if focus_on != _show_tab_focus:
		_show_tab_focus = focus_on
		for tab in _tab_buttons:
			tab.queue_redraw()
	if event is InputEventJoypadButton \
			and event.button_index == JOY_BUTTON_A and not event.is_action(&"ui_accept"):
		var confirm := InputEventAction.new()
		confirm.action = &"ui_accept"
		confirm.pressed = event.pressed
		get_viewport().set_input_as_handled()
		get_viewport().push_input(confirm, true)


func _draw_tab_stitching(button: Button) -> void:
	var inset := 7.0
	var radius := 11.0
	var focused := _show_tab_focus and button.has_focus()
	var thread := BUTTON_STYLE.INK if focused or button.is_hovered() else BUTTON_STYLE.THREAD
	var left := Vector2(inset + radius, inset + radius)
	var right := Vector2(button.size.x - inset - radius, left.y)
	var seam := Curve2D.new()
	seam.bake_interval = 2.0
	seam.add_point(Vector2(inset, button.size.y))
	for step in 10:
		seam.add_point(left + Vector2.from_angle(PI + step * PI / 18.0) * radius)
	for step in 10:
		seam.add_point(right + Vector2.from_angle(-PI * 0.5 + step * PI / 18.0) * radius)
	seam.add_point(Vector2(button.size.x - inset, button.size.y))
	var length := seam.get_baked_length()
	var count := maxi(1, roundi(length / 11.0))
	var pitch := length / count
	for index in count:
		var start := pitch * (index + 0.19)
		var end := pitch * (index + 0.80)
		button.draw_line(seam.sample_baked(start), seam.sample_baked(end), thread, 2.0, true)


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

	if _mobile:
		_gear_preview.position = Vector2(516, 66)
		_gear_preview.size = Vector2(270, 195)
		_layout_label(_journal_heading_label, Rect2(137, 73, 310, 49), 29)
		_layout_label(_journal_area_label, Rect2(137, 126, 310, 29), 16)
		_layout_label(_pip_field_note_label, Rect2(505, 297, 326, 34), 19)
		_map_title_label.text = "Woodland Field Guide · Lantern Cottage"
		_layout_label(_map_title_label, Rect2(202, 345, 527, 42), 19)
	else:
		_gear_preview.position = Vector2(665, 116)
		_gear_preview.size = Vector2(402, 325)
		_layout_label(_journal_heading_label, Rect2(224, 127, 369, 77), 42)
		_layout_label(_journal_area_label, Rect2(192, 258, 425, 46), 20)
		_layout_label(_pip_field_note_label, Rect2(654, 479, 431, 48), 27)
		_map_title_label.text = "Woodland Field Guide"
		_layout_label(_map_title_label, Rect2(214, 130, 391, 70), 34)

	_layout_lookout_traveller_entry()
	_map_route_label.visible = not _mobile
	_map_start_label.visible = not _mobile
	var equipment_size := Vector2(105, 45) if _mobile else Vector2(124, 53)
	var equipment_origin := Vector2(489, 264) if _mobile else Vector2(671, 447)
	for index in _gear_buttons.size():
		var button := _gear_buttons[index]
		button.add_theme_font_size_override("font_size", 13 if _mobile else 15)
		button.add_theme_constant_override("icon_max_width", 30 if _mobile else 36)
		button.add_theme_constant_override("h_separation", 4)
		button.position = equipment_origin + Vector2(index * (equipment_size.x + 7.0), 0)
		button.size = equipment_size

	_layout_label(_inventory_title_label, Rect2(138, 73, 313, 38) if _mobile else Rect2(224, 130, 369, 65), 27 if _mobile else 42)
	_inventory_grid.position = Vector2(142, 115) if _mobile else Vector2(180, 226)
	_inventory_grid.size = Vector2(310, 199) if _mobile else Vector2(420, 250)
	var cell := _inventory_grid.size / Vector2(6.0, 4.0)
	for slot_index in _inventory_item_buttons.size():
		_inventory_item_buttons[slot_index].position = Vector2(slot_index % 6, slot_index / 6) * cell
		_inventory_item_buttons[slot_index].size = cell - Vector2(3, 3)
	_layout_label(_inventory_hint, Rect2(142, 317, 310, 28) if _mobile else Rect2(180, 477, 420, 29), 13 if _mobile else 16)
	for slot in _hotbar_slot_buttons.size():
		var button := _hotbar_slot_buttons[slot]
		button.add_theme_font_size_override("font_size", 13 if _mobile else 17)
		button.add_theme_constant_override("icon_max_width", 23 if _mobile else 30)
		button.expand_icon = true
		button.position = Vector2(142 + slot * 104, 349) if _mobile else Vector2(180 + slot * 140, 510)
		button.size = Vector2(100, 43) if _mobile else Vector2(130, 49)

	var tab_start := Vector2(137, 5) if _mobile else Vector2(272, 43)
	var tab_size := Vector2(132, 53) if _mobile else Vector2(148, 67)
	for index in _tab_buttons.size():
		var tab := _tab_buttons[index]
		tab.add_theme_font_size_override("font_size", 25 if _mobile else 29)
		tab.position = tab_start + Vector2((tab_size.x + (7 if _mobile else 6)) * index, 0)
		tab.size = tab_size
		tab.queue_redraw()
	_resume_button.add_theme_font_size_override("font_size", 23 if _mobile else 28)
	_resume_button.position = Vector2(739, 345) if _mobile else Vector2(950, 610)
	_resume_button.size = Vector2(174, 65) if _mobile else Vector2(292, 83)
	_settings_control.position = Vector2(0, 64) if _mobile else Vector2(168, 145)
	_settings_control.size = Vector2(923, 300) if _mobile else Vector2(945, 474)
	_update_hotbar_slot_buttons()
	_update_gear_details()


func _layout_label(label: Label, bounds: Rect2, font_size: int) -> void:
	label.add_theme_font_size_override("font_size", font_size)
	label.position = bounds.position
	label.size = bounds.size


func _layout_lookout_traveller_entry() -> void:
	if _lookout_traveller_entry == null:
		return
	_lookout_traveller_title.add_theme_font_size_override("font_size", 17 if _mobile else 24)
	_lookout_traveller_body.add_theme_font_size_override("font_size", 14 if _mobile else 18)
	_lookout_traveller_next_action.add_theme_font_size_override("font_size", 14 if _mobile else 18)
	_lookout_traveller_entry.position = Vector2(135, 165) if _mobile else Vector2(185, 324)
	_lookout_traveller_entry.size = Vector2(315, 177) if _mobile else Vector2(432, 194)
	_lookout_traveller_frame.size = Vector2(76, 132) if _mobile else Vector2(116, 174)
	_lookout_traveller_details.add_theme_constant_override("separation", 3 if _mobile else 6)
	var text_left := _lookout_traveller_frame.size.x + 20.0
	_lookout_traveller_details.position = Vector2(text_left, 10)
	_lookout_traveller_details.size = Vector2(_lookout_traveller_entry.size.x - text_left - 10.0, 0)
	_fit_traveller_card_height()


func _fit_traveller_card_height() -> void:
	var text_height := _lookout_traveller_details.get_combined_minimum_size().y + 20.0
	var height := clampf(text_height, 177.0, 227.0) if _mobile else clampf(text_height, 194.0, 254.0)
	_lookout_traveller_entry.size.y = height
	_lookout_traveller_frame.position = Vector2(10, (height - _lookout_traveller_frame.size.y) * 0.5)


func _layout_gear_details() -> void:
	var center_x := _gear_preview.get_rect().get_center().x
	var title_width := 223.0 if _mobile else 360.0
	var body_width := 180.0 if _mobile else 360.0
	var top := 314.0 if _mobile else 508.0
	_layout_label(_gear_details_title, Rect2(center_x - title_width * 0.5, top, title_width, 28), 19 if _mobile else 27)
	_layout_label(_gear_details_body, Rect2(center_x - body_width * 0.5, top + (29 if _mobile else 38), body_width, 35), 14 if _mobile else 19)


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
	_background.texture = load(art_paths[_active_page]) as Texture2D
	_update_page_visibility()
	if _active_page == Page.JOURNAL:
		_update_journal_content()
	elif _active_page == Page.SKILLS and _skills_page != null:
		_skills_page.apply_snapshot(_colony_skills_snapshot)
	_update_gear_details()


func _update_page_visibility() -> void:
	_gear_overlay.visible = _active_page == Page.GEAR
	_map_overlay.visible = _active_page == Page.MAP
	_journal_overlay.visible = _active_page == Page.JOURNAL
	_skills_page.visible = _active_page == Page.SKILLS
	for index in _tab_buttons.size():
		var selected := index == _active_page
		BUTTON_STYLE.apply(_tab_buttons[index], BUTTON_STYLE.Role.TAB, selected)
		_tab_buttons[index].accessibility_description = "Current page" if selected else ""
	_settings_control.visible = _active_page == Page.OPTIONS
	_settings_control.mouse_filter = Control.MOUSE_FILTER_STOP if _active_page == Page.OPTIONS else Control.MOUSE_FILTER_IGNORE
	_category_tabs.visible = _mobile and _active_page == Page.OPTIONS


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
		_inventory_item_icons[slot_index].texture = null
		_inventory_item_counts[slot_index].text = ""
		button.text = ""
		button.tooltip_text = "Empty inventory slot %d" % (slot_index + 1)
		button.set_meta("item_id", &"")
		button.set_meta("stack_index", -1)
		button.disabled = true
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_set_accessibility_name(button, "Empty inventory slot %d" % (slot_index + 1))
		BUTTON_STYLE.apply(button, BUTTON_STYLE.Role.SLOT)
	if stacks.is_empty():
		_inventory_hint.text = "No supplies yet. Pick up items as you explore."
		_connect_gear_focus_routes()
		_update_hotbar_slot_buttons()
		return
	_inventory_hint.text = "Choose an item, then a shortcut."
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
		var icon := definition.icon if definition != null else null
		_inventory_item_icons[index].texture = icon
		_inventory_item_counts[index].text = "×%d" % quantity
		button.text = title.left(6) if icon == null else ""
		button.tooltip_text = "%s · %d in this stack" % [title, quantity]
		_set_accessibility_name(button, "%s, stack %d, quantity %d" % [title, int(stack.get("stack_index", 0)) + 1, quantity])
		button.set_meta("item_id", item_id)
		button.set_meta("stack_index", int(stack.get("stack_index", 0)))
		button.set_meta("quantity", quantity)
		BUTTON_STYLE.apply(button, BUTTON_STYLE.Role.SLOT, item_id == _selected_inventory_id)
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
	_inventory_hint.text = "%s ×%d. Choose a shortcut." % [item_name, quantity]
	for button in _inventory_item_buttons:
		BUTTON_STYLE.apply(button, BUTTON_STYLE.Role.SLOT, button.get_meta("item_id", &"") == item_id)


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
	var gear_tab := _tab_buttons[Page.GEAR]
	var occupied_slots: Array[int] = []
	for index in _inventory_item_buttons.size():
		if not _inventory_item_buttons[index].disabled:
			occupied_slots.append(index)
	if occupied_slots.is_empty():
		gear_tab.focus_neighbor_bottom = gear_tab.get_path_to(_gear_buttons[0])
		_hotbar_slot_buttons[0].focus_neighbor_top = _hotbar_slot_buttons[0].get_path_to(gear_tab)
	else:
		var first := _inventory_item_buttons[occupied_slots[0]]
		var last := _inventory_item_buttons[occupied_slots.back()]
		var bottom_row := occupied_slots[-1] / 6
		for index in occupied_slots:
			var button := _inventory_item_buttons[index]
			if index / 6 == bottom_row:
				button.focus_neighbor_bottom = button.get_path_to(_hotbar_slot_buttons[0])
		gear_tab.focus_neighbor_bottom = gear_tab.get_path_to(first)
		first.focus_neighbor_top = first.get_path_to(gear_tab)
		_hotbar_slot_buttons[0].focus_neighbor_top = _hotbar_slot_buttons[0].get_path_to(last)

	var actions := _hotbar_slot_buttons + _gear_buttons
	actions.append(_resume_button)
	for index in actions.size() - 1:
		var button := actions[index]
		button.focus_neighbor_left = button.get_path_to(actions[maxi(0, index - 1)])
		button.focus_neighbor_right = button.get_path_to(actions[index + 1])
	for button in _gear_buttons:
		button.focus_neighbor_top = button.get_path_to(gear_tab)
		button.focus_neighbor_bottom = button.get_path_to(_resume_button)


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
		BUTTON_STYLE.apply(button, BUTTON_STYLE.Role.ACTION, selected)


func _update_gear_details() -> void:
	for index in _gear_buttons.size():
		var selected := index == _selected_gear
		BUTTON_STYLE.apply(_gear_buttons[index], BUTTON_STYLE.Role.ACTION, selected)
		_gear_buttons[index].accessibility_description = "Selected preview" if selected else ""
	_gear_details_title.text = GEAR_TITLES[_selected_gear]
	_gear_details_body.text = GEAR_DESCRIPTIONS[_selected_gear]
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
