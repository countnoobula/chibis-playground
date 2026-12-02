class_name PipFollower
extends Node3D
## A lightweight, collision-free presentation follower for the local runner.
## The runner, world streamer, and water system retain their own authority.

const FAIRY_SCENE: PackedScene = preload("res://features/fairies/fairy_visual.tscn")
const WATER_GROUP: StringName = &"water_bodies"
const WORLD_MASK := 1 | 4 # World and Climbable
const FAIRY_SCALE := 0.72
const PERCH_SIDE_DISTANCE := 0.86
const PERCH_HEIGHT := 0.84
const PERCH_FORWARD_BIAS := 0.08
const MAX_PERCH_DISTANCE := 1.85
const CATCHUP_SPEED := 5.0
const MOVING_CATCHUP_MARGIN := 1.7
const CATCHUP_GAIN := 4.5
const LONG_TELEPORT_DISTANCE := 7.5
const MAX_TRAILING_DISTANCE := 4.5
const WATER_CLEARANCE := 0.34
const OCCLUDED_TRANSPARENCY := 0.62

var runner: ParkourController
var fairy: FairyVisual
var _last_reset_serial := -1
var _last_runner_position := Vector3.ZERO
var _has_runner_sample := false
var _has_position := false
var _idle_phase := 0.0
var _opacity := 1.0


func _ready() -> void:
	top_level = true
	fairy = FAIRY_SCENE.instantiate() as FairyVisual
	fairy.name = "FairyVisual"
	fairy.scale = Vector3.ONE * FAIRY_SCALE
	add_child(fairy)
	set_process(runner != null)


func bind(target_runner: ParkourController) -> void:
	runner = target_runner
	_has_runner_sample = false
	_has_position = false
	if not is_instance_valid(runner):
		set_process(false)
		return
	_last_reset_serial = runner.wind_reset_serial
	_last_runner_position = runner.global_position
	_has_runner_sample = true
	set_process(true)
	if is_inside_tree():
		global_position = _compute_target(0.0)
		_has_position = true


func _process(delta: float) -> void:
	if not is_instance_valid(runner) or not runner.is_inside_tree():
		return
	var current_runner_position := runner.global_position
	var reset_serial_changed := runner.wind_reset_serial != _last_reset_serial
	var teleported := _has_runner_sample \
		and current_runner_position.distance_to(_last_runner_position) >= LONG_TELEPORT_DISTANCE
	var trailing := Vector2(
		current_runner_position.x - global_position.x,
		current_runner_position.z - global_position.z
	).length() > MAX_TRAILING_DISTANCE
	if not _has_runner_sample or reset_serial_changed or teleported or trailing or not _has_position:
		global_position = _compute_target(0.0)
		_has_position = true
	else:
		var goal := _compute_target(delta)
		var distance := global_position.distance_to(goal)
		var runner_speed := Vector2(runner.velocity.x, runner.velocity.z).length()
		var speed_limit := maxf(CATCHUP_SPEED, runner_speed + MOVING_CATCHUP_MARGIN)
		var speed := clampf(distance * CATCHUP_GAIN, 0.35, speed_limit)
		global_position = global_position.move_toward(goal, speed * maxf(delta, 0.0))
	_last_reset_serial = runner.wind_reset_serial
	_last_runner_position = current_runner_position
	_has_runner_sample = true
	_update_facing_and_fade(delta)


func _compute_target(delta: float) -> Vector3:
	if not is_instance_valid(runner):
		return global_position
	var camera := _render_camera()
	var camera_right := Vector3.RIGHT
	var camera_forward := Vector3.FORWARD
	if camera != null:
		camera_right = camera.global_basis.x
		camera_right.y = 0.0
		if camera_right.length_squared() > 0.001:
			camera_right = camera_right.normalized()
		else:
			camera_right = Vector3.RIGHT
		camera_forward = -camera.global_basis.z
		camera_forward.y = 0.0
		if camera_forward.length_squared() > 0.001:
			camera_forward = camera_forward.normalized()
		else:
			camera_forward = Vector3.FORWARD
	else:
		camera_right = runner.global_basis.x
		camera_right.y = 0.0
		camera_right = camera_right.normalized() if camera_right.length_squared() > 0.001 else Vector3.RIGHT
		camera_forward = -runner.global_basis.z
		camera_forward.y = 0.0
		camera_forward = camera_forward.normalized() if camera_forward.length_squared() > 0.001 else Vector3.FORWARD

	var lateral_sign := 1.0
	var target := _candidate(camera_right, camera_forward, lateral_sign)
	_opacity = 1.0
	if camera != null and camera.is_position_behind(target + Vector3.UP * 0.30):
		lateral_sign = -1.0
		target = _candidate(camera_right, camera_forward, lateral_sign)
		if camera.is_position_behind(target + Vector3.UP * 0.30):
			_opacity = minf(_opacity, 0.25)
	var origin := runner.global_position + Vector3.UP * 1.0
	if _segment_blocked(origin, target + Vector3.UP * 0.25):
		lateral_sign = -lateral_sign
		target = _candidate(camera_right, camera_forward, lateral_sign)
		if _segment_blocked(origin, target + Vector3.UP * 0.25):
			var hit := _ray_hit(origin, target + Vector3.UP * 0.25)
			if not hit.is_empty():
				var ray_direction := (target - origin).normalized()
				target = Vector3(hit.position) - ray_direction * 0.18
				_opacity = minf(_opacity, 1.0 - OCCLUDED_TRANSPARENCY)
			else:
				_opacity = minf(_opacity, 0.48)

	target = _keep_in_perch_bounds(target)
	target = _raise_above_water(target)
	var planar_speed := Vector2(runner.velocity.x, runner.velocity.z).length()
	if planar_speed < 0.25:
		_idle_phase += maxf(delta, 0.0)
		target += Vector3(
			camera_right.x * sin(_idle_phase * 0.8) * 0.035,
			0.045 + sin(_idle_phase * 1.25) * 0.035,
			camera_right.z * sin(_idle_phase * 0.8) * 0.035
		)
	return target


func _candidate(camera_right: Vector3, camera_forward: Vector3, lateral_sign: float) -> Vector3:
	var target := runner.global_position \
		+ camera_right * (PERCH_SIDE_DISTANCE * lateral_sign) \
		+ Vector3.UP * PERCH_HEIGHT \
		+ camera_forward * PERCH_FORWARD_BIAS
	var camera := _render_camera()
	if camera != null:
		var runner_head := runner.global_position + Vector3.UP * 1.15
		var follower_center := target + Vector3.UP * 0.30
		if -camera.to_local(runner_head).z > camera.near and -camera.to_local(follower_center).z > camera.near:
			var runner_screen := camera.unproject_position(runner_head)
			var follower_screen := camera.unproject_position(follower_center)
			if absf(follower_screen.x - runner_screen.x) < get_viewport().get_visible_rect().size.x * 0.11:
				target += camera_right * (0.38 * lateral_sign)
		if camera.global_position.distance_to(follower_center) < 0.78:
			target += camera_right * (0.42 * lateral_sign)
	return target


func _keep_in_perch_bounds(target: Vector3) -> Vector3:
	var runner_origin := runner.global_position
	var offset := target - runner_origin
	if offset.length() > MAX_PERCH_DISTANCE:
		target = runner_origin + offset.normalized() * MAX_PERCH_DISTANCE
	return target


func _raise_above_water(target: Vector3) -> Vector3:
	if get_tree() == null:
		return target
	for node in get_tree().get_nodes_in_group(WATER_GROUP):
		if not node is WaterBody3D:
			continue
		var water := node as WaterBody3D
		if not water.is_inside_tree() or water.get_world_3d() != get_world_3d():
			continue
		if not water.contains_horizontal(target):
			continue
		var surface := water.get_surface_height_at(target)
		if is_finite(surface):
			target.y = maxf(target.y, surface + WATER_CLEARANCE)
	return target


func _update_facing_and_fade(delta: float) -> void:
	var camera := _render_camera()
	if camera != null:
		var toward_camera := camera.global_position - global_position
		toward_camera.y = 0.0
		if toward_camera.length_squared() > 0.001:
			var desired_yaw := atan2(-toward_camera.x, -toward_camera.z)
			rotation.y = lerp_angle(rotation.y, desired_yaw, 1.0 - exp(-9.0 * maxf(delta, 0.0)))
			if _ray_hit(camera.global_position, global_position + Vector3.UP * 0.30).size() > 0:
				_opacity = minf(_opacity, 0.34)
			else:
				_opacity = move_toward(_opacity, 1.0, maxf(delta, 0.0) * 2.5)
		if camera.is_position_behind(global_position + Vector3.UP * 0.30) \
				or camera.global_position.distance_to(global_position + Vector3.UP * 0.30) < 0.68:
			_opacity = minf(_opacity, 0.2)
		elif _crosses_runner_head(camera):
			_opacity = minf(_opacity, 0.2)
	# Keep the same camera clearance on Mobile and desktop renderers.
	fairy.visible = _opacity >= (0.45 if fairy.visible else 0.72)


func _crosses_runner_head(camera: Camera3D) -> bool:
	var head := runner.global_position + Vector3.UP * 1.13
	if -camera.to_local(head).z <= camera.near:
		return false
	var center := global_position + Vector3.UP * 0.23
	var difference := camera.unproject_position(center) - camera.unproject_position(head)
	var screen := get_viewport().get_visible_rect().size
	return absf(difference.x) < screen.x * 0.068 and absf(difference.y) < screen.y * 0.23


func _render_camera() -> Camera3D:
	if get_viewport() != null:
		var current := get_viewport().get_camera_3d()
		if is_instance_valid(current):
			return current
	if is_instance_valid(runner) and runner.camera_ctrl != null:
		return runner.camera_ctrl.active_camera
	return null


func _segment_blocked(from: Vector3, to: Vector3) -> bool:
	return not _ray_hit(from, to).is_empty()


func _ray_hit(from: Vector3, to: Vector3) -> Dictionary:
	if not is_inside_tree() or from.distance_squared_to(to) < 0.0001:
		return {}
	var world := get_world_3d()
	if world == null:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	query.collide_with_areas = false
	if is_instance_valid(runner):
		query.exclude = [runner.get_rid()]
	return world.direct_space_state.intersect_ray(query)
