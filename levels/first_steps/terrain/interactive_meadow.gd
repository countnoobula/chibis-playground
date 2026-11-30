@tool
extends Node3D

signal flowers_changed

const PAINT_ID := 4
const GRASS_SPACING := 0.17
const FLOWER_SPACING := 1.15
const CHECK_INTERVAL := 0.20
const FOOTPRINT_MARGIN := 0.08
const GRASS_STYLE := preload("res://levels/first_steps/terrain/creek_grass.scn")
const GRASS_MATERIAL := preload("res://addons/simplegrasstextured/materials/grass.tres")
const GRASS_TINT := preload("res://levels/first_steps/terrain/creek_grass_tinted.gdshader")
const FLOWER := preload("res://assets/environment/woodland/valley_flora/valley_bellflowers.glb")
const WOODLAND := "res://assets/environment/woodland/"

class Footprint:
	var inverse: Transform3D
	var center: Vector2
	var half: Vector2
	var bottom: float
	var top: float

	func covers(position: Vector3) -> bool:
		if position.y < bottom - 0.22 or position.y > top + 0.12:
			return false
		var local := inverse * position
		return ((Vector2(local.x, local.z) - center) / half).length_squared() <= 1.0

@export var terrain: Terrain3D
@export var paint_bounds := Rect2(-24.0, -10.0, 7.0, 5.0)
@export var authored_clearings: Array[Node3D]

var grass: MultiMeshInstance3D
var grass_positions: PackedVector3Array
var flower_positions: PackedVector3Array
var flower_meshes: Array[MeshInstance3D] = []
var last_refresh_ms := 0.0
var _candidate_grass: Array[Transform3D] = []
var _candidate_flowers: PackedVector3Array
var _flower_nodes: Array[Node3D] = []
var _stone_meshes: Array[MeshInstance3D] = []
var _stone_state: Dictionary = {}
var _coverage_cache: Dictionary = {}
var _rescan_needed := true
var _paint_changed := true
var _next_check := 0.0


func _ready() -> void:
	if terrain == null or terrain.data == null:
		return
	_create_grass()
	terrain.data.control_maps_changed.connect(_queue_paint_refresh)
	terrain.data.height_maps_changed.connect(_queue_paint_refresh)
	get_tree().node_added.connect(_scene_node_changed)
	get_tree().node_removed.connect(_scene_node_changed)
	_refresh()


func _create_grass() -> void:
	var style := GRASS_STYLE.instantiate() as MultiMeshInstance3D
	if Engine.is_editor_hint():
		grass = MultiMeshInstance3D.new()
		grass.multimesh = style.multimesh
		var preview_material := GRASS_MATERIAL.duplicate() as ShaderMaterial
		for setting in [&"albedo", &"texture_albedo", &"alpha_scissor_threshold", &"light_mode",
				&"specular", &"scale_h", &"scale_w", &"scale_var", &"grass_strength"]:
			preview_material.set_shader_parameter(setting, style.get(setting))
		grass.material_override = preview_material
		style.free()
	else:
		grass = style
	grass.name = "CreekGrass"
	add_child(grass)
	var material := grass.material_override as ShaderMaterial
	var values: Dictionary[StringName, Variant] = {}
	for property in material.shader.get_shader_uniform_list():
		var uniform_name := StringName(property["name"])
		values[uniform_name] = material.get_shader_parameter(uniform_name)
	material.shader = GRASS_TINT
	for uniform_name in values:
		material.set_shader_parameter(uniform_name, values[uniform_name])
	material.set_shader_parameter("interactive_mode", false)


func _queue_paint_refresh() -> void:
	_paint_changed = true
	_next_check = CHECK_INTERVAL


func _scene_node_changed(node: Node) -> void:
	if node is Node3D and _is_stone(node):
		_rescan_needed = true


func _process(delta: float) -> void:
	if grass == null:
		return
	_next_check -= delta
	if _next_check <= 0.0:
		_next_check = CHECK_INTERVAL
		_refresh()


func _refresh() -> void:
	var start := Time.get_ticks_usec()
	if _rescan_needed:
		_rescan_needed = false
		_stone_meshes.clear()
		var valley := terrain.get_parent()
		for node in valley.find_children("*", "Node3D", true, false):
			if _is_stone(node):
				var mesh := _stone_base_mesh(node)
				if mesh != null:
					_stone_meshes.append(mesh)
		for prop in authored_clearings:
			var mesh := _mesh_in(prop)
			if mesh != null:
				_stone_meshes.append(mesh)
	var next_state: Dictionary = {}
	for mesh in _stone_meshes:
		if is_instance_valid(mesh) and mesh.visible and mesh.is_visible_in_tree():
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			if paint_bounds.grow(FOOTPRINT_MARGIN).intersects(Rect2(box.position.x, box.position.z, box.size.x, box.size.z)):
				next_state[mesh] = mesh.global_transform
	if not _paint_changed and next_state == _stone_state:
		return
	_stone_state = next_state
	if _paint_changed:
		_paint_changed = false
		_resample_paint()
	var footprints: Array[Footprint] = []
	for mesh: MeshInstance3D in _stone_state:
		var transform: Transform3D = _stone_state[mesh]
		var bounds := mesh.get_aabb()
		var box: AABB = transform * bounds
		var footprint := Footprint.new()
		footprint.inverse = transform.affine_inverse()
		footprint.center = Vector2(bounds.get_center().x, bounds.get_center().z)
		var margin := Vector2(FOOTPRINT_MARGIN / transform.basis.x.length(),
			FOOTPRINT_MARGIN / transform.basis.z.length())
		footprint.half = Vector2(bounds.size.x, bounds.size.z) * 0.5 + margin
		footprint.bottom = box.position.y
		footprint.top = box.end.y
		footprints.append(footprint)
	_refresh_grass(footprints)
	_refresh_flowers(footprints)
	last_refresh_ms = (Time.get_ticks_usec() - start) / 1000.0


func _is_stone(node: Node) -> bool:
	if node.is_in_group("meadow_vegetation_blocker"):
		return true
	var path := node.scene_file_path
	if not path.begins_with(WOODLAND):
		return false
	var variations := path.begins_with(WOODLAND + "boulder_variants/") or path.begins_with(WOODLAND + "valley_cliffs/")
	var name := path.get_file().to_lower()
	return variations or name.contains("boulder") or name.contains("rock") or name.contains("stone")


func _mesh_in(node: Node) -> MeshInstance3D:
	if not is_instance_valid(node):
		return null
	if node is MeshInstance3D and node.mesh != null:
		return node
	for child in node.find_children("*", "MeshInstance3D", true, false):
		if child.mesh != null:
			return child
	return null


func _stone_base_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and node.mesh != null:
		return node
	var widest: MeshInstance3D
	var max_area := 0.0
	for child: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if child.mesh != null:
			var size := child.get_aabb().size * child.global_basis.get_scale().abs()
			var area := size.x * size.z
			if area > max_area:
				max_area = area
				widest = child
	return widest


func _resample_paint() -> void:
	_coverage_cache.clear()
	_candidate_grass.clear()
	_candidate_flowers.clear()
	var random := RandomNumberGenerator.new()
	random.seed = 1771
	var steps := Vector2i((paint_bounds.size / GRASS_SPACING).ceil())
	for z in range(steps.y):
		for x in range(steps.x):
			var point := paint_bounds.position + (Vector2(x, z) + Vector2(random.randf(), random.randf())) * GRASS_SPACING
			var density := random.randf()
			var size := random.randf_range(0.83, 1.19)
			var angle := random.randf_range(0.0, TAU)
			if paint_bounds.has_point(point) and density < _coverage(point):
				var origin := _root_at(point)
				if origin.is_finite():
					_candidate_grass.append(Transform3D(Basis(Vector3.UP, angle).scaled(Vector3.ONE * size), origin))
	random.seed = 245
	steps = Vector2i((paint_bounds.size / FLOWER_SPACING).ceil())
	for z in range(steps.y):
		for x in range(steps.x):
			var point := paint_bounds.position + (Vector2(x, z) + Vector2(
				random.randf_range(0.24, 0.75), random.randf_range(0.24, 0.75))) * FLOWER_SPACING
			if paint_bounds.has_point(point) and _coverage(point) >= 0.62:
				var origin := _root_at(point)
				if origin.is_finite():
					_candidate_flowers.append(origin)


func _coverage(point: Vector2) -> float:
	var grid := point / terrain.vertex_spacing
	var vertex := Vector2i(grid.floor())
	var blend := grid - grid.floor()
	var bottom := lerpf(_weight(vertex), _weight(vertex + Vector2i.RIGHT), blend.x)
	var top := lerpf(_weight(vertex + Vector2i.DOWN), _weight(vertex + Vector2i.ONE), blend.x)
	return lerpf(bottom, top, blend.y)


func _weight(vertex: Vector2i) -> float:
	if _coverage_cache.has(vertex):
		return _coverage_cache[vertex]
	var point := Vector2(vertex) * terrain.vertex_spacing
	var paint := terrain.data.get_texture_id(Vector3(point.x, 0.0, point.y))
	var weight := 0.0
	if paint.is_finite():
		weight = (1.0 - paint.z if int(paint.x) == PAINT_ID else 0.0) + (paint.z if int(paint.y) == PAINT_ID else 0.0)
	_coverage_cache[vertex] = weight
	return weight


func _root_at(point: Vector2) -> Vector3:
	var pos := Vector3(point.x, 0.0, point.y)
	pos.y = terrain.data.get_height(pos)
	return pos


func _covered(point: Vector3, footprints: Array[Footprint]) -> bool:
	for footprint in footprints:
		if footprint.covers(point):
			return true
	return false


func _refresh_grass(footprints: Array[Footprint]) -> void:
	var transforms: Array[Transform3D] = []
	var positions := PackedVector3Array()
	for transform in _candidate_grass:
		if not _covered(transform.origin, footprints):
			positions.append(transform.origin)
			transforms.append(Transform3D(transform.basis, grass.to_local(transform.origin)))
	if positions == grass_positions and grass.multimesh.instance_count == positions.size():
		return
	grass_positions = positions
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = grass.multimesh.mesh
	mesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		mesh.set_instance_transform(index, transforms[index])
	var runtime := not Engine.is_editor_hint()
	var was_interactive: bool = runtime and grass.get("interactive")
	if was_interactive:
		grass.set("interactive", false)
	grass.multimesh = mesh
	if runtime and DisplayServer.get_name() != "headless":
		var bounds := mesh.get_aabb().size
		grass.set("baked_height_map", grass.call("_create_height_map_image", false)
			if bounds.x > 0.0 and bounds.z > 0.0 and mesh.instance_count > 0 else null)
		if was_interactive and mesh.instance_count > 0:
			grass.set("interactive", true)


func _refresh_flowers(footprints: Array[Footprint]) -> void:
	var positions := PackedVector3Array()
	for position in _candidate_flowers:
		if not _covered(position, footprints):
			positions.append(position)
	if positions == flower_positions:
		return
	flower_positions = positions
	for node in _flower_nodes:
		remove_child(node)
		node.queue_free()
	_flower_nodes.clear()
	flower_meshes.clear()
	for position in positions:
		var bloom := FLOWER.instantiate() as Node3D
		add_child(bloom)
		bloom.global_position = position
		bloom.scale = Vector3.ONE * 0.42
		bloom.rotation.y = fposmod(position.x * 4.0 + position.z * 9.0, TAU)
		_flower_nodes.append(bloom)
		flower_meshes.append(_mesh_in(bloom))
	flowers_changed.emit()
