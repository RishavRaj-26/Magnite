extends Area2D

@export var bounce_velocity := 720.0

var _sprite: Sprite2D
var _base_scale := Vector2.ONE


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2 
	body_entered.connect(_on_body_entered)
	_sprite = get_node_or_null("Sprite2D") as Sprite2D
	if _sprite != null:
		_base_scale = _sprite.scale


func _on_body_entered(body: Node2D) -> void:
	if body is CharacterBody2D and body.collision_layer & 2:
		body.velocity.y = -bounce_velocity
		_play_bounce_anim()


func _play_bounce_anim() -> void:
	if _sprite == null:
		return
	var tw := create_tween()
	tw.tween_property(_sprite, "scale", Vector2(_base_scale.x * 1.32, _base_scale.y * 0.65), 0.06)
	tw.tween_property(_sprite, "scale", Vector2(_base_scale.x * 0.85, _base_scale.y * 1.22), 0.09)
	tw.tween_property(_sprite, "scale", _base_scale, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
