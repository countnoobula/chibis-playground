@tool
extends StaticBody3D
class_name ProceduralTree3D

## A reusable placed tree backed only by a native Godot mesh bake.
## The authoring generator is intentionally not part of the runtime dependency path.

const DEFAULT_TRUNK_RADIUS_M := 0.18
const DEFAULT_TRUNK_HEIGHT_M := 2.0
const FOLIAGE_SURFACE := 1
const MATURE_GROWTH_PHASE := 2.0
const BIRCH_PREVIEW_MESHES := {
	"Sapling": preload("res://features/trees/procedural/baked/forked_birch_11_sapling.res"),
	"Young": preload("res://features/trees/procedural/baked/forked_birch_11_young.res"),
	"Mature": preload("res://features/trees/procedural/baked/forked_birch_11_mature.res"),
}

@export var baked_mesh: ArrayMesh:
	set(value):
		baked_mesh = value
		_apply_baked_mesh()

@export_group("Scene Builder Preview")
## Preview a baked Forked Birch age without changing the authored baked mesh override.
@export_enum("Use Baked Mesh", "Sapling", "Young", "Mature") var birch_age_preview := "Use Baked Mesh":
	set(value):
		birch_age_preview = value
		_apply_baked_mesh()

var stage: String = "mature"
var growth_phase := MATURE_GROWTH_PHASE

## Use First Steps' shared ambient strength globals for valley-authored trees.
## Defaults off so standalone trees retain their normal wind preview behavior.
@export var use_first_steps_breeze := false:
	set(value):
		use_first_steps_breeze = value
		_apply_foliage_parameters()

@export_enum("summer", "autumn", "winter") var season: String = "summer":
	set(value):
		season = value
		_apply_foliage_parameters()

@export_range(0.0, 2.0, 0.01) var wind_preview_strength: float = 1.0:
	set(value):
		wind_preview_strength = clampf(value, 0.0, 2.0)
		_apply_foliage_parameters()

@export_range(0.01, 2.0, 0.01) var trunk_radius_m: float = DEFAULT_TRUNK_RADIUS_M
@export_range(0.1, 20.0, 0.01) var trunk_height_m: float = DEFAULT_TRUNK_HEIGHT_M

var _foliage_material: ShaderMaterial
var _base_wind_amplitude := 0.0
var _base_use_ambient_wind_phase := false
var _base_use_vertex_wind_weight := false
var _growth_mesh: ArrayMesh
var _growth_pose_parameters := PackedFloat32Array()
var _last_applied_growth_phase := NAN
var _pending_trunk_radius := 0.0
var _pending_trunk_height := 0.0
var _trunk_dimensions_update_queued := false


func _ready() -> void:
	_apply_baked_mesh()


## Set a repeatable wind strength for preview or gameplay tuning. Shader time drives motion.
func set_wind_preview(strength: float) -> void:
	wind_preview_strength = strength


## Enable the optional continuous birch bake. Invalid or absent growth data
## leaves the current discrete native meshes available as a safe fallback.
func set_growth_mesh(mesh: ArrayMesh) -> bool:
	if not _is_valid_growth_mesh(mesh):
		_growth_mesh = null
		_growth_pose_parameters = PackedFloat32Array()
		_apply_baked_mesh()
		return false
	_growth_mesh = mesh
	_growth_pose_parameters = mesh.get_meta("growth_pose_parameters")
	_last_applied_growth_phase = NAN
	_apply_baked_mesh()
	return true


func has_growth_mesh() -> bool:
	return _growth_mesh != null and not _growth_pose_parameters.is_empty()


## Apply a phase derived from authoritative active world ticks. The tree's
## public stage remains the existing sapling/young/mature semantic.
func set_growth_phase(phase: float) -> void:
	growth_phase = clampf(phase, 0.0, MATURE_GROWTH_PHASE)
	stage = _stage_for_growth_phase(growth_phase)
	_apply_growth_pose()


func _effective_mesh() -> ArrayMesh:
	if birch_age_preview != "Use Baked Mesh":
		var preview_mesh: ArrayMesh = BIRCH_PREVIEW_MESHES.get(birch_age_preview)
		if preview_mesh != null:
			return preview_mesh
	if has_growth_mesh():
		return _growth_mesh
	return baked_mesh


func _uses_growth_mesh() -> bool:
	return birch_age_preview == "Use Baked Mesh" and has_growth_mesh()


func _is_valid_growth_mesh(mesh: ArrayMesh) -> bool:
	if mesh == null or mesh.blend_shape_mode != Mesh.BLEND_SHAPE_MODE_NORMALIZED:
		return false
	var raw_phases: Variant = mesh.get_meta("growth_pose_parameters", null)
	if not raw_phases is PackedFloat32Array or raw_phases.size() != mesh.get_blend_shape_count():
		return false
	if raw_phases.size() < 2 or not is_equal_approx(float(raw_phases[0]), 0.0):
		return false
	var has_young_pose := false
	for index in range(raw_phases.size()):
		var phase := float(raw_phases[index])
		if not is_finite(phase) or phase < 0.0 or phase >= MATURE_GROWTH_PHASE:
			return false
		if index > 0 and phase <= float(raw_phases[index - 1]):
			return false
		has_young_pose = has_young_pose or is_equal_approx(phase, 1.0)
	return has_young_pose


func _stage_for_growth_phase(phase: float) -> String:
	if phase >= MATURE_GROWTH_PHASE:
		return "mature"
	if phase >= 1.0:
		return "young"
	return "sapling"


func _growth_pose_weights(phase: float) -> PackedFloat32Array:
	var weights := PackedFloat32Array()
	weights.resize(_growth_pose_parameters.size())
	weights.fill(0.0)
	if weights.is_empty():
		return weights
	if phase <= _growth_pose_parameters[0]:
		weights[0] = 1.0
		return weights
	for index in range(_growth_pose_parameters.size() - 1):
		var start_phase := float(_growth_pose_parameters[index])
		var end_phase := float(_growth_pose_parameters[index + 1])
		if phase <= end_phase:
			var blend := clampf((phase - start_phase) / (end_phase - start_phase), 0.0, 1.0)
			weights[index] = 1.0 - blend
			weights[index + 1] = blend
			return weights
	var final_pose := _growth_pose_parameters.size() - 1
	var final_phase := float(_growth_pose_parameters[final_pose])
	weights[final_pose] = 1.0 - clampf(
		(phase - final_phase) / (MATURE_GROWTH_PHASE - final_phase), 0.0, 1.0)
	return weights


func _apply_growth_pose(force: bool = false) -> void:
	if not _uses_growth_mesh():
		return
	if not force and is_equal_approx(growth_phase, _last_applied_growth_phase):
		return
	var mesh_instance := get_node_or_null("TreeMesh") as MeshInstance3D
	if mesh_instance == null or mesh_instance.mesh != _growth_mesh:
		return
	var weights := _growth_pose_weights(growth_phase)
	if weights.size() != mesh_instance.get_blend_shape_count():
		return
	for index in range(weights.size()):
		mesh_instance.set_blend_shape_value(index, weights[index])
	_last_applied_growth_phase = growth_phase
	var scale := _trunk_scale_for_phase(growth_phase)
	_queue_trunk_dimensions(trunk_radius_m * scale, trunk_height_m * scale)


func _trunk_scale_for_phase(phase: float) -> float:
	var clamped_phase := clampf(phase, 0.0, MATURE_GROWTH_PHASE)
	if clamped_phase <= 1.0:
		return lerpf(0.34, 0.68, clamped_phase)
	return lerpf(0.68, 1.0, clamped_phase - 1.0)


func _queue_trunk_dimensions(radius: float, height: float) -> void:
	_pending_trunk_radius = radius
	_pending_trunk_height = height
	if _trunk_dimensions_update_queued:
		return
	_trunk_dimensions_update_queued = true
	call_deferred("_apply_pending_trunk_dimensions")


func _apply_pending_trunk_dimensions() -> void:
	_trunk_dimensions_update_queued = false
	var collision := get_node_or_null("TrunkCollision") as CollisionShape3D
	if collision == null or not collision.shape is CylinderShape3D:
		return
	var cylinder := collision.shape as CylinderShape3D
	if is_equal_approx(cylinder.radius, _pending_trunk_radius) \
			and is_equal_approx(cylinder.height, _pending_trunk_height):
		return
	# This coalesced call runs outside physics-query callbacks. The scene-local
	# shape can be changed before the next physics step without removing contacts.
	cylinder.radius = _pending_trunk_radius
	cylinder.height = _pending_trunk_height
	var position := collision.position
	position.y = _pending_trunk_height * 0.5
	collision.position = position


## Switches the baked foliage palette without modifying the shared ArrayMesh material.
func set_season(season_id: StringName) -> void:
	if season_id not in [&"summer", &"autumn", &"winter"]:
		push_warning("Unknown tree season '%s'; using summer." % season_id)
		season_id = &"summer"
	season = String(season_id)


func _apply_baked_mesh() -> void:
	var mesh_instance := get_node_or_null("TreeMesh") as MeshInstance3D
	if mesh_instance == null:
		return
	var old_surface_count := mesh_instance.mesh.get_surface_count() if mesh_instance.mesh else 0
	for surface_index in range(old_surface_count):
		mesh_instance.set_surface_override_material(surface_index, null)
	var active_mesh := _effective_mesh()
	var growth_active := _uses_growth_mesh()
	mesh_instance.mesh = active_mesh
	_last_applied_growth_phase = NAN
	_foliage_material = null
	_base_wind_amplitude = 0.0
	var collision := get_node_or_null("TrunkCollision") as CollisionShape3D
	if active_mesh == null or active_mesh.get_surface_count() == 0:
		stage = ""
		if collision:
			collision.disabled = true
		return
	if collision:
		collision.disabled = false

	trunk_radius_m = float(active_mesh.get_meta("trunk_radius_m", trunk_radius_m))
	trunk_height_m = float(active_mesh.get_meta("trunk_height_m", trunk_height_m))
	var baked_stage: Variant = active_mesh.get_meta("stage", null)
	if growth_active:
		stage = _stage_for_growth_phase(growth_phase)
	elif baked_stage != null:
		stage = str(baked_stage)
	if collision and collision.shape is CylinderShape3D:
		if growth_active:
			var scale := _trunk_scale_for_phase(growth_phase)
			_queue_trunk_dimensions(trunk_radius_m * scale, trunk_height_m * scale)
		else:
			var cylinder := collision.shape as CylinderShape3D
			cylinder.radius = trunk_radius_m
			cylinder.height = trunk_height_m
			collision.position.y = trunk_height_m * 0.5

	var foliage: ShaderMaterial
	if active_mesh.get_surface_count() > FOLIAGE_SURFACE:
		foliage = active_mesh.surface_get_material(FOLIAGE_SURFACE) as ShaderMaterial
	if foliage:
		_foliage_material = foliage.duplicate(false) as ShaderMaterial
		_base_wind_amplitude = float(foliage.get_shader_parameter("wind_amplitude"))
		_base_use_ambient_wind_phase = foliage.get_shader_parameter("use_ambient_wind_phase") == true
		_base_use_vertex_wind_weight = foliage.get_shader_parameter("use_vertex_wind_weight") == true
		mesh_instance.set_surface_override_material(FOLIAGE_SURFACE, _foliage_material)
	_apply_foliage_parameters()
	if growth_active:
		_apply_growth_pose(true)


func _apply_foliage_parameters() -> void:
	if _foliage_material == null:
		return
	_foliage_material.set_shader_parameter("wind_amplitude", _base_wind_amplitude * wind_preview_strength)
	_foliage_material.set_shader_parameter("use_first_steps_breeze", use_first_steps_breeze)
	_foliage_material.set_shader_parameter("use_ambient_wind_phase",
		_base_use_ambient_wind_phase or use_first_steps_breeze)
	_foliage_material.set_shader_parameter("use_vertex_wind_weight",
		_base_use_vertex_wind_weight or use_first_steps_breeze)
	var mesh := _effective_mesh()
	if mesh == null:
		return
	var palettes: Variant = mesh.get_meta("season_colors", {})
	if not palettes is Dictionary:
		palettes = {}
	var color_value: Variant = palettes.get(season, null)
	if color_value is Color:
		_foliage_material.set_shader_parameter("base_color", color_value)
	elif color_value is String:
		_foliage_material.set_shader_parameter("base_color", Color.html(color_value))
	var evergreen := bool(mesh.get_meta("evergreen", false))
	_foliage_material.set_shader_parameter("foliage_visible", season != "winter" or evergreen)
