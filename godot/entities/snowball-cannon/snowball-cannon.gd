extends Node3D

const SNOWBALL := preload("res://entities/snowball/snowball.tscn")

@export var firing_speed := 24.0
@onready var muzzle: Marker3D = $Muzzle

func _fire() -> void:
	var ball := SNOWBALL.instantiate() as CharacterBody3D
	get_tree().current_scene.add_child(ball)
	ball.global_position = muzzle.global_position
	ball.flight_velocity = -muzzle.global_basis.z.normalized() * firing_speed
