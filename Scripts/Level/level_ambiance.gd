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


func _on_area_2d_body_entered(body: Node2D) -> void:
	if _is_transitioning:
		return

	_is_transitioning = true
	_absorb_player_into_portal(body)

	if next_level == null:
		return

	var tween := create_tween()
	tween.tween_property(_fade_rect, "color:a", 1.0, fade_duration)
	await tween.finished
	if not is_inside_tree():
		return
	get_tree().change_scene_to_packed.call_deferred(next_level)


func _absorb_player_into_portal(body: Node2D) -> void:
	if not is_instance_valid(body):
		return
	body.set_physics_process(false)
	if body is CharacterBody2D:
		(body as CharacterBody2D).velocity = Vector2.ZERO
	var portal := get_node_or_null("BackgroundDecor/PortalExit") as Node2D
	var win_box := get_node_or_null("Win box") as Node2D
	var target_pos := portal.global_position if portal != null else (win_box.global_position if win_box != null else body.global_position)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_BACK)
	tw.set_ease(Tween.EASE_IN)
	tw.tween_property(body, "global_position", target_pos, 0.35)
	tw.tween_property(body, "scale", Vector2.ZERO, 0.35)
	tw.tween_property(body, "modulate:a", 0.0, 0.32)
	tw.chain().tween_callback(func():
		if is_instance_valid(body):
			body.visible = false
	)
