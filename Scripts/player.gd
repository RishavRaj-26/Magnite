extends CharacterBody2D


const SPEED = 300.0
const JUMP_VELOCITY = -450.0
@onready var animation: AnimatedSprite2D = $AnimatedSprite2D
@onready var death_audio: AudioStreamPlayer2D = get_node_or_null("AudioStreamPlayer2D2") as AudioStreamPlayer2D
@onready var walk_audio: AudioStreamPlayer2D = get_node_or_null("AudioStreamPlayer2D3") as AudioStreamPlayer2D
@onready var pos = global_position

func _physics_process(delta: float) -> void:
	# Add the gravity.
	if not is_on_floor():
		velocity += get_gravity() * delta

	# Handle jump.
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = JUMP_VELOCITY

	var direction := Input.get_axis("left", "right")
	if direction:
		velocity.x = direction * SPEED
		animation.play("run")
		animation.flip_h = direction < 0
		if is_on_floor():
			if walk_audio != null and not walk_audio.playing:
				walk_audio.play()
		elif walk_audio != null:
			walk_audio.stop()
	else:
		velocity.x = move_toward(velocity.x, 0, SPEED)
		animation.play("idle")
		if walk_audio != null:
			walk_audio.stop()

	move_and_slide()

	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
		if collider is TileMapLayer:
			var tilemap := collider as TileMapLayer
			var hit_pos := collision.get_position() - collision.get_normal() * 2.0
			var cell := tilemap.local_to_map(tilemap.to_local(hit_pos))
			var tile_data := tilemap.get_cell_tile_data(cell)
			if tile_data != null and tilemap.tile_set != null and tilemap.tile_set.get_custom_data_layer_by_name("is_spike") != -1:
				if tile_data.get_custom_data("is_spike"):
					if death_audio != null:
						death_audio.play()
					die()
					return

func die() -> void:
	velocity = Vector2.ZERO
	global_position = pos


func _on_area_2d_body_entered(_body: Node2D) -> void:
	if death_audio != null:
		death_audio.play()
	die()
