extends Node3D

const DECK_SHADER := preload("res://levels/rooftop_gym/shaders/rooftop_reflective_deck.gdshader")
const CAPTURE_LAYER := 1 << 18
const RECEIVER_LAYER := 1 << 19
const CENTER := Vector3(1.0, 1.25, -0.5)
const COVERAGE := Vector3(18.0, 6.0, 24.0)

var _deck: MeshInstance3D
var _lane: MeshInstance3D
var _captured_layer_masks: Dictionary = {}
var _receivers: Array[Dictionary] = []
var _probe: ReflectionProbe
var _deck_material: ShaderMaterial
var _lane_material: BaseMaterial3D


func setup(gym: Node3D) -> void:
	_deck = gym.get_node("RooftopDeck/MainDeck/Body") as MeshInstance3D
	_lane = gym.get_node("Zone1_FlowAndSlides/VaultLane") as MeshInstance3D
	var zone := gym.get_node("Zone1_FlowAndSlides")
	for body in zone.get_children():
		if not body is StaticBody3D:
			continue
		for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
			_captured_layer_masks[mesh] = mesh.layers


func apply_film(wetness: float) -> void:
	if _receivers.is_empty():
		_bind_receivers()
	_deck_material.set_shader_parameter("wetness", wetness)
	var lane_finish := _receivers[1].material as BaseMaterial3D
	_lane_material.roughness = lerpf(lane_finish.roughness, 0.065, wetness)
	_lane_material.metallic_specular = lerpf(lane_finish.metallic_specular, 0.77, wetness)
	_lane_material.albedo_color = lane_finish.albedo_color.lerp(Color("#959fae"), wetness * 0.55)


func set_probe_active(active: bool) -> void:
	if active == is_instance_valid(_probe):
		return
	if not active:
		remove_child(_probe)
		_probe.queue_free()
		_probe = null
		for mesh in _captured_layer_masks:
			if is_instance_valid(mesh):
				mesh.layers = _captured_layer_masks[mesh]
		return
	for mesh in _captured_layer_masks:
		if is_instance_valid(mesh):
			mesh.layers |= CAPTURE_LAYER
	_probe = ReflectionProbe.new()
	_probe.name = "DeckStaticProbe"
	_probe.update_mode = ReflectionProbe.UPDATE_ONCE
	_probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	_probe.box_projection = true
	_probe.enable_shadows = false
	_probe.intensity = 1.10
	_probe.size = COVERAGE
	_probe.position = CENTER
	_probe.origin_offset = Vector3(0.0, -1.08, 3.2)
	_probe.blend_distance = 1.6
	_probe.cull_mask = CAPTURE_LAYER
	_probe.reflection_mask = RECEIVER_LAYER
	add_child(_probe)


func restore() -> void:
	set_probe_active(false)
	for receiver in _receivers:
		var mesh: MeshInstance3D = receiver.mesh
		if is_instance_valid(mesh):
			mesh.material_override = receiver.material
			mesh.material_overlay = receiver.overlay
			mesh.layers = receiver.layers
	_receivers.clear()


func _bind_receivers() -> void:
	var dry_deck := _deck.material_override as ShaderMaterial
	_deck_material = ShaderMaterial.new()
	_deck_material.shader = DECK_SHADER
	for parameter in dry_deck.shader.get_shader_uniform_list():
		var value: Variant = dry_deck.get_shader_parameter(parameter.name)
		if value != null:
			_deck_material.set_shader_parameter(parameter.name, value)
	_deck_material.set_shader_parameter("film_bounds",
		Vector4(CENTER.x, CENTER.z, COVERAGE.x * 0.5, COVERAGE.z * 0.5))
	_lane_material = _lane.material_override.duplicate() as BaseMaterial3D
	_bind(_deck, _deck_material)
	_bind(_lane, _lane_material)


func _bind(mesh: MeshInstance3D, material: Material) -> void:
	_receivers.append({"mesh": mesh, "material": mesh.material_override, "overlay": mesh.material_overlay, "layers": mesh.layers})
	mesh.material_override = material
	mesh.material_overlay = null
	mesh.layers |= RECEIVER_LAYER
