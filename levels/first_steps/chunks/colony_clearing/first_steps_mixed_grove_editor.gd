@tool
extends Node3D

## Supplies placement surfaces only when the authored grove is opened on its own.
## The unowned terrain instance is editor-only and is never packed with the grove.

const VALLEY_TERRAIN_SCENE := "res://levels/first_steps/terrain/creek_terrain.tscn"
const EDITOR_TERRAIN_CONTEXT_NAME := "ValleyTerrainEditorContext"


func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	call_deferred("_add_terrain_context")


func _add_terrain_context() -> void:
	if not Engine.is_editor_hint():
		return
	var scene_tree := get_tree()
	if scene_tree == null or scene_tree.edited_scene_root != self:
		return
	if get_node_or_null(EDITOR_TERRAIN_CONTEXT_NAME) != null:
		return

	var terrain_scene := load(VALLEY_TERRAIN_SCENE) as PackedScene
	if terrain_scene == null:
		push_warning("Could not load the Valley terrain context for the mixed grove editor scene.")
		return
	var terrain := terrain_scene.instantiate()
	terrain.name = EDITOR_TERRAIN_CONTEXT_NAME
	add_child(terrain)
	terrain.owner = null
	terrain.set_meta("_edit_lock_", true)
