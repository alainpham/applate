extends StaticBody3D

@export var body_part: StringName

func hit_by_snowball(direction: Vector3, point: Vector3) -> void:
	owner.emit_signal("snowball_hit", body_part, direction, point)
