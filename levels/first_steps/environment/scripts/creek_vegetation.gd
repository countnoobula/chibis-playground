extends Node3D

const MOSS_SHADER := preload("res://levels/first_steps/shaders/creek_cushion_response.gdshader")
const GRASS_INTERACTION_LAYER := 17
const GRASS_ENTER_RADIUS := 9.0
const GRASS_EXIT_RADIUS := 11.0

class PlantSpring:
	var mesh: MeshInstance3D
	var reach: float
	var strength: float
	var bend := Vector3.ZERO
	var velocity := Vector3.ZERO

	func tick(player: Vector3, vertical_weight: float, delta: float) -> void:
		var offset := mesh.global_position - player
		offset.y = 0.0
		var weight := (1.0 - smoothstep(0.08, reach, offset.length())) * vertical_weight
		var direction := offset.normalized() if offset.length_squared() > 0.0025 else bend.normalized()
		var target := direction * strength * weight + Vector3.DOWN * strength * 0.28 * weight
		velocity += (110.0 * (target - bend) - 14.0 * velocity) * delta
		bend += velocity * delta
		mesh.set_instance_shader_parameter("creek_contact_bend", mesh.global_basis.inverse() * bend)

	func reset() -> void:
		bend = Vector3.ZERO
		velocity = Vector3.ZERO
		mesh.set_instance_shader_parameter("creek_contact_bend", bend)


@export var runner: ParkourController
@export var terrain: Terrain3D
@export var leafy_plant: Node3D


var flower := PlantSpring.new()
var shrub := PlantSpring.new()
var cushion_pose := Vector3.ZERO
var sole_contacts := [Vector3.ZERO, Vector3.ZERO]
var response_enabled := true
var _cushion: MeshInstance3D
var _moss_material: ShaderMaterial
var _moss_bounds: AABB
var _cushion_velocity := Vector3.ZERO
var _grass: MultiMeshInstance3D
var _grass_system: Node
var _grass_proxy: MeshInstance3D
var _grass_center: Vector2
var _grass_active := false
var _render_grass_interaction := false
var _local_plants_active := false
var _meadow_flowers: Array[PlantSpring] = []


func _ready() -> void:
	response_enabled = not OS.get_cmdline_user_args().has("--vegetation-response=off")
	process_priority = -1
	_setup_grass()
	$InteractiveMeadow.flowers_changed.connect(_sync_meadow_flowers)
	_sync_meadow_flowers()
	var bloom := $Bellflower as Node3D
	bloom.global_position.y = terrain.data.get_height(bloom.global_position)
	flower.mesh = _mesh_in(bloom)
	flower.reach = 0.65
	flower.strength = 0.28
	shrub.mesh = _mesh_in(leafy_plant)
	shrub.reach = 0.88
	shrub.strength = 0.36
	flower.mesh.extra_cull_margin = maxf(flower.mesh.extra_cull_margin, 0.35)
	shrub.mesh.extra_cull_margin = maxf(shrub.mesh.extra_cull_margin, 0.4)
	var moss := $TrailCushion as Node3D
	var ground: float = terrain.data.get_height(moss.global_position)
	var slope: Vector3 = terrain.data.get_normal(moss.global_position)
	moss.global_basis = Basis(Quaternion(Vector3.UP, slope.normalized())).scaled(Vector3.ONE * 0.44)
	moss.global_position.y = ground - 0.034
	_cushion = _mesh_in(moss)
	_setup_moss()
	set_physics_process(response_enabled)
	set_process(response_enabled)


func _setup_grass() -> void:
	var meadow := $InteractiveMeadow
	_grass = meadow.grass
	_grass_system = get_tree().root.get_node("SimpleGrass")
	_grass_center = meadow.paint_bounds.get_center()
	_grass_system.set_process(true)
	_render_grass_interaction = response_enabled and DisplayServer.get_name() != "headless"
	if not _render_grass_interaction:
		return
	var sphere := SphereMesh.new()
	sphere.radius = 0.37
	sphere.height = 0.74
	_grass_proxy = MeshInstance3D.new()
	_grass_proxy.name = "GrassInteractionProxy"
	_grass_proxy.mesh = sphere
	_grass_proxy.layers = 1 << (GRASS_INTERACTION_LAYER - 1)
	_grass_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass_proxy.position.y = 0.24
	_grass_proxy.visible = false
	runner.add_child(_grass_proxy)
	runner.camera_ctrl.active_camera.set_cull_mask_value(GRASS_INTERACTION_LAYER, false)


func _process(_delta: float) -> void:
	if not _render_grass_interaction:
		return
	var player := runner.get_global_transform_interpolated().origin
	var active_radius := GRASS_EXIT_RADIUS if _grass_active else GRASS_ENTER_RADIUS
	var near_grass := _distance_squared_to_patch(player) < active_radius * active_radius
	near_grass = near_grass and _grass.multimesh.instance_count > 0
	if near_grass:
		_grass_system.set_player_position(player)
	if near_grass != _grass_active:
		_grass_active = near_grass
		_grass.set("interactive", near_grass)
		_grass_proxy.visible = near_grass
		_grass_system.set_interactive(near_grass)


func _exit_tree() -> void:
	if is_instance_valid(_grass_system):
		_grass_system.set_interactive(false)
		_grass_system.set_process(false)


func _sync_meadow_flowers() -> void:
	_meadow_flowers.clear()
	for mesh: MeshInstance3D in $InteractiveMeadow.flower_meshes:
		var plant := PlantSpring.new()
		plant.mesh = mesh
		plant.reach = 0.50
		plant.strength = 0.17
		mesh.extra_cull_margin = maxf(mesh.extra_cull_margin, 0.22)
		_meadow_flowers.append(plant)


func _mesh_in(prop: Node3D) -> MeshInstance3D:
	if prop is MeshInstance3D:
		return prop
	return prop.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D


func _setup_moss() -> void:
	var base := _cushion.get_active_material(0) as StandardMaterial3D
	_moss_bounds = _cushion.get_aabb()
	var center := _moss_bounds.get_center()
	var half := _moss_bounds.size * 0.5
	_moss_material = ShaderMaterial.new()
	_moss_material.shader = MOSS_SHADER
	_moss_material.set_shader_parameter("base_color", base.albedo_color)
	_moss_material.set_shader_parameter("base_texture", base.albedo_texture)
	_moss_material.set_shader_parameter("normal_texture", base.normal_texture)
	_moss_material.set_shader_parameter("normal_strength", base.normal_scale)
	_moss_material.set_shader_parameter("roughness", base.roughness)
	_moss_material.set_shader_parameter("specular", base.metallic_specular)
	_moss_material.set_shader_parameter("uv_scale", Vector2(base.uv1_scale.x, base.uv1_scale.y))
	_moss_material.set_shader_parameter("uv_offset", Vector2(base.uv1_offset.x, base.uv1_offset.y))
	_moss_material.set_shader_parameter("footprint_bounds", Vector4(center.x, center.z, half.x, half.z))
	_moss_material.set_shader_parameter("height_bounds", Vector2(_moss_bounds.position.y, _moss_bounds.size.y))
	_cushion.set_surface_override_material(0, _moss_material)
	_cushion.extra_cull_margin = maxf(_cushion.extra_cull_margin, 0.22)


func _physics_process(delta: float) -> void:
	var player := runner.global_position
	if _distance_squared_to_patch(player) > GRASS_EXIT_RADIUS * GRASS_EXIT_RADIUS:
		if _local_plants_active:
			_local_plants_active = false
			flower.reset()
			shrub.reset()
			for plant in _meadow_flowers:
				plant.reset()
			cushion_pose = Vector3.ZERO
			_cushion_velocity = Vector3.ZERO
			sole_contacts = [Vector3.ZERO, Vector3.ZERO]
			_upload_moss_pose()
		return
	_local_plants_active = true
	var dry := runner.get_active_water() == null
	var grounded := dry and runner.is_on_floor() and runner.current_state == "Locomotion"
	var flower_height := player.y - flower.mesh.global_position.y
	var shrub_height := player.y - shrub.mesh.global_position.y
	flower.tick(player, 1.0 - smoothstep(0.3, 0.8, absf(flower_height)) if dry else 0.0, delta)
	shrub.tick(player, 1.0 - smoothstep(0.3, 0.8, absf(shrub_height)) if dry else 0.0, delta)
	for plant in _meadow_flowers:
		var height := player.y - plant.mesh.global_position.y
		plant.tick(player, 1.0 - smoothstep(0.3, 0.8, absf(height)) if dry else 0.0, delta)
	_update_contact(0, grounded, delta)
	_update_contact(1, grounded, delta)
	var body := _cushion.to_local(player)
	var pressure := (1.0 - smoothstep(0.45, 1.10, _radius_at(body))) if grounded else 0.0
	var speed := runner.get_real_velocity()
	speed.y = 0.0
	var lean := _cushion.global_basis.inverse() * (speed.limit_length(2.7) * 0.065 * pressure)
	var target := Vector3(lean.x, pressure * 0.21, lean.z)
	_cushion_velocity += (118.0 * (target - cushion_pose) - 8.2 * _cushion_velocity) * delta
	cushion_pose += _cushion_velocity * delta
	_upload_moss_pose()


func _upload_moss_pose() -> void:
	_moss_material.set_shader_parameter("cushion_pose", cushion_pose)
	_moss_material.set_shader_parameter("sole_left", sole_contacts[0])
	_moss_material.set_shader_parameter("sole_right", sole_contacts[1])


func _update_contact(side: int, grounded: bool, delta: float) -> void:
	var contact: Vector3 = sole_contacts[side]
	var weight := 0.0
	if grounded and runner.pose_mod != null:
		var planted := runner.pose_mod.get_ground_press_contact(side)
		var sole: Vector3 = planted.get("point", runner.pose_mod.get_visible_sole_world(side))
		if sole.is_finite() and absf(sole.y - runner.global_position.y) < 0.16:
			var local_sole := _cushion.to_local(sole)
			weight = 1.0 - smoothstep(0.60, 0.98, _radius_at(local_sole))
			if weight > 0.0:
				contact.x = local_sole.x
				contact.y = local_sole.z
	contact.z = move_toward(contact.z, weight, delta / (0.055 if weight > contact.z else 0.18))
	sole_contacts[side] = contact


func _radius_at(local_position: Vector3) -> float:
	var center := _moss_bounds.get_center()
	var half := _moss_bounds.size * 0.5
	return Vector2((local_position.x - center.x) / half.x, (local_position.z - center.z) / half.z).length()


func _distance_squared_to_patch(player: Vector3) -> float:
	return Vector2(player.x, player.z).distance_squared_to(_grass_center)
