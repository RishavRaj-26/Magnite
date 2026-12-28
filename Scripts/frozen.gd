extends RigidBody2D

const BOX_FROZEN := preload("uid://bo8rivftba08f")

@onready var sprite_2d: Sprite2D = $Sprite2D

var _player_in_range := false
var done=false

func _ready() -> void:
	$Label.visible = false


func _process(_delta: float) -> void:
	if not done and _player_in_range and Input.is_action_just_pressed("active"):
		sprite_2d.texture = BOX_FROZEN
		$Label.visible = false
		_player_in_range = false
		done = true
		$"../AudioStreamPlayer2D".play()


func _on_area_2d_body_entered(_body: Node2D) -> void:
	if not done:
		_player_in_range = true
		$Label.visible = true


func _on_area_2d_body_exited(_body: Node2D) -> void:
	_player_in_range = false
	$Label.visible = false
