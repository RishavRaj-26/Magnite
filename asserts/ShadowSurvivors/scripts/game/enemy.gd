extends CharacterBody2D
class_name Enemy

signal killed(enemy_kind: String, pos: Vector2, xp: float, gold_chance: float, meat_chance: float, is_boss: bool)
signal damaged(amount: float, pos: Vector2, is_crit: bool)

var enemy_kind: String = "hallokin"
var enemy_name: String = "Hallokin"
var max_hp: float = 20.0
var hp: float = 20.0
var move_speed: float = 100.0
var contact_damage: float = 8.0
var xp_value: float = 1.0
var gold_chance: float = 0.15
var meat_chance: float = 0.03
var hit_radius: float = 18.0
var is_boss: bool = false
var is_dead: bool = false

var _player: Node2D
var _sprite: AnimatedSprite2D
var _base_offset: Vector2 = Vector2.ZERO
var _base_tint: Color = Color.WHITE
var _flash_timer: float = 0.0
var _knockback_vel: Vector2 = Vector2.ZERO
var _sep_timer: float = 0.0
var _sep_force: Vector2 = Vector2.ZERO
var _boss_lunge_timer: float = 4.5
var _boss_lunge_vel: Vector2 = Vector2.ZERO

func setup(p_kind: String, p_pos: Vector2, p_player: Node2D, hp_scale: float = 1.0, dmg_scale: float = 1.0) -> void:
	enemy_kind = p_kind
	global_position = p_pos
	_player = p_player
	var data: Dictionary = GameData.ENEMIES.get(p_kind, GameData.ENEMIES["hallokin"])
	enemy_name = String(data["name"])
	max_hp = float(data["hp"]) * hp_scale
	hp = max_hp
	move_speed = float(data["speed"])
	contact_damage = float(data["damage"]) * dmg_scale
	xp_value = float(data["xp"])
	gold_chance = float(data["gold_chance"])
	meat_chance = float(data["meat_chance"])
	hit_radius = float(data["radius"])
	is_boss = bool(data["is_boss"])
	_base_offset = data["offset"]
	_base_tint = data["tint"]

	z_index = 12 if is_boss else 10
	collision_layer = 2
	collision_mask = 0
	add_to_group("enemies")
	if is_boss:
		add_to_group("bosses")

	_sprite = AnimatedSprite2D.new()
	var sf := SpriteHelper.build_strip_frames(String(data["run_path"]), int(data["run_frames"]), 10.0, true, "run")
	_sprite.sprite_frames = sf
	_sprite.animation = "run"
	_sprite.play()
	var sc := float(data["scale"])
	_sprite.scale = Vector2(sc, sc)
	_sprite.offset = _base_offset
	_sprite.modulate = _base_tint
	add_child(_sprite)

	_sep_timer = randf() * 0.12

func _physics_process(delta: float) -> void:
	if is_dead or not is_instance_valid(_player):
		return

	var to_player := _player.global_position - global_position
	var dist := to_player.length()
	var dir := to_player / maxf(dist, 0.001)

	# Periodic soft separation so swarms look rich instead of stacking on 1 pixel
	_sep_timer -= delta
	if _sep_timer <= 0.0:
		_sep_timer = 0.14 if not is_boss else 0.25
		_sep_force = _compute_separation()

	var desired_vel := dir * move_speed + _sep_force

	# Boss periodic shadow dash lunge
	if is_boss:
		_boss_lunge_timer -= delta
		if _boss_lunge_timer <= 0.0 and dist > 90.0 and dist < 520.0:
			_boss_lunge_timer = 5.2
			_boss_lunge_vel = dir * 320.0
			_sprite.modulate = Color(1.0, 0.55, 0.85)
		if _boss_lunge_vel.length_squared() > 100.0:
			desired_vel = _boss_lunge_vel
			_boss_lunge_vel *= pow(0.08, delta)

	velocity = desired_vel + _knockback_vel
	_knockback_vel *= pow(0.004, delta)

	global_position += velocity * delta

	if _sprite:
		SpriteHelper.set_sprite_facing(_sprite, dir.x, _base_offset)

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _sprite:
			_sprite.modulate = _base_tint

	# Contact damage check against player
	if dist <= hit_radius + 17.0:
		if _player.has_method("take_damage"):
			_player.take_damage(contact_damage, global_position)

	if is_boss:
		queue_redraw()

func _compute_separation() -> Vector2:
	var force := Vector2.ZERO
	var neighbors := get_tree().get_nodes_in_group("enemies")
	var sep_r := hit_radius * 2.1
	var sep_r_sq := sep_r * sep_r
	var checked := 0
	for n in neighbors:
		if n == self or not is_instance_valid(n):
			continue
		var diff := global_position - (n as Node2D).global_position
		var d_sq := diff.length_squared()
		if d_sq > 1.0 and d_sq < sep_r_sq:
			var d := sqrt(d_sq)
			force += (diff / d) * (1.0 - d / sep_r) * 78.0
			checked += 1
			if checked >= 6:
				break
	return force

func take_damage(amount: float, kb: Vector2 = Vector2.ZERO, is_crit: bool = false) -> void:
	if is_dead:
		return
	hp -= amount
	_knockback_vel += kb * (0.18 if is_boss else 1.0)
	_flash_timer = 0.09
	if _sprite:
		_sprite.modulate = Color(2.4, 2.2, 2.2)
	damaged.emit(amount, global_position + Vector2(0, -hit_radius * 0.9), is_crit)
	AudioManager.play_sfx("hit", randf_range(0.88, 1.18), -6.0)
	if hp <= 0.0:
		die()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	killed.emit(enemy_kind, global_position, xp_value, gold_chance, meat_chance, is_boss)
	queue_free()

func _draw() -> void:
	if is_boss:
		# Menacing dark shadow ring underneath boss
		draw_set_transform(Vector2(0, 22), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, 48.0, Color(0.18, 0.02, 0.25, 0.48))
		draw_arc(Vector2.ZERO, 48.0, 0, TAU, 24, Color(0.85, 0.25, 0.95, 0.45), 3.0)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
