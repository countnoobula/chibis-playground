extends SceneTree

## Run the host and guest as separate game processes with the same evidence directory.
const TITLE := "res://ui/menu/main_menu.tscn"
const VALLEY := "res://levels/first_steps/first_steps_valley.tscn"
const PEBBLE := &"material.river_pebble"
const PEBBLE_DEFINITION: ItemDefinition = preload("res://features/items/inventory/river_pebble.tres")
const WOOD := &"material.branch_wood"
const SEED := &"seed.birch"
const HOST_PLAYER := &"local_player"
const FERN := &"fern"

var _folder: String
var _lan: Node
var _failures := 0
var _project := false


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	_project = "--lan-project" in args
	_folder = OS.get_environment("CHIBI_LAN_TEST_DIR")
	_lan = root.get_node_or_null("ColonyLan")
	if _folder.is_empty() or _lan == null:
		printerr("Set CHIBI_LAN_TEST_DIR and ensure the ColonyLan autoload is registered.")
		quit(1)
		return
	ProjectSettings.set_setting("chibi/colony/save_path_override", _folder.path_join("host.save"))
	ProjectSettings.set_setting("chibi/lan/port", 24791)
	_lan.set("identity_path_override", _folder.path_join("guest-identity.bin") \
		if "--lan-guest" in args else _folder.path_join("host-identity.bin"))
	if "--lan-guest" in args:
		await _run_guest()
	else:
		await _run_host()
	print("FIRST_STEPS_LAN failures=%d" % _failures)
	quit(0 if _failures == 0 else 1)


func _run_host() -> void:
	var level := await _open_valley()
	if not _expect(level != null and _lan.call("is_host"), "ordinary Play opens the Valley and starts ENet automatically"):
		return
	var host_clearing := level.get_streamed_chunk(Vector2i.ZERO)
	_expect(host_clearing != null, "the host's normal Valley route has streamed the clearing")
	_check_local_pip(host_clearing, "host")
	_mark("host-ready")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-collected")), 45),
		"the guest can collect from the host world"):
		return
	var runner := level.get_node("ChibiRunner") as ParkourController
	_expect(runner.inventory.get_quantity(PEBBLE) == 0
		and level.colony_session.world.progression_snapshot(HOST_PLAYER).xp == 0,
		"the host inventory and XP stay private")
	_expect(not level.find_children("LanAvatar*", "", true, false).is_empty(), "the host sees a remote Chibi")
	await _verify_local_expressions(level, runner, "host")
	_mark("host-observed")
	if _project and not await _host_builds_with_guest(level, runner):
		return
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-finished")), 45),
		"the guest can rejoin after leaving"):
		return
	_expect(is_instance_valid(level.colony_session.world) and _lan.call("is_host"),
		"the original Valley session continues after the guest leaves")
	_mark("host-finished")
	if not _project:
		return
	change_scene_to_file(TITLE)
	await scene_changed
	level = await _open_valley()
	if not _expect(level != null and _lan.call("is_host"), "Play reopens the same host save"):
		return
	var reopened := level.colony_session.world
	_expect(reopened.lookout_traveller_stage() == &"resting"
		and reopened.progression_snapshot(HOST_PLAYER).xp == 34
		and reopened.progression_snapshot(HOST_PLAYER).unlocked_ids.has(&"colony.trail_bench"),
		"the shared rest stage, host XP, and personal Trail Bench unlock persist after save reopen")


func _run_guest() -> void:
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("host-ready")), 45), "the host is ready"):
		return
	if not await _join():
		return
	var level := await _open_valley()
	if not _expect(level != null and _lan.call("is_guest"), "Join by IP opens the existing host world"):
		return
	var snapshot: Dictionary = _lan.call("guest_snapshot")
	_expect(snapshot.get("cells", {}).has(Vector2i(0, -1)),
		"the guest snapshot includes the Lookout from the Valley spawn")
	var runner := level.get_node("ChibiRunner") as ParkourController
	var accepted_pickups: Array[Dictionary] = []
	runner.inventory.item_accepted.connect(func(item_id: StringName, count: int) -> void:
		accepted_pickups.append({"item_id": item_id, "count": count}))
	var replica_signals := {"inventory": 0, "hotbar": 0, "selection": 0}
	runner.inventory.changed.connect(func() -> void: replica_signals.inventory += 1)
	runner.hotbar.changed.connect(func() -> void: replica_signals.hotbar += 1)
	runner.hotbar.selection_changed.connect(func(_slot: int, _item_id: StringName) -> void:
		replica_signals.selection += 1)
	var repeated_snapshot: Dictionary = _lan.call("guest_snapshot")
	var applied_identical_snapshot := level.colony_session.world.apply_readonly_replica_state(repeated_snapshot)
	_expect(applied_identical_snapshot and accepted_pickups.is_empty()
		and replica_signals.inventory == 0 and replica_signals.hotbar == 0 and replica_signals.selection == 0,
		"an identical reconnect snapshot does not announce a pickup or refresh unchanged Gear state")
	_expect(await _until(func() -> bool: return not level.find_children("LanAvatar*", "", true, false).is_empty(), 8),
		"the guest sees the host Chibi")
	await _verify_local_expressions(level, runner, "guest")
	_expect(await level.ensure_streamed_cell_ready(Vector2i.ZERO), "the guest clearing streams before gathering")
	_check_local_pip(level.get_streamed_chunk(Vector2i.ZERO), "guest")
	runner.reset_for_respawn(Vector3(32.4, 4.53, 16.0))
	runner.touch_hud.set_touch_visible(true)
	var pickup_button := runner.touch_hud.get_node("HUDRoot/TouchRoot/Pickup") as Control
	_expect(await _until(func() -> bool: return pickup_button.visible, 8),
		"the landscape touch pickup cue appears only while a source is reachable")
	_expect(pickup_button.get("item_icon") == PEBBLE_DEFINITION.icon
		and pickup_button.get("accessibility_name") == "Pick up River Pebble"
		and float(pickup_button.get("hit_padding")) >= 12.0,
		"the touch cue keeps the source icon, spoken item action, and forgiving hit area")
	var pickup_feedback := runner.touch_hud.find_child("PickupFeedback", true, false) as Control
	var pickup_feedback_card := pickup_feedback.find_child("PickupFeedbackCard", true, false) as Control
	var pickup_feedback_text := pickup_feedback.find_child("PickupFeedbackText", true, false) as Label
	var pickup_hint := pickup_feedback.get_node("PickupInputHint") as HudInputHint
	runner.touch_hud.set_touch_visible(false)
	await process_frame
	_expect(pickup_feedback_card.visible and "E" in pickup_feedback_text.text,
		"desktop reach feedback names the mapped pickup key")
	var controller_activity := InputEventJoypadButton.new()
	controller_activity.button_index = JOY_BUTTON_X
	controller_activity.pressed = true
	pickup_hint._input(controller_activity)
	_expect(pickup_feedback_card.visible and "West" in pickup_feedback_text.text,
		"gamepad reach feedback changes to the mapped pickup button")
	runner.touch_hud.set_touch_visible(true)
	await create_timer(2.0).timeout
	runner.chibi_input.trigger_touch_pickup()
	var pickup_applied := func() -> bool:
		return runner.inventory.get_quantity(PEBBLE) == 3 and accepted_pickups.size() == 1
	if not _expect(await _until(pickup_applied, 10),
		"the guest's normal pickup travels through ENet and uses the host inventory"):
		return
	_expect(accepted_pickups[0].item_id == PEBBLE and accepted_pickups[0].count == 3,
		"the guest receives one item/count cue after the fresh host receipt")
	var session := level.colony_session
	var resolved_pickups: Dictionary = session.get("_resolved_pickup_requests")
	if not resolved_pickups.is_empty():
		var duplicate_id := StringName(str(resolved_pickups.keys()[0]))
		session.call("_on_lan_result", duplicate_id, {"ok": true, "item_id": PEBBLE,
			"accepted_count": 3, "source_id": &"first_steps.clearing.river_pebble_01"})
	var pending_pickups: Dictionary = session.get("_pending_pickups")
	pending_pickups[&"replayed-pickup-check"] = &"first_steps.clearing.river_pebble_01"
	session.call("_on_lan_result", &"replayed-pickup-check", {"ok": true, "replayed": true,
		"item_id": PEBBLE, "accepted_count": 3, "source_id": &"first_steps.clearing.river_pebble_01"})
	_expect(accepted_pickups.size() == 1,
		"duplicate and replayed pickup receipts never repeat the guest carry cue")
	pending_pickups[&"full-pickup-check"] = &"first_steps.clearing.river_pebble_01"
	session.call("_on_lan_result", &"full-pickup-check", {"ok": false, "reason": &"inventory_full"})
	_expect(pickup_feedback_text != null and pickup_feedback_text.text == "Pack full"
		and accepted_pickups.size() == 1,
		"a host full-pack rejection explains the block without showing a false acceptance")
	_expect(level.colony_session.world.progression_snapshot(HOST_PLAYER).xp == 4, "the guest receives their own gather XP")
	_expect(runner.hotbar.assign(0, PEBBLE), "the guest can assign the gathered pebble")
	var assigned := func() -> bool:
		var shared: Dictionary = _lan.call("guest_snapshot")
		var slots: Array = shared.get("player", {}).get("hotbar", {}).get("slots", [])
		return not slots.is_empty() and slots[0] == PEBBLE
	_expect(await _until(assigned, 8), "the shortcut was accepted and echoed by the host")
	var sixth_slot_quantity := runner.inventory.get_quantity(PEBBLE)
	_expect(runner.hotbar.assign(5, PEBBLE) and runner.hotbar.select(5),
		"the guest can assign and select the sixth shortcut")
	var sixth_assigned := func() -> bool:
		var shared: Dictionary = _lan.call("guest_snapshot")
		var saved_hotbar: Dictionary = shared.get("player", {}).get("hotbar", {})
		var slots: Array = saved_hotbar.get("slots", [])
		return slots.size() == PlayerHotbar.SLOT_COUNT and slots[5] == PEBBLE \
			and int(saved_hotbar.get("selected_slot", -1)) == 5
	_expect(await _until(sixth_assigned, 8),
		"the host accepts and saves the guest's sixth-slot assignment and selection")
	_expect(runner.hotbar.clear(5), "the guest can explicitly clear the sixth shortcut")
	var sixth_cleared := func() -> bool:
		var shared: Dictionary = _lan.call("guest_snapshot")
		var saved_hotbar: Dictionary = shared.get("player", {}).get("hotbar", {})
		var slots: Array = saved_hotbar.get("slots", [])
		return slots.size() == PlayerHotbar.SLOT_COUNT and str(slots[5]).is_empty() \
			and int(saved_hotbar.get("selected_slot", -1)) == 5
	_expect(await _until(sixth_cleared, 8)
		and runner.inventory.get_quantity(PEBBLE) == sixth_slot_quantity,
		"clearing the sixth shortcut is host-authoritative and does not consume the guest item")
	_expect(runner.hotbar.assign(5, PEBBLE), "the guest can reassign the sixth shortcut before reconnect")
	_expect(await _until(sixth_assigned, 8), "the host saves the reassigned sixth shortcut for reconnect")
	_mark("guest-collected")
	_expect(await _until(func() -> bool: return FileAccess.file_exists(_file("host-observed")), 10),
		"the host saw a guest and retained its separate inventory")
	if _project and not await _guest_helps_at_lookout(level, runner):
		return
	change_scene_to_file(TITLE)
	await scene_changed
	if not await _join():
		return
	level = await _open_valley()
	if not _expect(level != null, "the guest Valley opens again"):
		return
	runner = level.get_node("ChibiRunner") as ParkourController
	_expect(runner.inventory.get_quantity(PEBBLE) == 3
		and level.colony_session.world.progression_snapshot(HOST_PLAYER).xp == 4
		and runner.hotbar.slots.size() == PlayerHotbar.SLOT_COUNT
		and runner.hotbar.slots[0] == PEBBLE and runner.hotbar.slots[5] == PEBBLE
		and runner.hotbar.selected_slot == 5,
		"reconnect restores the guest's private inventory, six shortcuts, and sixth-slot selection")
	if _project:
		var rejoined_world: ColonyWorld = level.colony_session.world
		_expect(rejoined_world.lookout_traveller_stage() == &"resting"
			and runner.inventory.get_quantity(WOOD) == 1, "reconnect restores the shared project and the guest's private wood")
		var rejoined_progression := rejoined_world.progression_snapshot(HOST_PLAYER)
		var rejoined_bench_preview := rejoined_world.preview_placement(HOST_PLAYER, PEBBLE,
			Vector3(22.0, 5.42, -50.0))
		_expect(rejoined_progression.xp == 4
			and not rejoined_progression.unlocked_ids.has(&"colony.trail_bench")
			and not rejoined_bench_preview.ok
			and rejoined_bench_preview.reason == &"required_unlock_missing",
			"reconnect keeps the guest's Trail Bench locked at four personal XP")
		await level.ensure_streamed_cell_ready(Vector2i.ZERO)
		var rejoined_clearing_ready: Callable = func() -> bool:
			return level.colony_session.world.gather_worker_patch_stock(FERN) == 3
		if not _expect(await _until(rejoined_clearing_ready, 8), "the rejoining guest receives the scoped clearing state"):
			return
		var rejoined_job := rejoined_world.gather_job_for_worker(FERN)
		var rejoined_bin_id := _supply_bin_id(rejoined_world)
		_expect(StringName(str(rejoined_job.get("phase", ""))) == &"delivered"
			and bool(rejoined_job.get("delivery_applied", false))
			and StringName(str(rejoined_job.get("actor_id", ""))) == StringName(str(_lan.get("guest_actor_id")))
			and rejoined_world.get_bin_delivered_count(rejoined_bin_id) == 2
			and rejoined_world.gather_worker_patch_stock(FERN) == 3,
			"reconnect restores the same delivered job, remaining bin stock, and host-owned patch stock")
		await process_frame
		var rejoined_view: Node = level.colony_session.get("_worker_view")
		_expect(is_instance_valid(rejoined_view)
			and StringName(str(rejoined_view.get("_last_deposit_cue_job_id"))).is_empty(),
			"a terminal order in the rejoin snapshot does not replay Fern's deposit cue")
	_lan.call("stop")
	_mark("guest-finished")
	_expect(await _until(func() -> bool: return FileAccess.file_exists(_file("host-finished")), 10),
		"the host continued solo after guest disconnect")


func _host_builds_with_guest(level: FirstStepsValleyController, runner: ParkourController) -> bool:
	var world := level.colony_session.world
	runner.reset_for_respawn(Vector3(32.0, 4.42, 15.0))
	await create_timer(0.25).timeout
	var planted := world.request_placement(HOST_PLAYER, &"lan-host-tree", SEED,
		Vector3(31.5, 0.0, 18.5), runner.inventory.revision)
	runner.reset_for_respawn(Vector3(33.65, 4.68, 17.3))
	await create_timer(0.25).timeout
	runner.chibi_input.trigger_touch_pickup()
	await create_timer(0.2).timeout
	runner.reset_for_respawn(Vector3(34.25, 4.79, 15.5))
	await create_timer(0.25).timeout
	var bin := world.request_placement(HOST_PLAYER, &"lan-host-bin", WOOD,
		Vector3(34.25, 0.0, 18.75), runner.inventory.revision)
	if not _expect(planted.ok and bin.ok and world.progression_snapshot(HOST_PLAYER).xp == 20,
		"the host unlocks the Trail Bench through the ordinary build rules"):
		return false
	var bin_id := StringName(bin.record.object_id)
	var pickup_feedback := runner.touch_hud.find_child("PickupFeedback", true, false) as Control
	var first_gear_hint := pickup_feedback.find_child("PickupContextHint", true, false) as Label \
		if is_instance_valid(pickup_feedback) else null
	if not _expect(is_instance_valid(first_gear_hint) and first_gear_hint.visible
		and "Gear" in first_gear_hint.text,
		"the first local Branch Wood pickup adds its one-time Gear hint"):
		return false
	_mark("host-bin-ready")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-order-started")), 25),
		"the guest can start Fern's normal prompt order"):
		return false
	runner.reset_for_respawn(Vector3(37.1, 5.43, 17.6))
	await create_timer(0.25).timeout
	var host_controls: Node = level.colony_session.get("_gather_controls")
	if is_instance_valid(host_controls):
		host_controls.call("_refresh")
	if not _expect(is_instance_valid(host_controls)
		and StringName(str(host_controls.get("_button_mode"))) != &"cancel",
		"the non-owning host sees no cancel action for the guest's order"):
		return false
	_mark("host-checked-no-cancel")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-order-cancelled")), 15),
		"the guest can cancel Fern's outbound order"):
		return false
	var cancelled_job := world.gather_job_for_worker(FERN)
	var source_id := StringName(str(cancelled_job.get("source_id", "")))
	var first_bin_id := _supply_bin_id(world)
	if not _expect(StringName(str(cancelled_job.get("phase", ""))) == &"cancelled"
		and StringName(str(cancelled_job.get("job_id", ""))) == StringName(_read_marker("guest-order-cancelled"))
		and world.source_remaining_count(source_id) == 6
		and world.get_bin_delivered_count(first_bin_id) == 0,
		"cancelling before work preserves the exact patch stock and bin count"):
		return false
	_mark("host-observed-cancel")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-order-finished")), 30),
		"the guest retries and Fern completes one delivery"):
		return false
	var delivered_job := world.gather_job_for_worker(FERN)
	if not _expect(StringName(str(delivered_job.get("phase", ""))) == &"delivered"
		and StringName(str(delivered_job.get("job_id", ""))) == StringName(_read_marker("guest-order-finished"))
		and bool(delivered_job.get("delivery_applied", false))
		and world.get_bin_delivered_count(first_bin_id) == 3
		and world.source_remaining_count(source_id) == 3
		and str(delivered_job.get("actor_id", "")).begins_with("guest:"),
		"the host stores the guest-owned retry and applies exactly one batch"):
		return false
	_mark("host-order-finished")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-helped")), 25)
		and world.lookout_traveller_stage() == &"discovered"
		and world.get_bin_delivered_count(first_bin_id) == 2,
		"the guest discovers the traveller and takes wood from the shared host bin"):
		return false
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-at-oak")), 12),
		"the guest returns to the oak for the shared ending"):
		return false
	var rock_position := Vector3(48.5, 6.0, -20.5)
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	rock_position.y = terrain.data.get_height(rock_position) + 0.08
	runner.reset_for_respawn(rock_position)
	await create_timer(0.25).timeout
	runner.chibi_input.trigger_touch_pickup()
	await create_timer(0.2).timeout
	runner.reset_for_respawn(Vector3(22.0, 5.42, -50.0))
	await create_timer(0.25).timeout
	var result := level.colony_session.build_lookout_bench()
	if not _expect(result.ok and world.lookout_traveller_stage() == &"resting"
		and world.progression_snapshot(HOST_PLAYER).xp == 34
		and world.progression_snapshot(HOST_PLAYER).unlocked_ids.has(&"colony.trail_bench"),
		"the host completes the shared project, reaches 34 XP, and keeps the personal unlock"):
		return false
	var guest_actor_id := _remote_player_id(world)
	var guest_progression := world.progression_snapshot(guest_actor_id)
	var guest_bench_preview := world.preview_placement(guest_actor_id, PEBBLE, Vector3(22.0, 5.42, -50.0))
	return _expect(not guest_actor_id.is_empty() and guest_progression.xp == 4
		and not guest_progression.unlocked_ids.has(&"colony.trail_bench")
		and not guest_bench_preview.ok and guest_bench_preview.reason == &"required_unlock_missing",
		"at host 34 XP, authority keeps the guest's four-XP Trail Bench locked")


func _guest_helps_at_lookout(level: FirstStepsValleyController, runner: ParkourController) -> bool:
	var world := level.colony_session.world
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("host-bin-ready")), 15),
		"the host's Supply Bin is ready"):
		return false
	runner.reset_for_respawn(Vector3(37.1, 5.43, 17.6))
	if not _expect(await level.ensure_streamed_cell_ready(Vector2i.ZERO),
		"the guest clearing streams before ordering Fern"):
		return false
	await create_timer(3.5).timeout
	var session := level.colony_session
	var controls: Node = session.get("_gather_controls")
	var scoped_clearing_ready: Callable = func() -> bool:
		return world.gather_worker_patch_stock(FERN) == 6 and not _supply_bin_id(world).is_empty()
	if not _expect(await _until(scoped_clearing_ready, 10),
		"the scoped clearing snapshot includes Fern's host-owned patch stock"):
		return false
	var bin_id := _supply_bin_id(world)
	if is_instance_valid(controls):
		controls.call("_refresh")
	if not _expect(is_instance_valid(controls)
		and StringName(str(controls.get("_button_mode"))) == &"gather"
		and is_instance_valid(controls.get("_button"))
		and bool((controls.get("_button") as Button).visible)
		and world.gather_worker_patch_stock(FERN) == 6,
		"the guest's normal Fern prompt is ready from host-owned patch stock"):
		return false
	await _push_key_action(KEY_H)
	var guest_order_started: Callable = func() -> bool:
		var job := world.gather_job_for_worker(FERN)
		return StringName(str(job.get("phase", ""))) in [&"outbound", &"working"]
	if not _expect(await _until(guest_order_started, 8), "the guest starts a host-authorized Fern order"):
		return false
	var outbound_job := world.gather_job_for_worker(FERN)
	var guest_actor_id := StringName(str(_lan.get("guest_actor_id")))
	if not _expect(StringName(str(outbound_job.get("actor_id", ""))) == guest_actor_id,
		"Fern's job records the negotiated guest identity, not the local replica alias"):
		return false
	_mark("guest-order-started")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("host-checked-no-cancel")), 8),
		"the host checks cancellation ownership while Fern is outbound"):
		return false
	controls.call("_refresh")
	if not _expect(StringName(str(controls.get("_button_mode"))) == &"cancel",
		"the owning guest can cancel Fern's outbound order"):
		return false
	await _push_key_action(KEY_H)
	var guest_cancelled: Callable = func() -> bool:
		return StringName(str(world.gather_job_for_worker(FERN).get("phase", ""))) == &"cancelled"
	if not _expect(await _until(guest_cancelled, 8), "the guest cancellation is accepted by the host"):
		return false
	var cancel_feedback_received: Callable = func() -> bool:
		return "cancel" in str(controls.get("_toast")).to_lower()
	if not _expect(await _until(cancel_feedback_received, 3),
		"the accepted cancellation reports that Fern is returning"):
		return false
	var cancelled_job := world.gather_job_for_worker(FERN)
	if not _expect(world.gather_worker_patch_stock(FERN) == 6
		and world.get_bin_delivered_count(bin_id) == 0
		and StringName(str(cancelled_job.get("actor_id", ""))) == guest_actor_id
		and "cancel" in str(controls.get("_toast")).to_lower(),
		"the cancelled guest job leaves host stock untouched and retains its authenticated owner"):
		return false
	_mark("guest-order-cancelled", String(cancelled_job.get("job_id", "")))
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("host-observed-cancel")), 8),
		"the host observes the same cancelled job and unchanged patch stock"):
		return false
	var fern_ready_after_cancel: Callable = func() -> bool:
		controls.call("_refresh")
		return StringName(str(world.gather_job_for_worker(FERN).get("phase", ""))) == &"cancelled" \
			and StringName(str(controls.get("_button_mode"))) == &"gather"
	if not _expect(await _until(fern_ready_after_cancel, 10),
		"Fern returns to her perch and becomes ready for a retry"):
		return false
	await _push_key_action(KEY_H)
	var retry_delivered: Callable = func() -> bool:
		var job := world.gather_job_for_worker(FERN)
		return StringName(str(job.get("phase", ""))) == &"delivered" \
			and world.get_bin_delivered_count(bin_id) == 3
	if not _expect(await _until(retry_delivered, 20), "Fern completes the guest's retry in the shared host world"):
		return false
	var delivered_job := world.gather_job_for_worker(FERN)
	if not _expect(bool(delivered_job.get("delivery_applied", false))
		and world.gather_worker_patch_stock(FERN) == 3
		and StringName(str(delivered_job.get("actor_id", ""))) == guest_actor_id,
		"the guest mirror receives one delivery and the matching host patch stock"):
		return false
	var worker_view: Node = session.get("_worker_view")
	if not _expect(is_instance_valid(worker_view)
		and StringName(str(worker_view.get("_last_deposit_cue_job_id")))
			== StringName(str(delivered_job.get("job_id", ""))) \
		and "Fern delivered 3 Branch Wood" in str(controls.get("_toast")),
		"one live accepted delivery produces one Fern deposit cue and guest notice"):
		return false
	var replay_id := StringName(str(delivered_job.get("request_id", "")))
	var replay_key := StringName(str(session.call("_normalized_lan_request_id", replay_id)))
	var replay_submit: Dictionary = session.call("_submit_lan_order", replay_id, FERN, bin_id)
	var replay_settled: Callable = func() -> bool:
		var pending: Dictionary = _lan.get("_pending_intents")
		var job := world.gather_job_for_worker(FERN)
		return not pending.has(replay_key) \
			and StringName(str(job.get("phase", ""))) == &"delivered" \
			and StringName(str(job.get("job_id", ""))) == StringName(str(delivered_job.get("job_id", ""))) \
			and world.get_bin_delivered_count(bin_id) == 3 \
			and world.gather_worker_patch_stock(FERN) == 3
	if not _expect(bool(replay_submit.get("pending", false)) and await _until(replay_settled, 8),
		"the duplicate order reply settles without a second job or delivery"):
		return false
	_mark("guest-order-finished", String(delivered_job.get("job_id", "")))
	runner.reset_for_respawn(Vector3(22.0, 5.42, -50.0))
	await level.ensure_streamed_cell_ready(Vector2i(0, -1))
	await create_timer(3.5).timeout
	session.discover_lookout_traveller()
	if not _expect(await _until(func() -> bool: return world.lookout_traveller_stage() == &"discovered", 8),
		"discovering from the guest updates the shared traveller stage"):
		return false
	runner.reset_for_respawn(Vector3(34.25, 5.0, 18.0))
	await level.ensure_streamed_cell_ready(Vector2i.ZERO)
	await create_timer(3.5).timeout
	controls.call("_refresh")
	var withdraw_button := controls.get("_withdraw_button") as Button if is_instance_valid(controls) else null
	if not _expect(is_instance_valid(controls) and is_instance_valid(withdraw_button)
		and withdraw_button.visible,
		"the guest sees the normal Fern bin-withdraw action after discovering the traveller"):
		return false
	await _push_key_action(KEY_E)
	if not _expect(await _until(func() -> bool: return runner.inventory.get_quantity(WOOD) == 1, 8),
		"the guest can use an aliased bin ID to collect Fern's wood"):
		return false
	var withdrawal_feedback_received: Callable = func() -> bool:
		return "added to your pack" in str(controls.get("_toast")).to_lower()
	if not _expect(await _until(withdrawal_feedback_received, 3),
		"the accepted host withdrawal result reaches the guest controls"):
		return false
	_mark("guest-helped")
	var hud := runner.touch_hud
	hud.set_menu_open(true)
	await process_frame
	var tab := hud.find_child("JournalTabButton", true, false) as Button
	if tab != null:
		tab.pressed.emit()
		await process_frame
	var next_step := hud.find_child("LookoutTravellerNextAction", true, false) as Label
	_expect(next_step != null and "16 more Colony Craft XP" in next_step.text,
		"the guest journal uses their private XP to explain the missing unlock")
	hud.set_menu_open(false)
	await process_frame
	runner.reset_for_respawn(Vector3(22.0, 5.42, -50.0))
	if not await level.ensure_streamed_cell_ready(Vector2i(0, -1)):
		return _expect(false, "the guest streams the Lookout before the host builds")
	var lookout := level.get_streamed_chunk(Vector2i(0, -1))
	var traveller := lookout.get_node("LookoutTraveller") as Node3D
	var bench := lookout.get_node("Bench") as Node3D
	var waiting_position := traveller.global_position
	await create_timer(3.5).timeout
	_mark("guest-at-oak")
	if not _expect(await _until(func() -> bool: return world.lookout_traveller_stage() == &"resting", 10)
		and world.progression_snapshot(HOST_PLAYER).xp == 4,
		"the guest sees the completed bench and their XP remains personal"):
		return false
	var guest_progression := world.progression_snapshot(HOST_PLAYER)
	var guest_bench_preview := world.preview_placement(HOST_PLAYER, PEBBLE, Vector3(22.0, 5.42, -50.0))
	if not _expect(not guest_progression.unlocked_ids.has(&"colony.trail_bench")
		and not guest_bench_preview.ok and guest_bench_preview.reason == &"required_unlock_missing",
		"the guest sees shared Lookout progress while the Trail Bench stays locked at four XP"):
		return false
	_expect(traveller.global_position.distance_to(waiting_position) < 0.7,
		"the connected guest sees the traveller begin at the waiting spot")
	return _expect(await _until(func() -> bool: return traveller.global_position.distance_to(bench.global_position) < 0.7, 4),
		"the connected guest sees the traveller finish at the bench")


func _remote_player_id(world: ColonyWorld) -> StringName:
	var players: Dictionary = world.snapshot().get("players", {})
	for raw_actor_id: Variant in players:
		var actor_id := StringName(str(raw_actor_id))
		if actor_id != HOST_PLAYER:
			return actor_id
	return &""


func _supply_bin_id(world: ColonyWorld) -> StringName:
	for placement: Dictionary in world.placements_for_cell(Vector2i.ZERO):
		if placement.get("definition_id") == &"colony.supply_bin":
			return StringName(str(placement.get("object_id", "")))
	return &""


func _join() -> bool:
	if not _expect(_lan.call("join", "127.0.0.1", 24791) == OK, "an IP join starts"):
		return false
	return _expect(await _until(func() -> bool: return _lan.get("connection_state") == &"connected", 10),
		"the ENet guest reaches an authenticated and synchronized session")


func _open_valley() -> FirstStepsValleyController:
	if current_scene == null or current_scene.scene_file_path != TITLE:
		if change_scene_to_file(TITLE) != OK:
			return null
		await scene_changed
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var launch := current_scene.get_node_or_null("AtlasPreview/DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	var loaded := func() -> bool:
		return current_scene != null and current_scene.scene_file_path == VALLEY \
			and root.get_node_or_null("TransitionRevealOwner") == null
	if await _until(loaded, 16):
		return current_scene as FirstStepsValleyController
	return null


func _until(condition: Callable, seconds: int) -> bool:
	var deadline := Time.get_ticks_msec() + seconds * 1000
	while Time.get_ticks_msec() < deadline:
		if condition.call():
			return true
		await process_frame
	return false


func _push_key_action(key: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = pressed
		root.push_input(event, true)
		await process_frame


func _verify_local_expressions(level: Node, runner: ParkourController, peer: String) -> void:
	var pickers := level.find_children("EmojiPicker", "CanvasLayer", true, false)
	var picker := runner.touch_hud.find_child("ExpressionPicker", true, false) as Control
	if not _expect(pickers.size() == 1 and runner.touch_hud.is_ancestor_of(pickers[0]) and picker != null,
		"the %s has one Expressions picker under the local HUD" % peer):
		return
	await _push_key_action(KEY_F)
	_expect(picker.is_visible_in_tree(), "the %s can open local Expressions with F" % peer)
	await _push_key_action(KEY_F)
	_expect(not picker.is_visible_in_tree(), "the %s can close local Expressions with F" % peer)


func _file(name: String) -> String:
	return _folder.path_join(name + ".marker")


func _mark(name: String, value: String = "") -> void:
	var marker := FileAccess.open(_file(name), FileAccess.WRITE)
	if marker != null:
		marker.store_string(value if not value.is_empty() else name)


func _check_local_pip(clearing: Node, peer: String) -> void:
	var pip := clearing.get_node_or_null("Pip") as Node3D if clearing != null else null
	var count := clearing.find_children("Pip", "Node3D", true, false).size() if clearing != null else 0
	_expect(pip != null and count == 1,
		"the %s's independently loaded clearing owns one Pip NPC" % peer)


func _read_marker(name: String) -> String:
	var marker := FileAccess.open(_file(name), FileAccess.READ)
	return marker.get_as_text() if marker != null else ""


func _expect(passed: bool, description: String) -> bool:
	if passed:
		print("PASS: ", description)
	else:
		_failures += 1
		printerr("FAIL: ", description)
	return passed
