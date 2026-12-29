extends Area2D

signal state_changed(is_pressed: bool)

@export var target_gates: Array[NodePath] = []
@export var press_depth := 8.0

var is_pressed := false
var _bodies_inside: Array[Node2D] = []
var _base_y := 0.0
var _sprite: Sprite2D


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 | 4 | 8
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		_base_y = _sprite.position.y
	_update_visual()


func _physics_process(_delta: float) -> void:
	var alive: Array[Node2D] = []
	for b in _bodies_inside:
		if is_instance_valid(b) and b.is_inside_tree():
			alive.append(b)
	_bodies_inside = alive
	_recompute_state()


func _on_body_entered(body: Node2D) -> void:
	if body not in _bodies_inside:
		_bodies_inside.append(body)
	_recompute_state()


func _on_body_exited(body: Node2D) -> void:
	_bodies_inside.erase(body)
	_recompute_state()


func _recompute_state() -> void:
	var now_pressed := _bodies_inside.size() > 0
	if now_pressed == is_pressed:
		return
	is_pressed = now_pressed
	_update_visual()
	state_changed.emit(is_pressed)

	for gp in target_gates:
		var gate := get_node_or_null(gp)
		if gate != null and gate.has_method("set_plate_state"):
			gate.set_plate_state(get_instance_id(), is_pressed)


func _update_visual() -> void:
	if _sprite == null:
		return
	var target_y := _base_y + (press_depth if is_pressed else 0.0)
	var target_mod := Color(0.55, 1.35, 0.58, 1.0) if is_pressed else Color(0.95, 0.72, 0.62, 1.0)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_sprite, "position:y", target_y, 0.1)
	tw.tween_property(_sprite, "modulate", target_mod, 0.12)
