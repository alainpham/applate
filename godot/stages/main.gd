extends Control

const COURTYARD := preload("res://stages/courtyard/courtyard.tscn")
const SNOW_RANGE := preload("res://stages/snow-range/snow-range.tscn")

@onready var courtyard_button: Button = %CourtyardButton
@onready var snow_button: Button = %SnowButton
@onready var ninja_button: Button = %NinjaButton
@onready var foreman_button: Button = %ForemanButton
@onready var character_label: Label = %CharacterLabel
@onready var status: Label = %Status

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var selected_button := foreman_button if PlayerOutfit.get_selected() == PlayerOutfit.FOREMAN else ninja_button
	selected_button.set_pressed_no_signal(true)
	ninja_button.pressed.connect(PlayerOutfit.select.bind(PlayerOutfit.NINJA))
	foreman_button.pressed.connect(PlayerOutfit.select.bind(PlayerOutfit.FOREMAN))
	if PlayerTouchControls.is_available():
		status.text = "Use the stick to move and drag on the right to aim"
		resized.connect(_resize_touch_buttons)
		_resize_touch_buttons()
	else:
		courtyard_button.grab_focus()

func _resize_touch_buttons() -> void:
	var scale := minf(size.x, size.y) / 720.0
	character_label.add_theme_font_size_override("font_size", roundi(26.0 * scale))
	for button in [ninja_button, foreman_button, courtyard_button, snow_button]:
		button.custom_minimum_size.y = 88.0 * scale
		button.add_theme_font_size_override("font_size", roundi(26.0 * scale))

func _on_courtyard_pressed() -> void:
	start_stage(COURTYARD)

func _on_snow_range_pressed() -> void:
	start_stage(SNOW_RANGE)

func start_stage(stage: PackedScene) -> void:
	for button in [ninja_button, foreman_button, courtyard_button, snow_button]:
		button.disabled = true
	var error := get_tree().change_scene_to_packed(stage)
	if error != OK:
		status.text = "Couldn't open the stage. Please try again."
		for button in [ninja_button, foreman_button, courtyard_button, snow_button]:
			button.disabled = false
