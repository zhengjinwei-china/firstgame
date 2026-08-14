extends PanelContainer

## 升级分支选择卡片（含塔图标 + 分支徽章 + 数值预览）

signal card_pressed

var branch_id: String = ""


func setup(
	tower_id: String,
	branch: Dictionary,
	preview_lines: PackedStringArray,
	cost: int,
) -> void:
	branch_id = str(branch.get("id", ""))
	custom_minimum_size = Vector2(268, 200)
	mouse_filter = Control.MOUSE_FILTER_STOP

	for child in get_children():
		child.queue_free()

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	margin.add_child(vb)

	var icon_row := HBoxContainer.new()
	icon_row.add_theme_constant_override("separation", 12)
	vb.add_child(icon_row)

	var icon := Control.new()
	icon.custom_minimum_size = Vector2(72, 72)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bid := branch_id
	var tid := tower_id
	icon.draw.connect(func():
		icon.draw_rect(Rect2(Vector2.ZERO, icon.size), Color("#152238"))
		icon.draw_rect(Rect2(Vector2.ZERO, icon.size), PixelIcons.get_branch_color(bid), false, 2.0)
		GameArt.draw_tower_with_branch(icon, tid, bid, icon.size * 0.5, 64.0)
	)
	icon_row.add_child(icon)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	icon_row.add_child(title_box)

	var name_lbl := Label.new()
	name_lbl.text = str(branch.get("name", branch_id))
	name_lbl.add_theme_font_size_override("font_size", 18)
	name_lbl.add_theme_color_override("font_color", PixelIcons.get_branch_color(branch_id))
	title_box.add_child(name_lbl)

	var tip_lbl := Label.new()
	tip_lbl.text = str(branch.get("tip", ""))
	tip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip_lbl.add_theme_font_size_override("font_size", 12)
	tip_lbl.add_theme_color_override("font_color", Color("#CBD5E0"))
	title_box.add_child(tip_lbl)

	var stats_lbl := Label.new()
	stats_lbl.text = "\n".join(preview_lines)
	stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_lbl.add_theme_font_size_override("font_size", 13)
	stats_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
	vb.add_child(stats_lbl)

	var cost_lbl := Label.new()
	cost_lbl.text = "花 %d 能量升级" % cost
	cost_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_lbl.add_theme_font_size_override("font_size", 14)
	cost_lbl.add_theme_color_override("font_color", Color("#FFD166"))
	vb.add_child(cost_lbl)

	StyleBTheme.style_panel(self)
	icon.queue_redraw()


func set_highlighted(on: bool) -> void:
	if on:
		add_theme_stylebox_override("panel", StyleBTheme.make_panel_style(StyleBTheme.BTN_HOVER, StyleBTheme.ACCENT, 12))
	else:
		StyleBTheme.style_panel(self)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		card_pressed.emit()
		accept_event()
