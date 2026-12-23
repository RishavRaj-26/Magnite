extends Node2D

const BOX_SCENE := preload("uid://baq5fualh3l7m")
var s=false

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	if Input.is_action_pressed("spawn"):
		s=not s
		


func spawn_box(spawn_pos: Vector2) -> void:
	var box := BOX_SCENE.instantiate() as Node2D
	add_child(box)
	box.global_position = spawn_pos


func _on_timer_timeout() -> void:
	if s:
		$Path2D/PathFollow2D.progress_ratio=randf()
		spawn_box($Path2D/PathFollow2D.global_position)
