extends SceneTree
## Deterministic native tree mesh baker. This script is an authoring-only dependency.
## Godot --headless --path . --script res://tools/trees/bake_trees.gd -- --preset res://tools/trees/presets/forked_birch.json --stage mature --seed 11 --output res://features/trees/procedural/baked/forked_birch_11_mature.res

const FOLIAGE_SHADER := "res://assets/environment/woodland/foliage.gdshader"
const TREE_CANOPY_GEOMETRY := preload("res://tools/trees/tree_canopy_geometry.gd")
const TREE_WOOD_GEOMETRY := preload("res://tools/trees/tree_wood_geometry.gd")
const BARK_BASE_COLOR := "res://assets/environment/woodland/textures/valley_root/T_ValleyRootBark_BaseColor.png"
const BARK_NORMAL := "res://assets/environment/woodland/textures/valley_root/T_ValleyRootBark_NormalGL.png"
const BARK_ROUGHNESS := "res://assets/environment/woodland/textures/valley_root/T_ValleyRootBark_Roughness.png"
const DETAIL_SPECIES := [
	"forked_birch", "hollow_oak", "woodland_fir",
	"berry_rowan", "broad_elder", "leaning_creek_tree", "tiered_hazel", "weeping_willow",
]
const STAGES := {"sapling": 0.34, "young": 0.68, "mature": 1.0}
const GROWTH_POSE_PHASES := [0.0, 0.5, 1.0, 1.5]
const GROWTH_POSE_NAMES := ["Growth_0_00", "Growth_0_50", "Growth_1_00", "Growth_1_50"]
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
	var growth_morph := String(opts.get("growth-morph", "false")).to_lower() in ["1", "true", "yes"]
	if output.is_empty() or not FileAccess.file_exists(preset_path) or (not growth_morph and not STAGES.has(stage)):
		push_error("Use --preset JSON --stage sapling|young|mature --seed N --output path.res, or --growth-morph true")
		quit(2)
		return
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(preset_path))
	if not raw is Dictionary:
		push_error("Invalid tree preset: " + preset_path)
		quit(2)
		return
	var preset: Dictionary = raw
	if growth_morph:
		var species := String(preset.get("species", preset.get("id", "")))
		if not _uses_detail_path(preset):
			push_error("Growth morph baking requires a version-2 procedural tree preset")
			quit(2)
			return
		if species == "forked_birch":
			_bake_growth_mesh(preset, seed_value, output)
		else:
			_bake_species_growth_mesh(preset, seed_value, output)
		return
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var scale: float = STAGES[stage]
	height = float(dimensions.get("height", 5.0)) * scale
	rng.seed = seed_value
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	_setup_materials(preset, seed_value)
	var generation := _generate(preset, stage, scale, seed_value)
	var mesh := ArrayMesh.new()
	wood.index()
	if not bool(generation.get("uses_authored_normals", false)):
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
	var species := String(preset.get("species", preset.get("id", "")))
	if _uses_detail_path(preset):
		mesh.set_meta("wood_geometry_version", 2)
		mesh.set_meta("wood_triangle_count", _triangle_count(mesh, 0))
		mesh.set_meta("wood_attachment_count", (generation.get("attachments", []) as Array).size())
		if species == "hollow_oak":
			mesh.set_meta("cavity_facing_local", "positive_z")
			var trunk_data: Dictionary = preset.get("trunk", {})
			var hollow: Dictionary = trunk_data.get("hollow", {})
			var live_radius := float(dimensions.get("trunk_radius", 0.68)) * scale
			var cavity_height := clampf(live_radius * float(hollow.get("height_radius_ratio", 1.75)), 0.92, height * 0.22)
			var cavity_center_ratio := (float(hollow.get("floor_height_m", 0.08)) + cavity_height * 0.5) / maxf(height, 0.01)
			var top_profile := maxf(0.16, 0.18 + float(trunk_data.get("taper", 0.56)) * 0.12)
			var trunk_profile := lerpf(float(trunk_data.get("root_flare", 1.23)), top_profile, pow(clampf(cavity_center_ratio, 0.0, 1.0), 0.80))
			var recess_depth := live_radius * (trunk_profile + float(hollow.get("recess_depth_ratio", 0.82)))
			mesh.set_meta("cavity_recess_depth_m", recess_depth)
	if preset.get("foliage", {}).has("fruit_palette"):
		mesh.set_meta("fruit_palette", preset.foliage.fruit_palette)
	var error := ResourceSaver.save(mesh, output)
	if error != OK:
		push_error("Save failed: " + error_string(error))
		quit(1)
		return
	var reloaded := ResourceLoader.load(output, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if not _validate_bake(reloaded, preset, stage, seed_value, height, dimensions, scale, output):
		quit(1)
		return
	print("BAKED %s seed=%d stage=%s height=%.2fm surfaces=%d path=%s" % [preset.id, seed_value, stage, height, reloaded.get_surface_count(), output])
	quit()


func _bake_growth_mesh(preset: Dictionary, seed_value: int, output: String) -> void:
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	height = float(dimensions.get("height", 5.0))
	_setup_materials(preset, seed_value)
	var mature_pose_build := _build_growth_pose(preset, seed_value, 2.0, 1.0)
	if mature_pose_build.is_empty():
		quit(1)
		return
	var mature_attachments: Array[Dictionary] = mature_pose_build.get("attachments", [])
	var fixed_spray_count: int = TREE_CANOPY_GEOMETRY.birch_growth_spray_count(preset, mature_attachments)
	var poses: Array[Dictionary] = []
	var pose_phases: Array[float] = []
	for phase: float in GROWTH_POSE_PHASES:
		var scale := _growth_scale_for_phase(phase)
		var pose := _build_growth_pose(preset, seed_value, phase, scale, fixed_spray_count, mature_attachments)
		if pose.is_empty():
			quit(1)
			return
		poses.append(pose)
		pose_phases.append(phase)
	poses.append(mature_pose_build)
	pose_phases.append(2.0)
	var mature_pose := poses[-1]
	var mature_mesh := mature_pose.get("mesh") as ArrayMesh
	var blend_shapes_by_surface := _build_growth_blend_shapes(poses, pose_phases)
	if blend_shapes_by_surface.is_empty():
		quit(1)
		return
	if not _growth_base_matches_existing_mature(mature_mesh, seed_value):
		push_error("Growth bake phase 2.0 does not match the existing mature Forked Birch surfaces")
		quit(1)
		return

	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for shape_name: String in GROWTH_POSE_NAMES:
		mesh.add_blend_shape(shape_name)
	for surface_index in 2:
		var base_arrays: Array = mature_mesh.surface_get_arrays(surface_index)
		var blend_shapes: Array = blend_shapes_by_surface[surface_index]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base_arrays, blend_shapes)
		mesh.surface_set_material(surface_index, wood_mat if surface_index == 0 else foliage_mat)
	mesh.resource_name = "forked_birch_mature_growth_%d" % seed_value
	mesh.set_meta("trunk_radius_m", float(dimensions.get("trunk_radius", 0.16)))
	mesh.set_meta("trunk_height_m", height)
	mesh.set_meta("species_id", String(preset.get("species", preset.id)))
	mesh.set_meta("evergreen", bool(preset.get("evergreen", false)))
	mesh.set_meta("stage", "mature")
	mesh.set_meta("seed", seed_value)
	mesh.set_meta("preset_version", int(preset.get("preset_version", 1)))
	mesh.set_meta("season_colors", preset.get("foliage", {}).get("palette", {}))
	mesh.set_meta("growth_pose_parameters", PackedFloat32Array(GROWTH_POSE_PHASES))
	mesh.set_meta("growth_base_phase", 2.0)
	mesh.set_meta("wood_geometry_version", 2)
	mesh.set_meta("wood_triangle_count", _triangle_count(mature_mesh, 0))
	mesh.set_meta("wood_attachment_count", int(mature_pose.get("attachment_count", 0)))
	var error := ResourceSaver.save(mesh, output)
	if error != OK:
		push_error("Growth mesh save failed: " + error_string(error))
		quit(1)
		return
	var reloaded := ResourceLoader.load(output, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if not _validate_bake(reloaded, preset, "mature", seed_value, height, dimensions, 1.0, output):
		quit(1)
		return
	if not _validate_growth_bake(reloaded, pose_phases):
		quit(1)
		return
	print("BAKED %s seed=%d growth_phases=%s shapes=%d surfaces=%d path=%s" % [
		preset.id, seed_value, str(PackedFloat32Array(pose_phases)),
		reloaded.get_blend_shape_count(), reloaded.get_surface_count(), output])
	quit()


func _bake_species_growth_mesh(preset: Dictionary, seed_value: int, output: String) -> void:
	var species := String(preset.get("species", preset.get("id", "")))
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	height = float(dimensions.get("height", 5.0))
	_setup_materials(preset, seed_value)
	var mature_data := _build_species_mature_base(preset, seed_value)
	if mature_data.is_empty():
		quit(1)
		return
	var mature_mesh := mature_data.get("mesh") as ArrayMesh
	var mature_attachments: Array[Dictionary] = mature_data.get("attachments", [])
	var mature_paths: Array[Dictionary] = TREE_CANOPY_GEOMETRY.growth_anchor_paths(mature_attachments, species)
	if mature_paths.is_empty():
		push_error("%s has no mature foliage attachment paths" % species)
		quit(1)
		return
	var mature_base_arrays: Array = mature_mesh.surface_get_arrays(1)
	var mature_raw_foliage: PackedVector3Array = mature_data.get("raw_vertices", [])[1]
	var mature_raw_wood: PackedVector3Array = mature_data.get("raw_vertices", [])[0]
	var mature_indices: Array[PackedInt32Array] = [
		mature_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX],
		mature_mesh.surface_get_arrays(1)[Mesh.ARRAY_INDEX],
	]
	if not _species_growth_base_matches_existing_mature(mature_mesh, species, seed_value):
		quit(1)
		return
	var capture_data := _capture_species_mature_foliage(preset, seed_value, mature_attachments)
	if capture_data.is_empty():
		quit(1)
		return
	var captured_vertices: PackedVector3Array = capture_data.get("vertices", PackedVector3Array())
	var captured_tags: PackedVector2Array = capture_data.get("tags", PackedVector2Array())
	var captured_normals: PackedVector3Array = capture_data.get("normals", PackedVector3Array())
	if (captured_vertices != mature_raw_foliage or captured_vertices.size() != captured_tags.size()
			or captured_vertices.size() != captured_normals.size()
			or captured_vertices.size() != mature_indices[1].size()):
		push_error("%s mature canopy attachment capture changed the published triangle stream" % species)
		quit(1)
		return

	var mature_normals := _raw_normals_from_indexed_surface(mature_mesh.surface_get_arrays(0), mature_raw_wood.size())
	if mature_normals.size() != mature_raw_wood.size():
		push_error("%s mature wood normal stream is incomplete" % species)
		quit(1)
		return
	var sparkle_points := _maturity_sparkle_points(mature_base_arrays)
	if sparkle_points.size() < 12:
		push_error("%s did not produce enough useful mature foliage sparkle origins" % species)
		quit(1)
		return

	var pose_builds: Array[Dictionary] = []
	for phase: float in GROWTH_POSE_PHASES:
		var scale := _growth_scale_for_phase(phase)
		var wood_pose := _build_species_growth_wood(
			preset, mature_raw_wood, mature_normals, mature_attachments, scale)
		if wood_pose.is_empty():
			quit(1)
			return
		var age_paths: Array[Dictionary] = TREE_CANOPY_GEOMETRY.growth_anchor_paths(
			wood_pose.get("attachments", []), species, mature_paths)
		if not _validate_species_growth_anchors(mature_paths, age_paths, species, phase):
			quit(1)
			return
		var wood_arrays := _growth_arrays_from_raw(
			mature_mesh.surface_get_arrays(0), mature_indices[0],
			wood_pose.get("vertices", PackedVector3Array()),
			wood_pose.get("normals", PackedVector3Array()))
		if wood_arrays.is_empty():
			quit(1)
			return
		var foliage_pose: Dictionary = _transform_species_foliage_pose(
			captured_vertices, captured_tags, captured_normals,
			mature_paths, age_paths, species, phase)
		var foliage_arrays := _growth_arrays_from_raw(
			mature_mesh.surface_get_arrays(1), mature_indices[1],
			foliage_pose.get("vertices", PackedVector3Array()),
			foliage_pose.get("normals", PackedVector3Array()))
		if foliage_arrays.is_empty():
			quit(1)
			return
		if float(wood_arrays.get("max_position_error", INF)) > 0.01 or float(foliage_arrays.get("max_position_error", INF)) > 0.01:
			push_error("%s phase %.2f has more than 1 cm disagreement between shared triangle vertices" % [species, phase])
			quit(1)
			return
		var surfaces: Array = [wood_arrays.get("arrays", []), foliage_arrays.get("arrays", [])]
		pose_builds.append({"phase": phase, "surfaces": surfaces})

	var mesh := ArrayMesh.new()
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for shape_name: String in GROWTH_POSE_NAMES:
		mesh.add_blend_shape(shape_name)
	for surface_index in 2:
		var shape_arrays: Array = []
		for pose_build: Dictionary in pose_builds:
			shape_arrays.append(pose_build["surfaces"][surface_index])
		var base_arrays: Array = mature_mesh.surface_get_arrays(surface_index)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, base_arrays, shape_arrays)
		mesh.surface_set_material(surface_index, wood_mat if surface_index == 0 else foliage_mat)
	mesh.resource_name = "%s_mature_growth_%d" % [species, seed_value]
	mesh.set_meta("trunk_radius_m", float(dimensions.get("trunk_radius", 0.16)))
	mesh.set_meta("trunk_height_m", height)
	mesh.set_meta("species_id", species)
	mesh.set_meta("evergreen", bool(preset.get("evergreen", species == "woodland_fir")))
	mesh.set_meta("stage", "mature")
	mesh.set_meta("seed", seed_value)
	mesh.set_meta("preset_version", int(preset.get("preset_version", 1)))
	mesh.set_meta("season_colors", preset.get("foliage", {}).get("palette", {}))
	mesh.set_meta("growth_pose_parameters", PackedFloat32Array(GROWTH_POSE_PHASES))
	mesh.set_meta("growth_base_phase", 2.0)
	mesh.set_meta("wood_geometry_version", 2)
	mesh.set_meta("wood_triangle_count", _triangle_count(mature_mesh, 0))
	mesh.set_meta("wood_attachment_count", mature_attachments.size())
	mesh.set_meta("maturity_sparkle_points", sparkle_points)
	if species == "hollow_oak":
		mesh.set_meta("cavity_facing_local", "positive_z")
		mesh.set_meta("cavity_recess_depth_m", mature_mesh.get_meta("cavity_recess_depth_m", 0.0))
	if preset.get("foliage", {}).has("fruit_palette"):
		mesh.set_meta("fruit_palette", preset.foliage.fruit_palette)
	var error := ResourceSaver.save(mesh, output)
	if error != OK:
		push_error("Growth mesh save failed: " + error_string(error))
		quit(1)
		return
	var reloaded := ResourceLoader.load(output, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if (not _validate_bake(reloaded, preset, "mature", seed_value, height, dimensions, 1.0, output)
			or not _validate_growth_bake(reloaded, [0.0, 0.5, 1.0, 1.5, 2.0])):
		quit(1)
		return
	if not _validate_species_saved_base(reloaded, species, seed_value):
		quit(1)
		return
	if not _validate_maturity_sparkle_points(reloaded, species):
		quit(1)
		return
	print("BAKED %s seed=%d growth_phases=%s sparkle_points=%d surfaces=%d path=%s" % [
		species, seed_value, str(PackedFloat32Array(GROWTH_POSE_PHASES)),
		sparkle_points.size(), reloaded.get_surface_count(), output])
	quit()


func _build_species_mature_base(preset: Dictionary, seed_value: int) -> Dictionary:
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var generation := _generate(preset, "mature", 1.0, seed_value)
	var wood_arrays := wood.commit_to_arrays()
	var foliage_arrays := foliage.commit_to_arrays()
	var raw_vertices: Array[PackedVector3Array] = [
		wood_arrays[Mesh.ARRAY_VERTEX], foliage_arrays[Mesh.ARRAY_VERTEX],
	]
	wood.index()
	if not bool(generation.get("uses_authored_normals", false)):
		wood.generate_normals()
	foliage.index()
	foliage.generate_normals()
	var mesh := ArrayMesh.new()
	wood.commit(mesh)
	foliage.commit(mesh)
	mesh.surface_set_material(0, wood_mat)
	mesh.surface_set_material(1, foliage_mat)
	return {
		"mesh": mesh,
		"raw_vertices": raw_vertices,
		"attachments": generation.get("attachments", []),
		"attachment_count": (generation.get("attachments", []) as Array).size(),
	}


func _capture_species_mature_foliage(preset: Dictionary, seed_value: int, attachments: Array[Dictionary]) -> Dictionary:
	var capture := SurfaceTool.new()
	capture.begin(Mesh.PRIMITIVE_TRIANGLES)
	TREE_CANOPY_GEOMETRY.append_canopy(capture, preset, "mature", height, 1.0, attachments, seed_value, true)
	var raw_arrays := capture.commit_to_arrays()
	var vertices: PackedVector3Array = raw_arrays[Mesh.ARRAY_VERTEX]
	var tags: PackedVector2Array = raw_arrays[Mesh.ARRAY_TEX_UV2]
	capture.index()
	capture.generate_normals()
	var capture_mesh := ArrayMesh.new()
	capture.commit(capture_mesh)
	if capture_mesh.get_surface_count() != 1:
		push_error("Mature anchor capture did not create a foliage surface")
		return {}
	var arrays: Array = capture_mesh.surface_get_arrays(0)
	var normals := _raw_normals_from_indexed_surface(arrays, vertices.size())
	return {"vertices": vertices, "tags": tags, "normals": normals}


func _build_species_growth_wood(
		preset: Dictionary,
		source_vertices: PackedVector3Array,
		source_normals: PackedVector3Array,
		source_attachments: Array[Dictionary],
		scale: float) -> Dictionary:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	vertices.resize(source_vertices.size())
	normals.resize(source_normals.size())
	var species := String(preset.get("species", preset.get("id", "")))
	for vertex_index in source_vertices.size():
		if species == "hollow_oak":
			vertices[vertex_index] = _oak_growth_deform_point(source_vertices[vertex_index], preset, scale)
		else:
			vertices[vertex_index] = _species_growth_deform_point(source_vertices[vertex_index], preset, scale)
		var normal := source_normals[vertex_index]
		var horizontal_scale := _species_growth_horizontal_scale(source_vertices[vertex_index].y, preset, scale)
		normals[vertex_index] = Vector3(normal.x / maxf(horizontal_scale, 0.001),
			normal.y / maxf(scale, 0.001), normal.z / maxf(horizontal_scale, 0.001)).normalized()
	var attachments: Array[Dictionary] = []
	for source_attachment: Dictionary in source_attachments:
		var attachment := source_attachment.duplicate(true)
		for key in ["start", "end", "tip"]:
			var point: Variant = attachment.get(key, Vector3.ZERO)
			if point is Vector3:
				attachment[key] = (
					_oak_growth_deform_point(point, preset, scale)
					if species == "hollow_oak"
					else _species_growth_deform_point(point, preset, scale))
		attachments.append(attachment)
	return {"vertices": vertices, "normals": normals, "attachments": attachments}


func _species_growth_deform_point(point: Vector3, preset: Dictionary, scale: float) -> Vector3:
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var trunk: Dictionary = preset.get("trunk", {})
	var height_m := float(dimensions.get("height", 5.0))
	var ratio := clampf(point.y / maxf(height_m, 0.001), 0.0, 1.0)
	var lean := deg_to_rad(float(trunk.get("lean_degrees", 0.0)))
	var mature_center := Vector3(
		sin(lean) * height_m * float(trunk.get("sweep_ratio", 0.18)) * ratio,
		point.y,
		sin(PI * ratio) * height_m * float(trunk.get("curve_ratio", 0.006)))
	var age_y := point.y * scale
	var age_ratio := clampf(age_y / maxf(height_m * scale, 0.001), 0.0, 1.0)
	var age_center := Vector3(
		sin(lean) * height_m * scale * float(trunk.get("sweep_ratio", 0.18)) * age_ratio,
		age_y,
		sin(PI * age_ratio) * height_m * scale * float(trunk.get("curve_ratio", 0.006)))
	var horizontal_scale := _species_growth_horizontal_scale(point.y, preset, scale)
	return Vector3(
		age_center.x + (point.x - mature_center.x) * horizontal_scale,
		age_y,
		age_center.z + (point.z - mature_center.z) * horizontal_scale)


func _species_growth_horizontal_scale(y: float, preset: Dictionary, scale: float) -> float:
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var height_m := float(dimensions.get("height", 5.0))
	var ratio := clampf(y / maxf(height_m, 0.001), 0.0, 1.0)
	var growth: Dictionary = preset.get("growth", {})
	var crown_scale := pow(scale, float(growth.get("crown_exponent", 1.12)))
	var root_scale := pow(scale, 0.92)
	var t := clampf((ratio - 0.05) / 0.60, 0.0, 1.0)
	t = t * t * (3.0 - 2.0 * t)
	return lerpf(root_scale, crown_scale, t)


func _oak_growth_deform_point(point: Vector3, preset: Dictionary, scale: float) -> Vector3:
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var trunk: Dictionary = preset.get("trunk", {})
	var height_m := float(dimensions.get("height", 5.0))
	var horizontal_scale := _species_growth_horizontal_scale(point.y, preset, scale)
	var mature_center := _oak_growth_centerline(point.y, dimensions, trunk)
	var age_y := point.y * scale
	var age_dimensions := dimensions.duplicate(true)
	age_dimensions["height"] = height_m * scale
	var age_trunk := trunk.duplicate(true)
	var age_center := _oak_growth_centerline(age_y, age_dimensions, age_trunk)
	# The cavity and buttress mesh remains the mature fixed triangle stream. Height
	# follows the stage curve, roots keep their own spread curve, and the crown
	# narrows with the preset's authored crown exponent.
	return Vector3(
		age_center.x + (point.x - mature_center.x) * horizontal_scale,
		age_y,
		age_center.z + (point.z - mature_center.z) * horizontal_scale)


func _oak_growth_centerline(y: float, dimensions: Dictionary, trunk: Dictionary) -> Vector3:
	var height_m := float(dimensions.get("height", 5.0))
	var ratio := clampf(y / maxf(height_m, 0.001), 0.0, 1.0)
	var top := Vector3(
		sin(deg_to_rad(float(trunk.get("lean_degrees", 0.0)))) * height_m * float(trunk.get("sweep_ratio", 0.18)),
		height_m,
		height_m * float(trunk.get("curve_ratio", 0.006)))
	return Vector3(top.x * ratio, y,
		sin(PI * ratio) * (top.z if absf(top.z) > 0.0001 else height_m * 0.006))


func _raw_normals_from_indexed_surface(arrays: Array, raw_vertex_count: int) -> PackedVector3Array:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	if indices.size() != raw_vertex_count:
		return PackedVector3Array()
	var result := PackedVector3Array()
	result.resize(raw_vertex_count)
	for raw_index in raw_vertex_count:
		var vertex_index := indices[raw_index]
		if vertex_index < 0 or vertex_index >= normals.size():
			return PackedVector3Array()
		result[raw_index] = normals[vertex_index]
	return result


func _validate_species_growth_anchors(mature_paths: Array[Dictionary], age_paths: Array[Dictionary], species: String, phase: float) -> bool:
	if age_paths.size() != mature_paths.size():
		push_error("%s phase %.2f changed mature branch attachment count (%d to %d)" % [species, phase, mature_paths.size(), age_paths.size()])
		return false
	for path_index in mature_paths.size():
		if (String(mature_paths[path_index].get("role", "")) != String(age_paths[path_index].get("role", ""))
				or int(mature_paths[path_index].get("tier", -1)) != int(age_paths[path_index].get("tier", -1))):
			push_error("%s phase %.2f changed branch attachment ordering at path %d" % [species, phase, path_index])
			return false
	return true


func _transform_species_foliage_pose(
		source_vertices: PackedVector3Array,
		tags: PackedVector2Array,
		source_normals: PackedVector3Array,
		mature_paths: Array[Dictionary],
		age_paths: Array[Dictionary],
		species: String,
		phase: float) -> Dictionary:
	if source_vertices.size() != tags.size() or source_vertices.size() != source_normals.size():
		return {}
	var result_vertices := PackedVector3Array()
	var result_normals := PackedVector3Array()
	result_vertices.resize(source_vertices.size())
	result_normals.resize(source_vertices.size())
	for vertex_index in source_vertices.size():
		var tag := tags[vertex_index]
		var path_index := int(roundf(tag.x))
		var fraction := clampf(tag.y, 0.0, 1.0)
		if path_index < 0 or path_index >= mature_paths.size() or path_index >= age_paths.size():
			push_error("%s foliage anchor references invalid path %d" % [species, path_index])
			return {}
		var mature_sample: Dictionary = TREE_CANOPY_GEOMETRY.growth_anchor_sample(mature_paths, path_index, fraction)
		var age_sample: Dictionary = TREE_CANOPY_GEOMETRY.growth_anchor_sample(age_paths, path_index, fraction)
		var mature_anchor: Vector3 = mature_sample.get("point", Vector3.ZERO)
		var age_anchor: Vector3 = age_sample.get("point", Vector3.ZERO)
		var mature_tangent: Vector3 = mature_sample.get("tangent", Vector3.UP).normalized()
		var age_tangent: Vector3 = age_sample.get("tangent", mature_tangent).normalized()
		var species_scales := _species_foliage_opening(species, path_index, fraction,
			int(mature_paths[path_index].get("tier", 0)), phase)
		var rotation := Quaternion(mature_tangent, age_tangent)
		var offset := source_vertices[vertex_index] - mature_anchor
		var axial := mature_tangent * offset.dot(mature_tangent)
		var transverse := offset - axial
		result_vertices[vertex_index] = age_anchor + rotation * (
			axial * float(species_scales.axial) + transverse * float(species_scales.radial))
		var source_normal := source_normals[vertex_index]
		var normal_axial := mature_tangent * source_normal.dot(mature_tangent)
		var normal_transverse := source_normal - normal_axial
		result_normals[vertex_index] = (rotation * (
			normal_axial / maxf(float(species_scales.axial), 0.001)
			+ normal_transverse / maxf(float(species_scales.radial), 0.001))).normalized()
	return {"vertices": result_vertices, "normals": result_normals}


func _species_foliage_opening(species: String, path_index: int, fraction: float, tier: int, phase: float) -> Dictionary:
	var order := fposmod(float(path_index) * 0.61803398875 + fraction * 0.754877666 + float(tier) * 0.137, 1.0)
	var onset := 0.10 + order * 1.05
	var duration := 0.63
	var radial_min := 0.025
	var radial_full := 1.0
	var axial_min := 0.07
	var axial_full := 0.96
	match species:
		"hollow_oak":
			onset = 0.04 + order * 0.98
			duration = 0.62
			radial_min = 0.035
			axial_min = 0.10
		"woodland_fir":
			onset = order * 0.82
			duration = 0.50
			radial_min = 0.045
			radial_full = 0.88
			axial_min = 0.06
			axial_full = 1.04
		"berry_rowan":
			onset = 0.12 + order * 1.00
			duration = 0.61
			radial_min = 0.025
			axial_min = 0.055
		"broad_elder":
			onset = 0.16 + order * 0.96
			duration = 0.58
			radial_min = 0.035
			axial_min = 0.075
		"leaning_creek_tree":
			onset = 0.07 + order * 0.94
			duration = 0.56
			radial_min = 0.04
			axial_min = 0.08
		"tiered_hazel":
			onset = 0.10 + order * 0.98
			duration = 0.55
			radial_min = 0.03
			radial_full = 1.04
			axial_min = 0.07
			axial_full = 0.94
		"weeping_willow":
			onset = 0.18 + order * 0.92
			duration = 0.65
			radial_min = 0.02
			radial_full = 0.90
			axial_min = 0.045
			axial_full = 1.15
	var progress := clampf((phase - onset) / duration, 0.0, 1.0)
	progress = progress * progress * (3.0 - 2.0 * progress)
	return {
		"radial": lerpf(radial_min, radial_full, progress),
		"axial": lerpf(axial_min, axial_full, progress),
	}


func _growth_arrays_from_raw(base_surface: Array, base_indices: PackedInt32Array, raw_vertices: PackedVector3Array, raw_normals: PackedVector3Array) -> Dictionary:
	var base_vertices: PackedVector3Array = base_surface[Mesh.ARRAY_VERTEX]
	if (base_indices.size() != raw_vertices.size() or raw_vertices.size() != raw_normals.size()
			or base_vertices.is_empty()):
		push_error("Growth raw geometry does not match mature index mapping: indices=%d raw=%d normals=%d base=%d" % [
			base_indices.size(), raw_vertices.size(), raw_normals.size(), base_vertices.size()])
		return {}
	var position_sums := PackedVector3Array()
	var normal_sums := PackedVector3Array()
	var counts := PackedInt32Array()
	position_sums.resize(base_vertices.size())
	normal_sums.resize(base_vertices.size())
	counts.resize(base_vertices.size())
	for raw_index in raw_vertices.size():
		var base_index := base_indices[raw_index]
		if base_index < 0 or base_index >= base_vertices.size():
			push_error("Growth raw stream references invalid mature vertex %d" % base_index)
			return {}
		position_sums[base_index] += raw_vertices[raw_index]
		normal_sums[base_index] += raw_normals[raw_index]
		counts[base_index] += 1
	var target_vertices := PackedVector3Array()
	var target_normals := PackedVector3Array()
	target_vertices.resize(base_vertices.size())
	target_normals.resize(base_vertices.size())
	var max_position_error := 0.0
	for raw_index in raw_vertices.size():
		var base_index := base_indices[raw_index]
		var mean_position := position_sums[base_index] / float(maxi(counts[base_index], 1))
		max_position_error = maxf(max_position_error, mean_position.distance_to(raw_vertices[raw_index]))
	for vertex_index in base_vertices.size():
		if counts[vertex_index] == 0:
			push_error("Growth geometry does not cover mature vertex %d" % vertex_index)
			return {}
		target_vertices[vertex_index] = position_sums[vertex_index] / float(counts[vertex_index])
		target_normals[vertex_index] = normal_sums[vertex_index].normalized()
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = target_vertices
	result[Mesh.ARRAY_NORMAL] = target_normals
	return {"arrays": result, "max_position_error": max_position_error}


func _species_growth_base_matches_existing_mature(growth_mesh: ArrayMesh, species: String, seed_value: int) -> bool:
	if seed_value != 11:
		return true
	var existing_path := "res://features/trees/procedural/baked/%s_11_mature.res" % species
	if not FileAccess.file_exists(existing_path):
		push_error("Published mature %s seed-11 bake is missing" % species)
		return false
	var existing := ResourceLoader.load(existing_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if existing == null or existing.get_surface_count() != 2:
		push_error("Published mature %s seed-11 bake could not be loaded" % species)
		return false
	for surface_index in 2:
		var existing_arrays: Array = existing.surface_get_arrays(surface_index)
		var growth_arrays: Array = growth_mesh.surface_get_arrays(surface_index)
		for attribute in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			if existing_arrays[attribute] != growth_arrays[attribute]:
				push_error("Growth bake mature %s surface %d differs from published array %d" % [species, surface_index, attribute])
				return false
	return true


func _validate_species_saved_base(growth_mesh: ArrayMesh, species: String, seed_value: int) -> bool:
	if seed_value != 11:
		return true
	var existing_path := "res://features/trees/procedural/baked/%s_11_mature.res" % species
	var existing := ResourceLoader.load(existing_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if existing == null or growth_mesh == null:
		push_error("Could not reload the published mature base for %s post-save comparison" % species)
		return false
	var max_normal_error := 0.0
	for surface_index in 2:
		var existing_arrays: Array = existing.surface_get_arrays(surface_index)
		var growth_arrays: Array = growth_mesh.surface_get_arrays(surface_index)
		for attribute in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			if existing_arrays[attribute] != growth_arrays[attribute]:
				push_error("Saved growth base for %s differs from published array %d on surface %d" % [species, attribute, surface_index])
				return false
		var existing_normals: PackedVector3Array = existing_arrays[Mesh.ARRAY_NORMAL]
		var growth_normals: PackedVector3Array = growth_arrays[Mesh.ARRAY_NORMAL]
		if existing_normals.size() != growth_normals.size():
			push_error("Saved growth base for %s has a changed normal count" % species)
			return false
		for normal_index in existing_normals.size():
			max_normal_error = maxf(max_normal_error, existing_normals[normal_index].distance_to(growth_normals[normal_index]))
	if max_normal_error > 0.0002:
		push_error("Saved growth base for %s exceeded normal serialization tolerance (%.8f)" % [species, max_normal_error])
		return false
	print("MATURE BASE %s positions/UVs/colors/indices exact; normal serialization delta %.8f" % [species, max_normal_error])
	return true


func _maturity_sparkle_points(foliage_arrays: Array) -> PackedVector3Array:
	var vertices: PackedVector3Array = foliage_arrays[Mesh.ARRAY_VERTEX]
	if vertices.size() < 12:
		return PackedVector3Array()
	var bounds := AABB(vertices[0], Vector3.ZERO)
	for vertex in vertices:
		bounds = bounds.expand(vertex)
	var center := bounds.get_center()
	var size := bounds.size
	var points := PackedVector3Array()
	var used := {}
	for sample_index in 14:
		var angle := TAU * float(sample_index) / 14.0
		var vertical := 0.30 + fposmod(float(sample_index) * 0.38196601125, 0.46)
		var target := Vector3(
			center.x + cos(angle) * size.x * 0.68,
			bounds.position.y + size.y * vertical,
			center.z + sin(angle) * size.z * 0.68)
		var nearest_index := -1
		var nearest_distance := INF
		for vertex_index in vertices.size():
			if used.has(vertex_index):
				continue
			var distance := vertices[vertex_index].distance_squared_to(target)
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_index = vertex_index
		if nearest_index >= 0:
			used[nearest_index] = true
			points.append(vertices[nearest_index])
	return points


func _validate_maturity_sparkle_points(mesh: ArrayMesh, species: String) -> bool:
	var points: Variant = mesh.get_meta("maturity_sparkle_points", null)
	var foliage: Array = mesh.surface_get_arrays(1)
	var vertices: PackedVector3Array = foliage[Mesh.ARRAY_VERTEX]
	if not points is PackedVector3Array or points.size() < 12 or points.size() > 16:
		push_error("%s growth bake has invalid maturity sparkle point metadata" % species)
		return false
	for point in points:
		if vertices.find(point) < 0:
			push_error("%s maturity sparkle point was not sampled from mature foliage" % species)
			return false
	return true


func _growth_scale_for_phase(phase: float) -> float:
	if phase <= 1.0:
		return lerpf(STAGES["sapling"], STAGES["young"], clampf(phase, 0.0, 1.0))
	return lerpf(STAGES["young"], STAGES["mature"], clampf(phase - 1.0, 0.0, 1.0))


func _build_growth_pose(
		preset: Dictionary,
		seed_value: int,
		phase: float,
		scale: float,
		fixed_spray_count: int = -1,
		reference_attachments: Array[Dictionary] = []) -> Dictionary:
	var pose_wood := SurfaceTool.new()
	var pose_foliage := SurfaceTool.new()
	pose_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	pose_foliage.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wood_data: Dictionary = TREE_WOOD_GEOMETRY.append_wood(pose_wood, preset, "mature", scale, seed_value)
	TREE_CANOPY_GEOMETRY.append_birch_growth_canopy(
		pose_foliage, preset, scale,
		wood_data.get("attachments", []), seed_value, phase, fixed_spray_count, reference_attachments)
	var raw_arrays := [pose_wood.commit_to_arrays(), pose_foliage.commit_to_arrays()]
	var raw_vertices: Array[PackedVector3Array] = [
		raw_arrays[0][Mesh.ARRAY_VERTEX], raw_arrays[1][Mesh.ARRAY_VERTEX],
	]
	pose_wood.index()
	if not bool(wood_data.get("uses_authored_normals", false)):
		pose_wood.generate_normals()
	pose_foliage.index()
	pose_foliage.generate_normals()
	var pose_mesh := ArrayMesh.new()
	pose_wood.commit(pose_mesh)
	pose_foliage.commit(pose_mesh)
	return {
		"mesh": pose_mesh,
		"raw_vertices": raw_vertices,
		"attachments": wood_data.get("attachments", []),
		"attachment_count": (wood_data.get("attachments", []) as Array).size(),
	}


func _build_growth_blend_shapes(poses: Array[Dictionary], phases: Array[float]) -> Array:
	if poses.size() != phases.size() or poses.size() != GROWTH_POSE_PHASES.size() + 1:
		push_error("Growth pose set is incomplete")
		return []
	var mature_pose := poses[-1]
	for pose_index in poses.size():
		var pose_mesh := poses[pose_index].get("mesh") as ArrayMesh
		if pose_mesh == null or pose_mesh.get_surface_count() != 2:
			push_error("Growth pose %s did not generate both tree surfaces" % phases[pose_index])
			return []
	var mature_mesh := poses[-1].get("mesh") as ArrayMesh
	var result: Array = []
	for surface_index in 2:
		var mature_arrays: Array = mature_mesh.surface_get_arrays(surface_index)
		var mature_vertices: PackedVector3Array = mature_arrays[Mesh.ARRAY_VERTEX]
		var mature_indices: PackedInt32Array = mature_arrays[Mesh.ARRAY_INDEX]
		var mature_raw_vertices: PackedVector3Array = mature_pose.get("raw_vertices", [])[surface_index]
		if mature_vertices.is_empty() or mature_indices.is_empty() or mature_raw_vertices.size() != mature_indices.size():
			push_error("Growth base surface is missing indexed vertices")
			return []
		var surface_shapes: Array = []
		for pose_index in poses.size() - 1:
			var pose_mesh := poses[pose_index].get("mesh") as ArrayMesh
			var arrays: Array = pose_mesh.surface_get_arrays(surface_index)
			var raw: PackedVector3Array = poses[pose_index].get("raw_vertices", [])[surface_index]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			if raw.size() != mature_indices.size() or indices.size() != mature_indices.size():
				push_error("Growth phase %.2f changed the emitted vertex sequence on surface %d" % [phases[pose_index], surface_index])
				return []
			var target_data := _growth_blend_shape_arrays(poses[pose_index], surface_index, mature_indices, mature_vertices.size())
			if target_data.is_empty():
				return []
			var target_arrays: Array = target_data.get("arrays", [])
			var vertices: PackedVector3Array = target_arrays[Mesh.ARRAY_VERTEX]
			if float(target_data.get("max_position_error", INF)) > 0.01:
				push_error("Growth phase %.2f merges vertices more than 1 cm apart on surface %d" % [phases[pose_index], surface_index])
				return []
			if vertices == mature_vertices:
				push_error("Growth phase %.2f has no geometric change on surface %d" % [phases[pose_index], surface_index])
				return []
			surface_shapes.append(target_arrays)
		result.append(surface_shapes)
	return result


func _growth_base_matches_existing_mature(growth_mesh: ArrayMesh, seed_value: int) -> bool:
	if seed_value != 11:
		return true
	var existing_path := "res://features/trees/procedural/baked/forked_birch_11_mature.res"
	if not FileAccess.file_exists(existing_path):
		return true
	var existing := ResourceLoader.load(existing_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if existing == null or existing.get_surface_count() != 2:
		push_error("Existing mature seed-11 Birch bake could not be loaded for comparison")
		return false
	for surface_index in 2:
		var existing_arrays: Array = existing.surface_get_arrays(surface_index)
		var growth_arrays: Array = growth_mesh.surface_get_arrays(surface_index)
		for attribute in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			if existing_arrays[attribute] != growth_arrays[attribute]:
				push_error("Growth bake mature surface %d differs from the published mesh at array %d" % [surface_index, attribute])
				return false
	return true


func _growth_blend_shape_arrays(pose: Dictionary, surface_index: int, base_indices_value: Variant, base_vertex_count: int) -> Dictionary:
	var base_indices: PackedInt32Array = base_indices_value
	var pose_mesh := pose.get("mesh") as ArrayMesh
	if pose_mesh == null:
		return {}
	var pose_arrays: Array = pose_mesh.surface_get_arrays(surface_index)
	var pose_indices: PackedInt32Array = pose_arrays[Mesh.ARRAY_INDEX]
	var pose_normals: PackedVector3Array = pose_arrays[Mesh.ARRAY_NORMAL]
	var raw_vertices: PackedVector3Array = pose.get("raw_vertices", [])[surface_index]
	if base_indices.size() != raw_vertices.size() or pose_indices.size() != raw_vertices.size():
		push_error("Morph vertex stream does not match the mature index mapping")
		return {}
	var vertex_sums := PackedVector3Array()
	var normal_sums := PackedVector3Array()
	var counts := PackedInt32Array()
	vertex_sums.resize(base_vertex_count)
	normal_sums.resize(base_vertex_count)
	counts.resize(base_vertex_count)
	for raw_index in raw_vertices.size():
		var base_index := base_indices[raw_index]
		var pose_index := pose_indices[raw_index]
		if base_index < 0 or base_index >= base_vertex_count or pose_index < 0 or pose_index >= pose_normals.size():
			push_error("Morph vertex stream references an invalid mesh index")
			return {}
		vertex_sums[base_index] += raw_vertices[raw_index]
		normal_sums[base_index] += pose_normals[pose_index]
		counts[base_index] += 1
	var target_vertices := PackedVector3Array()
	var target_normals := PackedVector3Array()
	target_vertices.resize(base_vertex_count)
	target_normals.resize(base_vertex_count)
	var max_position_error := 0.0
	for raw_index in raw_vertices.size():
		var base_index := base_indices[raw_index]
		var mean_position := vertex_sums[base_index] / float(maxi(counts[base_index], 1))
		max_position_error = maxf(max_position_error, mean_position.distance_to(raw_vertices[raw_index]))
	for vertex_index in base_vertex_count:
		if counts[vertex_index] == 0:
			push_error("Morph vertex stream does not cover every mature vertex")
			return {}
		target_vertices[vertex_index] = vertex_sums[vertex_index] / float(counts[vertex_index])
		target_normals[vertex_index] = normal_sums[vertex_index].normalized()
	var result: Array = []
	result.resize(Mesh.ARRAY_MAX)
	result[Mesh.ARRAY_VERTEX] = target_vertices
	result[Mesh.ARRAY_NORMAL] = target_normals
	return {"arrays": result, "max_position_error": max_position_error}


func _validate_growth_bake(mesh: ArrayMesh, expected_phases: Array[float]) -> bool:
	var phases: Variant = mesh.get_meta("growth_pose_parameters", null)
	var expected := PackedFloat32Array(expected_phases.slice(0, expected_phases.size() - 1))
	if (mesh.blend_shape_mode != Mesh.BLEND_SHAPE_MODE_NORMALIZED
			or mesh.get_blend_shape_count() != expected.size()
			or not phases is PackedFloat32Array or phases != expected
			or not is_equal_approx(float(mesh.get_meta("growth_base_phase", -1.0)), 2.0)):
		push_error("Growth bake blend shape order or phase metadata is invalid")
		return false
	for shape_index in mesh.get_blend_shape_count():
		if mesh.get_blend_shape_name(shape_index) != GROWTH_POSE_NAMES[shape_index]:
			push_error("Growth bake blend shape name does not match metadata order")
			return false
	for surface_index in 2:
		var base_arrays: Array = mesh.surface_get_arrays(surface_index)
		var base_vertices: PackedVector3Array = base_arrays[Mesh.ARRAY_VERTEX]
		var base_normals: PackedVector3Array = base_arrays[Mesh.ARRAY_NORMAL]
		var shape_arrays: Array = mesh.surface_get_blend_shape_arrays(surface_index)
		if shape_arrays.size() != mesh.get_blend_shape_count():
			push_error("Growth bake surface %d is missing morph arrays" % surface_index)
			return false
		for shape_index in shape_arrays.size():
			var target: Array = shape_arrays[shape_index]
			var vertices: PackedVector3Array = target[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = target[Mesh.ARRAY_NORMAL]
			if vertices.size() != base_vertices.size() or normals.size() != base_normals.size():
				push_error("Growth shape %d has mismatched vertex or normal arrays" % shape_index)
				return false
	return true

func _validate_bake(mesh: ArrayMesh, preset: Dictionary, stage: String, seed_value: int, expected_height: float, dimensions: Dictionary, scale: float, path: String) -> bool:
	if mesh == null or mesh.get_surface_count() != 2:
		push_error("Baked mesh failed two-surface reload: " + path)
		return false
	var expected_species := String(preset.get("species", preset.id))
	var expected_evergreen := bool(preset.get("evergreen", expected_species == "woodland_fir"))
	var bounds := mesh.get_aabb()
	if not is_equal_approx(float(mesh.get_meta("trunk_radius_m", -1.0)), float(dimensions.get("trunk_radius", 0.16)) * scale):
		push_error("Baked trunk radius metadata mismatch: " + path)
		return false
	if not is_equal_approx(float(mesh.get_meta("trunk_height_m", -1.0)), expected_height):
		push_error("Baked trunk height metadata mismatch: " + path)
		return false
	if String(mesh.get_meta("species_id", "")) != expected_species or String(mesh.get_meta("stage", "")) != stage:
		push_error("Baked species/stage metadata mismatch: " + path)
		return false
	if int(mesh.get_meta("seed", -1)) != seed_value or int(mesh.get_meta("preset_version", -1)) != int(preset.get("preset_version", 1)):
		push_error("Baked seed/version metadata mismatch: " + path)
		return false
	if bool(mesh.get_meta("evergreen", false)) != expected_evergreen or mesh.get_meta("season_colors", {}) != preset.get("foliage", {}).get("palette", {}):
		push_error("Baked foliage metadata mismatch: " + path)
		return false
	if preset.get("foliage", {}).has("fruit_palette") and mesh.get_meta("fruit_palette", []) != preset.foliage.fruit_palette:
		push_error("Baked fruit metadata mismatch: " + path)
		return false
	var root_radius := float(dimensions.get("trunk_radius", 0.16)) * scale
	if bounds.position.y < -root_radius * 1.25 or bounds.end.y < expected_height * 0.80:
		push_error("Baked tree is not rooted near y=0 or has implausible bounds %s: %s" % [str(bounds), path])
		return false
	for surface in 2:
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		if vertices.is_empty() or normals.size() != vertices.size() or uvs.size() != vertices.size():
			push_error("Baked surface lacks vertices, normals or UVs: " + path)
			return false
		if surface == 1:
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			if colors.size() != vertices.size():
				push_error("Baked foliage lacks vertex wind/tint attributes: " + path)
				return false
			for color in colors:
				if color.a < 0.0 or color.a > 1.0:
					push_error("Baked foliage has an invalid root wind weight: " + path)
					return false
	if not mesh.surface_get_material(0) is StandardMaterial3D or not mesh.surface_get_material(1) is ShaderMaterial:
		push_error("Baked tree is missing the expected wood/foliage material pair: " + path)
		return false
	var species := String(preset.get("species", preset.get("id", "")))
	if _uses_detail_path(preset):
		var material := mesh.surface_get_material(0) as StandardMaterial3D
		if (material.albedo_texture == null or material.normal_texture == null or material.roughness_texture == null
				or not material.normal_enabled or not material.uv1_triplanar or not material.vertex_color_use_as_albedo):
			push_error("Baked detail species is missing its authored bark material: " + path)
			return false
		if int(mesh.get_meta("wood_geometry_version", 0)) != 2 or _triangle_count(mesh, 0) > 6000:
			push_error("Baked detailed wood is missing its version or exceeds the per-tree triangle ceiling: " + path)
			return false
		if species == "hollow_oak" and String(mesh.get_meta("cavity_facing_local", "")) != "positive_z":
			push_error("Hollow Oak is missing its authored +Z recessed cavity metadata: " + path)
			return false
	return true


func _triangle_count(mesh: ArrayMesh, surface_index: int) -> int:
	var arrays := mesh.surface_get_arrays(surface_index)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if not indices.is_empty():
		return indices.size() / 3
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	return vertices.size() / 3

func _options(args: PackedStringArray) -> Dictionary:
	var result := {}
	var i := 0
	while i + 1 < args.size():
		result[args[i].trim_prefix("--")] = args[i + 1]
		i += 2
	return result

func _uses_detail_path(preset: Dictionary) -> bool:
	var species := String(preset.get("species", preset.get("id", "")))
	return DETAIL_SPECIES.has(species) and int(preset.get("preset_version", 1)) >= 2


func _setup_materials(preset: Dictionary, seed_value: int) -> void:
	var trunk: Dictionary = preset.get("trunk", {})
	var bark: Array = trunk.get("bark_palette", ["#806044"])
	wood_mat.albedo_color = Color.html(String(bark[0]))
	wood_mat.vertex_color_use_as_albedo = true
	wood_mat.roughness = 0.88
	wood_mat.resource_name = String(preset.id) + "_wood"
	var species := String(preset.get("species", preset.get("id", "")))
	if _uses_detail_path(preset):
		var bark_detail: Dictionary = preset.get("bark", {})
		wood_mat.albedo_texture = _make_bark_texture(species, seed_value, bark_detail)
		wood_mat.normal_texture = _make_bark_normal_texture(int(bark_detail.get("texture_resolution", 128)))
		wood_mat.roughness_texture = _make_bark_roughness_texture(int(bark_detail.get("texture_resolution", 128)))
		wood_mat.normal_enabled = wood_mat.normal_texture != null
		wood_mat.normal_scale = float(bark_detail.get("normal_scale", 0.40))
		wood_mat.uv1_triplanar = bool(bark_detail.get("triplanar", true))
		wood_mat.uv1_scale = Vector3.ONE * float(bark_detail.get("triplanar_scale", 0.65))
		wood_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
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

func _make_bark_texture(species: String, seed_value: int, bark_detail: Dictionary) -> Texture2D:
	var resolution := clampi(int(bark_detail.get("texture_resolution", 128)), 64, 256)
	var image := Image.create(resolution, resolution, false, Image.FORMAT_RGBA8)
	var texture_seed := RandomNumberGenerator.new()
	texture_seed.seed = _species_seed(species, seed_value)
	var source_texture := load(BARK_BASE_COLOR) as Texture2D
	var source_image := source_texture.get_image() if source_texture != null else null
	if source_image != null and source_image.is_compressed():
		source_image.decompress()
	var birch := String(bark_detail.get("style", "")) == "silver_lenticel"
	var style := String(bark_detail.get("style", "furrowed_root_bark"))
	var source_size := Vector2i.ONE
	if source_image != null and not source_image.is_empty():
		source_size = source_image.get_size()
	for y in resolution:
		for x in resolution:
			var tone := 0.89
			if birch:
				var fiber := sin(float(x) * 0.11 + sin(float(y) * 0.055) * 0.6 + 0.4) * 0.028
				var grain := sin(float(x) * 0.36 + cos(float(y) * 0.09) * 0.45) * 0.016
				tone = 0.91 + fiber + grain + texture_seed.randf_range(-0.035, 0.035)
			else:
				var source_color := Color(0.5, 0.5, 0.5)
				if source_image != null and not source_image.is_empty():
					# Rotate the source furrows so the visible ridges follow the tree's
					# growth axis instead of stacking into horizontal rings.
					var source_pixel := Vector2i(y * source_size.x / resolution, source_size.y - 1 - x * source_size.y / resolution)
					source_color = source_image.get_pixel(source_pixel.x, source_pixel.y)
				var luminance := source_color.r * 0.299 + source_color.g * 0.587 + source_color.b * 0.114
				var contrast := 1.62 if style == "furrowed_root_bark" else 1.30
				var base_tone := 0.52 if style == "furrowed_root_bark" else 0.62
				tone = clampf(base_tone + luminance * contrast + texture_seed.randf_range(-0.015, 0.015), 0.62, 1.0)
			image.set_pixel(x, y, Color(tone, tone * 0.99, tone * 0.96, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = species + "_seeded_bark_detail"
	return texture


func _make_bark_normal_texture(resolution: int) -> Texture2D:
	var source_texture := load(BARK_NORMAL) as Texture2D
	var source_image := source_texture.get_image() if source_texture != null else null
	if source_image == null or source_image.is_empty():
		return null
	if source_image.is_compressed():
		source_image.decompress()
	var source_size := source_image.get_size()
	var image := Image.create(resolution, resolution, false, Image.FORMAT_RGBA8)
	for y in resolution:
		for x in resolution:
			var sx := y * source_size.x / resolution
			var sy := source_size.y - 1 - x * source_size.y / resolution
			var source_normal := source_image.get_pixel(sx, sy)
			var tangent_x := source_normal.r * 2.0 - 1.0
			var tangent_y := source_normal.g * 2.0 - 1.0
			# The texel pattern is rotated clockwise with its tangent-space vector.
			var normal := Vector3(tangent_y, -tangent_x, source_normal.b * 2.0 - 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0))
	image.generate_mipmaps(true)
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "growth_aligned_bark_normal"
	return texture


func _make_bark_roughness_texture(resolution: int) -> Texture2D:
	var source_texture := load(BARK_ROUGHNESS) as Texture2D
	var source_image := source_texture.get_image() if source_texture != null else null
	if source_image == null or source_image.is_empty():
		return null
	if source_image.is_compressed():
		source_image.decompress()
	var source_size := source_image.get_size()
	var image := Image.create(resolution, resolution, false, Image.FORMAT_RGBA8)
	for y in resolution:
		for x in resolution:
			var sx := y * source_size.x / resolution
			var sy := source_size.y - 1 - x * source_size.y / resolution
			var source_pixel := source_image.get_pixel(sx, sy)
			var roughness := clampf(0.82 + (source_pixel.r - 0.5) * 0.24, 0.72, 0.96)
			image.set_pixel(x, y, Color(roughness, roughness, roughness, 1.0))
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	texture.resource_name = "growth_aligned_bark_roughness"
	return texture


func _species_seed(species: String, seed_value: int) -> int:
	var mixed := seed_value ^ 2166136261
	for byte in species.to_ascii_buffer():
		mixed = int((mixed ^ int(byte)) * 16777619) & 0x7fffffff
	return maxi(mixed, 1)


func _generate(preset: Dictionary, stage: String, scale: float, seed_value: int) -> Dictionary:
	var d: Dictionary = preset.get("dimensions_m", {})
	var trunk: Dictionary = preset.get("trunk", {})
	var branching: Dictionary = preset.get("branching", {})
	var species := String(preset.get("species", "forked_birch"))
	if _uses_detail_path(preset):
		var wood_data: Dictionary = TREE_WOOD_GEOMETRY.append_wood(wood, preset, stage, scale, seed_value)
		TREE_CANOPY_GEOMETRY.append_canopy(foliage, preset, stage, height, scale, wood_data.get("attachments", []), seed_value)
		return wood_data
	var h := float(d.get("height", 5.0)) * scale
	var radius := float(d.get("trunk_radius", 0.16)) * scale
	var width := float(d.get("crown_width", 3.0)) * scale
	var lean := deg_to_rad(float(trunk.get("lean_degrees", 0.0)))
	var top := Vector3(sin(lean) * h * float(trunk.get("sweep_ratio", 0.18)), h, 0.0)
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
	elif species == "berry_rowan":
		tips = _rowan_branches(top, radius, width, branching, bark_a, bark_b)
		_rowan_crown(preset, tips, h, width)
	elif species == "broad_elder":
		tips = _elder_branches(top, radius, width, branching, bark_a, bark_b)
		_elder_crown(preset, tips, h, width)
	elif species == "leaning_creek_tree":
		tips = _leaning_branches(top, radius, width, branching, bark_a, bark_b)
		_leaning_crown(preset, tips, h, width, top.x)
	elif species == "tiered_hazel":
		_tiered_hazel(preset, top, radius, width, branching, bark_a, bark_b)
	elif species == "weeping_willow":
		_weeping_willow(preset, top, radius, width, branching, bark_a, bark_b)
	else:
		tips = _birch_branches(top, radius, width, count, branching, bark_a, bark_b)
		_birch_crown(preset, tips, h, width, stage)
	return {"uses_authored_normals": false}

func _rowan_branches(top: Vector3, radius: float, width: float, data: Dictionary, a: Color, b: Color) -> Array[Vector3]:
	var tips: Array[Vector3] = []
	var count := maxi(5, int(data.get("primary_count", 6)))
	var fork := top * float(data.get("fork_height_ratio", 0.4))
	var lo := float(data.get("min_length_ratio", 0.48))
	var hi := float(data.get("max_length_ratio", 0.76))
	var bias := float(data.get("vertical_bias", 0.26))
	for i in count:
		var angle := TAU * float(i) / count + rng.randf_range(-0.24, 0.24)
		var start := fork * (0.72 + 0.28 * float(i % 3) / 2.0)
		var length := width * rng.randf_range(lo, hi) * 0.34
		var end := start + Vector3(cos(angle) * length, length * bias, sin(angle) * length)
		var mid := start.lerp(end, 0.56)
		_cylinder(wood, start, mid, radius * 0.27, radius * 0.12, a, b, 6)
		var twig := end + Vector3(cos(angle) * length * 0.14, length * 0.10, sin(angle) * length * 0.14)
		_cylinder(wood, mid, twig, radius * 0.12, radius * 0.025, b, b, 5)
		tips.append(twig)
	return tips

func _rowan_crown(preset: Dictionary, tips: Array[Vector3], h: float, width: float) -> void:
	var colors := _colors(preset)
	var leaf_size := float(preset.get("foliage", {}).get("leaf_size", 0.2))
	var r := maxf(leaf_size * 1.4, width * 0.19) * sqrt(float(preset.get("crown", {}).get("density", 1.0)))
	var center := Vector3(0, h * 0.78, 0)
	for tip in tips:
		var size := r * rng.randf_range(0.65, 0.92)
		var c := tip.lerp(center, 0.12)
		_sphere(c, Vector3(size, size * 1.18, size), colors, 6, 8)
		# Rowan's crown is a series of small, airy lobes instead of a solid canopy.
		_sphere(c + Vector3(0, size * 0.34, 0), Vector3(size * 0.70, size * 0.72, size * 0.70), colors, 5, 7)
	_sphere(center, Vector3(r * 0.8, h * 0.10, r * 0.8), colors, 6, 8)
	var fruit_colors := _fruit_colors(preset)
	if not fruit_colors.is_empty():
		for tip in tips:
			for fruit_index in 3:
				var t := 0.45 + float(fruit_index) * 0.2
				var fruit := tip.lerp(center, 1.0 - t)
				fruit += Vector3(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.04, 0.04), rng.randf_range(-0.07, 0.07)) * r
				var fruit_radius := maxf(leaf_size * 0.07, 0.018)
				_sphere(fruit, Vector3.ONE * fruit_radius, fruit_colors, 4, 5)

func _elder_branches(top: Vector3, radius: float, width: float, data: Dictionary, a: Color, b: Color) -> Array[Vector3]:
	var tips: Array[Vector3] = []
	var count := maxi(5, int(data.get("primary_count", 2)) + 3)
	var start_y := top.y * float(data.get("fork_height_ratio", 0.3))
	var lo := float(data.get("min_length_ratio", 0.74))
	var hi := float(data.get("max_length_ratio", 1.0))
	for i in count:
		var angle := TAU * float(i) / count + rng.randf_range(-0.16, 0.16)
		var start := Vector3(top.x * start_y / maxf(top.y, 0.01), start_y + float(i % 2) * top.y * 0.08, 0)
		var length := width * rng.randf_range(lo, hi) * 0.33
		var end := start + Vector3(cos(angle) * length, length * rng.randf_range(0.04, 0.16), sin(angle) * length)
		_cylinder(wood, start, end, radius * 0.34, radius * 0.055, a, b, 6)
		tips.append(end)
	return tips

func _elder_crown(preset: Dictionary, tips: Array[Vector3], h: float, width: float) -> void:
	var colors := _colors(preset)
	var center_y := h * 0.69
	var radial := width * 0.45
	_sphere(Vector3(0, center_y, 0), Vector3(radial, h * 0.31, radial), colors, 8, 11)
	for index in tips.size():
		var tip := tips[index]
		var size := radial * rng.randf_range(0.32, 0.43)
		_sphere(tip + Vector3(0, h * 0.04, 0), Vector3(size, size * 0.92, size), colors, 7, 9)
	# Extra low lobes broaden the elder canopy under its two long primary limbs.
	for layer in 2:
		var layer_y := center_y + (float(layer) - 0.5) * h * 0.11
		for i in 7:
			var angle := TAU * float(i) / 7.0 + float(layer) * 0.25
			var p := Vector3(cos(angle) * radial * 0.48, layer_y, sin(angle) * radial * 0.48)
			_sphere(p, Vector3(radial * 0.35, h * 0.16, radial * 0.34), colors, 7, 9)

func _leaning_branches(top: Vector3, radius: float, width: float, data: Dictionary, a: Color, b: Color) -> Array[Vector3]:
	var tips: Array[Vector3] = []
	var count := maxi(4, int(data.get("primary_count", 4)))
	var lo := float(data.get("min_length_ratio", 0.58))
	var hi := float(data.get("max_length_ratio", 0.9))
	var bias := float(data.get("vertical_bias", 0.08))
	for i in count:
		var t := 0.40 + 0.43 * float(i) / maxf(float(count - 1), 1.0)
		var start := top * t
		var angle := TAU * float(i) / count + rng.randf_range(-0.20, 0.20)
		var length := width * rng.randf_range(lo, hi) * 0.30
		var end := start + Vector3(cos(angle) * length, length * bias, sin(angle) * length)
		var twig := end + Vector3(cos(angle) * length * 0.16, length * 0.08, sin(angle) * length * 0.16)
		_cylinder(wood, start, end, radius * 0.31, radius * 0.07, a, b, 6)
		_cylinder(wood, end, twig, radius * 0.07, radius * 0.02, b, b, 5)
		tips.append(twig)
	return tips

func _leaning_crown(preset: Dictionary, tips: Array[Vector3], h: float, width: float, lean_x: float) -> void:
	var colors := _colors(preset)
	var center := Vector3(lean_x * 0.86, h * 0.79, 0)
	var radius := width * 0.24
	for tip in tips:
		var size := radius * rng.randf_range(0.64, 0.90)
		_sphere(tip.lerp(center, 0.2), Vector3(size, size * 0.76, size), colors, 6, 8)
	_sphere(center, Vector3(radius * 0.92, h * 0.13, radius * 0.88), colors, 7, 9)

func _tiered_hazel(preset: Dictionary, top: Vector3, radius: float, width: float, data: Dictionary, a: Color, b: Color) -> void:
	var colors := _colors(preset)
	var layers := maxi(3, int(preset.get("crown", {}).get("layers", 3)))
	var branches_per_tier := maxi(6, int(data.get("primary_count", 3)) * 2)
	var lo := float(data.get("min_length_ratio", 0.55))
	var hi := float(data.get("max_length_ratio", 0.8))
	for tier in layers:
		var t := 0.32 + 0.48 * float(tier) / maxf(float(layers - 1), 1.0)
		var center := top * t
		var reach := width * rng.randf_range(lo, hi) * 0.36
		for i in branches_per_tier:
			var angle := TAU * float(i) / branches_per_tier + float(tier) * 0.31 + rng.randf_range(-0.08, 0.08)
			var end := center + Vector3(cos(angle) * reach, reach * float(data.get("vertical_bias", 0.16)), sin(angle) * reach)
			_cylinder(wood, center, end, radius * 0.17, radius * 0.027, a, b, 5)
			var size := reach * 0.66
			_sphere(center.lerp(end, 0.78), Vector3(size, size * 0.62, size), colors, 6, 8)
			if i % 2 == 0:
				_sphere(end, Vector3(size * 0.82, size * 0.7, size * 0.82), colors, 6, 8)

func _weeping_willow(preset: Dictionary, top: Vector3, radius: float, width: float, data: Dictionary, a: Color, b: Color) -> void:
	var colors := _colors(preset)
	var count := maxi(6, int(data.get("primary_count", 6)))
	var start_ratio := maxf(float(data.get("fork_height_ratio", 0.3)), 0.62)
	var lo := float(data.get("min_length_ratio", 0.6))
	var hi := float(data.get("max_length_ratio", 0.88))
	for i in count:
		var angle := TAU * float(i) / count + rng.randf_range(-0.12, 0.12)
		var branch_height := start_ratio + 0.12 * float(i % 3) / 2.0
		var start := top * branch_height
		var reach := width * rng.randf_range(lo, hi) * 0.48
		var horizontal := Vector3(cos(angle) * reach, 0, sin(angle) * reach)
		var drop := minf(reach * rng.randf_range(0.52, 0.72), start.y * 0.72)
		var p1 := start + horizontal * 0.34 + Vector3(0, reach * 0.12, 0)
		var p2 := start + horizontal * 0.78 - Vector3(0, drop * 0.25, 0)
		var end := start + horizontal - Vector3(0, drop, 0)
		var points := [start, p1, p2, end]
		for segment in 3:
			var r0 := radius * (0.22 - float(segment) * 0.055)
			var r1 := radius * (0.18 - float(segment) * 0.05)
			_cylinder(wood, points[segment], points[segment + 1], r0, r1, a, b, 5)
		for t in [0.24, 0.42, 0.60, 0.78, 0.95]:
			var pos := start.lerp(end, t)
			var size := reach * rng.randf_range(0.085, 0.12)
			_sphere(pos, Vector3(size, size * 2.4, size), colors, 6, 7)
	_sphere(Vector3(top.x * 0.72, top.y * 0.83, 0), Vector3(width * 0.28, top.y * 0.18, width * 0.28), colors, 7, 10)

func _fruit_colors(preset: Dictionary) -> Array[Color]:
	var values: Array = preset.get("foliage", {}).get("fruit_palette", [])
	if values.is_empty():
		return []
	var summer := Color.html(String(preset.get("foliage", {}).get("palette", {}).get("summer", "#78934b")))
	var result: Array[Color] = []
	for value in values:
		var target := Color.html(String(value))
		result.append(Color(
			clampf(target.r / maxf(summer.r, 0.02), 0.0, 1.0),
			clampf(target.g / maxf(summer.g, 0.02), 0.0, 1.0),
			clampf(target.b / maxf(summer.b, 0.02), 0.0, 1.0)))
	return result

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
