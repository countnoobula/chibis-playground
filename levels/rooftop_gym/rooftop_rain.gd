extends Node3D

signal rain_changed(enabled: bool)

const Lighting := preload("res://levels/rooftop_gym/rooftop_celestial_lighting.gd")
const DeckReflection := preload("res://levels/rooftop_gym/rooftop_deck_reflection.gd")
const WET_COAT := preload("res://levels/rooftop_gym/shaders/rooftop_wet_coat.gdshader")
const STREAK_SHADER := preload("res://levels/rooftop_gym/shaders/rooftop_rain_streak.gdshader")
const SHELTER := &"rooftop_rain_shelter"

var enabled := false
var deck_probe_enabled := false
var wetness := 0.0
var _overcast := 0.0
var _gear_wetness := 0.0
var _applied_wetness := -1.0
var _applied_gear_wetness := -1.0
var _ripple_timer := 0.0
var _gym: Node3D
var _lighting: Lighting
var _player: Node3D
var _shelter: DropWellTunnel
var _streaks: GPUParticles3D
var _coats: Array[ShaderMaterial] = []
var _materials: Dictionary = {}
var _bindings: Array[Dictionary] = []
var _water_bodies: Dictionary = {}
var _deck_reflection: DeckReflection


func setup(gym: Node3D, lighting: Lighting, player: Node3D) -> void:
	_gym = gym
	_lighting = lighting
	_player = player
	_shelter = gym.get_node_or_null("TowerDropCourse") as DropWellTunnel


func _ready() -> void:
	set_process(false)


func set_raining(active: bool) -> void:
	if enabled == active:
		return
	enabled = active
	if enabled and _streaks == null:
		_streaks = _make_streaks()
		add_child(_streaks)
	if enabled and _bindings.is_empty():
		_collect_surfaces(_gym, false)
		_applied_wetness = -1.0
		_applied_gear_wetness = -1.0
	set_process(true)
	rain_changed.emit(enabled)


## Optional preview setting. It never starts rain or creates a probe on a dry deck.
func set_deck_probe_enabled(active: bool) -> void:
	if deck_probe_enabled == active:
		return
	deck_probe_enabled = active
	_apply_deck_reflection()


func _apply_deck_reflection() -> void:
	if not deck_probe_enabled or _applied_wetness <= 0.0:
		if is_instance_valid(_deck_reflection):
			_deck_reflection.restore()
		return
	if _deck_reflection == null:
		_deck_reflection = DeckReflection.new()
		_deck_reflection.name = "DeckReflection"
		_deck_reflection.setup(_gym)
		add_child(_deck_reflection)
	_deck_reflection.apply_film(_applied_wetness)
	_deck_reflection.set_probe_active(true)


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_streaks.global_position = camera.global_position + Vector3(0.0, 6.0, 0.0) - camera.global_basis.z * 3.2
		var exposed := not _is_sheltered(camera.global_position)
		_streaks.emitting = enabled and exposed
		_streaks.visible = exposed
		if enabled and exposed:
			_ripple_timer -= delta
			if _ripple_timer <= 0.0:
				_ripple_timer = 0.22
				_ripple_near(camera.global_position)
	_overcast = move_toward(_overcast, 1.0 if enabled else 0.0, delta * (0.95 if enabled else 0.55))
	wetness = move_toward(wetness, 1.0 if enabled else 0.0, delta * (0.42 if enabled else 0.067))
	var gear_exposed := enabled and is_instance_valid(_player) and not _is_sheltered(_player.global_position + Vector3.UP * 0.65)
	_gear_wetness = move_toward(_gear_wetness, 1.0 if gear_exposed else 0.0, delta * (0.36 if gear_exposed else 0.085))
	RenderingServer.global_shader_parameter_set(&"rooftop_rain_amount", _overcast)
	_lighting.set_rain_lighting(_overcast, wetness > 0.0 or _gear_wetness > 0.0)
	_update_wet_materials()
	if not enabled and maxf(maxf(_overcast, wetness), _gear_wetness) == 0.0:
		_restore_surfaces()
		_streaks.hide()
		set_process(false)


func _exit_tree() -> void:
	if _streaks != null:
		RenderingServer.global_shader_parameter_set(&"rooftop_rain_amount", 0.0)


func _is_sheltered(point: Vector3) -> bool:
	return point.y < 0.0 or (is_instance_valid(_shelter) and _shelter.is_rain_sheltered(point))


func _collect_surfaces(node: Node, gear: bool) -> void:
	if node == self or node.is_in_group(SHELTER):
		return
	if node is WaterBody3D:
		if node.ceiling_below_surface <= 0.0 and not node.outline.is_empty():
			var bounds := Rect2(node.outline[0], Vector2.ZERO)
			for point in node.outline:
				bounds = bounds.expand(point)
			_water_bodies[node] = bounds
		return
	gear = gear or node == _player
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.mesh != null:
		_bind_mesh(mesh, gear)
	for child in node.get_children():
		_collect_surfaces(child, gear)


func _bind_mesh(mesh: MeshInstance3D, gear: bool) -> void:
	var roof := mesh.get_parent().is_in_group(&"rooftop_rain_roof")
	var custom := roof
	for surface in mesh.mesh.get_surface_count():
		var material := mesh.get_active_material(surface)
		if material is ShaderMaterial:
			var shader_path: String = material.shader.resource_path if material.shader != null else ""
			custom = custom or (not gear or shader_path.ends_with("scarf_glider.gdshader"))
		elif not roof and material is BaseMaterial3D:
			if material.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			var wet := _wet_material(material, gear)
			if mesh.material_override != null:
				_bind(mesh, -1, mesh.material_override, wet)
				break
			_bind(mesh, surface, mesh.get_surface_override_material(surface), wet)
	if custom and mesh.material_overlay == null:
		var coat := ShaderMaterial.new()
		coat.shader = WET_COAT
		coat.set_shader_parameter("roof_only", roof)
		coat.set_meta(&"gear", gear)
		_coats.append(coat)
		_bind(mesh, -2, null, coat)


func _bind(mesh: MeshInstance3D, surface: int, dry: Material, wet: Material) -> void:
	_bindings.append({"mesh": mesh, "surface": surface, "dry": dry, "wet": wet})
	_assign(mesh, surface, wet)


func _wet_material(dry: BaseMaterial3D, gear: bool) -> BaseMaterial3D:
	var key := "%d:%s" % [dry.get_instance_id(), gear]
	if _materials.has(key):
		return _materials[key].wet
	var wet := dry.duplicate() as BaseMaterial3D
	wet.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	_materials[key] = {"dry": dry, "wet": wet, "gear": gear}
	return wet


func _update_wet_materials() -> void:
	var level := snappedf(wetness, 0.05)
	var gear_level := snappedf(_gear_wetness, 0.05)
	if level == _applied_wetness and gear_level == _applied_gear_wetness:
		return
	_applied_wetness = level
	_applied_gear_wetness = gear_level
	for entry in _materials.values():
		var dry: BaseMaterial3D = entry.dry
		var wet: BaseMaterial3D = entry.wet
		var amount := gear_level * 0.62 if entry.gear else level
		wet.roughness = lerpf(dry.roughness, minf(dry.roughness, 0.23), amount)
		wet.metallic_specular = lerpf(dry.metallic_specular, maxf(dry.metallic_specular, 0.67), amount)
		wet.albedo_color = dry.albedo_color.lerp(dry.albedo_color * Color(0.84, 0.88, 0.94), amount)
	for coat in _coats:
		coat.set_shader_parameter("wetness", gear_level * 0.55 if coat.get_meta(&"gear") else level)
	_apply_deck_reflection()


func _restore_surfaces() -> void:
	if is_instance_valid(_deck_reflection):
		_deck_reflection.restore()
	for binding in _bindings:
		var mesh: MeshInstance3D = binding.mesh
		if is_instance_valid(mesh):
			var current := _assigned(mesh, binding.surface)
			if current == binding.wet:
				_assign(mesh, binding.surface, binding.dry)
	_bindings.clear()
	_coats.clear()
	_materials.clear()
	_water_bodies.clear()


static func _assigned(mesh: MeshInstance3D, surface: int) -> Material:
	match surface:
		-2: return mesh.material_overlay
		-1: return mesh.material_override
		_: return mesh.get_surface_override_material(surface)


static func _assign(mesh: MeshInstance3D, surface: int, material: Material) -> void:
	match surface:
		-2: mesh.material_overlay = material
		-1: mesh.material_override = material
		_: mesh.set_surface_override_material(surface, material)


func _ripple_near(camera_position: Vector3) -> void:
	for water: WaterBody3D in _water_bodies:
		if not is_instance_valid(water):
			continue
		var bounds: Rect2 = _water_bodies[water]
		for attempt in 3:
			var point := bounds.position + bounds.size * Vector2(randf(), randf())
			var world_point := water.to_global(Vector3(point.x, 0.0, point.y))
			if world_point.distance_squared_to(camera_position) < 19.0 * 19.0 and water.contains_horizontal(world_point):
				water.emit_ripple(world_point, randf_range(0.16, 0.34))
				break


func _make_streaks() -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "RainStreaks"
	particles.amount = 820
	particles.lifetime = 0.80
	particles.fixed_fps = 30
	particles.local_coords = false
	particles.emitting = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.visibility_aabb = AABB(Vector3(-15.0, -19.0, -15.0), Vector3(30.0, 27.0, 30.0))
	var motion := ParticleProcessMaterial.new()
	motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	motion.emission_box_extents = Vector3(10.0, 2.5, 10.0)
	motion.direction = Vector3(0.14, -1.0, 0.08)
	motion.spread = 3.0
	motion.gravity = Vector3.ZERO
	motion.initial_velocity_min = 13.5
	motion.initial_velocity_max = 17.0
	particles.process_material = motion
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.022, 0.58)
	var material := ShaderMaterial.new()
	material.shader = STREAK_SHADER
	mesh.material = material
	particles.draw_pass_1 = mesh
	return particles
