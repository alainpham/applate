extends CharacterBody3D

const BURST := preload("res://entities/snowball/snowball-burst.tscn")

var flight_velocity := Vector3.ZERO
var lifetime := 0.0
var spent := false

func _physics_process(delta: float) -> void:
	lifetime += delta
	if lifetime > 5.0 or global_position.y < -10.0:
		queue_free()
		return
	flight_velocity += get_gravity() * delta
	var collision := move_and_collide(flight_velocity * delta)
	if collision and not spent:
		spent = true
		var body := collision.get_collider()
		if body.has_method("hit_by_snowball"):
			body.hit_by_snowball(flight_velocity.normalized(), collision.get_position())
		hide()
		burst(collision.get_position(), collision.get_normal())
		queue_free()

func burst(point: Vector3, normal := Vector3.UP) -> void:
	var effect := BURST.instantiate() as Node3D
	get_tree().current_scene.add_child(effect)
	effect.global_position = point + normal * 0.08
	# Spray out of the struck surface so the burst stays visible.
	var chunks: CPUParticles3D = effect.get_node("Chunks")
	var powder: CPUParticles3D = effect.get_node("Powder")
	chunks.direction = normal
	powder.direction = normal
	# Start emission after positioning both emitters at the impact point.
	chunks.emitting = true
	powder.emitting = true
