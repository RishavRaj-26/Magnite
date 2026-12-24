extends RigidBody2D


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("activate"):
		var rb = load("res://Scene/player.tscn").instantiate()
		get_parent().add_child(rb)
		rb.global_position=global_position
		queue_free()
