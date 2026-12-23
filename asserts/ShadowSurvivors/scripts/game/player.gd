extends CharacterBody2D
class_name Player

signal stats_changed
signal level_up_requested(new_level: int)
signal died
signal effect_requested(kind: String, pos: Vector2, param: float)

var hero_id: String = "warrior"
var max_hp: float = 140.0
var hp: float = 140.0
var base_speed: float = 215.0
var armor: float = 3.0
var regen: float = 0.4
var base_magnet: float = 95.0
var magnet_radius: float = 95.0

var level: int = 1
var xp: float = 0.0
var xp_to_next: float = 6.0
var gold: int = 0
var kills: int = 0

var might_mult: float = 1.0
var speed_mult: float = 1.0
var cooldown_mult: float = 1.0

var weapons: Dictionary = {} # id -> level (1..5)
var passives: Dictionary = {} # id -> level (1..5)

var facing_dir: Vector2 = Vector2.RIGHT
var invuln_timer: float = 0.0
var dash_timer: float = 0.0
var dash_cooldown: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var _attack_anim_timer: float = 0.0
var _flash_timer: float = 0.0
var _shake_amount: float = 0.0
var _regen_accum: float = 0.0
var _is_dead: bool = false

var _sprite: AnimatedSprite2D
var _camera: Camera2D
var _orbit_node: Node2D
var _orbit_angle: float = 0.0
var _orbit_hit_cd: Dictionary = {}
var _orbit_sprites: Array[Sprite2D] = []

var _weapon_timers: Dictionary = {
	"cleave": 0.4,
	"arrows": 0.5,
	"halo": 0.8,
	"blast": 1.2,
	"spears": 1.0,
}

var _slash_arcs: Array[Dictionary] = []
var _halo_pulses: Array[Dictionary] = []
var _arena_half_size: Vector2 = Vector2(1450.0, 1050.0)

var _world_parent: Node2D

func setup(p_hero_id: String, p_world_parent: Node2D, p_arena_half: Vector2) -> void:
	hero_id = p_hero_id if GameData.HEROES.has(p_hero_id) else "warrior"
	_world_parent = p_world_parent
	_arena_half_size = p_arena_half
	var data: Dictionary = GameData.HEROES[hero_id]

	max_hp = float(data["max_hp"])
	hp = max_hp
	base_speed = float(data["speed"])
	armor = float(data["armor"])
	regen = float(data["regen"])
	base_magnet = float(data["magnet"])
	magnet_radius = base_magnet
	z_index = 14
	collision_layer = 1
	collision_mask = 0
	add_to_group("player")

	var sf := SpriteFrames.new()
	if sf.has_animation("default"):
		sf.remove_animation("default")
	SpriteHelper.add_strip_anim(sf, "idle", String(data["idle_path"]), int(data["idle_frames"]), 9.0, true)
	SpriteHelper.add_strip_anim(sf, "run", String(data["run_path"]), int(data["run_frames"]), 11.0, true)
	SpriteHelper.add_strip_anim(sf, "attack", String(data["attack_path"]), int(data["attack_frames"]), 15.0, false)

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = sf
	_sprite.animation = "idle"
	_sprite.play()
	var sc := float(data["scale"])
	_sprite.scale = Vector2(sc, sc)
	add_child(_sprite)

	_orbit_node = Node2D.new()
	_orbit_node.z_index = 16
	add_child(_orbit_node)

	_camera = Camera2D.new()
	_camera.position_smoothing_enabled = true
	_camera.position_smoothing_speed = 7.5
	_camera.limit_left = int(-_arena_half_size.x - 160)
	_camera.limit_right = int(_arena_half_size.x + 160)
	_camera.limit_top = int(-_arena_half_size.y - 160)
	_camera.limit_bottom = int(_arena_half_size.y + 160)
	add_child(_camera)

	var start_w := String(data["start_weapon"])
	weapons[start_w] = 1
	_rebuild_orbit_blades()
	stats_changed.emit()

func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	# Input
	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec.length_squared() > 0.01:
		facing_dir = input_vec.normalized()

	# Dash
	if dash_cooldown > 0.0:
		dash_cooldown -= delta
	if Input.is_action_just_pressed("dash") and dash_cooldown <= 0.0 and dash_timer <= 0.0:
		dash_dir = facing_dir
		dash_timer = 0.16
		dash_cooldown = maxf(0.9, 2.2 - float(passives.get("speed", 0)) * 0.18)
		invuln_timer = maxf(invuln_timer, 0.24)
		AudioManager.play_sfx("dash", randf_range(0.95, 1.15), -2.0)
		effect_requested.emit("dust", global_position + Vector2(0, 14), 1.1)

	if dash_timer > 0.0:
		dash_timer -= delta
		velocity = dash_dir * (base_speed * speed_mult * 2.85)
	else:
		velocity = input_vec * (base_speed * speed_mult)

	global_position += velocity * delta
	global_position.x = clampf(global_position.x, -_arena_half_size.x + 48.0, _arena_half_size.x - 48.0)
	global_position.y = clampf(global_position.y, -_arena_half_size.y + 48.0, _arena_half_size.y - 48.0)

	# Sprite animation
	if _sprite:
		if absf(facing_dir.x) > 0.08:
			_sprite.flip_h = facing_dir.x < 0.0
		if _attack_anim_timer > 0.0:
			_attack_anim_timer -= delta
			if _sprite.animation != "attack":
				_sprite.play("attack")
		elif input_vec.length_squared() > 0.01:
			if _sprite.animation != "run":
				_sprite.play("run")
		else:
			if _sprite.animation != "idle":
				_sprite.play("idle")

	# Timers & regen
	if invuln_timer > 0.0:
		invuln_timer -= delta
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _sprite:
			_sprite.modulate = Color(2.5, 0.7, 0.7) if _flash_timer > 0.0 else Color.WHITE
	if invuln_timer > 0.0 and _flash_timer <= 0.0 and _sprite:
		_sprite.modulate.a = 0.65 if fmod(invuln_timer, 0.14) < 0.07 else 1.0
	elif _sprite and _flash_timer <= 0.0:
		_sprite.modulate.a = 1.0

	if regen > 0.0 and hp < max_hp:
		_regen_accum += regen * delta
		if _regen_accum >= 1.0:
			var heal_amt := floorf(_regen_accum)
			_regen_accum -= heal_amt
			hp = minf(max_hp, hp + heal_amt)
			stats_changed.emit()

	# Camera shake
	if _shake_amount > 0.0:
		_camera.offset = Vector2(randf_range(-_shake_amount, _shake_amount), randf_range(-_shake_amount, _shake_amount))
		_shake_amount = maxf(0.0, _shake_amount - delta * 28.0)
	else:
		_camera.offset = Vector2.ZERO

	# Weapons
	_update_weapons(delta)
	_update_orbit_blades(delta)
	_update_visual_arcs(delta)
	queue_redraw()

func add_shake(amount: float) -> void:
	_shake_amount = maxf(_shake_amount, amount)

func _update_weapons(delta: float) -> void:
	for wid in weapons.keys():
		if wid == "orbit":
			continue
		var lvl := int(weapons[wid])
		_weapon_timers[wid] = float(_weapon_timers.get(wid, 0.0)) - delta
		if float(_weapon_timers[wid]) <= 0.0:
			var base_cd := _fire_weapon(wid, lvl)
			_weapon_timers[wid] = maxf(0.2, base_cd * cooldown_mult)

func _fire_weapon(wid: String, lvl: int) -> float:
	match wid:
		"cleave":
			var target := _find_nearest_enemy(260.0)
			var dir := (target.global_position - global_position).normalized() if target else facing_dir
			var radius := 88.0 + float(lvl - 1) * 18.0
			var dmg := (24.0 + float(lvl - 1) * 10.0) * might_mult
			var half_arc := 1.05 + float(lvl - 1) * 0.12
			_do_cleave(dir, radius, half_arc, dmg)
			if lvl >= 4:
				_do_cleave(-dir, radius * 0.88, half_arc * 0.9, dmg * 0.85)
			_attack_anim_timer = 0.22
			AudioManager.play_sfx("slash", randf_range(0.92, 1.15), -3.0)
			return maxf(0.55, 1.08 - float(lvl - 1) * 0.09)
		"arrows":
			var count := 1 + mini(lvl - 1, 4)
			var targets := _find_nearest_enemies(count, 580.0)
			var pierce := 1 + int(lvl / 2)
			var dmg := (16.0 + float(lvl - 1) * 6.0) * might_mult
			for i in count:
				var d := facing_dir
				if i < targets.size():
					d = (targets[i].global_position - global_position).normalized()
				else:
					var spread := (float(i) - float(count - 1) * 0.5) * 0.18
					d = facing_dir.rotated(spread)
				_spawn_projectile(d, 560.0, dmg, pierce, "arrow")
			_attack_anim_timer = 0.2
			AudioManager.play_sfx("arrow", randf_range(0.94, 1.16), -4.0)
			return maxf(0.45, 0.95 - float(lvl - 1) * 0.06)
		"halo":
			var radius := 92.0 + float(lvl - 1) * 24.0
			var dmg := (15.0 + float(lvl - 1) * 7.0) * might_mult
			_halo_pulses.append({"radius": radius, "elapsed": 0.0, "duration": 0.42})
			effect_requested.emit("heal_aura", global_position, radius / 96.0)
			for n in get_tree().get_nodes_in_group("enemies"):
				var e := n as Enemy
				if not e or e.is_dead:
					continue
				var diff := e.global_position - global_position
				if diff.length() <= radius + e.hit_radius:
					var kb := diff.normalized() * (145.0 + float(lvl) * 18.0)
					e.take_damage(dmg, kb)
			return maxf(0.85, 1.55 - float(lvl - 1) * 0.11)
		"blast":
			var blasts := 1 + int((lvl + 1) / 2)
			var radius := 68.0 + float(lvl - 1) * 12.0
			var dmg := (38.0 + float(lvl - 1) * 14.0) * might_mult
			var pool := _find_nearest_enemies(maxi(blasts * 2, 4), 480.0)
			for i in blasts:
				var pos := global_position + Vector2.from_angle(randf() * TAU) * randf_range(90.0, 260.0)
				if pool.size() > 0:
					var chosen: Enemy = pool[i % pool.size()]
					if is_instance_valid(chosen):
						pos = chosen.global_position
				_do_blast(pos, radius, dmg)
			return maxf(1.35, 2.3 - float(lvl - 1) * 0.16)
		"spears":
			var count := 4 + (lvl - 1) * 2
			var dmg := (20.0 + float(lvl - 1) * 8.0) * might_mult
			var pierce := 2 + int(lvl / 2)
			var base_angle := facing_dir.angle()
			for i in count:
				var ang := base_angle + float(i) * (TAU / float(count))
				_spawn_projectile(Vector2.from_angle(ang), 490.0 + float(lvl) * 24.0, dmg, pierce, "spear")
			AudioManager.play_sfx("arrow", 0.72, -3.0)
			return maxf(1.15, 2.15 - float(lvl - 1) * 0.15)
	return 1.2

func _do_cleave(dir: Vector2, radius: float, half_arc: float, dmg: float) -> void:
	_slash_arcs.append({
		"angle": dir.angle(),
		"radius": radius,
		"half_arc": half_arc,
		"elapsed": 0.0,
		"duration": 0.22,
	})
	var base_ang := dir.angle()
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if not e or e.is_dead:
			continue
		var diff := e.global_position - global_position
		var dist := diff.length()
		if dist <= radius + e.hit_radius:
			var ang_diff := absf(wrapf(diff.angle() - base_ang, -PI, PI))
			if ang_diff <= half_arc or dist < 34.0:
				e.take_damage(dmg, diff.normalized() * 190.0, randf() < 0.16)

func _do_blast(pos: Vector2, radius: float, dmg: float) -> void:
	effect_requested.emit("explosion", pos, radius / 58.0)
	AudioManager.play_sfx("explosion", randf_range(0.88, 1.12), -3.0)
	add_shake(5.5)
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if not e or e.is_dead:
			continue
		var diff := e.global_position - pos
		if diff.length() <= radius + e.hit_radius:
			e.take_damage(dmg, diff.normalized() * 210.0, true)

func _spawn_projectile(dir: Vector2, spd: float, dmg: float, pierce: int, kind: String) -> void:
	if not _world_parent:
		return
	var p := Projectile.new()
	p.setup(global_position + dir * 16.0, dir, spd, dmg, pierce, kind)
	_world_parent.add_child(p)

func _rebuild_orbit_blades() -> void:
	for s in _orbit_sprites:
		if is_instance_valid(s):
			s.queue_free()
	_orbit_sprites.clear()
	var lvl := int(weapons.get("orbit", 0))
	if lvl <= 0:
		return
	var count := 1 + lvl
	var tex := SpriteHelper.get_tex("res://assets/ui/icons/Icon_05.png")
	for i in count:
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.scale = Vector2(0.56, 0.56)
		sp.modulate = Color(0.86, 0.78, 1.0)
		_orbit_node.add_child(sp)
		_orbit_sprites.append(sp)

func _update_orbit_blades(delta: float) -> void:
	var lvl := int(weapons.get("orbit", 0))
	if lvl <= 0 or _orbit_sprites.is_empty():
		return
	var orbit_r := 86.0 + float(lvl - 1) * 9.0
	var rot_spd := 2.8 + float(lvl - 1) * 0.42
	_orbit_angle += rot_spd * delta

	for k in _orbit_hit_cd.keys():
		_orbit_hit_cd[k] = float(_orbit_hit_cd[k]) - delta
		if float(_orbit_hit_cd[k]) <= 0.0:
			_orbit_hit_cd.erase(k)

	var dmg := (16.0 + float(lvl - 1) * 6.5) * might_mult
	var count := _orbit_sprites.size()
	var enemies := get_tree().get_nodes_in_group("enemies")
	for i in count:
		var ang := _orbit_angle + float(i) * (TAU / float(count))
		var local_pos := Vector2.from_angle(ang) * orbit_r
		_orbit_sprites[i].position = local_pos
		_orbit_sprites[i].rotation = ang + PI * 0.25
		var blade_world := global_position + local_pos
		for n in enemies:
			var e := n as Enemy
			if not e or e.is_dead:
				continue
			var id := e.get_instance_id()
			if _orbit_hit_cd.has(id):
				continue
			if blade_world.distance_squared_to(e.global_position) <= pow(22.0 + e.hit_radius, 2.0):
				_orbit_hit_cd[id] = 0.28
				e.take_damage(dmg, (e.global_position - global_position).normalized() * 140.0)

func _update_visual_arcs(delta: float) -> void:
	for i in range(_slash_arcs.size() - 1, -1, -1):
		_slash_arcs[i]["elapsed"] = float(_slash_arcs[i]["elapsed"]) + delta
		if float(_slash_arcs[i]["elapsed"]) >= float(_slash_arcs[i]["duration"]):
			_slash_arcs.remove_at(i)
	for i in range(_halo_pulses.size() - 1, -1, -1):
		_halo_pulses[i]["elapsed"] = float(_halo_pulses[i]["elapsed"]) + delta
		if float(_halo_pulses[i]["elapsed"]) >= float(_halo_pulses[i]["duration"]):
			_halo_pulses.remove_at(i)

func _find_nearest_enemy(max_range: float) -> Enemy:
	var best: Enemy = null
	var best_sq := max_range * max_range
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if not e or e.is_dead:
			continue
		var d_sq := global_position.distance_squared_to(e.global_position)
		if d_sq < best_sq:
			best_sq = d_sq
			best = e
	return best

func _find_nearest_enemies(count: int, max_range: float) -> Array[Enemy]:
	var pairs: Array = []
	var max_sq := max_range * max_range
	for n in get_tree().get_nodes_in_group("enemies"):
		var e := n as Enemy
		if not e or e.is_dead:
			continue
		var d_sq := global_position.distance_squared_to(e.global_position)
		if d_sq <= max_sq:
			pairs.append({"e": e, "d": d_sq})
	pairs.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	var out: Array[Enemy] = []
	for i in mini(count, pairs.size()):
		out.append(pairs[i]["e"])
	return out

func take_damage(raw_amount: float, _from_pos: Vector2) -> void:
	if _is_dead or invuln_timer > 0.0:
		return
	var mitigated := maxf(2.0, raw_amount - armor)
	hp = maxf(0.0, hp - mitigated)
	invuln_timer = 0.58
	_flash_timer = 0.16
	add_shake(7.5)
	AudioManager.play_sfx("player_hurt", randf_range(0.92, 1.08), -1.0)
	stats_changed.emit()
	if hp <= 0.0:
		_is_dead = true
		AudioManager.play_sfx("game_over", 1.0, 0.0)
		died.emit()

func collect_pickup(kind: String, value: float) -> void:
	match kind:
		"xp":
			xp += value
			AudioManager.play_xp_pickup()
			while xp >= xp_to_next:
				xp -= xp_to_next
				level += 1
				xp_to_next = roundf(xp_to_next * 1.32 + 4.0)
				AudioManager.play_sfx("level_up", 1.0, -1.0)
				level_up_requested.emit(level)
		"gold":
			gold += int(value)
			AudioManager.play_sfx("gold", randf_range(0.96, 1.1), -2.0)
		"meat":
			var heal_amt := roundf(max_hp * value)
			hp = minf(max_hp, hp + heal_amt)
			AudioManager.play_sfx("meat", 1.0, -1.0)
			effect_requested.emit("heal_text", global_position + Vector2(0, -34), heal_amt)
	stats_changed.emit()

func apply_upgrade(uid: String) -> void:
	var info: Dictionary = GameData.UPGRADES.get(uid, {})
	if info.is_empty():
		return
	var utype := String(info["type"])
	if utype == "weapon":
		weapons[uid] = int(weapons.get(uid, 0)) + 1
		if uid == "orbit":
			_rebuild_orbit_blades()
	elif utype == "passive":
		passives[uid] = int(passives.get(uid, 0)) + 1
		match uid:
			"might":
				might_mult += 0.20
			"speed":
				speed_mult += 0.12
			"shield":
				max_hp += 25.0
				hp = minf(max_hp, hp + 25.0)
				armor += 2.0
			"chrono":
				cooldown_mult = maxf(0.42, cooldown_mult * 0.88)
			"magnet":
				magnet_radius = base_magnet * (1.0 + float(passives["magnet"]) * 0.45)
	elif utype == "consumable":
		if uid == "feast":
			var heal_amt := roundf(max_hp * 0.55)
			hp = minf(max_hp, hp + heal_amt)
			effect_requested.emit("heal_text", global_position + Vector2(0, -34), heal_amt)
	stats_changed.emit()

func get_upgrade_choices(count: int = 3) -> Array[String]:
	var pool: Array[String] = []
	for uid in GameData.UPGRADES.keys():
		if uid == "feast":
			continue
		var info: Dictionary = GameData.UPGRADES[uid]
		var max_lvl := int(info["max_level"])
		var cur_lvl := int(weapons.get(uid, passives.get(uid, 0)))
		if cur_lvl < max_lvl:
			# Slightly favor leveling owned weapons
			pool.append(uid)
			if cur_lvl > 0 and String(info["type"]) == "weapon":
				pool.append(uid)
	pool.shuffle()
	var chosen: Array[String] = []
	for uid in pool:
		if not chosen.has(uid):
			chosen.append(uid)
			if chosen.size() >= count:
				break
	while chosen.size() < count:
		chosen.append("feast")
	return chosen

func _draw() -> void:
	# Ground shadow
	draw_set_transform(Vector2(0, 22), 0.0, Vector2(1.0, 0.42))
	draw_circle(Vector2.ZERO, 20.0, Color(0, 0, 0, 0.34))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Sunfire halo pulses
	for p in _halo_pulses:
		var t := float(p["elapsed"]) / float(p["duration"])
		var r := float(p["radius"]) * (0.35 + 0.65 * t)
		var alpha := (1.0 - t) * 0.62
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.85, 0.35, alpha * 0.25))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 36, Color(1.0, 0.9, 0.42, alpha), 5.0 * (1.0 - t * 0.5))

	# Knight cleave arcs
	for a in _slash_arcs:
		var t := float(a["elapsed"]) / float(a["duration"])
		var alpha := 1.0 - t
		var r := float(a["radius"])
		var ang := float(a["angle"])
		var half := float(a["half_arc"])
		draw_arc(Vector2.ZERO, r * (0.85 + 0.15 * t), ang - half, ang + half, 20, Color(0.55, 0.9, 1.0, alpha * 0.85), 14.0 * alpha)
		draw_arc(Vector2.ZERO, r * (0.72 + 0.15 * t), ang - half * 0.9, ang + half * 0.9, 20, Color(1.0, 1.0, 1.0, alpha * 0.92), 6.0 * alpha)
