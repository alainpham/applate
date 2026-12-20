@tool
extends EditorScenePostImportPlugin

const BINDINGS := preload("res://common/materials/imphenzia-pixpal/material-bindings.gd")

func _post_process(scene: Node) -> void:
	BINDINGS.apply_to_scene(scene)
