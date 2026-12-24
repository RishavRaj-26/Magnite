extends Node

const FROZEN_SCENE := preload("res://Scene/frozen.tscn")
const MOVABLE_SCENE := preload("res://Scene/movable.tscn")

var is_frozen := true # Boxes in level_1.tscn start as frozen RigidBody2D
var pairs: Array[Dictionary] = []


func _ready() -> void:
	# Create a hidden Movable counterpart for every Frozen box already under Boxes.
	for child in get_children():
		if child is RigidBody2D:
			var m := MOVABLE_SCENE.instantiate() as CharacterBody2D
			pairs.append({ "frozen": child, "movable": m })


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("activate"):
		_toggle_all.call_deferred()


func spawn_box(spawn_pos: Vector2) -> void:
	var f := FROZEN_SCENE.instantiate() as RigidBody2D
	var m := MOVABLE_SCENE.instantiate() as CharacterBody2D

	if is_frozen:
		add_child(f)
		f.global_position = spawn_pos
	else:
		add_child(m)
		m.global_position = spawn_pos

	pairs.append({ "frozen": f, "movable": m })


func _toggle_all() -> void:
	for pair in pairs:
		var f: RigidBody2D = pair["frozen"]
		var m: CharacterBody2D = pair["movable"]
		if not is_instance_valid(f) or not is_instance_valid(m):
			continue

		if is_frozen:
			# Frozen (RigidBody2D) -> Movable (CharacterBody2D)
			var pos := f.global_position
			var rot := f.global_rotation
			var vel := f.linear_velocity
			remove_child(f)
			add_child(m)
			m.global_position = pos
			m.global_rotation = rot
			m.velocity = vel
		else:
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

	is_frozen = not is_frozen


func _exit_tree() -> void:
	for pair in pairs:
		var f: RigidBody2D = pair["frozen"]
		var m: CharacterBody2D = pair["movable"]
		if is_instance_valid(f) and not f.is_inside_tree():
			f.queue_free()
		if is_instance_valid(m) and not m.is_inside_tree():
			m.queue_free()
