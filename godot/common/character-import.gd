@tool
extends EditorScenePostImport

const BINDINGS := preload("res://common/materials/imphenzia-pixpal/material-bindings.gd")

# Kept for assets that already select this script in their Import settings.
# New assets are handled automatically by the project-wide editor plugin.
func _post_import(scene: Node) -> Object:
	BINDINGS.apply_to_scene(scene)
	return scene
