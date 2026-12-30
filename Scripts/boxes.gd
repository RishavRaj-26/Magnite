extends Node

const FROZEN_SCENE := preload("res://Scene/frozen.tscn")
const MOVABLE_SCENE := preload("res://Scene/movable.tscn")

var pairs: Array[Dictionary] = []


func _ready() -> void:
	
	for child in get_children():
		if child is RigidBody2D:
			var m := MOVABLE_SCENE.instantiate() as CharacterBody2D
			pairs.append({ "frozen": child, "movable": m })

@export var sound_on :AudioStream
@export var sound_off :AudioStream

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("activate"):
		_toggle_all()


func has_active_movable() -> bool:
	for pair in pairs:
		var m: CharacterBody2D = pair["movable"]
		if is_instance_valid(m) and m.is_inside_tree():
			return true
	return false


func spawn_box(spawn_pos: Vector2) -> void:
	var f := FROZEN_SCENE.instantiate() as RigidBody2D
	var m := MOVABLE_SCENE.instantiate() as CharacterBody2D

	add_child(f)
	f.global_position = spawn_pos

	pairs.append({ "frozen": f, "movable": m })

func _toggle_all() -> void:
	for pair in pairs:
		var f: RigidBody2D = pair["frozen"]
		var m: CharacterBody2D = pair["movable"]
		if not is_instance_valid(f) or not is_instance_valid(m):
			continue
		if not f.done:
			continue

		if f.is_inside_tree():
			# Frozen (RigidBody2D) -> Movable (CharacterBody2D)
			var pos := f.global_position
			var rot := f.global_rotation
			var vel := f.linear_velocity
			remove_child(f)
			add_child(m)
			m.global_position = pos
			m.global_rotation = rot
			m.velocity = vel
			%AudioStreamPlayer2D2.stream=sound_on
			%AudioStreamPlayer2D2.play()
		elif m.is_inside_tree():
			# Movable (CharacterBody2D) -> Frozen (RigidBody2D)
			var pos := m.global_position
			var rot := m.global_rotation
			var vel := m.velocity
			remove_child(m)
			add_child(f)
			f.global_position = pos
			f.global_rotation = rot
			f.linear_velocity = vel
			f.angular_velocity = 0.0
			f.sleeping = false
			%AudioStreamPlayer2D2.stream=sound_off
			%AudioStreamPlayer2D2.play()


func _exit_tree() -> void:
	for pair in pairs:
		var f: RigidBody2D = pair["frozen"]
		var m: CharacterBody2D = pair["movable"]
		if is_instance_valid(f) and not f.is_inside_tree():
			f.queue_free()
		if is_instance_valid(m) and not m.is_inside_tree():
			m.queue_free()
