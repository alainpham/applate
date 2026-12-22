extends Node3D

func _ready() -> void:
	var stone := material(Color("a6b1a6"))
	var dark_stone := material(Color("657c76"))
	var sand := material(Color("b5ad90"))
	var wood := material(Color("a67449"))
	var leaf := material(Color("53de5aff"))
	box("NorthSouthPath", Vector3(0, 0.015, 0), Vector3(3.8, 0.03, 38), sand, false)
	box("EastWestPath", Vector3(0, 0.016, 0), Vector3(38, 0.03, 3.8), sand, false)
	for axis in [-1, 1]:
		box("Boundary", Vector3(axis * 19.5, 0.6, 0), Vector3(0.7, 1.2, 40), dark_stone)
		box("Boundary", Vector3(0, 0.6, axis * 19.5), Vector3(40, 1.2, 0.7), dark_stone)
	for x in [-18.5, 18.5]:
		for z in [-18.5, -6.0, 6.0, 18.5]:
			box("Pillar", Vector3(x, 1.0, z), Vector3(1.0, 2.0, 1.0), stone)
	for i in range(4):
		box("Step", Vector3(-7, (i + 1) * 0.2, -3 - i * 1.2), Vector3(3.5, (i + 1) * 0.4, 1.2), stone)
	for p in [Vector3(5, 0, -4), Vector3(6.5, 0, -4.5), Vector3(-5, 0, 7)]:
		box("Crate", p + Vector3(0, 0.6, 0), Vector3(1.2, 1.2, 1.2), wood)
		box("CrateBand", p + Vector3(0, 0.9, 0), Vector3(1.24, 0.12, 1.24), dark_stone, false)
	for p in [Vector3(-11, 0, -11), Vector3(10, 0, -10), Vector3(-12, 0, 10), Vector3(11, 0, 9)]:
		box("Planter", p + Vector3(0, 0.25, 0), Vector3(2.6, 0.5, 2.6), stone)
		box("Trunk", p + Vector3(0, 1.5, 0), Vector3(0.45, 2.5, 0.45), wood)
		var crown := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 1.9
		mesh.height = 3.4
		mesh.radial_segments = 7
		mesh.rings = 3
		mesh.material = leaf
		crown.mesh = mesh
		add_child(crown)
		crown.position = p + Vector3(0, 3.7, 0)
	make_hud()

func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.9
	return result

func box(label: String, center: Vector3, size: Vector3, surface: Material, solid: bool = true) -> void:
	var node: Node3D = StaticBody3D.new() if solid else Node3D.new()
	node.name = label
	add_child(node)
	node.position = center
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = surface
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	node.add_child(visual)
	if solid:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		collision.shape = shape
		node.add_child(collision)

func make_hud() -> void:
	var hud := CanvasLayer.new()
	add_child(hud)
	var panel := PanelContainer.new()
	panel.position = Vector2(24, 24)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.10, 0.12, 0.88)
	style.set_corner_radius_all(10)
	style.content_margin_left = 20
	style.content_margin_right = 20
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	hud.add_child(panel)
	var label := Label.new()
	label.text = "THE COURTYARD\nWASD / ZQSD / Arrows  ·  Move     C  ·  Roll\nMouse  ·  Look     Shift  ·  Walk     Space  ·  Jump\nLeft click  ·  Throw snowball     Wheel  ·  Zoom\nR  ·  Reset     Esc  ·  Release mouse\nClick to capture the mouse again"
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("e3ece7"))
	panel.add_child(label)
