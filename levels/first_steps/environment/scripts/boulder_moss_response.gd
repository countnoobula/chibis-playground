extends Node3D

const PRESS_SHADER: Shader = preload("res://levels/first_steps/shaders/boulder_moss_press.gdshader")
const BODY_GROUP := &"compressible_moss_boulder"
const FADE_IN := 0.040
const RECOVERY := 0.20
const SURFACE_TOLERANCE := 0.055


class MossSurface:
	var mesh: MeshInstance3D
	var material: ShaderMaterial
	var faces: PackedVector3Array
	var contacts := PackedVector4Array([Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
	var last_support_points := PackedVector3Array([Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF])
	var surface_points := PackedVector3Array([Vector3.INF, Vector3.INF, Vector3.INF, Vector3.INF])

	func project(point: Vector3, normal: Vector3) -> Vector3:
		var from := mesh.to_local(point + normal * SURFACE_TOLERANCE)
		var to := mesh.to_local(point - normal * SURFACE_TOLERANCE)
		if not mesh.get_aabb().intersects_segment(from, to):
			return Vector3.INF
		var best_position := Vector3.INF
		var best_distance := INF
		for i in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(from, to, faces[i], faces[i + 1], faces[i + 2])
			if hit is Vector3:
				var world_hit := mesh.to_global(hit)
				var distance := world_hit.distance_squared_to(point)
				if distance < best_distance:
					best_distance = distance
					best_position = world_hit
		return best_position


var _runner: ParkourController
var _receivers: Dictionary[Node3D, MossSurface] = {}


func setup(valley: Node3D, runner: ParkourController) -> void:
	_runner = runner
	for body in get_tree().get_nodes_in_group(BODY_GROUP):
		if not valley.is_ancestor_of(body):
			continue
		var rock := body.get_node_or_null("Rock")
		if rock == null:
			continue
		for model in rock.find_children("*", "MeshInstance3D", true, false):
			var mesh := model as MeshInstance3D
			if mesh.mesh == null:
				continue
			for surface_index in mesh.mesh.get_surface_count():
				var base := mesh.get_active_material(surface_index) as StandardMaterial3D
				if base != null and base.resource_name.to_lower().ends_with(" moss"):
					_install(body, mesh, surface_index, base)
	set_physics_process(not _receivers.is_empty())


func _install(body: Node3D, mesh: MeshInstance3D, surface_index: int, base: StandardMaterial3D) -> void:
	var receiver := MossSurface.new()
	receiver.mesh = mesh
	receiver.material = ShaderMaterial.new()
	receiver.material.shader = PRESS_SHADER
	receiver.material.set_shader_parameter("base_color", base.albedo_color)
	receiver.material.set_shader_parameter("base_texture", base.albedo_texture)
	receiver.material.set_shader_parameter("roughness", base.roughness)
	receiver.material.set_shader_parameter("base_specular", base.metallic_specular)
	receiver.material.set_shader_parameter("water_caustic_strength", 0.0)
	receiver.material.set_shader_parameter("moss_contacts", receiver.contacts)
	mesh.set_surface_override_material(surface_index, receiver.material)
	mesh.extra_cull_margin = maxf(mesh.extra_cull_margin, 0.03)
	# Use the drawn moss triangles when accepting a contact on the rock's hull.
	var arrays := mesh.mesh.surface_get_arrays(surface_index)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if indices == null or indices.is_empty():
		receiver.faces = vertices
	else:
		receiver.faces.resize(indices.size())
		for i in indices.size():
			receiver.faces[i] = vertices[indices[i]]
	_receivers[body] = receiver


func _physics_process(delta: float) -> void:
	var pose := _runner.pose_mod
	if pose == null:
		return
	var contacts := [_foot_contact(pose, 0), _foot_contact(pose, 1),
		pose.get_hand_press_contact(0), pose.get_hand_press_contact(1)]
	for body in _receivers:
		var receiver := _receivers[body]
		var dirty := false
		for side in contacts.size():
			var contact: Dictionary = contacts[side]
			var sample := receiver.contacts[side]
			var desired := 0.0
			if contact.get("support") == body:
				var support_point: Vector3 = contact.point
				if not receiver.last_support_points[side].is_finite() \
						or receiver.last_support_points[side].distance_squared_to(support_point) > 0.0004:
					receiver.last_support_points[side] = support_point
					receiver.surface_points[side] = receiver.project(support_point, contact.normal)
				var surface_point := receiver.surface_points[side]
				if surface_point.is_finite():
					sample.x = surface_point.x
					sample.y = surface_point.y
					sample.z = surface_point.z
					desired = 1.0
			else:
				receiver.last_support_points[side] = Vector3.INF
			sample.w = move_toward(sample.w, desired, delta / (FADE_IN if desired > 0.0 else RECOVERY))
			if sample != receiver.contacts[side]:
				receiver.contacts[side] = sample
				dirty = true
		if dirty:
			receiver.material.set_shader_parameter("moss_contacts", receiver.contacts)


func _foot_contact(pose: ChibiPoseModifier, side: int) -> Dictionary:
	var planted := pose.get_ground_press_contact(side)
	if not planted.is_empty() or _runner.current_state != "Locomotion" \
			or not _runner.is_on_floor() or _runner.resolved_planar_speed < 0.65:
		return planted
	# Curved shoulders can prevent a full IK anchor. Only accept an animated sole
	# close to the physical surface of a boulder currently supporting the runner.
	for index in _runner.get_slide_collision_count():
		var floor_contact := _runner.get_slide_collision(index)
		var body := floor_contact.get_collider() as Node3D
		if not _receivers.has(body) or floor_contact.get_normal().y < 0.55:
			continue
		var sole := pose.get_visible_sole_world(side)
		if not sole.is_finite():
			return {}
		var query := PhysicsRayQueryParameters3D.create(
			sole + Vector3.UP * 0.045, sole - Vector3.UP * 0.035, 1, [_runner.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if hit.get("collider") == body:
			return {"support": body, "point": hit.position, "normal": hit.normal}
	return {}
