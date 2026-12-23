extends Node2D

const ARENA_HALF := Vector2(1450.0, 1050.0)
const BOSS_TIMES := [90.0, 180.0, 270.0] # 1:30, 3:00, 4:30

var _arena: ArenaBackground
var _player: Player
var _world_layer: Node2D
var _fx_layer: Node2D

var _elapsed: float = 0.0
var _spawn_timer: float = 0.6
var _next_boss_idx: int = 0
var _victory_shown: bool = false
var _endless_mode: bool = false
var _game_over: bool = false
var _paused_by_user: bool = false
var _pending_levelups: int = 0
var _levelup_open: bool = false
var _levelup_choices: Array[String] = []
var _active_boss: Enemy = null

# UI nodes
var _hud_layer: CanvasLayer
var _xp_bar: ProgressBar
var _hp_bar: ProgressBar
var _hp_label: Label
var _lvl_label: Label
var _timer_label: Label
var _kills_label: Label
var _gold_label: Label
var _dash_label: Label
var _slots_hbox: HBoxContainer
var _boss_panel: PanelContainer
var _boss_name_label: Label
var _boss_bar: ProgressBar
var _banner_label: Label
var _banner_timer: float = 0.0
var _mute_btn: Button

var _modal_layer: CanvasLayer
var _modal_backdrop: ColorRect
var _levelup_panel: PanelContainer
var _levelup_cards_hbox: HBoxContainer
var _end_panel: PanelContainer
var _end_title: Label
var _end_stats: Label
var _continue_btn: Button
var _pause_panel: PanelContainer

var _explosion_frames: SpriteFrames
var _dust_frames: SpriteFrames
var _heal_frames: SpriteFrames

func _ready() -> void:
	get_tree().paused = false
	AudioManager.play_music("battle")
	AudioManager.mute_changed.connect(_on_mute_changed)

	_explosion_frames = SpriteHelper.build_strip_frames("res://assets/sprites/fx/explosion_01.png", 8, 16.0, false, "play")
	_dust_frames = SpriteHelper.build_strip_frames("res://assets/sprites/fx/dust_01.png", 8, 14.0, false, "play")
	_heal_frames = SpriteHelper.build_strip_frames("res://assets/sprites/heroes/monk/heal_effect.png", 11, 16.0, false, "play")

	_arena = ArenaBackground.new()
	_arena.setup(ARENA_HALF)
	add_child(_arena)

	_world_layer = Node2D.new()
	add_child(_world_layer)

	_fx_layer = Node2D.new()
	_fx_layer.z_index = 28
	add_child(_fx_layer)

	_player = Player.new()
	_player.setup(GameData.selected_hero, _world_layer, ARENA_HALF)
	_player.stats_changed.connect(_refresh_hud)
	_player.level_up_requested.connect(_on_level_up_requested)
	_player.died.connect(_on_player_died)
	_player.effect_requested.connect(_on_effect_requested)
	_world_layer.add_child(_player)

	_build_hud()
	_build_modals()
	_refresh_hud()
	_show_banner("NIGHTFALL BEGINS  •  SURVIVE 05:00", Color(0.56, 0.92, 0.98), 3.0)

func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_label:
			_banner_label.modulate.a = clampf(_banner_timer, 0.0, 1.0)
			if _banner_timer <= 0.0:
				_banner_label.visible = false

	if _game_over or get_tree().paused:
		return

	_elapsed += delta
	_update_boss_bar()
	_update_spawning(delta)

	# Timer label
	if _endless_mode:
		_timer_label.text = "%s  (ENDLESS)" % GameData.format_time(_elapsed)
	else:
		_timer_label.text = "%s / %s" % [GameData.format_time(_elapsed), GameData.format_time(GameData.SURVIVAL_GOAL_SECONDS)]

	# Dash indicator
	if _player.dash_cooldown <= 0.0:
		_dash_label.text = "DASH: READY [Space]"
		_dash_label.add_theme_color_override("font_color", Color(0.48, 0.95, 0.72))
	else:
		_dash_label.text = "DASH: %.1fs" % _player.dash_cooldown
		_dash_label.add_theme_color_override("font_color", Color(0.68, 0.72, 0.78))

	# Boss triggers
	if _next_boss_idx < BOSS_TIMES.size() and _elapsed >= BOSS_TIMES[_next_boss_idx]:
		_next_boss_idx += 1
		_spawn_boss()
	elif _endless_mode and _elapsed > 300.0 and int(_elapsed) % 100 == 0 and (not is_instance_valid(_active_boss) or _active_boss.is_dead):
		_spawn_boss()

	# Victory check at 5:00
	if not _victory_shown and not _endless_mode and _elapsed >= GameData.SURVIVAL_GOAL_SECONDS:
		_victory_shown = true
		_show_victory()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_mute"):
		AudioManager.toggle_mute()
		return
	if _levelup_open:
		if event is InputEventKey and event.pressed and not event.echo:
			var kc: int = (event as InputEventKey).keycode
			if kc == KEY_1 and _levelup_choices.size() >= 1:
				_pick_upgrade(_levelup_choices[0])
			elif kc == KEY_2 and _levelup_choices.size() >= 2:
				_pick_upgrade(_levelup_choices[1])
			elif kc == KEY_3 and _levelup_choices.size() >= 3:
				_pick_upgrade(_levelup_choices[2])
		return
	if event.is_action_pressed("pause") and not _game_over and not _victory_shown:
		_toggle_pause()

func _update_spawning(delta: float) -> void:
	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return

	var current_count := get_tree().get_nodes_in_group("enemies").size()
	var max_enemies := mini(95, 22 + int(_elapsed * 0.28))
	if current_count >= max_enemies:
		_spawn_timer = 0.45
		return

	var minute := _elapsed / 60.0
	var batch := 1 + int(minute * 1.15)
	if minute >= 2.5:
		batch += 1
	batch = mini(batch, max_enemies - current_count)

	var hp_scale := 1.0 + minute * 0.26
	var dmg_scale := 1.0 + minute * 0.14

	for i in batch:
		var kind := _choose_enemy_kind(minute)
		var pos := _get_spawn_position()
		_spawn_enemy(kind, pos, hp_scale, dmg_scale)

	_spawn_timer = maxf(0.42, 1.38 - minute * 0.2)

func _choose_enemy_kind(minute: float) -> String:
	var r := randf()
	if minute < 0.7:
		return "hallokin" if r < 0.8 else "shadeflit"
	elif minute < 1.5:
		if r < 0.50:
			return "hallokin"
		elif r < 0.82:
			return "shadeflit"
		return "black_pawn"
	elif minute < 2.8:
		if r < 0.30:
			return "hallokin"
		elif r < 0.58:
			return "shadeflit"
		elif r < 0.80:
			return "black_pawn"
		return "huntress"
	else:
		if r < 0.22:
			return "hallokin"
		elif r < 0.44:
			return "shadeflit"
		elif r < 0.64:
			return "black_pawn"
		elif r < 0.84:
			return "huntress"
		return "red_warrior"

func _get_spawn_position() -> Vector2:
	# 35% spawn near an Abyssal Gate, 65% around player off-screen ring
	if randf() < 0.35 and _arena.gate_positions.size() > 0:
		var gp: Vector2 = _arena.gate_positions[randi() % _arena.gate_positions.size()]
		if gp.distance_to(_player.global_position) > 260.0:
			return gp + Vector2(randf_range(-40, 40), randf_range(10, 45))
	var ang := randf() * TAU
	var dist := randf_range(520.0, 680.0)
	var pos := _player.global_position + Vector2.from_angle(ang) * dist
	pos.x = clampf(pos.x, -ARENA_HALF.x + 64.0, ARENA_HALF.x - 64.0)
	pos.y = clampf(pos.y, -ARENA_HALF.y + 64.0, ARENA_HALF.y - 64.0)
	return pos

func _spawn_enemy(kind: String, pos: Vector2, hp_scale: float, dmg_scale: float) -> Enemy:
	var e := Enemy.new()
	e.setup(kind, pos, _player, hp_scale, dmg_scale)
	e.killed.connect(_on_enemy_killed)
	e.damaged.connect(_on_enemy_damaged)
	_world_layer.add_child(e)
	return e

func _spawn_boss() -> void:
	var minute := _elapsed / 60.0
	var hp_scale := 1.0 + maxf(0.0, minute - 1.0) * 0.45
	var pos := _get_spawn_position()
	_active_boss = _spawn_enemy("boss", pos, hp_scale, 1.0 + minute * 0.1)
	AudioManager.play_sfx("boss_spawn", 1.0, 1.0)
	AudioManager.play_music("boss")
	_player.add_shake(10.0)
	_show_banner("SHADOWED WETLANDS BOSS AWAKENS!", Color(0.95, 0.42, 0.92), 3.2)

func _on_enemy_damaged(amount: float, pos: Vector2, is_crit: bool) -> void:
	var ft := FloatingText.new()
	var col := Color(1.0, 0.86, 0.34) if is_crit else Color(0.98, 0.96, 0.92)
	var sz := 22 if is_crit else 16
	ft.setup(pos + Vector2(randf_range(-10, 10), randf_range(-8, 6)), str(int(roundf(amount))), col, sz)
	_fx_layer.add_child(ft)

func _on_enemy_killed(_kind: String, pos: Vector2, xp: float, gold_chance: float, meat_chance: float, is_boss: bool) -> void:
	_player.kills += 1
	_spawn_one_shot_fx(_dust_frames, pos + Vector2(0, 8), 1.05 if not is_boss else 2.2)

	if is_boss:
		_spawn_one_shot_fx(_explosion_frames, pos, 2.0)
		_player.add_shake(11.0)
		_show_banner("BOSS VANQUISHED!  +LOOT BURST", Color(1.0, 0.84, 0.34), 2.8)
		AudioManager.play_music("battle")
		# Shower of high-value XP gems + gold + meat!
		for i in 8:
			var p := Pickup.new()
			p.setup(pos + Vector2.from_angle(float(i) * TAU / 8.0) * 34.0, "xp", 8.0, _player)
			_world_layer.add_child(p)
		for i in 4:
			var g := Pickup.new()
			g.setup(pos + Vector2(randf_range(-40, 40), randf_range(-40, 40)), "gold", 15.0, _player)
			_world_layer.add_child(g)
		var m := Pickup.new()
		m.setup(pos, "meat", 0.55, _player)
		_world_layer.add_child(m)
	else:
		var xp_p := Pickup.new()
		xp_p.setup(pos, "xp", xp, _player)
		_world_layer.add_child(xp_p)
		if randf() < gold_chance:
			var g := Pickup.new()
			g.setup(pos + Vector2(randf_range(-14, 14), randf_range(-14, 14)), "gold", 5.0, _player)
			_world_layer.add_child(g)
		if randf() < meat_chance:
			var m := Pickup.new()
			m.setup(pos + Vector2(randf_range(-12, 12), randf_range(-12, 12)), "meat", 0.35, _player)
			_world_layer.add_child(m)

	_refresh_hud()

func _on_effect_requested(kind: String, pos: Vector2, param: float) -> void:
	match kind:
		"explosion":
			_spawn_one_shot_fx(_explosion_frames, pos, maxf(0.8, param * 1.45))
		"dust":
			_spawn_one_shot_fx(_dust_frames, pos, param)
		"heal_aura":
			_spawn_one_shot_fx(_heal_frames, pos, maxf(0.8, param))
		"heal_text":
			var ft := FloatingText.new()
			ft.setup(pos, "+%d HP" % int(param), Color(0.45, 0.98, 0.58), 20)
			_fx_layer.add_child(ft)

func _spawn_one_shot_fx(frames: SpriteFrames, pos: Vector2, sc: float) -> void:
	var sp := AnimatedSprite2D.new()
	sp.sprite_frames = frames
	sp.animation = "play"
	sp.position = pos
	sp.scale = Vector2(sc, sc)
	sp.animation_finished.connect(sp.queue_free)
	sp.play()
	_fx_layer.add_child(sp)

func _on_level_up_requested(_new_level: int) -> void:
	_pending_levelups += 1
	if not _levelup_open and not _game_over:
		_open_levelup_modal()

func _open_levelup_modal() -> void:
	if _pending_levelups <= 0:
		return
	_pending_levelups -= 1
	_levelup_open = true
	get_tree().paused = true
	_modal_backdrop.visible = true
	_levelup_panel.visible = true
	_end_panel.visible = false
	_pause_panel.visible = false

	for c in _levelup_cards_hbox.get_children():
		c.queue_free()

	_levelup_choices = _player.get_upgrade_choices(3)
	for i in _levelup_choices.size():
		var uid := _levelup_choices[i]
		var info: Dictionary = GameData.UPGRADES[uid]
		var utype := String(info["type"])
		var cur_lvl := int(_player.weapons.get(uid, _player.passives.get(uid, 0)))
		var accent: Color = info["color"]

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(240, 275)
		card.add_theme_stylebox_override("panel", SpriteHelper.make_panel_style(Color(0.11, 0.14, 0.2, 0.98), accent, 3, 12, 14, 14))
		_levelup_cards_hbox.add_child(card)

		var cv := VBoxContainer.new()
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.add_theme_constant_override("separation", 10)
		card.add_child(cv)

		var key_badge := Label.new()
		var badge_text := "NEW WEAPON" if utype == "weapon" and cur_lvl == 0 else ("LV. %d → %d" % [cur_lvl, cur_lvl + 1] if utype != "consumable" else "INSTANT")
		if utype == "passive" and cur_lvl == 0:
			badge_text = "NEW PASSIVE"
		key_badge.text = "[%d]  %s" % [i + 1, badge_text]
		key_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key_badge.add_theme_font_size_override("font_size", 12)
		key_badge.add_theme_color_override("font_color", accent)
		cv.add_child(key_badge)

		var icon_rect := TextureRect.new()
		icon_rect.texture = SpriteHelper.get_tex(String(info["icon"]))
		icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_rect.custom_minimum_size = Vector2(68, 68)
		icon_rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		cv.add_child(icon_rect)

		var name_lbl := Label.new()
		name_lbl.text = String(info["name"])
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.add_theme_font_size_override("font_size", 20)
		name_lbl.add_theme_color_override("font_color", Color(0.98, 0.95, 0.88))
		cv.add_child(name_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = String(info["desc_new"] if cur_lvl == 0 else info["desc_up"])
		desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc_lbl.add_theme_font_size_override("font_size", 13)
		desc_lbl.add_theme_color_override("font_color", Color(0.84, 0.87, 0.92))
		cv.add_child(desc_lbl)

		var btn := Button.new()
		btn.text = "CHOOSE"
		SpriteHelper.style_button(btn, accent.darkened(0.55), accent, 15)
		btn.pressed.connect(func(): _pick_upgrade(uid))
		cv.add_child(btn)

func _pick_upgrade(uid: String) -> void:
	AudioManager.play_sfx("click")
	_player.apply_upgrade(uid)
	_levelup_open = false
	_levelup_panel.visible = false
	_modal_backdrop.visible = false
	if _pending_levelups > 0:
		_open_levelup_modal()
	else:
		get_tree().paused = false

func _on_player_died() -> void:
	_game_over = true
	GameData.save_run(_elapsed, _player.gold, _player.kills)
	get_tree().paused = true
	_modal_backdrop.visible = true
	_end_panel.visible = true
	_levelup_panel.visible = false
	_pause_panel.visible = false
	_continue_btn.visible = false
	_end_title.text = "FALLEN IN SHADOW"
	_end_title.add_theme_color_override("font_color", Color(0.98, 0.38, 0.38))
	_end_stats.text = "Survived: %s\nLevel Reached: %d\nEnemies Slain: %d\nGold Earned: %d\nBest Time: %s" % [
		GameData.format_time(_elapsed), _player.level, _player.kills, _player.gold, GameData.format_time(GameData.best_time)
	]

func _show_victory() -> void:
	GameData.save_run(_elapsed, _player.gold, _player.kills)
	AudioManager.play_sfx("victory", 1.0, 0.0)
	get_tree().paused = true
	_modal_backdrop.visible = true
	_end_panel.visible = true
	_levelup_panel.visible = false
	_pause_panel.visible = false
	_continue_btn.visible = true
	_end_title.text = "DAWN SURVIVED!"
	_end_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	_end_stats.text = "Time: %s  (Victory Goal Met!)\nLevel: %d\nEnemies Slain: %d\nGold Earned: %d\nBest Time: %s" % [
		GameData.format_time(_elapsed), _player.level, _player.kills, _player.gold, GameData.format_time(GameData.best_time)
	]

func _toggle_pause() -> void:
	_paused_by_user = not _paused_by_user
	get_tree().paused = _paused_by_user
	_modal_backdrop.visible = _paused_by_user
	_pause_panel.visible = _paused_by_user
	AudioManager.play_sfx("click")

func _refresh_hud() -> void:
	if not is_instance_valid(_player) or not _hp_bar:
		return
	_hp_bar.max_value = _player.max_hp
	_hp_bar.value = _player.hp
	_hp_label.text = "%d / %d" % [int(ceilf(_player.hp)), int(_player.max_hp)]
	_xp_bar.max_value = _player.xp_to_next
	_xp_bar.value = _player.xp
	_lvl_label.text = "LV %d" % _player.level
	_kills_label.text = "Kills: %d" % _player.kills
	_gold_label.text = "Gold: %d" % _player.gold

	# Rebuild compact weapon/passive slot badges
	for c in _slots_hbox.get_children():
		c.queue_free()
	for wid in _player.weapons.keys():
		_add_slot_badge(wid, int(_player.weapons[wid]), true)
	for pid in _player.passives.keys():
		_add_slot_badge(pid, int(_player.passives[pid]), false)

func _add_slot_badge(uid: String, lvl: int, is_weapon: bool) -> void:
	var info: Dictionary = GameData.UPGRADES.get(uid, {})
	if info.is_empty():
		return
	var p := PanelContainer.new()
	var border: Color = (info["color"] as Color) if is_weapon else Color(0.55, 0.62, 0.72)
	p.add_theme_stylebox_override("panel", SpriteHelper.make_panel_style(Color(0.08, 0.11, 0.16, 0.88), border, 2, 6, 4, 4))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 3)
	p.add_child(hb)
	var icon := TextureRect.new()
	icon.texture = SpriteHelper.get_tex(String(info["icon"]))
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(22, 22)
	hb.add_child(icon)
	var l := Label.new()
	l.text = str(lvl)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color(0.96, 0.94, 0.88))
	hb.add_child(l)
	_slots_hbox.add_child(p)

func _update_boss_bar() -> void:
	if is_instance_valid(_active_boss) and not _active_boss.is_dead:
		_boss_panel.visible = true
		_boss_name_label.text = _active_boss.enemy_name.to_upper()
		_boss_bar.max_value = _active_boss.max_hp
		_boss_bar.value = maxf(0.0, _active_boss.hp)
	else:
		_boss_panel.visible = false

func _show_banner(text: String, col: Color, dur: float) -> void:
	if not _banner_label:
		return
	_banner_label.text = text
	_banner_label.add_theme_color_override("font_color", col)
	_banner_label.modulate.a = 1.0
	_banner_label.visible = true
	_banner_timer = dur

func _on_mute_changed(muted: bool) -> void:
	if _mute_btn:
		_mute_btn.text = "MUTE" if not muted else "OFF"

func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	# Full-width top XP bar
	_xp_bar = ProgressBar.new()
	_xp_bar.show_percentage = false
	_xp_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_xp_bar.offset_bottom = 12.0
	_xp_bar.add_theme_stylebox_override("background", SpriteHelper.make_button_style(Color(0.06, 0.08, 0.12, 0.92), Color(0.22, 0.34, 0.44), 0, 1))
	_xp_bar.add_theme_stylebox_override("fill", SpriteHelper.make_button_style(Color(0.24, 0.78, 0.98), Color(0.65, 0.95, 1.0), 0, 0))
	_hud_layer.add_child(_xp_bar)

	# Top-left status box (HP, Level, Dash, Slots)
	var left_v := VBoxContainer.new()
	left_v.position = Vector2(18, 22)
	left_v.add_theme_constant_override("separation", 6)
	_hud_layer.add_child(left_v)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	left_v.add_child(hp_row)

	_lvl_label = Label.new()
	_lvl_label.text = "LV 1"
	_lvl_label.add_theme_font_size_override("font_size", 19)
	_lvl_label.add_theme_color_override("font_color", Color(0.98, 0.86, 0.4))
	_lvl_label.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.1))
	_lvl_label.add_theme_constant_override("outline_size", 5)
	hp_row.add_child(_lvl_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(210, 22)
	_hp_bar.add_theme_stylebox_override("background", SpriteHelper.make_button_style(Color(0.14, 0.06, 0.08, 0.92), Color(0.68, 0.48, 0.34), 6, 2))
	_hp_bar.add_theme_stylebox_override("fill", SpriteHelper.make_button_style(Color(0.88, 0.24, 0.26), Color(1.0, 0.56, 0.42), 5, 0))
	hp_row.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "140 / 140"
	_hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_label.add_theme_font_size_override("font_size", 12)
	_hp_label.add_theme_color_override("font_color", Color(1, 1, 1))
	_hp_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_hp_label.add_theme_constant_override("outline_size", 3)
	_hp_bar.add_child(_hp_label)

	_dash_label = Label.new()
	_dash_label.text = "DASH: READY [Space]"
	_dash_label.add_theme_font_size_override("font_size", 12)
	_dash_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_dash_label.add_theme_constant_override("outline_size", 3)
	left_v.add_child(_dash_label)

	_slots_hbox = HBoxContainer.new()
	_slots_hbox.add_theme_constant_override("separation", 5)
	left_v.add_child(_slots_hbox)

	# Top-center Timer
	_timer_label = Label.new()
	_timer_label.text = "00:00 / 05:00"
	_timer_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_timer_label.offset_top = 18.0
	_timer_label.offset_bottom = 52.0
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.add_theme_font_size_override("font_size", 28)
	_timer_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.88))
	_timer_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.09))
	_timer_label.add_theme_constant_override("outline_size", 7)
	_hud_layer.add_child(_timer_label)

	# Boss HP bar (hidden until boss spawns)
	_boss_panel = PanelContainer.new()
	_boss_panel.visible = false
	_boss_panel.anchor_left = 0.5
	_boss_panel.anchor_right = 0.5
	_boss_panel.anchor_top = 0.0
	_boss_panel.anchor_bottom = 0.0
	_boss_panel.offset_left = -240.0
	_boss_panel.offset_right = 240.0
	_boss_panel.offset_top = 60.0
	_boss_panel.offset_bottom = 114.0
	_boss_panel.add_theme_stylebox_override("panel", SpriteHelper.make_panel_style(Color(0.11, 0.05, 0.14, 0.9), Color(0.84, 0.34, 0.92), 2, 8, 10, 6))
	_hud_layer.add_child(_boss_panel)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	_boss_panel.add_child(bv)

	_boss_name_label = Label.new()
	_boss_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name_label.add_theme_font_size_override("font_size", 14)
	_boss_name_label.add_theme_color_override("font_color", Color(0.96, 0.72, 1.0))
	bv.add_child(_boss_name_label)

	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.custom_minimum_size = Vector2(456, 16)
	_boss_bar.add_theme_stylebox_override("background", SpriteHelper.make_button_style(Color(0.16, 0.06, 0.2), Color(0.45, 0.2, 0.52), 4, 1))
	_boss_bar.add_theme_stylebox_override("fill", SpriteHelper.make_button_style(Color(0.88, 0.22, 0.68), Color(1.0, 0.55, 0.9), 4, 0))
	bv.add_child(_boss_bar)

	# Top-right stats & buttons
	var right_h := HBoxContainer.new()
	right_h.anchor_left = 1.0
	right_h.anchor_right = 1.0
	right_h.anchor_top = 0.0
	right_h.anchor_bottom = 0.0
	right_h.offset_left = -350.0
	right_h.offset_right = -18.0
	right_h.offset_top = 20.0
	right_h.offset_bottom = 58.0
	right_h.alignment = BoxContainer.ALIGNMENT_END
	right_h.add_theme_constant_override("separation", 12)
	_hud_layer.add_child(right_h)

	_kills_label = Label.new()
	_kills_label.text = "Kills: 0"
	_kills_label.add_theme_font_size_override("font_size", 16)
	_kills_label.add_theme_color_override("font_color", Color(0.96, 0.86, 0.84))
	_kills_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_kills_label.add_theme_constant_override("outline_size", 4)
	right_h.add_child(_kills_label)

	_gold_label = Label.new()
	_gold_label.text = "Gold: 0"
	_gold_label.add_theme_font_size_override("font_size", 16)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	_gold_label.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_gold_label.add_theme_constant_override("outline_size", 4)
	right_h.add_child(_gold_label)

	_mute_btn = Button.new()
	_mute_btn.text = "MUTE" if not AudioManager.muted else "OFF"
	_mute_btn.custom_minimum_size = Vector2(64, 32)
	SpriteHelper.style_button(_mute_btn, Color(0.14, 0.18, 0.24, 0.9), Color(0.45, 0.58, 0.68), 12)
	_mute_btn.pressed.connect(func(): AudioManager.toggle_mute())
	right_h.add_child(_mute_btn)

	var pause_btn := Button.new()
	pause_btn.text = "II"
	pause_btn.custom_minimum_size = Vector2(40, 32)
	SpriteHelper.style_button(pause_btn, Color(0.14, 0.18, 0.24, 0.9), Color(0.45, 0.58, 0.68), 13)
	pause_btn.pressed.connect(func():
		if not _levelup_open and not _game_over and not _victory_shown:
			_toggle_pause()
	)
	right_h.add_child(pause_btn)

	# Event banner (lower-center)
	_banner_label = Label.new()
	_banner_label.visible = false
	_banner_label.anchor_left = 0.5
	_banner_label.anchor_right = 0.5
	_banner_label.anchor_top = 1.0
	_banner_label.anchor_bottom = 1.0
	_banner_label.offset_left = -420.0
	_banner_label.offset_right = 420.0
	_banner_label.offset_top = -96.0
	_banner_label.offset_bottom = -54.0
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 24)
	_banner_label.add_theme_color_override("font_outline_color", Color(0.04, 0.05, 0.08))
	_banner_label.add_theme_constant_override("outline_size", 7)
	_hud_layer.add_child(_banner_label)

func _build_modals() -> void:
	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 20
	_modal_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_modal_layer)

	_modal_backdrop = ColorRect.new()
	_modal_backdrop.visible = false
	_modal_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_backdrop.color = Color(0.02, 0.04, 0.07, 0.72)
	_modal_layer.add_child(_modal_backdrop)

	# Level-Up Panel
	_levelup_panel = PanelContainer.new()
	_levelup_panel.visible = false
	_levelup_panel.set_anchors_preset(Control.PRESET_CENTER)
	_levelup_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_levelup_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_levelup_panel.add_theme_stylebox_override("panel", SpriteHelper.make_panel_style(Color(0.09, 0.12, 0.18, 0.96), Color(0.95, 0.82, 0.36), 3, 14, 24, 22))
	_modal_layer.add_child(_levelup_panel)

	var lv := VBoxContainer.new()
	lv.alignment = BoxContainer.ALIGNMENT_CENTER
	lv.add_theme_constant_override("separation", 18)
	_levelup_panel.add_child(lv)

	var lt := Label.new()
	lt.text = "LEVEL UP!  CHOOSE AN UPGRADE"
	lt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lt.add_theme_font_size_override("font_size", 30)
	lt.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	lv.add_child(lt)

	_levelup_cards_hbox = HBoxContainer.new()
	_levelup_cards_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_levelup_cards_hbox.add_theme_constant_override("separation", 18)
	lv.add_child(_levelup_cards_hbox)

	# Pause Panel
	_pause_panel = PanelContainer.new()
	_pause_panel.visible = false
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pause_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pause_panel.custom_minimum_size = Vector2(360, 260)
	_pause_panel.add_theme_stylebox_override("panel", SpriteHelper.make_panel_style(Color(0.09, 0.12, 0.18, 0.97), Color(0.55, 0.78, 0.92), 3, 14, 26, 24))
	_modal_layer.add_child(_pause_panel)

	var pv := VBoxContainer.new()
	pv.alignment = BoxContainer.ALIGNMENT_CENTER
	pv.add_theme_constant_override("separation", 14)
	_pause_panel.add_child(pv)

	var pt := Label.new()
	pt.text = "PAUSED"
	pt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pt.add_theme_font_size_override("font_size", 34)
	pt.add_theme_color_override("font_color", Color(0.98, 0.94, 0.84))
	pv.add_child(pt)

	var resume_btn := Button.new()
	resume_btn.text = "RESUME"
	SpriteHelper.style_button(resume_btn, Color(0.18, 0.46, 0.56), Color(0.56, 0.9, 0.98), 18)
	resume_btn.pressed.connect(func(): _toggle_pause())
	pv.add_child(resume_btn)

	var p_retry := Button.new()
	p_retry.text = "RESTART"
	SpriteHelper.style_button(p_retry, Color(0.24, 0.24, 0.34), Color(0.76, 0.78, 0.88), 16)
	p_retry.pressed.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	pv.add_child(p_retry)

	var p_menu := Button.new()
	p_menu.text = "MAIN MENU"
	SpriteHelper.style_button(p_menu, Color(0.26, 0.16, 0.2), Color(0.78, 0.52, 0.58), 16)
	p_menu.pressed.connect(func():
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	)
	pv.add_child(p_menu)

	# Game Over / Victory Panel
	_end_panel = PanelContainer.new()
	_end_panel.visible = false
	_end_panel.set_anchors_preset(Control.PRESET_CENTER)
	_end_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_end_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_end_panel.custom_minimum_size = Vector2(420, 340)
	_end_panel.add_theme_stylebox_override("panel", SpriteHelper.make_panel_style(Color(0.09, 0.11, 0.17, 0.97), Color(0.95, 0.82, 0.36), 3, 14, 28, 24))
	_modal_layer.add_child(_end_panel)

	var ev := VBoxContainer.new()
	ev.alignment = BoxContainer.ALIGNMENT_CENTER
	ev.add_theme_constant_override("separation", 14)
	_end_panel.add_child(ev)

	_end_title = Label.new()
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_title.add_theme_font_size_override("font_size", 36)
	ev.add_child(_end_title)

	_end_stats = Label.new()
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_stats.add_theme_font_size_override("font_size", 18)
	_end_stats.add_theme_color_override("font_color", Color(0.9, 0.92, 0.95))
	ev.add_child(_end_stats)

	_continue_btn = Button.new()
	_continue_btn.text = "CONTINUE ENDLESS"
	SpriteHelper.style_button(_continue_btn, Color(0.24, 0.48, 0.32), Color(0.56, 0.95, 0.65), 17)
	_continue_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		_endless_mode = true
		_end_panel.visible = false
		_modal_backdrop.visible = false
		get_tree().paused = false
		_show_banner("ENDLESS NIGHT BEGINS!", Color(1.0, 0.84, 0.34), 2.5)
	)
	ev.add_child(_continue_btn)

	var retry_btn := Button.new()
	retry_btn.text = "PLAY AGAIN"
	SpriteHelper.style_button(retry_btn, Color(0.18, 0.48, 0.62), Color(0.96, 0.84, 0.42), 19)
	retry_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	ev.add_child(retry_btn)

	var menu_btn := Button.new()
	menu_btn.text = "HERO SELECT"
	SpriteHelper.style_button(menu_btn, Color(0.22, 0.22, 0.3), Color(0.68, 0.72, 0.82), 16)
	menu_btn.pressed.connect(func():
		AudioManager.play_sfx("click")
		get_tree().paused = false
		get_tree().change_scene_to_file("res://scenes/title.tscn")
	)
	ev.add_child(menu_btn)
