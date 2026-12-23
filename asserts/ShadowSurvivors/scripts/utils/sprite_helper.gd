class_name SpriteHelper
extends RefCounted

static var _tex_cache: Dictionary = {}
static var _frames_cache: Dictionary = {}

static func get_tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) as Texture2D
	return _tex_cache[path]

static func clear_caches() -> void:
	_tex_cache.clear()
	_frames_cache.clear()

static func build_strip_frames(path: String, frame_count: int, fps: float = 10.0, loop: bool = true, anim_name: String = "default") -> SpriteFrames:
	var key := "%s|%d|%.1f|%s|%s" % [path, frame_count, fps, str(loop), anim_name]
	if _frames_cache.has(key):
		return _frames_cache[key]
	var sf := SpriteFrames.new()
	if sf.has_animation("default") and anim_name != "default":
		sf.remove_animation("default")
	if not sf.has_animation(anim_name):
		sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	var tex := get_tex(path)
	if tex:
		var fw := int(tex.get_width() / maxi(1, frame_count))
		var fh := int(tex.get_height())
		for i in frame_count:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * fw, 0, fw, fh)
			sf.add_frame(anim_name, atlas)
	_frames_cache[key] = sf
	return sf

static func add_strip_anim(sf: SpriteFrames, anim_name: String, path: String, frame_count: int, fps: float = 10.0, loop: bool = true) -> void:
	if not sf.has_animation(anim_name):
		sf.add_animation(anim_name)
	sf.set_animation_speed(anim_name, fps)
	sf.set_animation_loop(anim_name, loop)
	var tex := get_tex(path)
	if tex:
		var fw := int(tex.get_width() / maxi(1, frame_count))
		var fh := int(tex.get_height())
		for i in frame_count:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * fw, 0, fw, fh)
			sf.add_frame(anim_name, atlas)

static func set_sprite_facing(sprite: AnimatedSprite2D, dir_x: float, base_offset: Vector2) -> void:
	if absf(dir_x) < 0.05:
		return
	var flip := dir_x < 0.0
	sprite.flip_h = flip
	sprite.offset = Vector2(-base_offset.x if flip else base_offset.x, base_offset.y)

static func make_panel_style(bg: Color, border: Color, border_w: int = 2, radius: int = 10, pad_h: int = 12, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb

static func make_button_style(bg: Color, border: Color, radius: int = 8, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb

static func style_button(btn: Button, bg: Color, border: Color, font_size: int = 18) -> void:
	btn.add_theme_stylebox_override("normal", make_button_style(bg, border))
	btn.add_theme_stylebox_override("hover", make_button_style(bg.lightened(0.14), border.lightened(0.15)))
	btn.add_theme_stylebox_override("pressed", make_button_style(bg.darkened(0.16), border))
	btn.add_theme_stylebox_override("focus", make_button_style(bg.lightened(0.1), border.lightened(0.2)))
	btn.add_theme_color_override("font_color", Color(0.97, 0.94, 0.86))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	btn.add_theme_font_size_override("font_size", font_size)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
