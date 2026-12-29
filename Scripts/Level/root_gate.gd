extends StaticBody2D

@export var required_plates := 1
@export var open_offset := Vector2(0, -170)
@export var open_duration := 0.35

var _active_plates: Dictionary = {}
var _closed_pos := Vector2.ZERO
var _is_open := false
var _col: CollisionShape2D


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_closed_pos = position
	_col = get_node_or_null("CollisionShape2D") as CollisionShape2D


func set_plate_state(plate_id: int, pressed: bool) -> void:
	if pressed:
		_active_plates[plate_id] = true
	else:
		_active_plates.erase(plate_id)

	var should_open := _active_plates.size() >= required_plates
	if should_open == _is_open:
		return
	_is_open = should_open

	var target := _closed_pos + open_offset if _is_open else _closed_pos
	var target_alpha := 0.25 if _is_open else 1.0
	if _col != null:
		_col.set_deferred("disabled", _is_open)

	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK if _is_open else Tween.TRANS_QUAD)
	tw.set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position", target, open_duration)
	tw.tween_property(self, "modulate:a", target_alpha, open_duration)
