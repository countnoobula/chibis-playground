extends SceneTree

const LEVEL := "res://levels/first_steps/first_steps_valley.tscn"
const CLEARING := Vector2i.ZERO
const FOLIAGE_SHADER := preload("res://assets/environment/woodland/foliage.gdshader")

var _checks := 0
var _failures := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.physics_ticks_per_second = 60
	ProjectSettings.set_setting("chibi/lan/port", 25000 + OS.get_process_id() % 20000)
	ProjectSettings.set_setting("chibi/colony/save_path_override", "")
	var scene_error := change_scene_to_file(LEVEL)
	_check(scene_error == OK, "First Steps Valley scene loads")
	if scene_error != OK:
		await _finish()
		return
	await scene_changed
	await _ticks(12)
	var valley := current_scene as Node3D
	var breeze := valley.get_node_or_null("AmbientBreeze") as FirstStepsAmbientBreeze if valley != null else null
	var controller := valley as FirstStepsValleyController
	_check(valley != null and breeze != null and controller != null,
		"The Valley exposes its ambient breeze and production chunk streamer")
	if breeze == null or controller == null:
		await _finish()
		return

	var resident_trees := _find_trees(valley.get_node("Dressing"))
	_check(not resident_trees.is_empty(), "The resident Valley dressing contains native procedural trees")
	var resident_wind := _check_opt_in_tree(resident_trees[0], "Resident tree") if not resident_trees.is_empty() else null

	var clearing: Node3D = await _wait_for_chunk(controller, CLEARING, 180)
	_check(clearing != null, "Runner interest streams the clearing into the live Valley")
	if clearing == null:
		await _finish()
		return
	var streamed_trees := _find_trees(clearing)
	_check(not streamed_trees.is_empty(), "The streamed clearing contains native procedural trees")
	var streamed_wind := _check_opt_in_tree(streamed_trees[0], "Streamed clearing tree") \
		if not streamed_trees.is_empty() else null
	if streamed_wind == null:
		await _finish()
		return

	var streamed_tree := streamed_trees[0]
	var source := streamed_tree.baked_mesh.surface_get_material(1) as ShaderMaterial
	var base_amplitude := float(source.get_shader_parameter("wind_amplitude"))
	streamed_tree.wind_preview_strength = 0.43
	await process_frame
	var preview_amplitude := base_amplitude * streamed_tree.wind_preview_strength
	_check(is_equal_approx(float(streamed_wind.get_shader_parameter("wind_amplitude")), preview_amplitude),
		"Streamed tree keeps bake amplitude scaled by Wind Preview Strength")

	var resident_amplitude := float(resident_wind.get_shader_parameter("wind_amplitude")) if resident_wind != null else 0.0
	breeze.set_breeze_enabled(false)
	await process_frame
	_check(is_zero_approx(breeze.get_effective_strength()),
		"AmbientBreeze reports zero effective strength when switched off")
	_check(is_equal_approx(float(streamed_wind.get_shader_parameter("wind_amplitude")), preview_amplitude),
		"A streamed opt-in tree retains its base amplitude while the global breeze is off")
	if resident_wind != null:
		_check(is_equal_approx(float(resident_wind.get_shader_parameter("wind_amplitude")), resident_amplitude),
			"A resident opt-in tree retains its base amplitude while the global breeze is off")
	breeze.set_breeze_enabled(true)
	await process_frame
	_check(breeze.get_effective_strength() > 0.0,
		"AmbientBreeze restores effective strength when switched back on")
	_check(is_equal_approx(float(streamed_wind.get_shader_parameter("wind_amplitude")), preview_amplitude),
		"A streamed opt-in tree retains preview amplitude after the global breeze returns")

	var base_scene := load("res://features/trees/procedural/procedural_tree.tscn") as PackedScene
	var fallback := base_scene.instantiate() as ProceduralTree3D if base_scene != null else null
	_check(fallback != null and not fallback.use_first_steps_breeze,
		"Standalone procedural trees keep the opt-in disabled by default")
	if fallback != null:
		fallback.wind_preview_strength = 0.5
		root.add_child(fallback)
		await process_frame
		var fallback_material := _tree_foliage(fallback)
		var fallback_source := fallback.baked_mesh.surface_get_material(1) as ShaderMaterial
		var fallback_amplitude := float(fallback_source.get_shader_parameter("wind_amplitude")) * 0.5
		_check(fallback_material != null
			and fallback_material.get_shader_parameter("use_first_steps_breeze") == false
			and is_equal_approx(float(fallback_material.get_shader_parameter("wind_amplitude")), fallback_amplitude),
			"The default tree keeps its ordinary material and Wind Preview Strength")
		var fallback_wind := float(fallback_material.get_shader_parameter("wind_amplitude")) if fallback_material != null else 0.0
		breeze.set_breeze_enabled(false)
		await process_frame
		_check(fallback_material != null
			and is_equal_approx(float(fallback_material.get_shader_parameter("wind_amplitude")), fallback_wind),
			"The false opt-in fallback ignores Valley's shared breeze strength")
		breeze.set_breeze_enabled(true)
		fallback.queue_free()
		await process_frame

	await _finish()


func _check_opt_in_tree(tree: ProceduralTree3D, label: String) -> ShaderMaterial:
	_check(tree != null and tree.use_first_steps_breeze, "%s opts into First Steps breeze" % label)
	if tree == null:
		return null
	var foliage := _tree_foliage(tree)
	_check(foliage != null and foliage.shader == FOLIAGE_SHADER
		and foliage.get_shader_parameter("use_first_steps_breeze") == true,
		"%s uses a per-instance copy of the shared wind foliage shader" % label)
	if foliage == null:
		return null
	_check(foliage.get_shader_parameter("use_ambient_wind_phase") == true
		and foliage.get_shader_parameter("use_vertex_wind_weight") == true,
		"%s keeps the shared phase and weighted vertex anchoring" % label)
	var source := tree.baked_mesh.surface_get_material(1) as ShaderMaterial
	_check(source != null and is_equal_approx(
		float(foliage.get_shader_parameter("wind_amplitude")),
		float(source.get_shader_parameter("wind_amplitude")) * tree.wind_preview_strength),
		"%s preserves baked wind amplitude × preview strength" % label)
	return foliage


func _tree_foliage(tree: ProceduralTree3D) -> ShaderMaterial:
	var mesh := tree.get_node_or_null("TreeMesh") as MeshInstance3D
	return mesh.get_active_material(1) as ShaderMaterial if mesh != null and mesh.mesh != null \
		and mesh.mesh.get_surface_count() > 1 else null


func _find_trees(parent: Node) -> Array[ProceduralTree3D]:
	var result: Array[ProceduralTree3D] = []
	for candidate: Node in parent.find_children("*", "ProceduralTree3D", true, false):
		if candidate is ProceduralTree3D:
			result.append(candidate as ProceduralTree3D)
	return result


func _wait_for_chunk(controller: FirstStepsValleyController, cell: Vector2i,
		max_frames: int) -> Node3D:
	for _frame in max_frames:
		var chunk := controller.get_streamed_chunk(cell)
		if chunk != null:
			return chunk
		await process_frame
	return controller.get_streamed_chunk(cell)


func _ticks(count: int) -> void:
	for _frame in count:
		await physics_frame
		await process_frame


func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS: ", description)
	else:
		_failures += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	if current_scene != null:
		unload_current_scene()
	await process_frame
	print("First Steps procedural tree breeze: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
