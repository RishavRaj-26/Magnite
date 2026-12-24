extends Node2D

## Minimal, diegetic tutorial prompts using real Tiny Swords UI sprites.

const TEX_KEYCAP := preload("res://asserts/Tiny Swords (Free Pack)/UI Elements/UI Elements/Buttons/SmallBlueSquareButton_Regular.png")
const TEX_MOUSE_IDLE := preload("res://asserts/UI/mouse_lmb_idle.png")
const TEX_MOUSE_PRESS := preload("res://asserts/UI/mouse_lmb_press.png")
const TEX_RIBBON_YELLOW := preload("res://asserts/UI/ribbon_yellow.png")
const TEX_RIBBON_BLUE := preload("res://asserts/UI/ribbon_blue.png")
const TEX_RIBBON_RED := preload("res://asserts/UI/ribbon_red.png")

const INK_DARK := Color(0.09, 0.11, 0.16, 1.0)
const INK_LIGHT := Color(0.98, 0.96, 0.90, 1.0)

var _time := 0.0
var _key_a: Node2D
var _key_d: Node2D
var _key_w: Node2D
var _unlock_prompt: Node2D
var _click_prompt: Node2D
var _mouse_icon: Sprite2D
var _exit_sign: Node2D
var _move_cluster: Node2D

var _did_move := false
var _did_jump := false
var _did_unlock := false
var _did_click := false


func _ready() -> void:
	_build_move_keys()
	_build_unlock_prompt()
	_build_lava_tag()
	_build_click_prompt()
	_build_exit_beacon()


func _process(delta: float) -> void:
	_time += delta

	# Live keycap press feedback
	if Input.is_action_pressed("left"):
		_did_move = true
		_press_visual(_key_a, true)
	else:
		_press_visual(_key_a, false)

	if Input.is_action_pressed("right"):
		_did_move = true
		_press_visual(_key_d, true)
	else:
		_press_visual(_key_d, false)

	if Input.is_action_pressed("jump"):
		_did_jump = true
		_press_visual(_key_w, true)
	else:
		_press_visual(_key_w, false)

	# Fade move keys gently out once player has tried moving & jumping
	if _did_move and _did_jump and is_instance_valid(_move_cluster):
		_move_cluster.modulate.a = move_toward(_move_cluster.modulate.a, 0.25, delta * 1.2)

	# Check if any box has been unlocked
	if not _did_unlock:
		var boxes := get_parent().get_node_or_null("Boxes")
		if boxes != null and "pairs" in boxes:
			for pair in boxes.pairs:
				var f = pair["frozen"]
				if is_instance_valid(f) and "done" in f and f.done:
					_did_unlock = true
					break

	# Fade out UNLOCK once a box is unlocked
	if _did_unlock and is_instance_valid(_unlock_prompt):
		_unlock_prompt.modulate.a = move_toward(_unlock_prompt.modulate.a, 0.0, delta * 2.0)

	# Track click after unlocking
	if _did_unlock and not _did_click and Input.is_action_just_pressed("activate"):
		_did_click = true

	if _did_click and is_instance_valid(_click_prompt):
		_click_prompt.modulate.a = move_toward(_click_prompt.modulate.a, 0.25, delta * 1.2)

	# Crisp 2-frame left-click animation on the mouse icon
	if is_instance_valid(_mouse_icon):
		var clicking := fmod(_time, 1.1) > 0.6
		_mouse_icon.texture = TEX_MOUSE_PRESS if clicking else TEX_MOUSE_IDLE
		_mouse_icon.position.y = 38.0 + (4.0 if clicking else 0.0)
		_mouse_icon.scale = Vector2(1.08, 1.08) if clicking else Vector2(1.15, 1.15)

	# Gentle float on EXIT ribbon
	if is_instance_valid(_exit_sign):
		_exit_sign.position.y = 148.0 + sin(_time * 2.2) * 5.0


func _press_visual(key_node: Node2D, pressed: bool) -> void:
	if not is_instance_valid(key_node):
		return
	var target_scale := Vector2(0.88, 0.88) if pressed else Vector2(1.0, 1.0)
	key_node.scale = key_node.scale.lerp(target_scale, 0.3)
	key_node.modulate = Color(0.82, 0.92, 0.95, 1.0) if pressed else Color(1, 1, 1, 1)


func _make_keycap(parent: Node, pos: Vector2, letter: String, scale_val := 0.72) -> Node2D:
	var holder := Node2D.new()
	holder.position = pos
	parent.add_child(holder)

	var bg := Sprite2D.new()
	bg.texture = TEX_KEYCAP
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.scale = Vector2(scale_val, scale_val)
	holder.add_child(bg)

	var lbl := Label.new()
	lbl.text = letter
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", int(40 * scale_val))
	lbl.add_theme_color_override("font_color", INK_LIGHT)
	lbl.add_theme_color_override("font_outline_color", INK_DARK)
	lbl.add_theme_constant_override("outline_size", 6)
	lbl.size = Vector2(80, 56)
	lbl.position = Vector2(-40, -32)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(lbl)

	return holder


func _make_ribbon(parent: Node, pos: Vector2, tex: Texture2D, text: String, text_color: Color, sc := 1.0) -> Node2D:
	var holder := Node2D.new()
	holder.position = pos
	holder.scale = Vector2(sc, sc)
	parent.add_child(holder)

	var sp := Sprite2D.new()
	sp.texture = tex
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	holder.add_child(sp)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", text_color)
	lbl.add_theme_color_override("font_outline_color", INK_DARK)
	lbl.add_theme_constant_override("outline_size", 5)
	lbl.size = Vector2(tex.get_width(), 50)
	lbl.position = Vector2(-tex.get_width() * 0.5, -28)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(lbl)

	return holder


func _build_move_keys() -> void:
	_move_cluster = Node2D.new()
	_move_cluster.position = Vector2(-470, 290)
	_move_cluster.z_index = 12
	add_child(_move_cluster)

	_key_w = _make_keycap(_move_cluster, Vector2(0, -68), "W", 0.68)
	_key_a = _make_keycap(_move_cluster, Vector2(-72, 0), "A", 0.68)
	_key_d = _make_keycap(_move_cluster, Vector2(72, 0), "D", 0.68)


func _build_unlock_prompt() -> void:
	_unlock_prompt = Node2D.new()
	_unlock_prompt.position = Vector2(-935, 195)
	_unlock_prompt.z_index = 12
	add_child(_unlock_prompt)

	_make_ribbon(_unlock_prompt, Vector2(0, -56), TEX_RIBBON_RED, "UNLOCK", INK_LIGHT, 0.9)
	_make_keycap(_unlock_prompt, Vector2(0, 6), "E", 0.62)


func _build_lava_tag() -> void:
	var lava_node := Node2D.new()
	lava_node.position = Vector2(92, 425)
	lava_node.z_index = 12
	add_child(lava_node)

	_make_ribbon(lava_node, Vector2.ZERO, TEX_RIBBON_RED, "LAVA", INK_LIGHT, 0.78)


func _build_click_prompt() -> void:
	_click_prompt = Node2D.new()
	_click_prompt.position = Vector2(560, 260)
	_click_prompt.z_index = 12
	add_child(_click_prompt)

	_make_ribbon(_click_prompt, Vector2(0, -34), TEX_RIBBON_BLUE, "LEFT CLICK", INK_LIGHT, 0.92)

	_mouse_icon = Sprite2D.new()
	_mouse_icon.texture = TEX_MOUSE_IDLE
	_mouse_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mouse_icon.position = Vector2(0, 38)
	_mouse_icon.scale = Vector2(1.15, 1.15)
	_click_prompt.add_child(_mouse_icon)


func _build_exit_beacon() -> void:
	# Subtle warm sunlit pillar on Win box (1054, 222) + real Tiny Swords EXIT ribbon.
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.93, 0.55, 0.42),
		Color(1.0, 0.85, 0.35, 0.16),
		Color(1.0, 0.80, 0.25, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 64
	tex.height = 128
	tex.fill_from = Vector2(0.5, 1.0)
	tex.fill_to = Vector2(0.5, 0.0)

	var beam := Sprite2D.new()
	beam.texture = tex
	beam.position = Vector2(1054, 150)
	beam.scale = Vector2(2.3, 1.8)
	beam.z_index = 1
	add_child(beam)

	_exit_sign = _make_ribbon(self, Vector2(1054, 148), TEX_RIBBON_YELLOW, "EXIT", INK_LIGHT, 0.88)
	_exit_sign.z_index = 12
