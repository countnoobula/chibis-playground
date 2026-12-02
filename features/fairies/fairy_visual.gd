class_name FairyVisual
extends Node3D
## Shared Pip-derived fairy appearance. This node owns presentation only; callers own
## movement, work state, and the authoritative moment when a cue should play.

const HOVER_CLIP: StringName = &"Anim_Pip_HoverWave"
const CELEBRATE_CLIP: StringName = &"Anim_Pip_Celebrate"
const RUNTIME_LIBRARY: StringName = &"fairy_runtime"
const HOVER_KEY: StringName = &"hover"
const CELEBRATE_KEY: StringName = &"celebrate"

## Optional per-character color treatment. Materials are made private before
## tinting so one fairy scene cannot alter Pip or another visitor.
@export var palette_tint := Color.WHITE

var _animation_player: AnimationPlayer
var _celebrate_active := false
var _skeleton: Skeleton3D


func _ready() -> void:
	if not palette_tint.is_equal_approx(Color.WHITE):
		_apply_palette_tint(self)
	_animation_player = _find_animation_player(self)
	_skeleton = _find_skeleton(self)
	if _animation_player == null:
		push_error("FairyVisual: imported Pip rig has no AnimationPlayer")
		return
	_install_private_animations()
	play_hover()


## Future villagers can send semantic work cues without owning clip names.
## All non-completion cues currently reuse the authored hover loop; Antigravity
## can map these cues to new work clips later without changing callers.
func play_behavior_cue(cue: StringName) -> void:
	match cue:
		&"delivered", &"celebrate":
			play_celebrate()
		&"idle", &"await_work", &"accepted", &"travel", &"traveling", &"working", &"carrying", &"delivering", &"rejected", &"cancelled":
			play_hover()
		_:
			push_warning("FairyVisual: unsupported behavior cue '%s'" % cue)


func play_hover() -> void:
	_celebrate_active = false
	if _animation_player == null or not _animation_player.has_animation(_runtime_clip(HOVER_KEY)):
		return
	_animation_player.play(_runtime_clip(HOVER_KEY))


func play_celebrate() -> void:
	if _animation_player == null or not _animation_player.has_animation(_runtime_clip(CELEBRATE_KEY)):
		return
	_celebrate_active = true
	_animation_player.play(_runtime_clip(CELEBRATE_KEY))


## Freeze the shared rig and fold its legs forward so the Lookout traveller
## reads as seated on the authored Trail Bench after its saved rest transition.
func set_resting_pose(resting: bool) -> void:
	_celebrate_active = false
	if _animation_player == null:
		return
	if not resting:
		_animation_player.stop()
		if _skeleton != null:
			_skeleton.reset_bone_poses()
		play_hover()
		return
	_animation_player.stop()
	_animation_player.seek(0.0, true)
	_animation_player.stop()
	if _skeleton == null:
		return
	_set_bone_rotation(&"body", Vector3.RIGHT, 0.18)
	_set_bone_rotation(&"head", Vector3.RIGHT, 0.12)
	_set_bone_rotation(&"arm_l", Vector3.RIGHT, -0.42)
	_set_bone_rotation(&"arm_r", Vector3.RIGHT, -0.42)
	_set_bone_rotation(&"leg_l", Vector3.RIGHT, -1.08)
	_set_bone_rotation(&"leg_r", Vector3.RIGHT, -1.08)


func _install_private_animations() -> void:
	var source := _animation_player.get_animation_library(&"")
	if source == null:
		push_error("FairyVisual: imported Pip animation library is missing")
		return
	var hover_source := _find_clip(source, HOVER_CLIP)
	var celebrate_source := _find_clip(source, CELEBRATE_CLIP)
	if hover_source == null or celebrate_source == null:
		push_error("FairyVisual: expected Pip hover and celebrate clips are missing")
		return
	var private_library := AnimationLibrary.new()
	var hover := hover_source.duplicate(true) as Animation
	hover.loop_mode = Animation.LOOP_LINEAR
	var celebrate := celebrate_source.duplicate(true) as Animation
	celebrate.loop_mode = Animation.LOOP_NONE
	private_library.add_animation(HOVER_KEY, hover)
	private_library.add_animation(CELEBRATE_KEY, celebrate)
	_animation_player.add_animation_library(RUNTIME_LIBRARY, private_library)
	_animation_player.animation_finished.connect(_on_animation_finished)


func _on_animation_finished(animation_name: StringName) -> void:
	if _celebrate_active and animation_name == _runtime_clip(CELEBRATE_KEY):
		play_hover()


func _runtime_clip(key: StringName) -> StringName:
	return StringName("%s/%s" % [RUNTIME_LIBRARY, key])


func _find_clip(library: AnimationLibrary, expected_name: StringName) -> Animation:
	if library.has_animation(expected_name):
		return library.get_animation(expected_name)
	for clip_name: StringName in library.get_animation_list():
		if String(clip_name).ends_with("/" + String(expected_name)):
			return library.get_animation(clip_name)
	return null


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null


func _set_bone_rotation(bone_name: StringName, axis: Vector3, angle: float) -> void:
	if _skeleton == null:
		return
	var bone_index := _skeleton.find_bone(bone_name)
	if bone_index < 0:
		return
	_skeleton.set_bone_pose_rotation(bone_index, Quaternion(axis, angle))


func _apply_palette_tint(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface in mesh_instance.mesh.get_surface_count():
				var source_material := mesh_instance.get_active_material(surface) as BaseMaterial3D
				if source_material == null:
					continue
				var private_material := source_material.duplicate() as BaseMaterial3D
				private_material.albedo_color *= palette_tint
				mesh_instance.set_surface_override_material(surface, private_material)
	for child in node.get_children():
		_apply_palette_tint(child)
