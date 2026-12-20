extends CharacterBody3D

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
		burst(collision.get_position())
		queue_free()

func burst(point: Vector3) -> void:
	var puff := CPUParticles3D.new()
	get_tree().current_scene.add_child(puff)
	puff.global_position = point
	puff.one_shot = true
	puff.amount = 18
	puff.lifetime = 0.4
	puff.explosiveness = 1.0
	puff.direction = Vector3.UP
	puff.spread = 180.0
	puff.initial_velocity_min = 1.0
	puff.initial_velocity_max = 3.0
	puff.gravity = Vector3(0, -6, 0)
	puff.scale_amount_min = 0.5
	puff.scale_amount_max = 1.0
	var flake := SphereMesh.new()
	flake.radius = 0.045
	flake.height = 0.09
	flake.radial_segments = 6
	flake.rings = 3
	var snow := StandardMaterial3D.new()
	snow.albedo_color = Color("edf8ff")
	flake.material = snow
	puff.mesh = flake
	puff.emitting = true
	get_tree().create_timer(0.7).timeout.connect(puff.queue_free)
