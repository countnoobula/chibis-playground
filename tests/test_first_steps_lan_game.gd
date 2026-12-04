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
const GUEST_PLANT_CANDIDATES: Array[Vector3] = [
	Vector3(29.5, 0.0, 20.5),
	Vector3(29.5, 0.0, 22.0),
	Vector3(41.0, 0.0, 20.5),
	Vector3(41.0, 0.0, 11.0),
]

var _folder: String
var _lan: Node
var _failures := 0
var _project := false
var _last_lan_state: StringName = &""
var _last_lan_reason: StringName = &""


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
	_lan.connect(&"connection_state_changed", _on_lan_connection_state_changed)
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
	var runner := level.get_node("ChibiRunner") as ParkourController
	_expect(StringName(str(_lan.get("host_mode"))) == &"private",
		"ordinary Play starts its automatically hosted Valley in Private mode")
	_expect(level.colony_session.world.snapshot().get("players", {}).size() == 1,
		"the private default has only the host player record before an accepted guest join")
	var host_clearing := level.get_streamed_chunk(Vector2i.ZERO)
	_expect(host_clearing != null, "the host's normal Valley route has streamed the clearing")
	_check_local_pip(host_clearing, "host")
	_mark("host-ready")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-private-refused")), 20),
		"a new Join by IP attempt is refused before the host opens the Valley"):
		return
	_expect(StringName(str(_lan.get("host_mode"))) == &"private"
		and level.colony_session.world.snapshot().get("players", {}).size() == 1,
		"the refused attempt leaves the host's player records unchanged")
	if not await _set_host_mode_from_journal(runner, &"public"):
		return
	_mark("host-public-ready")
	if not _expect(await _wait_for_marker("guest-ready-for-pickup", 30),
		"the joined guest reaches the clearing before the host checks pickup authority"):
		return
	var pickup_pose_arrived := await _wait_for_host_gather_reach(level, 20)
	_expect(pickup_pose_arrived,
		"the host's actual River Pebble reach and line-of-sight check accepts the guest")
	if pickup_pose_arrived:
		_mark("host-guest-at-pickup-source")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-collected")), 45),
		"the guest can collect from the host world"):
		return
	_expect(runner.inventory.get_quantity(PEBBLE) == 0
		and level.colony_session.world.progression_snapshot(HOST_PLAYER).xp == 0,
		"the host inventory and XP stay private")
	_expect(not level.find_children("LanAvatar*", "", true, false).is_empty(), "the host sees a remote Chibi")
	await _verify_local_expressions(level, runner, "host")
	_mark("host-observed")
	if _project and not await _host_builds_with_guest(level, runner):
		return
	if _project:
		if not _expect(await _wait_for_marker("guest-ready-to-place", 30),
			"the guest selects a clear reachable footprint for the live planting check"):
			return
		var target_fields := _read_marker("guest-ready-to-place").split("|")
		if not _expect(target_fields.size() == 3, "the selected planting target reaches the host fixture"):
			return
		var requested_target := Vector3(target_fields[0].to_float(),
			target_fields[1].to_float(), target_fields[2].to_float())
		var remote_guest_at_target := func() -> bool:
			var guest_body := _host_guest_body(level)
			return is_instance_valid(guest_body) \
				and guest_body.global_position.distance_to(requested_target) < 5.5
		var authoritative_pose_arrived := await _until(remote_guest_at_target, 20)
		_expect(authoritative_pose_arrived,
			"the host's authoritative guest body reaches the selected planting footprint")
		if authoritative_pose_arrived:
			_mark("host-guest-at-placement-target")
		if not _expect(await _wait_for_marker("guest-placed-tree", 45),
			"the guest's accepted tree placement reaches the live host world through ENet"):
			return
		var placement_fields := _read_marker("guest-placed-tree").split("|")
		if not _expect(placement_fields.size() == 4, "the guest placement record includes its accepted request and target"):
			return
		var guest_request_id := StringName(placement_fields[0])
		var guest_target := Vector3(placement_fields[1].to_float(),
			placement_fields[2].to_float(), placement_fields[3].to_float())
		var guest_actor_id := _remote_player_id(level.colony_session.world)
		var guest_record: Dictionary = {}
		for placement: Dictionary in level.colony_session.world.placements_for_cell(Vector2i.ZERO):
			if StringName(str(placement.get("request_id", ""))) == guest_request_id:
				guest_record = placement
		var guest_player: Dictionary = level.colony_session.world.snapshot().get("players", {}).get(guest_actor_id, {})
		var guest_inventory_record: Dictionary = guest_player.get("inventory", {})
		var guest_quantities: Dictionary = guest_inventory_record.get("quantities", {})
		_expect(not guest_actor_id.is_empty() and guest_record.get("actor_id") == guest_actor_id
			and guest_record.get("definition_id") == &"tree.forked_birch"
			and guest_quantities.get(SEED, 0) == 2
			and level.colony_session.world.progression_snapshot(guest_actor_id).xp == 10,
			"the host receives the guest's planted sapling while keeping two seeds and ten earned XP private")
		var host_seed_before_conflict := runner.inventory.get_quantity(SEED)
		var host_xp_before_conflict: int = level.colony_session.world.progression_snapshot(HOST_PLAYER).xp
		var placement_count_before_conflict := level.colony_session.world.placements_for_cell(Vector2i.ZERO).size()
		runner.reset_for_respawn(guest_target + Vector3(0.0, 1.7, 2.0))
		for _frame in 12:
			await physics_frame
		var competing_preview := level.colony_session.world.preview_placement(HOST_PLAYER, SEED, guest_target)
		var competing_result := level.colony_session.world.request_placement(
			HOST_PLAYER, &"lan-host-competes-guest-plant", SEED, guest_target, runner.inventory.revision
		)
		_expect(not competing_preview.ok and competing_preview.reason == &"occupied"
			and not competing_result.ok and competing_result.reason == &"occupied"
			and runner.inventory.get_quantity(SEED) == host_seed_before_conflict
			and level.colony_session.world.progression_snapshot(HOST_PLAYER).xp == host_xp_before_conflict
			and level.colony_session.world.placements_for_cell(Vector2i.ZERO).size()
				== placement_count_before_conflict,
			"a competing host placement loses the same footprint race without spending a seed or XP")
		_mark("host-observed-placement-conflict")
		if not _expect(await _wait_for_marker("guest-ready-for-private-kick", 45),
			"the guest has rejoined after completing its colony actions"):
			return
		if not await _set_host_mode_from_journal(runner, &"private"):
			return
		_expect(_lan.call("is_host") and level.colony_session.world.lookout_traveller_stage() == &"resting",
			"closing guest access does not stop the host's Valley or shared project")
		_mark("host-private-kicked")
		if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-back-to-atlas")), 20),
			"the guest can leave after the host makes the Valley private"):
			return
		if not await _set_host_mode_from_journal(runner, &"public"):
			return
		_mark("host-public-again")
		if not _expect(await _wait_for_marker("guest-ready-host-restart", 30),
			"the guest rejoins the shared Valley through Join by IP"):
			return
		change_scene_to_file(TITLE)
		await scene_changed
		level = await _open_valley()
		if not _expect(level != null and _lan.call("is_host")
			and StringName(str(_lan.get("host_mode"))) == &"private",
			"reopening the host save starts a fresh Private Valley"):
			return
		_mark("host-restarted-private")
		if not _expect(await _wait_for_marker("guest-saw-host-private", 30),
			"the reconnecting guest observes the reopened host's Private default"):
			return
		runner = level.get_node("ChibiRunner") as ParkourController
		if not await _set_host_mode_from_journal(runner, &"public"):
			return
		_mark("host-reopened-public")
		if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-resumed")), 30),
			"the guest resumes after the host opens the reopened Valley"):
			return
		change_scene_to_file(TITLE)
		await scene_changed
		_mark("host-offline")
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("guest-finished")), 45),
		"the guest can rejoin after leaving"):
		return
	if current_scene != null and current_scene.scene_file_path == VALLEY:
		_expect(is_instance_valid(level.colony_session.world) and _lan.call("is_host"),
			"the host's Valley remains available after the guest leaves")
	if not _project:
		_mark("host-finished")
		return
	if current_scene == null or current_scene.scene_file_path != TITLE:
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
	_mark("host-finished")


func _run_guest() -> void:
	if not _expect(await _until(func() -> bool: return FileAccess.file_exists(_file("host-ready")), 45), "the host is ready"):
		return
	var join_controls := await _open_join_dialog()
	if not _expect(not join_controls.is_empty(), "the First Steps postcard opens its Join by IP dialog"):
		return
	var address_edit := join_controls.get("address") as LineEdit
	var connect_button := join_controls.get("connect") as BaseButton
	var status_label := join_controls.get("status") as Label
	address_edit.text = "127.0.0.1"
	connect_button.pressed.emit()
	var private_refused := await _wait_for_lan_state(&"failed", &"host_private", 12)
	_expect(private_refused and status_label.text.to_lower().contains("private")
		and current_scene.scene_file_path == TITLE,
		"Join by IP explains that the default Valley is Private and leaves the guest in the Atlas")
	_expect(_lan.call("is_guest") and _lan.call("guest_snapshot").is_empty(),
		"a refused initial join receives no shared snapshot and creates no guest world")
	_mark("guest-private-refused")
	if not _expect(await _wait_for_marker("host-public-ready", 20),
		"the host opens the Valley after the private refusal"):
		return
	connect_button.pressed.emit()
	var level := await _wait_for_valley()
	if not _expect(level != null and _lan.call("is_guest"), "the Atlas Join by IP flow opens the existing host world"):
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
	_mark("guest-ready-for-pickup")
	if not _expect(await _wait_for_marker("host-guest-at-pickup-source", 25),
		"the host confirms the guest's networked player is within pickup range"):
		return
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
	if not await _join_by_ip_from_atlas("127.0.0.1"):
		return
	level = await _wait_for_valley()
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
	if _project:
		var plant_world: ColonyWorld = level.colony_session.world
		_expect(runner.inventory.get_quantity(SEED) == 3
			and plant_world.progression_snapshot(HOST_PLAYER).xp == 4,
			"the guest reaches planting with three private seeds and four XP")
		var plant_target := await _find_guest_plant_target(level, runner)
		if not _expect(plant_target.is_finite(),
			"the guest can preview a clear, reachable First Steps planting footprint"):
			return
		_mark("guest-ready-to-place", "%.3f|%.3f|%.3f" % [
			plant_target.x, plant_target.y, plant_target.z
		])
		if not _expect(await _wait_for_marker("host-guest-at-placement-target", 25),
			"the host confirms the guest's networked player is close enough to plant"):
			return
		var placement_request_id: StringName = &"lan-guest-live-plant"
		var inventory_revision_before_plant := runner.inventory.revision
		var placement_results: Array[Dictionary] = []
		var placement_result_listener := func(result_id: StringName, result: Dictionary) -> void:
			if result_id == placement_request_id:
				placement_results.append(result.duplicate(true))
		_lan.connect(&"guest_result", placement_result_listener)
		var pending_placement: Dictionary = level.colony_session.call(
			"_submit_lan_placement", placement_request_id, SEED, plant_target,
			inventory_revision_before_plant
		)
		var first_placement_received := await _until(
			func() -> bool: return placement_results.size() >= 1, 12
		)
		var first_placement: Dictionary = placement_results[0] if not placement_results.is_empty() else {}
		var placement_record: Dictionary = first_placement.get("record", {})
		var placement_applied_condition := func() -> bool:
			return (runner.inventory.get_quantity(SEED) == 2
				and plant_world.progression_snapshot(HOST_PLAYER).xp == 10
				and not plant_world.placements_for_cell(Vector2i.ZERO).is_empty())
		var placement_applied := await _until(placement_applied_condition, 10)
		var initial_placement_accepted: bool = pending_placement.get("pending", false) and first_placement_received \
			and bool(first_placement.get("ok", false)) and not bool(first_placement.get("replayed", false)) \
			and StringName(str(placement_record.get("request_id", ""))) == placement_request_id \
			and placement_applied and runner.inventory.get_quantity(SEED) == 2 \
			and plant_world.progression_snapshot(HOST_PLAYER).xp == 10
		if not initial_placement_accepted:
			print("LAN placement receipt details: pending=%s first_received=%s receipt=%s " % [
				str(pending_placement), str(first_placement_received), str(first_placement)
			] + "applied=%s seeds=%d XP=%d world_records=%d" % [
				str(placement_applied), runner.inventory.get_quantity(SEED),
				int(plant_world.progression_snapshot(HOST_PLAYER).get("xp", -1)),
				plant_world.placements_for_cell(Vector2i.ZERO).size()
			])
		_expect(initial_placement_accepted,
			"the host accepts the guest's ENet planting, spends one seed, and awards only that guest")
		var guest_seed_before_replay := runner.inventory.get_quantity(SEED)
		var guest_xp_before_replay := int(plant_world.progression_snapshot(HOST_PLAYER).get("xp", -1))
		var guest_placements_before_replay := plant_world.placements_for_cell(Vector2i.ZERO).size()
		var replay_pending: Dictionary = level.colony_session.call(
			"_submit_lan_placement", placement_request_id, SEED, plant_target,
			inventory_revision_before_plant
		)
		var replay_settled := await _until(func() -> bool:
			var pending_intents: Dictionary = _lan.get("_pending_intents")
			return not pending_intents.has(placement_request_id)
		, 12)
		var guest_plant_record_count := 0
		for record: Dictionary in plant_world.placements_for_cell(Vector2i.ZERO):
			if StringName(str(record.get("request_id", ""))) == placement_request_id:
				guest_plant_record_count += 1
		_lan.disconnect(&"guest_result", placement_result_listener)
		_expect(replay_pending.get("pending", false) and replay_settled and placement_results.size() == 1
			and runner.inventory.get_quantity(SEED) == guest_seed_before_replay
			and plant_world.progression_snapshot(HOST_PLAYER).xp == guest_xp_before_replay
			and plant_world.placements_for_cell(Vector2i.ZERO).size() == guest_placements_before_replay
			and guest_plant_record_count == 1,
			"replaying the guest's accepted planting settles without a second receipt cue, debit, XP award, or tree")
		_mark("guest-placed-tree", "%s|%.3f|%.3f|%.3f" % [placement_request_id,
			plant_target.x, plant_target.y, plant_target.z])
		if not _expect(await _wait_for_marker("host-observed-placement-conflict", 20),
			"the host resolves a competing placement at the same footprint"):
			return
	if not _project:
		_lan.call("stop")
		_mark("guest-finished")
		_expect(await _wait_for_marker("host-finished", 10),
			"the host continued solo after guest disconnect")
		return

	var guest_hud := runner.touch_hud
	_mark("guest-ready-for-private-kick")
	if not _expect(await _wait_for_marker("host-private-kicked", 20),
		"the host can change its live Valley to Private"):
		return
	var private_kick_received := await _wait_for_lan_state(&"failed", &"host_private", 12)
	var reconnect_dialog := guest_hud.find_child("ColonyReconnectDialog", true, false) as Control
	var reconnect_status := reconnect_dialog.find_child("ConnectionStatusLabel", true, false) as Label \
		if is_instance_valid(reconnect_dialog) else null
	_expect(private_kick_received and is_instance_valid(reconnect_dialog)
		and reconnect_dialog.is_visible_in_tree() and reconnect_status != null
		and reconnect_status.text.to_lower().contains("private")
		and bool(runner.chibi_input.get("_gameplay_input_suppressed"))
		and not paused,
		"a Private kick shows the clear reason, freezes guest input, and keeps networking unpaused")
	var back_button := reconnect_dialog.find_child("BackToAtlasButton", true, false) as BaseButton \
		if is_instance_valid(reconnect_dialog) else null
	if not _expect(back_button != null, "the guest interruption screen offers Back to Atlas"):
		return
	back_button.pressed.emit()
	var back_cancelled := await _until(Callable(self, "_atlas_return_cancelled"), 12)
	_expect(back_cancelled and not paused,
		"Back to Atlas cancels the private guest session and returns to the First Steps postcard")
	_mark("guest-back-to-atlas")
	if not await _wait_for_marker("host-public-again", 20):
		return
	if not await _join_by_ip_from_atlas("127.0.0.1"):
		return
	level = await _wait_for_valley()
	if not _expect(level != null and _lan.call("is_guest"),
		"the guest can rejoin through Join by IP after the host reopens access"):
		return
	runner = level.get_node("ChibiRunner") as ParkourController
	var rejoined_private_state: bool = (runner.inventory.get_quantity(PEBBLE) == 3
		and runner.inventory.get_quantity(SEED) == 2
		and level.colony_session.world.progression_snapshot(HOST_PLAYER).xp == 10
		and level.colony_session.world.lookout_traveller_stage() == &"resting")
	_expect(rejoined_private_state,
		"manual rejoin restores the same shared colony and the guest's private inventory and XP")
	var guest_actor_before_restart := StringName(str(_lan.get("guest_actor_id")))
	var level_instance_before_restart := level.get_instance_id()
	var placements_before_restart := level.colony_session.world.placements_for_cell(Vector2i.ZERO).size()
	_mark("guest-ready-host-restart")
	var reopened_private_seen := await _wait_for_lan_state(&"reconnecting", &"host_private", 30)
	var restart_dialog := runner.touch_hud.find_child("ColonyReconnectDialog", true, false) as Control
	var restart_status := restart_dialog.find_child("ConnectionStatusLabel", true, false) as Label \
		if is_instance_valid(restart_dialog) else null
	_expect(reopened_private_seen and is_instance_valid(restart_dialog)
		and restart_dialog.is_visible_in_tree() and restart_status != null
		and restart_status.text.to_lower().contains("private")
		and bool(runner.chibi_input.get("_gameplay_input_suppressed"))
		and not paused,
		"the guest waits on the same Valley with input paused while the reopened host is Private")
	_mark("guest-saw-host-private")
	if not await _wait_for_marker("host-reopened-public", 25):
		return
	var resumed := await _until(_guest_reconnect_resumed.bind(runner, restart_dialog), 30)
	var resumed_world: ColonyWorld = level.colony_session.world
	_expect(resumed and current_scene == level and level.get_instance_id() == level_instance_before_restart
		and StringName(str(_lan.get("guest_actor_id"))) == guest_actor_before_restart
		and resumed_world.lookout_traveller_stage() == &"resting"
		and resumed_world.progression_snapshot(HOST_PLAYER).xp == 10
		and runner.inventory.get_quantity(PEBBLE) == 3
		and runner.inventory.get_quantity(SEED) == 2
		and resumed_world.placements_for_cell(Vector2i.ZERO).size() == placements_before_restart,
		"the fresh host snapshot resumes the same Valley scene and player state without duplicating colony edits")
	_mark("guest-resumed")
	if not await _wait_for_marker("host-offline", 20):
		return
	var final_drop := await _until(_guest_waiting_for_host.bind(runner), 12)
	_expect(final_drop and is_instance_valid(restart_dialog) and restart_dialog.is_visible_in_tree(),
		"a lost host keeps the guest on its Valley snapshot behind the reconnect screen")
	var final_back_button := restart_dialog.find_child("BackToAtlasButton", true, false) as BaseButton
	if not _expect(final_back_button != null, "the interrupted guest can still return to the Atlas"):
		return
	final_back_button.pressed.emit()
	var retries_cancelled := await _until(Callable(self, "_atlas_return_cancelled"), 12)
	_expect(retries_cancelled,
		"Back to Atlas cancels host retry attempts immediately")
	ProjectSettings.set_setting("chibi/colony/save_path_override", _folder.path_join("guest-solo.save"))
	ProjectSettings.set_setting("chibi/lan/port", 24792)
	var solo_level := await _open_valley()
	_expect(solo_level != null and _lan.call("is_host") and not _lan.call("is_guest")
		and StringName(str(_lan.get("host_mode"))) == &"private",
		"Play from the Atlas immediately starts a fresh solo Valley after reconnect is canceled")
	_mark("guest-finished")
	_expect(await _wait_for_marker("host-finished", 45),
		"the host save reopens while the guest continues solo on its own test port")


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
	return {
		"dialog": dialog,
		"address": dialog.find_child("AddressInput", true, false),
		"connect": dialog.find_child("ConnectButton", true, false),
		"status": dialog.find_child("JoinStatusLabel", true, false),
	}


func _join_by_ip_from_atlas(address: String) -> bool:
	var controls := await _open_join_dialog()
	if controls.is_empty():
		return _expect(false, "the Atlas exposes Join by IP")
	var address_edit := controls.get("address") as LineEdit
	var connect_button := controls.get("connect") as BaseButton
	if address_edit == null or connect_button == null:
		return _expect(false, "Join by IP has its address and Connect controls")
	address_edit.text = address
	connect_button.pressed.emit()
	var connected := await _until(func() -> bool: return _lan.get("connection_state") == &"connected", 12)
	if not connected:
		return false
	return await _wait_for_valley() != null


func _open_atlas_preview() -> Control:
	if current_scene == null or current_scene.scene_file_path != TITLE:
		if change_scene_to_file(TITLE) != OK:
			return null
		await scene_changed
	var existing := current_scene.get_node_or_null("AtlasPreview") as Control
	if existing != null:
		var ready := await _until(func() -> bool: return not bool(current_scene.get("_transitioning")), 5)
		return existing if ready else null
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	return current_scene.get_node_or_null("AtlasPreview") as Control


func _wait_for_valley() -> FirstStepsValleyController:
	var loaded := func() -> bool:
		return current_scene != null and current_scene.scene_file_path == VALLEY \
			and root.get_node_or_null("TransitionRevealOwner") == null
	if await _until(loaded, 16):
		return current_scene as FirstStepsValleyController
	return null


func _open_valley() -> FirstStepsValleyController:
	var atlas := await _open_atlas_preview()
	if atlas == null:
		return null
	var launch := atlas.get_node_or_null("DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	return await _wait_for_valley()


func _find_guest_plant_target(level: FirstStepsValleyController, runner: ParkourController) -> Vector3:
	var terrain := level.get_node("CreekTerrain") as Terrain3D
	for candidate: Vector3 in GUEST_PLANT_CANDIDATES:
		var target := candidate
		target.y = terrain.data.get_height(target)
		runner.reset_for_respawn(target + Vector3(0.0, 1.7, 2.0))
		for _frame in 12:
			await physics_frame
		var preview: Dictionary = level.colony_session.world.preview_placement(HOST_PLAYER, SEED, target)
		if bool(preview.get("ok", false)):
			return Vector3(preview.get("position", target))
	return Vector3(NAN, NAN, NAN)


func _host_guest_body(level: FirstStepsValleyController) -> Node3D:
	var bridge: Object = level.colony_session.get("_lan_bridge")
	if bridge == null:
		return null
	var guests: Dictionary = bridge.get("_guests")
	for guest: Dictionary in guests.values():
		var body := guest.get("body") as Node3D
		if is_instance_valid(body):
			return body
	return null


func _wait_for_host_gather_reach(level: FirstStepsValleyController, seconds: int) -> bool:
	var session: Object = level.colony_session
	var source_views: Dictionary = session.get("_source_views")
	var pebble_pickup := source_views.get(&"first_steps.clearing.river_pebble_01") as Node3D
	var deadline := Time.get_ticks_msec() + seconds * 1000
	var reachable_observations := 0
	while Time.get_ticks_msec() < deadline:
		var guest_body := _host_guest_body(level)
		var reachable := is_instance_valid(guest_body) and is_instance_valid(pebble_pickup) \
			and bool(session.call("_can_gather", guest_body, pebble_pickup))
		reachable_observations = reachable_observations + 1 if reachable else 0
		if reachable_observations >= 3:
			return true
		await process_frame
	return false


func _set_host_mode_from_journal(runner: ParkourController, mode: StringName) -> bool:
	var hud := runner.touch_hud
	hud.set_menu_open(true)
	await process_frame
	var journal_tab := hud.find_child("JournalTabButton", true, false) as BaseButton
	if journal_tab == null:
		hud.set_menu_open(false)
		return _expect(false, "the pause journal has a Valley access tab")
	journal_tab.pressed.emit()
	await process_frame
	var access_button := hud.find_child("ValleyAccessButton", true, false) as BaseButton
	if access_button == null:
		hud.set_menu_open(false)
		return _expect(false, "the host journal exposes its Valley access settings")
	access_button.pressed.emit()
	await process_frame
	var mode_button_name := "PrivateAccessButton" if mode == &"private" else "PublicAccessButton"
	var mode_button := hud.find_child(mode_button_name, true, false) as BaseButton
	if mode_button == null or not mode_button.is_visible_in_tree():
		hud.set_menu_open(false)
		return _expect(false, "the Valley access dialog has the requested mode option")
	mode_button.pressed.emit()
	var mode_condition := func() -> bool: return StringName(str(_lan.get("host_mode"))) == mode
	var mode_changed := await _until(mode_condition, 5)
	var status_label := hud.find_child("AccessStatusLabel", true, false) as Label
	var status_matches := status_label != null and str(status_label.text).to_lower().contains(String(mode))
	hud.set_menu_open(false)
	return _expect(mode_changed and status_matches,
		"the pause journal updates Valley access to %s through its mode control" % String(mode).capitalize())


func _wait_for_marker(name: String, seconds: int) -> bool:
	var marker_exists := func() -> bool: return FileAccess.file_exists(_file(name))
	return await _until(marker_exists, seconds)


func _wait_for_lan_state(state: StringName, reason: StringName, seconds: int) -> bool:
	var state_matches := func() -> bool:
		return _last_lan_state == state and _last_lan_reason == reason
	return await _until(state_matches, seconds)


func _atlas_return_cancelled() -> bool:
	if current_scene == null or current_scene.scene_file_path != TITLE:
		return false
	var atlas := current_scene.get_node_or_null("AtlasPreview") as Control
	return atlas != null and StringName(str(atlas.get("selected_destination_id"))) == &"first_steps" \
		and not _lan.call("is_guest") and _lan.get("connection_state") == &"disconnected" \
		and float(_lan.get("_reconnect_timer")) < 0.0


func _guest_waiting_for_host(runner: ParkourController) -> bool:
	return _lan.get("connection_state") == &"reconnecting" \
		and bool(runner.chibi_input.get("_gameplay_input_suppressed"))


func _guest_reconnect_resumed(runner: ParkourController, dialog: Control) -> bool:
	return _lan.get("connection_state") == &"connected" \
		and not bool(runner.chibi_input.get("_gameplay_input_suppressed")) \
		and is_instance_valid(dialog) and not dialog.is_visible_in_tree()


func _on_lan_connection_state_changed(state: StringName, reason: StringName) -> void:
	_last_lan_state = state
	_last_lan_reason = reason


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
