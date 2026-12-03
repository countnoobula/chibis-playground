@tool
extends StaticBody3D
class_name ProceduralTree3D

## A reusable placed tree backed only by a native Godot mesh bake.
## The authoring generator is intentionally not part of the runtime dependency path.

const DEFAULT_TRUNK_RADIUS_M := 0.18
const DEFAULT_TRUNK_HEIGHT_M := 2.0
const FOLIAGE_SURFACE := 1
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


func _ready() -> void:
	_apply_baked_mesh()


## Set a repeatable wind strength for preview or gameplay tuning. Shader time drives motion.
func set_wind_preview(strength: float) -> void:
	wind_preview_strength = strength


func _effective_mesh() -> ArrayMesh:
	if birch_age_preview != "Use Baked Mesh":
		var preview_mesh: ArrayMesh = BIRCH_PREVIEW_MESHES.get(birch_age_preview)
		if preview_mesh != null:
			return preview_mesh
	return baked_mesh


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
	mesh_instance.mesh = active_mesh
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
	if baked_stage != null:
		stage = str(baked_stage)
	if collision and collision.shape is CylinderShape3D:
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
