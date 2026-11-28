extends Node3D

const FootprintTrail := preload("res://features/runner/vfx/footprint_trail.gd")
const DIRT_PUFF := preload("res://features/runner/vfx/footstep_dirt_puff.tscn")
const GRASS_TUFTS := preload("res://features/runner/vfx/footstep_grass_tufts.tscn")

# Paint slots are authored in woodland_terrain_assets.tres.
const MEADOW_GRASS := 0
const WARM_PATH := 1
const CREEK_EARTH := 2
const GRASS_PRINT_DEPTH := 0.022
const DIRT_PRINT_DEPTH := 0.030

var _terrain: Terrain3D
var _trail: FootprintTrail
var _particles_enabled := true


func setup(runner: ParkourController, terrain: Terrain3D) -> void:
	_terrain = terrain
	_particles_enabled = DisplayServer.get_name() != "headless"
	_trail = FootprintTrail.new()
	_trail.name = "FootprintTrail"
	add_child(_trail)
	_trail.setup(_apply_footprints)
	runner.ground_footstep_planted.connect(_on_footstep)
	runner.ground_footsteps_reset.connect(_clear)


func _on_footstep(side: StringName, position: Vector3, normal: Vector3, forward: Vector3, support: Node3D, support_rid: RID) -> void:
	if support != _terrain and support_rid != _terrain.collision.get_rid():
		return
	var paint := _terrain.data.get_texture_id(position)
	if not paint.is_finite():
		return
	var surface := int(paint.y if paint.z >= 0.5 else paint.x)
	if surface != MEADOW_GRASS and surface != WARM_PATH and surface != CREEK_EARTH:
		return
	var grass := surface == MEADOW_GRASS
	_trail.stamp(position, forward, side, GRASS_PRINT_DEPTH if grass else DIRT_PRINT_DEPTH, grass)
	if _particles_enabled:
		var burst := (GRASS_TUFTS if grass else DIRT_PUFF).instantiate() as Node3D
		var basis := Basis(normal.cross(-forward), normal, -forward)
		burst.transform = global_transform.affine_inverse() * Transform3D(basis, position + normal * 0.025)
		add_child(burst)


func _apply_footprints(count: int, poses: PackedVector4Array, styles: PackedVector4Array) -> void:
	var material_rid := _terrain.material.get_material_rid()
	RenderingServer.material_set_param(material_rid, &"footprint_count", count)
	if count > 0:
		RenderingServer.material_set_param(material_rid, &"footprint_pose", poses)
		RenderingServer.material_set_param(material_rid, &"footprint_style", styles)


func _clear() -> void:
	_trail.clear()
	for child in get_children():
		if child is GPUParticles3D:
			child.hide()
			child.queue_free()
