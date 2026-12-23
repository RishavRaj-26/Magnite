extends Node2D
class_name ArenaBackground

var arena_half_size: Vector2 = Vector2(1450.0, 1050.0)
var gate_positions: Array[Vector2] = []

var _grass_tile: AtlasTexture
var _gate_sprites: Array[Sprite2D] = []
var _time: float = 0.0

func setup(p_half_size: Vector2) -> void:
	arena_half_size = p_half_size
	z_index = -20

	var tilemap_tex := SpriteHelper.get_tex("res://assets/sprites/world/tilemap_grass.png")
	_grass_tile = AtlasTexture.new()
	_grass_tile.atlas = tilemap_tex
	# Seamless interior grass patch in Tiny Swords tilemap (row 1, col 1)
	_grass_tile.region = Rect2(64, 64, 64, 64)

	# 4 Abyssal Gate spawner portals around the arena
	gate_positions = [
		Vector2(-780, -480),
		Vector2(780, -480),
		Vector2(-780, 480),
		Vector2(780, 480),
	]
	var gate_tex := SpriteHelper.get_tex("res://assets/sprites/world/abyssal_gate.png")
	for pos in gate_positions:
		var sp := Sprite2D.new()
		sp.texture = gate_tex
		sp.position = pos
		sp.scale = Vector2(1.55, 1.55)
		sp.z_index = -5
		add_child(sp)
		_gate_sprites.append(sp)

	# Decorative dark fantasy castle & towers near edges
	_add_static_prop("res://assets/sprites/world/castle.png", Vector2(0, -860), 1.0, Color(0.72, 0.76, 0.84), -4)
	_add_static_prop("res://assets/sprites/world/tower.png", Vector2(-1200, -760), 0.95, Color(0.68, 0.72, 0.82), -4)
	_add_static_prop("res://assets/sprites/world/tower.png", Vector2(1200, -760), 0.95, Color(0.68, 0.72, 0.82), -4)
	_add_static_prop("res://assets/sprites/world/tower.png", Vector2(-1200, 760), 0.95, Color(0.68, 0.72, 0.82), -4)
	_add_static_prop("res://assets/sprites/world/tower.png", Vector2(1200, 760), 0.95, Color(0.68, 0.72, 0.82), -4)

	# Deterministic scattered swaying trees, bushes & rocks
	var rng := RandomNumberGenerator.new()
	rng.seed = 4072026
	var tree_frames1 := SpriteHelper.build_strip_frames("res://assets/sprites/world/tree1.png", 8, 6.0, true, "sway")
	var tree_frames2 := SpriteHelper.build_strip_frames("res://assets/sprites/world/tree2.png", 8, 6.0, true, "sway")
	var bush_frames := SpriteHelper.build_strip_frames("res://assets/sprites/world/bush1.png", 8, 5.5, true, "sway")
	var rock1 := SpriteHelper.get_tex("res://assets/sprites/world/rock1.png")
	var rock2 := SpriteHelper.get_tex("res://assets/sprites/world/rock2.png")

	var placed_trees := 0
	var attempts := 0
	while placed_trees < 34 and attempts < 200:
		attempts += 1
		var p := Vector2(rng.randf_range(-arena_half_size.x + 120, arena_half_size.x - 120), rng.randf_range(-arena_half_size.y + 120, arena_half_size.y - 120))
		if p.length() < 260.0:
			continue
		var too_close := false
		for gp in gate_positions:
			if p.distance_to(gp) < 190.0:
				too_close = true
				break
		if too_close:
			continue
		var t := AnimatedSprite2D.new()
		t.sprite_frames = tree_frames1 if rng.randf() < 0.5 else tree_frames2
		t.animation = "sway"
		t.play()
		t.frame = rng.randi_range(0, 7)
		t.position = p
		var sc := rng.randf_range(0.66, 0.92)
		t.scale = Vector2(sc, sc)
		t.modulate = Color(0.56, 0.66, 0.68, 0.96)
		t.z_index = -3
		add_child(t)
		placed_trees += 1

	for i in 26:
		var p := Vector2(rng.randf_range(-arena_half_size.x + 100, arena_half_size.x - 100), rng.randf_range(-arena_half_size.y + 100, arena_half_size.y - 100))
		if p.length() < 180.0:
			continue
		var b := AnimatedSprite2D.new()
		b.sprite_frames = bush_frames
		b.animation = "sway"
		b.play()
		b.frame = rng.randi_range(0, 7)
		b.position = p
		b.scale = Vector2(0.75, 0.75)
		b.modulate = Color(0.58, 0.68, 0.68, 0.95)
		b.z_index = -6
		add_child(b)

	for i in 28:
		var p := Vector2(rng.randf_range(-arena_half_size.x + 80, arena_half_size.x - 80), rng.randf_range(-arena_half_size.y + 80, arena_half_size.y - 80))
		if p.length() < 160.0:
			continue
		var r := Sprite2D.new()
		r.texture = rock1 if i % 2 == 0 else rock2
		r.position = p
		var sc := rng.randf_range(0.85, 1.3)
		r.scale = Vector2(sc, sc)
		r.modulate = Color(0.65, 0.72, 0.78)
		r.z_index = -7
		add_child(r)

	queue_redraw()

func _add_static_prop(path: String, pos: Vector2, sc: float, tint: Color, zi: int) -> void:
	var sp := Sprite2D.new()
	sp.texture = SpriteHelper.get_tex(path)
	sp.position = pos
	sp.scale = Vector2(sc, sc)
	sp.modulate = tint
	sp.z_index = zi
	add_child(sp)

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _draw() -> void:
	# Outer dark abyss backdrop
	var pad := 420.0
	draw_rect(Rect2(-arena_half_size - Vector2(pad, pad), (arena_half_size + Vector2(pad, pad)) * 2.0), Color(0.05, 0.07, 0.08))

	# Tiled twilight grass arena
	if _grass_tile:
		var rect := Rect2(-arena_half_size, arena_half_size * 2.0)
		draw_texture_rect(_grass_tile, rect, true, Color(0.46, 0.56, 0.56))

	# Subtle cobblestone/ritual circle at center spawn
	draw_circle(Vector2.ZERO, 118.0, Color(0.14, 0.19, 0.22, 0.28))
	draw_arc(Vector2.ZERO, 118.0, 0.0, TAU, 48, Color(0.48, 0.74, 0.88, 0.22), 3.0)
	draw_arc(Vector2.ZERO, 86.0, 0.0, TAU, 36, Color(0.48, 0.74, 0.88, 0.16), 2.0)

	# Glowing Abyssal Gate rune pulses
	var pulse := 0.5 + 0.5 * sin(_time * 3.2)
	for gp in gate_positions:
		var portal_center := gp + Vector2(0, 14)
		draw_circle(portal_center, 36.0 + pulse * 10.0, Color(0.22, 0.92, 0.92, 0.18 + pulse * 0.12))
		draw_arc(portal_center, 46.0 + pulse * 8.0, 0.0, TAU, 28, Color(0.32, 0.98, 0.95, 0.28 + pulse * 0.2), 2.5)

	# Arena boundary frame
	var border_rect := Rect2(-arena_half_size, arena_half_size * 2.0)
	draw_rect(border_rect, Color(0.18, 0.28, 0.34, 0.9), false, 8.0)
	draw_rect(border_rect.grow(-8.0), Color(0.42, 0.74, 0.84, 0.28), false, 2.0)
