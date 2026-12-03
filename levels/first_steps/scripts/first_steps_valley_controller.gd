class_name FirstStepsValleyController
extends Node3D

## Sends Chibi back to the latest safe valley checkpoint if they fall out.

const LevelProgressProvider := preload("res://ui/hud/journal_level_progress_provider.gd")
const SectionRetryPrompt := preload("res://ui/hud/section_retry_prompt.gd")
const ReliefSurfaceShader := preload("res://levels/first_steps/terrain/materials/relief_surface_shader.gd")
const WaterCausticSurfaceShader := preload("res://levels/first_steps/terrain/materials/water_caustic_surface_shader.gd")
const FootprintSurfaceShader := preload("res://levels/first_steps/terrain/materials/footprint_surface_shader.gd")
const ValleyFootsteps := preload("res://levels/first_steps/terrain/valley_footsteps.gd")
const BoulderMossResponse := preload("res://levels/first_steps/environment/scripts/boulder_moss_response.gd")
const WorldChunkStreamer := preload("res://features/world_streaming/world_chunk_streamer.gd")
const COLONY_SAVE_OVERRIDE := "chibi/colony/save_path_override"
const CHUNK_INDEX_PATH := "res://config/first_steps_chunks.json"
const WATER_CAUSTIC_RECEIVER_GROUP: StringName = &"water_caustic_receivers"
const SECTION_CHECKPOINT_GROUP: StringName = &"first_steps_section_checkpoints"
const DEFAULT_CAMERA_PITCH := -0.22
const SECTION_CAMERA_PITCH := -0.56

@export var runner_path: NodePath = NodePath("ChibiRunner")
@export var safe_spawn_path: NodePath = NodePath("SafeSpawn")
@export var colony_save_path := ColonySaveStore.FIRST_STEPS_PATH
@export_range(-100.0, 0.0, 0.5) var fall_limit_y: float = -24.0
@export_group("Section retry")
@export var section_checkpoint_group: StringName = SECTION_CHECKPOINT_GROUP
@export var developer_section_start_path: NodePath = NodePath("DryCrossing/DeveloperStart")
@export var developer_section_start_enabled: bool = true
@export_group("Water caustics")
@export var water_body_path: NodePath = NodePath("CreekWater")

@export_group("Player-centered terrain relief")
@export var relief_enabled: bool = true
@export_range(1, 6, 1) var relief_tessellation_level: int = 6

var _runner: ParkourController
var _safe_spawn: Marker3D
var _developer_checkpoints: Dictionary[StringName, Area3D] = {}
var _active_checkpoint_transform := Transform3D.IDENTITY
var _active_checkpoint_name := "Trailhead"
var _active_checkpoint_camera_pitch := DEFAULT_CAMERA_PITCH
var _retry_prompt: SectionRetryPrompt
var _journal_progress_provider: LevelProgressProvider
var _chunk_root: Node3D
var _chunk_streamer: WorldChunkStreamer
var _chunk_paths: Dictionary[Vector2i, String] = {}
var _bound_checkpoint_areas: Dictionary[Area3D, bool] = {}
var colony_session: FirstStepsColonySession
var _retry_pending := false
var _retry_requested_by_fall := false
var _unavailable_chunk_alerted_cells: Dictionary[Vector2i, bool] = {}
var _active_checkpoint_id := "trailhead"
var _active_checkpoint_cell := Vector2i.ZERO
var _active_checkpoint_is_streamed := false
var active_checkpoint_name: String:
	get:
		return _active_checkpoint_name
var active_checkpoint_transform: Transform3D:
	get:
		return _active_checkpoint_transform
var active_checkpoint_id: String:
	get:
		return _active_checkpoint_id
var active_checkpoint_cell: Vector2i:
	get:
		return _active_checkpoint_cell


func _enter_tree() -> void:
	var creek_terrain := get_node_or_null("CreekTerrain") as Terrain3D
	if creek_terrain != null:
		creek_terrain.collision_mode = Terrain3DCollision.FULL_GAME
		if creek_terrain.material != null:
			creek_terrain.material = creek_terrain.material.duplicate() as Terrain3DMaterial


func _ready() -> void:
	# The playable valley uses physics for ground queries. Terrain3D's 2×2
	# mouse-picking viewport cannot render the creek's screen-space refraction.
	var mouse_viewport := get_node_or_null("CreekTerrain/MouseViewport") as SubViewport
	if mouse_viewport != null:
		mouse_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_journal_progress_provider = LevelProgressProvider.new("First Steps Valley")
	_runner = get_node_or_null(runner_path) as ParkourController
	_safe_spawn = get_node_or_null(safe_spawn_path) as Marker3D
	if _runner == null:
		push_error("First Steps Valley could not find its ChibiRunner.")
	else:
		_runner.expression_director.prepare_shared_transitions()
	if _safe_spawn == null:
		push_error("First Steps Valley could not find its SafeSpawn marker.")
	else:
		_active_checkpoint_transform = _safe_spawn.global_transform
		_active_checkpoint_cell = Vector2i(floori(_active_checkpoint_transform.origin.x / 64.0), floori(_active_checkpoint_transform.origin.z / 64.0))
	_bind_section_checkpoints()
	_setup_chunk_streaming()
	_setup_colony_session()
	_build_retry_prompt()
	_configure_terrain_relief()
	var creek_terrain := get_node_or_null("CreekTerrain") as Terrain3D
	var use_stock_terrain_shader := _requires_stock_terrain_shader()
	var terrain_material: Terrain3DMaterial
	if creek_terrain != null:
		terrain_material = creek_terrain.material as Terrain3DMaterial
	var footsteps_ready := _runner != null and creek_terrain != null
	var surface_impressions_enabled := footsteps_ready and not use_stock_terrain_shader
	if surface_impressions_enabled:
		surface_impressions_enabled = FootprintSurfaceShader.install(
			creek_terrain.material, creek_terrain.tessellation_level > 0
		)
	if use_stock_terrain_shader and terrain_material != null:
		# The Fold5 Adreno 740 fails to link Terrain3D's patched surface shader.
		# Keep its generated terrain shader and leave footstep particles enabled below.
		terrain_material.shader_override_enabled = false
		print("First Steps Valley: generated Terrain3D surface shader enabled for ",
			RenderingServer.get_video_adapter_name())
	if _runner != null:
		var boulder_moss := BoulderMossResponse.new()
		boulder_moss.name = "BoulderMossResponse"
		add_child(boulder_moss)
		boulder_moss.setup(self, _runner)
	_configure_water_caustics(not use_stock_terrain_shader)
	if footsteps_ready and (surface_impressions_enabled or use_stock_terrain_shader):
		var footsteps := ValleyFootsteps.new()
		footsteps.name = "ValleyFootsteps"
		add_child(footsteps)
		footsteps.setup(_runner, creek_terrain, surface_impressions_enabled)
	if _runner != null and _runner.touch_hud != null:
		_runner.touch_hud.bind_journal_level_progress(_journal_progress_provider)


func _requires_stock_terrain_shader() -> bool:
	if OS.get_name() != "Android":
		return false
	var adapter_name := RenderingServer.get_video_adapter_name().to_lower().replace("(tm)", " ")
	adapter_name = adapter_name.strip_edges()
	return adapter_name.begins_with("adreno ") and adapter_name.ends_with(" 740") \
		and RenderingServer.get_current_rendering_method().to_lower() == "mobile" \
		and RenderingServer.get_current_rendering_driver_name().to_lower() == "vulkan"


func _configure_terrain_relief() -> void:
	var creek_terrain := get_node_or_null("CreekTerrain") as Terrain3D
	if creek_terrain == null:
		push_error("First Steps Valley could not find its CreekTerrain.")
		return
	if _runner != null:
		creek_terrain.clipmap_target = _runner

	# Keep native displacement off on mobile until it has been checked on devices.
	var is_mobile_device := OS.get_name() in ["Android", "iOS"]
	var use_relief := relief_enabled and not is_mobile_device
	var level := relief_tessellation_level if use_relief else 0
	creek_terrain.tessellation_level = level
	if use_relief:
		var terrain_material := creek_terrain.material as Terrain3DMaterial
		if terrain_material == null:
			push_error("First Steps Valley could not configure terrain relief lighting: CreekTerrain has no Terrain3DMaterial.")
			return
		if ReliefSurfaceShader.install(terrain_material):
			terrain_material.set_shader_param("relief_lighting_strength", 1.0)


func _configure_water_caustics(terrain_surface_enabled: bool) -> void:
	var creek_terrain := get_node_or_null("CreekTerrain") as Terrain3D
	if creek_terrain == null:
		push_error("First Steps Valley could not find its CreekTerrain for water caustics.")
		return
	var water := get_node_or_null(water_body_path) as WaterBody3D
	if water == null:
		push_error("First Steps Valley could not find its CreekWater body for water caustics.")
		return
	var terrain_material := creek_terrain.material as Terrain3DMaterial
	if terrain_material == null:
		push_error("First Steps Valley CreekTerrain has no Terrain3DMaterial for water caustics.")
		return
	if terrain_surface_enabled:
		if not WaterCausticSurfaceShader.install(terrain_material):
			return
		# WaterBody3D owns the shared outline, depth, bounds, and profile uniforms. Registering
		# Terrain3DMaterial through the same receiver API keeps them in sync if the body moves.
		water.register_caustic_receiver(terrain_material)
	# Keep the independent caustic receivers on mesh props even when Terrain3D uses
	# its generated surface shader on the Fold5 Adreno 740 Vulkan Mobile path.
	var configured_mesh_ids: Dictionary = {}
	for receiver_root in get_tree().get_nodes_in_group(WATER_CAUSTIC_RECEIVER_GROUP):
		if not is_ancestor_of(receiver_root):
			continue
		_configure_caustic_meshes(receiver_root, water, configured_mesh_ids)


func _configure_caustic_meshes(node: Node, water: WaterBody3D, configured_mesh_ids: Dictionary) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		var instance_id := mesh_instance.get_instance_id()
		if not configured_mesh_ids.has(instance_id):
			configured_mesh_ids[instance_id] = true
			var existing_material := mesh_instance.material_override
			if existing_material == null and mesh_instance.mesh != null and mesh_instance.mesh.get_surface_count() > 0:
				existing_material = mesh_instance.get_surface_override_material(0)
				if existing_material == null:
					existing_material = mesh_instance.mesh.surface_get_material(0)
			var already_uses_water_caustics := false
			if existing_material is ShaderMaterial:
				var existing_shader := (existing_material as ShaderMaterial).shader
				already_uses_water_caustics = existing_shader != null and existing_shader.code.contains("water_caustic_light")
			if already_uses_water_caustics:
				water.register_caustic_receiver(existing_material)
			else:
				water.configure_caustic_receiver(mesh_instance)
	for child in node.get_children():
		_configure_caustic_meshes(child, water, configured_mesh_ids)


func _physics_process(_delta: float) -> void:
	if _runner == null or _safe_spawn == null:
		return
	if OS.is_debug_build() and developer_section_start_enabled:
		for action in _developer_checkpoints:
			if Input.is_action_just_pressed(action, true):
				start_at_developer_section(action)
				break
	if _chunk_streamer != null:
		_chunk_streamer.update_interest(_runner.global_position)
	if _runner.global_position.y > fall_limit_y:
		return
	_request_checkpoint_retry(true)


## Teleport to the current section checkpoint and clear movement, traversal, and camera state.
func retry_section() -> void:
	_request_checkpoint_retry(false)


func _request_checkpoint_retry(from_fall: bool) -> void:
	if _runner == null:
		return
	if _retry_pending:
		_retry_requested_by_fall = _retry_requested_by_fall or from_fall
		return
	if _active_checkpoint_is_streamed and _chunk_streamer != null \
			and not _chunk_streamer.is_chunk_ready(_active_checkpoint_cell):
		_retry_pending = true
		_retry_requested_by_fall = from_fall
		_retry_to_streamed_checkpoint()
		return
	_teleport_runner(_active_checkpoint_transform, _active_checkpoint_camera_pitch)


## Each section advertises an existing input action on its checkpoint area.
func start_at_developer_section(action: StringName = &"debug_zone_1") -> void:
	if not developer_section_start_enabled or not OS.is_debug_build() or _runner == null:
		return
	var area: Area3D = _developer_checkpoints.get(action)
	if not is_instance_valid(area):
		return
	var marker := area.get_node_or_null("../DeveloperStart") as Node3D
	if action == &"debug_zone_1":
		marker = get_node_or_null(developer_section_start_path) as Node3D
	if marker == null:
		marker = area.get_node("Spawn") as Node3D
	_activate_section_checkpoint(
		marker.global_transform, area.get_meta("section_name", "Dry Crossing"),
		area.get_meta("camera_pitch", SECTION_CAMERA_PITCH),
		str(area.get_meta("checkpoint_id", "")), _cell_for_checkpoint(area), _area_is_streamed(area)
	)
	retry_section()


func _bind_section_checkpoints() -> void:
	for node in get_tree().get_nodes_in_group(section_checkpoint_group):
		if not (node is Area3D) or not is_ancestor_of(node):
			continue
		var checkpoint_area := node as Area3D
		_register_checkpoint(checkpoint_area)


func _register_checkpoint(checkpoint_area: Area3D) -> void:
	if not is_instance_valid(checkpoint_area) or _bound_checkpoint_areas.has(checkpoint_area):
		return
	_bound_checkpoint_areas[checkpoint_area] = true
	var action := StringName(checkpoint_area.get_meta("developer_action", ""))
	if action != &"" and InputMap.has_action(action):
		_developer_checkpoints[action] = checkpoint_area
	var callback := _on_section_checkpoint_body_entered.bind(checkpoint_area)
	if not checkpoint_area.body_entered.is_connected(callback):
		checkpoint_area.body_entered.connect(callback)


func _unregister_checkpoints(chunk: Node3D) -> void:
	for area in _bound_checkpoint_areas.keys():
		if not is_instance_valid(area) or not chunk.is_ancestor_of(area):
			continue
		var callback := _on_section_checkpoint_body_entered.bind(area)
		if area.body_entered.is_connected(callback):
			area.body_entered.disconnect(callback)
		_bound_checkpoint_areas.erase(area)
		var action := StringName(area.get_meta("developer_action", ""))
		if _developer_checkpoints.get(action) == area:
			_developer_checkpoints.erase(action)


func _on_section_checkpoint_body_entered(body: Node3D, checkpoint_area: Area3D) -> void:
	if body != _runner:
		return
	var spawn := checkpoint_area.get_node_or_null("Spawn") as Node3D
	var spawn_node: Node3D = spawn if spawn != null else checkpoint_area
	var section_name := str(checkpoint_area.get_meta("section_name", "Dry Crossing")).strip_edges()
	if section_name.is_empty():
		section_name = "Dry Crossing"
	_activate_section_checkpoint(spawn_node.global_transform, section_name,
		checkpoint_area.get_meta("camera_pitch", SECTION_CAMERA_PITCH),
		str(checkpoint_area.get_meta("checkpoint_id", "")), _cell_for_checkpoint(checkpoint_area), _area_is_streamed(checkpoint_area))


func _activate_section_checkpoint(
		spawn_transform: Transform3D,
		section_name: String,
		camera_pitch: float = SECTION_CAMERA_PITCH,
		checkpoint_id: String = "",
		chunk_cell: Vector2i = Vector2i.ZERO,
		streamed: bool = false
) -> void:
	_active_checkpoint_transform = spawn_transform
	_active_checkpoint_name = section_name
	_active_checkpoint_camera_pitch = camera_pitch
	_active_checkpoint_id = checkpoint_id if not checkpoint_id.is_empty() else section_name.to_snake_case()
	_active_checkpoint_cell = chunk_cell
	_active_checkpoint_is_streamed = streamed
	if _retry_prompt != null:
		_retry_prompt.show_checkpoint(section_name)


func _teleport_runner(spawn_transform: Transform3D, camera_pitch: float) -> void:
	_runner.reset_for_respawn(spawn_transform.origin)
	var spawn_rotation := spawn_transform.basis.get_euler()
	_runner.global_rotation = spawn_rotation
	_runner.reset_physics_interpolation()
	if _runner.camera_ctrl != null:
		_runner.camera_ctrl.yaw = spawn_rotation.y
		_runner.camera_ctrl.pitch = camera_pitch
		_runner.camera_ctrl.reset_after_teleport()


func _build_retry_prompt() -> void:
	if _runner == null or _runner.touch_hud == null:
		return
	# Keep this in the main HUD so it works with either desktop or touch controls.
	# Place it just behind the pause journal, which covers it while the game is paused.
	var hud_root := _runner.touch_hud.get_node_or_null("HUDRoot") as Control
	if hud_root == null:
		return
	_retry_prompt = SectionRetryPrompt.new()
	_retry_prompt.name = "SectionRetryPrompt"
	hud_root.add_child(_retry_prompt)
	_runner.touch_hud.bind_checkpoint_card(_retry_prompt.get_checkpoint_card())
	var pause_menu := hud_root.get_node_or_null("PauseMenu")
	if pause_menu != null:
		hud_root.move_child(_retry_prompt, pause_menu.get_index())
	_retry_prompt.retry_requested.connect(retry_section)


func _setup_chunk_streaming() -> void:
	var config := _read_chunk_index()
	if config.is_empty():
		return
	var chunk_size := float(config.get("cell_size_m", 64.0))
	var load_distance := float(config.get("load_distance_m", minf(44.0, chunk_size * 0.70)))
	var unload_distance := float(config.get("unload_distance_m", minf(60.0, chunk_size * 0.95)))
	if not is_finite(load_distance) or not is_finite(unload_distance) \
			or load_distance <= 0.0 or unload_distance <= load_distance:
		push_error("First Steps chunk distances must satisfy 0 < load_distance_m < unload_distance_m.")
		return
	var chunk_values: Variant = config.get("gameplay_chunks", {})
	if not (chunk_values is Dictionary):
		push_error("First Steps chunk index has no gameplay_chunks map.")
		return
	for key: String in chunk_values:
		var parts := key.split(",")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			push_error("Invalid First Steps chunk cell key: %s" % key)
			continue
		var path := str(chunk_values[key])
		if path.begins_with("res://"):
			_chunk_paths[Vector2i(parts[0].to_int(), parts[1].to_int())] = path
		else:
			push_error("Chunk paths must be res:// paths so they work in exports: %s" % path)
	if _chunk_paths.is_empty():
		return
	_chunk_root = Node3D.new()
	_chunk_root.name = "RuntimeChunks"
	add_child(_chunk_root)
	_chunk_streamer = WorldChunkStreamer.new()
	_chunk_streamer.name = "WorldChunkStreamer"
	_chunk_streamer.load_distance = load_distance
	_chunk_streamer.unload_distance = unload_distance
	_chunk_streamer.configure(_chunk_root, _chunk_paths, chunk_size)
	_chunk_streamer.chunk_activated.connect(_on_chunk_activated)
	_chunk_streamer.chunk_retiring.connect(_on_chunk_retiring)
	_chunk_streamer.chunk_failed.connect(_on_chunk_failed)
	add_child(_chunk_streamer)
	_chunk_streamer.update_interest(_runner.global_position if _runner != null else global_position)


func _setup_colony_session() -> void:
	var terrain := get_node_or_null("CreekTerrain") as Terrain3D
	if _runner == null or _chunk_streamer == null or terrain == null:
		return
	var save_path := String(ProjectSettings.get_setting(COLONY_SAVE_OVERRIDE, colony_save_path))
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--colony-save="):
			save_path = argument.trim_prefix("--colony-save=")
	var session := FirstStepsColonySession.new()
	session.name = "ColonySession"
	add_child(session)
	var water := get_node_or_null(water_body_path) as WaterBody3D
	if session.configure(_runner, terrain, water, _chunk_streamer, save_path):
		colony_session = session
	else:
		push_warning("First Steps could not open the colony save. Planting is unavailable.")
		session.queue_free()


func _read_chunk_index() -> Dictionary:
	if not FileAccess.file_exists(CHUNK_INDEX_PATH):
		push_error("First Steps chunk index is missing: %s" % CHUNK_INDEX_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CHUNK_INDEX_PATH))
	if not (parsed is Dictionary):
		push_error("First Steps chunk index is not a JSON object.")
		return {}
	return parsed


func _on_chunk_activated(cell: Vector2i, chunk: Node3D) -> void:
	for node in get_tree().get_nodes_in_group(section_checkpoint_group):
		if node is Area3D and chunk.is_ancestor_of(node):
			_register_checkpoint(node as Area3D)
	var water := get_node_or_null(water_body_path) as WaterBody3D
	if water != null:
		var configured_mesh_ids: Dictionary = {}
		for receiver_root in get_tree().get_nodes_in_group(WATER_CAUSTIC_RECEIVER_GROUP):
			if chunk.is_ancestor_of(receiver_root):
				_configure_caustic_meshes(receiver_root, water, configured_mesh_ids)


func _on_chunk_retiring(cell: Vector2i, chunk: Node3D) -> void:
	_unregister_checkpoints(chunk)


func _on_chunk_failed(cell: Vector2i, reason: String) -> void:
	push_warning("First Steps Valley could not activate chunk %s: %s" % [cell, reason])
	if _chunk_streamer == null or not _chunk_streamer.is_chunk_unavailable(cell):
		return
	if _unavailable_chunk_alerted_cells.has(cell):
		return
	_unavailable_chunk_alerted_cells[cell] = true
	if _runner != null and _runner.touch_hud != null:
		_runner.touch_hud.show_chunk_unavailable_alert()


func _cell_for_checkpoint(area: Area3D) -> Vector2i:
	return _chunk_streamer.cell_for_position(area.global_position) if _chunk_streamer != null else Vector2i.ZERO


func _area_is_streamed(area: Area3D) -> bool:
	return is_instance_valid(_chunk_root) and _chunk_root.is_ancestor_of(area)


func _retry_to_streamed_checkpoint() -> void:
	var destination_cell := _active_checkpoint_cell
	var destination_transform := _active_checkpoint_transform
	var destination_camera_pitch := _active_checkpoint_camera_pitch
	var source_cell := _chunk_streamer.cell_for_position(_runner.global_position)
	var retained_source_cells: Array[Vector2i] = []
	for nearby_cell in get_streamed_chunk_cells():
		if nearby_cell == destination_cell:
			continue
		_chunk_streamer.retain_cell(nearby_cell)
		retained_source_cells.append(nearby_cell)
	var retained_source_cell := _chunk_paths.has(source_cell) and not retained_source_cells.has(source_cell)
	var retained_destination := _chunk_paths.has(destination_cell)
	if retained_source_cell:
		_chunk_streamer.retain_cell(source_cell)
		retained_source_cells.append(source_cell)
	if retained_destination:
		_chunk_streamer.retain_cell(destination_cell)
	_chunk_streamer.update_interest(_runner.global_position)

	# A Retry action is an explicit new attempt after a prior failed request.
	# The streamer coalesces in-flight work and rejects a path that is still invalid.
	if _chunk_streamer.has_chunk_failed(destination_cell):
		_chunk_streamer.retry_failed_cell(destination_cell)
	var ready := await _wait_for_streamed_cell_ready(destination_cell, 240)
	if not is_inside_tree() or not is_instance_valid(_runner):
		if is_instance_valid(_chunk_streamer):
			if is_instance_valid(_runner):
				_chunk_streamer.update_interest(_runner.global_position)
			if retained_destination:
				_chunk_streamer.release_cell(destination_cell)
			for retained_cell in retained_source_cells:
				_chunk_streamer.release_cell(retained_cell)
		return
	if ready:
		_teleport_runner(destination_transform, destination_camera_pitch)
	elif _retry_requested_by_fall:
		# A fall cannot leave the runner below the world while a missing section is
		# being repaired. Keep the selected checkpoint record for a later Retry.
		_teleport_runner(_safe_spawn.global_transform, DEFAULT_CAMERA_PITCH)
	else:
		push_warning("Retry checkpoint %s is unavailable; Chibi remains at the current position." % _active_checkpoint_id)
	# Reconcile the new runner position while the destination is still leased.
	# Releasing a lease reconciles immediately, so it must not see stale interest.
	_chunk_streamer.update_interest(_runner.global_position)
	if retained_destination:
		_chunk_streamer.release_cell(destination_cell)
	for retained_cell in retained_source_cells:
		_chunk_streamer.release_cell(retained_cell)
	_retry_pending = false
	_retry_requested_by_fall = false


## Wait until a streamed cell has been attached and confirmed by the physics server.
func ensure_streamed_cell_ready(cell: Vector2i, max_frames: int = 240) -> bool:
	if _chunk_streamer == null or not _chunk_paths.has(cell):
		return false
	_chunk_streamer.retain_cell(cell)
	_chunk_streamer.update_interest(_runner.global_position if _runner != null else global_position)
	var ready := await _wait_for_streamed_cell_ready(cell, max_frames)
	_chunk_streamer.release_cell(cell)
	if _runner != null:
		_chunk_streamer.update_interest(_runner.global_position)
	return ready


func _wait_for_streamed_cell_ready(cell: Vector2i, max_frames: int) -> bool:
	if _chunk_streamer == null or not _chunk_paths.has(cell):
		return false
	for _frame in range(max_frames):
		if _chunk_streamer.is_chunk_ready(cell):
			return true
		if _chunk_streamer.has_chunk_failed(cell):
			return false
		await get_tree().process_frame
	return _chunk_streamer.is_chunk_ready(cell)


func get_streamed_chunk_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if _chunk_streamer == null:
		return cells
	for cell in _chunk_paths:
		if _chunk_streamer.is_chunk_ready(cell):
			cells.append(cell)
	cells.sort()
	return cells


func get_streamed_chunk(cell: Vector2i) -> Node3D:
	return _chunk_streamer.get_chunk(cell) if _chunk_streamer != null else null
