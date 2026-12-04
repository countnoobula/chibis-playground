extends SceneTree

const LANDSCAPE_SIZES := {
	"reference": Vector2i(1280, 720),
	"fold5-cover": Vector2i(2316, 904),
	"fold5-inner": Vector2i(2176, 1812),
	"tab-s11-ultra": Vector2i(2960, 1848),
}
const HOTBAR_KEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
const SAFE_AREA := preload("res://ui/layout/safe_area.gd")
const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const SettingsStore := preload("res://settings/game_settings.gd")

## Run on desktop for mouse input and with --mobile-menu for touch input.
## Add --responsive-layouts to resize through the Android test sizes. In a
## graphical run, CHIBI_LAYOUT_CAPTURE_DIR saves the same views as PNGs.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var touch_input := args.has("--mobile-menu")
	var review_layouts := args.has("--responsive-layouts")
	if review_layouts and not _check(touch_input, "Run --responsive-layouts with --mobile-menu."):
		return
	if DisplayServer.get_name() == "headless" or review_layouts:
		root.size = LANDSCAPE_SIZES["reference"]
	ProjectSettings.set_setting("chibi/lan/port", 31000 + OS.get_process_id() % 20000)
	ProjectSettings.set_setting("chibi/colony/save_path_override",
		"user://menu-flow-%d.json" % OS.get_process_id())
	var settings := root.get_node("GameSettings") as SettingsStore
	settings.settings_path_override = "user://menu-options-%d-%d.cfg" % [
		OS.get_process_id(), Time.get_ticks_usec()]
	var entry: String = ProjectSettings.get_setting("application/run/main_scene")
	if change_scene_to_file(entry) != OK:
		_fail("The configured startup scene could not be loaded.")
		return
	await scene_changed
	if not await _wait_for_scene(TITLE_SCENE_PATH, 600):
		_fail("The configured startup did not reach the interactive Title.")
		return
	await process_frame
	var main_menu := current_scene
	var controls := main_menu.get_node_or_null("ArtworkCanvas/TitleControls")
	var play := controls.get_node_or_null("PlayButton") as BaseButton if controls != null else null
	if not _check(play != null and play.has_focus(), "Play should have focus on the title screen."):
		return
	if not await _verify_title_options(main_menu, touch_input):
		return

	if review_layouts and not await _review_title_layouts(main_menu, play):
		return
	var play_position := _center(play)
	_click(play_position, touch_input)
	_click(play_position, touch_input)
	await create_timer(0.5).timeout
	var atlas := main_menu.get_node_or_null("AtlasPreview") as Control
	if not _check(atlas != null and atlas.is_visible_in_tree(), "Play should open the working atlas, including after a double activation."):
		return
	var map_viewport := atlas.get_node_or_null("DesignCanvas/MapViewport") as Control
	var world_map := atlas.get_node_or_null("DesignCanvas/MapViewport/WorldMap") as Control
	var postcard := atlas.get_node_or_null("DesignCanvas/Postcard") as Control
	var launch_button := postcard.get_node_or_null("LaunchButton") as BaseButton if postcard != null else null
	if not _check(map_viewport != null and world_map != null and launch_button != null, "The atlas map and postcard Play control should be present."):
		return

	var first_steps_pin := world_map.get_node_or_null("FirstStepsPin") as BaseButton
	var intro_pin := world_map.get_node_or_null("IntroPin") as BaseButton
	var lake_pin := world_map.get_node_or_null("LakePin") as BaseButton
	var rooftop_pin := world_map.get_node_or_null("RooftopGymPin") as BaseButton
	if not _check(first_steps_pin != null and intro_pin != null and lake_pin != null and rooftop_pin != null, "All four destination pins should be present."):
		return
	if not _check(StringName(atlas.get("selected_destination_id")) == &"first_steps", "First Steps Valley should be selected when the atlas opens."):
		return
	if not _check(StringName(postcard.get("current_destination")) == &"first_steps" and not launch_button.disabled, "First Steps should open with a playable postcard."):
		return
	if not _check_first_steps_ribbon(map_viewport, "On first Atlas open"):
		return
	if review_layouts and not await _capture_layout("tab-s11-ultra", "atlas-first-open"):
		return
	if not await _verify_atlas_zoom_input(main_menu, atlas, map_viewport, world_map, postcard, touch_input):
		return
	atlas = main_menu.get_node_or_null("AtlasPreview") as Control
	map_viewport = atlas.get_node_or_null("DesignCanvas/MapViewport") as Control if atlas != null else null
	world_map = atlas.get_node_or_null("DesignCanvas/MapViewport/WorldMap") as Control if atlas != null else null
	postcard = atlas.get_node_or_null("DesignCanvas/Postcard") as Control if atlas != null else null
	launch_button = postcard.get_node_or_null("LaunchButton") as BaseButton if postcard != null else null
	first_steps_pin = world_map.get_node_or_null("FirstStepsPin") as BaseButton if world_map != null else null
	intro_pin = world_map.get_node_or_null("IntroPin") as BaseButton if world_map != null else null
	lake_pin = world_map.get_node_or_null("LakePin") as BaseButton if world_map != null else null
	rooftop_pin = world_map.get_node_or_null("RooftopGymPin") as BaseButton if world_map != null else null
	if not _check(atlas != null and map_viewport != null and world_map != null and postcard != null
			and launch_button != null and first_steps_pin != null and intro_pin != null
			and lake_pin != null and rooftop_pin != null,
		"The reopened Atlas should restore its map and destination controls."):
		return
	if review_layouts and not await _review_atlas_layouts(atlas, map_viewport, postcard, launch_button):
		return

	# Confirming a pin selects it. Only its postcard launches the level.
	_gamepad_axis(JOY_AXIS_LEFT_X, 1.0)
	await process_frame
	var initial_pin_focus := root.gui_get_focus_owner()
	if not _check(initial_pin_focus == first_steps_pin, "Controller stick right should focus the selected First Steps pin (focus: %s)." % (str(initial_pin_focus.get_path()) if initial_pin_focus != null else "<none>")):
		return
	_gamepad_button(JOY_BUTTON_A)
	await process_frame
	if not _check(current_scene == main_menu and atlas.is_visible_in_tree(), "Confirming a pin should select it without launching a level."):
		return

	_action(&"ui_right", true)
	_action(&"ui_right", false)
	await process_frame
	if not _check(root.gui_get_focus_owner() == launch_button, "First Steps should offer postcard Play from its focused pin."):
		return
	if not await _check_focus_berry_interactions(atlas, postcard, launch_button, true):
		return

	# A drag that begins on a different pin must pan without selecting that pin.
	var pin_drag_scroll := float(atlas.get("map_scroll_x"))
	if not _check(is_equal_approx(pin_drag_scroll, float(atlas.get("map_scroll_max_x"))), "The pin-drag regression should begin at the eastern map bound."):
		return
	var rooftop_pin_center := _pin_center(atlas, &"rooftop_gym")
	await _drag_pointer(rooftop_pin_center, Vector2(60.0, 0.0), touch_input)
	if not _check(float(atlas.get("map_scroll_x")) < pin_drag_scroll, "Dragging from a pin should pan the map."):
		return
	if not _check(StringName(atlas.get("selected_destination_id")) == &"first_steps" and StringName(postcard.get("current_destination")) == &"first_steps", "Dragging from Rooftop Gym should not select it or change the postcard."):
		return
	if not _check(current_scene == main_menu, "Dragging from a pin must not launch a destination."):
		return

	# Drag across the clipped map in each direction. The map must stop at both
	# authored ends even when the drag requests more travel than the available span.
	var map_scroll_min := float(atlas.get("map_scroll_min_x"))
	var map_scroll_max := float(atlas.get("map_scroll_max_x"))
	var expected_map_scroll_max := maxf(0.0, world_map.size.x - map_viewport.size.x / world_map.scale.x)
	if not _check(is_zero_approx(map_scroll_min) and is_equal_approx(map_scroll_max, expected_map_scroll_max),
		"The map should expose the scroll range derived from its current responsive viewport."):
		return
	var current_scroll := float(atlas.get("map_scroll_x"))
	if not _check(current_scroll >= map_scroll_min and current_scroll <= map_scroll_max, "Pointer movement should keep map_scroll_x inside the authored range."):
		return
	await _drag_map(map_viewport, 1.0, touch_input)
	if not _check(is_equal_approx(float(atlas.get("map_scroll_x")), map_scroll_min), "Dragging past the western edge should clamp map_scroll_x to zero."):
		return
	await _drag_map(map_viewport, -1.0, touch_input)
	if not _check(is_equal_approx(float(atlas.get("map_scroll_x")), map_scroll_max), "Dragging past the eastern edge should clamp map_scroll_x to 600."):
		return

	# Select each destination through its real pin hit area. Pending destinations
	# update the fixed postcard but never switch the scene.
	var intro_selected := await _select_pin(atlas, map_viewport, postcard, launch_button, &"intro", intro_pin, main_menu, touch_input)
	if not intro_selected:
		return
	if not _check_pin_title(intro_pin, "Change can be scary..."):
		return
	if not _check_postcard_copy(postcard, "Change can be scary...", "...but it doesn't always have to be."):
		return
	if not await _check_focus_berry_interactions(atlas, postcard, launch_button, false):
		return
	var lake_selected := await _select_pin(atlas, map_viewport, postcard, launch_button, &"lake", lake_pin, main_menu, touch_input)
	if not lake_selected:
		return
	if not _check_pin_title(lake_pin, "We fear what we cannot see..."):
		return
	if not _check_postcard_copy(postcard, "We fear what we cannot see...", "...but beneath the surface lies a world of wonder."):
		return
	var lake_tip_screen: Vector2 = atlas.call("get_pin_tip_screen", &"lake")
	var lake_tip_local := map_viewport.get_global_transform_with_canvas().affine_inverse() * lake_tip_screen
	if not _check(float(atlas.get("map_scroll_x")) == map_scroll_min and lake_tip_local.distance_to(Vector2(145.0, 496.0)) < 0.1, "LakePin should reveal at its west-lake anchor (145, 496)."):
		return
	var first_steps_selected := await _select_pin(atlas, map_viewport, postcard, launch_button, &"first_steps", first_steps_pin, main_menu, touch_input)
	if not first_steps_selected:
		return
	var rooftop_selected := await _select_pin(atlas, map_viewport, postcard, launch_button, &"rooftop_gym", rooftop_pin, main_menu, touch_input)
	if not rooftop_selected:
		return
	if not _check(not launch_button.disabled and not str(postcard.get("availability_label")).is_empty(), "Rooftop Gym should be the available destination."):
		return

	# Launch the valley through its postcard and exercise a fresh title entry.
	if not await _select_pin(atlas, map_viewport, postcard, launch_button, &"first_steps", first_steps_pin, main_menu, touch_input):
		return
	if not await _check_atlas_launch_failure_recovery(main_menu, atlas, postcard, launch_button):
		return
	var launch_scene_changes := [0]
	var on_launch_scene_changed := func() -> void:
		launch_scene_changes[0] += 1
	scene_changed.connect(on_launch_scene_changed)
	var postcard_start_x := postcard.position.x
	var postcard_max_x := postcard_start_x
	var cloud_cover_seen := false
	_click(_center(launch_button), touch_input)
	_click(_center(launch_button), touch_input)
	for _frame in range(240):
		await process_frame
		if is_instance_valid(postcard):
			postcard_max_x = maxf(postcard_max_x, postcard.position.x)
		cloud_cover_seen = cloud_cover_seen or root.get_node_or_null("AtlasCloudTransition") != null
		if current_scene != null and current_scene != main_menu \
				and current_scene.scene_file_path == "res://levels/first_steps/first_steps_valley.tscn":
			break
	if not await _wait_for_scene("res://levels/first_steps/first_steps_valley.tscn", 1):
		scene_changed.disconnect(on_launch_scene_changed)
		_fail("First Steps Play should launch the creek bend.")
		return
	for _frame in range(180):
		if root.get_node_or_null("AtlasCloudTransition") == null \
				and root.get_node_or_null("TransitionRevealOwner") == null:
			break
		await process_frame
	scene_changed.disconnect(on_launch_scene_changed)
	if not _check(launch_scene_changes[0] == 1, "Two postcard activations during one launch should change scenes only once."):
		return
	if not _check(postcard_max_x > postcard_start_x + 80.0, "Launching should slide the postcard out of the atlas before the scene changes."):
		return
	if not _check(cloud_cover_seen, "A successful atlas launch should add its cloud cover to the root during the transition."):
		return
	if not _check(root.get_node_or_null("AtlasCloudTransition") == null and root.get_node_or_null("TransitionRevealOwner") == null,
		"The cloud cover and reveal owner should be freed after the transition completes."):
		return
	if not _check(not is_instance_valid(main_menu) or not main_menu.is_inside_tree(),
		"A successful launch should free the old title and atlas scene tree."):
		return
	var valley_runner := current_scene.get_node_or_null("ChibiRunner") as ParkourController
	var trailhead := current_scene.get_node_or_null("SafeSpawn") as Marker3D
	if not _check(valley_runner != null and trailhead != null, "The valley should load its runner and trailhead."):
		return
	for frame in 45:
		await physics_frame
	if not _check(valley_runner.is_on_floor() and valley_runner.global_position.distance_to(trailhead.global_position) < 1.0, "Chibi should settle onto the terrain at the trailhead."):
		return
	valley_runner.global_position.y = -40.0
	for frame in 30:
		await physics_frame
	if not _check(valley_runner.is_on_floor() and valley_runner.global_position.distance_to(trailhead.global_position) < 1.0, "Falling out of the valley should return Chibi to safe ground."):
		return
	if not await _verify_gameplay_wheel_zoom(valley_runner, touch_input, "First Steps Valley"):
		return
	if not await _verify_expressions_access(valley_runner, touch_input, "First Steps Valley"):
		return
	if not await _verify_gameplay_menu_shortcuts(valley_runner.touch_hud, touch_input, "First Steps Valley"):
		return
	if review_layouts and not await _review_gameplay_layouts(valley_runner.touch_hud, "First Steps Valley"):
		return
	if change_scene_to_file(TITLE_SCENE_PATH) != OK:
		_fail("Could not reenter the title after the valley route.")
		return
	await scene_changed
	main_menu = current_scene
	play = main_menu.get_node("ArtworkCanvas/TitleControls/PlayButton")
	_click(_center(play), touch_input)
	await create_timer(0.5).timeout
	# Return to the title with controller Cancel, then reopen with keyboard confirm.
	_gamepad_button(JOY_BUTTON_B)
	await create_timer(0.5).timeout
	if not _check(main_menu.get_node_or_null("AtlasPreview") == null and play.is_visible_in_tree() and play.has_focus(), "Atlas Back should return to focused title Play."):
		return
	_action(&"ui_accept", true)
	_action(&"ui_accept", false)
	await create_timer(0.5).timeout
	atlas = main_menu.get_node_or_null("AtlasPreview") as Control
	if not _check(atlas != null and atlas.is_visible_in_tree(), "Keyboard confirm should reopen the atlas from title Play."):
		return
	map_viewport = atlas.get_node_or_null("DesignCanvas/MapViewport") as Control
	world_map = atlas.get_node_or_null("DesignCanvas/MapViewport/WorldMap") as Control
	postcard = atlas.get_node_or_null("DesignCanvas/Postcard") as Control
	launch_button = postcard.get_node_or_null("LaunchButton") as BaseButton if postcard != null else null
	first_steps_pin = world_map.get_node_or_null("FirstStepsPin") as BaseButton if world_map != null else null
	intro_pin = world_map.get_node_or_null("IntroPin") as BaseButton if world_map != null else null
	lake_pin = world_map.get_node_or_null("LakePin") as BaseButton if world_map != null else null
	rooftop_pin = world_map.get_node_or_null("RooftopGymPin") as BaseButton if world_map != null else null
	if not _check(map_viewport != null and launch_button != null and first_steps_pin != null and intro_pin != null and lake_pin != null and rooftop_pin != null, "The reopened atlas should restore its map and destination controls."):
		return

	# Use only controller navigation to select Rooftop Gym, then move focus to
	# postcard Play and confirm. Pin selection itself remains non-launching.
	_gamepad_axis(JOY_AXIS_LEFT_X, 1.0)
	await process_frame
	var first_steps_focus := root.gui_get_focus_owner()
	if not _check(first_steps_focus == first_steps_pin, "Controller stick right should focus First Steps Valley from Back (focus: %s)." % (str(first_steps_focus.get_path()) if first_steps_focus != null else "<none>")):
		return
	_gamepad_axis(JOY_AXIS_LEFT_X, -1.0)
	await process_frame
	var intro_focus := root.gui_get_focus_owner()
	if not _check(intro_focus == intro_pin, "Controller stick left should navigate from First Steps Valley to Intro (focus: %s)." % (str(intro_focus.get_path()) if intro_focus != null else "<none>")):
		return
	_gamepad_axis(JOY_AXIS_LEFT_Y, -1.0)
	await process_frame
	var rooftop_focus := root.gui_get_focus_owner()
	if not _check(rooftop_focus == rooftop_pin and StringName(atlas.get("selected_destination_id")) == &"rooftop_gym" and not launch_button.disabled, "Controller stick up should select Rooftop Gym and enable its postcard Play (focus: %s)." % (str(rooftop_focus.get_path()) if rooftop_focus != null else "<none>")):
		return
	if not _check(current_scene == main_menu, "Controller pin selection must not launch Rooftop Gym."):
		return
	_gamepad_axis(JOY_AXIS_LEFT_X, 1.0)
	await process_frame
	if not _check(root.gui_get_focus_owner() == launch_button, "Rooftop Gym focus navigation should reach postcard Play."):
		return
	_gamepad_button(JOY_BUTTON_A)
	var rooftop_opened := await _wait_for_scene("res://levels/rooftop_gym/rooftop_parkour_gym.tscn", 240)
	if not rooftop_opened:
		_fail("Postcard Play should launch Rooftop Gym.")
		return

	for _frame in range(180):
		if root.get_node_or_null("AtlasCloudTransition") == null and root.get_node_or_null("TransitionRevealOwner") == null:
			break
		await process_frame

	var runner := current_scene.get_node_or_null("ChibiRunner") as ParkourController
	if not _check(runner != null and runner.touch_hud != null, "Rooftop Gym should provide the playable runner and HUD."):
		return
	if not await _verify_gameplay_wheel_zoom(runner, touch_input, "Rooftop Gym"):
		return
	if not await _verify_expressions_access(runner, touch_input, "Rooftop Gym"):
		return
	if not await _verify_gameplay_menu_shortcuts(runner.touch_hud, touch_input, "Rooftop Gym"):
		return
	if not await _verify_inventory_flow(runner, touch_input):
		return
	if review_layouts and not await _review_gameplay_layouts(runner.touch_hud, "Rooftop Gym"):
		return
	_action(&"ui_cancel", true)
	await process_frame
	_action(&"ui_cancel", false)
	var resume := runner.touch_hud.find_child("ResumeButton", true, false) as BaseButton
	if not _check(paused and resume != null, "Pause should open the journal with a Resume button."):
		return
	_click(_center(resume), touch_input)
	await process_frame
	if not _check(not paused and not runner.touch_hud.menu_open, "Resume should return input to Rooftop Gym."):
		return

	_action(&"ui_cancel", true)
	await process_frame
	_action(&"ui_cancel", false)
	if not await _verify_pause_pages(runner.touch_hud, touch_input):
		return
	var options_tab := runner.touch_hud.find_child("OptionsTabButton", true, false) as BaseButton
	if not _check(options_tab != null and options_tab.is_visible_in_tree(), "The paused journal should show Options."):
		return
	_click(_center(options_tab), touch_input)
	await process_frame
	var quit_button := runner.touch_hud.find_child("QuitToMainMenuButton", true, false) as Button
	if not _check(quit_button != null and quit_button.is_visible_in_tree() and quit_button.text == "Quit to Main Menu", "Options should show Quit to Main Menu."):
		return
	if touch_input:
		_click(_center(quit_button), true)
	else:
		options_tab.grab_focus()
		_action(&"ui_down", true)
		_action(&"ui_down", false)
		_gamepad_button(JOY_BUTTON_DPAD_RIGHT)
		for step in 3:
			_action(&"ui_focus_next", true)
			_action(&"ui_focus_next", false)
		await process_frame
		if not _check(quit_button.has_focus(), "Options navigation should reach Quit to Main Menu from the active page."):
			return
		_gamepad_button(JOY_BUTTON_A)

	if not await _wait_for_scene(TITLE_SCENE_PATH, 240):
		_fail("Quit to Main Menu should return to the title.")
		return
	play = current_scene.get_node_or_null("ArtworkCanvas/TitleControls/PlayButton") as BaseButton
	if not _check(not paused and play != null and play.has_focus(), "The title should be unpaused with Play focused."):
		return
	if not await _verify_reopened_settings(current_scene, settings, touch_input):
		return
	play.grab_focus()
	_click(_center(play), touch_input)
	await create_timer(0.5).timeout
	launch_button = current_scene.get_node_or_null("AtlasPreview/DesignCanvas/Postcard/LaunchButton") as BaseButton
	if not _check(launch_button != null and launch_button.is_visible_in_tree(), "Play should reopen the Atlas after quitting a level."):
		return
	if review_layouts:
		if not await _resize_for_review(LANDSCAPE_SIZES["fold5-inner"]):
			return
		if not _check_controls_fit([launch_button], "Fold5 inner Atlas replay"):
			return
	_click(_center(launch_button), touch_input)
	if not await _wait_for_scene("res://levels/first_steps/first_steps_valley.tscn", 240):
		_fail("A level should be playable after quitting to the title.")
		return

	await create_timer(0.5).timeout
	unload_current_scene()
	# Let the audio mixer release level playback on its own clock.
	var settle_until := Time.get_ticks_msec() + 350
	while Time.get_ticks_msec() < settle_until:
		await process_frame
	print("PASS: Title, four atlas pins, Intro/Lake pending, First Steps and Rooftop launches, pause/resume, Gear and hotbar, quit to title and replay")
	quit(0)


func _verify_title_options(menu: Node, touch_input: bool) -> bool:
	var opener := menu.get_node("ArtworkCanvas/TitleControls/OptionsButton") as BaseButton
	_click(_center(opener), touch_input)
	await process_frame
	await process_frame
	var options := menu.get_node_or_null("Options") as Control
	if not _check(options != null, "Title Options should open."):
		return false
	var book_art := options.get_node("Book/Background") as TextureRect
	if not _check(book_art.texture == OptionsContent.book_art(touch_input), "Title Options should use the shared book for its layout."):
		return false
	var audio := options.find_child("AudioSectionButton", true, false) as Button
	var camera := options.find_child("CameraSectionButton", true, false) as Button
	var graphics := options.find_child("GraphicsSectionButton", true, false) as Button
	if not _check(audio.has_focus() and audio.accessibility_description == "Current section"
			and camera.is_visible_in_tree() and graphics.is_visible_in_tree(),
			"Title Options should open on Audio and show Camera and Graphics in its index."):
		return false
	_gamepad_button(JOY_BUTTON_DPAD_RIGHT)
	var master := options.find_child("MasterVolumeSlider", true, false) as HSlider
	if not _check(master.has_focus(), "Right from the Audio index should focus Master Volume."):
		return false
	var master_bus := AudioServer.get_bus_index(&"Master")
	var starts_muted := OS.has_feature("editor") or OS.is_debug_build()
	var starting_volume := 0.0 if starts_muted else 1.0
	if not _check(is_equal_approx(master.value, starting_volume)
			and AudioServer.is_bus_mute(master_bus) == starts_muted,
			"Fresh Options should show and apply the startup volume for the current build."):
		return false
	master.value = 0.45
	_key_event(KEY_LEFT, true)
	_key_event(KEY_LEFT, false)
	if not _check(is_equal_approx(master.value, 0.44)
			and not AudioServer.is_bus_mute(master_bus)
			and is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(master_bus)), 0.44),
			"Left should adjust the focused slider, and raising it should make audio audible."):
		return false
	var profile := "title-" + _input_layout(touch_input)
	if not await _capture_layout(profile, "audio"):
		return false

	_click(_center(camera), touch_input)
	await process_frame
	var sensitivity := options.find_child("SensitivitySlider", true, false) as HSlider
	var invert := options.find_child("InvertYToggle", true, false) as Button
	sensitivity.value = 1.25
	_click(_center(invert), touch_input)
	var guide_button := options.find_child("ViewControlsButton", true, false) as Button
	if not await _capture_layout(profile, "camera"):
		return false
	_click(_center(guide_button), touch_input)
	await process_frame
	await process_frame
	var guide := options.find_child("ControlsGuide", true, false) as Control
	var close := guide.find_child("CloseControlsGuideButton", true, false) as Button
	if not _check(close.has_focus(), "Title View Controls should focus its Back action."):
		return false
	if not await _capture_layout(profile, "view-controls"):
		return false
	_action(&"ui_cancel", true)
	_action(&"ui_cancel", false)
	await process_frame
	if not _check(guide_button.has_focus() and not guide.visible and options.visible,
			"Back should only dismiss View Controls and return focus to its opener."):
		return false

	_click(_center(graphics), touch_input)
	await process_frame
	var medium := options.find_child("QualityMediumButton", true, false) as Button
	_click(_center(medium), touch_input)
	if not await _capture_layout(profile, "graphics"):
		return false
	var back := options.find_child("BackButton", true, false) as Button
	_click(_center(back), touch_input)
	await process_frame
	return _check(opener.has_focus() and opener.is_visible_in_tree(), "Title Back should restore Options focus.")


func _verify_reopened_settings(menu: Node, settings: SettingsStore, touch_input: bool) -> bool:
	settings.settings_path_override = settings.settings_path_override
	var opener := menu.get_node("ArtworkCanvas/TitleControls/OptionsButton") as BaseButton
	_click(_center(opener), touch_input)
	await process_frame
	var options := menu.get_node("Options") as Control
	var master := options.find_child("MasterVolumeSlider", true, false) as HSlider
	if not _check(is_equal_approx(master.value, 0.65), "The saved Pause volume should load in Title."):
		return false
	_click(_center(options.find_child("BackButton", true, false) as Button), touch_input)
	await process_frame
	return _check(opener.has_focus(), "Reopened Options should return focus to its Title opener.")


func _input_layout(touch_input: bool) -> String:
	return "touch" if touch_input else "desktop"


func _verify_pause_pages(hud: TouchControlsHUD, touch_input: bool) -> bool:
	var tabs: Array[BaseButton] = []
	for label in ["Gear", "Map", "Skills", "Journal", "Options"]:
		tabs.append(hud.find_child(label + "TabButton", true, false) as BaseButton)
	var resume := hud.find_child("ResumeButton", true, false) as Button
	if not _check(not tabs.has(null) and resume != null, "The journal exposes five tabs and one Resume action."):
		return false
	var resume_rect := _viewport_rect(resume)
	var previous: BaseButton
	var page_names := ["GearContent", "MapContent", "SkillsPage", "JournalContent", "SettingsPage"]
	hud.set_lookout_traveller_stage(&"discovered")
	hud.set_lookout_traveller_guidance("Gather Branch Wood by the clearing sign, then use a Gear shortcut to build a Supply Bin.")
	var journal := tabs[0].get_parent().get_parent() as Control
	var book_art := journal.get_node("DesignCanvas/JournalArtwork") as TextureRect
	var map_art := journal.get_node("DesignCanvas/MapContent/MapIllustration") as TextureRect
	var journal_art := journal.get_node("DesignCanvas/JournalContent/JournalIllustration") as TextureRect
	var capture_names := ["gear", "map", "skills", "journal", "options"]
	for index in tabs.size():
		var tab := tabs[index]
		if previous != null and not _check(
				_center(previous).x < _center(tab).x
				and previous.get_node(previous.focus_neighbor_right) == tab
				and tab.get_node(tab.focus_neighbor_left) == previous,
				"Tab bounds and navigation follow Gear, Map, Skills, Journal, Options."):
			return false
		previous = tab
		_click(_center(tab), touch_input)
		await process_frame
		var page := hud.find_child(page_names[index], true, false) as Control
		if not _check(page != null and page.is_visible_in_tree()
				and tab.accessibility_description == "Current page"
				and _viewport_rect(resume) == resume_rect and resume.text == "Resume",
				"Each selected tab shows its own page and the same Resume action."):
			return false
		if not _check(book_art.texture == OptionsContent.book_art(touch_input)
				and map_art.texture != null and map_art.is_visible_in_tree() == (index == 1)
				and journal_art.texture != null and journal_art.is_visible_in_tree() == (index == 3),
				"All tabs share a book, with illustration layers visible only on Map and Journal."):
			return false
		if not await _capture_layout(_input_layout(touch_input), "journal-" + capture_names[index]):
			return false
		if index == 2:
			var badge := hud.find_child("LevelBadgeLabel", true, false) as Label
			var status := hud.find_child("UnlockStatus", true, false) as Label
			if not _check(badge.text == "Lv. 1" and status.text == "Next unlock · 20 XP",
					"Skills shows a locked Trail Bench for a new player."):
				return false
			hud.set_colony_skills_snapshot({
				"xp": 24, "level": 2, "next_threshold": -1,
				"unlock_name": "Trail Bench", "unlocked": true,
			})
			if not _check(badge.text == "Lv. 2" and status.text == "Trail Bench unlocked",
					"Skills updates to the earned Trail Bench and level."):
				return false
		elif index == 3:
			await process_frame
			var entry := hud.find_child("LookoutTravellerEntry", true, false) as Control
			var guidance := entry.find_child("LookoutTravellerNextAction", true, false) as Label
			var portrait := hud.find_child("LookoutTravellerPortraitViewport", true, false) as SubViewport
			var ink_bounds := Rect2(123, 150, 337, 248) if touch_input else Rect2(153, 300, 472, 301)
			var entry_transform := page.get_global_transform_with_canvas().affine_inverse() * entry.get_global_transform_with_canvas()
			var entry_rect := Rect2(entry_transform.origin, entry_transform.basis_xform(entry.size))
			if not _check(ink_bounds.encloses(entry_rect)
					and _viewport_rect(entry).encloses(_viewport_rect(guidance)) and portrait.own_world_3d
					and portrait.render_target_update_mode == SubViewport.UPDATE_ALWAYS
					and portrait.has_node("LookoutTravellerPortraitActor"),
					"The traveller card fits its page and frames a live isolated portrait (rect %s, viewport %d, actor %s)."
					% [entry_rect, portrait.render_target_update_mode, portrait.has_node("LookoutTravellerPortraitActor")]):
				return false
			if DisplayServer.get_name() != "headless":
				for _frame in 4:
					await RenderingServer.frame_post_draw
				var image := portrait.get_texture().get_image()
				if not _check(image != null and image.get_used_rect().has_area(),
						"Forward Mobile draws the traveller portrait."):
					return false
			hud.set_lookout_traveller_stage(&"resting")
			var title := hud.find_child("LookoutTravellerTitle", true, false) as Label
			if not _check(title.text == "A place to rest", "The card shows the saved resting stage."):
				return false
	if not await _verify_stitched_options(hud, touch_input):
		return false
	var controls := hud.find_child("ViewControlsButton", true, false) as Button
	if not _check(controls != null and controls.is_visible_in_tree(), "Options reaches View Controls."):
		return false
	_click(_center(controls), touch_input)
	await process_frame
	await process_frame
	var close := journal.find_child("CloseControlsGuideButton", true, false) as Button
	if not _check(close != null and close.is_visible_in_tree() and close.has_focus(),
			"Opening View Controls gives its Back button focus."):
		return false
	_click(_center(close), touch_input)
	await process_frame
	await process_frame
	return _check(not close.is_visible_in_tree() and controls.has_focus() and paused,
		"Closing View Controls returns focus to Options and keeps the game paused.")


func _verify_gameplay_menu_shortcuts(hud: TouchControlsHUD, touch_input: bool, level_name: String) -> bool:
	var keys: Array[Key] = [KEY_M, KEY_J, KEY_I, KEY_K]
	var labels := ["M", "J", "I", "K"]
	var tab_names := ["MapTabButton", "JournalTabButton", "GearTabButton", "SkillsTabButton"]
	var page_names := ["MapContent", "JournalContent", "GearContent", "SkillsPage"]
	for index in keys.size():
		if not _check(not paused and not hud.menu_open,
				"%s shortcut %s should start from closed gameplay." % [level_name, labels[index]]):
			return false
		_key_event(keys[index], true)
		_key_event(keys[index], false)
		var tab := hud.find_child(tab_names[index], true, false) as Button
		var page := hud.find_child(page_names[index], true, false) as Control
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
		for _frame in 8:
			if paused and hud.menu_open and tab != null and tab.has_focus():
				break
			await process_frame
		if not _check(paused and hud.menu_open and tab != null and tab.has_focus()
				and page != null and page.is_visible_in_tree(),
				"%s %s opens its journal page and focuses the matching tab." % [level_name, labels[index]]):
			return false
		if index == 2:
			var inventory_grid := hud.find_child("InventoryGrid", true, false) as Control
			if not _check(inventory_grid != null and inventory_grid.is_visible_in_tree()
					and inventory_grid.get_child_count() == 24,
					"%s I opens the 24-slot live inventory grid." % level_name):
				return false
		var resume := hud.find_child("ResumeButton", true, false) as Button
		if not _check(resume != null and resume.is_visible_in_tree(),
				"%s shortcut page keeps Resume available." % level_name):
			return false
		if index == 3:
			_key_event(KEY_M, true)
			_key_event(KEY_M, false)
			await process_frame
			var map_page := hud.find_child("MapContent", true, false) as Control
			if not _check(paused and hud.menu_open and page.is_visible_in_tree()
					and map_page != null and not map_page.is_visible_in_tree(),
					"%s ignores M while the Skills page is paused." % level_name):
				return false
			_key_event(KEY_ESCAPE, true)
			_key_event(KEY_ESCAPE, false)
			await process_frame
			if not _check(not paused and not hud.menu_open,
					"%s Esc resumes after the paused key check." % level_name):
				return false
			continue
		_click(_center(resume), touch_input)
		await process_frame
		if not _check(not paused and not hud.menu_open,
				"%s Resume returns to gameplay after %s." % [level_name, labels[index]]):
			return false

	_key_event(KEY_M, true, false, true)
	_key_event(KEY_M, false, false, true)
	await process_frame
	if not _check(not paused and not hud.menu_open,
			"%s ignores a modified Alt+M shortcut." % level_name):
		return false
	_key_event(KEY_J, true, true)
	_key_event(KEY_J, false)
	await process_frame
	if not _check(not paused and not hud.menu_open,
			"%s ignores a repeated J key event." % level_name):
		return false

	return true


func _verify_gameplay_wheel_zoom(runner: ParkourController, touch_input: bool, level_name: String) -> bool:
	var view := runner.camera_ctrl
	var camera := view.active_camera
	var orbit := view.parkour_pcam
	var cursor := root.get_visible_rect().get_center()
	var capture_name := level_name.to_snake_case() + "-gameplay-zoom-"
	if not _check(root.get_camera_3d() == camera
			and absf(orbit.spring_length - runner.config.base_arm_length) < 0.03,
		"%s should open at the authored gameplay camera distance." % level_name):
		return false
	if touch_input:
		await _send_wheel_zoom(cursor, true)
		await create_timer(0.25).timeout
		return _check(absf(orbit.spring_length - runner.config.base_arm_length) < 0.03,
			"%s should keep its usual distance in the touch layout." % level_name)
	if not await _capture_layout(_layout_capture_profile(), capture_name + "default"):
		return false
	for _step in 16:
		await _send_wheel_zoom(cursor, true)
	await create_timer(1.4).timeout
	var near_arm := orbit.spring_length
	var near_distance := camera.global_position.distance_to(runner.global_position + orbit.follow_offset)
	if not _check(absf(near_arm - 1.9) < 0.02 and absf(near_distance - near_arm) < 0.15,
		"%s should stop at a clear 1.9 m close view (arm %.2f m, lens %.2f m)." % [level_name, near_arm, near_distance]):
		return false
	var hotbar := runner.touch_hud.get_node_or_null("HUDRoot/InventoryHotbarHUD") as Control
	if not _check(hotbar != null and camera.unproject_position(runner.global_position).y < _viewport_rect(hotbar).position.y,
		"%s should frame Chibi's feet above the hotbar at the close limit." % level_name):
		return false
	if not await _capture_layout(_layout_capture_profile(), capture_name + "near"):
		return false
	await _send_wheel_zoom(cursor, false)
	await create_timer(0.45).timeout
	if not _check(orbit.spring_length > near_arm + 0.02,
		"%s should move away from the close limit after one reverse wheel step." % level_name):
		return false
	for _step in 24:
		await _send_wheel_zoom(cursor, false)
	await create_timer(1.4).timeout
	var far_arm := orbit.spring_length
	var far_distance := camera.global_position.distance_to(runner.global_position + orbit.follow_offset)
	if not _check(absf(far_arm - 3.7) < 0.02 and far_distance > near_distance + 0.9,
		"%s should stop at a 3.7 m wide view (arm %.2f m, lens %.2f m)." % [level_name, far_arm, far_distance]):
		return false
	if not await _capture_layout(_layout_capture_profile(), capture_name + "far"):
		return false
	runner.touch_hud.set_menu_open(true)
	await process_frame
	await _send_wheel_zoom(cursor, true)
	runner.touch_hud.set_menu_open(false)
	await create_timer(0.45).timeout
	if not _check(absf(orbit.spring_length - far_arm) < 0.02,
		"%s should keep the selected zoom while the journal is open." % level_name):
		return false
	view.reset_after_teleport()
	await process_frame
	if not _check(absf(orbit.spring_length - far_arm) < 0.02,
		"%s should keep the selected zoom through a retry." % level_name):
		return false
	await _send_wheel_zoom(cursor, true)
	await create_timer(0.45).timeout
	print("%s gameplay zoom: near arm %.2f m, lens %.2f m; far arm %.2f m, lens %.2f m." % [
		level_name, near_arm, near_distance, far_arm, far_distance])
	if not _check(orbit.spring_length < far_arm - 0.05,
		"%s should move away from the far limit after one reverse wheel step." % level_name):
		return false
	var start := runner.global_position
	Input.action_press(&"move_forward")
	for _step in 24:
		await _send_wheel_zoom(cursor, false)
	for _frame in 12:
		await physics_frame
	Input.action_release(&"move_forward")
	var moved := runner.global_position.distance_to(start)
	var running_arm := orbit.spring_length
	runner.reset_for_respawn(start)
	view.reset_after_teleport()
	return _check(moved > 0.5 and running_arm > 3.4 and running_arm <= 3.7 + 0.001,
		"%s should zoom out within the same cap while Chibi runs (moved %.2f m, arm %.2f m)." % [
			level_name, moved, running_arm])


func _verify_expressions_access(runner: ParkourController, touch_input: bool, level_name: String) -> bool:
	var hud := runner.touch_hud
	var picker_nodes := hud.find_children("EmojiPicker", "", true, false)
	var scene_pickers := current_scene.find_children("EmojiPicker", "", true, false)
	var picker: Node = hud.find_child("EmojiPicker", true, false)
	var expressions_button := hud.find_child("Expressions", true, false) as Control
	if not _check(picker_nodes.size() == 1 and scene_pickers.size() == 1
			and picker != null and hud.is_ancestor_of(picker),
		"%s should have one Expressions picker owned by its shared local HUD." % level_name):
		return false
	if not _check(expressions_button != null
			and str(expressions_button.get("caption")) == "Expressions"
			and str(expressions_button.get("accessibility_name")).contains("Expressions"),
		"%s should expose the labeled Expressions touch target." % level_name):
		return false
	if touch_input:
		if not _check(expressions_button.is_visible_in_tree(),
			"%s should show the Expressions target in the landscape-touch layout." % level_name):
			return false
		_click(_center(expressions_button), true)
	else:
		_key_event(KEY_F, true)
		_key_event(KEY_F, false)
	await process_frame
	var popup := picker.find_child("ExpressionPicker", true, false) as Control
	if not _check(picker.call("is_open") and popup != null and popup.is_visible_in_tree()
			and not hud.menu_open and not paused,
		"%s should open the shared Expressions picker through %s." % [level_name, "the touch target" if touch_input else "the real F key"]):
		return false
	if not await _capture_layout(_input_layout(touch_input), "%s-expressions-open" % level_name.to_snake_case()):
		return false

	var face_mode := picker.find_child("FaceMode", true, false) as Button
	var expression := picker.find_child("Expression02", true, false) as Button
	if not _check(face_mode != null and expression != null,
		"%s picker should expose its Face output and expression choices." % level_name):
		return false
	_click(_center(face_mode), touch_input)
	await process_frame
	_click(_center(expression), touch_input)
	await process_frame
	var director := runner.get_node_or_null("ExpressionDirector")
	if not _check(not picker.call("is_open") and director != null
			and int(director.get("_face_index")) == 2
			and int(director.get("_cloud_index")) == -1,
		"%s Face selection should change the face only and return to gameplay." % level_name):
		return false

	if touch_input:
		_click(_center(expressions_button), true)
	else:
		_key_event(KEY_F, true)
		_key_event(KEY_F, false)
	await process_frame
	if not _check(picker.call("is_open"), "%s Expressions can be reopened after a choice." % level_name):
		return false
	var auto_button := picker.get("_auto_button") as Button
	if not _check(auto_button != null, "%s Expressions exposes its Auto action." % level_name):
		return false
	_click(_center(auto_button), touch_input)
	await process_frame
	if not _check(director.get("_face_index") == director.get("_automatic_face")
			and int(director.get("_cloud_index")) == -1,
		"%s Auto should release the picker choice and restore the current automatic face." % level_name):
		return false

	if touch_input:
		var safe_bounds := SAFE_AREA.view_bounds(root)
		var outside := safe_bounds.position + Vector2(14.0, 14.0)
		if popup.get_global_rect().has_point(outside):
			outside = safe_bounds.end - Vector2(14.0, 14.0)
		_click(outside, true)
	else:
		_key_event(KEY_F, true)
		_key_event(KEY_F, false)
	await process_frame
	if not _check(not picker.call("is_open") and not hud.menu_open and not paused
			and not runner.chibi_input.is_menu_open() and hud.is_processing_input()
			and not bool(picker.get("_game_input_suspended")),
		"%s close should return movement and camera input without opening Pause." % level_name):
		return false
	if level_name == "First Steps Valley" and not touch_input:
		return await _verify_expressions_f_priority_with_active_placement(runner, picker)
	return true


func _verify_expressions_f_priority_with_active_placement(runner: ParkourController, picker: Node) -> bool:
	var placement := current_scene.find_child("ColonyPlacementPreview", true, false) as ColonyPlacementPreview
	if not _check(placement != null, "First Steps should provide its existing colony placement preview."):
		return false
	var saved_hotbar := runner.hotbar.snapshot()
	if not _check(runner.inventory.get_quantity(&"seed.birch") > 0
			and runner.hotbar.assign(5, &"seed.birch") and runner.hotbar.select(5),
		"The F-priority regression should activate a real selected seed placement."):
		runner.hotbar.restore_snapshot(saved_hotbar, runner.inventory)
		return false
	await process_frame
	if not _check(placement._preview_enabled,
		"Selecting a seed should activate its Valley placement preview."):
		runner.hotbar.restore_snapshot(saved_hotbar, runner.inventory)
		return false
	# Force one invalid confirmation so the real F placement action refreshes its
	# target without committing a tree or depending on the camera's current aim.
	var starting_seed_count := runner.inventory.get_quantity(&"seed.birch")
	placement._last_preview["ok"] = false
	_key_event(KEY_F, true)
	_key_event(KEY_F, false)
	await process_frame
	if not _check(not picker.call("is_open") and placement._preview_enabled and not placement._cancelled
			and runner.inventory.get_quantity(&"seed.birch") == starting_seed_count,
		"An active placeable preview keeps F for its confirmation path instead of opening Expressions."):
		runner.hotbar.restore_snapshot(saved_hotbar, runner.inventory)
		return false
	_key_event(KEY_F, true, false, false, true)
	_key_event(KEY_F, false, false, false, true)
	await process_frame
	if not _check(picker.call("is_open") and placement._preview_enabled,
		"Shift+F opens Expressions while the placeable preview remains active."):
		runner.hotbar.restore_snapshot(saved_hotbar, runner.inventory)
		return false
	# Leave a marker in the preview record: if placement sees F while the picker
	# is open, its refresh path replaces the record before the picker can close.
	placement._last_preview["ok"] = false
	placement._last_preview["expressions_test_marker"] = true
	placement._preview_timer = 1.0
	_key_event(KEY_F, true)
	var closed_without_placement: bool = not picker.call("is_open") \
		and bool(placement._last_preview.get("expressions_test_marker", false)) \
		and runner.inventory.get_quantity(&"seed.birch") == starting_seed_count
	_key_event(KEY_F, false)
	if not _check(closed_without_placement,
		"F closes Expressions without invoking the active placement preview."):
		runner.hotbar.restore_snapshot(saved_hotbar, runner.inventory)
		return false
	runner.hotbar.restore_snapshot(saved_hotbar, runner.inventory)
	await process_frame
	return true


func _verify_stitched_options(hud: TouchControlsHUD, touch_input: bool) -> bool:
	var audio := hud.find_child("AudioSectionButton", true, false) as Button
	var camera := hud.find_child("CameraSectionButton", true, false) as Button
	var graphics := hud.find_child("GraphicsSectionButton", true, false) as Button
	if not _check(audio != null and camera != null and graphics != null,
			"The journal should expose all three Options categories."):
		return false
	_click(_center(audio), touch_input)
	await process_frame
	var master := hud.find_child("MasterVolumeSlider", true, false) as HSlider
	if not _check(is_equal_approx(master.value, 0.44), "Pause Audio should display the Title value."):
		return false
	master.value = 0.65
	if not await _capture_layout("pause-" + _input_layout(touch_input), "audio"):
		return false
	var audio_seam := audio.get_node_or_null("StitchedBorder") as StitchedBorder
	var camera_seam := camera.get_node_or_null("StitchedBorder") as StitchedBorder
	var graphics_seam := graphics.get_node_or_null("StitchedBorder") as StitchedBorder
	if not _check(audio_seam != null and camera_seam != null and graphics_seam != null
			and (not touch_input or not audio_seam.is_highlighted())
			and audio.accessibility_description == "Current section",
			"Touch should select Audio with no residual navigation outline."):
		return false
	var motion := InputEventMouseMotion.new()
	motion.position = _center(camera)
	root.push_input(motion, true)
	await process_frame
	if not _check(camera_seam.is_highlighted() and audio.accessibility_description == "Current section",
			"Mouse hover should highlight Camera while keeping Audio selected."):
		return false
	audio.grab_focus()
	_gamepad_button(JOY_BUTTON_DPAD_DOWN)
	await process_frame
	if not _check(camera.has_focus() and camera_seam.is_highlighted()
			and audio.accessibility_description == "Current section",
			"The D-pad should move plum focus to Camera while keeping Audio selected."):
		return false
	_key_event(KEY_DOWN, true)
	_key_event(KEY_DOWN, false)
	await process_frame
	if not _check(graphics.has_focus() and graphics_seam.is_highlighted()
			and audio.accessibility_description == "Current section",
			"Keyboard movement should highlight Graphics without selecting it."):
		return false
	_action(&"ui_accept", true)
	_action(&"ui_accept", false)
	await process_frame
	if not _check(graphics.accessibility_description == "Current section",
			"Activating Graphics should change the selected section."):
		return false
	var quality := hud.find_child("QualityMediumButton", true, false) as Button
	if not _check(quality.accessibility_description == "Current quality",
			"Pause Graphics should display the Title quality."):
		return false
	if not await _capture_layout("pause-" + _input_layout(touch_input), "graphics"):
		return false
	_click(_center(camera), touch_input)
	await process_frame
	var invert := hud.find_child("InvertYToggle", true, false) as Button
	var sensitivity := hud.find_child("SensitivitySlider", true, false) as HSlider
	if not _check(camera.accessibility_description == "Current section"
			and (not touch_input or not camera_seam.is_highlighted())
			and invert.button_pressed and is_equal_approx(sensitivity.value, 1.25),
			"Selecting Camera should show the settings changed from Title and clear touch focus."):
		return false
	return await _capture_layout("pause-" + _input_layout(touch_input), "camera")


func _verify_inventory_flow(runner: ParkourController, touch_input: bool) -> bool:
	var hud := runner.touch_hud
	var strawberry := preload("res://features/items/inventory/strawberry.tres")
	var pebble := preload("res://features/items/inventory/river_pebble.tres")
	runner.inventory.try_add(strawberry, 2)
	runner.inventory.try_add(pebble, 3)
	hud.set_menu_open(true)
	await process_frame
	var gear_tab := hud.find_child("GearTabButton", true, false) as BaseButton
	if not _check(gear_tab != null, "The pause journal should expose its Gear tab."):
		return false
	_click(_center(gear_tab), touch_input)
	await process_frame
	var inventory_grid := hud.find_child("InventoryGrid", true, false) as Control
	var assignment_slot := hud.find_child("GearHotbarSlot6", true, false) as InventorySlotButton
	var clear_shortcut := hud.find_child("ClearShortcutButton", true, false) as Button
	var snorkel := hud.find_child("EquipmentSlot1", true, false) as BaseButton
	var scarf := hud.find_child("EquipmentSlot0", true, false) as Button
	var last_hotbar_slot := hud.find_child("GearHotbarSlot6", true, false) as InventorySlotButton
	var equipment_title := hud.find_child("GearDetailsTitle", true, false) as Label
	if not _check(inventory_grid != null and inventory_grid.get_child_count() == 24
			and assignment_slot != null and clear_shortcut != null and snorkel != null and scarf != null
			and last_hotbar_slot != null and equipment_title != null,
			"Gear should show a 24-slot grid, shortcut assignment, explicit clear, and equipment."):
		return false
	var cell_size := inventory_grid.size / Vector2(6.0, 4.0)
	var first_cell := inventory_grid.get_child(0) as Control
	var sixth_cell := inventory_grid.get_child(5) as Control
	var next_row_cell := inventory_grid.get_child(6) as Control
	var final_cell := inventory_grid.get_child(23) as Control
	if not _check(first_cell.position == Vector2.ZERO
			and sixth_cell.position == Vector2(5.0 * cell_size.x, 0.0)
			and next_row_cell.position == Vector2(0.0, cell_size.y)
			and final_cell.position == Vector2(5.0 * cell_size.x, 3.0 * cell_size.y)
			and first_cell.size == cell_size - Vector2(3.0, 3.0),
			"Gear keeps the exact 6×4 inventory grid and 24 stack slots."):
		return false
	var gear_hotbar_buttons: Array[InventorySlotButton] = []
	for slot in PlayerHotbar.SLOT_COUNT:
		var button := hud.find_child("GearHotbarSlot%d" % (slot + 1), true, false) as InventorySlotButton
		if button != null:
			gear_hotbar_buttons.append(button)
	if not _check(gear_hotbar_buttons.size() == PlayerHotbar.SLOT_COUNT
			and gear_hotbar_buttons[5].slot_number == 6,
			"Gear shows six numbered assignment buttons in its existing left column."):
		return false
	var clear_page_rect := clear_shortcut.get_rect()
	var gear_page := clear_shortcut.get_parent() as Control
	if not _check(gear_page != null and clear_shortcut.size.y >= 40.0
			and clear_page_rect.position.x >= 0.0 and clear_page_rect.position.y >= 0.0
			and clear_page_rect.end.x <= gear_page.size.x and clear_page_rect.end.y <= gear_page.size.y,
			"The Clear action keeps a 42px tap target inside the illustrated Gear page."):
		return false
	var berry_item: Button
	var pebble_item: Button
	for child in inventory_grid.get_children():
		var item_id: StringName = child.get_meta("item_id", &"")
		if item_id == strawberry.id:
			berry_item = child as Button
		if item_id == pebble.id:
			pebble_item = child as Button
	if not _check(berry_item != null and pebble_item != null and berry_item.is_visible_in_tree()
			and pebble_item.is_visible_in_tree(), "Gear should display both owned items before assignment."):
		return false
	var berry_icon := berry_item.get_node("ItemIcon") as TextureRect
	var berry_count := berry_item.get_node("StackCount") as Label
	if not _check(berry_icon.texture != null and berry_count.text == "×2"
			and not _viewport_rect(berry_icon).intersects(_viewport_rect(berry_count)),
			"Inventory keeps each count readable and separate from the item illustration."):
		return false
	_click(_center(berry_item), touch_input)
	await process_frame
	_click(_center(assignment_slot), touch_input)
	await process_frame
	var hint := hud.find_child("InventoryHint", true, false) as Label
	if not _check(runner.hotbar.slots[5] == strawberry.id and pebble.id not in runner.hotbar.slots,
			"Gear assigns the item as a shortcut (slots %s, hint %s, item rect %s, shortcut rect %s)."
			% [runner.hotbar.slots, hint.text, berry_item.get_global_rect(), assignment_slot.get_global_rect()]):
		return false
	if not _check(assignment_slot.assignment_target and not assignment_slot.selected
			and clear_shortcut.accessibility_name == "Clear shortcut 6"
			and not clear_shortcut.disabled,
			"Gear separates the gold assignment target, active shortcut marker, and enabled Clear action."):
		return false
	_click(_center(assignment_slot), touch_input)
	await process_frame
	if not _check(runner.hotbar.slots[5] == strawberry.id and assignment_slot.assignment_target,
			"Choosing an occupied shortcut without a pending item only targets it for Clear."):
		return false
	_click(_center(berry_item), touch_input)
	await process_frame
	_click(_center(assignment_slot), touch_input)
	await process_frame
	if not _check(runner.hotbar.slots[5] == strawberry.id and runner.inventory.get_quantity(strawberry.id) == 2,
			"Reassigning the same item to the same shortcut does not clear it."):
		return false
	_click(_center(clear_shortcut), touch_input)
	await process_frame
	if not _check(runner.hotbar.slots[5].is_empty() and clear_shortcut.disabled
			and runner.inventory.get_quantity(strawberry.id) == 2,
			"The separate Clear action removes the shortcut and preserves the inventory stack."):
		return false
	if touch_input:
		_click(_center(snorkel), true)
	else:
		_click(_center(berry_item), false)
		await process_frame
		_click(_center(assignment_slot), false)
		await process_frame
		assignment_slot.grab_focus()
		_gamepad_button(JOY_BUTTON_DPAD_DOWN)
		await process_frame
		if not _check(clear_shortcut.has_focus(), "Controller navigation reaches occupied Clear below the shortcut row."):
			return false
		_gamepad_button(JOY_BUTTON_A)
		await process_frame
		if not _check(runner.hotbar.slots[5].is_empty() and assignment_slot.has_focus()
				and clear_shortcut.disabled and runner.inventory.get_quantity(strawberry.id) == 2,
				"Controller Clear removes the target, preserves inventory, and restores shortcut focus."):
			return false
		_gamepad_button(JOY_BUTTON_DPAD_DOWN)
		await process_frame
		if not _check(scarf.has_focus(), "Disabled Clear is skipped so Down reaches equipment."):
			return false
		_gamepad_button(JOY_BUTTON_DPAD_LEFT)
		await process_frame
		if not _check(last_hotbar_slot.has_focus(), "Equipment navigation returns left to the sixth shortcut."):
			return false
		_gamepad_button(JOY_BUTTON_DPAD_RIGHT)
		await process_frame
		_gamepad_button(JOY_BUTTON_DPAD_RIGHT)
		await process_frame
		if not _check(snorkel.has_focus(), "Slot six navigates horizontally through equipment without Clear in the row."):
			return false
		_gamepad_button(JOY_BUTTON_A)
	await process_frame
	if not _check(equipment_title.text == "Underwater Snorkel", "Chibi's equipment slot opens its inspection."):
		return false
	var hotbar_view := hud.get_node_or_null("HUDRoot/InventoryHotbarHUD") as Control
	if not _check(hotbar_view != null and not hotbar_view.visible,
			"The gameplay hotbar hides while Gear is open."):
		return false
	await _capture_inventory("gear", touch_input)
	var preview := hud.find_child("ScarfPreview", true, false) as Control
	var lantern := hud.find_child("EquipmentSlot2", true, false) as Button
	if not _check(preview != null and int(preview.get("_selected_item")) == 1 and
			lantern != null and lantern.icon != null and scarf != null and scarf.icon != null,
			"Gear has illustrated selectors and the snorkel swim preview is active."):
		return false
	_click(_center(lantern), touch_input)
	await process_frame
	var lamp := preview.find_child("PetalLanternPreview", true, false) as Node3D
	if not _check(equipment_title.text == "Lantern" and lamp != null and lamp.visible,
			"Lantern selection puts the petal lantern in Chibi's hand."):
		return false
	_click(_center(scarf), touch_input)
	await process_frame
	if not _check(equipment_title.text == "Peach Scarf" and bool(preview.get("_gliding")) and not lamp.visible,
			"Scarf selection switches to Chibi's gliding pose."):
		return false
	_click(_center(berry_item), touch_input)
	await process_frame
	_click(_center(assignment_slot), touch_input)
	await process_frame
	var resume := hud.find_child("ResumeButton", true, false) as BaseButton
	_click(_center(resume), touch_input)
	await process_frame
	var slot_six := hotbar_view.get_node("HotbarSlot6") as InventorySlotButton
	var slot_one := hotbar_view.get_node("HotbarSlot1") as InventorySlotButton
	var slot_two := hotbar_view.get_node("HotbarSlot2") as InventorySlotButton
	var hotbar_gap := Vector2(
		(slot_one.get_global_rect().end.x + slot_two.get_global_rect().position.x) * 0.5,
		slot_one.get_global_rect().get_center().y
	)
	if not _check(hud._role_at(hotbar_gap) == TouchControlsHUD.Role.NONE,
			"A visible gap between hotbar buttons has no phantom touch slot."):
		return false
	if touch_input:
		for slot in PlayerHotbar.SLOT_COUNT:
			var touch_slot := hotbar_view.get_node("HotbarSlot%d" % (slot + 1)) as InventorySlotButton
			_click(_center(touch_slot), true)
			if not _check(runner.hotbar.selected_slot == slot,
					"Landscape touch button %d selects hotbar slot %d." % [slot + 1, slot + 1]):
				return false
		_click(_center(slot_one), true)
		if not _check(runner.hotbar.selected_slot == 0,
				"Touching slot 1 changes selection before the slot 6 multitouch check."):
			return false
		var viewport_size := root.get_visible_rect().size
		var move_origin := viewport_size * Vector2(0.13, 0.70)
		var look_origin := viewport_size * Vector2(0.72, 0.41)
		_touch(8, move_origin, true)
		_touch(9, look_origin, true)
		_drag_touch(8, move_origin, Vector2(28, 0))
		_drag_touch(9, look_origin, Vector2(15, -4))
		_click(_center(slot_six), true)
		runner.chibi_input.poll(1.0 / 60.0)
		var simultaneous := runner.chibi_input.move_vec.length() > 0.15 and runner.chibi_input.look_delta.length() > 0.0
		_touch(8, move_origin, false)
		_touch(9, look_origin, false)
		if not _check(runner.hotbar.selected_slot == 5,
				"A third touch selects slot 6 while movement and look are owned."):
			return false
		if not _check(simultaneous,
				"Movement and look remain active through the slot 6 touch."):
			return false
	elif DisplayServer.get_name() != "headless":
		_key_event(KEY_ALT, true)
		if not _check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Holding Alt should release the gameplay pointer."):
			return false
		_click(_center(slot_six), false)
		_key_event(KEY_ALT, false)
		if not _check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Releasing Alt should restore camera mouse capture."):
			return false
	else:
		_key_event(KEY_6, true)
		_key_event(KEY_6, false)
	await process_frame
	if not _check(hotbar_view.visible and runner.hotbar.selected_slot == 5
			and runner.hotbar.selected_item_id == strawberry.id,
			"Slot 6 selects its item after resuming, and the gameplay hotbar is visible."):
		return false
	if not _check(slot_six.selected and assignment_slot.selected
			and assignment_slot.get_node("ItemIcon").texture == slot_six.get_node("ItemIcon").texture
			and assignment_slot.get_node("SlotNumber").text == slot_six.get_node("SlotNumber").text
			and assignment_slot.get_node("Quantity").text == slot_six.get_node("Quantity").text,
			"Gear and gameplay show the same icon, number, quantity, and selected marker."):
		return false
	await create_timer(1.20).timeout
	await _capture_inventory("hotbar", touch_input)
	_gamepad_button(JOY_BUTTON_DPAD_RIGHT)
	await process_frame
	if not _check(runner.hotbar.selected_slot == 0, "Gamepad D-pad wraps from slot 6 to slot 1."):
		return false
	_gamepad_button(JOY_BUTTON_DPAD_LEFT)
	await process_frame
	if not _check(runner.hotbar.selected_slot == 5, "Gamepad D-pad wraps from slot 1 to slot 6."):
		return false
	for slot in HOTBAR_KEYS.size():
		var key: Key = HOTBAR_KEYS[slot]
		_key_event(key, true)
		_key_event(key, false)
		await process_frame
		if not _check(runner.hotbar.selected_slot == slot,
				"Unmodified number key %d selects matching hotbar slot %d." % [slot + 1, slot + 1]):
			return false
	_key_event(KEY_1, true, true)
	_key_event(KEY_1, false, true)
	await process_frame
	if not _check(runner.hotbar.selected_slot == 5, "Number-key echoes do not change hotbar selection."):
		return false
	_key_event(KEY_1, true, false, false, true)
	_key_event(KEY_1, false, false, false, true)
	await process_frame
	return _check(runner.hotbar.selected_slot == 5
		and runner.inventory.get_quantity(strawberry.id) == 2
		and runner.inventory.get_quantity(pebble.id) == 3,
		"Shift+1 remains independent from hotbar selection and number keys do not consume items.")


func _touch(index: int, position: Vector2, pressed: bool, canceled: bool = false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	event.canceled = canceled
	root.push_input(event, true)


func _drag_touch(index: int, origin: Vector2, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = origin + delta
	event.relative = delta
	event.screen_relative = delta
	root.push_input(event, true)


func _key_event(
		key: Key,
		pressed: bool,
		echo: bool = false,
		alt_pressed: bool = false,
		shift_pressed: bool = false
	) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	event.echo = echo
	event.alt_pressed = alt_pressed
	event.shift_pressed = shift_pressed
	root.push_input(event, true)


func _capture_inventory(view: String, touch_input: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for argument in OS.get_cmdline_user_args():
		if not argument.begins_with("--inventory-capture-dir="):
			continue
		var directory := argument.trim_prefix("--inventory-capture-dir=")
		if DirAccess.make_dir_recursive_absolute(directory) != OK:
			_fail("Could not create inventory capture directory.")
			return
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var layout := "touch" if touch_input else "desktop"
		if image.save_png(directory.path_join("%s-%s.png" % [view, layout])) != OK:
			_fail("Could not save the %s inventory capture." % view)


func _review_title_layouts(main_menu: Node, play: BaseButton) -> bool:
	var options := main_menu.get_node("ArtworkCanvas/TitleControls/OptionsButton") as BaseButton
	for profile: String in LANDSCAPE_SIZES:
		if not await _resize_for_review(LANDSCAPE_SIZES[profile]):
			return false
		if not _check_controls_fit([play, options], profile + " Title"):
			return false
		if not await _capture_layout(profile, "title"):
			return false
		_click(_center(options), true)
		await process_frame
		var back := main_menu.find_child("BackButton", true, false) as BaseButton
		var settings_page := main_menu.find_child("SettingsPage", true, false) as OptionsContent
		if not _check_options_index_bounds(settings_page, [back], profile + " Title Options"):
			return false
		if not await _capture_layout(profile, "options"):
			return false
		_click(_center(back), true)
		await process_frame
		if not _check(play.is_visible_in_tree(), profile + " Options Back should return to Title."):
			return false
	play.grab_focus()
	return await _resize_for_review(LANDSCAPE_SIZES["tab-s11-ultra"])


func _review_atlas_layouts(atlas: Control, map: Control, postcard: Control, launch: BaseButton) -> bool:
	var back := atlas.get_node("DesignCanvas/BackButton") as BaseButton
	launch.grab_focus()
	for profile: String in LANDSCAPE_SIZES:
		if not await _resize_for_review(LANDSCAPE_SIZES[profile]):
			return false
		if not _check_controls_fit([back, launch], profile + " Atlas"):
			return false
		var map_rect := _viewport_rect(map)
		var card_rect := _viewport_rect(postcard)
		if profile == "fold5-inner":
			if not _check(card_rect.get_center().y > map_rect.get_center().y and card_rect.size.x > card_rect.size.y,
				"The Fold5 inner display should put a wide postcard below the map."):
				return false
		elif not _check(card_rect.get_center().x > map_rect.get_center().x and card_rect.size.y > card_rect.size.x,
			profile + " should keep the Atlas postcard beside the map."):
			return false
		if not _check(StringName(atlas.get("selected_destination_id")) == &"first_steps" and launch.has_focus(),
			profile + " Atlas resize should preserve the selected pin and Play focus."):
			return false
		if not _check_first_steps_ribbon(map, profile + " Atlas after resize"):
			return false
		if not await _capture_layout(profile, "atlas"):
			return false
	if not await _resize_for_review(LANDSCAPE_SIZES["fold5-inner"]):
		return false
	if not await _verify_atlas_bottom_zoom(atlas, map, postcard, back):
		return false
	var original_scroll := float(atlas.get("map_scroll_x"))
	var postcard_before_drag := _viewport_rect(postcard)
	var map_midpoint := float(atlas.get("map_scroll_max_x")) * 0.5
	await _drag_map(map, 1.0 if original_scroll > map_midpoint else -1.0, true)
	if not _check(not is_equal_approx(float(atlas.get("map_scroll_x")), original_scroll)
			and _viewport_rect(postcard) == postcard_before_drag
			and StringName(atlas.get("selected_destination_id")) == &"first_steps",
		"The inner Fold5 map should pan without moving the postcard or changing the selected destination."):
		return false
	if not await _resize_for_review(LANDSCAPE_SIZES["reference"]):
		return false
	await _drag_map(map, -1.0, true)
	back.grab_focus()
	return true


func _verify_atlas_zoom_input(
	main_menu: Node,
	atlas: Control,
	map: Control,
	world_map: Control,
	postcard: Control,
	touch_input: bool
) -> bool:
	var back := atlas.get_node("DesignCanvas/BackButton") as BaseButton
	var landscape := atlas.get_node("DesignCanvas/Landscape") as Sprite2D
	var rooftop_pin := world_map.get_node("RooftopGymPin") as BaseButton
	var opening_zoom := float(atlas.get("map_zoom"))
	var opening_scroll_x := float(atlas.get("map_scroll_x"))
	var opening_scroll_y := float(atlas.get("map_scroll_y"))
	var opening_axis_scale := world_map.get_global_transform_with_canvas().x.length()
	var opening_landscape_scale := landscape.scale
	var back_rect := _viewport_rect(back)
	var postcard_rect := _viewport_rect(postcard)
	var hint_rect := _viewport_rect(atlas.get_node("DesignCanvas/DragHint") as Control)
	var capture_profile := _layout_capture_profile()
	if not _check(is_equal_approx(opening_zoom, 1.0), "The Atlas should open at its 1× zoom limit."):
		return false
	if not await _capture_layout(capture_profile, "atlas-zoom-1x"):
		return false

	# Wheel input over Atlas controls must leave the map at its opening scale.
	await _send_wheel_zoom(_center(back), true)
	await _send_wheel_zoom(_center(postcard), true)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), opening_zoom),
		"Wheel zoom over Back or the postcard should not change the map scale."):
		return false

	# Keep the cursor well inside the map. The same world point should remain
	# under it after the first wheel step while neither axis is at a bound.
	var cursor_local := Vector2(map.size.x * 0.55, map.size.y * 0.52)
	var cursor := map.get_global_transform_with_canvas() * cursor_local
	var wheel_anchor_world := world_map.get_global_transform_with_canvas().affine_inverse() * cursor
	await _send_wheel_zoom(cursor, true)
	var first_wheel_zoom := float(atlas.get("map_zoom"))
	if not _check(first_wheel_zoom > opening_zoom and first_wheel_zoom < 1.6,
		"One wheel step over the map should zoom in without reaching the close-up limit."):
		return false
	if not _check(atlas.call("map_to_screen", wheel_anchor_world).distance_to(cursor) < 2.0,
		"Wheel zoom should keep the world point under an interior cursor stationary."):
		return false
	if not _check(float(atlas.get("map_scroll_x")) > float(atlas.get("map_scroll_min_x"))
			and float(atlas.get("map_scroll_x")) < float(atlas.get("map_scroll_max_x"))
			and float(atlas.get("map_scroll_y")) > 0.0
			and float(atlas.get("map_scroll_y")) < float(atlas.get("map_scroll_max_y")),
		"The wheel-anchor check should stay away from the horizontal and vertical pan limits."):
		return false
	for _step in range(32):
		if is_equal_approx(float(atlas.get("map_zoom")), 1.6):
			break
		await _send_wheel_zoom(cursor, true)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.6),
		"Repeated wheel-up input should stop at the 1.6× close-up limit."):
		return false
	if not _check(is_equal_approx(world_map.get_global_transform_with_canvas().x.length() / opening_axis_scale, 1.6),
		"The WorldMap transform should match the reported 1.6× zoom."):
		return false
	if not _check(is_equal_approx(landscape.scale.x / opening_landscape_scale.x, 1.6)
			and is_equal_approx(landscape.scale.y / opening_landscape_scale.y, 1.6),
		"The landscape artwork should scale with the zoomed pin layer."):
		return false
	if not _check(float(atlas.get("map_scroll_max_x")) > 0.0
			and float(atlas.get("map_scroll_max_y")) > 0.0,
		"The close-up scale should provide pan range on both axes."):
		return false
	if not _check_atlas_pin_alignment(atlas, world_map, rooftop_pin):
		return false
	if not _check(_rect_matches(_viewport_rect(back), back_rect)
			and _rect_matches(_viewport_rect(postcard), postcard_rect)
			and _rect_matches(_viewport_rect(atlas.get_node("DesignCanvas/DragHint") as Control), hint_rect),
		"Back, postcard, and drag cue should stay fixed while the map zooms."):
		return false
	if not await _capture_layout(capture_profile, "atlas-zoom-1_6x"):
		return false

	await _send_wheel_zoom(cursor, true)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.6),
		"Wheel-up input at the close-up limit should not increase the scale."):
		return false
	await _send_wheel_zoom(cursor, false)
	if not _check(float(atlas.get("map_zoom")) < 1.6 and float(atlas.get("map_zoom")) > 1.0,
		"Wheel-down input should reverse the zoom direction from the close-up limit."):
		return false
	for _step in range(32):
		if is_equal_approx(float(atlas.get("map_zoom")), 1.0):
			break
		await _send_wheel_zoom(cursor, false)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0),
		"Repeated wheel-down input should stop at the 1× opening limit."):
		return false
	await _send_wheel_zoom(cursor, false)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0),
		"Wheel-down input at the opening limit should not reduce the scale."):
		return false
	await _send_wheel_zoom(cursor, true)
	if not _check(float(atlas.get("map_zoom")) > 1.0,
		"Wheel-up input should reverse the zoom direction from the opening limit."):
		return false
	await _send_wheel_zoom(cursor, false)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0),
		"The wheel checks should restore the Atlas to its opening scale before touch zoom."):
		return false

	# Pinch around an interior midpoint, checking both limits, reversal, and the
	# same midpoint anchor with two independently indexed screen contacts.
	var pinch_mid_local := Vector2(map.size.x * 0.52, map.size.y * 0.50)
	var pinch_mid_screen := map.get_global_transform_with_canvas() * pinch_mid_local
	var pinch_anchor_world := world_map.get_global_transform_with_canvas().affine_inverse() * pinch_mid_screen
	await _pinch_map(map, pinch_mid_local, 60.0, 240.0, 31, 32)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.6),
		"Pinching apart should reach, and remain clamped to, 1.6×."):
		return false
	if not _check(atlas.call("map_to_screen", pinch_anchor_world).distance_to(pinch_mid_screen) < 2.0,
		"Pinch zoom should keep the world point under its midpoint stationary away from map bounds."):
		return false
	await _pinch_map(map, pinch_mid_local, 100.0, 90.0, 33, 34)
	if not _check(float(atlas.get("map_zoom")) < 1.6 and float(atlas.get("map_zoom")) > 1.0,
		"Pinching together should reverse zoom from the close-up limit."):
		return false
	var pinch_zoom_before_min := float(atlas.get("map_zoom"))
	await _pinch_map(map, pinch_mid_local, 90.0, 30.0, 35, 36)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0),
		"Pinching together should stop at the 1× opening limit."):
		return false
	await _pinch_map(map, pinch_mid_local, 70.0, 35.0, 37, 38)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0),
		"Further pinch-in input at the opening limit should not reduce the scale."):
		return false
	await _pinch_map(map, pinch_mid_local, 60.0, 80.0, 39, 40)
	if not _check(float(atlas.get("map_zoom")) > 1.0 and float(atlas.get("map_zoom")) < pinch_zoom_before_min,
		"Pinching apart should reverse zoom from the opening limit."):
		return false
	for _step in range(32):
		if is_equal_approx(float(atlas.get("map_zoom")), 1.0):
			break
		await _send_wheel_zoom(cursor, false)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0),
		"Wheel zoom should return the touch gesture checks to the opening scale."):
		return false

	# Begin the pinch on an unselected pin. The synthetic one-finger press must
	# be canceled when the second contact turns it into a map gesture.
	var rooftop_local := map.get_global_transform_with_canvas().affine_inverse() * _pin_center(atlas, &"rooftop_gym")
	var pinch_mid_on_pin := rooftop_local + Vector2(72.0, 0.0)
	var selection_before_pinch := StringName(atlas.get("selected_destination_id"))
	if not _check(selection_before_pinch == &"first_steps", "The pin-pinch regression should start with First Steps selected."):
		return false
	await _pinch_map(map, pinch_mid_on_pin, 72.0, 220.0, 41, 42)
	if not _check(StringName(atlas.get("selected_destination_id")) == selection_before_pinch
			and not rooftop_pin.button_pressed and current_scene == main_menu,
		"A pinch that starts on Rooftop Gym should not activate its pin when either finger releases."):
		return false
	if not _check_atlas_pin_alignment(atlas, world_map, rooftop_pin):
		return false
	await _pinch_map(map, pinch_mid_local, 80.0, 110.0, 43, 44, true)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.6)
			and StringName(atlas.get("selected_destination_id")) == selection_before_pinch,
		"Canceled pinch releases should clear gesture state without activating pins or changing the zoom limit."):
		return false

	# Clamp four edges through real one-finger drags while the map exceeds the
	# view in both axes. Then verify the fixed Atlas controls remain in place.
	var min_x := float(atlas.get("map_scroll_min_x"))
	var max_x := float(atlas.get("map_scroll_max_x"))
	var min_y := 0.0
	if atlas.get("map_scroll_min_y") != null:
		min_y = float(atlas.get("map_scroll_min_y"))
	var max_y := float(atlas.get("map_scroll_max_y"))
	if not await _pan_map_to_bound(atlas, map, &"x", min_x, touch_input):
		return false
	if not await _pan_map_to_bound(atlas, map, &"x", max_x, touch_input):
		return false
	if not await _pan_map_to_bound(atlas, map, &"y", max_y, touch_input):
		return false
	if not await _pan_map_to_bound(atlas, map, &"y", min_y, touch_input):
		return false
	if not _check(is_equal_approx(float(atlas.get("map_scroll_x")), max_x)
			and is_equal_approx(float(atlas.get("map_scroll_y")), min_y),
		"A complete pinch and release should leave one-finger map swipes ready on both axes."):
		return false
	if not _check_atlas_pin_alignment(atlas, world_map, rooftop_pin):
		return false
	if not _check((landscape.position - map.position).is_equal_approx(world_map.position),
		"Landscape artwork and the pin layer should share the same horizontal and vertical pan offsets."):
		return false
	if not _check(_rect_matches(_viewport_rect(back), back_rect)
			and _rect_matches(_viewport_rect(postcard), postcard_rect)
			and _rect_matches(_viewport_rect(atlas.get_node("DesignCanvas/DragHint") as Control), hint_rect),
		"Panning the map should leave Back, postcard, and the drag cue fixed."):
		return false

	# The next route starts from the normal opening view, then reopens Atlas to
	# ensure zoom and two-axis pan state never survive a close.
	for _step in range(32):
		if is_equal_approx(float(atlas.get("map_zoom")), 1.0):
			break
		await _send_wheel_zoom(cursor, false)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0),
		"The close-up pan check should return to the opening scale before Back."):
		return false
	_click(_center(back), touch_input)
	await create_timer(0.5).timeout
	var play := main_menu.get_node("ArtworkCanvas/TitleControls/PlayButton") as BaseButton
	if not _check(main_menu.get_node_or_null("AtlasPreview") == null and play.is_visible_in_tree() and play.has_focus(),
		"Atlas Back should return to focused title Play after the zoom gestures end."):
		return false
	_click(_center(play), touch_input)
	await create_timer(0.5).timeout
	var reopened := main_menu.get_node_or_null("AtlasPreview") as Control
	if not _check(reopened != null and is_equal_approx(float(reopened.get("map_zoom")), 1.0),
		"Reopening Atlas should restore the 1× opening scale."):
		return false
	if not _check(is_equal_approx(float(reopened.get("map_scroll_x")), opening_scroll_x)
			and is_equal_approx(float(reopened.get("map_scroll_y")), opening_scroll_y),
		"Reopening Atlas should restore the opening horizontal and vertical pan position."):
		return false
	return true


func _verify_atlas_bottom_zoom(atlas: Control, map: Control, postcard: Control, back: BaseButton) -> bool:
	var postcard_rect := _viewport_rect(postcard)
	var back_rect := _viewport_rect(back)
	var midpoint := Vector2(map.size.x * 0.50, map.size.y * 0.50)
	var cursor := map.get_global_transform_with_canvas() * midpoint
	for _step in range(32):
		if is_equal_approx(float(atlas.get("map_zoom")), 1.6):
			break
		await _send_wheel_zoom(cursor, true)
	if not _check(is_equal_approx(float(atlas.get("map_zoom")), 1.6)
			and float(atlas.get("map_scroll_max_y")) > 0.0,
		"The Fold5-inner bottom-card layout should zoom in and expose vertical pan range."):
		return false
	var min_y := 0.0
	if atlas.get("map_scroll_min_y") != null:
		min_y = float(atlas.get("map_scroll_min_y"))
	if not await _pan_map_to_bound(atlas, map, &"y", float(atlas.get("map_scroll_max_y")), true):
		return false
	if not await _pan_map_to_bound(atlas, map, &"y", min_y, true):
		return false
	if not _check(_rect_matches(_viewport_rect(postcard), postcard_rect)
			and _rect_matches(_viewport_rect(back), back_rect),
		"Vertical pan should leave the bottom postcard and Back fixed in the Fold5-inner layout."):
		return false
	for _step in range(32):
		if is_equal_approx(float(atlas.get("map_zoom")), 1.0):
			break
		await _send_wheel_zoom(cursor, false)
	return _check(is_equal_approx(float(atlas.get("map_zoom")), 1.0)
			and is_zero_approx(float(atlas.get("map_scroll_y"))),
		"The bottom-card zoom check should restore the unzoomed vertical position.")


func _layout_capture_profile() -> String:
	for profile: String in LANDSCAPE_SIZES:
		if root.size == LANDSCAPE_SIZES[profile]:
			return profile
	return "%dx%d" % [root.size.x, root.size.y]


func _send_wheel_zoom(position: Vector2, zoom_in: bool) -> void:
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP if zoom_in else MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	wheel.position = position
	wheel.global_position = position
	root.push_input(wheel, true)
	var wheel_release := InputEventMouseButton.new()
	wheel_release.button_index = wheel.button_index
	wheel_release.position = position
	wheel_release.global_position = position
	wheel_release.pressed = false
	root.push_input(wheel_release, true)
	await process_frame


func _pinch_map(
	map: Control,
	midpoint_local: Vector2,
	start_radius: float,
	end_radius: float,
	first_index: int,
	second_index: int,
	cancel_release: bool = false
) -> void:
	var transform := map.get_global_transform_with_canvas()
	var first_start := transform * (midpoint_local + Vector2(-start_radius, 0.0))
	var second_start := transform * (midpoint_local + Vector2(start_radius, 0.0))
	var first_end := transform * (midpoint_local + Vector2(-end_radius, 0.0))
	var second_end := transform * (midpoint_local + Vector2(end_radius, 0.0))
	_touch(first_index, first_start, true)
	_touch(second_index, second_start, true)
	await process_frame
	_drag_touch(first_index, first_start, first_end - first_start)
	_drag_touch(second_index, second_start, second_end - second_start)
	await process_frame
	_touch(first_index, first_end, false, cancel_release)
	_touch(second_index, second_end, false, cancel_release)
	await process_frame


func _pan_map_to_bound(atlas: Control, map: Control, axis: StringName, target: float, touch_input: bool) -> bool:
	for _drag in range(12):
		var current := float(atlas.get("map_scroll_x")) if axis == &"x" else float(atlas.get("map_scroll_y"))
		if is_equal_approx(current, target):
			break
		var increase_scroll := target > current
		var start_local := Vector2.ZERO
		var delta_local := Vector2.ZERO
		if axis == &"x":
			start_local = Vector2(map.size.x * (0.82 if increase_scroll else 0.18), map.size.y * 0.5)
			delta_local = Vector2(map.size.x * (-0.65 if increase_scroll else 0.65), 0.0)
		else:
			start_local = Vector2(map.size.x * 0.5, map.size.y * (0.82 if increase_scroll else 0.18))
			delta_local = Vector2(0.0, map.size.y * (-0.65 if increase_scroll else 0.65))
		var transform := map.get_global_transform_with_canvas()
		await _drag_pointer(transform * start_local, transform.basis_xform(delta_local), touch_input)
	var actual := float(atlas.get("map_scroll_x")) if axis == &"x" else float(atlas.get("map_scroll_y"))
	return _check(is_equal_approx(actual, target),
		"Map swipes should reach and clamp the %s pan position at %.2f (got %.2f)." % [axis, target, actual])


func _check_atlas_pin_alignment(atlas: Control, world_map: Control, pin: Control) -> bool:
	var tip_offset: Vector2 = pin.get("tip_offset")
	var tip_world := pin.position + tip_offset
	var pin_tip_screen := pin.get_global_transform_with_canvas() * tip_offset
	var map_tip_screen: Vector2 = atlas.call("map_to_screen", tip_world)
	var helper_tip_screen: Vector2 = atlas.call("get_pin_tip_screen", &"rooftop_gym")
	return _check(pin_tip_screen.distance_to(map_tip_screen) < 1.0
			and helper_tip_screen.distance_to(map_tip_screen) < 1.0
			and world_map.get_global_transform_with_canvas().x.length() > 0.0,
		"Rooftop Gym's pin tip and Atlas map coordinate helpers should stay aligned through zoom and pan.")


func _rect_matches(actual: Rect2, expected: Rect2) -> bool:
	return actual.position.distance_to(expected.position) < 0.5 and actual.size.distance_to(expected.size) < 0.5


func _review_gameplay_layouts(hud: TouchControlsHUD, level_name: String) -> bool:
	var gear := hud.find_child("PauseGear", true, false) as Control
	var jump := hud.find_child("Jump", true, false) as Control
	var slide := hud.find_child("Slide", true, false) as Control
	var expression_picker := hud.find_child("Expressions", true, false) as Control
	var picker := hud.find_child("EmojiPicker", true, false)
	var gameplay_hotbar := hud.find_child("InventoryHotbarHUD", true, false) as Control
	var gear_shortcuts: Array[Control] = []
	for slot in PlayerHotbar.SLOT_COUNT:
		var button := hud.find_child("GearHotbarSlot%d" % (slot + 1), true, false) as Control
		if button != null:
			gear_shortcuts.append(button)
	for profile: String in LANDSCAPE_SIZES:
		if not await _resize_for_review(LANDSCAPE_SIZES[profile]):
			return false
		if not _check_controls_fit([gear, jump, slide, expression_picker, gameplay_hotbar], profile + " HUD"):
			return false
		if not _check(gear_shortcuts.size() == PlayerHotbar.SLOT_COUNT,
				profile + " Gear exposes all six shortcut buttons."):
			return false
		var hotbar_rect := _viewport_rect(gameplay_hotbar)
		if not _check(not hotbar_rect.intersects(_viewport_rect(jump))
				and not hotbar_rect.intersects(_viewport_rect(slide)),
				profile + " gameplay hotbar stays clear of Jump and Slide."):
			return false
		var safe_bounds := SAFE_AREA.view_bounds(root)
		var gear_rect := _viewport_rect(gear)
		if not _check(gear_rect.get_center().y <= safe_bounds.position.y + gear_rect.size.y
				and gear_rect.get_center().x >= safe_bounds.end.x - gear_rect.size.x,
			profile + " Gear should stay anchored in the top-right safe area."):
			return false
		var expression_rect := _viewport_rect(expression_picker)
		var gear_touch_rect := gear_rect.grow(float(gear.get("hit_padding")))
		var expressions_touch_rect := expression_rect.grow(float(expression_picker.get("hit_padding")))
		if not _check(expression_rect.position.y >= gear_rect.end.y
				and not gear_touch_rect.intersects(expressions_touch_rect),
			profile + " Expressions should sit below Pause with disjoint padded touch targets."):
			return false
		if not await _capture_layout(profile, "%s-hud" % level_name.to_snake_case()):
			return false
		_click(_center(expression_picker), true)
		await process_frame
		var expression_panel := picker.find_child("ExpressionPicker", true, false) as Control
		if not _check(picker.call("is_open") and expression_panel != null and expression_panel.is_visible_in_tree(),
			profile + " %s opens Expressions from the safe target." % level_name):
			return false
		if not await _capture_layout(profile, "%s-expressions-open" % level_name.to_snake_case()):
			return false
		picker.call("close_picker")
		await process_frame
		if not _check(not picker.call("is_open") and not hud.menu_open,
			profile + " closing Expressions leaves the journal closed."):
			return false
		_click(_center(gear), true)
		await process_frame
		var resume := hud.find_child("ResumeButton", true, false) as BaseButton
		if not _check(paused, profile + " HUD Pause should open the journal."):
			return false
		for _frame in range(60):
			if resume != null and resume.is_visible_in_tree():
				break
			await process_frame
		if not _check_controls_fit([resume], profile + " Pause Journal"):
			return false
		var gear_tab := hud.find_child("GearTabButton", true, false) as BaseButton
		if not _check_controls_fit([gear_tab], profile + " Journal tabs"):
			return false
		_click(_center(gear_tab), true)
		await process_frame
		var inventory_heading := hud.find_child("InventoryTitleLabel", true, false) as Control
		var inventory_grid := hud.find_child("InventoryGrid", true, false) as Control
		if not _check_controls_fit([inventory_heading, inventory_grid], profile + " Gear inventory"):
			return false
		if not _check(_viewport_rect(inventory_heading).end.y <= _viewport_rect(inventory_grid).position.y,
			profile + " Inventory heading should have its own space above the slots."):
			return false
		var inventory_hint := hud.find_child("InventoryHint", true, false) as Control
		var clear_shortcut := hud.find_child("ClearShortcutButton", true, false) as Control
		var gear_controls: Array[Control] = [inventory_hint, clear_shortcut]
		gear_controls.append_array(gear_shortcuts)
		if not _check_controls_fit(gear_controls, profile + " Gear shortcut row and Clear"):
			return false
		if not await _capture_layout(profile, "journal-gear"):
			return false
		for page_name in ["Map", "Skills", "Journal"]:
			var tab := hud.find_child(page_name + "TabButton", true, false) as BaseButton
			if not _check_controls_fit([tab], profile + " Journal tabs"):
				return false
			_click(_center(tab), true)
			await process_frame
			if not await _capture_layout(profile, "journal-" + page_name.to_lower()):
				return false
		var options_tab := hud.find_child("OptionsTabButton", true, false) as BaseButton
		if not _check_controls_fit([options_tab], profile + " Journal tabs"):
			return false
		_click(_center(options_tab), true)
		await process_frame
		var quit_button := hud.find_child("QuitToMainMenuButton", true, false) as BaseButton
		var settings_page := hud.find_child("SettingsPage", true, false) as OptionsContent
		if not _check_options_index_bounds(settings_page, [quit_button, resume], profile + " Journal Options"):
			return false
		if not await _capture_layout(profile, "journal-options"):
			return false
		var audio := hud.find_child("AudioSectionButton", true, false) as Button
		_click(_center(audio), true)
		audio.grab_focus()
		_gamepad_button(JOY_BUTTON_DPAD_DOWN)
		await process_frame
		if not await _capture_layout(profile, "journal-options-camera-focus"):
			return false
		_click(_center(resume), true)
		await process_frame
		if not _check(not paused and not hud.menu_open, profile + " Resume should restore gameplay."):
			return false

	var bounds := SAFE_AREA.view_bounds(root)
	var start := bounds.position + bounds.size * Vector2(0.22, 0.78)
	var press := InputEventScreenTouch.new()
	press.index = 1
	press.position = start
	press.pressed = true
	root.push_input(press, true)
	var drag := InputEventScreenDrag.new()
	drag.index = 1
	drag.position = start + Vector2(-35.0, 0.0)
	drag.relative = Vector2(-35.0, 0.0)
	root.push_input(drag, true)
	var jump_press := InputEventScreenTouch.new()
	jump_press.index = 2
	jump_press.position = _center(jump)
	jump_press.pressed = true
	root.push_input(jump_press, true)
	var input := hud.chibi_input
	if not _check(input.get("_touch_move") != Vector2.ZERO and input.get("_touch_jump_held"),
		"Movement and Jump should work together before resizing."):
		return false
	if not await _resize_for_review(LANDSCAPE_SIZES["reference"]):
		return false
	return _check(input.get("_touch_move") == Vector2.ZERO and not input.get("_touch_jump_held"),
		"Changing the window should release held movement and jump.")


func _resize_for_review(window_size: Vector2i) -> bool:
	root.size = window_size
	for _frame in range(10):
		await process_frame
		if root.size == window_size:
			break
	await process_frame
	return _check(root.size == window_size, "Expected window size %s, got %s." % [window_size, root.size])


func _check_first_steps_ribbon(map: Control, context: String) -> bool:
	var ribbon := map.get_node("WorldMap/FirstStepsPin/Ribbon") as Control
	var title := ribbon.get_node("TitleLabel") as Label
	var map_rect := _viewport_rect(map)
	var ribbon_rect := _viewport_rect(ribbon)
	return _check(title.text == "First Steps Valley" and map_rect.encloses(ribbon_rect),
		"%s should show the entire First Steps ribbon (%s within %s)." % [context, ribbon_rect, map_rect])


func _check_options_index_bounds(page: OptionsContent, controls: Array[Control], screen: String) -> bool:
	for caption in OptionsContent.SECTION_NAMES:
		controls.append(page.find_child(caption + "SectionButton", true, false) as Control)
	return _check_controls_fit(controls, screen)


func _check_controls_fit(controls: Array[Control], screen: String) -> bool:
	var bounds := SAFE_AREA.view_bounds(root).grow(2.0)
	for control in controls:
		if not _check(control != null and control.is_visible_in_tree(), screen + " should show all controls."):
			return false
		var rect := _viewport_rect(control)
		if not _check(rect.has_area() and bounds.encloses(rect),
			"%s %s should fit inside %s, got %s." % [screen, control.name, bounds, rect]):
			return false
	return true


func _viewport_rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _capture_layout(profile: String, screen: String) -> bool:
	var folder := OS.get_environment("CHIBI_LAYOUT_CAPTURE_DIR")
	if folder.is_empty():
		return true
	if not _check(DisplayServer.get_name() != "headless", "Captures need a graphical run."):
		return false
	for _frame in range(3):
		await RenderingServer.frame_post_draw
	var path := folder.path_join("%s-%s.png" % [profile, screen])
	var image := root.get_texture().get_image()
	return _check(image != null and image.get_size() == root.size and image.save_png(path) == OK,
		"Could not save %s at window size %s." % [path, root.size])


func _select_pin(atlas: Control, map_viewport: Control, postcard: Control, launch_button: BaseButton, destination: StringName, pin: BaseButton, main_menu: Node, touch_input: bool) -> bool:
	var pin_visible := await _move_pin_into_view(atlas, map_viewport, destination, touch_input)
	if not pin_visible:
		return _check(false, "Destination %s should be reachable within the map bounds." % destination)
	if not _check(pin.is_visible_in_tree(), "The %s destination pin should remain visible." % destination):
		return false
	_click(_pin_center(atlas, destination), touch_input)
	await process_frame
	if not _check(StringName(atlas.get("selected_destination_id")) == destination, "Selecting %s should update atlas selection." % destination):
		return false
	if not _check(StringName(postcard.get("current_destination")) == destination, "Selecting %s should update the postcard." % destination):
		return false
	if not _check(not str(postcard.get("availability_label")).is_empty(), "The %s postcard should show availability." % destination):
		return false
	if destination in [&"lake", &"intro"]:
		if not _check_pending_cta(postcard, launch_button, destination):
			return false
		_click(_center(launch_button), touch_input)
		await process_frame
		if not _check(current_scene == main_menu and atlas.is_visible_in_tree(), "Selecting or clicking Play for %s must not launch it." % destination):
			return false
	else:
		if not _check(not launch_button.disabled, "%s should enable postcard Play." % destination):
			return false
		var launch_label := postcard.get_node_or_null("LaunchButton/LaunchLabel") as Label
		if not _check(postcard.get("availability_label") == "Available" and launch_label != null and launch_label.text == "Play", "%s should show its available Play CTA." % destination):
			return false
		if not _check(current_scene == main_menu and atlas.is_visible_in_tree(), "Selecting %s must not launch it." % destination):
			return false
	return true


func _check_pin_title(pin: BaseButton, expected_title: String) -> bool:
	return _check(pin.accessibility_name == expected_title and pin.tooltip_text == expected_title, "Pin title should be '%s'." % expected_title)


func _check_postcard_copy(postcard: Control, expected_title: String, expected_lead_in: String) -> bool:
	var title_label := postcard.get_node_or_null("TitleLabel") as Label
	var lead_label := postcard.get_node_or_null("LeadInLabel") as RichTextLabel
	if not _check(title_label != null and title_label.text == expected_title, "Postcard title should be '%s'." % expected_title):
		return false
	if not _check(str(postcard.get("lead_in_text")) == expected_lead_in, "Postcard lead-in should be '%s'." % expected_lead_in):
		return false
	var italic_markup := "[i]%s[/i]" % expected_lead_in
	return _check(lead_label != null and lead_label.bbcode_enabled and lead_label.text.contains(italic_markup), "Postcard lead-in should render '%s' in italics." % expected_lead_in)


func _check_focus_berry_interactions(atlas: Control, postcard: Control, launch_button: BaseButton, available: bool) -> bool:
	var focus_berry := postcard.get_node_or_null("LaunchButton/FocusBerry") as TextureRect
	var launch_label := postcard.get_node_or_null("LaunchButton/LaunchLabel") as Label
	var back_button := atlas.get_node_or_null("DesignCanvas/BackButton") as BaseButton
	if not _check(focus_berry != null and launch_label != null and back_button != null,
		"The postcard should provide its FocusBerry, centered LaunchLabel, and atlas Back control."):
		return false
	var label_position := launch_label.position
	var label_size := launch_label.size
	if not _check(label_position.is_equal_approx(Vector2.ZERO)
		and label_size.is_equal_approx(launch_button.size)
		and launch_label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
		and launch_label.vertical_alignment == VERTICAL_ALIGNMENT_CENTER,
		"LaunchLabel should fill the Play button and keep its text centered behind FocusBerry."):
		return false
	launch_button.emit_signal("mouse_exited")
	back_button.grab_focus()
	await process_frame
	if not _check_focus_berry_state(focus_berry, false, "neutral", launch_label, label_position, label_size):
		return false
	if not available:
		if not _check(launch_button.disabled and launch_button.focus_mode == Control.FOCUS_NONE,
			"An unavailable destination should disable Play and remove it from keyboard focus."):
			return false
		launch_button.emit_signal("mouse_entered")
		if not _check_focus_berry_state(focus_berry, false, "hover on an unavailable destination", launch_label, label_position, label_size):
			return false
		launch_button.emit_signal("mouse_exited")
		await process_frame
		if not _check(root.gui_get_focus_owner() == back_button,
			"An unavailable Play control should reject focus."):
			return false
		return _check_focus_berry_state(focus_berry, false, "focus attempt on an unavailable destination", launch_label, label_position, label_size)

	if not _check(not launch_button.disabled and launch_button.focus_mode == Control.FOCUS_ALL,
		"An available destination should allow Play focus and hover feedback."):
		return false
	launch_button.emit_signal("mouse_entered")
	if not _check_focus_berry_state(focus_berry, true, "hover enter", launch_label, label_position, label_size):
		return false
	launch_button.emit_signal("mouse_exited")
	if not _check_focus_berry_state(focus_berry, false, "hover exit", launch_label, label_position, label_size):
		return false
	launch_button.grab_focus()
	await process_frame
	if not _check_focus_berry_state(focus_berry, true, "focus enter", launch_label, label_position, label_size):
		return false
	launch_button.emit_signal("mouse_entered")
	if not _check_focus_berry_state(focus_berry, true, "overlap before hover exit", launch_label, label_position, label_size):
		return false
	launch_button.emit_signal("mouse_exited")
	if not _check_focus_berry_state(focus_berry, true, "focus remains after hover exit", launch_label, label_position, label_size):
		return false
	back_button.grab_focus()
	await process_frame
	if not _check_focus_berry_state(focus_berry, false, "focus exit", launch_label, label_position, label_size):
		return false
	launch_button.grab_focus()
	await process_frame
	launch_button.emit_signal("mouse_entered")
	if not _check_focus_berry_state(focus_berry, true, "overlap before focus exit", launch_label, label_position, label_size):
		return false
	back_button.grab_focus()
	await process_frame
	if not _check_focus_berry_state(focus_berry, true, "hover remains after focus exit", launch_label, label_position, label_size):
		return false
	launch_button.emit_signal("mouse_exited")
	return _check_focus_berry_state(focus_berry, false, "both hover and focus exited", launch_label, label_position, label_size)


func _check_focus_berry_state(focus_berry: TextureRect, expected_visible: bool, state: String, launch_label: Label, label_position: Vector2, label_size: Vector2) -> bool:
	var button := focus_berry.get_parent() as BaseButton
	var mobile := OS.has_feature("mobile") or OS.get_cmdline_user_args().has("--mobile-menu")
	var zoom := 1.08 if mobile else 1.055
	var expected_scale := Vector2.ONE * zoom if expected_visible else Vector2.ONE
	if not _check(button.scale.is_equal_approx(expected_scale) and button.pivot_offset.is_equal_approx(button.size * 0.5),
		"Postcard Play should scale about its center at %s." % state):
		return false
	if not _check(focus_berry.visible == expected_visible, "FocusBerry visibility should be %s at %s." % [str(expected_visible), state]):
		return false
	return _check_launch_label_rect(launch_label, label_position, label_size, state)


func _check_launch_label_rect(launch_label: Label, expected_position: Vector2, expected_size: Vector2, state: String) -> bool:
	return _check(launch_label.position.is_equal_approx(expected_position)
		and launch_label.size.is_equal_approx(expected_size),
		"FocusBerry state '%s' should leave the centered LaunchLabel rect unchanged." % state)


func _check_pending_cta(postcard: Control, launch_button: BaseButton, destination: StringName) -> bool:
	var launch_label := postcard.get_node_or_null("LaunchButton/LaunchLabel") as Label
	if not _check(launch_button.disabled and launch_label != null and launch_label.text == "Coming soon", "Pending %s should expose one disabled Coming soon CTA." % destination):
		return false
	if not _check(postcard.get_node_or_null("AvailabilityFrame") == null, "Pending %s should not repeat Coming soon in an availability chip." % destination):
		return false
	if not _check(_count_visible_label_text(postcard, "Coming soon") == 1, "Pending %s should show exactly one Coming soon label." % destination):
		return false
	return _check(str(postcard.get("availability_label")) == "Coming soon", "Pending %s availability should be Coming soon." % destination)


func _check_atlas_launch_failure_recovery(main_menu: Node, atlas: Control, postcard: Control, launch_button: BaseButton) -> bool:
	launch_button.grab_focus()
	var previous_focus := root.gui_get_focus_owner()
	var launch_label := postcard.get_node_or_null("LaunchButton/LaunchLabel") as Label
	var error_label := postcard.get_node_or_null("LaunchErrorLabel") as Label
	# A valid texture resource exercises the failed PackedScene cast without a missing-file error.
	atlas.emit_signal("launch_requested", "res://ui/menu/art/atlas/pins/intro.png")
	var recovered := false
	for _frame in range(180):
		if not bool(main_menu.get("_transitioning")) and atlas.is_visible_in_tree() \
				and launch_label != null and launch_label.text == "Retry" \
				and error_label != null and error_label.is_visible_in_tree() \
				and root.gui_get_focus_owner() == previous_focus:
			recovered = true
			break
		await process_frame
	if not _check(recovered, "A failed atlas load should return to the visible atlas and restore the previously focused Launch control."):
		return false
	if not _check(launch_label != null and launch_label.text == "Retry" and not launch_button.disabled
		and launch_button.focus_mode == Control.FOCUS_ALL,
		"A failed load should turn postcard Play into an enabled, focusable Retry action."):
		return false
	if not _check(error_label != null and error_label.is_visible_in_tree() and not error_label.text.is_empty(),
		"A failed load should show its recovery message on the postcard."):
		return false
	if not _check(root.get_node_or_null("AtlasCloudTransition") == null
		and root.get_node_or_null("TransitionRevealOwner") == null,
		"A failed load should leave no cloud transition or reveal helper behind."):
		return false
	return _check(current_scene == main_menu and root.gui_get_focus_owner() == launch_button,
		"The atlas remains current and keyboard focus stays on Retry after a failed load.")


func _count_visible_label_text(node: Node, target_text: String) -> int:
	var count := 0
	var label := node as Label
	if label != null and label.is_visible_in_tree() and label.text == target_text:
		count += 1
	for child in node.get_children():
		count += _count_visible_label_text(child, target_text)
	return count


func _move_pin_into_view(atlas: Control, map_viewport: Control, destination: StringName, touch_input: bool) -> bool:
	var viewport_rect := Rect2(Vector2.ZERO, map_viewport.size)
	for _attempt in range(4):
		var screen_point := _pin_center(atlas, destination)
		var local_point := map_viewport.get_global_transform_with_canvas().affine_inverse() * screen_point
		if viewport_rect.has_point(local_point):
			return true
		var scroll := float(atlas.get("map_scroll_x"))
		if local_point.x < viewport_rect.position.x and scroll > 0.01:
			await _drag_map(map_viewport, 1.0, touch_input)
		elif local_point.x >= viewport_rect.end.x and scroll < 599.99:
			await _drag_map(map_viewport, -1.0, touch_input)
		else:
			return false
	return false


func _pin_center(atlas: Control, destination: StringName) -> Vector2:
	return atlas.call("get_pin_center_screen", destination)


func _drag_map(map_viewport: Control, direction: float, touch_input: bool) -> void:
	var transform := map_viewport.get_global_transform_with_canvas()
	var start_fraction := 0.10 if direction > 0.0 else 0.90
	var start := transform * Vector2(map_viewport.size.x * start_fraction, map_viewport.size.y * 0.5)
	var local_delta := Vector2(map_viewport.size.x * 0.75 * direction, 0.0)
	await _drag_pointer(start, transform.basis_xform(local_delta), touch_input)


func _drag_pointer(start: Vector2, screen_delta: Vector2, touch_input: bool) -> void:
	var end := start + screen_delta
	if touch_input:
		var press := InputEventScreenTouch.new()
		press.index = 1
		press.position = start
		press.pressed = true
		root.push_input(press, true)
		var drag := InputEventScreenDrag.new()
		drag.index = 1
		drag.position = end
		drag.relative = end - start
		root.push_input(drag, true)
		var release := InputEventScreenTouch.new()
		release.index = 1
		release.position = end
		release.pressed = false
		root.push_input(release, true)
	else:
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.button_mask = MOUSE_BUTTON_MASK_LEFT
		press.position = start
		press.global_position = start
		press.pressed = true
		root.push_input(press, true)
		var motion := InputEventMouseMotion.new()
		motion.position = end
		motion.global_position = end
		motion.relative = end - start
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion, true)
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		release.position = end
		release.global_position = end
		release.pressed = false
		root.push_input(release, true)
	await process_frame


func _click(position: Vector2, touch_input: bool) -> void:
	if touch_input:
		for pressed in [true, false]:
			var finger := InputEventScreenTouch.new()
			finger.index = 1
			finger.position = position
			finger.pressed = pressed
			root.push_input(finger, true)
	else:
		for pressed in [true, false]:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			mouse.position = position
			mouse.global_position = position
			mouse.pressed = pressed
			root.push_input(mouse, true)


func _center(control: Control) -> Vector2:
	return control.get_global_transform_with_canvas() * (control.size * 0.5)


func _action(action: StringName, pressed: bool) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	root.push_input(event)


func _gamepad_button(button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		root.push_input(event)


func _gamepad_axis(axis: int, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	root.push_input(event)
	var release := InputEventJoypadMotion.new()
	release.axis = axis
	release.axis_value = 0.0
	root.push_input(release)


func _wait_for_scene(path: String, max_frames: int) -> bool:
	for _frame in range(max_frames):
		if current_scene != null and current_scene.scene_file_path == path:
			return true
		await process_frame
	return false


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	_fail(message)
	return false


func _fail(message: String) -> void:
	printerr("FAIL: ", message)
	quit(1)
