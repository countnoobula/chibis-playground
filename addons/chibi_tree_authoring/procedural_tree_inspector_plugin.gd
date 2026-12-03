@tool
extends EditorInspectorPlugin

const CONTROLS_SCRIPT: Script = preload("res://addons/chibi_tree_authoring/procedural_tree_controls.gd")

var _undo_redo: EditorUndoRedoManager


func setup(undo_redo: EditorUndoRedoManager) -> void:
	_undo_redo = undo_redo


func _can_handle(object: Object) -> bool:
	return object is ProceduralTree3D


func _parse_begin(object: Object) -> void:
	if not object is ProceduralTree3D:
		return
	var controls: VBoxContainer = CONTROLS_SCRIPT.new()
	controls.setup(object as ProceduralTree3D, _undo_redo)
	add_custom_control(controls)
