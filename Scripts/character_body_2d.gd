extends CharacterBody2D

@export_group("Movement")
@export var speed := 500.0
@export var ground_acceleration := 2600.0
@export var ground_friction := 2400.0
@export var air_acceleration := 1400.0
@export var air_drag := 300.0

@export_group("Jump & Gravity")
@export var jump_velocity := -700.0
@export var fall_gravity_multiplier := 1.5
@export var jump_cut_multiplier := 0.5

@export_group("Physics Pushing")
## Compare this to your RigidBody2D's Mass (Godot default is 1.0).
@export var player_mass := 1.5
## 0.0 = solid push (no bounce), up to 1.0 = fully bouncy.
@export_range(0.0, 1.0) var restitution := 0.0
## Set true if you want pushing near the top/bottom to tip objects over.
@export var push_at_contact_point := false


func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()

	# Gravity (slightly stronger while falling for snappier arcs).
	if not on_floor:
		var gravity := get_gravity()
		if velocity.y > 0.0:
			gravity *= fall_gravity_multiplier
		velocity += gravity * delta

	# Jump & variable jump height (release early for a shorter hop).
	if Input.is_action_just_pressed("ui_accept") and on_floor:
		velocity.y = jump_velocity
	if Input.is_action_just_released("ui_accept") and velocity.y < 0.0:
		velocity.y *= jump_cut_multiplier

	# Horizontal acceleration & friction (separate ground vs air control).
	var direction := Input.get_axis("ui_left", "ui_right")
	if direction != 0.0:
		var accel := ground_acceleration if on_floor else air_acceleration
		velocity.x = move_toward(velocity.x, direction * speed, accel * delta)
	else:
		var friction := ground_friction if on_floor else air_drag
		velocity.x = move_toward(velocity.x, 0.0, friction * delta)

	# Save velocity BEFORE move_and_slide(), because sliding zeroes velocity into walls.
	var pre_slide_velocity := velocity

	#move_and_slide()
	#_push_rigid_bodies(pre_slide_velocity)
	move_and_collide(get_global_mouse_position()-global_position)



func _push_rigid_bodies(pre_slide_velocity: Vector2) -> void:
	var safe_player_mass := maxf(player_mass, 0.001)
	var pushed_bodies: Array[RigidBody2D] = []

	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if not (collider is RigidBody2D):
			continue

		var body := collider as RigidBody2D
		if body in pushed_bodies:
			continue
		pushed_bodies.append(body)

		var normal := collision.get_normal()
		# Skip top/bottom contacts so walking on a box doesn't shove it sideways or into the floor.
		if absf(normal.y) > 0.7:
			continue

		var push_dir := Vector2(-signf(normal.x), 0.0)
		if push_dir.x == 0.0:
			continue

		# Relative speed along the push axis (prevents infinite acceleration).
		var relative_speed := (pre_slide_velocity - body.linear_velocity).dot(push_dir)
		if relative_speed <= 0.0:
			continue

		# Standard collision impulse: J = (1 + e) * v_rel / (1/m1 + 1/m2)
		var body_mass := maxf(body.mass, 0.001)
		var reduced_mass := (safe_player_mass * body_mass) / (safe_player_mass + body_mass)
		var impulse := (1.0 + restitution) * relative_speed * reduced_mass

		if push_at_contact_point:
			body.apply_impulse(push_dir * impulse, collision.get_position() - body.global_position)
		else:
			body.apply_central_impulse(push_dir * impulse)

		# Equal and opposite reaction slows the player down based on the box's mass.
		velocity.x = pre_slide_velocity.x - push_dir.x * (impulse / safe_player_mass)
