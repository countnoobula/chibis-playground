extends Node
class_name PlantProximityResponse

const ACTIVE_RADIUS := 2.2
const CELL_SIZE := 8.0
const FOLIAGE_SHADER: Shader = preload("res://assets/environment/woodland/foliage.gdshader")
const PLANT_SPRING_SCRIPT := preload("res://features/vegetation/plant_response/plant_spring.gd")

@export var runner: ParkourController

var response_enabled := true
var _plants: Dictionary[int, PlantProximitySpring] = {}
var _plant_buckets: Dictionary = {}
var _active_plants: Dictionary[int, bool] = {}


func _ready() -> void:
	process_priority = -1
	var tree := get_tree()
	if not tree.node_removed.is_connected(_on_node_removed):
		tree.node_removed.connect(_on_node_removed)
	response_enabled = not OS.get_cmdline_user_args().has("--vegetation-response=off")
	set_physics_process(response_enabled and is_instance_valid(runner))


func bind_runner(target_runner: ParkourController) -> void:
	runner = target_runner
	response_enabled = not OS.get_cmdline_user_args().has("--vegetation-response=off")
	set_physics_process(response_enabled and is_instance_valid(runner))


## Explicitly registers a growable's currently visible stage. Heights are authored
## in world meters and compared with the runner's upright capsule height.
func register_plant(root: Node3D, foliage_meshes: Array[MeshInstance3D], active_stage_height: float,
		reach: float = 0.72, strength: float = 0.23) -> bool:
	return _register_plant(root, foliage_meshes, active_stage_height, reach, strength, true)


## Updates or registers a growable after its active growth stage changes.
## A stage at or above Chibi's standing height unregisters and resets its old meshes.
func set_plant_stage(root: Node3D, foliage_meshes: Array[MeshInstance3D], active_stage_height: float,
		reach: float = 0.72, strength: float = 0.23) -> bool:
	return _register_plant(root, foliage_meshes, active_stage_height, reach, strength, true)


## Registers existing Valley-authored foliage whose response predates stage sizing.
## New growables should use register_plant() and its standing-height check.
func register_authored_plant(root: Node3D, foliage_meshes: Array[MeshInstance3D],
		reach: float, strength: float) -> bool:
	return _register_plant(root, foliage_meshes, 0.0, reach, strength, false)


func unregister_plant(root: Node3D) -> void:
	if not is_instance_valid(root):
		return
	_remove_plant(root.get_instance_id())


func is_stage_eligible(active_stage_height: float) -> bool:
	if active_stage_height < 0.0 or not is_instance_valid(runner) or runner.config == null:
		return false
	var upright_scale := runner.global_basis.y.length()
	var standing_height := runner.config.capsule_height * upright_scale
	return active_stage_height < standing_height


func get_registered_plant_count() -> int:
	return _plants.size()


func get_active_plant_count() -> int:
	return _active_plants.size()


func _register_plant(root: Node3D, foliage_meshes: Array[MeshInstance3D], active_stage_height: float,
		reach: float, strength: float, enforce_height: bool) -> bool:
	if not is_instance_valid(root) or not root.is_inside_tree():
		return false
	var id := root.get_instance_id()
	if enforce_height and not is_stage_eligible(active_stage_height):
		_remove_plant(id)
		return false
	var valid_meshes: Array[MeshInstance3D] = []
	for mesh_instance in foliage_meshes:
		if is_instance_valid(mesh_instance) and mesh_instance.is_inside_tree() \
				and (not enforce_height or _has_foliage_shader(mesh_instance)):
			valid_meshes.append(mesh_instance)
	if valid_meshes.is_empty():
		_remove_plant(id)
		return false

	# Reset the previous stage before replacing its targets so no live mesh keeps
	# an old per-instance bend after a growth transition.
	_remove_plant(id)
	var spring: PlantProximitySpring = PLANT_SPRING_SCRIPT.new()
	spring.anchor = root
	spring.mesh = valid_meshes[0]
	spring.meshes = valid_meshes
	spring.reach = maxf(0.08, reach)
	spring.strength = maxf(0.0, strength)
	spring.cell = _plant_cell(root.global_position)
	_plants[id] = spring
	var plant_ids: Array = _plant_buckets.get(spring.cell, [])
	plant_ids.append(id)
	_plant_buckets[spring.cell] = plant_ids
	return true


func _has_foliage_shader(mesh_instance: MeshInstance3D) -> bool:
	if mesh_instance.mesh == null:
		return false
	for surface in mesh_instance.mesh.get_surface_count():
		var material := mesh_instance.get_active_material(surface)
		if material is ShaderMaterial and (material as ShaderMaterial).shader == FOLIAGE_SHADER:
			return true
	return false


func _remove_plant(id: int) -> void:
	var spring: PlantProximitySpring = _plants.get(id)
	if spring == null:
		return
	var plant_ids: Array = _plant_buckets.get(spring.cell, [])
	plant_ids.erase(id)
	if plant_ids.is_empty():
		_plant_buckets.erase(spring.cell)
	else:
		_plant_buckets[spring.cell] = plant_ids
	_active_plants.erase(id)
	spring.reset()
	_plants.erase(id)


func _on_node_removed(node: Node) -> void:
	if node is Node3D:
		_remove_plant(node.get_instance_id())


func _physics_process(delta: float) -> void:
	if not is_instance_valid(runner):
		set_physics_process(false)
		return
	var player := runner.global_position
	var dry := runner.get_active_water() == null
	var nearby := _plant_ids_near(player)
	for id in nearby:
		_active_plants[id] = true
	for id in _active_plants.keys():
		var spring: PlantProximitySpring = _plants.get(id)
		if spring == null or not is_instance_valid(spring.anchor) or not spring.anchor.is_inside_tree():
			_remove_plant(id)
			continue
		var in_range: bool = nearby.has(id)
		var height := player.y - spring.anchor.global_position.y
		var weight := 1.0 - smoothstep(0.3, 0.8, absf(height)) if dry and in_range else 0.0
		var gust := _field_gust_at(spring.anchor.global_position)
		spring.tick(player, weight, delta, gust)
		if not in_range and gust.is_zero_approx() and spring.is_settled():
			spring.reset()
			_active_plants.erase(id)


func _plant_ids_near(player: Vector3) -> Array[int]:
	var first := _plant_cell(player - Vector3(ACTIVE_RADIUS, 0.0, ACTIVE_RADIUS))
	var last := _plant_cell(player + Vector3(ACTIVE_RADIUS, 0.0, ACTIVE_RADIUS))
	var nearby: Array[int] = []
	for z in range(first.y, last.y + 1):
		for x in range(first.x, last.x + 1):
			var cell := Vector2i(x, z)
			var plant_ids: Array = _plant_buckets.get(cell, [])
			for id: int in plant_ids:
				var spring: PlantProximitySpring = _plants.get(id)
				if spring == null or not is_instance_valid(spring.anchor):
					continue
				if spring.anchor.global_position.distance_squared_to(player) <= ACTIVE_RADIUS * ACTIVE_RADIUS:
					nearby.append(id)
	return nearby


func _plant_cell(position: Vector3) -> Vector2i:
	return Vector2i(floori(position.x / CELL_SIZE), floori(position.z / CELL_SIZE))


func _field_gust_at(position: Vector3) -> Vector3:
	var field := runner.wind_field if is_instance_valid(runner.wind_field) else null
	if field == null:
		return Vector3.ZERO
	var gust: Vector3 = field.flow_velocity_at(position)
	gust.y = 0.0
	return gust


func _exit_tree() -> void:
	var tree := get_tree()
	if tree != null and tree.node_removed.is_connected(_on_node_removed):
		tree.node_removed.disconnect(_on_node_removed)
	for id in _plants.keys():
		_remove_plant(id)
