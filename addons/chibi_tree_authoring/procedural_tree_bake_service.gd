@tool
extends RefCounted
## Editor-only API for validating, creating, and reusing native tree mesh bakes.
## Runtime scenes never load this script; the Inspector plugin owns its lifetime.

const DEFAULT_OUTPUT_DIRECTORY := "res://features/trees/procedural/baked"
const PRESET_DIRECTORY := "res://tools/trees/presets"
const BAKER_SCRIPT := "res://tools/trees/bake_trees.gd"
const MAX_BAKE_TIME_SECONDS := 120.0
const MAX_PROCESS_OUTPUT_CHARS := 5000

const SPECIES_IDS: Array[String] = [
	"forked_birch",
	"hollow_oak",
	"woodland_fir",
	"berry_rowan",
	"broad_elder",
	"leaning_creek_tree",
	"tiered_hazel",
	"weeping_willow",
]
const STAGE_SCALES := {"sapling": 0.34, "young": 0.68, "mature": 1.0}

static var _active_output_paths: Dictionary = {}


func list_species() -> Array[String]:
	return SPECIES_IDS.duplicate()


func inspect_mesh(mesh: ArrayMesh) -> Dictionary:
	var metadata := _mesh_metadata(mesh)
	var preset := _load_preset(String(metadata.get("species_id", "")))
	var error := _validate_mesh(mesh, preset, String(metadata.get("stage", "")), int(metadata.get("seed", -1)))
	metadata["ok"] = error.is_empty()
	metadata["valid"] = error.is_empty()
	metadata["error"] = error
	return metadata


## Validates a request without creating directories, starting a process, or writing files.
## Custom output directories are limited to user:// so tests can use disposable resources.
func validate_request(
	species_id: String,
	seed_text: String,
	stage: String,
	output_directory: String = DEFAULT_OUTPUT_DIRECTORY
) -> Dictionary:
	var result := _empty_result()
	var species := species_id.strip_edges().to_lower()
	if not SPECIES_IDS.has(species):
		result["error"] = "Choose one of the eight supported tree species."
		return result
	var trimmed_seed := seed_text.strip_edges()
	var canonical_seed := _canonical_integer_text(trimmed_seed)
	if canonical_seed.is_empty() or not canonical_seed.is_valid_int():
		result["error"] = "Seed must be a whole integer."
		return result
	var seed_value := int(canonical_seed)
	if str(seed_value) != canonical_seed:
		result["error"] = "Seed is outside the signed 64-bit integer range."
		return result
	if not STAGE_SCALES.has(stage):
		result["error"] = "Stage must be Sapling, Young, or Mature."
		return result
	var output_root := output_directory.simplify_path()
	if output_root != DEFAULT_OUTPUT_DIRECTORY and not output_root.begins_with("user://"):
		result["error"] = "Tree bakes can only be written to the approved baked directory or a disposable user:// test directory."
		return result
	if output_root.begins_with("user://") and output_root.contains(".."):
		result["error"] = "Test output directory cannot leave user://."
		return result
	var preset_path := "%s/%s.json" % [PRESET_DIRECTORY, species]
	var preset := _read_preset(preset_path)
	if preset.is_empty():
		result["error"] = "Preset is missing or invalid: %s" % species
		return result
	var expected_id := String(preset.get("id", ""))
	if expected_id != species:
		result["error"] = "Preset id does not match the selected species."
		return result
	var output_path := output_root.path_join("%s_%d_%s.res" % [species, seed_value, stage])
	result["ok"] = true
	result["species_id"] = species
	result["seed"] = seed_value
	result["stage"] = stage
	result["preset_path"] = preset_path
	result["output_directory"] = output_root
	result["path"] = output_path
	result["preset_version"] = int(preset.get("preset_version", 1))
	if FileAccess.file_exists(output_path):
		var existing_mesh := ResourceLoader.load(output_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		var mesh_error := _validate_mesh(existing_mesh, preset, stage, seed_value)
		if mesh_error.is_empty():
			result["exists"] = true
			result["reused"] = true
			result["mesh"] = existing_mesh
		else:
			result["ok"] = false
			result["error"] = "An output already exists and will not be overwritten: %s" % mesh_error
	return result


## Returns a validated existing bake or invokes the project's Godot baker without a shell.
## Await this method from editor UI or tests. The selected scene is never mutated here.
func bake_or_reuse(
	species_id: String,
	seed: int,
	stage: String,
	output_directory: String = DEFAULT_OUTPUT_DIRECTORY
) -> Dictionary:
	var result := validate_request(species_id, str(seed), stage, output_directory)
	if not bool(result.get("ok", false)):
		return result
	if bool(result.get("reused", false)):
		return result
	var output_path := String(result.get("path", ""))
	if _active_output_paths.has(output_path):
		result["ok"] = false
		result["error"] = "A bake for this species, seed, and stage is already running."
		return result
	_active_output_paths[output_path] = true
	var final_result: Dictionary = await _bake_new_resource(result)
	_active_output_paths.erase(output_path)
	return final_result


## Applies a validated mesh through the supplied UndoRedo or EditorUndoRedoManager.
## Tests can pass UndoRedo.new(); the Inspector passes its editor history manager.
func apply_mesh(tree: ProceduralTree3D, mesh: ArrayMesh, undo_redo: Object) -> Dictionary:
	var result := {"ok": false, "error": ""}
	if tree == null or not is_instance_valid(tree):
		result["error"] = "The selected tree is no longer available."
		return result
	if undo_redo == null or not undo_redo.has_method("create_action"):
		result["error"] = "Editor undo history is unavailable."
		return result
	var mesh_status := inspect_mesh(mesh)
	if not bool(mesh_status.get("ok", false)):
		result["error"] = "Cannot apply an invalid tree mesh: %s" % String(mesh_status.get("error", "unknown mesh error"))
		return result
	var previous_mesh: ArrayMesh = tree.baked_mesh
	var previous_preview := tree.birch_age_preview
	if undo_redo is EditorUndoRedoManager:
		undo_redo.create_action(
			"Apply Procedural Tree Bake",
			UndoRedo.MERGE_DISABLE,
			EditorInterface.get_edited_scene_root()
		)
	else:
		undo_redo.create_action("Apply Procedural Tree Bake", UndoRedo.MERGE_DISABLE)
	undo_redo.add_do_property(tree, &"baked_mesh", mesh)
	undo_redo.add_do_property(tree, &"birch_age_preview", "Use Baked Mesh")
	undo_redo.add_undo_property(tree, &"baked_mesh", previous_mesh)
	undo_redo.add_undo_property(tree, &"birch_age_preview", previous_preview)
	undo_redo.commit_action()
	result["ok"] = true
	result["tree"] = tree
	result["mesh"] = mesh
	result["previous_mesh"] = previous_mesh
	result["previous_birch_age_preview"] = previous_preview
	return result


func _bake_new_resource(request: Dictionary) -> Dictionary:
	var result := request.duplicate()
	var output_directory := String(request.get("output_directory", ""))
	var output_path := String(request.get("path", ""))
	var temp_path := _temporary_output_path(output_path)
	# Recheck after reserving the path so two Inspector panels cannot overwrite a bake.
	if FileAccess.file_exists(output_path):
		var existing_mesh := ResourceLoader.load(output_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		var existing_error := _validate_mesh(
			existing_mesh,
			_read_preset(String(request.get("preset_path", ""))),
			String(request.get("stage", "")),
			int(request.get("seed", -1))
		)
		if existing_error.is_empty():
			result["mesh"] = existing_mesh
			result["reused"] = true
			return result
		result["ok"] = false
		result["error"] = "An output appeared during validation and will not be overwritten."
		return result
	var absolute_directory := ProjectSettings.globalize_path(output_directory)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(absolute_directory)
	if mkdir_error != OK:
		result["ok"] = false
		result["error"] = "Cannot create the bake output directory: %s" % error_string(mkdir_error)
		return result
	var executable := OS.get_executable_path()
	if executable.is_empty() or not FileAccess.file_exists(executable):
		result["ok"] = false
		result["error"] = "Cannot find the running Godot executable for headless baking."
		return result
	var project_root := ProjectSettings.globalize_path("res://")
	var args := PackedStringArray([
		"--headless",
		"--path", project_root,
		"--script", BAKER_SCRIPT,
		"--",
		"--preset", String(request.get("preset_path", "")),
		"--stage", String(request.get("stage", "")),
		"--seed", str(int(request.get("seed", 0))),
		"--output", temp_path,
	])
	var process := OS.execute_with_pipe(executable, args, false)
	if process.is_empty():
		result["ok"] = false
		result["error"] = "Godot could not start the headless tree baker."
		return result
	var pid := int(process.get("pid", -1))
	var stdio := process.get("stdio") as FileAccess
	var stderr := process.get("stderr") as FileAccess
	var captured_stdout := ""
	var captured_stderr := ""
	var started_at := Time.get_ticks_msec()
	var timed_out := false
	while pid > 0 and OS.is_process_running(pid):
		captured_stdout = _keep_tail(captured_stdout + _read_available(stdio))
		captured_stderr = _keep_tail(captured_stderr + _read_available(stderr))
		if float(Time.get_ticks_msec() - started_at) / 1000.0 > MAX_BAKE_TIME_SECONDS:
			timed_out = true
			OS.kill(pid)
			break
		await Engine.get_main_loop().create_timer(0.1).timeout
	captured_stdout = _keep_tail(captured_stdout + _read_available(stdio))
	captured_stderr = _keep_tail(captured_stderr + _read_available(stderr))
	if timed_out:
		var cleanup_deadline := Time.get_ticks_msec() + 3000
		while pid > 0 and OS.is_process_running(pid) and Time.get_ticks_msec() < cleanup_deadline:
			await Engine.get_main_loop().create_timer(0.1).timeout
		captured_stdout = _keep_tail(captured_stdout + _read_available(stdio))
		captured_stderr = _keep_tail(captured_stderr + _read_available(stderr))
	if stdio != null:
		stdio.close()
	if stderr != null:
		stderr.close()
	if timed_out:
		_remove_own_temp(temp_path)
		result["ok"] = false
		result["error"] = "Tree bake timed out after %d seconds.%s" % [int(MAX_BAKE_TIME_SECONDS), _format_process_error(captured_stderr)]
		return result
	if not captured_stdout.contains("BAKED ") or _has_fatal_process_output(captured_stdout, captured_stderr):
		_remove_own_temp(temp_path)
		result["ok"] = false
		result["error"] = "Godot tree baker exited without a successful bake marker.%s" % _format_process_error(captured_stderr + captured_stdout)
		return result
	var baked_mesh := ResourceLoader.load(temp_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	var mesh_error := _validate_mesh(
		baked_mesh,
		_read_preset(String(request.get("preset_path", ""))),
		String(request.get("stage", "")),
		int(request.get("seed", -1))
	)
	if not mesh_error.is_empty():
		_remove_own_temp(temp_path)
		result["ok"] = false
		result["error"] = "Tree baker failed to produce a valid native mesh: %s%s" % [mesh_error, _format_process_error(captured_stderr)]
		return result
	return _publish_validated_temp(request, temp_path)


func _publish_validated_temp(request: Dictionary, temp_path: String) -> Dictionary:
	var result := request.duplicate()
	var output_path := String(request.get("path", ""))
	var preset := _read_preset(String(request.get("preset_path", "")))
	var lock_path := output_path + ".lock"
	var lock_absolute := ProjectSettings.globalize_path(lock_path)
	var lock_error := DirAccess.make_dir_absolute(lock_absolute)
	if lock_error != OK:
		_remove_own_temp(temp_path)
		result["ok"] = false
		result["error"] = "Another editor is publishing this bake, or its lock is stale. No existing bake was changed."
		return result
	if FileAccess.file_exists(output_path):
		var existing_mesh := ResourceLoader.load(output_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
		var existing_error := _validate_mesh(
			existing_mesh,
			preset,
			String(request.get("stage", "")),
			int(request.get("seed", -1))
		)
		_remove_own_temp(temp_path)
		if existing_error.is_empty():
			result["mesh"] = existing_mesh
			result["reused"] = true
		else:
			result["ok"] = false
			result["error"] = "A different output already exists and will not be overwritten."
		DirAccess.remove_absolute(lock_absolute)
		return result
	var temp_absolute := ProjectSettings.globalize_path(temp_path)
	var output_absolute := ProjectSettings.globalize_path(output_path)
	var publish_error := DirAccess.rename_absolute(temp_absolute, output_absolute)
	if publish_error != OK:
		_remove_own_temp(temp_path)
		DirAccess.remove_absolute(lock_absolute)
		result["ok"] = false
		result["error"] = "Cannot publish the validated bake: %s" % error_string(publish_error)
		return result
	var published_mesh := ResourceLoader.load(output_path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	var published_error := _validate_mesh(
		published_mesh,
		preset,
		String(request.get("stage", "")),
		int(request.get("seed", -1))
	)
	if not published_error.is_empty():
		# The path lock is held and this function created the published file. Move it
		# back to our unique temporary path before cleanup, never deleting a peer file.
		var rollback_error := DirAccess.rename_absolute(output_absolute, temp_absolute)
		if rollback_error == OK:
			_remove_own_temp(temp_path)
		DirAccess.remove_absolute(lock_absolute)
		result["ok"] = false
		result["error"] = "Published bake failed its reload check: %s" % published_error
		return result
	DirAccess.remove_absolute(lock_absolute)
	result["mesh"] = published_mesh
	result["reused"] = false
	return result


func _empty_result() -> Dictionary:
	return {
		"ok": false,
		"error": "",
		"species_id": "",
		"seed": 0,
		"stage": "",
		"path": "",
		"reused": false,
		"exists": false,
		"mesh": null,
	}


func _mesh_metadata(mesh: ArrayMesh) -> Dictionary:
	if mesh == null:
		return {"species_id": "", "seed": -1, "stage": "", "preset_version": 0}
	return {
		"species_id": String(mesh.get_meta("species_id", "")),
		"seed": int(mesh.get_meta("seed", -1)),
		"stage": String(mesh.get_meta("stage", "")),
		"preset_version": int(mesh.get_meta("preset_version", 0)),
		"trunk_radius_m": float(mesh.get_meta("trunk_radius_m", -1.0)),
		"trunk_height_m": float(mesh.get_meta("trunk_height_m", -1.0)),
		"evergreen": bool(mesh.get_meta("evergreen", false)),
		"season_colors": mesh.get_meta("season_colors", {}),
	}


func _validate_mesh(mesh: ArrayMesh, preset: Dictionary, expected_stage: String, expected_seed: int) -> String:
	if mesh == null:
		return "mesh could not be loaded as an ArrayMesh"
	if preset.is_empty():
		return "matching species preset is unavailable"
	if mesh.get_surface_count() != 2:
		return "expected two native wood and foliage surfaces"
	if not mesh.surface_get_material(0) is StandardMaterial3D or not mesh.surface_get_material(1) is ShaderMaterial:
		return "wood or foliage material is missing"
	var species_id := String(preset.get("species", preset.get("id", "")))
	var dimensions: Dictionary = preset.get("dimensions_m", {})
	var scale := float(STAGE_SCALES.get(expected_stage, 0.0))
	if scale <= 0.0:
		return "unknown growth stage"
	if String(mesh.get_meta("species_id", "")) != species_id:
		return "species metadata does not match the selected preset"
	if String(mesh.get_meta("stage", "")) != expected_stage:
		return "growth stage metadata does not match the request"
	if int(mesh.get_meta("seed", -1)) != expected_seed:
		return "seed metadata does not match the request"
	if int(mesh.get_meta("preset_version", -1)) != int(preset.get("preset_version", 1)):
		return "preset version metadata does not match the current preset"
	var expected_radius := float(dimensions.get("trunk_radius", 0.16)) * scale
	var expected_height := float(dimensions.get("height", 5.0)) * scale
	if not is_equal_approx(float(mesh.get_meta("trunk_radius_m", -1.0)), expected_radius):
		return "trunk radius metadata is invalid"
	if not is_equal_approx(float(mesh.get_meta("trunk_height_m", -1.0)), expected_height):
		return "trunk height metadata is invalid"
	var expected_species := String(preset.get("species", preset.get("id", "")))
	var expected_evergreen := bool(preset.get("evergreen", expected_species == "woodland_fir"))
	if bool(mesh.get_meta("evergreen", false)) != expected_evergreen:
		return "evergreen metadata does not match the selected preset"
	var expected_palette: Dictionary = preset.get("foliage", {}).get("palette", {})
	var palette: Variant = mesh.get_meta("season_colors", {})
	if not palette is Dictionary or palette != expected_palette:
		return "season palette metadata does not match the selected preset"
	var bounds := mesh.get_aabb()
	if bounds.position.y < -expected_radius * 1.25 or bounds.end.y < expected_height * 0.8:
		return "tree bounds are not rooted near ground or are too short"
	for surface_index in 2:
		var arrays := mesh.surface_get_arrays(surface_index)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
		if vertices.is_empty() or normals.size() != vertices.size() or uvs.size() != vertices.size():
			return "surface %d is missing vertices, normals, or UVs" % surface_index
		if surface_index == 1:
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			if colors.size() != vertices.size():
				return "foliage surface is missing wind/tint vertex attributes"
			for color in colors:
				if color.a < 0.0 or color.a > 1.0:
					return "foliage surface has an invalid root wind weight"
	var species := String(preset.get("species", preset.get("id", "")))
	if int(preset.get("preset_version", 1)) >= 2:
		var wood_material := mesh.surface_get_material(0) as StandardMaterial3D
		if (wood_material.albedo_texture == null or wood_material.normal_texture == null
				or wood_material.roughness_texture == null or not wood_material.normal_enabled
				or not wood_material.uv1_triplanar or not wood_material.vertex_color_use_as_albedo):
			return "authored bark detail material is incomplete"
		if int(mesh.get_meta("wood_geometry_version", 0)) != 2:
			return "detailed wood geometry version is missing"
		var wood_triangles := _triangle_count(mesh, 0)
		if wood_triangles > 6000 or int(mesh.get_meta("wood_triangle_count", -1)) != wood_triangles:
			return "detailed wood triangle metadata is invalid"
		if not mesh.has_meta("wood_attachment_count"):
			return "detailed wood attachment metadata is missing"
		if species == "hollow_oak" and String(mesh.get_meta("cavity_facing_local", "")) != "positive_z":
			return "Hollow Oak cavity orientation metadata is invalid"
	if preset.get("foliage", {}).has("fruit_palette"):
		if mesh.get_meta("fruit_palette", []) != preset.get("foliage", {}).get("fruit_palette", []):
			return "fruit palette metadata does not match the selected preset"
	return ""


func _load_preset(species_id: String) -> Dictionary:
	if not SPECIES_IDS.has(species_id):
		return {}
	return _read_preset("%s/%s.json" % [PRESET_DIRECTORY, species_id])


func _read_preset(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var raw: Variant = JSON.parse_string(file.get_as_text())
	if raw is Dictionary:
		return raw
	return {}


func _read_available(pipe: FileAccess) -> String:
	if pipe == null:
		return ""
	var text := ""
	while true:
		var bytes := pipe.get_buffer(4096)
		if bytes.is_empty():
			break
		text += bytes.get_string_from_utf8()
	return text


func _keep_tail(text: String) -> String:
	if text.length() <= MAX_PROCESS_OUTPUT_CHARS:
		return text
	return text.substr(text.length() - MAX_PROCESS_OUTPUT_CHARS)


func _format_process_error(stderr_text: String) -> String:
	var concise := stderr_text.strip_edges()
	if concise.is_empty():
		return ""
	if concise.length() > 700:
		concise = concise.substr(concise.length() - 700)
	return " Godot: " + concise


func _temporary_output_path(output_path: String) -> String:
	var stem := output_path.trim_suffix(".res")
	var suffix := "%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var candidate := "%s._baking_%s.res" % [stem, suffix]
	var attempt := 0
	while FileAccess.file_exists(candidate):
		attempt += 1
		candidate = "%s._baking_%s_%d.res" % [stem, suffix, attempt]
	return candidate


func _remove_own_temp(path: String) -> void:
	if FileAccess.file_exists(path):
		var absolute_path := ProjectSettings.globalize_path(path)
		DirAccess.remove_absolute(absolute_path)


func _canonical_integer_text(text: String) -> String:
	if text.is_empty():
		return ""
	var negative := false
	var digits := text
	if digits.begins_with("+"):
		digits = digits.substr(1)
	elif digits.begins_with("-"):
		negative = true
		digits = digits.substr(1)
	if digits.is_empty():
		return ""
	for character in digits:
		if character < "0" or character > "9":
			return ""
	digits = digits.trim_prefix("0")
	while digits.length() > 1 and digits.begins_with("0"):
		digits = digits.substr(1)
	if digits.is_empty():
		return "0"
	if digits == "0":
		return "0"
	return ("-" if negative else "") + digits


func _has_fatal_process_output(stdout_text: String, stderr_text: String) -> bool:
	var combined := (stdout_text + "\n" + stderr_text).to_lower()
	return combined.contains("error:") or combined.contains("script error") or combined.contains("parse error")


func _triangle_count(mesh: ArrayMesh, surface_index: int) -> int:
	var arrays := mesh.surface_get_arrays(surface_index)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if not indices.is_empty():
		return indices.size() / 3
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	return vertices.size() / 3
