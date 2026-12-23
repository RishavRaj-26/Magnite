extends Node2D
class_name Pickup

var kind: String = "xp" # "xp", "gold", "meat"
var value: float = 1.0
var magnetized: bool = false
var _bob_time: float = 0.0
var _sprite: Sprite2D
var _pull_speed: float = 280.0
var _player: Node2D

func setup(p_pos: Vector2, p_kind: String, p_value: float, p_player: Node2D) -> void:
	global_position = p_pos
	kind = p_kind
	value = p_value
	_player = p_player
	_bob_time = randf() * TAU
	z_index = 6
	add_to_group("pickups")

	if kind == "gold":
		_sprite = Sprite2D.new()
		_sprite.texture = SpriteHelper.get_tex("res://assets/sprites/pickups/gold.png")
		_sprite.scale = Vector2(0.75, 0.75)
		add_child(_sprite)
	elif kind == "meat":
		_sprite = Sprite2D.new()
		_sprite.texture = SpriteHelper.get_tex("res://assets/sprites/pickups/meat.png")
		_sprite.scale = Vector2(0.58, 0.58)
		add_child(_sprite)

func _process(delta: float) -> void:
	_bob_time += delta * 4.5
	if not is_instance_valid(_player):
		return
	var dist := global_position.distance_to(_player.global_position)
	var magnet_r := float(_player.get("magnet_radius")) if _player.get("magnet_radius") != null else 100.0
	if dist <= magnet_r:
		magnetized = true
	if magnetized:
		_pull_speed = minf(_pull_speed + 650.0 * delta, 680.0)
		var dir := (_player.global_position - global_position).normalized()
		global_position += dir * _pull_speed * delta
	if dist <= 26.0:
		if _player.has_method("collect_pickup"):
			_player.collect_pickup(kind, value)
		queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var bob_y := sin(_bob_time) * 3.0
	draw_ellipse_shadow(Vector2(0, 9), 9.0 if kind == "xp" else 13.0)
	if _sprite:
		_sprite.position.y = bob_y
		if kind == "meat":
			draw_circle(Vector2(0, bob_y), 17.0, Color(0.95, 0.38, 0.35, 0.16))
		elif kind == "gold":
			draw_circle(Vector2(0, bob_y), 14.0, Color(1.0, 0.85, 0.25, 0.18))
	else:
		# XP Gem crystal
		var col := Color(0.32, 0.86, 1.0)
		var sz := 7.0
		if value >= 6.0:
			col = Color(1.0, 0.82, 0.26)
			sz = 9.5
		elif value >= 3.0:
			col = Color(0.76, 0.45, 1.0)
			sz = 8.2
		draw_circle(Vector2(0, bob_y), sz * 1.55, Color(col.r, col.g, col.b, 0.22))
		var pts := PackedVector2Array([
			Vector2(0, bob_y - sz * 1.25),
			Vector2(sz * 0.85, bob_y),
			Vector2(0, bob_y + sz * 1.25),
			Vector2(-sz * 0.85, bob_y),
		])
		draw_colored_polygon(pts, col)
		draw_polyline(pts + PackedVector2Array([pts[0]]), col.lightened(0.45), 1.4)
		draw_circle(Vector2(-sz * 0.2, bob_y - sz * 0.35), sz * 0.22, Color(1, 1, 1, 0.85))

func draw_ellipse_shadow(center: Vector2, r: float) -> void:
	draw_set_transform(center, 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.28))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
