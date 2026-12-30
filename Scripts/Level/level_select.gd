extends Control

@export var total_levels := 18
@export var columns := 6
@export var rows := 3
@export var fade_duration := 0.25
@export var hints_url := "https://youtu.be/tVYijuhlU-w"

var _page := 0
var _per_page := 18
var _total_pages := 1
var _loading := false

var _grid: GridContainer
var _prev_btn: Button
var _next_btn: Button
var _page_label: Label
var _fade_rect: ColorRect


func _ready() -> void:
	_per_page = maxi(1, columns * rows)
	_total_pages = maxi(1, int(ceil(float(total_levels) / float(_per_page))))

	_grid = $Center/Row/GridPanel/Grid as GridContainer
	_prev_btn = $Center/Row/PrevBtn as Button
	_next_btn = $Center/Row/NextBtn as Button
	_page_label = $PageLabel as Label
	_fade_rect = $FadeLayer/FadeRect as ColorRect

	_grid.columns = columns
	_prev_btn.pressed.connect(_on_prev_pressed)
	_next_btn.pressed.connect(_on_next_pressed)
	var hints_btn := get_node_or_null("HintsBtn") as Button
	if hints_btn != null:
		hints_btn.pressed.connect(_on_hints_pressed)

	_rebuild_page()
	_fade_in()


func _rebuild_page() -> void:
	for child in _grid.get_children():
		child.queue_free()

	var start_lvl := _page * _per_page + 1
	var end_lvl := mini(total_levels, start_lvl + _per_page - 1)

	var normal_sb := _make_tile_style(
		Color(0.24, 0.36, 0.20, 0.96),
		Color(0.14, 0.10, 0.06, 1.0),
		Color(0.56, 0.78, 0.30, 1.0),
		0
	)
	var hover_sb := _make_tile_style(
		Color(0.32, 0.48, 0.24, 1.0),
		Color(0.16, 0.11, 0.06, 1.0),
		Color(0.95, 0.78, 0.32, 1.0),
		-2
	)
	var pressed_sb := _make_tile_style(
		Color(0.18, 0.28, 0.15, 1.0),
		Color(0.12, 0.08, 0.05, 1.0),
		Color(0.95, 0.78, 0.32, 1.0),
		2
	)
	var disabled_sb := _make_tile_style(
		Color(0.16, 0.18, 0.15, 0.65),
		Color(0.11, 0.09, 0.07, 0.8),
		Color(0.30, 0.32, 0.28, 0.7),
		0
	)

	for lvl in range(start_lvl, end_lvl + 1):
		var path := "res://Levels/level_%d.tscn" % lvl
		var exists := ResourceLoader.exists(path)

		var btn := Button.new()
		btn.text = str(lvl)
		btn.custom_minimum_size = Vector2(108, 108)
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if exists else Control.CURSOR_ARROW
		btn.disabled = not exists

		btn.add_theme_stylebox_override("normal", normal_sb)
		btn.add_theme_stylebox_override("hover", hover_sb)
		btn.add_theme_stylebox_override("pressed", pressed_sb)
		btn.add_theme_stylebox_override("disabled", disabled_sb)
		btn.add_theme_font_size_override("font_size", 42)
		btn.add_theme_color_override("font_color", Color(0.98, 0.74, 0.24, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.42, 1.0))
		btn.add_theme_color_override("font_pressed_color", Color(1.0, 0.94, 0.65, 1.0))
		btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.55, 0.50, 0.7))
		btn.add_theme_color_override("font_outline_color", Color(0.13, 0.09, 0.05, 1.0))
		btn.add_theme_constant_override("outline_size", 10)

		if exists:
			var target_path := path
			btn.pressed.connect(func(): _open_level(target_path))

		_grid.add_child(btn)

	_prev_btn.disabled = _page <= 0
	_next_btn.disabled = _page >= _total_pages - 1
	_prev_btn.modulate.a = 0.32 if _prev_btn.disabled else 1.0
	_next_btn.modulate.a = 0.32 if _next_btn.disabled else 1.0

	if _total_pages > 1:
		_page_label.text = "%d / %d" % [_page + 1, _total_pages]
		_page_label.visible = true
	else:
		_page_label.visible = false


func _make_tile_style(fill: Color, shadow: Color, border: Color, y_off: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(6)
	sb.set_corner_radius_all(14)
	sb.shadow_color = shadow
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 6 - y_off)
	sb.content_margin_top = 4 + y_off
	return sb


func _on_prev_pressed() -> void:
	if _page > 0:
		_page -= 1
		_rebuild_page()


func _on_next_pressed() -> void:
	if _page < _total_pages - 1:
		_page += 1
		_rebuild_page()


func _on_hints_pressed() -> void:
	if hints_url != "":
		OS.shell_open(hints_url)


func _open_level(path: String) -> void:
	if _loading:
		return
	_loading = true
	if _fade_rect != null:
		var tw := create_tween()
		tw.tween_property(_fade_rect, "color:a", 1.0, fade_duration)
		await tw.finished
	if not is_inside_tree():
		return
	get_tree().change_scene_to_file.call_deferred(path)


func _fade_in() -> void:
	if _fade_rect == null:
		return
	_fade_rect.color.a = 1.0
	var tw := create_tween()
	tw.tween_property(_fade_rect, "color:a", 0.0, fade_duration)
