extends CanvasLayer

## 过关弹窗：星级、碎片、永久升级 / 下一关 / 回主界面

signal tech_pressed
signal next_level_pressed
signal home_pressed

var _info: Dictionary = {}


func setup(info: Dictionary) -> void:
	_info = info
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var dim := TextureRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.texture = GameArt.tex("res://assets/ui/overlays/dim_72.png")
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	StyleBTheme.style_modal(panel)
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	margin.add_child(vb)

	var nightmare := bool(_info.get("nightmare", false))
	var title := Label.new()
	title.text = "噩梦过关" if nightmare else "过关"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	StyleBTheme.style_glow_title(title, 34, StyleBTheme.GOLD)
	vb.add_child(title)

	var sub := Label.new()
	sub.text = str(_info.get("level_name", ""))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 16)
	StyleBTheme.style_label(sub)
	vb.add_child(sub)

	var stars: int = int(_info.get("stars", 0))
	vb.add_child(UiChrome.make_stars(stars, 36))

	var star_hint := Label.new()
	star_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	star_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	star_hint.add_theme_font_size_override("font_size", 14)
	if stars >= 3:
		star_hint.text = "三星！满船体通关"
	elif stars == 2:
		star_hint.text = "二星：船体至少 7 才能三星"
	else:
		star_hint.text = "一星：少漏怪可拿更高星"
	StyleBTheme.style_label(star_hint, StyleBTheme.TEXT_DIM)
	vb.add_child(star_hint)

	var tip := Label.new()
	var lines: PackedStringArray = []
	var alloy_gained: int = int(_info.get("alloy_gained", 0))
	if alloy_gained > 0:
		lines.append("合金 +%d（现有 %d）" % [alloy_gained, int(_info.get("alloy_total", 0))])
	var gained: int = int(_info.get("fragments_gained", 0))
	if gained > 0:
		lines.append("建筑碎片 +%d（现有 %d）" % [gained, int(_info.get("fragments_total", 0))])
	if bool(_info.get("nightmare_unlocked", false)):
		lines.append("通关本章，噩梦难度已解锁。")
	var unlock_names: Array = _info.get("unlock_names", [])
	if unlock_names.size() > 0:
		lines.append("新塔解锁：%s" % "、".join(unlock_names))
	if alloy_gained <= 0 and gained <= 0 and unlock_names.is_empty() and not bool(_info.get("nightmare_unlocked", false)):
		if stars >= 3:
			lines.append("本关星级奖励已领完。再通只给 1 合金。")
		else:
			lines.append("提高星级可补领合金差额。三星另给建筑碎片。")
	tip.text = "\n".join(lines)
	tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 15)
	StyleBTheme.style_label(tip, StyleBTheme.TEXT_DIM)
	vb.add_child(tip)

	var tech_btn := Button.new()
	tech_btn.text = "去永久升级"
	tech_btn.custom_minimum_size = Vector2(0, 52)
	tech_btn.clip_text = false
	StyleBTheme.style_primary_button(tech_btn)
	tech_btn.pressed.connect(func(): tech_pressed.emit())
	vb.add_child(tech_btn)

	var has_next: bool = bool(_info.get("has_next", true))
	var next_btn := Button.new()
	next_btn.text = "下一关" if has_next else "已通全部关卡"
	next_btn.custom_minimum_size = Vector2(0, 52)
	next_btn.clip_text = false
	next_btn.disabled = not has_next
	if has_next:
		StyleBTheme.style_primary_button(next_btn)
	else:
		StyleBTheme.style_secondary_button(next_btn)
	next_btn.pressed.connect(func(): next_level_pressed.emit())
	vb.add_child(next_btn)

	var home_btn := Button.new()
	home_btn.text = "返回主界面"
	home_btn.custom_minimum_size = Vector2(0, 48)
	home_btn.clip_text = false
	StyleBTheme.style_secondary_button(home_btn)
	home_btn.pressed.connect(func(): home_pressed.emit())
	vb.add_child(home_btn)

	tech_btn.grab_focus()
