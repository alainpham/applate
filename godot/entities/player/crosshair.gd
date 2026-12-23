extends Control

const OUTLINE := Color(0.04, 0.1, 0.16, 0.85)

var aiming := false

func _ready() -> void:
	resized.connect(queue_redraw)

func set_aiming(active: bool) -> void:
	aiming = active
	queue_redraw()

func _draw() -> void:
	var viewport_scale := minf(size.x, size.y) / 720.0
	var center := size * 0.5
	var reach := (13.0 if aiming else 10.0) * viewport_scale
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(center - axis * reach, center + axis * reach, OUTLINE, 5.0 * viewport_scale, true)
	for axis in [Vector2.RIGHT, Vector2.DOWN]:
		draw_line(center - axis * reach, center + axis * reach, Color.WHITE, 2.0 * viewport_scale, true)
