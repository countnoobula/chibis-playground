extends SceneTree

const BAKE_SERVICE := preload("res://addons/chibi_tree_authoring/procedural_tree_bake_service.gd")
const TREE_SCENE_PATH := "res://features/trees/procedural/procedural_tree.tscn"
const TREE_SCRIPT_PATH := "res://features/trees/procedural/procedural_tree.gd"
const DEFAULT_BAKES := "res://features/trees/procedural/baked/"
const BIRCH_YOUNG_PREVIEW_PATH := "res://features/trees/procedural/baked/forked_birch_11_young.res"
const DEFAULT_SPECIES := "forked_birch"
const DEFAULT_SEED := 11
const UNSEEN_SEED := 31415927

var _checks := 0
var _failures := 0
var _scratch_dir := ""


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_scratch_dir = "user://codex_tree_authoring_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	var scratch_absolute := ProjectSettings.globalize_path(_scratch_dir)
	var mkdir_error := DirAccess.make_dir_recursive_absolute(scratch_absolute)
	_check(mkdir_error == OK, "a disposable authoring output directory is available")
	if mkdir_error != OK:
		_finish()
		return

	var canonical_path := DEFAULT_BAKES + "%s_%d_mature.res" % [DEFAULT_SPECIES, DEFAULT_SEED]
	var canonical_bytes_before := FileAccess.get_file_as_bytes(canonical_path)
	var service = BAKE_SERVICE.new()
	var default_result: Dictionary = await service.bake_or_reuse(DEFAULT_SPECIES, DEFAULT_SEED, "mature")
	var default_mesh := default_result.get("mesh") as ArrayMesh
	_check(bool(default_result.get("ok", false)) and bool(default_result.get("reused", false))
		and String(default_result.get("path", "")) == canonical_path,
		"the default native bake resolves to and reuses its canonical baked resource")
	_check(default_mesh != null and default_mesh.get_surface_count() == 2
		and int(default_mesh.get_meta("seed", -1)) == DEFAULT_SEED
		and String(default_mesh.get_meta("stage", "")) == "mature",
		"the canonical bake reloads as a two-surface native mesh with matching metadata")
	var inspected: Dictionary = service.inspect_mesh(default_mesh) if default_mesh != null else {}
	_check(default_mesh != null and bool(inspected.get("ok", inspected.get("valid", false))),
		"the authoring inspector accepts the canonical native bake")

	var tree_scene := load(TREE_SCENE_PATH) as PackedScene
	var tree := tree_scene.instantiate() as ProceduralTree3D if tree_scene != null else null
	if not _check(tree != null, "the shared player tree scene instantiates for authoring checks"):
		_finish()
		return
	root.add_child(tree)
	await process_frame
	var tree_mesh := tree.get_node_or_null("TreeMesh") as MeshInstance3D
	var original_baked_mesh := tree.baked_mesh
	var original_visible_mesh := tree_mesh.mesh if tree_mesh != null else null
	var invalid_result: Dictionary = service.validate_request(
		DEFAULT_SPECIES, "not-a-seed", "mature", _scratch_dir)
	_check(not bool(invalid_result.get("ok", false)) and not FileAccess.file_exists(
		String(invalid_result.get("path", ""))),
		"invalid seed text is rejected without creating an output resource")
	_check(tree.baked_mesh == original_baked_mesh and tree_mesh != null
		and tree_mesh.mesh == original_visible_mesh,
		"a failed authoring request leaves the instantiated player tree unchanged")

	var unseen_result: Dictionary = await service.bake_or_reuse(
		DEFAULT_SPECIES, UNSEEN_SEED, "mature", _scratch_dir)
	var unseen_path := String(unseen_result.get("path", ""))
	var unseen_mesh := unseen_result.get("mesh") as ArrayMesh
	_check(bool(unseen_result.get("ok", false)) and unseen_mesh != null
		and unseen_mesh.get_surface_count() == 2
		and int(unseen_mesh.get_meta("seed", -1)) == UNSEEN_SEED,
		"the editor bake service generates a native mesh for an unseen seed into scratch output")
	_check(unseen_mesh != null and default_mesh != null
		and hash(unseen_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		!= hash(default_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]),
		"the unseen seed produces wood geometry distinct from the canonical seed")
	var repeat_dir := _scratch_dir.path_join("repeat")
	var repeat_mkdir := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(repeat_dir))
	_check(repeat_mkdir == OK, "an independent disposable directory is available for repeat generation")
	var repeat_result: Dictionary = await service.bake_or_reuse(
		DEFAULT_SPECIES, UNSEEN_SEED, "mature", repeat_dir) if repeat_mkdir == OK else {}
	var repeat_mesh := repeat_result.get("mesh") as ArrayMesh
	_check(bool(repeat_result.get("ok", false)) and not bool(repeat_result.get("reused", true))
		and repeat_mesh != null and unseen_mesh != null
		and _same_surface_arrays(unseen_mesh, repeat_mesh),
		"independent runs of the same tuple reproduce identical wood and foliage arrays")
	var reused_result: Dictionary = await service.bake_or_reuse(
		DEFAULT_SPECIES, UNSEEN_SEED, "mature", _scratch_dir)
	var reused_mesh := reused_result.get("mesh") as ArrayMesh
	_check(bool(reused_result.get("ok", false)) and bool(reused_result.get("reused", false))
		and reused_mesh != null and unseen_mesh != null
		and hash(reused_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
		== hash(unseen_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]),
		"repeating the unseen request reuses the deterministic native bake")

	if unseen_mesh != null and tree_mesh != null:
		_verify_apply_undo_redo(service, tree, tree_mesh, original_baked_mesh, unseen_mesh)
		await process_frame
		var saved_scene_ok := await _verify_saved_scene(tree, unseen_mesh, unseen_path)
		_check(saved_scene_ok,
			"a disposable saved scene reopens with its external baked mesh reference")
	else:
		_check(false, "undo, redo and save/reopen checks have a valid unseen mesh")

	var canonical_bytes_after := FileAccess.get_file_as_bytes(canonical_path)
	_check(not canonical_bytes_before.is_empty() and canonical_bytes_before == canonical_bytes_after,
		"authoring checks leave the canonical production bake byte-for-byte unchanged")
	_check(_player_tree_has_no_authoring_dependency(),
		"the player tree scene and runtime script do not reference editor authoring tools")
	if is_instance_valid(tree):
		tree.free()
	await process_frame
	service = null
	_finish()


func _verify_apply_undo_redo(
	service: Object,
	tree: ProceduralTree3D,
	tree_mesh: MeshInstance3D,
	original_mesh: ArrayMesh,
	unseen_mesh: ArrayMesh
	) -> void:
	tree.baked_mesh = original_mesh
	tree.birch_age_preview = "Young"
	var young_mesh := load(BIRCH_YOUNG_PREVIEW_PATH) as ArrayMesh
	_check(young_mesh != null and tree.baked_mesh == original_mesh
		and tree.birch_age_preview == "Young" and tree_mesh.mesh == young_mesh,
		"the legacy age preview starts with a separate mesh override over the saved bake")
	var undo_redo := UndoRedo.new()
	var apply_result: Dictionary = service.call("apply_mesh", tree, unseen_mesh, undo_redo)
	var applied := (
		bool(apply_result.get("ok", false)) and tree.baked_mesh == unseen_mesh
		and tree.birch_age_preview == "Use Baked Mesh" and tree_mesh.mesh == unseen_mesh
		and tree_mesh.get_surface_override_material(1) != null
	)
	_check(applied, "the Inspector apply helper assigns the selected bake and resets the legacy preview")
	var undone := undo_redo.undo()
	var undo_ok := (
		undone and tree.baked_mesh == original_mesh and tree.birch_age_preview == "Young"
		and tree_mesh.mesh == young_mesh and tree_mesh.get_surface_override_material(1) != null
	)
	_check(undo_ok, "undo restores the previous baked mesh and legacy age preview override")
	var redone := undo_redo.redo()
	var redo_ok := (
		redone and tree.baked_mesh == unseen_mesh
		and tree.birch_age_preview == "Use Baked Mesh" and tree_mesh.mesh == unseen_mesh
		and tree_mesh.get_surface_override_material(1) != null
	)
	_check(redo_ok, "redo reapplies the bake, clears the legacy preview, and retains the foliage override")
	undo_redo.clear_history()
	undo_redo.free()


func _verify_saved_scene(tree: ProceduralTree3D, unseen_mesh: ArrayMesh, unseen_path: String) -> bool:
	if unseen_path.is_empty() or not FileAccess.file_exists(unseen_path):
		return false
	var disposable_root := Node3D.new()
	disposable_root.name = "DisposableTreeAuthoringScene"
	root.add_child(disposable_root)
	var instance := tree.duplicate() as ProceduralTree3D
	if instance == null:
		disposable_root.free()
		return false
	instance.name = "ProceduralTree"
	disposable_root.add_child(instance)
	instance.owner = disposable_root
	instance.baked_mesh = unseen_mesh
	var packed := PackedScene.new()
	var pack_error := packed.pack(disposable_root)
	var scene_path := _scratch_dir.path_join("procedural_tree_reference.tscn")
	var save_error := ResourceSaver.save(packed, scene_path) if pack_error == OK else ERR_INVALID_DATA
	var saved := ResourceLoader.load(scene_path, "PackedScene", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene \
		if save_error == OK else null
	var reopened_root := saved.instantiate() as Node3D if saved != null else null
	var result := false
	if reopened_root != null:
		root.add_child(reopened_root)
		await process_frame
		var reopened := reopened_root.get_node_or_null("ProceduralTree") as ProceduralTree3D
		result = (
			reopened != null and reopened.baked_mesh != null
			and reopened.baked_mesh.resource_path == unseen_path
			and int(reopened.baked_mesh.get_meta("seed", -1)) == UNSEEN_SEED
			and (reopened.get_node("TreeMesh") as MeshInstance3D).mesh == reopened.baked_mesh
		)
		if is_instance_valid(reopened_root):
			reopened_root.free()
	disposable_root.free()
	await process_frame
	return result


func _player_tree_has_no_authoring_dependency() -> bool:
	var scene_text := FileAccess.get_file_as_string(TREE_SCENE_PATH)
	var script_text := FileAccess.get_file_as_string(TREE_SCRIPT_PATH)
	return not scene_text.contains("chibi_tree_authoring") and not scene_text.contains("tools/trees") \
		and not script_text.contains("chibi_tree_authoring") and not script_text.contains("tools/trees")


func _same_surface_arrays(first: ArrayMesh, second: ArrayMesh) -> bool:
	if first.get_surface_count() != 2 or second.get_surface_count() != 2:
		return false
	for surface_index in 2:
		var first_arrays: Array = first.surface_get_arrays(surface_index)
		var second_arrays: Array = second.surface_get_arrays(surface_index)
		if first_arrays != second_arrays:
			return false
	return true


func _remove_tree(absolute_path: String) -> void:
	var directory := DirAccess.open(absolute_path)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry := directory.get_next()
	while not entry.is_empty():
		var child := absolute_path.path_join(entry)
		if directory.current_is_dir():
			_remove_tree(child)
		else:
			DirAccess.remove_absolute(child)
		entry = directory.get_next()
	directory.list_dir_end()
	DirAccess.remove_absolute(absolute_path)


func _finish() -> void:
	if not _scratch_dir.is_empty():
		var absolute_scratch := ProjectSettings.globalize_path(_scratch_dir)
		_remove_tree(absolute_scratch)
		_check(not DirAccess.dir_exists_absolute(absolute_scratch),
			"all disposable bake and scene files are removed after the check")
	print("PROCEDURAL_TREE_AUTHORING %s: %d checks, %d failures" % [
		"PASS" if _failures == 0 else "FAIL", _checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)
	return condition
