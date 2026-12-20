extends Control

const COURTYARD := preload("res://stages/courtyard/courtyard.tscn")
const SNOW_RANGE := preload("res://stages/snow-range/snow-range.tscn")

@onready var courtyard_button: Button = %CourtyardButton
@onready var snow_button: Button = %SnowButton
@onready var status: Label = %Status

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	courtyard_button.grab_focus()

func _on_courtyard_pressed() -> void:
	start_stage(COURTYARD)

func _on_snow_range_pressed() -> void:
	start_stage(SNOW_RANGE)

func start_stage(stage: PackedScene) -> void:
	courtyard_button.disabled = true
	snow_button.disabled = true
	var error := get_tree().change_scene_to_packed(stage)
	if error != OK:
		status.text = "Couldn't open the stage. Please try again."
		courtyard_button.disabled = false
		snow_button.disabled = false
