extends StaticBody2D

@export var shake_time := 0.55
@export var respawn_time := 2.8

var _triggered := false
var _base_pos := Vector2.ZERO
var _col: CollisionShape2D
var _trigger: Area2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_base_pos = position
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D
	_trigger = get_node_or_null("TriggerArea") as Area2D
	if _trigger != null:
		_trigger.collision_layer = 0
		_trigger.collision_mask = 2 
		_trigger.body_entered.connect(_on_stepped)


func _on_stepped(body: Node2D) -> void:
	if _triggered or not (body.collision_layer & 2):
		return
	_triggered = true
	_crumble_sequence()


func _crumble_sequence() -> void:
	# Quick shake warning
	var tw := create_tween()
	var steps := 6
	var dt := shake_time / float(steps)
	for i in range(steps):
		var dx := 4.0 if (i % 2 == 0) else -4.0
		tw.tween_property(self, "position:x", _base_pos.x + dx, dt)
	await tw.finished
	if not is_inside_tree():
		return


	if _col != null:
		_col.set_deferred("disabled", true)
	var fall := create_tween()
	fall.set_parallel(true)
	fall.tween_property(self, "position:y", _base_pos.y + 42.0, 0.28)
	fall.tween_property(self, "modulate:a", 0.0, 0.28)
	await fall.finished
	if not is_inside_tree():
		return


	await get_tree().create_timer(respawn_time).timeout
	if not is_inside_tree():
		return

	position = _base_pos
	var back := create_tween()
	back.tween_property(self, "modulate:a", 1.0, 0.25)
	await back.finished
	if not is_inside_tree():
		return

	if _col != null:
		_col.set_deferred("disabled", false)
	_triggered = false
