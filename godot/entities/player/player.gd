extends CharacterBody3D

# Time in seconds within the imported Blender Jump clip. Update these timestamps
# if the corresponding poses move when editing the animation in Blender.
# End of the grounded crouch and leg extension. Physical takeoff happens here.
const JUMP_EXTENSION_TIME := 0.2
# Start of the landing recovery. The section from extension to this timestamp
# stretches to match airtime, then recovery starts when the player touches ground.
const JUMP_LANDING_TIME := 0.64
# End of landing recovery. After this timestamp, blend back to Idle or Walk.
const JUMP_END_TIME := 0.8

enum JumpPhase { NONE, TAKEOFF, AIRBORNE, RECOVERY }

@export var walk_speed: float = 3.2
@export var sprint_speed: float = 5.8
@export var jump_speed: float = 6.0
@export var acceleration: float = 20.0
@export var mouse_sensitivity: float = 0.003

@onready var model: Node3D = $Visual
@onready var pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
var animation_player: AnimationPlayer
var spawn_position: Vector3
var animation_tree: AnimationTree
var jump_animation_active := false
var jump_phase := JumpPhase.NONE
var jump_phase_elapsed := 0.0
var jump_airtime := 1.0
var jump_pose_time := 0.0

func _ready() -> void:
	spawn_position = global_position
	spring_arm.add_excluded_object(get_rid())
	animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player:
		for clip in ["Idle", "Walk"]:
			if animation_player.has_animation(clip):
				animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		_setup_animation_tree()
	# Browsers require a user gesture before granting pointer lock.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if OS.has_feature("web") else Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("release_mouse"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			spring_arm.spring_length = maxf(2.0, spring_arm.spring_length - 0.4)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			spring_arm.spring_length = minf(8.0, spring_arm.spring_length + 0.4)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		pivot.rotation.y -= event.relative.x * mouse_sensitivity
		spring_arm.rotation.x = clampf(spring_arm.rotation.x - event.relative.y * mouse_sensitivity, -1.05, 0.15)
	if event.is_action_pressed("reset_player"):
		respawn()

func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity += get_gravity() * delta
	if jump_phase == JumpPhase.TAKEOFF:
		jump_phase_elapsed += delta
		jump_pose_time = minf(jump_phase_elapsed, JUMP_EXTENSION_TIME)
		if jump_phase_elapsed >= JUMP_EXTENSION_TIME or is_equal_approx(jump_phase_elapsed, JUMP_EXTENSION_TIME):
			velocity.y = jump_speed
			jump_phase = JumpPhase.AIRBORNE
			jump_phase_elapsed = 0.0
	elif jump_phase == JumpPhase.AIRBORNE:
		jump_phase_elapsed += delta
		jump_pose_time = lerpf(JUMP_EXTENSION_TIME, JUMP_LANDING_TIME, clampf(jump_phase_elapsed / jump_airtime, 0.0, 1.0))
	elif jump_phase == JumpPhase.RECOVERY:
		jump_phase_elapsed += delta
		jump_pose_time = minf(JUMP_LANDING_TIME + jump_phase_elapsed, JUMP_END_TIME)
		if jump_pose_time >= JUMP_END_TIME:
			jump_animation_active = false
			jump_phase = JumpPhase.NONE
	if is_on_floor() and jump_phase != JumpPhase.TAKEOFF and Input.is_action_just_pressed("jump"):
		_start_jump_animation(delta)
	var was_on_floor := is_on_floor()
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := pivot.basis * Vector3(input.x, 0.0, input.y)
	direction.y = 0.0
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	move_and_slide()
	if is_on_floor() and not was_on_floor and jump_phase == JumpPhase.AIRBORNE:
		jump_phase = JumpPhase.RECOVERY
		jump_phase_elapsed = 0.0
		jump_pose_time = JUMP_LANDING_TIME
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if direction.length_squared() > 0.01:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-12.0 * delta))
	if animation_tree:
		if jump_animation_active:
			animation_tree.set("parameters/JumpStart/seek_request", jump_pose_time)
		var jump_blend: float = animation_tree.get("parameters/Airborne/blend_amount")
		animation_tree.set("parameters/Airborne/blend_amount", move_toward(jump_blend, 1.0 if jump_animation_active else 0.0, delta / (0.05 if jump_animation_active else 0.12)))
		var walking := horizontal_speed > 0.15 and is_on_floor()
		var blend: float = animation_tree.get("parameters/Movement/blend_amount")
		animation_tree.set("parameters/Movement/blend_amount", move_toward(blend, 1.0 if walking else 0.0, delta / 0.18))
		animation_tree.set("parameters/WalkSpeed/scale", clampf(horizontal_speed / walk_speed, 0.7, 1.8))
	if global_position.y < -10.0:
		respawn()

func respawn() -> void:
	global_position = spawn_position
	velocity = Vector3.ZERO
	jump_animation_active = false
	jump_phase = JumpPhase.NONE
	if animation_tree:
		animation_tree.set("parameters/ThrowLayer/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
		animation_tree.set("parameters/Airborne/blend_amount", 0.0)

func _setup_animation_tree() -> void:
	var graph := AnimationNodeBlendTree.new()
	for clip in ["Idle", "Walk", "Throw", "Jump"]:
		var node := AnimationNodeAnimation.new()
		node.animation = clip
		graph.add_node(clip, node)
	var walk_scale := AnimationNodeTimeScale.new()
	graph.add_node("WalkSpeed", walk_scale)
	graph.connect_node("WalkSpeed", 0, "Walk")
	graph.add_node("Movement", AnimationNodeBlend2.new())
	graph.connect_node("Movement", 0, "Idle")
	graph.connect_node("Movement", 1, "WalkSpeed")
	animation_player.get_animation("Jump").loop_mode = Animation.LOOP_NONE
	graph.add_node("JumpStart", AnimationNodeTimeSeek.new())
	graph.connect_node("JumpStart", 0, "Jump")
	graph.add_node("Airborne", AnimationNodeBlend2.new())
	graph.connect_node("Airborne", 0, "Movement")
	graph.connect_node("Airborne", 1, "JumpStart")
	var throw_layer := AnimationNodeOneShot.new()
	throw_layer.fadein_time = 0.06
	throw_layer.fadeout_time = 0.15
	throw_layer.filter_enabled = true
	# Only the spine and its children participate, leaving locomotion in control of the pelvis and legs.
	var upper_body := ["Spine1", "Spine2", "Head", "Shoulder.L", "UpperArm.L", "LowerArm.L", "Hand.L", "Shoulder.R", "UpperArm.R", "LowerArm.R", "Hand.R"]
	var throw_clip := animation_player.get_animation("Throw")
	throw_clip.loop_mode = Animation.LOOP_NONE
	for track in throw_clip.get_track_count():
		var path := throw_clip.track_get_path(track)
		if path.get_subname_count() > 0 and String(path.get_subname(0)) in upper_body:
			throw_layer.set_filter_path(path, true)
	graph.add_node("ThrowLayer", throw_layer)
	graph.connect_node("ThrowLayer", 0, "Airborne")
	graph.connect_node("ThrowLayer", 1, "Throw")
	graph.connect_node("output", 0, "ThrowLayer")
	animation_tree = AnimationTree.new()
	animation_tree.tree_root = graph
	add_child(animation_tree)
	animation_tree.anim_player = animation_tree.get_path_to(animation_player)
	animation_tree.active = true

func play_throw_animation() -> void:
	if animation_tree:
		animation_tree.set("parameters/ThrowLayer/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)

func _start_jump_animation(physics_delta: float) -> void:
	if not animation_tree:
		return
	jump_animation_active = true
	jump_phase = JumpPhase.TAKEOFF
	jump_phase_elapsed = 0.0
	jump_pose_time = 0.0
	# Only the airborne part is stretched to match ballistic flight time.
	var gravity := maxf(-get_gravity().y, 0.001)
	jump_airtime = maxf(2.0 * jump_speed / gravity + physics_delta, physics_delta)
	animation_tree.set("parameters/JumpStart/seek_request", 0.0)
