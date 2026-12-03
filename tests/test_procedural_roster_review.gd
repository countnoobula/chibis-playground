extends SceneTree

## Focused review fixture for the five remaining First Steps tree species.
## By default it checks the checked-in baseline bakes. Candidate and comparison
## bake directories are supplied with --candidate-dir= and --compare-dir=.

const TREE_SCENE_PATH := "res://features/trees/procedural/procedural_tree.tscn"
const BASELINE_BAKE_DIR := "res://features/trees/procedural/baked"
const APPROVED_DIR := "res://assets/environment/woodland/valley_trees/approved"
const TITLE_SCENE_PATH := "res://ui/menu/main_menu.tscn"
const ROOFTOP_SCENE_PATH := "res://levels/rooftop_gym/rooftop_parkour_gym.tscn"
const SPECIES := [
	"berry_rowan",
	"broad_elder",
	"leaning_creek_tree",
	"tiered_hazel",
	"weeping_willow",
]
const META_KEYS := [
	"species_id", "stage", "seed", "preset_version", "trunk_radius_m",
	"trunk_height_m", "evergreen", "season_colors", "fruit_palette",
	"wood_geometry_version", "wood_triangle_count", "wood_attachment_count",
	"cavity_facing_local", "cavity_recess_depth_m",
]
const CAPTURE_ORIGIN := Vector3(-9.0, 0.0, 13.0)

var _candidate_dir := BASELINE_BAKE_DIR
var _compare_dir := ""
var _capture_dir := ""
var _failures := 0
var _checks := 0
var _candidates: Dictionary[String, ArrayMesh] = {}
var _references: Dictionary[String, PackedScene] = {}
var _labels: CanvasLayer


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_parse_options()
	if not _load_candidates():
		_finish()
		return
	_check_repeat_bakes()
	var tree_scene := load(TREE_SCENE_PATH) as PackedScene
	_check(tree_scene != null, "the shared placed-tree scene loads")
	var references_ready := true
	for species: String in SPECIES:
		var reference := load(APPROVED_DIR.path_join(species + ".glb")) as PackedScene
		_references[species] = reference
		references_ready = references_ready and _check(reference != null, "%s approved GLB imports" % species)
	if tree_scene == null or not references_ready or _candidates.size() != SPECIES.size():
		_finish()
		return
	_check_native_meshes()
	var rooftop := await _open_rooftop()
	_check(rooftop != null, "the normal Title → Atlas → Rooftop entry opens the fixture")
	if rooftop != null:
		_prepare_rooftop(rooftop)
		await _check_runtime_instances(rooftop, tree_scene)
		if not _capture_dir.is_empty() and DisplayServer.get_name() != "headless":
			await _capture_galleries(rooftop, tree_scene)
			await _capture_species_details(rooftop, tree_scene)
	print("PROCEDURAL_ROSTER_REVIEW %s: %d checks, %d failures" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures,
	])
	if not _capture_dir.is_empty():
		print("ROSTER_REVIEW_CAPTURES: ", _capture_dir)
	_finish()


func _parse_options() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--candidate-dir="):
			_candidate_dir = argument.trim_prefix("--candidate-dir=").trim_suffix("/")
		elif argument.begins_with("--compare-dir="):
			_compare_dir = argument.trim_prefix("--compare-dir=").trim_suffix("/")
		elif argument.begins_with("--capture-dir="):
			_capture_dir = argument.trim_prefix("--capture-dir=").trim_suffix("/")
	if not _capture_dir.is_empty():
		var absolute_capture_dir := ProjectSettings.globalize_path(_capture_dir)
		if DirAccess.make_dir_recursive_absolute(absolute_capture_dir) != OK:
			_check(false, "the capture directory can be created")
		else:
			_capture_dir = absolute_capture_dir
	print("ROSTER_REVIEW_INPUT candidate_dir=%s compare_dir=%s" % [
		_candidate_dir, _compare_dir if not _compare_dir.is_empty() else "(not supplied)",
	])


func _load_candidates() -> bool:
	var complete := true
	for species: String in SPECIES:
		var path := _candidate_path(_candidate_dir, species)
		var baked := ResourceLoader.load(path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		if not _check(baked != null, "%s candidate bake loads from %s" % [species, path]):
			complete = false
			continue
		_candidates[species] = baked
	return complete


func _check_native_meshes() -> void:
	for species: String in SPECIES:
		var mesh: ArrayMesh = _candidates[species]
		if not _check(mesh.get_surface_count() == 2, "%s has separate native wood and foliage surfaces" % species):
			continue
		var bounds := mesh.get_aabb()
		var radius := float(mesh.get_meta("trunk_radius_m", 0.0))
		var height := float(mesh.get_meta("trunk_height_m", 0.0))
		_check(String(mesh.get_meta("species_id", "")) == species,
			"%s carries its stable species ID" % species)
		_check(String(mesh.get_meta("stage", "")) == "mature"
			and int(mesh.get_meta("seed", -1)) == 11
			and int(mesh.get_meta("preset_version", -1)) > 0,
			"%s carries the seed-11 mature stage and preset version" % species)
		var useful_bounds := (
			is_finite(bounds.position.x) and is_finite(bounds.position.y) and is_finite(bounds.position.z)
			and is_finite(bounds.size.x) and is_finite(bounds.size.y) and is_finite(bounds.size.z)
			and bounds.position.y >= -0.50 and bounds.position.y <= 0.25
			and bounds.size.y >= 3.0 and bounds.size.x >= radius * 1.2
			and bounds.size.z >= radius * 1.2 and radius > 0.0 and height > 0.0
			and bounds.end.y >= height * 0.72
		)
		_check(useful_bounds,
			"%s has useful grounded bounds %s and trunk metadata %.2fm / %.2fm" % [
				species, str(bounds), radius, height,
			])
		_check_surface_arrays(mesh, species, 0, false)
		_check_surface_arrays(mesh, species, 1, true)
		var foliage_material := mesh.surface_get_material(1) as ShaderMaterial
		_check(foliage_material != null
			and bool(foliage_material.get_shader_parameter("use_vertex_wind_weight"))
			and float(foliage_material.get_shader_parameter("wind_amplitude")) > 0.0,
			"%s foliage material consumes rooted vertex wind weights" % species)
		_check_season_metadata(mesh, species)
		if species == "berry_rowan":
			var fruit: Variant = mesh.get_meta("fruit_palette", [])
			_check(fruit is Array and not fruit.is_empty(), "Berry Rowan retains its fruit palette")
		var reference_bounds := _reference_bounds(species)
		if reference_bounds.has_volume():
			var height_ratio := bounds.size.y / reference_bounds.size.y
			var width_ratio := maxf(bounds.size.x, bounds.size.z) / maxf(reference_bounds.size.x, reference_bounds.size.z)
			_check(height_ratio >= 0.55 and height_ratio <= 1.55
				and width_ratio >= 0.40 and width_ratio <= 1.80,
				"%s bounds stay comparable to its approved model (height %.2f×, crown span %.2f×)" % [
				species, height_ratio, width_ratio,
			])


func _check_surface_arrays(mesh: ArrayMesh, species: String, surface_index: int, foliage_surface: bool) -> void:
	var label := "%s %s surface" % [species, "foliage" if foliage_surface else "wood"]
	var arrays := mesh.surface_get_arrays(surface_index)
	if not _check(arrays.size() > Mesh.ARRAY_TEX_UV
		and arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array
		and arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array
		and arrays[Mesh.ARRAY_TEX_UV] is PackedVector2Array,
		label + " has native vertices, normals, and UVs"):
		return
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var attributes_match := not vertices.is_empty() and normals.size() == vertices.size() and uvs.size() == vertices.size()
	var finite_data := attributes_match
	var normalized_normals := attributes_match
	var varied_uvs := false
	var min_u := INF
	var max_u := -INF
	var min_v := INF
	var max_v := -INF
	for index in vertices.size():
		var vertex := vertices[index]
		var normal := normals[index]
		var uv := uvs[index]
		finite_data = finite_data and is_finite(vertex.x) and is_finite(vertex.y) and is_finite(vertex.z)
		finite_data = finite_data and is_finite(uv.x) and is_finite(uv.y)
		finite_data = finite_data and is_finite(normal.x) and is_finite(normal.y) and is_finite(normal.z)
		var normal_length := normal.length()
		normalized_normals = normalized_normals and normal_length >= 0.60 and normal_length <= 1.40
		min_u = minf(min_u, uv.x)
		max_u = maxf(max_u, uv.x)
		min_v = minf(min_v, uv.y)
		max_v = maxf(max_v, uv.y)
	varied_uvs = (max_u - min_u) > 0.05 or (max_v - min_v) > 0.05
	_check(attributes_match and finite_data and normalized_normals,
		label + " has finite positions and normalized matching normals")
	_check(varied_uvs, label + " UVs cover a meaningful range")
	if not foliage_surface:
		return
	if not _check(arrays.size() > Mesh.ARRAY_COLOR and arrays[Mesh.ARRAY_COLOR] is PackedColorArray,
		label + " carries per-vertex wind weights"):
		return
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var valid_weights := colors.size() == vertices.size()
	var minimum_weight := 1.0
	var maximum_weight := 0.0
	for color: Color in colors:
		valid_weights = valid_weights and is_finite(color.a) and color.a >= 0.0 and color.a <= 1.0
		minimum_weight = minf(minimum_weight, color.a)
		maximum_weight = maxf(maximum_weight, color.a)
	var weight_span := maximum_weight - minimum_weight
	var detailed_v2 := int(mesh.get_meta("wood_geometry_version", 0)) >= 2
	var minimum_required_tip_weight := 0.28 if detailed_v2 else 0.70
	var required_span := 0.24 if detailed_v2 else 0.20
	var rooted_wind := (
		minimum_weight <= (0.05 if detailed_v2 else 0.62)
		and maximum_weight >= minimum_required_tip_weight
		and weight_span >= required_span
	)
	_check(valid_weights and rooted_wind,
		label + " weights keep attachments steadier than moving tips (%.2f–%.2f, wood v%d)" % [
			minimum_weight, maximum_weight, int(mesh.get_meta("wood_geometry_version", 1)),
		])


func _check_season_metadata(mesh: ArrayMesh, species: String) -> void:
	var palettes: Variant = mesh.get_meta("season_colors", {})
	var complete := palettes is Dictionary
	if complete:
		for season: String in ["summer", "autumn", "winter"]:
			complete = complete and palettes.has(season)
	_check(complete, "%s has summer, autumn, and winter palette metadata" % species)


func _check_repeat_bakes() -> void:
	if _compare_dir.is_empty():
		print("ROSTER_REPEAT_BAKE_CHECK: skipped; pass --compare-dir=<second scratch bake directory> to compare")
		return
	for species: String in SPECIES:
		var first: ArrayMesh = _candidates.get(species)
		var second_path := _candidate_path(_compare_dir, species)
		var second := ResourceLoader.load(second_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		if not _check(first != null and second != null,
			"%s loads from both independent bake directories" % species):
			continue
		var same := first.get_surface_count() == second.get_surface_count()
		if same:
			for surface in first.get_surface_count():
				same = same and first.surface_get_arrays(surface) == second.surface_get_arrays(surface)
			for key: String in META_KEYS:
				var first_has_meta := first.has_meta(key)
				var second_has_meta := second.has_meta(key)
				same = same and first_has_meta == second_has_meta
				if first_has_meta and second_has_meta:
					same = same and first.get_meta(key) == second.get_meta(key)
			var aabb_a := first.get_aabb()
			var aabb_b := second.get_aabb()
			same = same and aabb_a.is_equal_approx(aabb_b)
		_check(same, "%s geometry, attributes, bounds, and bake metadata repeat exactly" % species)


func _check_runtime_instances(rooftop: Node3D, tree_scene: PackedScene) -> void:
	var runner := rooftop.get_node_or_null("ChibiRunner") as ParkourController
	var position := Vector3(1.0, 0.0, 23.0)
	for species: String in SPECIES:
		var tree := _instantiate_candidate(tree_scene, species)
		tree.name = "RosterReview_%s" % species
		rooftop.add_child(tree)
		tree.global_position = position
		tree.reset_physics_interpolation()
		await physics_frame
		await physics_frame
		var mesh_instance := tree.get_node("TreeMesh") as MeshInstance3D
		var active_mesh := mesh_instance.mesh as ArrayMesh
		var collision := tree.get_node("TrunkCollision") as CollisionShape3D
		var cylinder := collision.shape as CylinderShape3D
		var expected_radius := float(active_mesh.get_meta("trunk_radius_m", -1.0))
		var expected_height := float(active_mesh.get_meta("trunk_height_m", -1.0))
		_check(tree.stage == "mature" and active_mesh == _candidates[species],
			"%s shared scene displays its baked mature stage" % species)
		_check(cylinder != null and is_equal_approx(cylinder.radius, expected_radius)
			and is_equal_approx(cylinder.height, expected_height)
			and is_equal_approx(collision.position.y, expected_height * 0.5),
			"%s trunk collision follows its bake metadata" % species)
		var ray_y := clampf(expected_height * 0.35, 0.10, 0.55)
		var ray := PhysicsRayQueryParameters3D.create(
			position + Vector3(-1.5, ray_y, 0.0), position + Vector3(1.5, ray_y, 0.0), 1)
		var hit := rooftop.get_world_3d().direct_space_state.intersect_ray(ray)
		_check(hit.get("collider") == tree, "%s trunk answers a physics ray" % species)
		if runner != null:
			var start_x := expected_radius + 1.0
			runner.global_position = position + Vector3(-start_x, 0.12, 0.0)
			runner.velocity = Vector3.ZERO
			var motion := Vector3(start_x * 2.0, 0.0, 0.0)
			var player_hit := runner.move_and_collide(motion, true)
			_check(player_hit != null and player_hit.get_collider() == tree,
				"Chibi stops at the %s trunk" % species)
		var foliage := _foliage_material(tree)
		_check(foliage != null and bool(foliage.get_shader_parameter("use_vertex_wind_weight")),
			"%s runtime foliage keeps per-vertex wind weighting" % species)
		_check_runtime_season_controls(tree, active_mesh, species)
		tree.free()
		await physics_frame
	if runner != null:
		runner.velocity = Vector3.ZERO


func _check_runtime_season_controls(tree: ProceduralTree3D, mesh: ArrayMesh, species: String) -> void:
	var foliage := _foliage_material(tree)
	if not _check(foliage != null, "%s runtime foliage material is available" % species):
		return
	var palettes: Dictionary = mesh.get_meta("season_colors", {})
	var autumn: Variant = palettes.get("autumn", null)
	if autumn is String:
		autumn = Color.html(autumn)
	tree.set_season(&"autumn")
	var actual_autumn: Color = foliage.get_shader_parameter("base_color")
	var autumn_matches := autumn is Color and actual_autumn.is_equal_approx(autumn)
	_check(autumn_matches and bool(foliage.get_shader_parameter("foliage_visible")),
		"%s runtime instance applies its autumn palette" % species)
	tree.set_season(&"winter")
	_check(not bool(foliage.get_shader_parameter("foliage_visible"))
		or bool(mesh.get_meta("evergreen", false)),
		"%s runtime instance applies its deciduous winter visibility" % species)
	tree.set_season(&"summer")
	tree.set_wind_preview(0.0)
	var calm := float(foliage.get_shader_parameter("wind_amplitude"))
	tree.set_wind_preview(2.0)
	var gust := float(foliage.get_shader_parameter("wind_amplitude"))
	_check(is_zero_approx(calm) and gust > calm,
		"%s runtime instance exposes independent calm and gust wind strengths" % species)
	tree.set_wind_preview(1.0)


func _capture_galleries(rooftop: Node3D, tree_scene: PackedScene) -> void:
	var camera := Camera3D.new()
	camera.name = "ProceduralRosterReviewCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 36.0
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rooftop.add_child(camera)
	camera.make_current()
	var gallery_center := CAPTURE_ORIGIN
	_aim_camera(camera, gallery_center + Vector3(0.0, 8.0, 10.0), gallery_center + Vector3(0.0, 3.8, 0.0))
	print("ROSTER_RENDER_CONTEXT method=%s driver=%s viewport=%s platform=%s" % [
		RenderingServer.get_current_rendering_method(), RenderingServer.get_current_rendering_driver_name(),
		str(root.get_viewport().size), OS.get_name(),
	])
	RenderingServer.global_shader_parameter_set(&"first_steps_breeze_phase", 0.73)
	_labels = _create_gallery_labels("MATURE · left to right", SPECIES)
	var background := await _capture_image("five-roster-background.png")
	var candidates_root := Node3D.new()
	candidates_root.name = "ProceduralCandidates"
	rooftop.add_child(candidates_root)
	candidates_root.position = gallery_center
	var candidates: Array[ProceduralTree3D] = []
	for index in SPECIES.size():
		var species: String = SPECIES[index]
		var tree := _instantiate_candidate(tree_scene, species)
		candidates_root.add_child(tree)
		tree.position = Vector3((index - 2) * 12.5, 0.0, 0.0)
		tree.reset_physics_interpolation()
		_set_fixed_wind(tree)
		tree.set_wind_preview(0.0)
		candidates.append(tree)
	await _settle_render()
	var candidate_calm := await _capture_image("five-candidates-front-calm.png")
	for tree: ProceduralTree3D in candidates:
		tree.set_wind_preview(2.0)
	RenderingServer.global_shader_parameter_set(&"first_steps_breeze_phase", 1.73)
	await _settle_render()
	var candidate_gust := await _capture_image("five-candidates-front-gust.png")
	var wind_pixels := _count_different_pixels(candidate_calm, candidate_gust, 0.025)
	_check(wind_pixels > 20, "a fixed-phase gust moves visible foliage (%d changed pixels)" % wind_pixels)
	for tree: ProceduralTree3D in candidates:
		tree.set_wind_preview(0.0)
		tree.set_season(&"autumn")
	RenderingServer.global_shader_parameter_set(&"first_steps_breeze_phase", 0.73)
	await _settle_render()
	await _capture_image("five-candidates-autumn.png")
	for tree: ProceduralTree3D in candidates:
		tree.set_season(&"winter")
	await _settle_render()
	await _capture_image("five-candidates-winter.png")
	_candidates_to_base_season(candidates)
	candidates_root.queue_free()
	await process_frame
	var approved_root := Node3D.new()
	approved_root.name = "ApprovedReferences"
	rooftop.add_child(approved_root)
	approved_root.position = gallery_center
	for index in SPECIES.size():
		var species: String = SPECIES[index]
		var reference := _references[species].instantiate() as Node3D
		approved_root.add_child(reference)
		reference.position = Vector3((index - 2) * 12.5, 0.0, 0.0)
		reference.reset_physics_interpolation()
		_set_fixed_reference_materials(reference, 0.0)
	await _settle_render()
	var approved_image := await _capture_image("five-approved-front.png")
	_check_matched_background(background, candidate_calm, approved_image)
	_labels.queue_free()
	_labels = null
	approved_root.queue_free()
	camera.queue_free()
	await process_frame


func _capture_species_details(rooftop: Node3D, tree_scene: PackedScene) -> void:
	var camera := Camera3D.new()
	camera.name = "ProceduralRosterDetailCamera"
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	rooftop.add_child(camera)
	camera.make_current()
	var gallery := Node3D.new()
	gallery.name = "ProceduralRosterDetails"
	rooftop.add_child(gallery)
	for species: String in SPECIES:
		var candidate_mesh: ArrayMesh = _candidates[species]
		var candidate_bounds := candidate_mesh.get_aabb()
		var reference_scene: PackedScene = _references[species]
		var reference_instance := reference_scene.instantiate() as Node3D
		var reference_bounds := _node_bounds(reference_instance, Transform3D.IDENTITY)
		reference_instance.free()
		var half_width := maxf(
			maxf(candidate_bounds.size.x, candidate_bounds.size.z),
			maxf(reference_bounds.size.x, reference_bounds.size.z)) * 0.5
		var separation := half_width + 1.0
		var pair_width := separation * 2.0 + half_width * 2.0
		var camera_height := maxf(
			maxf(candidate_bounds.size.y, reference_bounds.size.y) * 1.45,
			pair_width / 1.72 * 1.08)
		var center := CAPTURE_ORIGIN
		_aim_camera(camera, center + Vector3(0.0, 7.0, 11.0), center + Vector3(0.0, 3.6, 0.0))
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = camera_height
		_labels = _create_pair_labels("%s · matched front detail" % _display_name(species))
		var pair := Node3D.new()
		gallery.add_child(pair)
		pair.position = center
		var candidate := _instantiate_candidate(tree_scene, species)
		pair.add_child(candidate)
		candidate.position = Vector3(-separation, 0.0, 0.0)
		candidate.rotation.y = deg_to_rad(15.0)
		_set_fixed_wind(candidate)
		candidate.set_wind_preview(0.0)
		var reference := reference_scene.instantiate() as Node3D
		pair.add_child(reference)
		reference.position = Vector3(separation, 0.0, 0.0)
		reference.rotation.y = deg_to_rad(15.0)
		_set_fixed_reference_materials(reference, 0.0)
		await _settle_render()
		await _capture_image(species + "-matched-front-detail.png")
		_labels.queue_free()
		await process_frame
		_labels = _create_pair_labels("%s · player-eye view" % _display_name(species))
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 78.0
		var eye_distance := 11.0
		_aim_camera(camera, center + Vector3(0.0, 1.62, eye_distance), center + Vector3(0.0, 2.7, 0.0))
		await _settle_render()
		await _capture_image(species + "-player-eye-pair.png")
		pair.queue_free()
		_labels.queue_free()
		_labels = null
		await process_frame
	gallery.queue_free()
	camera.queue_free()
	await process_frame


func _check_matched_background(background: Image, candidate: Image, approved: Image) -> void:
	if background == null or candidate == null or approved == null:
		_check(false, "the paired galleries and blank background were captured")
		return
	if background.get_size() != candidate.get_size() or candidate.get_size() != approved.get_size():
		_check(false, "candidate and approved galleries use the same viewport size")
		return
	var matched_background_pixels := 0
	var maximum_difference := 0.0
	for y in background.get_height():
		for x in background.get_width():
			var back := background.get_pixel(x, y)
			var candidate_pixel := candidate.get_pixel(x, y)
			var approved_pixel := approved.get_pixel(x, y)
			if _color_delta(candidate_pixel, back) <= 0.025 and _color_delta(approved_pixel, back) <= 0.025:
				matched_background_pixels += 1
				maximum_difference = maxf(maximum_difference, _color_delta(candidate_pixel, approved_pixel))
	var total := background.get_width() * background.get_height()
	var fraction := float(matched_background_pixels) / maxf(1.0, float(total))
	print("ROSTER_MATCHED_BACKGROUND pixels=%d/%d fraction=%.3f max_delta=%.5f" % [
		matched_background_pixels, total, fraction, maximum_difference,
	])
	_check(fraction >= 0.35 and maximum_difference <= 0.05,
		"front galleries share pixel-aligned background pixels within tolerance")
	var static_band_start := int(background.get_height() * 0.06)
	var static_band_end := int(background.get_height() * 0.20)
	var stable_band_pixels := 0
	var band_pixels := 0
	for y in range(static_band_start, static_band_end):
		for x in background.get_width():
			band_pixels += 1
			var remains_background := (
				_color_delta(candidate.get_pixel(x, y), background.get_pixel(x, y)) <= 0.05
				and _color_delta(approved.get_pixel(x, y), background.get_pixel(x, y)) <= 0.05
			)
			if remains_background:
				stable_band_pixels += 1
	var stable_band_fraction := float(stable_band_pixels) / maxf(1.0, float(band_pixels))
	print("ROSTER_STATIC_BACKGROUND_BAND rows=%d..%d fraction=%.3f" % [
		static_band_start, static_band_end, stable_band_fraction,
	])
	_check(stable_band_fraction >= 0.90,
		"candidate and approved captures retain the same static background band above the crowns")


func _count_different_pixels(first: Image, second: Image, tolerance: float) -> int:
	if first == null or second == null or first.get_size() != second.get_size():
		return 0
	var changed := 0
	for y in first.get_height():
		for x in first.get_width():
			if _color_delta(first.get_pixel(x, y), second.get_pixel(x, y)) > tolerance:
				changed += 1
	return changed


func _color_delta(a: Color, b: Color) -> float:
	return maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), maxf(absf(a.b - b.b), absf(a.a - b.a)))


func _instantiate_candidate(tree_scene: PackedScene, species: String) -> ProceduralTree3D:
	var tree := tree_scene.instantiate() as ProceduralTree3D
	tree.baked_mesh = _candidates[species]
	return tree


func _set_fixed_wind(tree: ProceduralTree3D) -> void:
	var material := _foliage_material(tree)
	if material != null:
		material.set_shader_parameter("use_ambient_wind_phase", true)


func _set_fixed_reference_materials(tree_root: Node3D, amplitude: float) -> void:
	for mesh_node: MeshInstance3D in tree_root.find_children("*", "MeshInstance3D", true, false):
		if mesh_node.mesh == null:
			continue
		for surface in mesh_node.mesh.get_surface_count():
			var material := mesh_node.get_active_material(surface) as ShaderMaterial
			if material == null:
				continue
			var local_material := material.duplicate(false) as ShaderMaterial
			local_material.set_shader_parameter("use_ambient_wind_phase", true)
			local_material.set_shader_parameter("wind_amplitude", amplitude)
			mesh_node.set_surface_override_material(surface, local_material)


func _foliage_material(tree: ProceduralTree3D) -> ShaderMaterial:
	var mesh_instance := tree.get_node_or_null("TreeMesh") as MeshInstance3D
	return mesh_instance.get_surface_override_material(1) as ShaderMaterial if mesh_instance != null else null


func _candidates_to_base_season(trees: Array[ProceduralTree3D]) -> void:
	for tree: ProceduralTree3D in trees:
		tree.set_season(&"summer")
		tree.set_wind_preview(0.0)


func _reference_bounds(species: String) -> AABB:
	var reference := _references.get(species) as PackedScene
	if reference == null:
		return AABB()
	var instance := reference.instantiate() as Node3D
	var bounds := _node_bounds(instance, Transform3D.IDENTITY)
	instance.free()
	return bounds


func _node_bounds(node: Node3D, parent_transform: Transform3D) -> AABB:
	var transform := parent_transform * node.transform
	var mesh_node := node as MeshInstance3D
	var bounds := transform * mesh_node.get_aabb() if mesh_node != null and mesh_node.mesh != null else AABB()
	for child: Node in node.get_children():
		if child is Node3D:
			var child_bounds := _node_bounds(child, transform)
			if child_bounds.has_volume():
				bounds = bounds.merge(child_bounds) if bounds.has_volume() else child_bounds
	return bounds


func _create_gallery_labels(header: String, names: Array) -> CanvasLayer:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	var title := Label.new()
	title.text = header
	title.position = Vector2(16.0, 12.0)
	title.size = Vector2(viewport_size.x - 32.0, 36.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.21, 0.12, 0.10))
	title.add_theme_color_override("font_outline_color", Color(0.98, 0.91, 0.77))
	title.add_theme_constant_override("outline_size", 3)
	layer.add_child(title)
	var column_width := viewport_size.x / float(names.size())
	for index in names.size():
		var label := Label.new()
		label.text = "%02d  %s" % [index + 1, _display_name(names[index])]
		label.position = Vector2(column_width * index, viewport_size.y - 42.0)
		label.size = Vector2(column_width, 30.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 16)
		label.add_theme_color_override("font_color", Color(0.21, 0.12, 0.10))
		label.add_theme_color_override("font_outline_color", Color(0.98, 0.91, 0.77))
		label.add_theme_constant_override("outline_size", 3)
		layer.add_child(label)
	return layer


func _create_pair_labels(header: String) -> CanvasLayer:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var viewport_size: Vector2 = root.get_viewport().get_visible_rect().size
	var title := Label.new()
	title.text = header
	title.position = Vector2(16.0, 12.0)
	title.size = Vector2(viewport_size.x - 32.0, 36.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(0.21, 0.12, 0.10))
	title.add_theme_color_override("font_outline_color", Color(0.98, 0.91, 0.77))
	title.add_theme_constant_override("outline_size", 3)
	layer.add_child(title)
	for side in 2:
		var label := Label.new()
		label.text = "PROCEDURAL" if side == 0 else "APPROVED"
		label.position = Vector2(viewport_size.x * 0.5 * side, viewport_size.y - 42.0)
		label.size = Vector2(viewport_size.x * 0.5, 30.0)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 17)
		label.add_theme_color_override("font_color", Color(0.21, 0.12, 0.10))
		label.add_theme_color_override("font_outline_color", Color(0.98, 0.91, 0.77))
		label.add_theme_constant_override("outline_size", 3)
		layer.add_child(label)
	return layer


func _aim_camera(camera: Camera3D, position: Vector3, target: Vector3) -> void:
	camera.global_position = position
	camera.look_at(target, Vector3.UP)
	camera.reset_physics_interpolation()


func _prepare_rooftop(rooftop: Node3D) -> void:
	var runner := rooftop.get_node_or_null("ChibiRunner") as ParkourController
	if runner != null:
		runner.visual_pivot.hide()
	for canvas_layer: CanvasLayer in rooftop.find_children("*", "CanvasLayer", true, false):
		canvas_layer.hide()
	for player: AnimationPlayer in rooftop.find_children("*", "AnimationPlayer", true, false):
		player.pause()


func _open_rooftop() -> Node3D:
	if change_scene_to_file(TITLE_SCENE_PATH) != OK:
		return null
	await scene_changed
	var controls := current_scene.get_node_or_null("ArtworkCanvas/TitleControls")
	if controls == null:
		return null
	controls.emit_signal("play_requested")
	await create_timer(0.8).timeout
	var atlas := current_scene.get_node_or_null("AtlasPreview")
	if atlas == null:
		return null
	atlas.call("_on_pin_activated", &"rooftop_gym")
	var launch := atlas.get_node_or_null("DesignCanvas/Postcard/LaunchButton") as BaseButton
	if launch == null or launch.disabled:
		return null
	launch.pressed.emit()
	var deadline := Time.get_ticks_msec() + 10_000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if (current_scene != null and current_scene.scene_file_path == ROOFTOP_SCENE_PATH
				and root.get_node_or_null("AtlasCloudTransition") == null):
			return current_scene as Node3D
	return null


func _candidate_path(directory: String, species: String) -> String:
	return directory.path_join(species + "_11_mature.res")


func _settle_render() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw


func _capture_image(filename: String) -> Image:
	await _settle_render()
	var image := root.get_texture().get_image()
	if _capture_dir.is_empty():
		return image
	var path := _capture_dir.path_join(filename)
	_check(image.save_png(path) == OK, "captured " + path)
	return image


func _display_name(species: String) -> String:
	return species.replace("_", " ").capitalize()


func _check(condition: bool, description: String) -> bool:
	_checks += 1
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		printerr("FAIL: ", description)
	return condition


func _finish() -> void:
	quit(0 if _failures == 0 else 1)
