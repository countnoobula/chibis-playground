extends Node
## Windows debug-build bug capture. The dialog and diagnostics stay dormant in
## editor, release, mobile, and headless runs.

const PaperDialogScript: Script = preload("res://ui/menu/paper_dialog.gd")
const DiagnosticsScript: Script = preload("res://settings/debug_bug_diagnostics.gd")
const REPORT_ACTION: StringName = &"debug_bug_report"
const REPORT_FOLDER := "bug-reports"

var _enabled := false
var _diagnostics: Node
var _capture_pending := false
var _dialog: PaperDialog
var _dialog_layer: CanvasLayer
var _report_key_held := false
var _capture_image: Image
var _capture_snapshot: Dictionary = {}
var _note_edit: TextEdit
var _status_label: Label
var _save_button: Button
var _cancel_button: Button
var _done_button: Button

var _tree_was_paused := false
var _pause_state_saved := false
var _mouse_mode_before_report := Input.MOUSE_MODE_VISIBLE
var _previous_focus: WeakRef
var _suppressed_inputs: Array[Dictionary] = []
var _suspended_input_nodes: Array[Dictionary] = []
var _suspension_connected := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_enabled = _is_rendered_windows_debug_export()
	if not _enabled:
		set_process_input(false)
		set_process_shortcut_input(false)
		return

	var diagnostics_node: Node = DiagnosticsScript.new()
	diagnostics_node.name = "DebugBugDiagnostics"
	add_child(diagnostics_node)
	_diagnostics = diagnostics_node
	set_process_input(true)
	set_process_shortcut_input(true)


func _is_rendered_windows_debug_export() -> bool:
	return OS.get_name() == "Windows" \
		and OS.has_feature("debug") \
		and not OS.has_feature("editor") \
		and not Engine.is_editor_hint() \
		and DisplayServer.get_name() != "headless"


func _input(event: InputEvent) -> void:
	if not _enabled:
		return

	if _dialog != null:
		# Escape is the only key intercepted before GUI dispatch. TextEdit and
		# buttons continue to receive their normal keyboard input.
		if event.is_action_pressed(&"ui_cancel", false, false):
			get_viewport().set_input_as_handled()
			_close_report()
			return
		# Consume only repeat events from the Shift+B chord that opened this
		# report. After that chord is released, Shift+B is ordinary note text.
		if _report_key_held and event is InputEventKey \
				and _is_report_key_event(event):
			get_viewport().set_input_as_handled()
			if not event.pressed:
				_report_key_held = false
			return
		return

	if _capture_pending:
		if _report_key_held and event is InputEventKey \
				and _is_report_key_event(event):
			get_viewport().set_input_as_handled()
			if not event.pressed:
				_report_key_held = false
			return
		if event.is_action_pressed(REPORT_ACTION, true, true):
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(REPORT_ACTION, false, true):
		get_viewport().set_input_as_handled()
		_report_key_held = true
		_begin_report_capture()


func _is_report_key_event(event: InputEventKey) -> bool:
	return event.keycode == KEY_B or event.physical_keycode == KEY_B


func _shortcut_input(event: InputEvent) -> void:
	if not _enabled or _dialog == null:
		return
	# Let focused GUI controls consume text first. Any remaining keyboard or
	# gamepad shortcuts belong to the modal and must not reach the game.
	if event is InputEventKey or event is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


func _begin_report_capture() -> void:
	if _capture_pending or _dialog != null:
		return
	_capture_pending = true
	_capture_snapshot.clear()
	if _diagnostics != null and _diagnostics.has_method("capture_snapshot"):
		var snapshot: Variant = _diagnostics.call("capture_snapshot")
		if snapshot is Dictionary:
			_capture_snapshot = snapshot
	else:
		_capture_snapshot = {"capture_error": "Diagnostics were not available."}

	# Save the user-visible state before pausing or changing focus. The current
	# rendered game image is read after the next draw, before the modal exists.
	var viewport := get_viewport()
	var focus_owner := viewport.gui_get_focus_owner()
	_previous_focus = weakref(focus_owner) if focus_owner != null else null
	_mouse_mode_before_report = Input.mouse_mode
	var tree := get_tree()
	_tree_was_paused = tree.paused
	_pause_state_saved = true
	if not _lan_session_is_active():
		tree.paused = true

	_suppress_local_gameplay_input()
	_suspend_background_input()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _diagnostics != null and _diagnostics.has_method("record_action"):
		_diagnostics.call("record_action", "debug_report_opened", {})
	_capture_report_image()


func _lan_session_is_active() -> bool:
	var lan_runtime := get_node_or_null("/root/ColonyLan")
	if lan_runtime == null:
		return false
	if lan_runtime.has_method("is_host") and bool(lan_runtime.call("is_host")):
		# First Steps can advertise a host with no guests. That remains solo play
		# and should pause while the report is being written.
		var authenticated_peers: Variant = lan_runtime.get("_authenticated_peers")
		return authenticated_peers is Dictionary and not authenticated_peers.is_empty()
	if lan_runtime.has_method("is_guest") and bool(lan_runtime.call("is_guest")):
		var state := StringName(lan_runtime.get("connection_state"))
		return state not in [&"failed", &"disconnected"]
	return false


func _suppress_local_gameplay_input() -> void:
	_suppressed_inputs.clear()
	for node: Node in get_tree().get_nodes_in_group(&"chibi_input"):
		if not node.has_method("set_gameplay_input_suppressed"):
			continue
		var was_suppressed := bool(node.get("_gameplay_input_suppressed"))
		_suppressed_inputs.append({"node": weakref(node), "was_suppressed": was_suppressed})
		node.call("set_gameplay_input_suppressed", true)


func _capture_report_image() -> void:
	await RenderingServer.frame_post_draw
	if not _capture_pending or not is_inside_tree():
		return
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		_capture_pending = false
		_report_key_held = false
		_restore_report_state()
		return
	_capture_image = image.duplicate()
	_capture_pending = false
	_show_report_dialog()


func _show_report_dialog() -> void:
	var report_dialog := PaperDialogScript.new() as PaperDialog
	report_dialog.name = "DebugBugReportDialog"
	report_dialog.dialog_title = "Report a bug"
	report_dialog.preferred_width = 780.0
	_dialog = report_dialog
	# A high canvas layer draws above the HUD and Atlas reveal. Keeping it as the
	# newest root child also gives its input callbacks first tree order.
	_dialog_layer = CanvasLayer.new()
	_dialog_layer.name = "DebugBugReportLayer"
	_dialog_layer.layer = 200
	_dialog_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().root.add_child(_dialog_layer)
	_dialog_layer.add_child(report_dialog)
	_build_dialog_contents()
	_note_edit.grab_focus.call_deferred()


func _build_dialog_contents() -> void:
	var body := _dialog.body
	var preview := TextureRect.new()
	preview.name = "CapturePreview"
	preview.custom_minimum_size = Vector2(520.0, 292.5)
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.texture = ImageTexture.create_from_image(_capture_image)
	body.add_child(preview)

	var note_label := Label.new()
	note_label.text = "What happened? Add details and steps to reproduce."
	note_label.theme_type_variation = &"BodyText"
	body.add_child(note_label)

	_note_edit = TextEdit.new()
	_note_edit.name = "ReportDetails"
	_note_edit.placeholder_text = "Describe what you expected, what happened, and how to reproduce it."
	_note_edit.custom_minimum_size = Vector2(520.0, 132.0)
	_note_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_note_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_note_edit.scroll_fit_content_height = false
	body.add_child(_note_edit)

	_status_label = Label.new()
	_status_label.name = "SaveStatus"
	_status_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_status_label.add_theme_color_override(&"font_color", Color("#805633"))
	body.add_child(_status_label)

	_save_button = _dialog.add_action("SaveReport", "Save Report")
	_cancel_button = _dialog.add_action("CancelReport", "Cancel")
	_done_button = _dialog.add_action("DoneReport", "Done")
	_done_button.hide()
	_save_button.pressed.connect(_save_report)
	_cancel_button.pressed.connect(_close_report)
	_done_button.pressed.connect(_close_report)
	_dialog.trap_focus([_note_edit, _save_button, _cancel_button])


func _suspend_background_input() -> void:
	_suspended_input_nodes.clear()
	_suspend_node_input_tree(get_tree().root)
	_suspension_connected = true
	get_tree().node_added.connect(_on_tree_node_added)


func _on_tree_node_added(node: Node) -> void:
	_suspend_node_input_tree.call_deferred(node)


func _suspend_node_input_tree(node: Node) -> void:
	if (not _capture_pending and _dialog_layer == null) \
			or not is_instance_valid(node) or not node.is_inside_tree() \
			or node == self or node == _diagnostics or _is_in_report_dialog(node):
		return
	_suspend_node_input_processing(node)
	for child: Node in node.get_children():
		_suspend_node_input_tree(child)


func _suspend_node_input_processing(node: Node) -> void:
	if node == self or node == _diagnostics or _is_in_report_dialog(node):
		return
	var input_enabled := node.is_processing_input()
	var shortcut_enabled := node.is_processing_shortcut_input()
	var unhandled_enabled := node.is_processing_unhandled_input()
	var unhandled_key_enabled := node.is_processing_unhandled_key_input()
	if not input_enabled and not shortcut_enabled and not unhandled_enabled and not unhandled_key_enabled:
		return
	_suspended_input_nodes.append({
		"node": weakref(node),
		"input": input_enabled,
		"shortcut": shortcut_enabled,
		"unhandled": unhandled_enabled,
		"unhandled_key": unhandled_key_enabled,
	})
	node.set_process_input(false)
	node.set_process_shortcut_input(false)
	node.set_process_unhandled_input(false)
	node.set_process_unhandled_key_input(false)


func _is_in_report_dialog(node: Node) -> bool:
	return _dialog_layer != null and (node == _dialog_layer or _dialog_layer.is_ancestor_of(node))


func _save_report() -> void:
	if _dialog == null or _capture_image == null:
		return
	var reports_path := OS.get_executable_path().get_base_dir().path_join(REPORT_FOLDER)
	var make_root_error := DirAccess.make_dir_recursive_absolute(reports_path)
	if make_root_error != OK and not DirAccess.dir_exists_absolute(reports_path):
		_show_save_error("Could not create the reports folder (%s)." % error_string(make_root_error))
		return

	var folder_name := _make_unique_folder_name(reports_path)
	var final_path := reports_path.path_join(folder_name)
	var staging_path := reports_path.path_join("." + folder_name + ".staging")
	var make_stage_error := DirAccess.make_dir_absolute(staging_path)
	if make_stage_error != OK:
		_show_save_error("Could not prepare a temporary report folder (%s)." % error_string(make_stage_error))
		return

	var screenshot_path := staging_path.path_join("screenshot.png")
	var screenshot_error := _capture_image.save_png(screenshot_path)
	if screenshot_error != OK:
		_remove_staging_bundle(staging_path)
		_show_save_error("Could not write the screenshot (%s)." % error_string(screenshot_error))
		return

	var note := _note_edit.text.strip_edges()
	var report_file := FileAccess.open(staging_path.path_join("report.md"), FileAccess.WRITE)
	if report_file == null:
		var report_open_error := FileAccess.get_open_error()
		_remove_staging_bundle(staging_path)
		_show_save_error("Could not write report.md (%s)." % error_string(report_open_error))
		return
	report_file.store_string(_make_report_markdown(note))
	var report_write_error := report_file.get_error()
	report_file.close()
	if report_write_error != OK:
		_remove_staging_bundle(staging_path)
		_show_save_error("Could not finish report.md (%s)." % error_string(report_write_error))
		return

	var diagnostics_file := FileAccess.open(staging_path.path_join("diagnostics.json"), FileAccess.WRITE)
	if diagnostics_file == null:
		var diagnostics_open_error := FileAccess.get_open_error()
		_remove_staging_bundle(staging_path)
		_show_save_error("Could not write diagnostics.json (%s)." % error_string(diagnostics_open_error))
		return
	diagnostics_file.store_string(JSON.stringify(_capture_snapshot, "\t") + "\n")
	var diagnostics_write_error := diagnostics_file.get_error()
	diagnostics_file.close()
	if diagnostics_write_error != OK:
		_remove_staging_bundle(staging_path)
		_show_save_error("Could not finish diagnostics.json (%s)." % error_string(diagnostics_write_error))
		return

	var publish_error := DirAccess.rename_absolute(staging_path, final_path)
	if publish_error != OK:
		_remove_staging_bundle(staging_path)
		_show_save_error("Could not publish the report folder (%s)." % error_string(publish_error))
		return

	if _diagnostics != null and _diagnostics.has_method("record_action"):
		_diagnostics.call("record_action", "debug_report_saved", {})
	_show_save_success(final_path)


func _make_unique_folder_name(parent_path: String) -> String:
	var date := Time.get_datetime_dict_from_system()
	var base_name := "%04d-%02d-%02d_%02d-%02d-%02d_%06d" % [
		int(date.year), int(date.month), int(date.day),
		int(date.hour), int(date.minute), int(date.second),
		Time.get_ticks_usec() % 1000000,
	]
	var candidate := base_name
	var suffix := 1
	while DirAccess.dir_exists_absolute(parent_path.path_join(candidate)) \
			or DirAccess.dir_exists_absolute(parent_path.path_join("." + candidate + ".staging")):
		candidate = "%s_%02d" % [base_name, suffix]
		suffix += 1
	return candidate


func _make_report_markdown(note: String) -> String:
	var captured_at := String(_capture_snapshot.get("captured_at_utc", "Not provided"))
	var body := note if not note.is_empty() else "No additional description provided."
	return "# Bug report\n\nCaptured (UTC): %s\n\n## Tester notes\n\n%s\n" % [captured_at, body]


func _show_save_error(message: String) -> void:
	_status_label.text = "%s\nYour report is still open. You can retry Save Report." % message


func _show_save_success(report_path: String) -> void:
	_status_label.text = "Report saved here:\n%s" % report_path
	_note_edit.editable = false
	_note_edit.focus_mode = Control.FOCUS_NONE
	_save_button.hide()
	_cancel_button.hide()
	_done_button.show()
	_dialog.trap_focus([_done_button])
	_done_button.grab_focus.call_deferred()


func _remove_staging_bundle(staging_path: String) -> void:
	for file_name: String in ["screenshot.png", "report.md", "diagnostics.json"]:
		var file_path := staging_path.path_join(file_name)
		if FileAccess.file_exists(file_path):
			DirAccess.remove_absolute(file_path)
	if DirAccess.dir_exists_absolute(staging_path):
		DirAccess.remove_absolute(staging_path)


func _close_report() -> void:
	if _capture_pending:
		_capture_pending = false
	_report_key_held = false
	if _dialog == null:
		_restore_report_state()
		return
	if _diagnostics != null and _diagnostics.has_method("record_action"):
		_diagnostics.call("record_action", "debug_report_closed", {})
	var old_dialog := _dialog
	var old_layer := _dialog_layer
	_dialog = null
	_dialog_layer = null
	if is_instance_valid(old_layer):
		old_layer.queue_free()
	elif is_instance_valid(old_dialog):
		old_dialog.queue_free()
	_restore_report_state()
	_capture_image = null
	_capture_snapshot.clear()
	_note_edit = null
	_status_label = null
	_save_button = null
	_cancel_button = null
	_done_button = null
	call_deferred("_restore_previous_focus")


func _restore_report_state() -> void:
	if _suspension_connected and is_inside_tree():
		var tree := get_tree()
		if tree.node_added.is_connected(_on_tree_node_added):
			tree.node_added.disconnect(_on_tree_node_added)
	_suspension_connected = false
	for saved: Dictionary in _suspended_input_nodes:
		var node_ref: WeakRef = saved.get("node")
		var node := node_ref.get_ref() as Node if node_ref != null else null
		if not is_instance_valid(node):
			continue
		node.set_process_input(bool(saved.get("input", false)))
		node.set_process_shortcut_input(bool(saved.get("shortcut", false)))
		node.set_process_unhandled_input(bool(saved.get("unhandled", false)))
		node.set_process_unhandled_key_input(bool(saved.get("unhandled_key", false)))
	_suspended_input_nodes.clear()
	for saved: Dictionary in _suppressed_inputs:
		var node_ref: WeakRef = saved.get("node")
		var node := node_ref.get_ref() as Node if node_ref != null else null
		if is_instance_valid(node) and node.has_method("set_gameplay_input_suppressed"):
			node.call("set_gameplay_input_suppressed", bool(saved.get("was_suppressed", false)))
	_suppressed_inputs.clear()
	if _pause_state_saved and is_inside_tree():
		get_tree().paused = _tree_was_paused
	_pause_state_saved = false
	Input.mouse_mode = _mouse_mode_before_report


func _restore_previous_focus() -> void:
	var viewport := get_viewport()
	var previous := _previous_focus.get_ref() as Control if _previous_focus != null else null
	_previous_focus = null
	if is_instance_valid(previous) and previous.is_inside_tree() \
		and previous.is_visible_in_tree() and previous.focus_mode != Control.FOCUS_NONE:
		previous.grab_focus()
	else:
		viewport.gui_release_focus()
