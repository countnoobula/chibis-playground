extends Node3D

const MOSS_SHADER := preload("res://levels/first_steps/shaders/creek_cushion_response.gdshader")
const FOLIAGE_SHADER: Shader = preload("res://assets/environment/woodland/foliage.gdshader")
const LOTUS_BLOOM_SCENE := "res://assets/environment/woodland/valley_lotus/lotus_bloom.glb"
const GRASS_ENTER_RADIUS := 9.0
const GRASS_EXIT_RADIUS := 11.0
const FLOWER_RESPONSE_RADIUS := 1.5
const ROOTED_PLANT_ACTIVE_RADIUS := 2.2
const ROOTED_PLANT_CELL_SIZE := 8.0

const ROOTED_PLANT_SCENES := {
	"res://assets/environment/woodland/valley_flora/crossing_arching_bellflowers.glb": true,
	"res://assets/environment/woodland/valley_flora/mixed_bellflower_cluster.glb": true,
	"res://assets/environment/woodland/valley_flora/valley_bellflowers.glb": true,
	"res://assets/environment/woodland/valley_flora/valley_leaf_shrub.glb": true,
	"res://assets/environment/woodland/valley_understory/crossing_rounded_blossoms.glb": true,
	"res://assets/environment/woodland/valley_understory/painted_clover.glb": true,
	"res://assets/environment/woodland/valley_understory/painted_mixed_blooms.glb": true,
	"res://assets/environment/woodland/valley_understory/painted_shrub.glb": true,
	"res://assets/environment/woodland/valley_understory/painted_violets.glb": true,
	"res://assets/environment/woodland/valley_understory/painted_woodland_blooms.glb": true,
	"res://assets/environment/woodland/valley_understory/violet_tussock.glb": true,
	"res://assets/environment/woodland/valley_understory/woodland_blossoms.glb": true,
	"res://assets/environment/woodland/valley_lotus/lotus_bloom.glb": true,
	"res://assets/environment/woodland/forest/bellflower_arch.glb": true,
	"res://assets/environment/woodland/forest/clover_patch.glb": true,
	"res://assets/environment/woodland/forest/flower_cluster.glb": true,
	"res://assets/environment/woodland/forest/wildflower_sprout.glb": true,
	"res://assets/environment/woodland/clover_bank/bank_arch_tuft.glb": true,
	"res://assets/environment/woodland/clover_bank/bank_clover.glb": true,
	"res://assets/environment/woodland/clover_bank/bank_satin_grass.glb": true,
}

class PlantSpring:
	const GUST_BEND_PER_MPS := 0.026
	const SETTLED_BEND := 0.018
	const SETTLED_SPEED := 0.045

	var mesh: MeshInstance3D
	var meshes: Array[MeshInstance3D] = []
	var anchor: Node3D
	var reach: float
	var strength: float
	var cell := Vector2i.ZERO
	var bend := Vector3.ZERO
	var velocity := Vector3.ZERO

	func tick(player: Vector3, vertical_weight: float, delta: float, gust: Vector3 = Vector3.ZERO) -> void:
		var plant_position := anchor.global_position if is_instance_valid(anchor) else mesh.global_position
		var offset := plant_position - player
		offset.y = 0.0
		var weight := (1.0 - smoothstep(0.08, reach, offset.length())) * vertical_weight
		var direction := offset.normalized() if offset.length_squared() > 0.0025 else bend.normalized()
		var horizontal_gust := Vector3(gust.x, 0.0, gust.z).limit_length(3.0)
		var target := direction * strength * weight + Vector3.DOWN * strength * 0.28 * weight \
			+ horizontal_gust * GUST_BEND_PER_MPS
		velocity += (110.0 * (target - bend) - 14.0 * velocity) * delta
		bend += velocity * delta
		_write_bend()

	func reset() -> void:
		bend = Vector3.ZERO
		velocity = Vector3.ZERO
		_write_bend()

	func is_settled() -> bool:
		return bend.length() <= SETTLED_BEND and velocity.length() <= SETTLED_SPEED

	func _write_bend() -> void:
		var targets := meshes
		if targets.is_empty() and is_instance_valid(mesh):
			targets = [mesh]
		for target in targets:
			if not is_instance_valid(target) or not target.is_inside_tree():
				continue
			var basis := target.global_basis
			if absf(basis.determinant()) <= 0.00001:
				continue
			target.set_instance_shader_parameter("creek_contact_bend", basis.inverse() * bend)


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
var _grass_system: Node
var _grass_proxy: MeshInstance3D
var _grass_active := false
var _render_grass_interaction := false
var _local_plants_active := false
var _meadow_flowers: Dictionary[int, PlantSpring] = {}
var _rooted_plants: Dictionary[int, PlantSpring] = {}
var _rooted_plant_buckets: Dictionary = {}
var _active_rooted_plants: Dictionary[int, bool] = {}
var _level_root: Node

@onready var _meadow := $InteractiveMeadow


func _ready() -> void:
	response_enabled = not OS.get_cmdline_user_args().has("--vegetation-response=off")
	_level_root = runner.get_parent()
	process_priority = -1
	_setup_grass()
	var bloom := $Bellflower as Node3D
	bloom.global_position.y = terrain.data.get_height(bloom.global_position)
	flower.mesh = _mesh_in(bloom)
	flower.anchor = bloom
	flower.meshes = [flower.mesh]
	flower.reach = 0.65
	flower.strength = 0.28
	shrub.mesh = _mesh_in(leafy_plant)
	shrub.anchor = leafy_plant
	shrub.meshes = [shrub.mesh]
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
	_connect_rooted_plant_registry()
	set_physics_process(response_enabled)
	set_process(response_enabled)


func _setup_grass() -> void:
	_grass_system = get_tree().root.get_node("SimpleGrass")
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
	_grass_proxy.layers = 1 << (ChibiCameraController.GRASS_INTERACTION_LAYER - 1)
	_grass_proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_grass_proxy.position.y = 0.24
	_grass_proxy.visible = false
	runner.add_child(_grass_proxy)


func _process(_delta: float) -> void:
	if not _render_grass_interaction:
		return
	var player := runner.get_global_transform_interpolated().origin
	var active_radius := GRASS_EXIT_RADIUS if _grass_active else GRASS_ENTER_RADIUS
	var near_grass: bool = _meadow.update_grass_interaction(player, active_radius)
	if near_grass:
		_grass_system.set_player_position(player)
	if near_grass != _grass_active:
		_grass_active = near_grass
		_grass_proxy.visible = near_grass
		_grass_system.set_interactive(near_grass)


func _exit_tree() -> void:
	var tree := get_tree()
	if tree.node_added.is_connected(_on_scene_node_added):
		tree.node_added.disconnect(_on_scene_node_added)
	if tree.node_removed.is_connected(_on_scene_node_removed):
		tree.node_removed.disconnect(_on_scene_node_removed)
	if is_instance_valid(_grass_system):
		_grass_system.set_interactive(false)
		_grass_system.set_process(false)
	_rooted_plants.clear()
	_rooted_plant_buckets.clear()
	_active_rooted_plants.clear()
	_meadow_flowers.clear()


func _tick_meadow_flowers(player: Vector3, dry: bool, delta: float) -> void:
	var nearby: Array[MeshInstance3D] = _meadow.flowers_near(player, FLOWER_RESPONSE_RADIUS)
	for id in _meadow_flowers.keys():
		var plant := _meadow_flowers[id]
		if not is_instance_valid(plant.mesh) or not plant.mesh.is_inside_tree():
			_meadow_flowers.erase(id)
			continue
		var in_range := nearby.has(plant.mesh)
		if in_range:
			continue
		var gust := _field_gust_at(plant.mesh.global_position)
		plant.tick(player, 0.0, delta, gust)
		if gust.is_zero_approx() and plant.is_settled():
			plant.reset()
			_meadow_flowers.erase(id)
	for mesh in nearby:
		var id := mesh.get_instance_id()
		var plant: PlantSpring = _meadow_flowers.get(id)
		if plant == null:
			plant = PlantSpring.new()
			plant.mesh = mesh
			plant.anchor = mesh
			plant.meshes = [mesh]
			plant.reach = 0.50
			plant.strength = 0.17
			_meadow_flowers[id] = plant
		var height := player.y - mesh.global_position.y
		var weight := 1.0 - smoothstep(0.3, 0.8, absf(height)) if dry else 0.0
		plant.tick(player, weight, delta, _field_gust_at(mesh.global_position))


func _connect_rooted_plant_registry() -> void:
	var tree := get_tree()
	tree.node_added.connect(_on_scene_node_added)
	tree.node_removed.connect(_on_scene_node_removed)
	var dressing := _level_root.get_node_or_null("Dressing") if is_instance_valid(_level_root) else null
	if dressing != null:
		_register_plant_subtree(dressing)


func _register_plant_subtree(node: Node) -> void:
	if node is Node3D and _is_rooted_plant_scene_root(node as Node3D):
		_register_plant_root(node as Node3D)
	for child in node.get_children():
		_register_plant_subtree(child)


func _on_scene_node_added(node: Node) -> void:
	if _node_belongs_to_level(node) and node is Node3D and _is_rooted_plant_scene_root(node as Node3D):
		call_deferred("_register_plant_root", node)


func _on_scene_node_removed(node: Node) -> void:
	if node is Node3D:
		_unregister_plant_root(node as Node3D)


func _is_rooted_plant_scene_root(node: Node3D) -> bool:
	var scene_path := node.scene_file_path
	if not ROOTED_PLANT_SCENES.has(scene_path):
		return false
	var ancestor := node.get_parent()
	while ancestor != null:
		if ancestor.scene_file_path == scene_path:
			return false
		ancestor = ancestor.get_parent()
	return true


func _node_belongs_to_level(node: Node) -> bool:
	return is_instance_valid(_level_root) and (_level_root == node or _level_root.is_ancestor_of(node))


## Registers any eligible rooted flower/understory scene at this level, including
## late Scene Builder placements. The spring writes one shared bend to every
## foliage-shader mesh in the placement so petals and stems move together.
func _register_plant_root(root: Node3D) -> void:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return
	if _meadow != null and _meadow.is_ancestor_of(root):
		return
	if root == $Bellflower or root == leafy_plant:
		return
	if not ROOTED_PLANT_SCENES.has(root.scene_file_path):
		return
	var id := root.get_instance_id()
	if _rooted_plants.has(id):
		return
	var meshes: Array[MeshInstance3D] = []
	_collect_foliage_meshes(root, meshes, root.scene_file_path)
	if meshes.is_empty():
		return
	var spring := PlantSpring.new()
	spring.anchor = root
	spring.meshes = meshes
	spring.mesh = meshes[0]
	var path := root.scene_file_path
	if path.contains("shrub"):
		spring.reach = 0.82
		spring.strength = 0.28
	elif path.contains("clover") or path.contains("tussock") or path.contains("satin_grass") \
			or path.contains("sprout"):
		spring.reach = 0.52
		spring.strength = 0.13
	elif path.ends_with("/lotus_bloom.glb"):
		spring.reach = 0.55
		spring.strength = 0.14
	else:
		spring.reach = 0.72
		spring.strength = 0.23
	spring.cell = _plant_cell(root.global_position)
	_rooted_plants[id] = spring
	var plant_ids: Array = _rooted_plant_buckets.get(spring.cell, [])
	plant_ids.append(id)
	_rooted_plant_buckets[spring.cell] = plant_ids


func _unregister_plant_root(root: Node3D) -> void:
	if not is_instance_valid(root):
		return
	_unregister_plant_id(root.get_instance_id())


func _unregister_plant_id(id: int) -> void:
	var plant: PlantSpring = _rooted_plants.get(id)
	if plant == null:
		return
	var plant_ids: Array = _rooted_plant_buckets.get(plant.cell, [])
	plant_ids.erase(id)
	if plant_ids.is_empty():
		_rooted_plant_buckets.erase(plant.cell)
	else:
		_rooted_plant_buckets[plant.cell] = plant_ids
	_active_rooted_plants.erase(id)
	if is_instance_valid(plant.anchor) and plant.anchor.is_inside_tree():
		plant.reset()
	_rooted_plants.erase(id)


func get_active_plant_count() -> int:
	return _active_rooted_plants.size() + _meadow_flowers.size() + (2 if _local_plants_active else 0)


func _collect_foliage_meshes(node: Node, out: Array[MeshInstance3D], plant_scene_path: String) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			var has_foliage_surface := false
			for surface in mesh_instance.mesh.get_surface_count():
				var material := mesh_instance.get_active_material(surface)
				if material is ShaderMaterial and (material as ShaderMaterial).shader == FOLIAGE_SHADER:
					has_foliage_surface = true
					break
				# Lotus Bloom can still be represented by cached old imports until
				# AmbientBreeze installs its narrow foliage material fallback.
				if plant_scene_path == LOTUS_BLOOM_SCENE and material is StandardMaterial3D:
					has_foliage_surface = true
					break
			if has_foliage_surface:
				out.append(mesh_instance)
	for child in node.get_children():
		_collect_foliage_meshes(child, out, plant_scene_path)


func _tick_rooted_plants(player: Vector3, dry: bool, delta: float) -> void:
	var nearby := _rooted_plant_ids_near(player)
	for id in nearby:
		_active_rooted_plants[id] = true
	for id in _active_rooted_plants.keys():
		var plant: PlantSpring = _rooted_plants.get(id)
		if plant == null or not is_instance_valid(plant.anchor) or not plant.anchor.is_inside_tree():
			_unregister_plant_id(id)
			continue
		var in_range: bool = nearby.has(id)
		var height := player.y - plant.anchor.global_position.y
		var weight := 1.0 - smoothstep(0.3, 0.8, absf(height)) if dry and in_range else 0.0
		var gust := _field_gust_at(plant.anchor.global_position)
		plant.tick(player, weight, delta, gust)
		if not in_range and gust.is_zero_approx() and plant.is_settled():
			plant.reset()
			_active_rooted_plants.erase(id)


func _rooted_plant_ids_near(player: Vector3) -> Array[int]:
	var radius := ROOTED_PLANT_ACTIVE_RADIUS
	var first := _plant_cell(player - Vector3(radius, 0.0, radius))
	var last := _plant_cell(player + Vector3(radius, 0.0, radius))
	var nearby: Array[int] = []
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var plant_ids: Array = _rooted_plant_buckets.get(cell, [])
			for id: int in plant_ids:
				var plant: PlantSpring = _rooted_plants.get(id)
				if plant == null or not is_instance_valid(plant.anchor):
					continue
				if plant.anchor.global_position.distance_squared_to(player) <= radius * radius:
					nearby.append(id)
	return nearby


func _plant_cell(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / ROOTED_PLANT_CELL_SIZE), floori(position.z / ROOTED_PLANT_CELL_SIZE))


func _field_gust_at(position: Vector3) -> Vector3:
	var field := runner.wind_field if is_instance_valid(runner.wind_field) else null
	if field == null:
		return Vector3.ZERO
	var gust: Vector3 = field.flow_velocity_at(position)
	gust.y = 0.0
	return gust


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
	var dry := runner.get_active_water() == null
	_tick_rooted_plants(player, dry, delta)
	_tick_meadow_flowers(player, dry, delta)
	if player.distance_squared_to(_cushion.global_position) > GRASS_EXIT_RADIUS * GRASS_EXIT_RADIUS:
		if _local_plants_active:
			_local_plants_active = false
			flower.reset()
			shrub.reset()
			cushion_pose = Vector3.ZERO
			_cushion_velocity = Vector3.ZERO
			sole_contacts = [Vector3.ZERO, Vector3.ZERO]
			_upload_moss_pose()
		return
	_local_plants_active = true
	var grounded := dry and runner.is_on_floor() and runner.current_state == "Locomotion"
	var flower_height := player.y - flower.mesh.global_position.y
	var shrub_height := player.y - shrub.mesh.global_position.y
	flower.tick(player, 1.0 - smoothstep(0.3, 0.8, absf(flower_height)) if dry else 0.0,
		delta, _field_gust_at(flower.mesh.global_position))
	shrub.tick(player, 1.0 - smoothstep(0.3, 0.8, absf(shrub_height)) if dry else 0.0,
		delta, _field_gust_at(shrub.mesh.global_position))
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
