extends Node2D

@onready var sun_halo: Sprite2D = $Sky/SunHaloOuter

var _cloud_speeds: Array[float] = [14.0, 22.0, 10.0, 28.0, 17.0, 12.0, 20.0]
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta

	# Subtle warm breathing glow on the sun halo.
	if is_instance_valid(sun_halo):
		var pulse := 1.0 + sin(_time * 1.1) * 0.045
		sun_halo.scale = Vector2(2.6 * pulse, 2.6 * pulse)
		
const CLOUD = preload("uid://bxtsenaemt0cq")

func _on_timer_timeout() -> void:
	var cl=CLOUD.instantiate()
	add_child(cl)
