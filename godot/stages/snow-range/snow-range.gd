extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var score_label: Label = $HUD/Panel/Margin/Info/Score
@onready var status_label: Label = $HUD/Status
@onready var snowfall: CPUParticles3D = $Snowfall
var score := 0
var targets: Array[Node] = []

func _ready() -> void:
	targets = get_tree().get_nodes_in_group("snow_targets")
	for target in targets:
		target.knocked_down.connect(on_target_down)
	update_score()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_T:
		reset_range()

func _physics_process(_delta: float) -> void:
	snowfall.position = player.position + Vector3(0, 9, 0)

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
	player.reset_throw()
	update_score()
