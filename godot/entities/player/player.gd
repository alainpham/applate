extends CharacterBody3D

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

func _ready() -> void:
	spawn_position = global_position
	spring_arm.add_excluded_object(get_rid())
	animation_player = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation_player:
		for clip in ["Idle", "Walk"]:
			if animation_player.has_animation(clip):
				animation_player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		animation_player.play("Idle")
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
	elif Input.is_action_just_pressed("jump"):
		velocity.y = jump_speed
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := pivot.basis * Vector3(input.x, 0.0, input.y)
	direction.y = 0.0
	var speed := sprint_speed if Input.is_action_pressed("sprint") else walk_speed
	velocity.x = move_toward(velocity.x, direction.x * speed, acceleration * delta)
	velocity.z = move_toward(velocity.z, direction.z * speed, acceleration * delta)
	move_and_slide()
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	if direction.length_squared() > 0.01:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-12.0 * delta))
	if animation_player:
		var clip := "Walk" if horizontal_speed > 0.15 and is_on_floor() else "Idle"
		if animation_player.current_animation != clip:
			animation_player.play(clip, 0.18)
		animation_player.speed_scale = clampf(horizontal_speed / walk_speed, 0.7, 1.8) if clip == "Walk" else 1.0
	if global_position.y < -10.0:
		respawn()

func respawn() -> void:
	global_position = spawn_position
	velocity = Vector3.ZERO
