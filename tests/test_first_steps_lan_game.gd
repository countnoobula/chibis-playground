extends SceneTree

## Run twice with a shared CHIBI_LAN_TEST_DIR, adding --lan-guest on one process.
## Use --mobile-menu on both processes for landscape touch.
const TITLE := "res://ui/menu/main_menu.tscn"
const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const ROOFTOP := "res://levels/rooftop_gym/rooftop_parkour_gym.tscn"
const VALLEY_SPAWN := Vector3(0.0, 5.08, 34.0)
const ROOFTOP_SPAWN := Vector3(0.0, 0.1, 6.0)
const HOST_NAME := "Juniper"
const GUEST_NAME := "Clover"
const SettingsStore := preload("res://settings/game_settings.gd")

var _folder := ""
var _lan: LanRuntime
var _guest := false
var _mobile := false
var _checks := 0
var _failures := 0
var _last_reason: StringName
var _last_pose := Vector3.INF


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_environment("CHIBI_LAN_TEST_DIR")
	_lan = root.get_node_or_null("ColonyLan") as LanRuntime
	if _folder.is_empty() or _lan == null:
		printerr("Set CHIBI_LAN_TEST_DIR and keep the ColonyLan autoload active.")
		quit(1)
		return
	var arguments := OS.get_cmdline_user_args()
	_guest = arguments.has("--lan-guest")
	_mobile = arguments.has("--mobile-menu")
	root.size = Vector2i(844, 390) if _mobile else Vector2i(1280, 720)
	var role := "guest" if _guest else "host"
	var port_override := OS.get_environment("CHIBI_LAN_TEST_PORT")
	ProjectSettings.set_setting("chibi/lan/port", int(port_override) if port_override.is_valid_int() else 24791)
	_lan.identity_path_override = _folder.path_join(role + "-identity.bin")
	_lan.connection_state_changed.connect(func(_state: StringName, reason: StringName) -> void: _last_reason = reason)
	_lan.remote_pose.connect(func(_peer: int, pose: Transform3D, _item: StringName) -> void: _last_pose = pose.origin)
	_lan.region_transfer_started.connect(func(region: StringName) -> void: print("LAN transfer committed to ", region))
	_lan.guest_session_ended.connect(func(reason: StringName) -> void: print("Guest session ended with ", reason))
	var settings := root.get_node("GameSettings") as SettingsStore
	settings.settings_path_override = _folder.path_join(role + "-settings.cfg")
	var wardrobe := settings.save_custom_chibi({
		"name": GUEST_NAME if _guest else HOST_NAME,
		"base": "jade" if _guest else "chibi",
		"styles": {"face": "jade" if _guest else "chibi", "hair": "shaun"},
		"colors": {"hair": "#33809b" if _guest else "#884862"},
	}, true)
	if _check(not wardrobe.is_empty(), "The test player has a saved customized character"):
		if _guest:
			await _run_guest()
		else:
			await _run_host()
	print("LEVEL_LAN %s: %d checks, %d failures" % [role, _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _run_host() -> void:
	var atlas := await _open_atlas()
	if not _check(atlas != null and _press(atlas, "LaunchButton") and await _has_scene(VALLEY),
			"Title and Atlas Play load First Steps Valley"):
		return
	if not _check(await _until(_lan.is_host) and _lan.host_mode == &"private",
			"First Steps opens a fresh Private host"):
		return
	var level := current_scene
	_mark("host-private")
	if not await _wait_mark("guest-refused"):
		return
	await _open_session()
	var session_tab := _find_button(current_scene, "SessionTabButton")
	var gear_tab := _find_button(current_scene, "GearTabButton")
	_check(session_tab != null and gear_tab != null and session_tab.accessibility_name == "Session"
			and session_tab.global_position.x < gear_tab.global_position.x,
		"The accessible strawberry tab sits left of Gear")
	_check(await _until(func() -> bool: return _session_shows("First Steps Valley", HOST_NAME)),
		"The strawberry tab shows the Valley, Daytime and the local host")
	var region := current_scene.find_child("SessionRegionLabel", true, false) as Label
	var day := current_scene.find_child("SessionTimeOfDayLabel", true, false) as Label
	_check(region != null and day != null and region.get_global_rect().end.y <= day.get_global_rect().position.y,
		"The full region title fits between the heading and Daytime on the page")
	if not await _open_public():
		return
	_press(current_scene, "AccessDialogCloseButton")
	_mark("host-public")
	if not await _wait_mark("guest-joined"):
		return
	_check(await _until(func() -> bool: return _session_shows("First Steps Valley", GUEST_NAME)),
		"The guest appears in the open Session tab")
	_check(_has_profile(GUEST_NAME, "jade"), "The host sees the guest's saved name and cosmetics")
	await _capture("host-valley-session")
	_resume()
	if not await _wait_mark("guest-moved"):
		return
	_check(await _until(func() -> bool: return _peer_moved(level)),
		"The host sees the guest avatar move away from the Valley spawn")
	_runner().reset_for_respawn(VALLEY_SPAWN + Vector3(-2.0, 0.4, 0.4))
	_mark("host-moved")
	if not await _wait_mark("guest-saw-host"):
		return
	if not await _wait_mark("guest-reconnected"):
		return

	atlas = await _open_transfer_atlas()
	var atlas_ref: WeakRef = weakref(atlas)
	if not _check(atlas != null and _press(atlas, "BackButton")
			and await _until(func() -> bool: return atlas_ref.get_ref() == null),
			"The host can cancel region selection with Atlas Back"):
		return
	_check(current_scene == level and _lan.is_host() and _lan.roster_snapshot().size() == 2,
		"Canceling leaves the original region and connected friend in place")

	if not await _host_transfer(&"rooftop_gym", ROOFTOP, ROOFTOP_SPAWN):
		return
	if not await _wait_mark("guest-rooftop"):
		return
	_check(_lan.host_mode == &"public" and _has_profile(GUEST_NAME, "jade"),
		"The transferred host retains the access setting and the guest's profile")
	await _open_session()
	_check(await _until(func() -> bool: return _session_shows("Rooftop Gym", GUEST_NAME)),
		"The strawberry tab refreshes to Rooftop and shows the following player")
	await _capture("host-rooftop-session")
	_resume()

	_runner().reset_for_respawn(ROOFTOP_SPAWN + Vector3(2.0, 0.4, 1.0))
	if not await _host_transfer(&"first_steps", VALLEY, VALLEY_SPAWN):
		return
	if not await _wait_mark("guest-valley"):
		return
	if not await _host_transfer(&"rooftop_gym", ROOFTOP, ROOFTOP_SPAWN):
		return
	if not await _wait_mark("guest-declined"):
		return
	await _open_session()
	var guest_is_gone := func() -> bool:
		return (_lan.roster_snapshot().size() == 1 and _session_shows("Rooftop Gym", HOST_NAME)
			and not _session_shows("Rooftop Gym", GUEST_NAME))
	_check(await _until(guest_is_gone),
		"A guest who chooses Disconnect leaves the host's visible roster")
	_resume()
	_mark("host-rooftop-rejoin")
	if not await _wait_mark("guest-rejoined"):
		return

	if not await _host_transfer(&"first_steps", VALLEY, VALLEY_SPAWN, true):
		return
	if not await _wait_mark("guest-timeout"):
		return
	_check(_lan.roster_snapshot().size() == 1, "An unanswered offer releases the guest slot")
	_mark("host-valley-rejoin")
	if not await _wait_mark("guest-rejoined-valley"):
		return
	await _open_session()
	_press_gui(current_scene, "OptionsTabButton")
	await process_frame
	var quit_available := func() -> bool: return _visible_button(current_scene, "QuitToMainMenuButton")
	_check(await _until(quit_available, 5000) and _press_gui(current_scene, "QuitToMainMenuButton")
			and await _has_scene(TITLE) and not _lan.is_host(),
		"Returning to the title ends the live host session")
	await _wait_mark("guest-ended")


func _run_guest() -> void:
	if not await _wait_mark("host-private"):
		return
	var atlas := await _open_atlas()
	if not _check(atlas != null and _select_destination(atlas, &"rooftop_gym"),
			"The guest starts Join by IP from the Rooftop Gym postcard"):
		return
	if not await _submit_join(atlas):
		return
	_check(await _until(func() -> bool: return _last_reason == &"host_private")
			and current_scene.scene_file_path == TITLE,
		"Private rejects the connection and leaves the guest on the Atlas")
	_mark("guest-refused")
	if not await _wait_mark("host-public"):
		return
	if not _check(await _submit_join(atlas) and await _has_scene(VALLEY),
			"Join by IP opens the host's actual region"):
		return
	var identity: StringName = _lan.guest_actor_id
	_check(identity.begins_with("guest:") and _at_spawn(VALLEY_SPAWN),
		"The admitted guest has a stable identity and starts at Trailhead")
	await _open_session()
	var guest_view_ready := func() -> bool:
		return _session_shows("First Steps Valley", HOST_NAME) and _session_shows("First Steps Valley", GUEST_NAME)
	_check(await _until(guest_view_ready),
		"The guest's strawberry tab shows the region, time and both names")
	_check(not _visible_button(current_scene, "ChangeRegionButton"),
		"The guest sees the roster without host-only travel controls")
	await _capture("guest-valley-session")
	_resume()
	_mark("guest-joined")
	_runner().reset_for_respawn(VALLEY_SPAWN + Vector3(2.0, 0.4, 0.0))
	_mark("guest-moved")
	if not await _wait_mark("host-moved"):
		return
	_check(await _until(func() -> bool: return _peer_moved(current_scene)),
		"The guest sees the host avatar move away from the Valley spawn")
	_mark("guest-saw-host")
	var network := root.multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if not _check(network != null, "The connected guest has a live ENet peer"):
		return
	network.disconnect_peer(1)
	_check(await _until(func() -> bool: return _lan.connection_state == &"reconnecting", 8000),
		"A temporary ENet disconnect offers reconnection")
	var reconnected := func() -> bool:
		return _lan.connection_state == &"connected" and _lan.guest_actor_id == identity
	_check(await _until(reconnected),
		"The guest reconnects to the same live session and identity")
	await _open_session()
	_mark("guest-reconnected")

	if not await _handle_offer("Rooftop Gym", "FollowButton", "guest-follow-rooftop"):
		return
	if not _check(await _has_scene(ROOFTOP, 12000) and _at_spawn(ROOFTOP_SPAWN) and _lan.guest_actor_id == identity,
			"Follow from the Valley arrives at Rooftop's spawn with the same identity"):
		return
	_mark("guest-rooftop")

	_runner().reset_for_respawn(ROOFTOP_SPAWN + Vector3(-2.0, 0.4, 1.0))
	if not await _handle_offer("First Steps Valley", "FollowButton", "", true):
		return
	if not _check(await _has_scene(VALLEY) and _at_spawn(VALLEY_SPAWN) and _lan.guest_actor_id == identity,
			"Follow from Rooftop arrives back at Trailhead with the same identity"):
		return
	_mark("guest-valley")
	if not await _handle_offer("Rooftop Gym", "DisconnectButton", "guest-disconnect"):
		return
	if not _check(await _wait_for_own_atlas(),
			"Choosing Disconnect returns the guest to their own Atlas"):
		return
	_mark("guest-declined")
	if not await _wait_mark("host-rooftop-rejoin"):
		return
	atlas = await _open_atlas()
	if not _check(atlas != null and await _submit_join(atlas) and await _has_scene(ROOFTOP),
			"The guest can rejoin the host directly at Rooftop by IP"):
		return
	_mark("guest-rejoined")
	if not await _handle_offer("First Steps Valley", ""):
		return
	if not _check(await _wait_for_own_atlas(),
			"An unanswered offer expires and returns the guest to their own Atlas"):
		return
	_mark("guest-timeout")
	if not await _wait_mark("host-valley-rejoin"):
		return
	atlas = await _open_atlas()
	if not _check(atlas != null and await _submit_join(atlas) and await _has_scene(VALLEY),
			"The guest can join again after the offer expires"):
		return
	_mark("guest-rejoined-valley")
	_check(await _wait_for_own_atlas(),
		"An explicit host exit returns the guest directly to their Atlas")
	_mark("guest-ended")


func _host_transfer(destination: StringName, scene_path: String, spawn: Vector3, expect_timeout := false) -> bool:
	var atlas := await _open_transfer_atlas()
	var selection_time := Time.get_ticks_msec()
	if not _check(atlas != null and _select_destination(atlas, destination) and _press(atlas, "LaunchButton"),
			"The host selects %s through Change Region" % destination):
		return false
	if expect_timeout:
		var countdown := atlas.find_child("RegionTransferCountdown", true, false) as Label
		if not _check(countdown != null and countdown.is_visible_in_tree() and countdown.text.contains("5"),
				"The visible wait starts at five seconds"):
			return false
		await _capture("host-countdown")
		var countdown_ref: WeakRef = weakref(countdown)
		var counts_down := func() -> bool:
			var label := countdown_ref.get_ref() as Label
			return label != null and label.is_visible_in_tree() and label.text.contains("3")
		_check(await _until(counts_down, 3000), "The waiting message shows the count decreasing")
		var expires := func() -> bool: return _lan.region_transfer_seconds_remaining() == 0
		_check(await _until(expires, 5000) and Time.get_ticks_msec() - selection_time >= 4700
				and Time.get_ticks_msec() - selection_time <= 6500,
			"The unanswered offer ends after five seconds")
	return _check(await _has_scene(scene_path, 45000) and _at_spawn(spawn) and _lan.is_host(),
		"The host arrives at %s's normal spawn" % destination)


func _open_transfer_atlas() -> Control:
	if not await _open_session() or not _press_gui(current_scene, "ChangeRegionButton"):
		return null
	if not await _until(func() -> bool: return _visible_button(current_scene, "LaunchButton")):
		return null
	var launch := _find_button(current_scene, "LaunchButton")
	var node := launch.get_parent()
	while node != null and not node.has_method("_on_pin_activated"):
		node = node.get_parent()
	return node as Control


func _handle_offer(destination_name: String, button_name: String, capture := "", respond_immediately := false) -> bool:
	var source_scene: WeakRef = weakref(current_scene)
	var offer_visible := func() -> bool:
		return _visible_button(root, "FollowButton") and _visible_button(root, "DisconnectButton")
	if not _check(await _until(offer_visible),
			"The guest receives a popup with Follow and Disconnect for %s" % destination_name):
		return false
	await process_frame
	var follow := _find_button(root, "FollowButton")
	var dialog := follow.get_parent()
	while dialog != null and not dialog is PaperDialog:
		dialog = dialog.get_parent()
	if not _check(dialog != null and _visible_text(dialog).contains(destination_name),
			"The guest popup names %s" % destination_name):
		return false
	if respond_immediately:
		return _check(_press_gui(root, button_name) and bool(dialog.get("_responded")),
			"The guest can answer while the clouds are closing")
	_check(await _until(func() -> bool: return source_scene.get_ref() == null, 2800) and offer_visible.call(),
		"The guest's choice remains open after the source region unloads")
	var choice_focused := func() -> bool:
		var focused := root.gui_get_focus_owner()
		return focused != null and focused.name in [&"FollowButton", &"DisconnectButton"]
	_check(await _until(choice_focused, 800),
		"The popup keeps keyboard or controller focus on its choices over the clouds")
	_check(_clouds_cover_view(), "Clouds cover the unloaded guest scene")
	if not capture.is_empty():
		await _capture(capture)
	if button_name.is_empty():
		return true
	return _check(_press_gui(root, button_name) and bool(dialog.get("_responded")),
		"The guest's %s choice activates over the clouds" % button_name.trim_suffix("Button"))


func _open_atlas() -> Control:
	if current_scene == null or current_scene.scene_file_path != TITLE:
		var entry: String = ProjectSettings.get_setting("application/run/main_scene")
		if change_scene_to_file(entry) != OK or not await _has_scene(TITLE):
			return null
	var atlas := current_scene.get_node_or_null("AtlasPreview") as Control
	if atlas != null:
		return atlas
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	if not await _until(func() -> bool: return current_scene.get_node_or_null("AtlasPreview") != null):
		return null
	await create_timer(0.6).timeout
	return current_scene.get_node_or_null("AtlasPreview") as Control


func _select_destination(atlas: Control, destination: StringName) -> bool:
	atlas.call("_on_pin_activated", destination)
	return atlas.get("selected_destination_id") == destination


func _submit_join(atlas: Control) -> bool:
	var dialog := atlas.get_node_or_null("JoinByIPDialog")
	if not is_instance_valid(dialog):
		var join_available := func() -> bool:
			var join_button := _find_button(atlas, "JoinByIPButton")
			return join_button != null and join_button.is_visible_in_tree() and not join_button.disabled
		if not await _until(join_available) or not _press(atlas, "JoinByIPButton"):
			return false
		await process_frame
		dialog = atlas.get_node_or_null("JoinByIPDialog")
	if not is_instance_valid(dialog):
		return false
	var input := dialog.find_child("AddressInput", true, false) as LineEdit
	if input == null:
		return false
	input.text = "127.0.0.1"
	return _press(dialog, "ConnectButton")


func _open_session() -> bool:
	_runner().touch_hud.set_menu_open(true)
	if not await _until(func() -> bool: return _visible_button(current_scene, "SessionTabButton")):
		return false
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
	await process_frame
	if not _press_gui(current_scene, "SessionTabButton"):
		return false
	await process_frame
	return true


func _open_public() -> bool:
	if not _visible_button(current_scene, "PublicAccessButton"):
		_press(current_scene, "ValleyAccessButton")
	await process_frame
	return _check(_press_gui(current_scene, "PublicAccessButton")
			and await _until(func() -> bool: return _lan.host_mode == &"public"),
		"The host opens LAN access from the strawberry tab")


func _resume() -> void:
	_runner().touch_hud.set_menu_open(false)


func _runner() -> ParkourController:
	return current_scene.get_node("ChibiRunner") as ParkourController


func _at_spawn(spawn: Vector3) -> bool:
	var position := _runner().global_position
	var horizontal_offset := Vector2(position.x - spawn.x, position.z - spawn.z)
	return horizontal_offset.length() < 0.35 and absf(position.y - spawn.y) < 0.65


func _peer_moved(level: Node) -> bool:
	return (_last_pose.is_finite() and _last_pose.distance_to(VALLEY_SPAWN) > 0.45
		and level.find_child("LanAvatar*", true, false) != null)


func _has_profile(display_name: String, base: String) -> bool:
	for player: Dictionary in _lan.roster_snapshot():
		if player.get("name") == display_name and player.get("appearance", {}).get("base") == base:
			return true
	return false


func _session_shows(region: String, player: String) -> bool:
	var journal := _runner().touch_hud.find_child("Journal", true, false)
	if journal == null:
		return false
	var copy := _visible_text(journal)
	return copy.contains(region) and copy.contains("Daytime") and copy.contains(player)


func _visible_text(node: Node) -> String:
	if node is CanvasItem and not node.is_visible_in_tree():
		return ""
	var chunks := PackedStringArray()
	if node is Label or node is RichTextLabel or node is Button:
		chunks.append(node.text)
	for child in node.get_children():
		chunks.append(_visible_text(child))
	return "\n".join(chunks)


func _press(scope: Node, node_name: String) -> bool:
	var button := _find_button(scope, node_name)
	if button == null or button.disabled or not button.is_visible_in_tree():
		return false
	button.pressed.emit()
	return true


func _press_gui(scope: Node, node_name: String) -> bool:
	var button := _find_button(scope, node_name)
	if button == null or button.disabled or not button.is_visible_in_tree():
		return false
	var position := button.get_global_transform_with_canvas() * (button.size * 0.5)
	for pressed in [true, false]:
		if _mobile:
			var touch := InputEventScreenTouch.new()
			touch.index = 1
			touch.position = position
			touch.pressed = pressed
			root.push_input(touch, true)
		else:
			var mouse := InputEventMouseButton.new()
			mouse.button_index = MOUSE_BUTTON_LEFT
			mouse.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
			mouse.position = position
			mouse.global_position = position
			mouse.pressed = pressed
			root.push_input(mouse, true)
	return true


func _find_button(scope: Node, node_name: String) -> BaseButton:
	return scope.find_child(node_name, true, false) as BaseButton


func _visible_button(scope: Node, node_name: String) -> bool:
	var button := _find_button(scope, node_name)
	return button != null and button.is_visible_in_tree()


func _clouds_cover_view() -> bool:
	for layer in root.find_children("*", "CanvasLayer", true, false):
		if layer is AtlasCloudTransition and layer.is_covered():
			return true
	return false


func _capture(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await _until(func() -> bool: return root.get_node_or_null("AtlasCloudTransition") == null, 5000)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(_folder.path_join(name + ".png"))


func _has_scene(scene_path: String, timeout_ms := 30000) -> bool:
	var is_scene := func() -> bool:
		return current_scene != null and current_scene.scene_file_path == scene_path
	return await _until(is_scene, timeout_ms)


func _wait_for_own_atlas() -> bool:
	var atlas_restored := func() -> bool:
		return (current_scene != null and current_scene.scene_file_path == TITLE
			and current_scene.get_node_or_null("AtlasPreview") != null
			and root.get_node_or_null("LanRegionTransferOverlay") == null and not _lan.is_guest())
	return await _until(atlas_restored, 15000)


func _wait_mark(name: String) -> bool:
	return _check(await _until(func() -> bool: return FileAccess.file_exists(_folder.path_join(name)), 45000),
		"Reached the shared %s checkpoint" % name)


func _mark(name: String) -> void:
	var file := FileAccess.open(_folder.path_join(name), FileAccess.WRITE)
	if file != null:
		file.store_string("ready")


func _until(predicate: Callable, timeout_ms := 30000) -> bool:
	var deadline := Time.get_ticks_msec() + timeout_ms
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await process_frame
	return predicate.call()


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if condition:
		print("[PASS] ", description)
	else:
		_failures += 1
		printerr("[FAIL] ", description)
	return condition
