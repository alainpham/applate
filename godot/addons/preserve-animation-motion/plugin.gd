@tool
extends EditorPlugin

const IMPORT_PLUGIN := preload("res://addons/preserve-animation-motion/scene-import.gd")
var scene_import: EditorScenePostImportPlugin

func _enter_tree() -> void:
	scene_import = IMPORT_PLUGIN.new()
	add_scene_post_import_plugin(scene_import)

func _exit_tree() -> void:
	remove_scene_post_import_plugin(scene_import)
	scene_import = null
