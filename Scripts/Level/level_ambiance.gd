extends Node2D

const CLOUD := preload("res://Scene/cloud.tscn")

@export var next_level: PackedScene
@export var fade_duration := 1

@onready var sun_halo: Sprite2D = get_node_or_null("Background/Sky/SunHaloOuter") as Sprite2D

var _time := 0.0
var _is_transitioning := false
var _fade_rect: ColorRect


func _ready() -> void:
	_setup_fade_overlay()
	_fade_in()

	var lava_audio := get_node_or_null("Lava/AudioStreamPlayer2D") as AudioStreamPlayer2D
	if lava_audio != null:
		lava_audio.play()


func _process(delta: float) -> void:
	_time += delta

	# Subtle warm breathing glow on the sun halo.
	if is_instance_valid(sun_halo):
		var pulse := 1.0 + sin(_time * 1.1) * 0.045
		sun_halo.scale = Vector2(2.6 * pulse, 2.6 * pulse)


func _setup_fade_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_fade_rect)


func _fade_in() -> void:
	if _fade_rect == null:
		return
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", 0.0, fade_duration)


func _on_timer_timeout() -> void:
	var cl := CLOUD.instantiate()
	add_child(cl)


func _on_area_2d_body_entered(_body: Node2D) -> void:
	if _is_transitioning:
		return

	if next_level == null:
		return

	_is_transitioning = true
	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", 1.0, fade_duration)
	await tween.finished
	if not is_inside_tree():
		return
	get_tree().change_scene_to_packed.call_deferred(next_level)
