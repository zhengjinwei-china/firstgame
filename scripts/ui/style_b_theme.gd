class_name StyleBTheme
extends RefCounted

const _UiFontUtil := preload("res://scripts/ui/ui_font_util.gd")

## Style B：示意图锚点 — 深色金属、切角、青/橙/红发光

const BG_DEEP := Color("#0B1220")
const BG_PANEL := Color("#121A28")
const BG_CARD := Color("#152238")
const ACCENT := Color("#00E5FF")
const ACCENT_SOFT := Color("#00E5FF66")
const PATH_ORANGE := Color("#FF7A18")
const SPAWN_GREEN := Color("#22C55E")
const BASE_RED := Color("#EF4444")
const TEXT := Color("#E8EEF8")
const TEXT_DIM := Color("#94A3B8")
const GOLD := Color("#FFD166")
const BTN := Color("#1C2E4A")
const BTN_HOVER := Color("#2A4568")
const BTN_PRIMARY := Color("#0F766E")
const BTN_PRIMARY_HOVER := Color("#14B8A6")

const FRAME_DIR := "res://assets/ui/frames/"


static func apply_to(root: Control) -> void:
	_style_labels(root)
	_style_buttons(root)
	_style_panels(root)
	_ensure_bg(root)


static func make_panel_style(bg: Color = BG_PANEL, border: Color = ACCENT, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(border.r, border.g, border.b, 0.22)
	s.shadow_size = 6
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = 16
	s.content_margin_right = 16
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.anti_aliasing = true
	return s


static func make_button_style(bg: Color, border: Color = ACCENT_SOFT, radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.set_corner_radius_all(radius)
	s.shadow_color = Color(border.r, border.g, border.b, 0.28)
	s.shadow_size = 5
	s.shadow_offset = Vector2(0, 2)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 14
	s.content_margin_bottom = 14
	s.anti_aliasing = true
	return s


static func make_chip_style(accent: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#0E1628E6")
	s.border_color = accent
	s.border_width_left = 4
	s.border_width_top = 1
	s.border_width_right = 1
	s.border_width_bottom = 1
	s.set_corner_radius_all(6)
	s.shadow_color = Color(accent.r, accent.g, accent.b, 0.18)
	s.shadow_size = 4
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


static func panel_style() -> StyleBox:
	var tex := _frame_style("panel_9slice", 22, 16)
	return tex if tex else make_panel_style(BG_PANEL, ACCENT, 6)


static func modal_style() -> StyleBox:
	var tex := _frame_style("modal_9slice", 26, 18)
	return tex if tex else make_panel_style(Color("#121A2CF5"), ACCENT, 8)


static func hud_chip_style() -> StyleBox:
	var tex := _frame_style("hud_chip_9slice", 10, 8)
	return tex if tex else make_chip_style(ACCENT)


static func make_texture_style(_tex_name: String, _margin: int = 14, content: int = 12) -> StyleBox:
	var s := make_panel_style(BG_CARD, ACCENT_SOFT, 6)
	s.content_margin_left = content
	s.content_margin_right = content
	s.content_margin_top = content
	s.content_margin_bottom = content
	return s


static func style_panel(panel: Control) -> void:
	if panel is PanelContainer or panel is Panel:
		panel.add_theme_stylebox_override("panel", panel_style())


static func style_modal(panel: Control) -> void:
	if panel is PanelContainer or panel is Panel:
		panel.add_theme_stylebox_override("panel", modal_style())


## 2×2 格升级弹窗：不能用 512 九宫格（48px 边会把 160 框撑变形）
static func compact_inspect_style() -> StyleBox:
	var s := make_panel_style(Color("#121A2CF5"), ACCENT, 8)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 5
	s.content_margin_bottom = 5
	s.shadow_size = 8
	return s


static func style_compact_inspect(panel: Control) -> void:
	if panel is PanelContainer or panel is Panel:
		panel.add_theme_stylebox_override("panel", compact_inspect_style())


static func style_compact_button(btn: Button, accent: Color = ACCENT) -> void:
	btn.clip_text = false
	btn.focus_mode = Control.FOCUS_ALL
	var n := make_button_style(BTN, accent, 6)
	n.content_margin_left = 4
	n.content_margin_right = 4
	n.content_margin_top = 4
	n.content_margin_bottom = 4
	n.shadow_size = 2
	var h := make_button_style(BTN_HOVER, accent, 6)
	h.content_margin_left = 4
	h.content_margin_right = 4
	h.content_margin_top = 4
	h.content_margin_bottom = 4
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_stylebox_override("focus", h)
	btn.add_theme_stylebox_override("disabled", make_button_style(Color("#1E293B"), Color("#334155"), 6))
	btn.add_theme_font_override("font", _ui_font())
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", TEXT_DIM)
	btn.add_theme_constant_override("outline_size", 0)


static func style_hud_chip(panel: Control) -> void:
	if panel is PanelContainer or panel is Panel:
		panel.add_theme_stylebox_override("panel", hud_chip_style())
	elif panel is Label:
		style_label(panel as Label)


static func style_label(lbl: Label, color: Color = TEXT) -> void:
	lbl.add_theme_font_override("font", _ui_font())
	if not lbl.has_theme_color_override("font_color"):
		lbl.add_theme_color_override("font_color", color)
	lbl.clip_text = false


static func style_on_space(lbl: Label, color: Color = Color.WHITE) -> void:
	style_label(lbl, color)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_constant_override("outline_size", 9)
	lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.12, 0.94))
	lbl.add_theme_color_override("font_shadow_color", Color(0.02, 0.03, 0.06, 0.78))
	lbl.add_theme_constant_override("shadow_offset_x", 0)
	lbl.add_theme_constant_override("shadow_offset_y", 2)
	lbl.add_theme_constant_override("shadow_outline_size", 5)


static func style_glow_title(lbl: Label, size_px: int = 36, color: Color = Color.WHITE) -> void:
	style_label(lbl, color)
	lbl.add_theme_font_size_override("font_size", size_px)
	lbl.add_theme_constant_override("outline_size", 10)
	lbl.add_theme_color_override("font_outline_color", Color(0.0, 0.9, 1.0, 0.32))


static func _ui_font() -> Font:
	return _UiFontUtil.get_font()


static func style_primary_button(btn: Button) -> void:
	btn.clip_text = false
	btn.focus_mode = Control.FOCUS_ALL
	var n := _frame_style("button_primary_9slice", 18, 14)
	var h := _frame_style("button_primary_hover_9slice", 18, 14)
	if n:
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h if h else n)
		btn.add_theme_stylebox_override("pressed", n)
		btn.add_theme_stylebox_override("focus", h if h else n)
	else:
		btn.add_theme_stylebox_override("normal", make_button_style(BTN_PRIMARY, Color("#5EEAD4")))
		btn.add_theme_stylebox_override("hover", make_button_style(BTN_PRIMARY_HOVER, Color("#99F6E4")))
		btn.add_theme_stylebox_override("pressed", make_button_style(Color("#0F766E"), Color("#5EEAD4")))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color("#334155"), Color("#475569"), 6))
	btn.add_theme_font_override("font", _ui_font())
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", TEXT_DIM)
	btn.add_theme_constant_override("outline_size", 0)


static func style_secondary_button(btn: Button) -> void:
	btn.clip_text = false
	btn.focus_mode = Control.FOCUS_ALL
	var n := _frame_style("button_secondary_9slice", 18, 12)
	var h := _frame_style("button_secondary_hover_9slice", 18, 12)
	if n:
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h if h else n)
		btn.add_theme_stylebox_override("pressed", h if h else n)
		btn.add_theme_stylebox_override("focus", h if h else n)
	else:
		btn.add_theme_stylebox_override("normal", make_button_style(BTN, ACCENT_SOFT))
		btn.add_theme_stylebox_override("hover", make_button_style(BTN_HOVER, ACCENT))
		btn.add_theme_stylebox_override("pressed", make_button_style(Color("#1E3A5F"), ACCENT))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color("#1E293B"), Color("#334155"), 6))
	btn.add_theme_font_override("font", _ui_font())
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", TEXT_DIM)
	btn.add_theme_constant_override("outline_size", 0)


static func style_ghost_button(btn: Button) -> void:
	btn.clip_text = false
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.05, 0.08, 0.14, 0.55)
	s.border_color = ACCENT_SOFT
	s.set_border_width_all(1)
	s.set_corner_radius_all(6)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", s)
	var h := s.duplicate() as StyleBoxFlat
	h.border_color = ACCENT
	h.bg_color = Color(0.08, 0.16, 0.24, 0.8)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_font_override("font", _ui_font())
	btn.add_theme_color_override("font_color", TEXT)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)


static func style_progress(bar: ProgressBar, fill: Color = ACCENT) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#0B1220")
	bg.border_color = Color(fill.r, fill.g, fill.b, 0.35)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	bg.content_margin_left = 2
	bg.content_margin_right = 2
	bg.content_margin_top = 2
	bg.content_margin_bottom = 2
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	fg.shadow_color = Color(fill.r, fill.g, fill.b, 0.45)
	fg.shadow_size = 3
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	bar.show_percentage = false


static func _style_labels(node: Node) -> void:
	for child in node.get_children():
		if child is Label:
			style_label(child as Label)
		_style_labels(child)


static func _style_buttons(node: Node) -> void:
	for child in node.get_children():
		if child is Button:
			var btn := child as Button
			var primary := "开始" in btn.text or "战斗" in btn.text or "升级" in btn.text or "进入" in btn.text or "购买" in btn.text
			if primary:
				style_primary_button(btn)
			else:
				style_secondary_button(btn)
			if btn.custom_minimum_size.y > 0.0 and btn.custom_minimum_size.y < 44.0:
				btn.custom_minimum_size.y = 48.0
		_style_buttons(child)


static func _style_panels(node: Node) -> void:
	for child in node.get_children():
		if child is PanelContainer or child is Panel:
			var p := child as Control
			if not p.has_theme_stylebox_override("panel"):
				style_panel(p)
		_style_panels(child)


static func _ensure_bg(root: Control) -> void:
	var old_bg := root.get_node_or_null("Background")
	if old_bg is CanvasItem:
		(old_bg as CanvasItem).visible = false
	if root.get_node_or_null("StyleBBackground") != null:
		return
	var tex := GameArt.ui_tex("bg_main") if Engine.get_main_loop() != null else null
	if tex == null:
		var cr := ColorRect.new()
		cr.name = "StyleBBackground"
		cr.set_anchors_preset(Control.PRESET_FULL_RECT)
		cr.color = BG_DEEP
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(cr)
		root.move_child(cr, 0)
		return
	var tr := TextureRect.new()
	tr.name = "StyleBBackground"
	tr.set_anchors_preset(Control.PRESET_FULL_RECT)
	tr.texture = tex
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr.modulate = Color(0.78, 0.82, 0.92, 1)
	root.add_child(tr)
	root.move_child(tr, 0)
	var dim := ColorRect.new()
	dim.name = "StyleBDim"
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.03, 0.05, 0.1, 0.42)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(dim)
	root.move_child(dim, 1)


static func _load_frame_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path) as Texture2D
		if t != null and t.get_width() >= 2:
			return t
	if FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null


static func _frame_style(file_stem: String, slice: int, content: int) -> StyleBoxTexture:
	var path := "%s%s.png" % [FRAME_DIR, file_stem]
	var tex := _load_frame_tex(path)
	if tex == null:
		return null
	var s := StyleBoxTexture.new()
	s.texture = tex
	s.texture_margin_left = slice
	s.texture_margin_right = slice
	s.texture_margin_top = slice
	s.texture_margin_bottom = slice
	s.content_margin_left = content
	s.content_margin_right = content
	s.content_margin_top = content
	s.content_margin_bottom = content
	s.draw_center = true
	return s


static func relic_card_style(selected: bool = false, slice: int = 56) -> StyleBox:
	var stem := "relic_card_selected_9slice" if selected else "relic_card_9slice"
	var content := 4 if slice < 24 else 10
	var tex := _frame_style(stem, slice, content)
	if tex != null:
		return tex
	var accent := GOLD if selected else Color("#C084FC")
	return make_panel_style(Color("#1A1230") if selected else BG_CARD, accent, 10)


## 兑换列表横条：细金边，不能用正方形厚金框（拉宽会变成黄条）
static func relic_row_style(owned: bool = false) -> StyleBox:
	var stem := "relic_row_owned_9slice" if owned else "relic_row_9slice"
	var tex := _frame_style(stem, 16, 10)
	if tex != null:
		return tex
	var accent := GOLD if owned else Color("#C084FC")
	var s := make_panel_style(Color("#161022F5") if owned else Color("#12182AF5"), accent, 8)
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func relic_panel_style() -> StyleBox:
	var tex := _frame_style("relic_panel_9slice", 48, 14)
	return tex if tex else make_panel_style(Color("#161022F5"), Color("#C084FC"), 8)


static func style_relic_button(btn: Button) -> void:
	btn.clip_text = false
	btn.focus_mode = Control.FOCUS_ALL
	var n := _frame_style("button_relic_9slice", 28, 12)
	var h := _frame_style("button_relic_hover_9slice", 28, 12)
	if n:
		btn.add_theme_stylebox_override("normal", n)
		btn.add_theme_stylebox_override("hover", h if h else n)
		btn.add_theme_stylebox_override("pressed", h if h else n)
		btn.add_theme_stylebox_override("focus", h if h else n)
	else:
		style_primary_button(btn)
	btn.add_theme_stylebox_override("disabled", make_button_style(Color("#334155"), Color("#475569"), 6))
	btn.add_theme_font_override("font", _ui_font())
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", TEXT_DIM)


static func frame_tex(stem: String) -> Texture2D:
	return GameArt.tex("%s%s.png" % [FRAME_DIR, stem])
