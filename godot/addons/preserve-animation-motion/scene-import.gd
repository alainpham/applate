@tool
extends EditorScenePostImportPlugin

func _pre_process(scene: Node) -> void:
	var subresources: Dictionary = get_option_value("_subresources")
	var nodes: Dictionary = subresources.get("nodes", {})
	_disable_optimization(scene, scene, nodes)
	subresources["nodes"] = nodes

func _disable_optimization(root: Node, node: Node, settings: Dictionary) -> void:
	if node is AnimationPlayer:
		var import_id: String = node.get_meta("import_id", "PATH:" + str(root.get_path_to(node)))
		var options: Dictionary = settings.get(import_id, {})
		options["optimizer/enabled"] = false
		settings[import_id] = options
	for child in node.get_children():
		_disable_optimization(root, child, settings)
