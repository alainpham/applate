extends RigidBody3D

signal knocked_down

var fallen := false
var starting_transform: Transform3D
var reset_requested := false

func _ready() -> void:
	starting_transform = global_transform

func hit_by_snowball(direction: Vector3, _point: Vector3) -> void:
	if fallen or reset_requested:
		return
	fallen = true
	freeze = false
	sleeping = false
	# A high impact gives the whole board a visible toppling motion.
	apply_impulse(direction * 2.8, Vector3(0, 0.65, 0))
	apply_torque_impulse(Vector3.UP.cross(direction) * 1.4)
	knocked_down.emit()

func reset_target() -> void:
	reset_requested = true
	freeze = true
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	global_transform = starting_transform
	fallen = false
	# Clear the physics server's cached transform before rearming the target.
	call_deferred("finish_reset")

func finish_reset() -> void:
	reset_requested = false
