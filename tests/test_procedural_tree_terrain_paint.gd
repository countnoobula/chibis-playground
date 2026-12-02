extends SceneTree

const STARTER_SCENE := "res://levels/first_steps/terrain/woodland_terrain_starter.tscn"
const STARTER_DATA := "res://levels/first_steps/terrain/designer_starter_data"
const TREE_SCENE := "res://features/trees/procedural/procedural_tree.tscn"
const SCRATCH_ROOT := "user://codex_procedural_tree_terrain_paint"
const TEST_POINT := Vector3(8.0, 0.0, 8.0)

var _failures := 0
var _terrain: Node
var _mesh_id := -1
var _scratch_data := ""

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_assert(_copy_starter_data(), "all four starter regions copy into disposable user data")
	if _failures > 0:
		_finish()
		return
	_terrain = (load(STARTER_SCENE) as PackedScene).instantiate()
	_terrain.set("data_directory", _scratch_data)
	_terrain.set("free_editor_textures", false)
	_terrain.set("collision_mode", 3)
	var camera := Camera3D.new()
	camera.name = "TreePaintCamera"
	camera.position = Vector3(0.0, 30.0, 0.1)
	camera.current = true
	root.add_child(camera)
	var assets: Object = _terrain.get("assets").duplicate(true)
	_terrain.set("assets", assets)
	_mesh_id = int(assets.call("get_mesh_count"))
	var species := ClassDB.instantiate("Terrain3DMeshAsset") as Resource
	_assert(species != null, "native Terrain3DMeshAsset can be created")
	if species == null:
		_finish()
		return
	species.set("name", "CP10 Forked Birch")
	species.set("enabled", true)
	species.set("scene_file", load(TREE_SCENE))
	species.set("generated_type", 0)
	species.set("height_offset", 0.0)
	species.set("density", 1.0)
	assets.call("set_mesh_asset", _mesh_id, species)
	assets.call("update_mesh_list")
	root.add_child(_terrain)
	await _wait_frames(3)
	var data: Object = _terrain.get("data")
	var height := float(data.call("get_height", TEST_POINT))
	var brush_point := Vector3(TEST_POINT.x, height, TEST_POINT.z)
	var instancer: Object = _terrain.get("instancer")
	_assert(instancer != null, "Terrain3D provides its native Terrain3DInstancer")
	if instancer == null:
		_finish()
		return
	var paint_params := {
		"mesh_asset_ids": [_mesh_id], "size": 2.0, "strength": 1.0,
		"fixed_scale": 1.0, "random_scale": 0.0,
		"fixed_spin": 0.0, "random_spin": 0.0,
		"fixed_tilt": 0.0, "random_tilt": 0.0,
		"align_to_normal": true, "height_offset": 0.0,
		"random_height": 0.0, "vertex_color": Color.WHITE,
		"random_hue": 0.0, "random_darken": 0.0,
		"slope": Vector2(0.0, 90.0), "on_collision": false,
		"raycast_height": 80.0,
	}
	instancer.call("add_instances", brush_point, paint_params)
	await _wait_frames(3)
	_assert(_count_instances(_terrain, _mesh_id) > 0,
		"native add_instances paints baked birch instances into Terrain3D data")
	var baked_asset: Object = assets.call("get_mesh_asset", _mesh_id)
	_assert(baked_asset.call("get_mesh", 0) != null,
		"native Terrain3DMeshAsset resolves the baked birch scene to a render mesh")

	_assert(int(instancer.call("get_closest_mesh_id", brush_point)) == _mesh_id,
		"native get_closest_mesh_id resolves a painted birch at the brush point")
	var erase_params := {
		"mesh_asset_ids": [_mesh_id], "modifier_shift": false,
		"size": 5.0, "strength": 1.0,
		"slope": Vector2(0.0, 90.0), "on_collision": false,
		"raycast_height": 80.0,
	}
	for _stroke in 32:
		if _count_instances(_terrain, _mesh_id) == 0:
			break
		instancer.call("remove_instances", brush_point, erase_params)
		await _wait_frames(1)
	await _wait_frames(3)
	_assert(_count_instances(_terrain, _mesh_id) == 0,
		"native remove_instances erases the selected birch instances")
	_assert(int(instancer.call("get_closest_mesh_id", brush_point)) != _mesh_id,
		"closest mesh no longer resolves to the erased birch")
	# Paint again so the save/reopen assertion proves instance persistence.
	instancer.call("add_instances", brush_point, paint_params)
	await _wait_frames(3)
	_assert(_count_instances(_terrain, _mesh_id) > 0, "birch can be repainted after erase")
	data.call("save_directory", _scratch_data)
	await _wait_frames(2)
	_assert(_scratch_contains_regions(), "Terrain3D save_directory writes regions only to the disposable path")
	_terrain.free()
	await process_frame
	var reopened := (load(STARTER_SCENE) as PackedScene).instantiate()
	reopened.set("data_directory", _scratch_data)
	reopened.set("free_editor_textures", false)
	reopened.set("collision_mode", 3)
	var reopened_assets: Object = reopened.get("assets").duplicate(true)
	reopened.set("assets", reopened_assets)
	var reopened_species := ClassDB.instantiate("Terrain3DMeshAsset") as Resource
	reopened_species.set("name", "CP10 Forked Birch")
	reopened_species.set("enabled", true)
	reopened_species.set("scene_file", load(TREE_SCENE))
	reopened_species.set("generated_type", 0)
	reopened_species.set("height_offset", 0.0)
	reopened_species.set("density", 1.0)
	reopened_assets.call("set_mesh_asset", _mesh_id, reopened_species)
	reopened_assets.call("update_mesh_list")
	root.add_child(reopened)
	await _wait_frames(3)
	var reopened_instancer: Object = reopened.get("instancer")
	_assert(_count_instances(reopened, _mesh_id) > 0,
		"fresh Terrain3D instance reloads saved birch instance data")
	var reopened_asset: Object = reopened_assets.call("get_mesh_asset", _mesh_id)
	_assert(reopened_asset.call("get_mesh", 0) != null,
		"reopened terrain asset resolves the baked birch scene to a render mesh")
	_assert(int(reopened_instancer.call("get_closest_mesh_id", brush_point)) == _mesh_id,
		"reopened native instancer resolves the persisted birch from its world position")
	reopened.free()
	await process_frame
	_finish()

func _copy_starter_data() -> bool:
	var source := DirAccess.open(STARTER_DATA)
	if source == null:
		push_error("Could not open starter data directory")
		return false
	var scratch := "%s_%d_%d" % [SCRATCH_ROOT, OS.get_process_id(), Time.get_ticks_usec()]
	var absolute := ProjectSettings.globalize_path(scratch)
	var err := DirAccess.make_dir_recursive_absolute(absolute)
	if err != OK:
		push_error("Could not create disposable terrain directory: %s" % error_string(err))
		return false
	_scratch_data = scratch
	source.list_dir_begin()
	var entry := source.get_next()
	var copied := 0
	while not entry.is_empty():
		if not source.current_is_dir() and entry.ends_with(".res"):
			var from_path := STARTER_DATA.path_join(entry)
			var to_path := _scratch_data.path_join(entry)
			err = DirAccess.copy_absolute(ProjectSettings.globalize_path(from_path), ProjectSettings.globalize_path(to_path))
			if err != OK:
				push_error("Could not copy starter region %s: %s" % [entry, error_string(err)])
				return false
			copied += 1
		entry = source.get_next()
	source.list_dir_end()
	return copied == 4


func _count_instances(terrain: Node, asset_id: int) -> int:
	var data: Object = terrain.get("data")
	var total := 0
	for location in data.get("region_locations"):
		var region: Object = data.call("get_region", location)
		if region == null:
			continue
		var instances: Dictionary = region.get("instances")
		if not instances.has(asset_id):
			continue
		var region_instances: Dictionary = instances[asset_id]
		for region_location in region_instances:
			var instance_record: Array = region_instances[region_location]
			var transforms: Array = instance_record[0]
			total += transforms.size()
	return total

func _scratch_contains_regions() -> bool:
	var dir := DirAccess.open(_scratch_data)
	if dir == null:
		return false
	dir.list_dir_begin()
	var count := 0
	var entry := dir.get_next()
	while not entry.is_empty():
		if not dir.current_is_dir() and entry.ends_with(".res"):
			count += 1
		entry = dir.get_next()
	dir.list_dir_end()
	return count == 4

func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		var child := path.path_join(entry)
		if dir.current_is_dir():
			_remove_tree(child)
		else:
			DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)

func _wait_frames(count: int) -> void:
	for _index in count:
		await process_frame

func _assert(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		push_error("FAIL: " + message)

func _finish() -> void:
	if is_instance_valid(_terrain):
		_terrain.free()
		await process_frame
	if not _scratch_data.is_empty():
		_remove_tree(ProjectSettings.globalize_path(_scratch_data))
	var camera := root.get_node_or_null("TreePaintCamera")
	if camera:
		camera.free()
	print("Procedural tree terrain paint failures: ", _failures)
	quit(0 if _failures == 0 else 1)
