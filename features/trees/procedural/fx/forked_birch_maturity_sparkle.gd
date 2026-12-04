extends Node3D
class_name ForkedBirchMaturitySparkle

signal finished

const GOLD := Color(1.0, 0.78, 0.3)
const EMISSION_GOLD := Color(1.0, 0.58, 0.12)
const MIN_FALL_SECONDS := 2.45
const MAX_FALL_SECONDS := 2.9

@export_range(0.0, 1.0, 0.01) var stagger_seconds := 0.18
@export_range(-0.25, 0.5, 0.01) var grass_y := 0.04

## Offline-sampled vertices from the mature Forked Birch foliage surface.
## Keeping these in the scene avoids geometry readback when maturity is reached.
@export var mature_foliage_points: PackedVector3Array = PackedVector3Array()

var active_glint_count := 0
var total_duration_seconds: float:
	get:
		return stagger_seconds + MAX_FALL_SECONDS

var _elapsed := 0.0
var _glints: Array[Dictionary] = []
var _finished := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_create_glints()
	_update_glints(0.0)


func _process(delta: float) -> void:
	if _finished:
		return
	_elapsed += maxf(delta, 0.0)
	_update_glints(_elapsed)


func _create_glints() -> void:
	if mature_foliage_points.is_empty():
		return
	var sphere := SphereMesh.new()
	sphere.radius = 0.055
	sphere.height = 0.11
	sphere.radial_segments = 6
	sphere.rings = 3
	var base_material := StandardMaterial3D.new()
	base_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	base_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	base_material.albedo_color = GOLD
	base_material.emission_enabled = true
	base_material.emission = EMISSION_GOLD
	base_material.emission_energy_multiplier = 2.7
	for index in range(mature_foliage_points.size()):
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = "GoldGlint%02d" % index
		mesh_instance.mesh = sphere
		mesh_instance.position = mature_foliage_points[index]
		mesh_instance.visible = false
		var material := base_material.duplicate() as StandardMaterial3D
		mesh_instance.material_override = material
		var size := 0.9 + float(index % 5) * 0.08
		if index % 4 == 0:
			size *= 1.12
			material.emission_energy_multiplier = 3.6
		mesh_instance.scale = Vector3.ONE * size
		add_child(mesh_instance)
		var angle := float(index) * 2.399963229728653
		var drift_distance := 0.16 + float((index * 3) % 5) * 0.055
		var drift := Vector3(cos(angle), 0.0, sin(angle)) * drift_distance
		var start: Vector3 = mature_foliage_points[index]
		var landing_y := _resolve_ground_y(start, drift)
		_glints.append({
			"node": mesh_instance,
			"material": material,
			"start": start,
			"drift": drift,
			"landing_y": landing_y,
			"delay": stagger_seconds * float(index) / float(maxi(1, mature_foliage_points.size() - 1)),
			"duration": lerpf(MIN_FALL_SECONDS, MAX_FALL_SECONDS, float((index * 5) % 7) / 6.0),
			"size": size,
			"rotation": angle,
		})


func _resolve_ground_y(start: Vector3, drift: Vector3) -> float:
	var tree := get_parent() as ProceduralTree3D
	if tree == null or not tree.is_inside_tree():
		return grass_y
	var landing_local := Vector3(start.x + drift.x, grass_y, start.z + drift.z)
	var target := global_transform * landing_local
	var ray := PhysicsRayQueryParameters3D.create(
		target + Vector3.UP * 20.0,
		target - Vector3.UP * 20.0,
		0xFFFFFFFF)
	ray.exclude = [tree.get_rid()]
	var world := get_world_3d()
	if world == null:
		return grass_y
	var result := world.direct_space_state.intersect_ray(ray)
	if result.has("position"):
		return to_local(result.position).y + grass_y
	return grass_y


func _update_glints(elapsed: float) -> void:
	active_glint_count = 0
	for state: Dictionary in _glints:
		var mesh_instance := state.node as MeshInstance3D
		var local_elapsed := elapsed - float(state.delay)
		var duration := float(state.duration)
		if local_elapsed < 0.0 or local_elapsed >= duration:
			mesh_instance.visible = false
			continue
		active_glint_count += 1
		mesh_instance.visible = true
		var t := clampf(local_elapsed / duration, 0.0, 1.0)
		var fall := t * t * (3.0 - 2.0 * t)
		var sideways := t * t * (2.0 - t)
		var start: Vector3 = state.start
		var drift: Vector3 = state.drift
		var landing_y := float(state.landing_y)
		mesh_instance.position = Vector3(
			start.x + drift.x * sideways,
			lerpf(start.y, landing_y, fall),
			start.z + drift.z * sideways)
		mesh_instance.rotation.z = sin(t * TAU + float(state.rotation)) * 0.32
		var fade := 1.0
		if t > 0.82:
			var fade_t := clampf((t - 0.82) / 0.18, 0.0, 1.0)
			fade = 1.0 - fade_t * fade_t * (3.0 - 2.0 * fade_t)
		var twinkle := 0.82 + 0.18 * (0.5 + 0.5 * sin(TAU * (t * 2.1 + float(state.rotation))))
		var color := GOLD
		color.a = fade * twinkle
		var material := state.material as StandardMaterial3D
		material.albedo_color = color
		material.emission = EMISSION_GOLD * twinkle
		mesh_instance.scale = Vector3.ONE * float(state.size) * (1.0 - 0.16 * t) * twinkle
	if elapsed >= total_duration_seconds and not _finished:
		_finished = true
		active_glint_count = 0
		finished.emit()
		queue_free()
