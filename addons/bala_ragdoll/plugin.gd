@tool
extends EditorPlugin

var _inspector: EditorInspectorPlugin


func _enter_tree() -> void:
	_inspector = preload("res://addons/bala_ragdoll/editor/inspector_plugin.gd").new()
	_inspector.undo_redo = get_undo_redo()
	add_inspector_plugin(_inspector)


func _exit_tree() -> void:
	if _inspector:
		remove_inspector_plugin(_inspector)
		_inspector = null
