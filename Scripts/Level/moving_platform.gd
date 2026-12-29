extends AnimatableBody2D

@export var move_offset := Vector2(220, 0)
@export var cycle_duration := 3.6
@export var phase_offset := 0.0

var _start_pos := Vector2.ZERO
var _t := 0.0


func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = true
	_start_pos = position
	_t = phase_offset


func _physics_process(delta: float) -> void:
	_t += delta
	var w := (sin((_t / maxf(cycle_duration, 0.2)) * TAU) + 1.0) * 0.5
	position = _start_pos + move_offset * w
