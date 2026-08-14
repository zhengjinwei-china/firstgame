class_name MapHud
extends RefCounted

## 选章/选关共用 HUD。


static func draw_glow_path(ci: CanvasItem, pts: PackedVector2Array, col: Color) -> void:
	if pts.size() < 2:
		return
	ci.draw_polyline(pts, Color(col.r, col.g, col.b, 0.10), 18.0, true)
	ci.draw_polyline(pts, Color(col.r, col.g, col.b, 0.28), 8.0, true)
	ci.draw_polyline(pts, Color(col.r, col.g, col.b, 0.85), 2.2, true)


static func draw_select_glow(ci: CanvasItem, center: Vector2, radius: float, col: Color, pulse: float) -> void:
	var p: float = 0.62 + 0.38 * pulse
	ci.draw_arc(center, radius + 13.0, 0.0, TAU, 80, Color(col.r, col.g, col.b, 0.10 * p), 8.0, true)
	ci.draw_arc(center, radius + 8.0, 0.0, TAU, 80, Color(col.r, col.g, col.b, 0.28 * p), 3.6, true)
	var oct := PackedVector2Array()
	var orad: float = radius + 10.0
	for i in 8:
		var ang: float = TAU * float(i) / 8.0 + TAU / 16.0
		oct.append(center + Vector2.from_angle(ang) * orad)
	oct.append(oct[0])
	ci.draw_polyline(oct, Color(col.r, col.g, col.b, 0.55 * p), 1.8, true)
	ci.draw_polyline(oct, Color(1, 1, 1, 0.70 * p), 1.05, true)
	for i in 8:
		var ang: float = TAU * float(i) / 8.0 + TAU / 16.0
		var dir: Vector2 = Vector2.from_angle(ang)
		ci.draw_line(center + dir * (orad - 1.5), center + dir * (orad + 6.0), Color(col.r, col.g, col.b, 0.8 * p), 1.5, true)
	ci.draw_arc(center, radius + 1.6, 0.0, TAU, 72, Color(1, 1, 1, 0.72 * p), 1.7, true)
	ci.draw_arc(center, radius + 4.2, 0.0, TAU, 72, Color(col.r, col.g, col.b, 0.85 * p), 2.0, true)


static func draw_planet_volume(ci: CanvasItem, center: Vector2, radius: float, rim: Color, orbit: bool, pulse: float) -> void:
	ci.draw_circle(center + Vector2(0.0, radius * 0.16), radius * 0.76, Color(0, 0, 0, 0.30))
	ci.draw_circle(center, radius * 1.16, Color(rim.r, rim.g, rim.b, 0.09))
	ci.draw_circle(center, radius * 1.07, Color(rim.r, rim.g, rim.b, 0.16))
	if not orbit:
		return
	var pts := PackedVector2Array()
	var rx: float = radius * 1.18
	var ry: float = radius * 0.32
	for i in 40:
		var t: float = TAU * float(i) / 40.0
		pts.append(center + Vector2(cos(t) * rx, sin(t) * ry + radius * 0.06))
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(rim.r, rim.g, rim.b, 0.22 + 0.18 * pulse), 1.4, true)


static func draw_hex_lock(ci: CanvasItem, center: Vector2, s: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in 6:
		var ang: float = float(i) * TAU / 6.0 - TAU / 12.0
		pts.append(center + Vector2.from_angle(ang) * s)
	pts.append(pts[0])
	ci.draw_colored_polygon(PackedVector2Array(pts.slice(0, 6)), Color(0.04, 0.06, 0.1, 0.82))
	ci.draw_polyline(pts, Color(0.85, 0.9, 0.95, 0.9), 1.6, true)
	var body := Rect2(center + Vector2(-8, -1), Vector2(16, 12))
	ci.draw_rect(body, Color("#E8EEF8"), true, -1.0, true)
	ci.draw_arc(center + Vector2(0, -1), 6.5, PI, TAU, 12, Color("#E8EEF8"), 2.2, true)


static func draw_star(ci: CanvasItem, center: Vector2, radius: float, filled: bool) -> void:
	if filled:
		var tex: Texture2D = star_tex(true)
		if tex != null:
			var s: float = radius * 2.15
			ci.draw_texture_rect(tex, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false)
			return
	var pts := PackedVector2Array()
	for i in 10:
		var ang: float = -PI * 0.5 + float(i) * TAU / 10.0
		var r: float = radius if (i % 2) == 0 else radius * 0.42
		pts.append(center + Vector2.from_angle(ang) * r)
	if filled:
		ci.draw_colored_polygon(pts, StyleBTheme.GOLD)
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(1.0, 0.95, 0.75, 0.95), 1.1, true)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, Color(0.12, 0.14, 0.18, 0.95), 3.4, true)
		ci.draw_polyline(pts, Color(1.0, 0.82, 0.42, 0.92), 1.6, true)


static func draw_star_row(ci: CanvasItem, center: Vector2, filled: int, radius: float = 13.0) -> void:
	var n: int = clampi(filled, 0, 3)
	var gap: float = radius * 2.35
	for i in 3:
		var p: Vector2 = center + Vector2((float(i) - 1.0) * gap, 0.0)
		draw_star(ci, p, radius, i < n)


static func star_tex(on: bool) -> Texture2D:
	return StyleBTheme.frame_tex("star_on" if on else "star_off")


static func select_glow_tex() -> Texture2D:
	return StyleBTheme.frame_tex("select_glow")


static func opaque_bar_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.063, 0.094, 0.149, 1.0)
	s.border_color = Color(1.0, 0.82, 0.4, 1.0)
	s.border_width_bottom = 2
	s.set_corner_radius_all(0)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.anti_aliasing = true
	s.shadow_color = Color(0, 0, 0, 0)
	s.shadow_size = 0
	return s


static func glass_style(accent: Color, strong: bool = false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.06, 0.09, 0.14, 1.0 if strong else 0.92)
	s.border_color = Color(accent.r, accent.g, accent.b, 0.75 if strong else 0.45)
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.shadow_color = Color(accent.r, accent.g, accent.b, 0.16)
	s.shadow_size = 8
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.anti_aliasing = true
	return s


static func make_back_button(on_back: Callable) -> Button:
	var b := Button.new()
	b.text = "〈"
	b.custom_minimum_size = Vector2(48, 44)
	b.focus_mode = Control.FOCUS_ALL
	var n := StyleBoxFlat.new()
	n.bg_color = Color("#1A2740")
	n.border_color = Color(1.0, 0.82, 0.4, 1)
	n.set_border_width_all(1)
	n.set_corner_radius_all(4)
	n.content_margin_left = 10
	n.content_margin_right = 10
	n.content_margin_top = 8
	n.content_margin_bottom = 8
	n.anti_aliasing = true
	b.add_theme_stylebox_override("normal", n)
	var h := n.duplicate() as StyleBoxFlat
	h.border_color = StyleBTheme.ACCENT
	h.bg_color = Color("#243656")
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_font_override("font", UiFontUtil.get_font())
	b.add_theme_font_size_override("font_size", 22)
	b.add_theme_color_override("font_color", Color(1, 0.92, 0.75, 1))
	b.pressed.connect(on_back)
	return b


static func make_frag_chip(value: int) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", glass_style(StyleBTheme.GOLD, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	chip.add_child(row)
	var tag := Label.new()
	tag.text = "碎片"
	tag.add_theme_font_size_override("font_size", 11)
	StyleBTheme.style_label(tag, StyleBTheme.TEXT_DIM)
	row.add_child(tag)
	var num := Label.new()
	num.text = str(value)
	num.add_theme_font_size_override("font_size", 16)
	StyleBTheme.style_label(num, StyleBTheme.GOLD)
	row.add_child(num)
	return chip


static func make_star_row(filled: int, star_px: float = 28.0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var n: int = clampi(filled, 0, 3)
	var on_tex: Texture2D = star_tex(true)
	for i in 3:
		var ir := TextureRect.new()
		ir.custom_minimum_size = Vector2(star_px, star_px)
		ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if on_tex != null:
			ir.texture = on_tex
			ir.modulate = Color.WHITE if i < n else Color(0.22, 0.24, 0.28, 0.55)
		else:
			ir.modulate = StyleBTheme.GOLD if i < n else Color(0.25, 0.28, 0.32, 0.7)
		row.add_child(ir)
	return row


static func cn_num(n: int) -> String:
	var names: PackedStringArray = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]
	if n >= 1 and n < names.size():
		return names[n]
	return str(n)
