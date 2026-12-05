extends SceneTree

## Two instances run this fixture with a shared CHIBI_LAN_TEST_DIR. The guest
## joins by IP after host admission is opened, then both exit with no world save.
const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const TITLE := "res://ui/menu/main_menu.tscn"
const TEST_PORT := 24791

var _folder := ""
var _lan: Node
var _failures := 0
var _last_state: StringName = &""
var _last_reason: StringName = &""
var _host_pose_count := 0
var _host_last_pose := Transform3D.IDENTITY
var _host_closed := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_folder = OS.get_environment("CHIBI_LAN_TEST_DIR")
	_lan = root.get_node_or_null("ColonyLan")
	if _folder.is_empty() or _lan == null:
		printerr("Set CHIBI_LAN_TEST_DIR and keep the ValleyLan autoload active.")
		quit(1)
		return
	ProjectSettings.set_setting("chibi/lan/port", TEST_PORT)
	_lan.set("identity_path_override", _folder.path_join("guest-identity.bin") 		if "--lan-guest" in OS.get_cmdline_user_args() else _folder.path_join("host-identity.bin"))
	if "--lan-guest" in OS.get_cmdline_user_args():
		await _run_guest()
	else:
		await _run_host()
	print("FIRST_STEPS_LAN failures=%d" % _failures)
	quit(0 if _failures == 0 else 1)


func _run_host() -> void:
	var level := await _open_valley()
	if not _expect(level != null and is_instance_valid(level.get("lan_session"))
		and _lan.call("is_host"), "Title and Atlas Play start the Valley's LAN host"):
		return
	_lan.connect(&"remote_pose", _on_host_remote_pose)
	_lan.connect(&"closed", _on_host_closed)
	_expect(StringName(str(_lan.get("host_mode"))) == &"private", "Play starts the Valley in Private mode")
	_expect(not level.has_method("get_colony_session") and level.get("colony_session") == null,
		"The Valley LAN session has no save or world commands")
	_mark("host-ready")
	if not await _until(func() -> bool: return FileAccess.file_exists(_marker("guest-private")), 1800):
		_expect(false, "Atlas Join by IP receives the initial Private refusal")
		return
	_expect(true, "Atlas Join by IP receives the initial Private refusal")
	_expect(_lan.call("set_host_mode", &"public"), "The host can open one friend slot")
	_mark("host-public")
	if not await _until(func() -> bool: return FileAccess.file_exists(_marker("guest-connected")), 1800):
		_expect(false, "The Atlas guest reaches the running Valley")
		return
	_expect(true, "The Atlas guest reaches the running Valley")
	var session: Object = level.get("lan_session")
	var safe_spawn := (level.get_node("SafeSpawn") as Marker3D).global_position
	var pose_seen := await _until(func() -> bool:
		return _host_pose_count > 0 and _host_last_pose.origin.distance_to(safe_spawn) > 0.15
	, 1800)
	var avatar := level.find_child("LanAvatar*", true, false) as Node3D
	_expect(pose_seen and is_instance_valid(avatar), "The host sees the guest Chibi move from its safe spawn")
	_mark("host-pose-seen")
	var bridge: RefCounted = session.get("_bridge")
	_lan.call("stop")
	await create_timer(0.5).timeout
	var restarted := int(_lan.call("host", bridge, TEST_PORT)) == OK
	_expect(restarted and _lan.get("host_mode") == &"private", "A restarted Valley begins in Private mode")
	_mark("host-restarted-private")
	if not await _until(func() -> bool: return FileAccess.file_exists(_marker("guest-reconnecting")), 1800):
		_expect(false, "The guest sees the connection return to Reconnecting")
		return
	_expect(true, "The guest sees the connection return to Reconnecting")
	_expect(_lan.call("set_host_mode", &"public"), "The restarted host reopens one friend slot")
	_mark("host-reopened-public")
	if not await _until(func() -> bool: return FileAccess.file_exists(_marker("guest-resumed")), 1800):
		_expect(false, "The guest reconnects automatically after the host reopens the Valley")
		return
	_expect(true, "The guest reconnects automatically after the host reopens the Valley")
	change_scene_to_file(TITLE)
	await scene_changed
	if not await _until(func() -> bool: return FileAccess.file_exists(_marker("guest-finished")), 1800):
		_expect(false, "The guest can leave from the reconnect dialog")
		return
	var host_stopped := await _until(func() -> bool: return _host_closed, 600)
	_expect(host_stopped and not _lan.call("is_host"), "Leaving the Valley closes its level-owned host session")


func _run_guest() -> void:
	var join_controls := await _open_join_dialog()
	if not _expect(not join_controls.is_empty(), "The First Steps Atlas opens the Join by IP dialog"):
		return
	var address_edit := join_controls.get("address") as LineEdit
	var connect_button := join_controls.get("connect") as BaseButton
	var status_label := join_controls.get("status") as Label
	_lan.connect(&"connection_state_changed", _on_connection_state_changed)
	address_edit.text = "127.0.0.1"
	connect_button.pressed.emit()
	var refused := await _until(func() -> bool:
		return _last_state == &"failed" and _last_reason == &"host_private"
	, 600)
	_expect(refused and status_label.text.to_lower().contains("private"),
		"Join by IP explains that a Private Valley remains in the Atlas")
	_mark("guest-private")
	if not await _until(func() -> bool: return FileAccess.file_exists(_marker("host-public")), 1800):
		_expect(false, "The host opens the Valley to a friend")
		return
	address_edit = join_controls.get("address") as LineEdit
	connect_button = join_controls.get("connect") as BaseButton
	connect_button.pressed.emit()
	var joined := await _wait_for_valley() != null
	_expect(joined, "Retrying Join by IP launches the shared Valley from the Atlas")
	var actor_id: StringName = _lan.get("guest_actor_id")
	var snapshot: Dictionary = _lan.call("guest_snapshot")
	_expect(actor_id.begins_with("guest:") and snapshot.get("player", {}).get("actor_id") == actor_id
		and snapshot.get("player", {}).get("appearance") == "chibi"
		and snapshot.get("player", {}).get("spawn_transform") is Transform3D,
		"The guest keeps authenticated identity, Chibi appearance, and host safe spawn")
	var level := current_scene if current_scene != null and current_scene.scene_file_path == VALLEY else null
	_expect(level != null and level.get("lan_session") != null, "The guest loads the Valley session")
	_mark("guest-connected")
	var runner := level.get_node("ChibiRunner") as ParkourController
	var host_spawn: Transform3D = snapshot.player.spawn_transform
	runner.global_transform = Transform3D(Basis(Vector3.UP, 0.25), host_spawn.origin + Vector3(0.35, 0.0, 0.0))
	_lan.call("send_pose", runner.global_transform)
	_expect(await _until(func() -> bool: return FileAccess.file_exists(_marker("host-pose-seen")), 1800),
		"The host receives the guest's live position")
	if not await _until(func() -> bool:
		var dialog := level.find_child("ColonyReconnectDialog", true, false) as Control
		return is_instance_valid(dialog) and dialog.visible
	, 1800):
		_expect(false, "A host restart shows the guest reconnect dialog")
		return
	_mark("guest-reconnecting")
	_expect(await _until(func() -> bool: return FileAccess.file_exists(_marker("host-reopened-public")), 1800),
		"The restarted host reopens the Valley")
	var resumed := await _until(func() -> bool:
		return _lan.get("connection_state") == &"connected" and _lan.get("guest_actor_id") == actor_id
	, 1800)
	_expect(resumed, "The guest automatically reconnects with the same identity")
	_mark("guest-resumed")
	var reconnect_dialog := level.find_child("ColonyReconnectDialog", true, false) as Control
	_expect(not is_instance_valid(reconnect_dialog) or not reconnect_dialog.visible,
		"The reconnect dialog closes after presence resumes")
	if not await _until(func() -> bool:
		var dialog := level.find_child("ColonyReconnectDialog", true, false) as Control
		return is_instance_valid(dialog) and dialog.visible
	, 1800):
		_expect(false, "A dropped host connection shows the guest reconnect dialog")
		return
	_expect(true, "A dropped host connection shows the guest reconnect dialog")
	var final_dialog := level.find_child("ColonyReconnectDialog", true, false)
	var back_button := final_dialog.find_child("BackToAtlasButton", true, false) as BaseButton
	if back_button != null:
		back_button.pressed.emit()
	var returned := await _until(func() -> bool:
		return current_scene != null and current_scene.scene_file_path == TITLE
	, 600)
	_expect(returned, "Back to Atlas leaves the guest session")
	_mark("guest-finished")


func _on_connection_state_changed(state: StringName, _reason: StringName) -> void:
	_last_state = state
	_last_reason = _reason


func _on_host_remote_pose(peer_id: int, pose: Transform3D, _item_id: StringName) -> void:
	if peer_id > 1:
		_host_pose_count += 1
		_host_last_pose = pose


func _on_host_closed(_reason: StringName) -> void:
	_host_closed = true


func _open_valley() -> Node:
	var atlas := await _open_atlas_preview()
	if atlas == null:
		return null
	var launch := atlas.get_node_or_null("DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	return await _wait_for_valley()


func _open_atlas_preview() -> Control:
	if current_scene == null or current_scene.scene_file_path != TITLE:
		if change_scene_to_file(TITLE) != OK:
			return null
		await scene_changed
	var existing := current_scene.get_node_or_null("AtlasPreview") as Control
	if existing != null:
		return existing
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	await create_timer(1.0).timeout
	return current_scene.get_node_or_null("AtlasPreview") as Control


func _open_join_dialog() -> Dictionary:
	var atlas := await _open_atlas_preview()
	if atlas == null:
		return {}
	var join_button := atlas.get_node_or_null("DesignCanvas/Postcard/JoinByIPButton") as BaseButton
	if join_button == null:
		return {}
	join_button.pressed.emit()
	await process_frame
	var dialog := atlas.get_node_or_null("JoinByIPDialog") as Control
	if dialog == null:
		return {}
	return {"dialog": dialog,
		"address": dialog.find_child("AddressInput", true, false),
		"connect": dialog.find_child("ConnectButton", true, false),
		"status": dialog.find_child("JoinStatusLabel", true, false)}


func _wait_for_valley() -> Node:
	var loaded := func() -> bool:
		return current_scene != null and current_scene.scene_file_path == VALLEY
	if await _until(loaded, 1800):
		return current_scene
	return null


func _expect(condition: bool, description: String) -> bool:
	if condition:
		print("[PASS] ", description)
		return true
	_failures += 1
	printerr("[FAIL] ", description)
	return false


func _until(predicate: Callable, frames: int) -> bool:
	var deadline := Time.get_ticks_msec() + frames * 16
	while Time.get_ticks_msec() < deadline:
		if predicate.call():
			return true
		await process_frame
	return predicate.call()


func _marker(name: String) -> String:
	return _folder.path_join(name)


func _mark(name: String) -> void:
	var file := FileAccess.open(_marker(name), FileAccess.WRITE)
	if file != null:
		file.store_string("ok")
