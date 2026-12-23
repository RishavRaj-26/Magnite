extends Control

var _card_buttons: Dictionary = {}
var _hero_sprites: Dictionary = {}
var _mute_btn: Button
var _bg_time: float = 0.0
var _motes: Array[Dictionary] = []

func _ready() -> void:
	AudioManager.play_music("title")
	AudioManager.mute_changed.connect(_on_mute_changed)

	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in 38:
		_motes.append({
			"pos": Vector2(rng.randf_range(0, 1280), rng.randf_range(0, 720)),
			"spd": rng.randf_range(12.0, 34.0),
			"r": rng.randf_range(1.6, 3.8),
			"alpha": rng.randf_range(0.18, 0.55),
		})

	_build_ui()
	_update_selection()

func _process(delta: float) -> void:
	_bg_time += delta
	for m in _motes:
		var p: Vector2 = m["pos"]
		p.y -= float(m["spd"]) * delta
		p.x += sin(_bg_time * 1.4 + p.y * 0.015) * 10.0 * delta
		if p.y < -12.0:
			p.y = 732.0
			p.x = randf_range(0.0, 1280.0)
		m["pos"] = p
	queue_redraw()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mute"):
		AudioManager.toggle_mute()

func _draw() -> void:
	var vp := get_viewport_rect().size
	# Twilight gradient backdrop
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0.06, 0.08, 0.11))
	draw_circle(Vector2(vp.x * 0.5, vp.y * 0.42), vp.x * 0.46, Color(0.10, 0.16, 0.22, 0.48))
	draw_circle(Vector2(vp.x * 0.5, vp.y * 0.52), vp.x * 0.28, Color(0.14, 0.26, 0.30, 0.24))

	# Subtle tiled grass floor silhouette at bottom
	var grass_tex := SpriteHelper.get_tex("res://assets/sprites/world/tilemap_grass.png")
	if grass_tex:
		var atlas := AtlasTexture.new()
		atlas.atlas = grass_tex
		atlas.region = Rect2(64, 64, 64, 64)
		draw_texture_rect(atlas, Rect2(0, vp.y * 0.68, vp.x, vp.y * 0.32), true, Color(0.24, 0.34, 0.36, 0.35))

	# Drifting shadow/spirit motes
	for m in _motes:
		draw_circle(m["pos"], float(m["r"]), Color(0.45, 0.92, 0.96, float(m["alpha"])))

func _build_ui() -> void:
	# Mute top-right
	_mute_btn = Button.new()
	_mute_btn.anchor_left = 1.0
	_mute_btn.anchor_right = 1.0
	_mute_btn.offset_left = -144.0
	_mute_btn.offset_right = -20.0
	_mute_btn.offset_top = 20.0
	_mute_btn.offset_bottom = 62.0
	_mute_btn.icon = SpriteHelper.get_tex("res://assets/ui/icons/Icon_12.png")
	_mute_btn.expand_icon = true
	SpriteHelper.style_button(_mute_btn, Color(0.14, 0.18, 0.24, 0.92), Color(0.48, 0.62, 0.72), 14)
	_mute_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		AudioManager.toggle_mute()
	)
	add_child(_mute_btn)
	_on_mute_changed(AudioManager.muted)

	# Decorative Abyssal Gates framing the title
	var gate_tex := SpriteHelper.get_tex("res://assets/sprites/world/abyssal_gate.png")
	for gx in [165.0, 1115.0]:
		var g := TextureRect.new()
		g.texture = gate_tex
		g.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		g.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		g.position = Vector2(gx - 110, 468)
		g.size = Vector2(220, 100)
		g.modulate = Color(0.75, 0.95, 0.95, 0.65)
		add_child(g)

	var root_vbox := VBoxContainer.new()
	root_vbox.set_anchors_preset(Control.PRESET_CENTER)
	root_vbox.grow_horizontal = Control.GROW_DIRECTION_BOTH
	root_vbox.grow_vertical = Control.GROW_DIRECTION_BOTH
	root_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	root_vbox.add_theme_constant_override("separation", 18)
	root_vbox.custom_minimum_size = Vector2(900, 600)
	add_child(root_vbox)

	# Title Block
	var title := Label.new()
	title.text = "SHADOW SURVIVORS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 58)
	title.add_theme_color_override("font_color", Color(0.98, 0.93, 0.76))
	title.add_theme_color_override("font_outline_color", Color(0.06, 0.08, 0.14))
	title.add_theme_constant_override("outline_size", 10)
	root_vbox.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Survive the Abyssal Gates  •  5:00 Nightfall Trial"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", Color(0.56, 0.88, 0.94))
	root_vbox.add_child(subtitle)

	# Best stats strip
	if GameData.best_time > 0.0 or GameData.total_gold > 0:
		var stats_lbl := Label.new()
		stats_lbl.text = "Best Time: %s   •   Best Kills: %d   •   Banked Gold: %d" % [
			GameData.format_time(GameData.best_time),
			GameData.best_kills,
			GameData.total_gold,
		]
		stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stats_lbl.add_theme_font_size_override("font_size", 15)
		stats_lbl.add_theme_color_override("font_color", Color(0.96, 0.84, 0.44))
		root_vbox.add_child(stats_lbl)

	# Hero selector cards
	var choose_lbl := Label.new()
	choose_lbl.text = "CHOOSE YOUR HERO"
	choose_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	choose_lbl.add_theme_font_size_override("font_size", 16)
	choose_lbl.add_theme_color_override("font_color", Color(0.82, 0.84, 0.9))
	root_vbox.add_child(choose_lbl)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 20)
	root_vbox.add_child(hbox)

	for hero_id in ["warrior", "archer", "monk"]:
		var data: Dictionary = GameData.HEROES[hero_id]
		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(256, 266)
		hbox.add_child(card)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 8)
		card.add_child(cv)

		# Sprite preview holder
		var preview := Control.new()
		preview.custom_minimum_size = Vector2(120, 100)
		preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(preview)

		var sf := SpriteHelper.build_strip_frames(String(data["idle_path"]), int(data["idle_frames"]), 8.5, true, "idle")
		var sp := AnimatedSprite2D.new()
		sp.sprite_frames = sf
		sp.animation = "idle"
		sp.play()
		sp.position = Vector2(60, 56)
		sp.scale = Vector2(0.95, 0.95)
		preview.add_child(sp)
		_hero_sprites[hero_id] = sp

		var name_lbl := Label.new()
		name_lbl.text = String(data["name"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 22)
		name_lbl.add_theme_color_override("font_color", data["accent"])
		cv.add_child(name_lbl)

		var role_lbl := Label.new()
		role_lbl.text = String(data["role"]).to_upper()
		role_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		role_lbl.add_theme_font_size_override("font_size", 12)
		role_lbl.add_theme_color_override("font_color", Color(0.75, 0.78, 0.85))
		cv.add_child(role_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(data["desc"])
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.88, 0.88, 0.92))
		cv.add_child(desc_lbl)

		var sel_btn := Button.new()
		sel_btn.text = "SELECT"
		SpriteHelper.style_button(sel_btn, Color(0.16, 0.24, 0.34), data["accent"], 14)
		sel_btn.pressed.connect(func():
			AudioManager.play_sfx("click")
			GameData.selected_hero = hero_id
			_update_selection()
		)
		cv.add_child(sel_btn)
		_card_buttons[hero_id] = {"card": card, "btn": sel_btn, "accent": data["accent"]}

	# Play button
	var play_btn := Button.new()
	play_btn.text = "PLAY"
	play_btn.custom_minimum_size = Vector2(240, 58)
	play_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	SpriteHelper.style_button(play_btn, Color(0.18, 0.48, 0.62), Color(0.96, 0.84, 0.42), 26)
	play_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	)
	root_vbox.add_child(play_btn)

	# Controls hint
	var hint := Label.new()
	hint.text = "WASD / Arrows: Move   •   Space / Shift: Dash   •   Weapons Fire Automatically   •   1/2/3: Upgrade   •   Esc / P: Pause"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.68, 0.74, 0.8))
	root_vbox.add_child(hint)

func _update_selection() -> void:
	for hid in _card_buttons.keys():
		var entry: Dictionary = _card_buttons[hid]
		var card: PanelContainer = entry["card"]
		var btn: Button = entry["btn"]
		var accent: Color = entry["accent"]
		var active: bool = (String(hid) == GameData.selected_hero)
		card.add_theme_stylebox_override(
			"panel",
			SpriteHelper.make_panel_style(
				Color(0.14, 0.2, 0.28, 0.96) if active else Color(0.1, 0.12, 0.17, 0.88),
				accent if active else Color(0.28, 0.34, 0.42),
				3 if active else 2,
				12, 14, 14
			)
		)
		btn.text = "SELECTED ✓" if active else "SELECT"
		var sp: AnimatedSprite2D = _hero_sprites[hid]
		sp.modulate = Color(1, 1, 1) if active else Color(0.68, 0.72, 0.78)

func _on_mute_changed(muted: bool) -> void:
	if _mute_btn:
		_mute_btn.text = "MUTED" if muted else "MUSIC"
