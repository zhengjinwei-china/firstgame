class_name UiChrome
extends RefCounted

## 共享屏幕壳：安全区、顶栏、统计芯片、导航卡、六边形进度点


static func safe_insets() -> Vector4:
	var desktop := Vector4(20, 28, 20, 24)
	if not (OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")):
		return desktop
	var loop := Engine.get_main_loop()
	if loop == null or not (loop is SceneTree):
		return Vector4(20, 36, 20, 28)
	var window := (loop as SceneTree).root
	if window == null:
		return Vector4(20, 36, 20, 28)
	var screen: Vector2i = DisplayServer.screen_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if screen.x <= 1 or screen.y <= 1 or safe.size.x <= 1 or safe.size.y <= 1:
		return Vector4(20, 36, 20, 28)
	var vis: Rect2 = window.get_visible_rect()
	var left: float = vis.size.x * (float(safe.position.x) / float(screen.x))
	var top: float = vis.size.y * (float(safe.position.y) / float(screen.y))
	var right: float = vis.size.x * (float(screen.x - safe.end.x) / float(screen.x))
	var bottom: float = vis.size.y * (float(screen.y - safe.end.y) / float(screen.y))
	left = clampf(left, 12.0, 72.0)
	top = clampf(top, 28.0, 140.0)
	right = clampf(right, 12.0, 72.0)
	bottom = clampf(bottom, 16.0, 96.0)
	return Vector4(left, top, right, bottom)


static func apply_safe_margins(margin: MarginContainer, extra: Vector4 = Vector4(0, 0, 0, 0)) -> void:
	var i := safe_insets()
	margin.add_theme_constant_override("margin_left", int(i.x + extra.x))
	margin.add_theme_constant_override("margin_top", int(i.y + extra.y))
	margin.add_theme_constant_override("margin_right", int(i.z + extra.z))
	margin.add_theme_constant_override("margin_bottom", int(i.w + extra.w))


static func make_header(title: String, on_back: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size = Vector2(96, 44)
	back.pressed.connect(on_back)
	StyleBTheme.style_ghost_button(back)
	row.add_child(back)
	var lbl := Label.new()
	lbl.text = title
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StyleBTheme.style_glow_title(lbl, 22, StyleBTheme.TEXT)
	row.add_child(lbl)
	return row


static func make_rule() -> Control:
	var wrap := HBoxContainer.new()
	wrap.add_theme_constant_override("separation", 8)
	wrap.custom_minimum_size = Vector2(0, 14)
	var left := TextureRect.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.custom_minimum_size = Vector2(0, 2)
	left.texture = GameArt.tex("res://assets/ui/overlays/rule_cyan.png")
	left.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	left.stretch_mode = TextureRect.STRETCH_SCALE
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hex := TextureRect.new()
	hex.custom_minimum_size = Vector2(8, 8)
	hex.texture = GameArt.tex("res://assets/ui/frames/icon_tile.png")
	hex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hex.stretch_mode = TextureRect.STRETCH_SCALE
	hex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var right := TextureRect.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.custom_minimum_size = Vector2(0, 2)
	right.texture = GameArt.tex("res://assets/ui/overlays/rule_cyan.png")
	right.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	right.stretch_mode = TextureRect.STRETCH_SCALE
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(left)
	wrap.add_child(hex)
	wrap.add_child(right)
	return wrap


static func make_stat_chip(tag: String, value: String, accent: Color, icon_stem: String = "") -> PanelContainer:
	var chip := PanelContainer.new()
	chip.add_theme_stylebox_override("panel", StyleBTheme.make_chip_style(accent))
	chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	chip.add_child(row)
	if icon_stem != "":
		var tex := StyleBTheme.frame_tex(icon_stem)
		if tex:
			var ir := TextureRect.new()
			ir.texture = tex
			ir.custom_minimum_size = Vector2(22, 22)
			ir.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ir.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ir.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row.add_child(ir)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var tag_lbl := Label.new()
	tag_lbl.text = tag
	tag_lbl.add_theme_font_size_override("font_size", 10)
	tag_lbl.clip_text = true
	StyleBTheme.style_label(tag_lbl, StyleBTheme.TEXT_DIM)
	col.add_child(tag_lbl)
	var val_lbl := Label.new()
	val_lbl.name = "Value"
	val_lbl.text = value
	val_lbl.clip_text = true
	val_lbl.add_theme_font_size_override("font_size", 15)
	StyleBTheme.style_label(val_lbl, Color.WHITE)
	col.add_child(val_lbl)
	chip.set_meta("value_label", val_lbl)
	return chip


static func set_chip_value(chip: PanelContainer, value: String) -> void:
	var lbl: Label = chip.get_meta("value_label") as Label
	if lbl:
		lbl.text = value


static func make_nav_card(title: String, hint: String, accent: Color, on_press: Callable) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 92)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var s := StyleBTheme.make_panel_style(StyleBTheme.BG_CARD, Color(accent.r, accent.g, accent.b, 0.55), 6)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 12
	s.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", s)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 18)
	StyleBTheme.style_label(t, Color.WHITE)
	vb.add_child(t)
	var h := Label.new()
	h.text = hint
	h.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_theme_font_size_override("font_size", 12)
	StyleBTheme.style_label(h, StyleBTheme.TEXT_DIM)
	vb.add_child(h)
	card.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			on_press.call()
			card.accept_event()
		elif ev is InputEventScreenTouch and ev.pressed:
			on_press.call()
			card.accept_event()
	)
	return card


static func make_tier_pips(current: int, total: int = 5, fill: Color = Color(0, 0.898, 1, 1)) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for i in total:
		var pip := TextureRect.new()
		pip.custom_minimum_size = Vector2(18, 10)
		pip.texture = GameArt.tex("res://assets/ui/frames/pip_on.png" if i < current else "res://assets/ui/frames/pip_off.png")
		pip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pip.stretch_mode = TextureRect.STRETCH_SCALE
		pip.modulate = fill if i < current else Color.WHITE
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(pip)
	return row


static func make_stars(stars: int, font_size: int = 18) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var filled := clampi(stars, 0, 3)
	for i in 3:
		var s := Label.new()
		s.text = "★"
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add_theme_font_size_override("font_size", font_size)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if i < filled:
			StyleBTheme.style_label(s, StyleBTheme.GOLD)
		else:
			StyleBTheme.style_label(s, Color("#334155"))
		row.add_child(s)
	return row


static func add_grid_overlay(parent: Control) -> void:
	if parent.get_node_or_null("TechGridOverlay") != null:
		return
	var g := preload("res://scripts/ui/ui_grid_overlay.gd").new() as Control
	g.name = "TechGridOverlay"
	g.set_anchors_preset(Control.PRESET_FULL_RECT)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(g)
	var dim := parent.get_node_or_null("StyleBDim")
	if dim:
		parent.move_child(g, dim.get_index() + 1)
	else:
		parent.move_child(g, mini(1, parent.get_child_count() - 1))
