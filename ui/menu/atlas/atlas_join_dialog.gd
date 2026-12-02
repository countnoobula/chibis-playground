extends Control

signal join_requested(address: String)
signal cancel_requested

const FONT := preload("res://ui/menu/berry_journal_font.tres")
const INK := Color("#62304b")
const PAPER := Color("#fff2df")

var _address_edit: LineEdit
var _status_label: Label
var _connect_button: Button
var _connection_state: StringName = &"disconnected"


func _ready() -> void:
	z_index = 30
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_controls()


func present(address: String, state: StringName, reason: StringName) -> void:
	if not address.is_empty():
		_address_edit.text = address
	set_connection_state(state, reason)
	_address_edit.grab_focus.call_deferred()
	_address_edit.caret_column = _address_edit.text.length()


func set_connection_state(state: StringName, reason: StringName = &"") -> void:
	_connection_state = state
	_status_label.text = _status_for(state, reason)
	_status_label.accessibility_description = _status_label.text
	var failed := state == &"failed"
	_status_label.add_theme_color_override(
		"font_color", Color("#963b50") if failed else Color("#75435f")
	)
	var busy := state in [&"connecting", &"authenticating", &"synchronizing", &"reconnecting"]
	_address_edit.editable = not busy and state != &"connected"
	_connect_button.disabled = busy or state == &"connected"
	_connect_button.text = "Try again" if failed else "Connect"
	_connect_button.accessibility_description = (
		"Try connecting to the host again." if failed else "Connect to this First Steps host."
	)


static func is_valid_ipv4_address(address: String) -> bool:
	var octets := address.strip_edges().split(".", false)
	if octets.size() != 4:
		return false
	for octet in octets:
		if octet.is_empty() or octet.length() > 3 or not octet.is_valid_int() \
				or octet.contains("+") or octet.contains("-"):
			return false
		var value := octet.to_int()
		if value < 0 or value > 255:
			return false
	return true


func _build_controls() -> void:
	var scrim := ColorRect.new()
	scrim.name = "JoinDialogScrim"
	scrim.color = Color("#241426cc")
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(scrim)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := Panel.new()
	panel.name = "JoinDialogPanel"
	panel.position = Vector2(200.0, 130.0)
	panel.size = Vector2(880.0, 460.0)
	panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(panel)

	var title := _label("Join First Steps", Rect2(40.0, 22.0, 800.0, 52.0), 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.accessibility_name = "Join First Steps by IP"
	panel.add_child(title)

	var hint := _label(
		"Enter the host’s local IPv4 address. Both players need to be on the same local network. Port 24777.",
		Rect2(54.0, 82.0, 772.0, 56.0), 19
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel.add_child(hint)

	_address_edit = LineEdit.new()
	_address_edit.name = "AddressInput"
	_address_edit.position = Vector2(54.0, 148.0)
	_address_edit.size = Vector2(772.0, 80.0)
	_address_edit.placeholder_text = "192.168.1.24"
	_address_edit.max_length = 15
	_address_edit.clear_button_enabled = true
	_address_edit.focus_mode = Control.FOCUS_ALL
	_address_edit.accessibility_name = "Host IPv4 address"
	_address_edit.accessibility_description = "Enter the First Steps host’s local IPv4 address."
	_address_edit.tooltip_text = "Host IP address"
	_address_edit.add_theme_font_override("font", FONT)
	_address_edit.add_theme_font_size_override("font_size", 22)
	_address_edit.add_theme_color_override("font_color", INK)
	_address_edit.add_theme_stylebox_override("normal", _input_style(false))
	_address_edit.add_theme_stylebox_override("focus", _input_style(true))
	_address_edit.text_submitted.connect(_on_address_submitted)
	panel.add_child(_address_edit)

	_status_label = _label("Enter the host’s local IP address.", Rect2(54.0, 238.0, 772.0, 74.0), 20)
	_status_label.name = "JoinStatusLabel"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.accessibility_name = "Connection status"
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(_status_label)

	_connect_button = _button("Connect", "Connect to this First Steps host.")
	_connect_button.name = "ConnectButton"
	_connect_button.position = Vector2(462.0, 340.0)
	_connect_button.size = Vector2(180.0, 84.0)
	_connect_button.pressed.connect(_submit_address)
	panel.add_child(_connect_button)

	var cancel_button := _button("Cancel", "Close Join by IP and return to the Atlas.")
	cancel_button.name = "CancelButton"
	cancel_button.position = Vector2(662.0, 340.0)
	cancel_button.size = Vector2(164.0, 84.0)
	cancel_button.pressed.connect(cancel_requested.emit)
	panel.add_child(cancel_button)

	_connect_button.focus_neighbor_left = _connect_button.get_path_to(_address_edit)
	_connect_button.focus_neighbor_right = _connect_button.get_path_to(cancel_button)
	_connect_button.focus_neighbor_top = _connect_button.get_path_to(_address_edit)
	_connect_button.focus_neighbor_bottom = _connect_button.get_path_to(cancel_button)
	cancel_button.focus_neighbor_left = cancel_button.get_path_to(_connect_button)
	cancel_button.focus_neighbor_right = cancel_button.get_path_to(cancel_button)
	cancel_button.focus_neighbor_top = cancel_button.get_path_to(_address_edit)
	cancel_button.focus_neighbor_bottom = cancel_button.get_path_to(cancel_button)
	_address_edit.focus_neighbor_bottom = _address_edit.get_path_to(_connect_button)
	_address_edit.focus_neighbor_top = _address_edit.get_path_to(_address_edit)
	_address_edit.focus_neighbor_left = _address_edit.get_path_to(_address_edit)
	_address_edit.focus_neighbor_right = _address_edit.get_path_to(_connect_button)
	set_connection_state(&"disconnected")


func _submit_address() -> void:
	if _connection_state in [&"connecting", &"authenticating", &"synchronizing", &"reconnecting"]:
		return
	var address := _address_edit.text.strip_edges()
	if not is_valid_ipv4_address(address):
		set_connection_state(&"failed", &"invalid_address")
		_address_edit.editable = true
		_address_edit.grab_focus()
		_address_edit.select_all()
		return
	join_requested.emit(address)


func _on_address_submitted(_address: String) -> void:
	_submit_address()


func _status_for(state: StringName, reason: StringName) -> String:
	match state:
		&"connecting":
			return "Connecting to the host…"
		&"authenticating":
			return "Checking the host…"
		&"synchronizing":
			return "Syncing the shared valley…"
		&"connected":
			return "Connected. Preparing the shared valley…"
		&"reconnecting":
			return "Connection interrupted. Reconnecting…"
		&"failed":
			return _failure_message(reason)
		&"disconnected":
			if reason.is_empty():
				return "Enter the host’s local IP address."
			return _failure_message(reason)
	return "Enter the host’s local IP address."


func _failure_message(reason: StringName) -> String:
	match reason:
		&"invalid_address":
			return "Enter a valid IPv4 address, such as 192.168.1.24."
		&"host_unavailable", &"timeout":
			return "Could not reach that host. Check the IP and local network."
		&"authentication_failed":
			return "This host could not verify the connection."
		&"host_closed":
			return "The host closed the session. Enter its IP to reconnect."
		&"version_mismatch":
			return "Your game version does not match the host."
		&"snapshot_invalid":
			return "This host’s saved valley is not compatible with this game version."
		&"join_in_progress":
			return "A connection attempt is already active. Wait or cancel it first."
	return "Could not join this host. Check the address and try again."


func _label(value: String, rect: Rect2, font_size: int) -> Label:
	var label := Label.new()
	label.position = rect.position
	label.size = rect.size
	label.text = value
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", FONT)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", INK)
	return label


func _button(value: String, description: String) -> Button:
	var button := Button.new()
	button.text = value
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.accessibility_name = value
	button.accessibility_description = description
	button.tooltip_text = description
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_stylebox_override("normal", _button_style(Color("#f4dfcd"), Color("#a25b71"), 2))
	button.add_theme_stylebox_override("hover", _button_style(Color("#fff7e8"), Color("#a25b71"), 3))
	button.add_theme_stylebox_override("pressed", _button_style(Color("#f0c5b6"), Color("#8e4161"), 3))
	button.add_theme_stylebox_override("focus", _button_style(Color("#fff7e8"), Color("#d58a3e"), 4))
	return button


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = Color("#a25b71")
	style.set_border_width_all(3)
	style.set_corner_radius_all(24)
	style.shadow_color = Color("#241426aa")
	style.shadow_size = 14
	style.shadow_offset = Vector2(0.0, 6.0)
	return style


func _input_style(focused: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#fffaf0")
	style.border_color = Color("#d58a3e") if focused else Color("#d3aa98")
	style.set_border_width_all(3 if focused else 1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 18.0
	style.content_margin_right = 18.0
	return style


func _button_style(fill: Color, border: Color, thickness: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(thickness)
	style.set_corner_radius_all(18)
	return style
