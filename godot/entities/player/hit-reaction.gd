extends SkeletonModifier3D

const RECOVERY_SPEED := 14.0
const MAX_ROTATION := 0.65
const MAX_DISPLACEMENT := 0.08
const PART_STRENGTH := {
	"Head": 1.0,
	"Pelvis": 0.35,
	"Spine1": 0.65,
	"Spine2": 0.6,
	"Shoulder.L": 0.7,
	"Shoulder.R": 0.7,
	"UpperArm.L": 0.9,
	"UpperArm.R": 0.9,
	"LowerArm.L": 0.85,
	"LowerArm.R": 0.85,
	"Hand.L": 0.7,
	"Hand.R": 0.7,
	"UpperLeg.L": 0.4,
	"UpperLeg.R": 0.4,
	"LowerLeg.L": 0.35,
	"LowerLeg.R": 0.35,
	"Foot.L": 0.25,
	"Foot.R": 0.25,
}

class Reaction:
	var rotation := Vector3.ZERO
	var angular_velocity := Vector3.ZERO
	var displacement := Vector3.ZERO
	var velocity := Vector3.ZERO

var _reactions: Dictionary[int, Reaction] = {}

func react(body_part: StringName, direction: Vector3, point: Vector3) -> void:
	if not direction.is_finite() or not point.is_finite() or direction.is_zero_approx():
		return
	var skeleton := get_skeleton()
	if not skeleton or not PART_STRENGTH.has(String(body_part)):
		return
	# Keep pelvis impacts in the torso so the movement root stays planted.
	var bone := skeleton.find_bone("Spine1" if body_part == &"Pelvis" else String(body_part))
	if bone < 0:
		return
	var incoming := direction.normalized()
	var joint := skeleton.to_global(skeleton.get_bone_global_pose(bone).origin)
	var lever := (point - joint).limit_length(0.35)
	var torque := lever.cross(incoming)
	var strength: float = PART_STRENGTH[String(body_part)]
	var reaction := _reactions.get_or_add(bone, Reaction.new()) as Reaction
	# Keep hits close to a joint visibly reactive while preserving their twist direction.
	var angular_impulse := torque.normalized() * maxf(torque.length(), 0.24) * 64.0 * strength
	reaction.angular_velocity = (reaction.angular_velocity + angular_impulse).limit_length(24.0)
	reaction.velocity = (reaction.velocity + incoming * 1.8 * strength).limit_length(2.5)

func clear_reactions() -> void:
	_reactions.clear()

func _process_modification_with_delta(delta: float) -> void:
	var skeleton := get_skeleton()
	var decay := exp(-RECOVERY_SPEED * delta)
	for bone: int in _reactions.keys():
		var reaction := _reactions[bone]
		# The analytic damped spring stays stable across varying frame rates.
		var angular_step := (reaction.angular_velocity + reaction.rotation * RECOVERY_SPEED) * delta
		reaction.rotation = ((reaction.rotation + angular_step) * decay).limit_length(MAX_ROTATION)
		reaction.angular_velocity = (reaction.angular_velocity - angular_step * RECOVERY_SPEED) * decay
		var linear_step := (reaction.velocity + reaction.displacement * RECOVERY_SPEED) * delta
		reaction.displacement = ((reaction.displacement + linear_step) * decay).limit_length(MAX_DISPLACEMENT)
		reaction.velocity = (reaction.velocity - linear_step * RECOVERY_SPEED) * decay
		if reaction.rotation.length() + reaction.displacement.length() < 0.0001 and reaction.angular_velocity.length() + reaction.velocity.length() < 0.002:
			_reactions.erase(bone)
			continue

		# Store forces in world space so turning or rolling preserves the impact direction.
		var parent_basis := skeleton.global_basis
		var parent := skeleton.get_bone_parent(bone)
		if parent >= 0:
			parent_basis *= skeleton.get_bone_global_pose(parent).basis
		var inverse_parent := parent_basis.inverse()
		var local_rotation := inverse_parent.orthonormalized() * reaction.rotation
		var angle := local_rotation.length()
		if angle > 0.000001:
			var flinch := Quaternion(local_rotation / angle, angle)
			skeleton.set_bone_pose_rotation(bone, (flinch * skeleton.get_bone_pose_rotation(bone)).normalized())
		skeleton.set_bone_pose_position(bone, skeleton.get_bone_pose_position(bone) + inverse_parent * reaction.displacement)
