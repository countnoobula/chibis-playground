class_name FirstStepsLanSession
extends Node

## Connects the Valley's local runner to optional one-friend presence sharing.

const PresenceBridge := preload("res://features/network/session_lan/valley_lan_presence.gd")
const ACCESSORY_ITEM_IDS: Array[StringName] = [&"strawberry", &"material.river_pebble"]

var _lan: Node
var _runner: ParkourController
var _hud: TouchControlsHUD
var _bridge: RefCounted
var _guest := false
var _reconnect_visible := false
var _avatars: Dictionary[int, Node3D] = {}
var _pose_timer := 0.0
var _status_label: Label
var _status_time := 0.0


func configure(runner: ParkourController, safe_spawn: Marker3D) -> bool:
	if runner == null or safe_spawn == null:
		return false
	_runner = runner
	_hud = runner.touch_hud
	_lan = get_node_or_null("/root/ColonyLan")
	if not is_instance_valid(_lan):
		return true
	_guest = bool(_lan.call("is_guest"))
	if _guest:
		var player: Dictionary = _lan.call("guest_snapshot").get("player", {})
		var host_spawn: Variant = player.get("spawn_transform")
		if host_spawn is Transform3D and host_spawn.is_finite():
			_runner.global_transform = host_spawn
	for signal_name: StringName in [&"remote_pose", &"remote_peer_left", &"host_availability_changed",
			&"host_mode_changed", &"connection_state_changed"]:
		var callback := Callable(self, "_on_" + String(signal_name))
		if _lan.has_signal(signal_name) and not _lan.is_connected(signal_name, callback):
			_lan.connect(signal_name, callback)
	if not _guest:
		if is_instance_valid(_hud) and _hud.has_signal(&"colony_lan_access_mode_requested"):
			var mode_callback := Callable(self, "_on_colony_lan_access_mode_requested")
			if not _hud.is_connected(&"colony_lan_access_mode_requested", mode_callback):
				_hud.connect(&"colony_lan_access_mode_requested", mode_callback)
		_bridge = PresenceBridge.new(safe_spawn.global_transform)
		var port := int(ProjectSettings.get_setting("chibi/lan/port", 24777))
		var error := int(_lan.call("host", _bridge, port))
		if error != OK:
			_show_status("Solo play · waiting for a local network", 8.0)
	else:
		_on_connection_state_changed(
			StringName(str(_lan.get("connection_state"))), StringName(str(_lan.get("connection_reason")))
		)
	_refresh_details()
	return true


func _process(delta: float) -> void:
	if not is_instance_valid(_lan) or not is_instance_valid(_runner):
		return
	if _status_time > 0.0:
		_status_time -= delta
		if _status_time <= 0.0 and is_instance_valid(_status_label):
			_sync_status_surface()
	_pose_timer += delta
	if _pose_timer >= 0.05:
		_pose_timer = 0.0
		_lan.call("send_pose", _runner.global_transform, _carried_item())


func _exit_tree() -> void:
	if is_instance_valid(_lan) and (bool(_lan.call("is_guest")) or _bridge != null):
		_lan.call("stop")


func _carried_item() -> StringName:
	var item := _runner.hotbar.selected_item_id
	return item if item in ACCESSORY_ITEM_IDS and _runner.inventory.get_quantity(item) > 0 else &""


func _on_colony_lan_access_mode_requested(mode: StringName) -> void:
	if is_instance_valid(_lan) and bool(_lan.call("set_host_mode", mode)):
		_refresh_details()
		_show_status("Valley is now %s" % String(mode).capitalize())


func _on_host_mode_changed(_mode: StringName) -> void:
	_refresh_details()


func _on_host_availability_changed(available: bool, _port: int, reason: StringName) -> void:
	_refresh_details()
	if not available and reason == &"listener_unavailable":
		_show_status("Solo play · waiting for a local network", 8.0)


func _on_connection_state_changed(state: StringName, reason: StringName) -> void:
	if not _guest:
		return
	_refresh_details()
	if state == &"connected":
		if is_instance_valid(_hud):
			_hud.call("hide_colony_reconnect")
		_reconnect_visible = false
		_show_status("Connected to the Valley host")
		return
	if state == &"disconnected" and reason == &"stopped":
		if is_instance_valid(_hud):
			_hud.call("hide_colony_reconnect")
		_reconnect_visible = false
		return
	if state in [&"reconnecting", &"connecting", &"authenticating", &"synchronizing", &"failed", &"disconnected"]:
		var message := _guest_connection_message(state, reason)
		if is_instance_valid(_hud):
			if _reconnect_visible and _hud.has_method("update_colony_reconnect_status"):
				_hud.call("update_colony_reconnect_status", message)
			else:
				_hud.call("show_colony_reconnect", message)
				_reconnect_visible = true
		_show_status(message, 8.0)
		if state in [&"failed", &"disconnected"]:
			for peer_id: int in _avatars.keys():
				_on_remote_peer_left(peer_id)


func _guest_connection_message(state: StringName, reason: StringName) -> String:
	if reason == &"host_private":
		return "The host made this Valley private. Return to the Atlas to leave."
	if reason == &"valley_full":
		return "This Valley already has a guest. Return to the Atlas to try another one."
	if state == &"reconnecting":
		return "The Valley connection was lost. Reconnecting to the host…"
	if state in [&"connecting", &"authenticating", &"synchronizing"]:
		return "Syncing the Valley…"
	return "The Valley host is unavailable. Return to the Atlas to leave."


func _refresh_details() -> void:
	if not is_instance_valid(_lan) or not is_instance_valid(_hud) \
			or not _hud.has_method("set_colony_lan_details"):
		return
	var host := not _guest
	var addresses: Array[String] = []
	if host:
		for address: String in IP.get_local_addresses():
			if "." in address and ":" not in address and not address.begins_with("127."):
				addresses.append(address)
		addresses.sort()
	_hud.call("set_colony_lan_details", {"role": &"host" if host else &"guest",
		"mode": StringName(str(_lan.get("host_mode"))) if host else &"",
		"available": bool(_lan.call("is_host")) if host else false, "addresses": addresses})


func _on_remote_pose(peer_id: int, pose: Transform3D, item_id: StringName = &"") -> void:
	var avatar := _avatars.get(peer_id) as Node3D
	if not is_instance_valid(avatar):
		var script := load("res://features/network/session_lan/lan_avatar.gd") as Script
		if script == null:
			return
		avatar = script.new() as Node3D
		avatar.name = "LanAvatar%d" % peer_id
		_runner.get_parent().add_child(avatar)
		avatar.call("configure", peer_id)
		_avatars[peer_id] = avatar
	avatar.call("apply_pose", pose, item_id)


func _on_remote_peer_left(peer_id: int) -> void:
	var avatar := _avatars.get(peer_id) as Node3D
	_avatars.erase(peer_id)
	if is_instance_valid(avatar):
		avatar.queue_free()
func _show_status(message: String, duration: float = 3.0) -> void:
	if not is_instance_valid(_status_label):
		var layer := CanvasLayer.new()
		layer.layer = 55
		add_child(layer)
		var margin := MarginContainer.new()
		margin.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		margin.add_theme_constant_override("margin_top", 14)
		margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(margin)
		_status_label = Label.new()
		_status_label.name = "LanStatus"
		_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_status_label.add_theme_color_override("font_color", Color("fff1d7"))
		_status_label.add_theme_color_override("font_outline_color", Color("392434"))
		_status_label.add_theme_constant_override("outline_size", 7)
		_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		margin.add_child(_status_label)
	_status_label.text = message
	_status_label.show()
	_status_time = duration
	_sync_status_surface()


func _sync_status_surface() -> void:
	if not is_instance_valid(_status_label):
		return
	var open := is_instance_valid(_hud) and _hud.menu_open
	var message := _status_label.text if _status_time > 0.0 else ""
	if is_instance_valid(_hud):
		_hud.set_colony_lan_status(message if open else "")
	_status_label.visible = not open and not message.is_empty()
