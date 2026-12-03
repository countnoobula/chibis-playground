extends SceneTree

const TRAVELLER_SCENE: PackedScene = preload("res://features/fairies/lookout_traveller.tscn")
const WORKER_SCRIPT: Script = preload("res://features/fairies/fairy_gather_worker_view.gd")
const BIN_COUNTER_SCRIPT: Script = preload("res://features/colony/supply_bin/supply_bin_counter.gd")
const PICKUP_FEEDBACK_SCRIPT: Script = preload("res://ui/hud/pickup_feedback.gd")
const COLONY_WORLD_SCRIPT: Script = preload("res://features/colony/colony_world.gd")
const COLONY_SAVE_STORE_SCRIPT: Script = preload("res://features/colony/colony_save_store.gd")
const BRANCH_WOOD_DEFINITION: ItemDefinition = preload("res://features/items/branch_wood/branch_wood.tres")
const BRANCH_WOOD_ITEM := &"material.branch_wood"
const CLEARING_BRANCH_WOOD_SOURCE := &"first_steps.clearing.branch_wood_01"
const BENCH_SEAT_OFFSET := Vector3(0.0, 0.565, 0.02)

var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var host := Node3D.new()
	host.name = "PresentationTestHost"
	root.add_child(host)
	await process_frame
	await _check_traveller_transition(host)
	await _check_worker_delivery(host)
	await _check_supply_bin_counter(host)
	await _check_pickup_feedback()
	_check_first_clearing_pickup_revision()
	host.queue_free()
	await process_frame
	if _failures == 0:
		print("PASS: First Steps presentation, worker delivery, and Gear hint checks")
		quit(0)
	else:
		push_error("FAIL: %d First Steps ending presentation checks" % _failures)
		quit(1)


func _check_traveller_transition(host: Node3D) -> void:
	var bench := Node3D.new()
	bench.name = "TestBench"
	bench.position = Vector3(3.0, 0.2, -1.0)
	bench.rotation.y = 0.42
	host.add_child(bench)
	var traveller := TRAVELLER_SCENE.instantiate() as LookoutTravellerView
	traveller.name = "TransitionTraveller"
	traveller.position = Vector3(-1.5, 0.0, 2.0)
	host.add_child(traveller)
	await process_frame
	var authored_transform := traveller.transform
	var target := Transform3D(bench.global_basis, bench.global_transform * BENCH_SEAT_OFFSET)
	traveller.set_stage(&"discovered", bench)
	traveller.set_stage(&"resting", bench, true)
	_check(traveller.global_position.distance_to(target.origin) > 0.2,
		"live rest commit begins from the traveller's current position")
	var chime := traveller.get_node("RestTransitionChime") as AudioStreamPlayer3D
	_check(chime.playing, "live rest commit plays the quiet existing chime")
	var first_tween := traveller.get("_rest_tween") as Tween
	var first_tween_id := first_tween.get_instance_id()
	await create_timer(0.42).timeout
	traveller.set_stage(&"resting", bench, true)
	var repeated_tween := traveller.get("_rest_tween") as Tween
	_check(repeated_tween != null and repeated_tween.get_instance_id() == first_tween_id,
		"duplicate resting update does not restart the transition or cue")
	await create_timer(1.55).timeout
	_check(traveller.global_position.distance_to(target.origin) < 0.01,
		"traveller tween reaches the authored raised bench seat")
	_check(traveller.global_basis.is_equal_approx(target.basis),
		"traveller aligns to the bench orientation")
	_check(traveller.get("_rest_tween") == null,
		"completed rest transition releases its tween")
	traveller.set_stage(&"discovered", bench)
	_check(traveller.transform.is_equal_approx(authored_transform),
		"leaving the resting stage restores the authored transform")
	_check(not chime.playing, "restoration stops any remaining transition chime")
	var restored_position := traveller.global_position
	await create_timer(0.2).timeout
	_check(traveller.global_position.is_equal_approx(restored_position),
		"cancelled transition does not keep moving after restoration")

	var restored := TRAVELLER_SCENE.instantiate() as LookoutTravellerView
	restored.name = "RestoredTraveller"
	restored.position = Vector3(0.5, 0.2, -0.5)
	host.add_child(restored)
	await process_frame
	var restored_target := Transform3D(bench.global_basis, bench.global_transform * BENCH_SEAT_OFFSET)
	restored.set_stage(&"resting", bench)
	var restored_chime := restored.get_node("RestTransitionChime") as AudioStreamPlayer3D
	_check(restored.global_position.is_equal_approx(restored_target.origin)
		and restored.get("_rest_tween") == null and not restored_chime.playing,
		"silent reconstruction seats immediately without replaying the moment")

	var portrait := TRAVELLER_SCENE.instantiate() as LookoutTravellerView
	portrait.name = "BenchlessTraveller"
	portrait.position = Vector3(0.2, 1.0, 0.8)
	host.add_child(portrait)
	await process_frame
	var portrait_position := portrait.global_position
	portrait.set_stage(&"resting", null)
	_check(portrait.global_position.is_equal_approx(portrait_position),
		"shared traveller scene remains valid when no bench is present")


func _check_worker_delivery(host: Node3D) -> void:
	var worker := WORKER_SCRIPT.new() as FairyGatherWorkerView
	worker.name = "TestFern"
	worker.configure(Vector3(4.0, 1.0, 2.0))
	host.add_child(worker)
	await process_frame
	var label := worker.get_node("NameAndOrderLabel") as Label3D
	_check(label.text == "Fern · Gatherer\nReady for an order",
		"Fern identifies her Gatherer role and readiness at the perch")
	var outbound_record := {
		"phase": &"outbound",
		"job_id": &"presentation-moving-1",
		"from_position": Vector3(4.0, 1.0, 2.0),
		"to_position": Vector3(8.0, 1.0, 2.0),
		"phase_start_tick": 10,
		"phase_end_tick": 12,
	}
	worker.apply_order(outbound_record, 11, false)
	await process_frame
	_check(worker.global_position.x > 5.5 and worker.global_position.x < 6.5
		and label.text == "Fern · Gatherer\nFlying to gather",
		"Fern's outbound view moves along the saved route with a clear gather status")
	var delivery_record := {
		"phase": &"delivered",
		"job_id": &"presentation-delivery-1",
		"delivery_applied": true,
		"delivered_count": 2,
		"batch_count": 2,
		"recovery_delivery": false,
	}
	worker.apply_order(delivery_record, 12, false)
	var target := worker.global_position + Vector3(0.0, 0.0, 1.1)
	worker.show_accepted_deposit(target, 2)
	var branch := worker.get_node("BranchCarryProp") as Node3D
	_check(branch.visible and label.text == "Fern · Gatherer\nDelivered 2 Branch Wood",
		"accepted deposit keeps Fern's live delivery title short and count-specific")
	var first_tween := worker.get("_deposit_tween") as Tween
	var first_tween_id := first_tween.get_instance_id()
	await create_timer(0.35).timeout
	var remaining_before_duplicate := float(worker.get("_deposit_status_time"))
	worker.show_accepted_deposit(target, 2)
	var repeated_tween := worker.get("_deposit_tween") as Tween
	_check(repeated_tween != null and repeated_tween.get_instance_id() == first_tween_id
		and is_equal_approx(float(worker.get("_deposit_status_time")), remaining_before_duplicate),
		"duplicate accepted delivery does not restart its branch path or confirmation")
	await create_timer(0.52).timeout
	_check(branch.visible and branch.global_position.distance_to(target + Vector3.UP * 0.12) < 0.2,
		"branch follows a visible arc to the accepted Supply Bin target")
	await create_timer(0.35).timeout
	_check(not branch.visible and branch.scale.is_equal_approx(Vector3.ONE)
		and not branch.top_level,
		"accepted branch reaches the bin and restores its hidden carry state")
	_check(label.text == "Fern · Gatherer\nDelivered 2 Branch Wood",
		"delivery confirmation remains readable after the branch lands")

	var reopened_worker := WORKER_SCRIPT.new() as FairyGatherWorkerView
	reopened_worker.name = "ReopenedFern"
	reopened_worker.configure(Vector3(4.0, 1.0, 2.0))
	host.add_child(reopened_worker)
	await process_frame
	reopened_worker.apply_order(delivery_record, 13, false)
	var reopened_branch := reopened_worker.get_node("BranchCarryProp") as Node3D
	var reopened_label := reopened_worker.get_node("NameAndOrderLabel") as Label3D
	_check(not reopened_branch.visible and reopened_worker.get("_deposit_tween") == null
		and reopened_label.text == "Fern · Gatherer\nDelivered to Supply Bin"
		and reopened_worker.global_position.is_equal_approx(Vector3(4.0, 1.0, 2.0)),
		"reopened delivered record stays settled and names the bin without replaying its cue")


func _check_supply_bin_counter(host: Node3D) -> void:
	var counter := BIN_COUNTER_SCRIPT.new() as SupplyBinCounter
	counter.name = "TestSupplyBinCounter"
	var stock_label := Label3D.new()
	stock_label.name = "WoodCountLabel"
	counter.add_child(stock_label)
	host.add_child(counter)
	await process_frame
	counter.set_wood_count(3)
	_check(stock_label.text == "Branch Wood · 3"
		and counter.find_child("FernDepositCue", false, false) == null,
		"the restored Supply Bin shows its Branch Wood stock without replaying a cue")
	counter.show_deposit_cue(3)
	counter.show_deposit_cue(3)
	var cues := counter.find_children("FernDepositCue", "Label3D", false, false)
	_check(cues.size() == 1 and (cues[0] as Label3D).text == "Fern · +3 Branch Wood",
		"a live delivery shows one clear Branch Wood cue even if notified twice")
	await create_timer(1.35).timeout
	_check(counter.find_child("FernDepositCue", false, false) == null,
		"the live Supply Bin delivery cue fades away")
	counter.show_deposit_cue(1, true)
	cues = counter.find_children("FernDepositCue", "Label3D", false, false)
	_check(cues.size() == 1 and (cues[0] as Label3D).text == "Fern · Reserve +1 Branch Wood",
		"Fern's one-time reserve delivery stays identifiable as Branch Wood")


func _check_pickup_feedback() -> void:
	var feedback := PICKUP_FEEDBACK_SCRIPT.new() as PickupFeedback
	feedback.name = "FirstBranchPickupFeedbackTest"
	root.add_child(feedback)
	await process_frame
	var inventory := PlayerInventory.new()
	feedback.bind_inventory(inventory)
	_check(inventory.try_add(BRANCH_WOOD_DEFINITION, 6) == 6,
		"the pickup feedback fixture accepts the clearing Branch Wood")
	var card := feedback.find_child("PickupFeedbackCard", true, false) as Control
	var toast := feedback.find_child("PickupFeedbackText", true, false) as Label
	var hint := feedback.find_child("PickupContextHint", true, false) as Label
	var initial_time := float(feedback.get("_toast_time"))
	_check(card.visible and toast.text == "+6 Branch Wood" and not hint.visible
		and is_equal_approx(initial_time, PickupFeedback.ACCEPTED_SECONDS),
		"generic successful pickup feedback keeps its message and ordinary timing")
	var first_pickup_result := {
		"ok": true,
		"replayed": false,
		"source_id": CLEARING_BRANCH_WOOD_SOURCE,
		"item_id": BRANCH_WOOD_ITEM,
		"accepted_count": 6,
		"source_revision": 1,
	}
	feedback.show_first_steps_gear_hint_for_pickup(first_pickup_result, true)
	_check(not hint.visible,
		"the first-pickup hint stays hidden when Branch Wood already has a shortcut")
	var rejected_receipts: Array[Dictionary] = [
		{"ok": true, "replayed": false, "source_id": &"first_steps.other.wood",
			"item_id": BRANCH_WOOD_ITEM, "accepted_count": 6, "source_revision": 1},
		{"ok": true, "replayed": true, "source_id": CLEARING_BRANCH_WOOD_SOURCE,
			"item_id": BRANCH_WOOD_ITEM, "accepted_count": 6, "source_revision": 1},
		{"ok": true, "replayed": false, "source_id": CLEARING_BRANCH_WOOD_SOURCE,
			"item_id": BRANCH_WOOD_ITEM, "accepted_count": 1, "source_revision": 2},
		{"ok": false, "replayed": false, "source_id": CLEARING_BRANCH_WOOD_SOURCE,
			"item_id": BRANCH_WOOD_ITEM, "accepted_count": 0, "source_revision": 1},
	]
	for receipt in rejected_receipts:
		feedback.show_first_steps_gear_hint_for_pickup(receipt)
	_check(not hint.visible,
		"other sources, replays, later source revisions, and rejected pickups do not show the hint")
	var ordinary_card_height := card.size.y
	feedback.show_first_steps_gear_hint_for_pickup(first_pickup_result)
	_check(hint.visible and hint.text == "In Gear, assign wood to a shortcut."
		and toast.text == "+6 Branch Wood"
		and is_equal_approx(float(feedback.get("_toast_time")), PickupFeedback.FIRST_GEAR_HINT_SECONDS)
		and card.size.y > ordinary_card_height,
		"the one-time Gear hint adds context without replacing the generic pickup toast")
	feedback.show_first_steps_gear_hint_for_pickup(first_pickup_result)
	_check(is_equal_approx(float(feedback.get("_toast_time")), PickupFeedback.FIRST_GEAR_HINT_SECONDS),
		"a duplicate receipt does not restart the contextual hint")
	var touch_action_rect := Rect2(Vector2(160.0, 120.0), Vector2(200.0, 80.0))
	feedback.set_safe_bounds(Rect2(Vector2.ZERO, Vector2(520.0, 292.0)))
	feedback.set_touch_controls_visible(true)
	feedback.set_touch_action_rect(touch_action_rect)
	await process_frame
	var hint_font := hint.get_theme_font("font")
	var hint_text_width := hint_font.get_string_size(
		hint.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12
	).x
	_check(hint.size.x >= hint_text_width
		and not card.get_global_rect().intersects(touch_action_rect),
		"the short Gear hint fits a narrow landscape card above the touch pickup action")
	inventory.try_add(BRANCH_WOOD_DEFINITION, 1)
	_check(toast.text == "+1 Branch Wood" and not hint.visible,
		"later Branch Wood pickups keep generic feedback without replaying the hint")
	feedback.queue_free()
	await process_frame
	var reopened_feedback := PICKUP_FEEDBACK_SCRIPT.new() as PickupFeedback
	reopened_feedback.name = "ReopenedBranchPickupFeedbackTest"
	root.add_child(reopened_feedback)
	await process_frame
	var reopened_inventory := PlayerInventory.new()
	_check(reopened_inventory.restore_snapshot({"version": 1, "revision": 1,
		"quantities": {BRANCH_WOOD_ITEM: 6}}, [BRANCH_WOOD_DEFINITION], false),
		"the pickup feedback reload fixture restores its saved inventory")
	reopened_feedback.bind_inventory(reopened_inventory)
	_check(not reopened_feedback.find_child("PickupFeedbackCard", true, false).visible
		and float(reopened_feedback.get("_toast_time")) == 0.0,
		"restoring inventory after reload does not replay a pickup or Gear hint")
	reopened_feedback.queue_free()


func _check_first_clearing_pickup_revision() -> void:
	var save_path := "user://test-first-clearing-wood-revision-%d.save" % OS.get_process_id()
	_cleanup_test_save(save_path)
	var world := COLONY_WORLD_SCRIPT.new() as ColonyWorld
	var inventory := PlayerInventory.new()
	var hotbar := PlayerHotbar.new()
	var actor_body := Node3D.new()
	actor_body.set_meta("pickup_reachable", true)
	root.add_child(actor_body)
	var configured := world.configure(COLONY_SAVE_STORE_SCRIPT.new(save_path))
	var actor_registered := configured and world.register_actor(
		&"local_player", inventory, actor_body, hotbar
	)
	var source_registered := actor_registered and world.register_pickup_source(
		CLEARING_BRANCH_WOOD_SOURCE,
		BRANCH_WOOD_DEFINITION,
		6,
		Callable(self, "_validate_pickup_reach"),
		Vector2i.ZERO
	)
	var before := world.pickup_sources_for_cell(Vector2i.ZERO)
	var receipt: Dictionary = {}
	if source_registered and before.size() == 1:
		receipt = world.request_pickup(
			&"local_player", &"first-clearing-wood", CLEARING_BRANCH_WOOD_SOURCE, inventory.revision
		)
	_check(source_registered and before.size() == 1 and before[0].revision == 0
		and receipt.get("ok", false) and receipt.get("source_revision", 0) == 1
		and not receipt.get("replayed", true)
		and world.pickup_sources_for_cell(Vector2i.ZERO)[0].revision == 1
		and world.source_remaining_count(CLEARING_BRANCH_WOOD_SOURCE) == 0
		and inventory.get_quantity(BRANCH_WOOD_ITEM) == 6,
		"the local clearing pickup commits source revision 0 to 1 with all six Branch Wood")
	if source_registered:
		var replay := world.request_pickup(
			&"local_player", &"first-clearing-wood", CLEARING_BRANCH_WOOD_SOURCE, 0
		)
		_check(replay.get("ok", false) and replay.get("replayed", false)
			and replay.get("source_revision", 0) == 1,
			"the saved clearing pickup receipt replays at revision 1 without another take")
	world.free()
	actor_body.queue_free()
	_cleanup_test_save(save_path)


func _validate_pickup_reach(actor_body: Node3D) -> bool:
	return bool(actor_body.get_meta("pickup_reachable", false))


func _cleanup_test_save(path: String) -> void:
	for suffix in ["", ".previous", ".pending"]:
		var candidate: String = path + suffix
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(candidate))


func _check(condition: bool, description: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("Presentation check failed: %s" % description)
