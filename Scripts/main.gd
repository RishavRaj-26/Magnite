extends Node2D

const PLAYER_SCENE := preload("res://Scene/player.tscn")
const FROZEN_SCENE := preload("res://Scene/playerFrozen.tscn")

@onready var label: Label = $Label
@onready var initial_player: CharacterBody2D = $Player
@onready var initial_frozen: RigidBody2D = $Frozen

var count := 0
var is_frozen := false
# Each entry holds { "player": CharacterBody2D, "frozen": RigidBody2D }
var pairs: Array[Dictionary] = []


func _ready() -> void:
	# Start with the initial Player active and detach its Frozen counterpart.
	remove_child(initial_frozen)
	pairs.append({ "player": initial_player, "frozen": initial_frozen })


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("spawn"):
		$Path2D/PathFollow2D.progress_ratio = randf()
		spawn_box($Path2D/PathFollow2D.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("activate"):
		_toggle_all.call_deferred()


func spawn_box(spawn_pos: Vector2) -> void:
	var p := PLAYER_SCENE.instantiate() as CharacterBody2D
	var f := FROZEN_SCENE.instantiate() as RigidBody2D

	if not is_frozen:
		add_child(p)
		p.global_position = spawn_pos
	else:
		add_child(f)
		f.global_position = spawn_pos

	pairs.append({ "player": p, "frozen": f })
	count += 1
	label.text = str(count)


func _toggle_all() -> void:
	if not is_frozen:
		# CharacterBody2D -> RigidBody2D for all instances
		for pair in pairs:
			var p: CharacterBody2D = pair["player"]
			var f: RigidBody2D = pair["frozen"]
			if not is_instance_valid(p) or not is_instance_valid(f):
				continue

			var pos := p.global_position
			var rot := p.global_rotation
			var vel := p.velocity

			remove_child(p)
			add_child(f)
			f.global_position = pos
			f.global_rotation = rot
			f.sleeping = false
		is_frozen = true
	else:
		# RigidBody2D -> CharacterBody2D for all instances
		for pair in pairs:
			var p: CharacterBody2D = pair["player"]
			var f: RigidBody2D = pair["frozen"]
			if not is_instance_valid(p) or not is_instance_valid(f):
				continue

			var pos := f.global_position
			var rot := f.global_rotation

			remove_child(f)
			add_child(p)
			p.global_position = pos
			p.global_rotation = rot
		is_frozen = false


func _exit_tree() -> void:
	# Free detached nodes so nothing leaks when the scene closes.
	for pair in pairs:
		var p: CharacterBody2D = pair["player"]
		var f: RigidBody2D = pair["frozen"]
		if is_instance_valid(p) and not p.is_inside_tree():
			p.queue_free()
		if is_instance_valid(f) and not f.is_inside_tree():
			f.queue_free()
