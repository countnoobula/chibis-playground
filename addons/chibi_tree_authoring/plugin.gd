@tool
extends EditorPlugin

const INSPECTOR_PLUGIN_SCRIPT: Script = preload("res://addons/chibi_tree_authoring/procedural_tree_inspector_plugin.gd")

var _tree_inspector: EditorInspectorPlugin


func _enter_tree() -> void:
	_tree_inspector = INSPECTOR_PLUGIN_SCRIPT.new()
	_tree_inspector.setup(get_undo_redo())
	add_inspector_plugin(_tree_inspector)


func _exit_tree() -> void:
	if _tree_inspector != null:
		remove_inspector_plugin(_tree_inspector)
		_tree_inspector = null
