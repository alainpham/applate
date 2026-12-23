extends Node3D

@onready var player: CharacterBody3D = $Player
@onready var score_label: Label = $HUD/Panel/Margin/Info/Score
@onready var status_label: Label = $HUD/Status
@onready var reset_button: Button = $HUD/Panel/Margin/Info/ResetButton
@onready var snowfall: CPUParticles3D = $Snowfall
var score := 0
var targets: Array[Node] = []

func _ready() -> void:
	if PlayerTouchControls.is_available():
		status_label.hide()
		$HUD/Panel/Margin/Info/Controls.text = "Drag on the right to look\nHold Throw for fine aim. Lift to fire."
		reset_button.show()
		get_viewport().size_changed.connect(_resize_reset_button)
		_resize_reset_button()
	targets = get_tree().get_nodes_in_group("snow_targets")
	for target in targets:
		target.knocked_down.connect(on_target_down)
	update_score()

func _resize_reset_button() -> void:
	var viewport_size := get_viewport().get_visible_rect().size
	var scale := minf(viewport_size.x, viewport_size.y) / 720.0
	reset_button.custom_minimum_size.y = 88.0 * scale
	reset_button.add_theme_font_size_override("font_size", roundi(26.0 * scale))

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
