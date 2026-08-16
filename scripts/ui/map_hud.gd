class_name MapHud
extends RefCounted

## 选章/选关共用 HUD。


static func star_tex(on: bool) -> Texture2D:
	return StyleBTheme.frame_tex("star_on" if on else "star_off")


static func select_glow_tex() -> Texture2D:
	return StyleBTheme.frame_tex("select_glow")


static func opaque_bar_style() -> StyleBox:
	var s := StyleBTheme.panel_style()
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func glass_style(_accent: Color, _strong: bool = false) -> StyleBox:
	var s := StyleBTheme.panel_style()
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


static func make_back_button(on_back: Callable) -> Button:
	var b := Button.new()
	b.text = "〈"
	b.custom_minimum_size = Vector2(48, 44)
	b.focus_mode = Control.FOCUS_ALL
	StyleBTheme.style_secondary_button(b)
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
