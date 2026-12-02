extends SceneTree

const RUNNER_SCENE: PackedScene = preload("res://features/runner/chibi_runner.tscn")
const FOLLOWER_SCENE: PackedScene = preload("res://features/fairies/pip_follower.tscn")

var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var runner := RUNNER_SCENE.instantiate() as ParkourController
	root.add_child(runner)
	await process_frame
	runner.set_physics_process(false)
	runner.camera_ctrl.set_process(false)
	runner.camera_ctrl.set_physics_process(false)
	var camera_host := runner.get_node_or_null("MainCamera3D/PhantomCameraHost")
	if camera_host != null:
		camera_host.set_process(false)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.current = true
	runner.camera_ctrl.active_camera = camera
	camera.global_position = runner.global_position + Vector3(0.0, 2.0, -3.0)
	camera.look_at(runner.global_position + Vector3.UP * 0.95)
	await process_frame
	var follower := FOLLOWER_SCENE.instantiate() as PipFollower
	root.add_child(follower)
	follower.bind(runner)
	await process_frame
	_check(follower.get_child_count() == 1 and follower.get_child(0) is FairyVisual, "follower reuses the shared fairy visual")
	_check(follower.find_children("*", "CollisionShape3D", true, false).is_empty(), "follower has no physics collision")

	var first_goal := follower._compute_target(0.0)
	var camera_right := camera.global_basis.x
	_check((first_goal - runner.global_position).dot(camera_right) > 0.55, "perch sits to a camera-oriented side of the runner")
	_check(first_goal.distance_to(runner.global_position) <= 1.9, "perch stays inside its bounded catch-up radius")

	var old_position := follower.global_position
	runner.global_position += Vector3(2.0, 0.0, 0.0)
	camera.global_position += Vector3(2.0, 0.0, 0.0)
	camera.look_at(runner.global_position + Vector3.UP * 0.95)
	follower._process(0.1)
	_check(follower.global_position.distance_to(old_position) <= 0.51, "ordinary movement catches up with a bounded speed")
	for _frame in range(90):
		follower._process(1.0 / 60.0)
	_check(follower.global_position.distance_to(follower._compute_target(0.0)) < 0.12, "follower settles smoothly at its moving perch")

	var modeled_sprint_speed := runner.config.max_flow_speed
	_check(modeled_sprint_speed > runner.config.sprint_anim_threshold, "runner fixture exposes the configured sprint speed")
	runner.velocity = Vector3(0.0, 0.0, modeled_sprint_speed)
	runner.resolved_planar_speed = modeled_sprint_speed
	var sprint_delta := 1.0 / 60.0
	for _frame in range(60):
		var sprint_step := Vector3(0.0, 0.0, modeled_sprint_speed * sprint_delta)
		runner.global_position += sprint_step
		camera.global_position += sprint_step
		camera.look_at(runner.global_position + Vector3.UP * 0.95)
		follower._process(sprint_delta)
	runner.velocity = Vector3.ZERO
	runner.resolved_planar_speed = 0.0
	var sprint_lag := follower.global_position.distance_to(follower._compute_target(0.0))
	_check(sprint_lag < 3.0, "follower keeps up at configured %.1f m/s sprint speed (lag %.2fm)" % [modeled_sprint_speed, sprint_lag])

	camera.global_position = runner.global_position + Vector3(3.0, 1.7, 0.0)
	camera.look_at(runner.global_position + Vector3.UP * 0.95)
	await process_frame
	var turned_goal := follower._compute_target(0.0)
	_check((turned_goal - runner.global_position).dot(camera.global_basis.x) > 0.45, "tight camera turn preserves the lateral screen perch")
	camera.global_position = runner.global_position + Vector3(0.0, 0.90, -0.10)
	camera.look_at(runner.global_position + Vector3.UP * 0.90)
	var near_camera_goal := follower._compute_target(0.0)
	_check(near_camera_goal.distance_to(camera.global_position) >= 0.68, "perch moves clear of a close camera")
	camera.global_position = runner.global_position + Vector3(0.0, 1.0, -0.20)
	camera.look_at(runner.global_position + Vector3(0.0, 1.0, -1.0))
	var behind_camera_goal := follower._compute_target(0.0)
	_check(camera.is_position_behind(behind_camera_goal + Vector3.UP * 0.30) and follower._opacity <= 0.25, "perch fades safely when both sides squeeze behind the camera")
	var previous_runner_camera := runner.camera_ctrl.active_camera
	runner.camera_ctrl.active_camera = null
	var no_camera_viewport := SubViewport.new()
	no_camera_viewport.size = Vector2i(320, 180)
	root.add_child(no_camera_viewport)
	var no_camera_follower := FOLLOWER_SCENE.instantiate() as PipFollower
	no_camera_viewport.add_child(no_camera_follower)
	no_camera_follower.bind(runner)
	_check(no_camera_follower._render_camera() == null, "isolated fixture has no current or runner camera")
	var no_camera_goal := no_camera_follower._compute_target(0.0)
	_check(no_camera_goal.is_finite() and no_camera_goal.distance_to(runner.global_position) <= 1.9, "missing camera falls back to a finite runner-relative perch")
	no_camera_follower.free()
	no_camera_viewport.free()
	runner.camera_ctrl.active_camera = previous_runner_camera
	camera.global_position = runner.global_position + Vector3(3.0, 1.7, 0.0)
	camera.look_at(runner.global_position + Vector3.UP * 0.95)

	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	var wall_shape := CollisionShape3D.new()
	var wall_box := BoxShape3D.new()
	wall_box.size = Vector3(0.72, 1.2, 0.75)
	wall_shape.shape = wall_box
	wall.add_child(wall_shape)
	wall.position = runner.global_position + camera.global_basis.x.normalized() * 0.42 + Vector3.UP * 1.30
	root.add_child(wall)
	await physics_frame
	await physics_frame
	var adjusted_goal := follower._compute_target(0.0)
	_check((adjusted_goal - runner.global_position).dot(camera.global_basis.x) < 0.0 or follower._opacity < 1.0, "obstacle moves Pip to a clear side or fades it")
	wall.queue_free()
	await physics_frame

	var water := WaterBody3D.new()
	water.outline = PackedVector2Array([Vector2(-4, -4), Vector2(4, -4), Vector2(4, 4), Vector2(-4, 4)])
	water.max_depth = 1.0
	water.position = runner.global_position + Vector3.UP * 1.05
	root.add_child(water)
	await process_frame
	var over_water := follower._compute_target(0.0)
	_check(over_water.y >= water.get_surface_height_at(over_water) + PipFollower.WATER_CLEARANCE - 0.001, "nearby water raises Pip above the real water surface")
	water.queue_free()
	await process_frame

	var reset_position := runner.global_position + Vector3(1.5, 0.0, 0.0)
	var camera_shift := reset_position - runner.global_position
	runner.global_position = reset_position
	camera.global_position += camera_shift
	camera.look_at(runner.global_position + Vector3.UP * 0.95)
	runner.wind_reset_serial += 1
	follower._process(1.0 / 60.0)
	_check(follower.global_position.distance_to(runner.global_position) < 2.0, "respawn serial snaps follower to a safe perch")

	var teleport := runner.global_position + Vector3(9.0, 0.0, 0.0)
	camera.global_position += teleport - runner.global_position
	runner.global_position = teleport
	camera.look_at(runner.global_position + Vector3.UP * 0.95)
	follower._process(1.0 / 60.0)
	_check(follower.global_position.distance_to(runner.global_position) < 2.0, "long teleport snaps follower without a long trailing jump")

	print("Pip follower view checks: %d failures" % failures)
	quit(1 if failures > 0 else 0)

func _check(ok: bool, message: String) -> void:
	if ok:
		return
	failures += 1
	push_error(message)
