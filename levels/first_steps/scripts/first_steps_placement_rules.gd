class_name FirstStepsPlacementRules
extends RefCounted

## The authored clearing permit and physical placement checks used by the loaded world.

const CLEARING_BOUNDS := Rect2(26.0, 8.0, 18.0, 16.0)
const APPROACH_START := Vector2(26.0, 15.0)
const APPROACH_TURN := Vector2(32.0, 15.0)
const LANDMARK := Vector2(35.5, 13.6)
const PATH_HALF_WIDTH := 0.9
const PLACEMENT_REACH_M := 6.0
const FOOTPRINT_SAMPLE_AXES: Array[Vector3] = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]

var terrain: Terrain3D
var water: WaterBody3D
var streamer: WorldChunkStreamer
var _probe := CylinderShape3D.new()


func _init(ground: Terrain3D, water_body: WaterBody3D, chunks: WorldChunkStreamer) -> void:
	terrain = ground
	water = water_body
	streamer = chunks


func validate(actor_position: Vector3, target: Vector3, definition: ColonyPlaceableDefinition,
		occupied_records: Array) -> Dictionary:
	if not target.is_finite() or not actor_position.is_finite() or definition == null:
		return _reject(&"invalid_target", actor_position)
	if terrain == null or terrain.data == null:
		return _reject(&"ground_unavailable", target)
	var ground_position := target
	ground_position.y = terrain.data.get_height(target)
	if not ground_position.is_finite():
		return _reject(&"ground_unavailable", target)
	var point := Vector2(target.x, target.z)
	var radius := definition.footprint_radius_m
	if not CLEARING_BOUNDS.grow(-radius).has_point(point):
		return _reject(&"outside_clearing", ground_position)
	if actor_position.distance_to(ground_position) > PLACEMENT_REACH_M:
		return _reject(&"out_of_reach", ground_position)
	if Vector2(actor_position.x, actor_position.z).distance_to(point) < radius + 0.35:
		return _reject(&"too_close", ground_position)
	if _blocks_path(point, radius):
		return _reject(&"path_clearance", ground_position)
	var cell := streamer.cell_for_position(ground_position)
	if not streamer.is_chunk_ready(cell):
		return _reject(&"chunk_loading", ground_position)
	var max_slope_cos := cos(deg_to_rad(definition.max_slope_degrees))
	var center_result := _check_ground(ground_position, max_slope_cos)
	if not center_result.is_empty():
		return _reject(center_result, ground_position)
	for axis in FOOTPRINT_SAMPLE_AXES:
		var spot := ground_position + axis * radius
		spot.y = terrain.data.get_height(spot)
		var result := _check_ground(spot, max_slope_cos)
		if not result.is_empty():
			return _reject(result, ground_position)
	if _is_occupied(point, radius, occupied_records) or _hits_existing_body(ground_position, radius):
		return _reject(&"occupied", ground_position)
	return {
		"ok": true,
		"position": ground_position,
		"transform": Transform3D(Basis.IDENTITY, ground_position),
		"cell": cell,
		"chunk_id": StringName("first_steps/%d/%d" % [cell.x, cell.y]),
	}


func _reject(reason: StringName, position: Vector3) -> Dictionary:
	return {"ok": false, "reason": reason, "position": position}


func _check_ground(spot: Vector3, max_slope_cos: float) -> StringName:
	if not spot.is_finite():
		return &"ground_unavailable"
	if water != null and water.contains_horizontal(spot) \
			and water.get_surface_height_at(spot) > spot.y + 0.03:
		return &"water"
	var normal: Vector3 = terrain.data.get_normal(spot)
	if not normal.is_finite() or normal.dot(Vector3.UP) < max_slope_cos:
		return &"steep_ground"
	return &""


func _blocks_path(point: Vector2, radius: float) -> bool:
	var distance := minf(
		point.distance_to(Geometry2D.get_closest_point_to_segment(point, APPROACH_START, APPROACH_TURN)),
		point.distance_to(Geometry2D.get_closest_point_to_segment(point, APPROACH_TURN, LANDMARK))
	)
	return distance < PATH_HALF_WIDTH + radius


func _is_occupied(point: Vector2, radius: float, records: Array) -> bool:
	for record: Dictionary in records:
		var placement: Transform3D = record.transform
		var center := Vector2(placement.origin.x, placement.origin.z)
		if center.distance_to(point) < radius + float(record.get("footprint_radius_m", 0.0)):
			return true
	return false


func _hits_existing_body(position: Vector3, radius: float) -> bool:
	_probe.radius = radius
	_probe.height = 1.15
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform.origin = position + Vector3.UP * 0.9
	query.collision_mask = 1 | 2 | 4 # World, players, and climbable scenery.
	for hit: Dictionary in terrain.get_world_3d().direct_space_state.intersect_shape(query, 12):
		var body: Object = hit.collider
		if body != null and body != terrain:
			return true
	return false
