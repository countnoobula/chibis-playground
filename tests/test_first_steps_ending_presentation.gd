extends SceneTree

const TRAVELLER_SCENE: PackedScene = preload("res://features/fairies/lookout_traveller.tscn")
const WORKER_SCRIPT: Script = preload("res://features/fairies/fairy_gather_worker_view.gd")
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
	host.queue_free()
	await process_frame
	if _failures == 0:
		print("PASS: First Steps ending presentation transition and delivery checks")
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
	var label := worker.get_node("NameAndOrderLabel") as Label3D
	_check(branch.visible and label.text.contains("Accepted: 2 Branch Wood")
		and label.text.contains("Supply Bin"),
		"accepted deposit shows Fern's branch and names the Supply Bin")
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
	_check(label.text.contains("Accepted: 2 Branch Wood"),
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
		and reopened_label.text == "Fern\nDelivered",
		"reopened delivered record stays settled without replaying the deposit cue")


func _check(condition: bool, description: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("Presentation check failed: %s" % description)
