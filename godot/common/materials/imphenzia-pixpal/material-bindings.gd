@tool
extends RefCounted

const MATERIAL_PATH := "res://common/materials/imphenzia-pixpal/imphenzia-pixpal.tres"

# Blender adds .001, .002, etc. when materials are duplicated. Accept those
# variants, but leave unrelated materials and their import settings alone.
static func is_palette(material: Material) -> bool:
	if material == null:
		return false
	var name := material.resource_name.get_slice(".", 0).to_lower()
	name = name.replace("_", "").replace("-", "").replace(" ", "")
	return name in ["imphenziapixpal", "imphenziapixelpal"]

static func apply_to_scene(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		if is_palette(node.material_override):
			node.material_override = load(MATERIAL_PATH)
		for surface in range(node.mesh.get_surface_count()):
			if is_palette(node.mesh.surface_get_material(surface)):
				# Replace the embedded material itself so it is not saved as a copy.
				node.mesh.surface_set_material(surface, load(MATERIAL_PATH))
			if is_palette(node.get_surface_override_material(surface)):
				node.set_surface_override_material(surface, load(MATERIAL_PATH))
	for child in node.get_children():
		apply_to_scene(child)
