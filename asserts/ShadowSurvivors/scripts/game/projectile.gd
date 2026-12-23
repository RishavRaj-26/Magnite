extends Node2D
class_name Projectile

var velocity: Vector2 = Vector2.ZERO
var damage: float = 15.0
var pierce: int = 1
var lifetime: float = 1.6
var hit_radius: float = 14.0
var knockback: float = 110.0
var proj_kind: String = "arrow" # "arrow" or "spear"
var hit_ids: Dictionary = {}
var _elapsed: float = 0.0
var _sprite: Sprite2D

func setup(p_pos: Vector2, p_dir: Vector2, p_speed: float, p_damage: float, p_pierce: int, p_kind: String = "arrow") -> void:
	global_position = p_pos
	var d := p_dir.normalized() if p_dir.length_squared() > 0.001 else Vector2.RIGHT
	velocity = d * p_speed
	damage = p_damage
	pierce = p_pierce
	proj_kind = p_kind
	rotation = d.angle()
	z_index = 18

	_sprite = Sprite2D.new()
	if proj_kind == "arrow":
		_sprite.texture = SpriteHelper.get_tex("res://assets/sprites/heroes/archer/arrow.png")
		_sprite.scale = Vector2(0.75, 0.75)
		hit_radius = 16.0
		lifetime = 1.5
		knockback = 95.0
	else:
		_sprite.texture = SpriteHelper.get_tex("res://assets/ui/icons/Icon_05.png")
		_sprite.scale = Vector2(0.55, 0.55)
		_sprite.rotation = PI * 0.25
		_sprite.modulate = Color(0.55, 0.96, 1.0, 1.0)
		hit_radius = 20.0
		lifetime = 1.9
		knockback = 135.0
	add_child(_sprite)

func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()
		return
	global_position += velocity * delta

	var enemies := get_tree().get_nodes_in_group("enemies")
	for node in enemies:
		var enemy := node as Enemy
		if not enemy or enemy.is_dead:
			continue
		var id := enemy.get_instance_id()
		if hit_ids.has(id):
			continue
		var dist_sq := global_position.distance_squared_to(enemy.global_position)
		var r := hit_radius + enemy.hit_radius
		if dist_sq <= r * r:
			hit_ids[id] = true
			enemy.take_damage(damage, velocity.normalized() * knockback)
			pierce -= 1
			if pierce <= 0:
				queue_free()
				return

func _draw() -> void:
	if proj_kind == "spear":
		draw_line(Vector2(-26, 0), Vector2(10, 0), Color(0.45, 0.95, 1.0, 0.45), 6.0)
		draw_circle(Vector2(0, 0), 8.0, Color(0.55, 0.98, 1.0, 0.2))
	else:
		draw_line(Vector2(-18, 0), Vector2(0, 0), Color(0.85, 0.98, 0.85, 0.28), 3.0)
