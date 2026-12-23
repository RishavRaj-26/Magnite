extends Node2D
class_name FloatingText

var text: String = ""
var color: Color = Color.WHITE
var velocity: Vector2 = Vector2(0, -58)
var lifetime: float = 0.65
var elapsed: float = 0.0
var font_size: int = 18

func setup(p_pos: Vector2, p_text: String, p_color: Color = Color.WHITE, p_size: int = 18) -> void:
	global_position = p_pos
	text = p_text
	color = p_color
	font_size = p_size
	velocity = Vector2(randf_range(-20.0, 20.0), -64.0)
	z_index = 40

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= lifetime:
		queue_free()
		return
	global_position += velocity * delta
	velocity *= pow(0.18, delta)
	queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	if not font:
		return
	var alpha := clampf(1.0 - (elapsed / lifetime) * (elapsed / lifetime), 0.0, 1.0)
	var col := color
	col.a = alpha
	var outline := Color(0.05, 0.04, 0.06, alpha * 0.9)
	var pos := Vector2(-font_size * text.length() * 0.25, 0)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, 4, outline)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, col)
