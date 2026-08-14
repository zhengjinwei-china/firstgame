extends PanelContainer

signal card_pressed

var tower_id: String = "pulse"
var _selected: bool = false
var _icon_area: Control
var _name_lbl: Label
var _cost_lbl: Label


func setup(tower: Dictionary) -> void:
	tower_id = str(tower["id"])
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_STOP

	for child in get_children():
		child.queue_free()

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER

	_icon_area = Control.new()
	_icon_area.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_icon_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon_area.draw.connect(func(): _draw_tower_icon(_icon_area, tower_id))
	vb.add_child(_icon_area)

	_name_lbl = Label.new()
	_name_lbl.text = tower["name"]
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name_lbl.clip_text = true
	StyleBTheme.style_label(_name_lbl)
	_name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_name_lbl)

	_cost_lbl = Label.new()
	_cost_lbl.text = "免费" if RunState.sandbox_mode else "%d 能量" % int(tower.get("build_cost", 0))
	_cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cost_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_cost_lbl.clip_text = true
	StyleBTheme.style_label(_cost_lbl, StyleBTheme.GOLD)
	_cost_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_cost_lbl)

	add_child(vb)
	set_selected(false)
	apply_layout(Vector2(100, 102))


func apply_layout(card_size: Vector2) -> void:
	custom_minimum_size = card_size
	size = card_size
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	clip_contents = true
	var text_h := 34.0
	var icon_sz := clampf(card_size.y - text_h, 44.0, 64.0)
	icon_sz = minf(icon_sz, card_size.x - 12.0)
	if _icon_area:
		_icon_area.custom_minimum_size = Vector2(icon_sz, icon_sz)
		_icon_area.queue_redraw()
	if _name_lbl:
		_name_lbl.add_theme_font_size_override("font_size", 12)
	if _cost_lbl:
		_cost_lbl.add_theme_font_size_override("font_size", 11)


func set_selected(selected: bool) -> void:
	_selected = selected
	if GameData.is_relic_tower(tower_id):
		add_theme_stylebox_override("panel", StyleBTheme.relic_card_style(selected, 18))
		return
	var s: StyleBoxFlat
	if selected:
		s = StyleBTheme.make_panel_style(Color("#0D333C"), StyleBTheme.ACCENT, 10)
	else:
		s = StyleBTheme.make_panel_style(StyleBTheme.BG_PANEL, StyleBTheme.ACCENT_SOFT, 10)
	s.content_margin_left = 4
	s.content_margin_right = 4
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	s.shadow_size = 8 if selected else 4
	add_theme_stylebox_override("panel", s)


func _draw_tower_icon(c: Control, tid: String) -> void:
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#152238"))
	var border := Color("#C084FC88") if GameData.is_relic_tower(tid) else Color("#00E5FF55")
	c.draw_rect(Rect2(Vector2.ZERO, c.size), border, false, 1.5)
	GameArt.draw_tower(c, tid, c.size * 0.5, minf(c.size.x, c.size.y) * 0.9)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and event.pressed:
		card_pressed.emit()
		accept_event()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# iOS / 模拟触摸会先发 Touch 再发 Mouse，第二次会把刚选中的塔立刻取消
		if OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android"):
			accept_event()
			return
		card_pressed.emit()
		accept_event()
