extends Sprite2D

var multiplyer:=20
var speed
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	scale.x=randf_range(0.3,0.9)
	scale.y=scale.x
	global_position.x=-1400
	global_position.y=randf_range(0,-640)
	speed=10-scale.x
	
# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	position.x+=speed*delta*multiplyer
	if(position.x>1400):
		queue_free()


	
