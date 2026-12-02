extends SceneTree
## Deterministic native tree mesh baker. This script is an authoring-only dependency.
## Godot --headless --path . --script res://tools/trees/bake_trees.gd -- --preset res://tools/trees/presets/forked_birch.json --stage mature --seed 11 --output res://features/trees/procedural/baked/forked_birch_11_mature.res

const FOLIAGE_SHADER := "res://assets/environment/woodland/foliage.gdshader"
const STAGES := {"sapling": 0.34, "young": 0.68, "mature": 1.0}
var rng := RandomNumberGenerator.new()
var height := 1.0
var wood := SurfaceTool.new()
var foliage := SurfaceTool.new()
var wood_mat := StandardMaterial3D.new()
var foliage_mat := ShaderMaterial.new()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var opts := _options(OS.get_cmdline_user_args())
	var preset_path: String = opts.get("preset", "")
	var stage: String = opts.get("stage", "mature")
	var seed_value := int(opts.get("seed", 11))
	var output: String = opts.get("output", "")
	if not STAGES.has(stage) or output.is_empty() or not FileAccess.file_exists(preset_path):
		push_error("Use --preset JSON --stage sapling|young|mature --seed N --output path.res")
		quit(2)
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(preset_path))
	if not raw is Dictionary:
		push_error("Invalid tree preset: " + preset_path)
		quit(2)
		return
	var preset: Dictionary = raw
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var scale: float = STAGES[stage]
	height = float(dimensions.get("height", 5.0)) * scale
	rng.seed = seed_value
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	_setup_materials(preset)
	_generate(preset, stage, scale)
	var mesh := ArrayMesh.new()
	wood.index()
	wood.generate_normals()
	wood.commit(mesh)
	foliage.index()
	foliage.generate_normals()
	foliage.commit(mesh)
	mesh.surface_set_material(0, wood_mat)
	mesh.surface_set_material(1, foliage_mat)
	mesh.resource_name = "%s_%s_%d" % [preset.id, stage, seed_value]
	mesh.set_meta("trunk_radius_m", float(dimensions.get("trunk_radius", 0.16)) * scale)
	mesh.set_meta("trunk_height_m", height)
	mesh.set_meta("species_id", String(preset.get("species", preset.id)))
	# Honor an explicit data value when present; the current three-species schema
	# predates that flag, so keep its fir classification as a generator fallback.
	mesh.set_meta("evergreen", bool(preset.get("evergreen", String(preset.get("species", "")) == "woodland_fir")))
	mesh.set_meta("stage", stage)
	mesh.set_meta("seed", seed_value)
	mesh.set_meta("preset_version", int(preset.get("preset_version", 1)))
	mesh.set_meta("season_colors", preset.get("foliage", {}).get("palette", {}))
	var error := ResourceSaver.save(mesh, output)
	if error != OK:
		push_error("Save failed: " + error_string(error))
		quit(1)
		return
	var reloaded := ResourceLoader.load(output, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if reloaded == null or reloaded.get_surface_count() != 2:
		push_error("Baked mesh failed two-surface reload: " + output)
		quit(1)
		return
	print("BAKED %s seed=%d stage=%s height=%.2fm surfaces=%d path=%s" % [preset.id, seed_value, stage, height, reloaded.get_surface_count(), output])
	quit()

func _options(args: PackedStringArray) -> Dictionary:
	var result := {}
	var i := 0
	while i + 1 < args.size():
		result[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	return result

func _setup_materials(preset: Dictionary) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var bark: Array = trunk.get("bark_palette", ["#806044"])
	wood_mat.albedo_color = Color.html(String(bark[0]))
	wood_mat.vertex_color_use_as_albedo = true
	wood_mat.roughness = 0.88
	wood_mat.resource_name = String(preset.id) + "_wood"
	foliage_mat.shader = load(FOLIAGE_SHADER)
	var colors: Dictionary = preset.get("foliage", {}).get("palette", {})
	foliage_mat.set_shader_parameter("base_color", Color.html(String(colors.get("summer", "#78934b"))))
	foliage_mat.set_shader_parameter("vertex_tint", 1.0)
	foliage_mat.set_shader_parameter("use_vertex_wind_weight", true)
	foliage_mat.set_shader_parameter("plant_height", maxf(height, 0.07))
	foliage_mat.set_shader_parameter("wind_amplitude", float(preset.get("foliage", {}).get("wind_weight", 0.02)))
	foliage_mat.set_shader_parameter("roughness", 0.88)
	foliage_mat.set_shader_parameter("transmission", 0.1)
	foliage_mat.resource_name = String(preset.id) + "_foliage"

func _generate(preset: Dictionary, stage: String, scale: float) -> void:
	var d: Dictionary = preset.get("dimensions_m", {})
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	var species := String(preset.get("species", "forked_birch"))
	var h := float(d.get("height", 5.0)) * scale
	var radius := float(d.get("trunk_radius", 0.16)) * scale
	var width := float(d.get("crown_width", 3.0)) * scale
	var lean := deg_to_rad(float(trunk.get("lean_degrees", 0.0)))
	var top := Vector3(sin(lean) * h * 0.18, h, 0.0)
	var bark: Array = trunk.get("bark_palette", ["#806044", "#b49a73"])
	var bark_a := Color.html(String(bark[0]))
	var bark_b := Color.html(String(bark[min(1, bark.size() - 1)]))
	_cylinder(wood, Vector3.ZERO, top, radius * 1.4, radius * 0.22, bark_a, bark_b, 10)
	var count := maxi(3, int(branching.get("primary_count", 6)))
	var tips: Array[Vector3] = []
	if species == "woodland_fir":
		_fir(preset, top, radius, width, bark_a, bark_b, count)
	elif species == "hollow_oak":
		tips = _oak_branches(top, radius, width, count, branching, bark_a, bark_b)
		_oak_crown(preset, tips, h, width)
	else:
		tips = _birch_branches(top, radius, width, count, branching, bark_a, bark_b)
		_birch_crown(preset, tips, h, width, stage)

func _birch_branches(top: Vector3, trunk_radius: float, width: float, count: int, data: Dictionary, a: Color, b: Color) -> Array[Vector3]:
	var tips: Array[Vector3] = []
	var fork := top * float(data.get("fork_height_ratio", 0.34))
	var forks := 2 if rng.randf() < 0.8 else 3
	for i in forks:
		var angle := TAU * float(i) / forks + rng.randf_range(-0.18, 0.18)
		var end := fork + Vector3(cos(angle) * width * rng.randf_range(0.22, 0.34), top.y * rng.randf_range(0.18, 0.28), sin(angle) * width * rng.randf_range(0.22, 0.34))
		_cylinder(wood, fork, end, trunk_radius * 0.58, trunk_radius * 0.13, a, b, 7)
		tips.append(end)
	var min_len := float(data.get("min_length_ratio", 0.45))
	var max_len := float(data.get("max_length_ratio", 0.72))
	var bias := float(data.get("vertical_bias", 0.3))
	for i in count:
		var t := 0.38 + 0.48 * float(i % 4) / 3.0
		var start := top * t
		var angle := TAU * float(i) / count + rng.randf_range(-0.35, 0.35)
		var length := width * rng.randf_range(min_len, max_len) * 0.42
		var end := start + Vector3(cos(angle) * length, length * bias + rng.randf_range(-0.08, 0.14), sin(angle) * length)
		_cylinder(wood, start, end, trunk_radius * 0.29, trunk_radius * 0.05, a, b, 6)
		tips.append(end)
	return tips

func _oak_branches(top: Vector3, trunk_radius: float, width: float, count: int, data: Dictionary, a: Color, b: Color) -> Array[Vector3]:
	var tips: Array[Vector3] = []
	var fork_y := top.y * float(data.get("fork_height_ratio", 0.42)) * 0.75
	for i in count:
		var angle := TAU * float(i) / count + rng.randf_range(-0.17, 0.17)
		var start := Vector3(top.x * 0.5, fork_y + float(i % 3) * top.y * 0.05, 0)
		var length := width * rng.randf_range(float(data.get("min_length_ratio", 0.7)), float(data.get("max_length_ratio", 1.0))) * 0.38
		var end := start + Vector3(cos(angle) * length, length * rng.randf_range(0.02, 0.12), sin(angle) * length)
		_cylinder(wood, start, end, trunk_radius * 0.5, trunk_radius * 0.08, a, b, 7)
		var twig := end + Vector3(cos(angle) * length * 0.18, length * 0.2, sin(angle) * length * 0.18)
		_cylinder(wood, end, twig, trunk_radius * 0.12, trunk_radius * 0.025, b, b, 5)
		tips.append(twig)
	return tips

func _birch_crown(preset: Dictionary, tips: Array[Vector3], h: float, width: float, stage: String) -> void:
	var colors := _colors(preset)
	var leaf_size := float(preset.get("foliage", {}).get("leaf_size", 0.2))
	var r := maxf(width * 0.16, leaf_size * 1.3) * sqrt(float(preset.get("crown", {}).get("density", 1.0)))
	var center := Vector3(0, h * (0.82 if stage == "mature" else 0.76), 0)
	_sphere(center, Vector3(r * 0.82, h * 0.13, r * 0.82), colors, 7, 10)
	for tip in tips:
		var pos := tip.lerp(center, 0.16) + Vector3(rng.randf_range(-0.1, 0.1), rng.randf_range(-0.05, 0.08), rng.randf_range(-0.1, 0.1)) * width
		var size := r * rng.randf_range(0.63, 1.0)
		_sphere(pos, Vector3(size, size * rng.randf_range(0.65, 1.0), size), colors, 6, 8)

func _oak_crown(preset: Dictionary, tips: Array[Vector3], h: float, width: float) -> void:
	var colors := _colors(preset)
	var layers := maxi(2, int(preset.get("crown", {}).get("layers", 4)))
	var radius := width * 0.38
	var cy := h * 0.77
	for layer in layers:
		var ring := radius * (0.62 + 0.38 * sin(PI * float(layer + 1) / float(layers + 1)))
		var y := cy + (float(layer) - float(layers - 1) * 0.5) * h * 0.075
		var around := 5 + layer % 3
		for i in around:
			var angle := TAU * float(i) / around + float(layer) * 0.41
			var pos := Vector3(cos(angle) * ring * 0.56, y, sin(angle) * ring * 0.56)
			var r := ring * rng.randf_range(0.53, 0.7)
			_sphere(pos, Vector3(r, r * 0.76, r), colors, 7, 9)
	for tip in tips:
		_sphere(tip, Vector3(radius * 0.29, h * 0.105, radius * 0.29), colors, 6, 8)
	_sphere(Vector3(0, cy, 0), Vector3(radius * 0.54, h * 0.115, radius * 0.54), colors, 7, 9)

func _fir(preset: Dictionary, top: Vector3, trunk_radius: float, width: float, a: Color, b: Color, tiers: int) -> void:
	var colors := _colors(preset)
	for tier in tiers:
		var t := 0.25 + 0.68 * float(tier) / float(maxi(1, tiers - 1))
		var base := Vector3(top.x * t, top.y * t, 0)
		var radius := width * 0.47 * (1.0 - 0.72 * t)
		var around := 7 + tier % 3
		for i in around:
			var angle := TAU * float(i) / around + float(tier) * 0.23 + rng.randf_range(-0.12, 0.12)
			var reach := radius * rng.randf_range(0.82, 1.12)
			var end := base + Vector3(cos(angle) * reach, -reach * 0.35, sin(angle) * reach)
			_cylinder(wood, base, end, trunk_radius * (0.28 - 0.13 * t), trunk_radius * 0.025, a, b, 5)
			var mid := base.lerp(end, 0.62)
			var size := radius * rng.randf_range(0.34, 0.48)
			_sphere(mid, Vector3(size, size * 0.53, size), colors, 6, 8)
	_cylinder(wood, top * 0.28, top + Vector3(0, top.y * 0.04, 0), trunk_radius * 0.45, 0.006, a, b, 7)

func _colors(preset: Dictionary) -> Array[Color]:
	# RGB is a relative tint. Season colors live in metadata and material base_color,
	# so runtime season changes replace the palette instead of multiplying palettes.
	return [Color(0.84, 0.91, 0.70), Color(0.96, 1.0, 0.82), Color(0.75, 0.86, 0.61)]

func _sphere(center: Vector3, radii: Vector3, colors: Array[Color], lat: int, lon: int) -> void:
	var tint: Color = colors[rng.randi_range(0, colors.size() - 1)]
	var anchor := clampf(center.y / maxf(height, 0.01), 0, 1)
	for y in lat:
		var a0 := PI * float(y) / lat
		var a1 := PI * float(y + 1) / lat
		for x in lon:
			var b0 := TAU * float(x) / lon
			var b1 := TAU * float(x + 1) / lon
			var p00 := _sphere_point(center, radii, a0, b0)
			var p01 := _sphere_point(center, radii, a0, b1)
			var p10 := _sphere_point(center, radii, a1, b0)
			var p11 := _sphere_point(center, radii, a1, b1)
			_leaf_vertex(p00, Vector2(float(x) / lon, float(y) / lat), tint, anchor)
			_leaf_vertex(p10, Vector2(float(x) / lon, float(y + 1) / lat), tint, anchor)
			_leaf_vertex(p11, Vector2(float(x + 1) / lon, float(y + 1) / lat), tint, anchor)
			_leaf_vertex(p00, Vector2(float(x) / lon, float(y) / lat), tint, anchor)
			_leaf_vertex(p11, Vector2(float(x + 1) / lon, float(y + 1) / lat), tint, anchor)
			_leaf_vertex(p01, Vector2(float(x + 1) / lon, float(y) / lat), tint, anchor)

func _sphere_point(center: Vector3, radii: Vector3, lat: float, lon: float) -> Vector3:
	return center + Vector3(sin(lat) * cos(lon) * radii.x, cos(lat) * radii.y, sin(lat) * sin(lon) * radii.z)

func _leaf_vertex(point: Vector3, uv: Vector2, tint: Color, anchor: float) -> void:
	foliage.set_color(Color(tint.r, tint.g, tint.b, anchor))
	foliage.set_uv(uv)
	foliage.add_vertex(point)

func _cylinder(st: SurfaceTool, start: Vector3, end: Vector3, r0: float, r1: float, c0: Color, c1: Color, sides: int) -> void:
	var axis := end - start
	if axis.length_squared() < 0.000001:
		return
	var direction := axis.normalized()
	var reference := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.94 else Vector3.FORWARD
	var axis_x := direction.cross(reference).normalized()
	var axis_y := direction.cross(axis_x).normalized()
	for side in sides:
		var a0 := TAU * float(side) / sides
		var a1 := TAU * float(side + 1) / sides
		var n0 := axis_x * cos(a0) + axis_y * sin(a0)
		var n1 := axis_x * cos(a1) + axis_y * sin(a1)
		var p0 := start + n0 * r0
		var p1 := start + n1 * r0
		var p2 := end + n1 * r1
		var p3 := end + n0 * r1
		_wood_vertex(st, p0, Vector2(float(side) / sides, 0), c0)
		_wood_vertex(st, p1, Vector2(float(side + 1) / sides, 0), c0)
		_wood_vertex(st, p2, Vector2(float(side + 1) / sides, 1), c1)
		_wood_vertex(st, p0, Vector2(float(side) / sides, 0), c0)
		_wood_vertex(st, p2, Vector2(float(side + 1) / sides, 1), c1)
		_wood_vertex(st, p3, Vector2(float(side) / sides, 1), c1)

func _wood_vertex(st: SurfaceTool, point: Vector3, uv: Vector2, tint: Color) -> void:
	st.set_color(tint)
	st.set_uv(uv)
	st.add_vertex(point)
