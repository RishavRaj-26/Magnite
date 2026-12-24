extends Node

const BG_MUSIC := preload("res://asserts/Sound/bg.mp3")

var _player: AudioStreamPlayer


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.stream = BG_MUSIC
	_player.volume_db = -12.806
	add_child(_player)
	_player.play()
