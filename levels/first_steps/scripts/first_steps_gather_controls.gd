class_name FirstStepsGatherControls
extends CanvasLayer

## Local prompts for asking Fern to gather and withdrawing accepted bin stock.
## ColonyWorld remains authoritative for every order, withdrawal, and delivery.

const CLEARING_CELL := Vector2i.ZERO
const SUPPLY_BIN := &"colony.supply_bin"
const FERN_RANGE_M := 4.0
const WITHDRAW_RANGE_M := 3.1
const ACTIVE_PHASES := [&"pending", &"outbound", &"working", &"delivering"]
const CANCELLABLE_PHASES := [&"pending", &"outbound", &"working"]
const PICK_UP_ACTION: StringName = &"pick_up"
const SAFE_AREA_SCRIPT := preload("res://ui/layout/safe_area.gd")
const BRANCH_WOOD: StringName = &"material.branch_wood"
const SUPPLY_BIN_DEFINITION: ColonyPlaceableDefinition = preload("res://features/colony/placeables/supply_bin.tres")

enum TouchAction { NONE, PRIMARY, WITHDRAW }

var runner: ParkourController
var world: ColonyWorld
var actor_id: StringName
var owner_actor_id: StringName
var worker_id: StringName
var home: Vector3
var withdraw_request: Callable
var gather_request: Callable
var cancel_request: Callable
var _panel: PanelContainer
var _label: Label
var _button: Button
var _withdraw_button: Button
var _hint: HudInputHint
var _layout_viewport: Viewport
var _job: Dictionary = {}
var _bin_id := &""
var _near_bin_id := &""
var _button_mode: StringName = &""
var _request_prefix := ""
var _sequence := 0
var _refresh_elapsed := 0.0
var _touch_index := -1
var _touch_action := TouchAction.NONE
var _menu_open := false
var _toast := ""
var _toast_time := 0.0
var _pending_remote_requests: Dictionary[StringName, Dictionary] = {}
var _resolved_remote_requests: Dictionary[StringName, bool] = {}


func configure(
		player: ParkourController, colony: ColonyWorld, player_id: StringName,
		fairy_id: StringName, perch: Vector3, withdraw: Callable = Callable(),
		gather: Callable = Callable(), cancel: Callable = Callable(),
		command_owner_id: StringName = &"") -> void:
	runner = player
	world = colony
	actor_id = player_id
	owner_actor_id = command_owner_id if not command_owner_id.is_empty() else player_id
	worker_id = fairy_id
	home = perch
	withdraw_request = withdraw
	gather_request = gather
	cancel_request = cancel
	_job = world.gather_job_for_worker(worker_id)
	world.gather_order_updated.connect(_on_order_updated)
	_refresh()


func _ready() -> void:
	layer = 22
	_request_prefix = Crypto.new().generate_random_bytes(8).hex_encode()
	_hint = HudInputHint.new()
	add_child(_hint)
	_panel = PaperStatusCard.new()
	_panel.name = "FernPrompt"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.position.y = 18.0
	_panel.hide()

	var content := VBoxContainer.new()
	content.name = "FernPromptContents"
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 8)
	_panel.add_child(content)
	_label = Label.new()
	_label.name = "FernStatus"
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 15)
	_label.add_theme_color_override("font_color", Color("#4f1939"))
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	content.add_child(_label)
	var action_row := HBoxContainer.new()
	action_row.name = "FernActionRow"
	action_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_child(action_row)
	_button = Button.new()
	_button.name = "FernOrderButton"
	_button.custom_minimum_size = Vector2(160, 48)
	_button.focus_mode = Control.FOCUS_ALL
	PaperStatusCard.style_action(_button, 14)
	_button.hide()
	_button.pressed.connect(_send_request)
	action_row.add_child(_button)
	_withdraw_button = Button.new()
	_withdraw_button.name = "FernWithdrawButton"
	_withdraw_button.custom_minimum_size = Vector2(160, 48)
	_withdraw_button.focus_mode = Control.FOCUS_ALL
	PaperStatusCard.style_action(_withdraw_button, 14)
	_withdraw_button.hide()
	_withdraw_button.pressed.connect(_send_withdrawal)
	action_row.add_child(_withdraw_button)
	_layout_viewport = get_viewport()
	if is_instance_valid(_layout_viewport):
		_layout_viewport.size_changed.connect(_layout)
	SAFE_AREA_SCRIPT.watch(self, _layout)
	_layout()


func _exit_tree() -> void:
	if is_instance_valid(_layout_viewport) and _layout_viewport.size_changed.is_connected(_layout):
		_layout_viewport.size_changed.disconnect(_layout)
	_layout_viewport = null


func _layout() -> void:
	if not is_inside_tree() or not is_instance_valid(_panel):
		return
	var viewport := get_viewport()
	var safe_bounds: Rect2 = SAFE_AREA_SCRIPT.view_bounds(viewport)
	var panel_width := minf(560.0, maxf(1.0, safe_bounds.size.x - 24.0))
	_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_panel.custom_minimum_size.x = panel_width
	_panel.size.x = panel_width
	_panel.position.x = safe_bounds.position.x + (safe_bounds.size.x - panel_width) * 0.5
	_panel.position.y = safe_bounds.position.y + 42.0


func _process(delta: float) -> void:
	_toast_time = maxf(_toast_time - delta, 0.0)
	_refresh_elapsed += delta
	if _refresh_elapsed >= 0.16:
		_refresh_elapsed = 0.0
		_refresh()


func _refresh() -> void:
	if _panel == null or not is_instance_valid(runner) or not is_instance_valid(world):
		return
	var fern_distance := runner.global_position.distance_to(home)
	var fern_near := fern_distance <= FERN_RANGE_M
	_bin_id = _closest_bin()
	_near_bin_id = _bin_id if _bin_id != &"" \
		and _bin_distance_squared(_bin_id) <= WITHDRAW_RANGE_M * WITHDRAW_RANGE_M else &""
	var near_bin := not _near_bin_id.is_empty()
	var can_show := not _menu_open and (fern_near or near_bin)
	_panel.visible = can_show
	if not can_show:
		_button.visible = false
		_withdraw_button.visible = false
		_button_mode = &""
		return

	var phase := StringName(str(_job.get("phase", "")))
	var has_active_job := phase in ACTIVE_PHASES
	var can_cancel := fern_near and phase in CANCELLABLE_PHASES and _owns_job()
	var returning := phase == &"cancelled" and world.world_clock_tick < int(_job.get("phase_end_tick", 0))
	var bin_count := world.get_bin_delivered_count(_near_bin_id) if near_bin else 0
	var can_withdraw := near_bin and bin_count > 0 and world.lookout_traveller_stage() == &"discovered"
	var traveller_stage := world.lookout_traveller_stage()
	var touch_controls := runner.touch_hud != null and runner.touch_hud.touch_visible
	var panel_width := _panel.custom_minimum_size.x
	var button_height := 52.0 if touch_controls else 48.0
	var button_width := minf(170.0, maxf(1.0, (panel_width - 52.0) * 0.5)) \
		if can_withdraw else minf(180.0, maxf(1.0, panel_width - 40.0))
	var button_size := Vector2(button_width, button_height)
	_button.custom_minimum_size = button_size
	_withdraw_button.custom_minimum_size = button_size
	_button.visible = false
	_button.disabled = false
	_withdraw_button.visible = can_withdraw
	_withdraw_button.disabled = _has_pending_mode(&"withdraw")
	_withdraw_button.text = "Waiting…" if _has_pending_mode(&"withdraw") \
		else _hint.mapped_caption("Withdraw 1 wood", PICK_UP_ACTION)
	_withdraw_button.tooltip_text = "Take one Branch Wood from Fern’s Supply Bin."
	_button_mode = &""
	var status := ""

	if can_cancel:
		_button_mode = &"cancel"
		_button.visible = true
		_button.text = _hint.caption("Cancel order", "H", "Left shoulder")
		_button.tooltip_text = "Cancel Fern’s active gathering order."
		status = _phase_caption(phase)
	elif has_active_job or returning:
		status = _phase_caption(phase) if has_active_job else "Fern · Returning to the perch"
	elif fern_near and not _bin_id.is_empty():
		var readiness := world.gather_order_readiness(actor_id, worker_id, _bin_id)
		if bool(readiness.get("ok", false)):
			_button_mode = &"gather"
			_button.visible = true
			var recovery := bool(readiness.get("recovery_delivery", false))
			_button.text = _hint.caption("Recover wood" if recovery else "Gather wood", "H", "Left shoulder")
			_button.tooltip_text = "Ask Fern to gather and deliver Branch Wood."
			status = "Fern · One-time recovery delivery" if recovery else "Fern · Gatherer · Ready to gather"
		else:
			status = "Withdraw Branch Wood from a Supply Bin before gathering again" \
				if bool(readiness.get("branch_wood_in_bin", false)) \
				else _readiness_caption(StringName(str(readiness.get("reason", ""))))
	elif near_bin:
		if bin_count <= 0:
			status = "Supply Bin · No Branch Wood to withdraw"
		elif traveller_stage == &"undiscovered":
			status = "Check in with the Lookout traveller first."
		elif can_withdraw:
			status = "Supply Bin · %d Branch Wood · Ready to withdraw%s" % [
				bin_count, _hint.for_device(" · Press E", " · Press West", "")
			]
		else:
			status = "The traveller is resting · the bench project is complete"
	else:
		if _bin_id.is_empty():
			status = _supply_bin_guidance()
		else:
			status = "Fern · Gatherer · Approach to give an order"

	if _button.visible and _has_pending_mode(_button_mode):
		_button.disabled = true
		_button.text = "Waiting for host…"
	if near_bin:
		var stock_status := "Supply Bin · %d Branch Wood" % bin_count \
			if bin_count > 0 else "Supply Bin · No Branch Wood stored"
		if can_withdraw:
			stock_status += _hint.for_device(" · Withdraw E", " · Withdraw West", "")
		if not status.begins_with("Supply Bin · %d Branch Wood" % bin_count):
			status = stock_status if status.is_empty() else "%s\n%s" % [status, stock_status]

	if _toast_time > 0.0:
		_label.text = _toast
	else:
		_label.text = status


func _supply_bin_guidance() -> String:
	var required := int(SUPPLY_BIN_DEFINITION.material_costs.get(BRANCH_WOOD, 0))
	var have := runner.inventory.get_quantity(BRANCH_WOOD) if runner.inventory != null else 0
	var missing := maxi(required - have, 0)
	var collect_step := ""
	if missing > 0:
		collect_step = "Gather %d Branch Wood at the clearing bundle, then " % missing
	var shortcut_count := runner.hotbar.slots.size() if runner.hotbar != null else 0
	var shortcut_hint := "1" if shortcut_count == 1 else "1–%d" % shortcut_count
	return "Fern · Gatherer · " + collect_step + _hint.for_device(
		"Open Gear and assign Branch Wood to a shortcut. Select it with %s, aim near Fern, then press F to place a Supply Bin." % shortcut_hint,
		"Open Gear and assign Branch Wood to a shortcut. Cycle the D-pad to select it, aim near Fern, then press North to place a Supply Bin.",
		"Open Gear and assign Branch Wood to a shortcut. Tap its slot, aim near Fern, then tap Build to place a Supply Bin.")


func _closest_bin() -> StringName:
	var closest := INF
	var object_id := &""
	for placement: Dictionary in world.placements_for_cell(CLEARING_CELL):
		if placement.get("definition_id", &"") != SUPPLY_BIN:
			continue
		var placed: Transform3D = placement.transform
		var distance := runner.global_position.distance_squared_to(placed.origin)
		if distance < closest:
			closest = distance
			object_id = StringName(placement.object_id)
	return object_id


func _bin_distance_squared(object_id: StringName) -> float:
	for placement: Dictionary in world.placements_for_cell(CLEARING_CELL):
		if placement.get("object_id", &"") == object_id:
			var placed: Transform3D = placement.transform
			return runner.global_position.distance_squared_to(placed.origin)
	return INF


func _phase_caption(phase: StringName) -> String:
	match phase:
		&"pending": return "Fern · Order accepted"
		&"outbound": return "Fern · Flying to the patch"
		&"working": return "Fern · Gathering wood"
		&"delivering": return "Fern · Carrying wood to the bin"
		&"cancelled": return "Fern · Returning to the perch"
		&"delivered": return "Fern · Wood delivered"
	return "Fern · Ready to gather"


func _readiness_caption(reason: StringName) -> String:
	match reason:
		&"patch_depleted": return "Fern · Branch Wood patch is empty; wait for regrowth"
		&"supply_bin_stock_available": return "Withdraw the Branch Wood already in a Supply Bin"
		&"lookout_traveller_not_ready": return "Check in with the Lookout traveller first"
		&"recovery_delivery_used": return "Fern · Her one recovery delivery has been used"
		&"recovery_delivery_reserved": return "Fern · Recovery wood is already on its way"
		&"branch_wood_already_available": return "You already have Branch Wood to use"
		&"required_unlock_missing": return "Reach Colony Craft level 2 first"
		&"insufficient_materials": return "Collect 2 River Pebbles before recovery"
		&"worker_busy": return "Fern is already carrying out an order"
		&"supply_bin_unavailable": return "Build a Supply Bin before giving this order"
		&"actor_out_of_range": return "Move closer to Fern to give this order"
	return "Fern · Not ready for a gathering order"


func _send_request() -> void:
	if not _button.is_visible_in_tree() or _button.disabled:
		return
	match _button_mode:
		&"cancel":
			_send_cancel()
		&"gather":
			_send_gather_order()


func _send_withdrawal() -> void:
	if _near_bin_id.is_empty() or _has_pending_mode(&"withdraw"):
		return
	_sequence += 1
	var request := StringName("%s-withdraw-%d" % [_request_prefix, _sequence])
	var result: Dictionary
	if withdraw_request.is_valid():
		result = withdraw_request.call(request, _near_bin_id)
	else:
		result = world.request_withdraw_fern_wood(actor_id, request, _near_bin_id)
	if bool(result.get("pending", false)):
		_remember_pending_request(request, &"withdraw")
	_finish_withdrawal(result)
	_refresh()


func _finish_withdrawal(result: Dictionary) -> void:
	if bool(result.get("pending", false)):
		_toast = "Waiting for the Valley host…"
		_toast_time = 30.0
	elif bool(result.get("ok", false)):
		_toast = "1 Branch Wood added to your pack." if not bool(result.get("replayed", false)) \
			else "This Branch Wood withdrawal was already processed."
		_toast_time = 2.8
	else:
		_toast = _result_reason_text(result)
		_toast_time = 3.0


func _send_gather_order() -> void:
	if _bin_id.is_empty():
		return
	_sequence += 1
	var request := StringName("%s-%d" % [_request_prefix, _sequence])
	if gather_request.is_valid():
		var remote_result: Dictionary = gather_request.call(request, worker_id, _bin_id)
		if bool(remote_result.get("pending", false)):
			_remember_pending_request(request, &"gather")
		_finish_gather_order(remote_result)
	else:
		var local_result := world.request_gather_order(actor_id, request, worker_id, _bin_id)
		_finish_gather_order(local_result)


func _finish_gather_order(result: Variant) -> void:
	if result is Dictionary and bool(result.get("pending", false)):
		_toast = "Waiting for the Valley host…"
		_toast_time = 30.0
	elif (result is ColonyGatherJobResult and result.ok) \
			or (result is Dictionary and bool(result.get("ok", false))):
		var recovery_delivery: bool = result.recovery_delivery if result is ColonyGatherJobResult \
			else bool(result.get("recovery_delivery", false))
		var replayed: bool = result.replayed if result is ColonyGatherJobResult else bool(result.get("replayed", false))
		_toast = "Fern has started her one-time recovery delivery." \
			if recovery_delivery else "Fern accepted the gathering order."
		if replayed:
			_toast = "Fern already has this gathering order."
		_toast_time = 2.8
	else:
		_toast = _result_reason_text(result)
		_toast_time = 3.0
	_refresh()


func _send_cancel() -> void:
	if not _owns_job():
		return
	var job_id := StringName(str(_job.get("job_id", "")))
	if job_id.is_empty():
		return
	_sequence += 1
	var request := StringName("%s-cancel-%d" % [_request_prefix, _sequence])
	if cancel_request.is_valid():
		var remote_result: Dictionary = cancel_request.call(request, job_id)
		if bool(remote_result.get("pending", false)):
			_remember_pending_request(request, &"cancel")
		_finish_cancel_job(remote_result)
	else:
		var local_result := world.request_cancel_job(actor_id, request, job_id)
		_finish_cancel_job(local_result)


func _finish_cancel_job(result: Variant) -> void:
	if result is Dictionary and bool(result.get("pending", false)):
		_toast = "Waiting for the Valley host…"
		_toast_time = 30.0
	elif result is ColonyGatherJobResult and not result.ok:
		_toast = _result_reason_text(result)
		_toast_time = 3.0
	elif result is Dictionary:
		if bool(result.get("ok", false)):
			var record: Dictionary = result.get("record", {})
			_toast = "Order cancelled · Fern is returning to her perch." \
				if StringName(str(record.get("phase", ""))) == &"cancelled" \
				else "Fern’s order was updated."
			_toast_time = 3.0
		else:
			_toast = _result_reason_text(result)
			_toast_time = 3.0
	elif result is ColonyGatherJobResult and result.ok:
		var record: Dictionary = result.record
		_toast = "Order cancelled · Fern is returning to her perch." \
			if StringName(str(record.get("phase", ""))) == &"cancelled" \
			else "Fern’s order was updated."
		_toast_time = 3.0
	elif not result is ColonyGatherJobResult:
		_toast = _reason_text(&"request_invalid")
		_toast_time = 3.0
	_refresh()


## Resolve one pending LAN command. The result is presentation-only; state
## arrives through the replica patch and the command is never resubmitted.
func resolve_remote_result(request_id: StringName, result: Dictionary) -> bool:
	var key := _request_key(request_id)
	if _resolved_remote_requests.has(key):
		return true
	if not _pending_remote_requests.has(key):
		return false
	var pending: Dictionary = _pending_remote_requests[key]
	_pending_remote_requests.erase(key)
	_remember_resolved_request(key)
	match StringName(str(pending.get("mode", ""))):
		&"withdraw": _finish_withdrawal(result)
		&"gather": _finish_gather_order(result)
		&"cancel": _finish_cancel_job(result)
		_: return false
	return true


## Present a live accepted delivery once; restored orders arrive through state
## application and never call this cue.
func show_delivery_notice(count: int, recovery: bool = false) -> void:
	var quantity := maxi(count, 1)
	_toast = "Fern made her one-time delivery: %d Branch Wood to the Supply Bin." % quantity \
		if recovery else "Fern delivered %d Branch Wood to the Supply Bin." % quantity
	_toast_time = 4.5
	_refresh()


func _remember_pending_request(request_id: StringName, mode: StringName) -> void:
	_pending_remote_requests[_request_key(request_id)] = {"mode": mode}


func _remember_resolved_request(key: StringName) -> void:
	_resolved_remote_requests[key] = true
	while _resolved_remote_requests.size() > 128:
		_resolved_remote_requests.erase(_resolved_remote_requests.keys()[0])


func _request_key(request_id: StringName) -> StringName:
	return StringName(String(request_id).replace("/", "-").replace(":", "-"))


func _has_pending_mode(mode: StringName) -> bool:
	for request: Dictionary in _pending_remote_requests.values():
		if StringName(str(request.get("mode", ""))) == mode:
			return true
	return false


func _owns_job() -> bool:
	return not owner_actor_id.is_empty() and StringName(str(_job.get("actor_id", ""))) == owner_actor_id


func _result_reason_text(result: Variant) -> String:
	var reason := &"request_invalid"
	var supplied_text := ""
	if result is ColonyGatherJobResult:
		reason = result.reason
		supplied_text = result.reason_text
	elif result is Dictionary:
		reason = StringName(str(result.get("reason", "request_invalid")))
		supplied_text = String(result.get("reason_text", ""))
	if reason == &"patch_depleted":
		supplied_text = "The Branch Wood patch is empty; wait for it to regrow."
	return supplied_text if not supplied_text.is_empty() else _reason_text(reason)


func _reason_text(reason: StringName) -> String:
	match reason:
		&"lookout_traveller_not_ready": return "Check in with the Lookout traveller first."
		&"supply_bin_empty": return "Fern has not delivered any wood to this bin yet."
		&"supply_bin_out_of_reach": return "Move closer to the Supply Bin."
		&"inventory_full": return "Make room in your pack before withdrawing wood."
		&"patch_depleted": return "The Branch Wood patch is empty; wait for it to regrow."
		&"worker_busy": return "Fern is already carrying out an order."
		&"recovery_delivery_used": return "Fern has already made her one recovery delivery."
		&"recovery_delivery_reserved": return "Fern is already bringing the recovery wood."
		&"actor_out_of_range": return "Move closer to Fern to give or cancel an order."
		&"job_not_found": return "Fern’s order is no longer active. Ask her to gather again."
		&"job_not_owned": return "Only the player who asked Fern can cancel this order."
		&"job_not_cancellable": return "Fern has started the delivery; this order can’t be cancelled now."
		&"supply_bin_unavailable": return "Build a Supply Bin before asking Fern to gather."
		&"worker_unavailable": return "Fern is unavailable. Try again when she returns to her perch."
		&"inventory_commit_failed", &"inventory_full": return "Make room in your pack before withdrawing wood."
		&"request_id_reused": return "That request was already used. Try the action again."
		&"transaction_in_progress": return "The Valley is finishing another action. Try again in a moment."
		&"save_failed": return "The Valley couldn’t save that action. Try again."
		&"peer_unauthorized", &"actor_unregistered": return "Reconnect to the Valley host before trying again."
	return "Fern couldn't complete that request."


func _on_order_updated(record: Dictionary) -> void:
	if record.get("worker_id", &"") != worker_id:
		return
	_job = record
	_refresh()


func _input(event: InputEvent) -> void:
	if _button == null or _withdraw_button == null:
		return
	var primary_available := _button.is_visible_in_tree() and not _button.disabled
	var withdraw_available := _withdraw_button.is_visible_in_tree() and not _withdraw_button.disabled
	if not primary_available and not withdraw_available:
		return
	if withdraw_available and event.is_action_pressed(PICK_UP_ACTION) \
			and not (event is InputEventKey and (event as InputEventKey).echo):
		get_viewport().set_input_as_handled()
		_send_withdrawal()
		return
	var keyboard_order: bool = event is InputEventKey and event.pressed and not event.echo \
		and event.physical_keycode == KEY_H and not (event.alt_pressed or event.ctrl_pressed or event.meta_pressed)
	var controller_order: bool = event is InputEventJoypadButton and event.pressed \
		and event.button_index == JOY_BUTTON_LEFT_SHOULDER
	if primary_available and (keyboard_order or controller_order):
		get_viewport().set_input_as_handled()
		_send_request()


func handle_touch(event: InputEvent) -> bool:
	if event is InputEventScreenDrag:
		return event.index == _touch_index
	if not event is InputEventScreenTouch:
		return false
	var touch := event as InputEventScreenTouch
	var action_at_touch := _touch_action_at(touch.position)
	if touch.index == _touch_index:
		if not touch.pressed or touch.canceled:
			var activated_action := _touch_action
			_touch_index = -1
			_touch_action = TouchAction.NONE
			if action_at_touch == activated_action and not touch.canceled:
				_dispatch_touch_action(activated_action)
		return true
	if touch.pressed and _touch_index < 0 and action_at_touch != TouchAction.NONE:
		_touch_index = touch.index
		_touch_action = action_at_touch
		return true
	return false


func _touch_action_at(point: Vector2) -> int:
	if _button != null and _button.is_visible_in_tree() and not _button.disabled \
			and _button.get_global_rect().has_point(point):
		return TouchAction.PRIMARY
	if _withdraw_button != null and _withdraw_button.is_visible_in_tree() \
			and not _withdraw_button.disabled and _withdraw_button.get_global_rect().has_point(point):
		return TouchAction.WITHDRAW
	return TouchAction.NONE


func _dispatch_touch_action(action: int) -> void:
	if action == TouchAction.PRIMARY:
		_send_request()
	elif action == TouchAction.WITHDRAW:
		_send_withdrawal()


func set_menu_open(open: bool) -> void:
	_menu_open = open
	cancel_active_touches()
	_refresh()


func cancel_active_touches() -> void:
	_touch_index = -1
	_touch_action = TouchAction.NONE
