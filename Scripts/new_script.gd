extends CharacterBody2D

@export var max_speed := 1500.0
@export var max_push_impulse := 200.0

func _physics_process(delta: float) -> void:
	var to_mouse := get_global_mouse_position() - global_position

	if to_mouse.length() < 1.0:
		velocity = Vector2.ZERO
	else:
		velocity = (to_mouse / delta).limit_length(max_speed)

	var pre_slide_velocity := velocity
	move_and_slide()
