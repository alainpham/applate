extends Node3D

const SNOWBALL := preload("res://entities/snowball/snowball.tscn")
const THROW_SPEED := 24.0
const THROW_DELAY := 0.38
const THROW_RELEASE_DELAY := 0.25

@onready var player: CharacterBody3D = $Player
@onready var camera: Camera3D = $Player/CameraPivot/SpringArm3D/Camera3D
@onready var score_label: Label = $HUD/Panel/Margin/Info/Score
@onready var status_label: Label = $HUD/Status
@onready var snowfall: CPUParticles3D = $Snowfall
var score := 0
var cooldown := 0.0
var throw_requested := false
var throw_release_remaining := -1.0
var targets: Array[Node] = []

func _ready() -> void:
	targets = get_tree().get_nodes_in_group("snow_targets")
	for target in targets:
		target.knocked_down.connect(on_target_down)
	update_score()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			throw_requested = true
			get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		reset_range()

func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)
	if throw_release_remaining >= 0.0:
		throw_release_remaining -= delta
		if throw_release_remaining <= 0.0:
			throw_release_remaining = -1.0
			spawn_snowball()
	snowfall.position = player.position + Vector3(0, 9, 0)
	if throw_requested:
		throw_requested = false
		if cooldown <= 0.0:
			throw_snowball()

func throw_snowball() -> void:
	cooldown = THROW_DELAY
	player.play_throw_animation()
	throw_release_remaining = THROW_RELEASE_DELAY
	var direction := camera.project_ray_normal(get_viewport().get_visible_rect().size * 0.5)
	player.get_node("Visual").rotation.y = atan2(-direction.x, -direction.z)

func spawn_snowball() -> CharacterBody3D:
	var screen_center := get_viewport().get_visible_rect().size * 0.5
	var origin := camera.project_ray_origin(screen_center)
	var direction := camera.project_ray_normal(screen_center)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 70.0, 1, [player.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var aim_point: Vector3 = hit.position if not hit.is_empty() else origin + direction * 35.0
	var ball := SNOWBALL.instantiate() as CharacterBody3D
	add_child(ball)
	ball.add_collision_exception_with(player)
	var pivot: Node3D = player.get_node("CameraPivot")
	ball.global_position = player.global_position + Vector3.UP * 1.3 + pivot.global_basis.x * 0.42 - pivot.global_basis.z * 0.5
	var displacement := aim_point - ball.global_position
	var flight_time := maxf(displacement.length() / THROW_SPEED, 0.04)
	ball.flight_velocity = displacement / flight_time - 0.5 * ball.get_gravity() * flight_time
	# Face the character toward the throw; the existing walk controller takes over on movement.
	var facing := Vector3(direction.x, 0, direction.z)
	player.get_node("Visual").rotation.y = atan2(-facing.x, -facing.z)
	return ball

func on_target_down() -> void:
	score += 1
	update_score()

func update_score() -> void:
	score_label.text = "%d / %d TARGETS DOWN" % [score, targets.size()]
	status_label.text = "Range cleared!  Press T to play again" if score == targets.size() else "Aim at the red targets and click to throw"

func reset_range() -> void:
	for ball in get_tree().get_nodes_in_group("snowballs"):
		ball.queue_free()
	for target in targets:
		target.reset_target()
	score = 0
	cooldown = 0.0
	throw_requested = false
	throw_release_remaining = -1.0
	update_score()
