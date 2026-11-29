class_name RooftopGymController
extends Node3D

const RunnerWindField3D := preload("res://features/runner/movement/wind_field_3d.gd")
const FootprintTrail := preload("res://features/runner/vfx/footprint_trail.gd")
const RooftopFootprintReceiver := preload("res://levels/rooftop_gym/scripts/rooftop_footprint_receiver.gd")
const FOOTPRINT_SHADER_PATH := "res://levels/rooftop_gym/shaders/gym_grid.gdshader"

## Handles quick zone teleports (keys 1-5) and fall-out-of-world safety respawn in the gym.

const LevelProgressProvider := preload("res://ui/hud/journal_level_progress_provider.gd")
const CLOUD_DRIFT_PERIOD_SECONDS := 300.0

@export var player_path: NodePath = NodePath("ChibiRunner")
@export var journal_area_name := "Rooftop Parkour Gym"
@export var zone_spawns: Array[Vector3] = [
	Vector3(0.0, 0.1, 6.0),     # Zone 1: Flow, Vaults & Slide Gates
	Vector3(-18.0, 0.1, 2.0),   # Zone 2: Wall-Run Corridor & Beveled Ledge Tower
	Vector3(13.74, 0.1, 1.0),   # Zone 3: Approach to the first wall grip
	Vector3(0.0, 0.1, -22.0),   # Zone 4: Aerial Apparatus Circuit
	Vector3(24.0, 0.35, -16.0), # Zone 5: Dry approach to the basin
]

var strawberries_collected: int:
	get:
		return _journal_progress_provider.get_berry_progress().x if _journal_progress_provider != null else 0
var strawberries_total: int:
	get:
		return _journal_progress_provider.get_berry_progress().y if _journal_progress_provider != null else 0

var _player: ParkourController
var _pending_zone := -1
var _journal_progress_provider: LevelProgressProvider
var _footprint_trail: FootprintTrail
var _footprint_deck_bodies: Array[StaticBody3D] = []
var _footprint_deck_material: ShaderMaterial
var _footprint_surface_meshes_by_rid: Dictionary = {}
var _footprint_surface_receivers_by_mesh: Dictionary = {}
var _footprint_surface_receivers: Array[RooftopFootprintReceiver] = []


func _ready() -> void:
	_update_cloud_phase()
	get_tree().process_frame.connect(_update_cloud_phase)
	_journal_progress_provider = LevelProgressProvider.new(journal_area_name)
	for pickup in get_tree().get_nodes_in_group(&"parkour_pickups"):
		_register_strawberry(pickup)
	get_tree().node_added.connect(_register_strawberry)
	_player = get_node_or_null(player_path) as ParkourController
	if _player != null:
		_setup_rooftop_footprints()
		var reactions := preload("res://levels/rooftop_gym/scripts/rooftop_reactions.gd").new()
		reactions.name = "RooftopReactions"
		add_child(reactions)
		reactions.setup(_player)
		_player.expression_director.requests_cleared.connect(reactions.reset)
		var picker := preload("res://ui/emoji_picker.gd").new()
		picker.name = "EmojiPicker"
		add_child(picker)
		picker.setup(_player)
		_player.wind_field = get_node_or_null("WindTunnel") as RunnerWindField3D
		if _player.touch_hud != null:
			_player.touch_hud.bind_journal_level_progress(_journal_progress_provider)
		if _footprint_deck_material != null:
			_footprint_trail = FootprintTrail.new()
			_footprint_trail.name = "FootprintTrail"
			add_child(_footprint_trail)
			_footprint_trail.setup(Callable(self, &"_publish_rooftop_footprints"))
		_player.ground_footstep_planted.connect(_on_ground_footstep_planted)
		_player.ground_footsteps_reset.connect(_clear_rooftop_footprints)
		if OS.get_cmdline_user_args().has("--debug-menu"):
			_add_sky_preview()


func _setup_rooftop_footprints() -> void:
	var rooftop_deck := get_node_or_null("RooftopDeck")
	if rooftop_deck != null:
		for child in rooftop_deck.get_children():
			if not child is StaticBody3D or not child.name.begins_with("MainDeck"):
				continue
			var deck_body := child as StaticBody3D
			var has_grid_footprint_surface := false
			for component in deck_body.get_children():
				if not component is MeshInstance3D:
					continue
				var deck_mesh := component as MeshInstance3D
				var source_material := deck_mesh.material_override as ShaderMaterial
				if source_material == null or source_material.shader == null \
					or source_material.shader.resource_path != FOOTPRINT_SHADER_PATH:
					continue
				if _footprint_deck_material == null:
					_footprint_deck_material = source_material.duplicate() as ShaderMaterial
				deck_mesh.material_override = _footprint_deck_material
				has_grid_footprint_surface = true
			if has_grid_footprint_surface:
				_footprint_deck_bodies.append(deck_body)


func _register_rooftop_surface_body(body: CollisionObject3D) -> void:
	if body == null or not body.get_rid().is_valid() or _footprint_deck_bodies.has(body):
		return
	var surface_meshes: Array[MeshInstance3D] = []
	for child in body.get_children():
		if child is MeshInstance3D and (child.name == "Body" or child.name == "RouteCap"):
			var mesh := child as MeshInstance3D
			if mesh.visible and mesh.mesh != null:
				surface_meshes.append(mesh)
	if surface_meshes.is_empty():
		for child in body.get_children():
			if child is MeshInstance3D:
				var mesh := child as MeshInstance3D
				if mesh.visible and mesh.mesh != null:
					surface_meshes.append(mesh)
	if surface_meshes.is_empty():
		for descendant in body.find_children("*", "MeshInstance3D", true, false):
			if descendant is MeshInstance3D:
				var mesh := descendant as MeshInstance3D
				if mesh.visible and mesh.mesh != null:
					surface_meshes.append(mesh)
	if surface_meshes.is_empty():
		var ancestor := body.get_parent()
		while ancestor != null and ancestor != self:
			if ancestor is MeshInstance3D:
				var mesh := ancestor as MeshInstance3D
				if mesh.visible and mesh.mesh != null:
					surface_meshes.append(mesh)
					break
			ancestor = ancestor.get_parent()
	if not surface_meshes.is_empty():
		_footprint_surface_meshes_by_rid[body.get_rid()] = surface_meshes


func _publish_rooftop_footprints(count: int, poses: PackedVector4Array, styles: PackedVector4Array) -> void:
	if _footprint_deck_material == null:
		return
	_footprint_deck_material.set_shader_parameter(&"footprint_count", count)
	if count == 0:
		return
	_footprint_deck_material.set_shader_parameter(&"footprint_pose", poses)
	_footprint_deck_material.set_shader_parameter(&"footprint_style", styles)


func _on_ground_footstep_planted(side: StringName, position: Vector3, normal: Vector3, forward: Vector3,
		support: Node3D, support_rid: RID) -> void:
	if not support is CollisionObject3D or not support_rid.is_valid():
		return
	var support_body := support as CollisionObject3D
	if support_body.get_rid() != support_rid:
		return
	var contact_normal := normal.normalized()
	if contact_normal.is_zero_approx() or contact_normal.dot(Vector3.UP) < 0.25:
		return
	if support is StaticBody3D and _footprint_deck_bodies.has(support):
		if _footprint_trail != null:
			_footprint_trail.stamp(position, forward, side)
		return
	if not _footprint_surface_meshes_by_rid.has(support_rid):
		_register_rooftop_surface_body(support_body)
	var surface_meshes: Array = _footprint_surface_meshes_by_rid.get(support_rid, [])
	for surface_mesh in surface_meshes:
		if not is_instance_valid(surface_mesh):
			continue
		var mesh_id: int = surface_mesh.get_instance_id()
		var receiver := _footprint_surface_receivers_by_mesh.get(mesh_id) as RooftopFootprintReceiver
		if not is_instance_valid(receiver):
			receiver = RooftopFootprintReceiver.new()
			receiver.name = "RooftopFootprintReceiver"
			surface_mesh.add_child(receiver)
			receiver.setup(surface_mesh)
			_footprint_surface_receivers_by_mesh[mesh_id] = receiver
			_footprint_surface_receivers.append(receiver)
		receiver.stamp(position, contact_normal, forward, side)


func _clear_rooftop_footprints() -> void:
	if _footprint_trail != null:
		_footprint_trail.clear()
	for receiver in _footprint_surface_receivers:
		if is_instance_valid(receiver):
			receiver.clear()


func _add_sky_preview() -> void:
	var lighting := preload("res://levels/rooftop_gym/scripts/rooftop_celestial_lighting.gd").new()
	lighting.name = "CelestialLighting"
	lighting.setup($WorldEnvironment, $SunLight, $SkyFill, _player.camera_ctrl)
	add_child(lighting)
	var preview := preload("res://levels/rooftop_gym/scripts/rooftop_sky_preview.gd").new()
	preview.name = "SkyPreview"
	preview.setup(lighting, _player)
	add_child(preview)


func _update_cloud_phase() -> void:
	# A global float animates the visible sky without dirtying its static radiance.
	var elapsed := Time.get_ticks_msec() * 0.001
	var phase := fposmod(elapsed, CLOUD_DRIFT_PERIOD_SECONDS) * TAU / CLOUD_DRIFT_PERIOD_SECONDS
	RenderingServer.global_shader_parameter_set(&"rooftop_cloud_phase", phase)


func _register_strawberry(node: Node) -> void:
	if node.scene_file_path != "res://features/items/strawberry/strawberry_pickup.tscn" or not is_ancestor_of(node):
		return
	if not node.is_connected(&"picked_up", _on_strawberry_picked_up):
		_journal_progress_provider.register_strawberry()
		node.connect(&"picked_up", _on_strawberry_picked_up, CONNECT_ONE_SHOT)


func _on_strawberry_picked_up(_picker: PhysicsBody3D) -> void:
	_journal_progress_provider.collect_strawberry()


func _physics_process(_delta: float) -> void:
	if _player == null:
		return
	for i in mini(5, zone_spawns.size()):
		if Input.is_action_just_pressed("debug_zone_%d" % (i + 1)):
			_pending_zone = i
	if _pending_zone < 0 and _player.global_position.y < -10.0 and not zone_spawns.is_empty():
		_pending_zone = 0
	if _pending_zone >= 0:
		var index := _pending_zone
		_pending_zone = -1
		_player.reset_for_respawn(to_global(zone_spawns[index]))
		var fall_meter := get_node_or_null("TowerFallMeter")
		if fall_meter != null:
			fall_meter.call("reset_measurement")
		if _player.camera_ctrl != null:
			_player.camera_ctrl.reset_after_teleport()


func teleport_to_zone(index: int) -> void:
	if _player == null or index < 0 or index >= zone_spawns.size():
		return
	_pending_zone = index
