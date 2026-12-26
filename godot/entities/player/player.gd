extends CharacterBody3D

signal snowball_hit(body_part: StringName, direction: Vector3, point: Vector3)

const SNOWBALL := preload("res://entities/snowball/snowball.tscn")
const THROW_DELAY := 0.38
const THROW_RELEASE_DELAY := 0.25
const POST_ROLL_THROW_WINDOW := 0.2
const THROW_ARM_BONES := ["Shoulder.L", "UpperArm.L", "LowerArm.L", "Hand.L", "Shoulder.R", "UpperArm.R", "LowerArm.R", "Hand.R"]
const THROW_BODY_BONES := ["Spine1", "Spine2", "Head"]
const MIN_CAMERA_PITCH := -1.05
const MAX_CAMERA_PITCH := 0.15
const CAMERA_RETURN_DELAY := 0.08
const CAMERA_RETURN_RESPONSE := 10.0
const CAMERA_DISTANCE_EPSILON := 0.005
const TOUCH_AIM_RESPONSE := 28.0
const TOUCH_STEERING_RESPONSE := 15.0
const THROW_AIM_SENSITIVITY_MULTIPLIER := 0.55

enum JumpPhase { NONE, TAKEOFF, AIRBORNE, RECOVERY }

@export var walk_speed: float = 3.2
@export var run_speed: float = 5.8
@export_range(0.1, 10.0, 0.1, "or_greater") var crouch_speed := 1.8
@export var jump_speed: float = 4.0
@export_range(0.1, 100.0, 0.1, "or_greater") var throw_speed := 24.0
@export var acceleration: float = 20.0
@export var turn_speed: float = 30.0
@export var mouse_sensitivity: float = 0.003
@export var touch_sensitivity: float = 0.0045

@onready var model: Node3D = $Visual
@onready var snowball_hitboxes := $Visual/Character/Armature/Skeleton3D.find_children("*", "StaticBody3D", true, false)
@onready var character_skeleton: Skeleton3D = $Visual/Character/Armature/Skeleton3D
@onready var helmet_mesh: MeshInstance3D = $Visual/Character/Armature/Skeleton3D/Helmet
@onready var pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera_collision_limit: Marker3D = $CameraPivot/SpringArm3D/CollisionLimit
@onready var camera: Camera3D = $CameraPivot/Camera3D
@onready var touch_controls: PlayerTouchControls = $HUD/Controls
var animation_player: AnimationPlayer
var spawn_position: Vector3
var respawn_pending := false
var animation_tree: AnimationTree
var jump_animation_active := false
var jump_phase := JumpPhase.NONE
var jump_phase_elapsed := 0.0
var jump_start_duration: float
var jump_land_duration: float
var jump_playback: AnimationNodeStateMachinePlayback
var roll_direction := Vector3.ZERO
var roll_input_strength := 1.0
var roll_elapsed := 0.0
var roll_duration: float
var throw_cooldown := 0.0
var throw_requested := false
var throw_release_remaining := -1.0
var post_roll_throw_remaining := 0.0
var throw_overlaps_roll := false
var touch_jump_pending := false
var touch_roll_pending := false
var touch_aim_target := Vector2.ZERO
var touch_aim_pending := false
var touch_movement_yaw := 0.0
var touch_stick_was_active := false
var camera_distance := -1.0
var camera_return_remaining := 0.0

func _ready() -> void:
	var selected := PlayerOutfit.get_selected()
	for outfit in PlayerOutfit.MESH_NAMES:
		var mesh := character_skeleton.get_node(PlayerOutfit.MESH_NAMES[outfit]) as MeshInstance3D
		mesh.visible = outfit == selected
	helmet_mesh.visible = selected == PlayerOutfit.FOREMAN
	spawn_position = global_position
	touch_movement_yaw = pivot.rotation.y
	spring_arm.add_excluded_object(get_rid())
	animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player:
		for clip in ["Idle", "Walk", "Run", "CrouchWalk"]:
			if animation_player.has_animation(clip):
				animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_setup_animation_tree()
	# Browsers require a user gesture before granting pointer lock.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if OS.has_feature("web") or touch_controls.visible else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if touch_controls.visible and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
				_request_throw()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = maxf(2.0, spring_arm.spring_length - 0.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = minf(8.0, spring_arm.spring_length + 0.4)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		touch_aim_pending = false
		_aim_camera(event.relative * mouse_sensitivity)
	if event.is_action_pressed("reset_player"):
		respawn()

func _aim_camera(offset: Vector2) -> void:
	pivot.rotation.y -= offset.x
	spring_arm.rotation.x = clampf(spring_arm.rotation.x - offset.y, MIN_CAMERA_PITCH, MAX_CAMERA_PITCH)

func _on_touch_aim_dragged(relative: Vector2) -> void:
	if not touch_aim_pending:
		touch_aim_target = Vector2(pivot.rotation.y, spring_arm.rotation.x)
	var gain := THROW_AIM_SENSITIVITY_MULTIPLIER if touch_controls.is_aiming_throw() else 1.0
	touch_aim_target -= relative * touch_sensitivity * gain
	touch_aim_target.x = wrapf(touch_aim_target.x, -PI, PI)
	touch_aim_target.y = clampf(touch_aim_target.y, MIN_CAMERA_PITCH, MAX_CAMERA_PITCH)
	touch_aim_pending = true

func _process(delta: float) -> void:
	if touch_aim_pending:
		var yaw_difference := angle_difference(pivot.rotation.y, touch_aim_target.x)
		var pitch_difference := touch_aim_target.y - spring_arm.rotation.x
		var blend := 1.0 - exp(-TOUCH_AIM_RESPONSE * delta)
		if maxf(absf(yaw_difference), absf(pitch_difference)) < 0.0005:
			blend = 1.0
			touch_aim_pending = false
		_aim_camera(-Vector2(yaw_difference, pitch_difference) * blend)
	_update_camera_distance(delta)

func _update_camera_distance(delta: float) -> void:
	var clear_distance := maxf(0.0, camera_collision_limit.position.z)
	if camera_distance < 0.0:
		camera_distance = clear_distance
	elif clear_distance < camera_distance:
		# Retract as soon as the spring arm hits something.
		if camera_distance - clear_distance > CAMERA_DISTANCE_EPSILON:
			camera_return_remaining = CAMERA_RETURN_DELAY
		camera_distance = clear_distance
	elif clear_distance > camera_distance:
		if camera_return_remaining > 0.0:
			camera_return_remaining = maxf(0.0, camera_return_remaining - delta)
		else:
			camera_distance = lerpf(camera_distance, clear_distance, 1.0 - exp(-CAMERA_RETURN_RESPONSE * delta))
			if clear_distance - camera_distance < CAMERA_DISTANCE_EPSILON:
				camera_distance = clear_distance
	# The arm moves the probe. Apply the smoothed distance to the rendered camera.
	camera.transform = spring_arm.transform.translated_local(Vector3.BACK * camera_distance)

func _on_touch_jump_requested() -> void:
	touch_jump_pending = true

func _on_touch_roll_requested() -> void:
	touch_roll_pending = true

func _request_throw() -> void:
	throw_requested = true

func _physics_process(delta: float) -> void:
	var jump_pressed := Input.is_action_just_pressed("jump") or touch_jump_pending
	var roll_pressed := Input.is_action_just_pressed("roll") or touch_roll_pending
	touch_jump_pending = false
	touch_roll_pending = false
	if global_position.y < -10.0:
		respawn()
		return
	if respawn_pending:
		# Refresh floor contact after teleporting before choosing a jump state.
		move_and_slide()
		respawn_pending = false
		return
	_update_throw(delta)
	if not is_on_floor():
		velocity += get_gravity() * delta
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var using_stick := input.is_zero_approx() and not touch_controls.movement.is_zero_approx()
	var movement_basis := pivot.basis
	if using_stick:
		input = touch_controls.movement
		if not touch_stick_was_active:
			touch_movement_yaw = pivot.rotation.y
		elif not touch_controls.is_aiming_throw():
			# Ease back toward camera-relative steering after an aimed throw.
			touch_movement_yaw = lerp_angle(touch_movement_yaw, pivot.rotation.y, 1.0 - exp(-TOUCH_STEERING_RESPONSE * delta))
		movement_basis = Basis(Vector3.UP, touch_movement_yaw)
	touch_stick_was_active = using_stick
	var direction := movement_basis * Vector3(input.x, 0.0, input.y)
	direction.y = 0.0
	if roll_pressed and is_on_floor() and not jump_animation_active and not is_rolling():
		_start_roll(direction, input.length() if using_stick else 1.0)
	if is_rolling():
		_advance_roll(delta)
		return
	if jump_phase == JumpPhase.TAKEOFF:
		jump_phase_elapsed += delta
		if not is_on_floor():
			_set_jump_phase(JumpPhase.AIRBORNE)
		elif jump_phase_elapsed >= jump_start_duration or is_equal_approx(jump_phase_elapsed, jump_start_duration):
			velocity.y = jump_speed
			_set_jump_phase(JumpPhase.AIRBORNE)
	elif jump_phase == JumpPhase.RECOVERY:
		jump_phase_elapsed += delta
		if jump_phase_elapsed >= jump_land_duration:
			jump_animation_active = false
			jump_phase = JumpPhase.NONE
	if is_on_floor() and jump_phase != JumpPhase.TAKEOFF and jump_pressed:
		_start_jump_animation()
	var was_on_floor := is_on_floor()
	var crouching := was_on_floor and jump_phase == JumpPhase.NONE and (
		Input.is_action_pressed("crouch") or touch_controls.crouch_enabled
	)
	_move_horizontal(direction, delta, crouching)
	if is_on_floor() and not was_on_floor:
		_set_jump_phase(JumpPhase.RECOVERY)
	elif not is_on_floor() and jump_phase != JumpPhase.AIRBORNE:
		_set_jump_phase(JumpPhase.AIRBORNE)
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if direction.length_squared() > 0.01:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-turn_speed * delta))
	if animation_tree:
		var jump_blend: float = animation_tree.get("parameters/Airborne/blend_amount")
		animation_tree.set("parameters/Airborne/blend_amount", move_toward(jump_blend, 1.0 if jump_animation_active else 0.0, delta / (0.05 if jump_animation_active else 0.12)))
		_update_movement_animation(horizontal_speed, delta, crouching and is_on_floor())

func _move_horizontal(direction: Vector3, delta: float, crouching := false) -> void:
	var speed := walk_speed if Input.is_action_pressed("walk") else run_speed
	if crouching:
		speed = crouch_speed
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	# Smooth the speed independently so old sideways velocity cannot delay steering.
	var target_speed := minf(direction.length(), 1.0) * speed
	var horizontal_speed := move_toward(horizontal.length(), target_speed, acceleration * delta)
	var heading := direction.normalized() if not direction.is_zero_approx() else horizontal.normalized()
	velocity.x = heading.x * horizontal_speed
	velocity.z = heading.z * horizontal_speed
	move_and_slide()

func _update_movement_animation(horizontal_speed: float, delta: float, crouching := false) -> void:
	var moving := horizontal_speed > 0.15 and is_on_floor()
	var blend: float = animation_tree.get("parameters/Movement/blend_amount")
	var movement_blend := move_toward(blend, 1.0 if moving else 0.0, delta / 0.18)
	animation_tree.set("parameters/Movement/blend_amount", movement_blend)
	animation_tree.set("parameters/CrouchMovement/blend_amount", movement_blend)
	var crouch_blend: float = animation_tree.get("parameters/Crouch/blend_amount")
	animation_tree.set("parameters/Crouch/blend_amount", move_toward(crouch_blend, 1.0 if crouching else 0.0, delta / 0.15))
	var run_blend := clampf((horizontal_speed - walk_speed) / maxf(run_speed - walk_speed, 0.001), 0.0, 1.0)
	animation_tree.set("parameters/Gait/blend_amount", run_blend)
	animation_tree.set("parameters/WalkSpeed/scale", clampf(horizontal_speed / walk_speed, 0.7, 1.8))
	animation_tree.set("parameters/RunSpeed/scale", clampf(horizontal_speed / run_speed, 0.7, 1.8))
	animation_tree.set("parameters/CrouchSpeed/scale", clampf(horizontal_speed / crouch_speed, 0.6, 1.5))

func is_rolling() -> bool:
	return roll_direction != Vector3.ZERO

func _start_roll(direction: Vector3, input_strength: float) -> void:
	if not animation_tree or animation_tree.get("parameters/ThrowLayer/active"):
		return
	if animation_tree.get("parameters/ThrowLayer/request") == AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE:
		return
	roll_direction = direction.normalized() if not direction.is_zero_approx() else -model.basis.z
	roll_input_strength = input_strength
	model.rotation.y = atan2(-roll_direction.x, -roll_direction.z)
	roll_elapsed = 0.0
	post_roll_throw_remaining = 0.0
	animation_tree.set("parameters/RollLayer/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _advance_roll(delta: float) -> void:
	# Keep normal locomotion speed, acceleration, and collisions throughout the roll.
	_move_horizontal(roll_direction * roll_input_strength, delta)
	_update_movement_animation(Vector2(velocity.x, velocity.z).length(), delta)
	if roll_elapsed >= roll_duration or is_equal_approx(roll_elapsed, roll_duration):
		roll_direction = Vector3.ZERO
		post_roll_throw_remaining = POST_ROLL_THROW_WINDOW
		if throw_overlaps_roll:
			throw_overlaps_roll = false
			_set_throw_filter(false)
	roll_elapsed = minf(roll_elapsed + delta, roll_duration)

func respawn() -> void:
	reset_throw()
	$Visual/Character/Armature/Skeleton3D/HitReaction.clear_reactions()
	global_position = spawn_position
	respawn_pending = true
	camera_distance = -1.0
	camera_return_remaining = 0.0
	velocity = Vector3.ZERO
	jump_animation_active = false
	jump_phase = JumpPhase.NONE
	jump_phase_elapsed = 0.0
	roll_direction = Vector3.ZERO
	if animation_tree:
		animation_tree.set("parameters/RollLayer/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		animation_tree.set("parameters/Airborne/blend_amount", 0.0)
		jump_playback.start("JumpAir", true)

func _setup_animation_tree() -> void:
	var graph := AnimationNodeBlendTree.new()
	for clip in ["Idle", "Walk", "Run", "CrouchIdle", "CrouchWalk", "Throw", "Roll"]:
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node(clip, node)
	var walk_scale := AnimationNodeTimeScale.new()
	graph.add_node("WalkSpeed", walk_scale)
	graph.connect_node("WalkSpeed", 0, "Walk")
	graph.add_node("RunSpeed", AnimationNodeTimeScale.new())
	graph.connect_node("RunSpeed", 0, "Run")
	graph.add_node("Gait", AnimationNodeBlend2.new())
	graph.connect_node("Gait", 0, "WalkSpeed")
	graph.connect_node("Gait", 1, "RunSpeed")
	graph.add_node("Movement", AnimationNodeBlend2.new())
	graph.connect_node("Movement", 0, "Idle")
	graph.connect_node("Movement", 1, "Gait")
	graph.add_node("CrouchSpeed", AnimationNodeTimeScale.new())
	graph.connect_node("CrouchSpeed", 0, "CrouchWalk")
	graph.add_node("CrouchMovement", AnimationNodeBlend2.new())
	graph.connect_node("CrouchMovement", 0, "CrouchIdle")
	graph.connect_node("CrouchMovement", 1, "CrouchSpeed")
	graph.add_node("Crouch", AnimationNodeBlend2.new())
	graph.connect_node("Crouch", 0, "Movement")
	graph.connect_node("Crouch", 1, "CrouchMovement")
	var jump_states := AnimationNodeStateMachine.new()
	for clip in ["JumpStart", "JumpAir", "JumpLand"]:
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		jump_states.add_node(clip, node)
		animation_player.get_animation(clip).loop_mode = Animation.LOOP_NONE
	for pair in [["JumpStart", "JumpAir"], ["JumpAir", "JumpLand"], ["JumpLand", "JumpStart"], ["JumpLand", "JumpAir"]]:
		var transition := AnimationNodeStateMachineTransition.new()
		# Reach the impact pose quickly enough for the four-frame landing.
		transition.xfade_time = 0.015 if pair[1] == "JumpLand" else 0.05
		jump_states.add_transition(pair[0], pair[1], transition)
	jump_start_duration = animation_player.get_animation("JumpStart").length
	jump_land_duration = animation_player.get_animation("JumpLand").length
	graph.add_node("Jump", jump_states)
	graph.add_node("Airborne", AnimationNodeBlend2.new())
	graph.connect_node("Airborne", 0, "Crouch")
	graph.connect_node("Airborne", 1, "Jump")
	var throw_layer := AnimationNodeOneShot.new()
	throw_layer.fadein_time = 0.06
	throw_layer.fadeout_time = 0.15
	throw_layer.filter_enabled = true
	# Only the spine and its children participate, leaving locomotion in control of the pelvis and legs.
	var upper_body := THROW_ARM_BONES + THROW_BODY_BONES
	var throw_clip := animation_player.get_animation("Throw")
	throw_clip.loop_mode = Animation.LOOP_NONE
	for track in throw_clip.get_track_count():
		var path := throw_clip.track_get_path(track)
		if path.get_subname_count() > 0 and String(path.get_subname(0)) in upper_body:
			throw_layer.set_filter_path(path, true)
	graph.add_node("ThrowLayer", throw_layer)
	graph.add_node("ThrowSpeed", AnimationNodeTimeScale.new())
	graph.connect_node("ThrowSpeed", 0, "Throw")
	graph.connect_node("ThrowLayer", 1, "ThrowSpeed")
	var roll_clip := animation_player.get_animation("Roll")
	roll_clip.loop_mode = Animation.LOOP_NONE
	roll_duration = roll_clip.length
	var roll_layer := AnimationNodeOneShot.new()
	roll_layer.fadein_time = 0.08
	roll_layer.fadeout_time = 0.12
	graph.add_node("RollLayer", roll_layer)
	graph.connect_node("RollLayer", 0, "Airborne")
	graph.connect_node("RollLayer", 1, "Roll")
	# The masked throw has priority over the roll's outgoing upper-body pose.
	graph.connect_node("ThrowLayer", 0, "RollLayer")
	graph.connect_node("output", 0, "ThrowLayer")
	animation_tree = AnimationTree.new()
	animation_tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	animation_tree.tree_root = graph
	add_child(animation_tree)
	animation_tree.anim_player = animation_tree.get_path_to(animation_player)
	animation_tree.active = true
	jump_playback = animation_tree.get("parameters/Jump/playback")
	jump_playback.start("JumpAir")

func _update_throw(delta: float) -> void:
	post_roll_throw_remaining = maxf(0.0, post_roll_throw_remaining - delta)
	throw_cooldown = maxf(0.0, throw_cooldown - delta)
	if throw_release_remaining >= 0.0:
		throw_release_remaining -= delta
		if throw_release_remaining <= 0.0 or is_zero_approx(throw_release_remaining):
			throw_release_remaining = -1.0
			_spawn_snowball()
	if throw_requested:
		# Prepare the arms during recovery so release coincides with standing up.
		if is_rolling() and roll_duration - roll_elapsed > THROW_RELEASE_DELAY:
			return
		throw_requested = false
		throw_snowball()

func throw_snowball() -> bool:
	if throw_cooldown > 0.0 or not animation_tree:
		return false
	var during_roll := is_rolling()
	if during_roll and roll_duration - roll_elapsed > THROW_RELEASE_DELAY:
		return false
	throw_cooldown = THROW_DELAY
	var after_roll := during_roll or post_roll_throw_remaining > 0.0
	post_roll_throw_remaining = 0.0
	# Late clicks accelerate the complete wind-up rather than skipping its poses.
	var release_delay := THROW_RELEASE_DELAY
	if during_roll:
		release_delay = maxf(roll_duration - roll_elapsed, 1.0 / Engine.physics_ticks_per_second)
	throw_release_remaining = release_delay
	animation_tree.set("parameters/ThrowSpeed/scale", THROW_RELEASE_DELAY / release_delay)
	throw_overlaps_roll = during_roll
	_set_throw_filter(during_roll)
	var throw_layer := animation_tree.tree_root.get_node("ThrowLayer") as AnimationNodeOneShot
	throw_layer.fadein_time = 0.01 if after_roll else 0.06
	throw_layer.fadeout_time = 0.08 if after_roll else 0.15
	animation_tree.set("parameters/ThrowLayer/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if after_roll and not during_roll:
		animation_tree.set("parameters/RollLayer/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	if not during_roll:
		_face_throw(camera.project_ray_normal(get_viewport().get_visible_rect().size * 0.5))
	return true

func _set_throw_filter(arms_only: bool) -> void:
	var layer := animation_tree.tree_root.get_node("ThrowLayer") as AnimationNodeOneShot
	var clip := animation_player.get_animation("Throw")
	for track in clip.get_track_count():
		var path := clip.track_get_path(track)
		if path.get_subname_count() > 0:
			var bone := String(path.get_subname(0))
			layer.set_filter_path(path, bone in THROW_ARM_BONES or (not arms_only and bone in THROW_BODY_BONES))

func _face_throw(direction: Vector3) -> void:
	var facing := Vector3(direction.x, 0.0, direction.z)
	if not facing.is_zero_approx():
		model.rotation.y = atan2(-facing.x, -facing.z)

func _spawn_snowball() -> CharacterBody3D:
	var screen_center := get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(screen_center)
	var direction := camera.project_ray_normal(screen_center)
	var excluded: Array[RID] = [get_rid()]
	for hitbox: StaticBody3D in snowball_hitboxes:
		excluded.append(hitbox.get_rid())
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 70.0, 5, excluded)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var aim_point: Vector3 = hit.position if not hit.is_empty() else origin + direction * 35.0
	var ball := SNOWBALL.instantiate() as CharacterBody3D
	get_parent().add_child(ball)
	ball.add_collision_exception_with(self)
	for hitbox: StaticBody3D in snowball_hitboxes:
		ball.add_collision_exception_with(hitbox)
	ball.global_position = global_position + Vector3.UP * 1.3 + pivot.global_basis.x * 0.42 - pivot.global_basis.z * 0.5
	var launch_direction := ball.global_position.direction_to(aim_point)
	if launch_direction.is_zero_approx():
		launch_direction = direction
	# Target distance changes only the aim direction. Gravity acts after release.
	ball.flight_velocity = launch_direction * throw_speed
	_face_throw(direction)
	return ball

func reset_throw() -> void:
	throw_cooldown = 0.0
	throw_requested = false
	throw_release_remaining = -1.0
	post_roll_throw_remaining = 0.0
	throw_overlaps_roll = false
	if animation_tree:
		_set_throw_filter(false)
		animation_tree.set("parameters/ThrowSpeed/scale", 1.0)
		animation_tree.set("parameters/ThrowLayer/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)

func _set_jump_phase(phase: JumpPhase) -> void:
	if not jump_playback:
		return
	jump_phase = phase
	jump_phase_elapsed = 0.0
	jump_animation_active = true
	match phase:
		JumpPhase.TAKEOFF:
			# Restart immediately so repeated jumps begin with a fresh crouch.
			jump_playback.start("JumpStart", true)
		JumpPhase.AIRBORNE:
			jump_playback.travel("JumpAir")
		JumpPhase.RECOVERY:
			jump_playback.travel("JumpLand")

func _start_jump_animation() -> void:
	_set_jump_phase(JumpPhase.TAKEOFF)
