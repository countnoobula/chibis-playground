extends SceneTree

const TERRAIN := preload("res://levels/first_steps/terrain/creek_terrain.tscn")
const REGION := Vector2i(0, -1)
const REGION_SIZE: int = 64
const START_X: float = 19.0
const FULL_GRADE_X: float = 23.0
const BED_DEPTH: float = 0.66
const BANK_BLEND_WIDTH: float = 4.5

# XZ center, waterline and wet half-width through the ridge beyond the swim area.
const COURSE: Array[Vector4] = [
	Vector4(16.5, -29.05, 0.69, 2.8),
	Vector4(20.0, -32.2, 0.61, 2.4),
	Vector4(24.0, -36.0, 0.54, 2.2),
	Vector4(28.0, -39.0, 0.48, 2.0),
	Vector4(32.0, -43.0, 0.41, 1.8),
	Vector4(38.0, -46.0, 0.35, 1.7),
	Vector4(46.0, -51.0, 0.29, 1.5),
	Vector4(54.0, -55.5, 0.24, 1.3),
	Vector4(62.0, -60.0, 0.20, 1.1),
	# Carry the graded bed from the last saved water section to the region edge.
	Vector4(64.0, -61.125, 0.19, 1.1),
]


func _initialize() -> void:
	call_deferred("_grade_region")


## The existing paint, collision layout and terrain outside this corridor are retained.
static func grade_height(point: Vector2, original: float) -> float:
	if point.x <= START_X or point.y > -23.0:
		return original

	var nearest_distance_squared := INF
	var waterline := 0.0
	var wet_width := 0.0
	for index in range(COURSE.size() - 1):
		var a := COURSE[index]
		var b := COURSE[index + 1]
		var start := Vector2(a.x, a.y)
		var direction := Vector2(b.x, b.y) - start
		var weight := clampf((point - start).dot(direction) / direction.length_squared(), 0.0, 1.0)
		var distance_squared := point.distance_squared_to(start + direction * weight)
		if distance_squared < nearest_distance_squared:
			nearest_distance_squared = distance_squared
			waterline = lerpf(a.z, b.z, weight)
			wet_width = lerpf(a.w, b.w, weight)

	var from_center := sqrt(nearest_distance_squared)
	if from_center >= wet_width + BANK_BLEND_WIDTH:
		return original
	var narrow_tail := smoothstep(49.0, 54.0, point.x)
	var relative_width := minf(from_center / (wet_width + 0.30 * narrow_tail), 1.0)
	var depth := lerpf(BED_DEPTH, 0.90, narrow_tail)
	# A flatter bed prevents the one-metre terrain grid from pinching the narrow outlet.
	var bed := waterline - depth + (depth + 0.15) * pow(relative_width, lerpf(2.0, 4.0, narrow_tail))
	bed += maxf(from_center - wet_width, 0.0) * 0.47
	var bank_blend := 1.0 - smoothstep(wet_width + 0.25, wet_width + BANK_BLEND_WIDTH, from_center)
	var entry_blend := smoothstep(START_X, FULL_GRADE_X, point.x)
	# Blend the cut depth at the margins so the grade is safe to reapply.
	var cut_ceiling := bed + (1.0 - bank_blend * entry_blend) * 12.0
	return minf(original, cut_ceiling)


func _grade_region() -> void:
	var write := OS.get_cmdline_user_args().has("--write-outlet")
	var camera := Camera3D.new()
	root.add_child(camera)
	var terrain := TERRAIN.instantiate() as Terrain3D
	root.add_child(terrain)
	await physics_frame
	var data := terrain.data
	var region := data.get_region(REGION)
	if region == null:
		push_error("Cannot find the First Steps outlet terrain region.")
		quit(1)
		return
	var paint := region.get_map(Terrain3DRegion.TYPE_CONTROL).get_data()
	var colors := region.get_map(Terrain3DRegion.TYPE_COLOR).get_data()
	var changed := 0
	var largest_cut := 0.0
	for z in range(-REGION_SIZE, 0):
		for x in range(int(START_X) + 1, REGION_SIZE):
			var world := Vector3(x, 0.0, z)
			var height := data.get_height(world)
			if not is_finite(height):
				continue
			var graded := grade_height(Vector2(x, z), height)
			if graded >= height - 0.00001:
				continue
			changed += 1
			largest_cut = maxf(largest_cut, height - graded)
			if write:
				data.set_height(world, graded)
	if write and changed > 0:
		if region.get_map(Terrain3DRegion.TYPE_CONTROL).get_data() != paint or region.get_map(Terrain3DRegion.TYPE_COLOR).get_data() != colors:
			push_error("Outlet grading changed non-height data. The terrain was not saved.")
			quit(1)
			return
		data.calc_height_range(true)
		data.set_region_modified(REGION, true)
		data.save_region(REGION, terrain.data_directory)
	print("OUTLET GRADE write=", write, " vertices=", changed, " largest cut=", largest_cut, " m")
	quit(0)
