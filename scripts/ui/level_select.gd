extends Control

var _picker: CanvasLayer
var _picker_ignore_touch_until_ms: int = 0
var _chapter: Dictionary = {}
var _nodes: Array[PlanetNode] = []
var _selected_id: int = 0
var _map: Control
var _path: Control
var _title_lbl: Label
var _flavor_lbl: Label
var _reward_lbl: Label
var _stars_box: HBoxContainer
var _enter_btn: Button
var _preview: TextureRect
var _nm_lbl: Label
var _toast: Label


func _ready() -> void:
	_chapter = _resolve_chapter()
	RunState.current_chapter_id = int(_chapter.get("id", 1))
	_build()
	_build_nodes()
	_map.resized.connect(_layout_nodes)
	await get_tree().process_frame
	_layout_nodes()
	_select_level(_default_level_id(), false)
	if RunState.pending_message:
		_flash(RunState.pending_message, StyleBTheme.GOLD)
		RunState.pending_message = ""


func _resolve_chapter() -> Dictionary:
	var ch: Dictionary = GameData.get_chapter(RunState.current_chapter_id)
	if not ch.is_empty():
		return ch
	ch = GameData.get_chapter_for_level(RunState.current_level_id)
	if not ch.is_empty():
		return ch
	if GameData.chapters.size() > 0 and typeof(GameData.chapters[0]) == TYPE_DICTIONARY:
		return GameData.chapters[0]
	return {}


func _build() -> void:
	var cid: int = int(_chapter.get("id", 1))
	var bg := TextureRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = GameArt.chapter_bg(cid)
	if bg.texture == null:
		bg.texture = GameArt.route_bg()
	add_child(bg)

	var safe := UiChrome.safe_insets()

	var bot_fade := TextureRect.new()
	bot_fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot_fade.offset_top = -200.0
	bot_fade.texture = GameArt.tex("res://assets/ui/overlays/dim_42.png")
	bot_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot_fade.stretch_mode = TextureRect.STRETCH_SCALE
	bot_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_fade)

	_map = Control.new()
	_map.set_anchors_preset(Control.PRESET_FULL_RECT)
	_map.offset_top = safe.y + 64.0
	_map.offset_bottom = -176.0
	_map.clip_contents = true
	add_child(_map)
	_path = Line2D.new()
	_path.set_anchors_preset(Control.PRESET_FULL_RECT)
	_path.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_path.width = 18.0
	_path.texture = GameArt.map_tex("path_neon")
	_path.texture_mode = Line2D.LINE_TEXTURE_TILE
	_path.default_color = Color(0.2, 0.9, 1.0, 0.82)
	_map.add_child(_path)

	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = safe.y + 64.0
	top.z_index = 80
	top.mouse_filter = Control.MOUSE_FILTER_STOP
	top.add_theme_stylebox_override("panel", MapHud.opaque_bar_style())
	add_child(top)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", int(safe.x))
	pad.add_theme_constant_override("margin_right", int(safe.z))
	pad.add_theme_constant_override("margin_top", int(safe.y))
	pad.add_theme_constant_override("margin_bottom", 8)
	top.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	pad.add_child(row)
	row.add_child(MapHud.make_back_button(_on_back_pressed))
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(titles)
	var t := Label.new()
	t.text = "第%s章  ·  %s" % [MapHud.cn_num(cid), str(_chapter.get("name", "选关"))]
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	StyleBTheme.style_glow_title(t, 20, Color.WHITE)
	titles.add_child(t)
	var st := Label.new()
	st.text = str(_chapter.get("subtitle", ""))
	st.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st.add_theme_font_size_override("font_size", 12)
	StyleBTheme.style_label(st, StyleBTheme.TEXT_DIM)
	titles.add_child(st)
	row.add_child(MapHud.make_frag_chip(SaveManager.building_fragments))

	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = safe.y + 70.0
	_toast.offset_bottom = safe.y + 98.0
	_toast.offset_left = -240.0
	_toast.offset_right = 240.0
	_toast.visible = false
	add_child(_toast)

	_build_detail(safe)


func _build_detail(safe: Vector4) -> void:
	var host := PanelContainer.new()
	host.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	host.offset_left = 12.0 + safe.x * 0.25
	host.offset_right = -12.0 - safe.z * 0.25
	host.offset_top = -168.0 - safe.w
	host.offset_bottom = -10.0 - safe.w
	host.add_theme_stylebox_override("panel", MapHud.glass_style(StyleBTheme.ACCENT, true))
	add_child(host)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	host.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	margin.add_child(row)

	_preview = TextureRect.new()
	_preview.custom_minimum_size = Vector2(120, 120)
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_preview.material = GameArt.make_planet_orb_material("earth", false)
	row.add_child(_preview)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)
	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 17)
	StyleBTheme.style_glow_title(_title_lbl, 17, Color.WHITE)
	col.add_child(_title_lbl)
	_flavor_lbl = Label.new()
	_flavor_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_flavor_lbl.add_theme_font_size_override("font_size", 12)
	StyleBTheme.style_label(_flavor_lbl, StyleBTheme.TEXT_DIM)
	col.add_child(_flavor_lbl)
	_stars_box = HBoxContainer.new()
	col.add_child(_stars_box)
	_reward_lbl = Label.new()
	_reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reward_lbl.add_theme_font_size_override("font_size", 12)
	StyleBTheme.style_label(_reward_lbl, StyleBTheme.GOLD)
	col.add_child(_reward_lbl)
	_nm_lbl = Label.new()
	_nm_lbl.add_theme_font_size_override("font_size", 11)
	StyleBTheme.style_label(_nm_lbl, StyleBTheme.PATH_ORANGE)
	_nm_lbl.visible = false
	col.add_child(_nm_lbl)

	_enter_btn = Button.new()
	_enter_btn.text = "进入关卡"
	_enter_btn.custom_minimum_size = Vector2(118, 52)
	_enter_btn.clip_text = false
	StyleBTheme.style_primary_button(_enter_btn)
	_enter_btn.pressed.connect(func() -> void:
		if _selected_id > 0:
			_on_level_pressed(_selected_id)
	)
	row.add_child(_enter_btn)


func _build_nodes() -> void:
	for n in _nodes:
		if is_instance_valid(n):
			n.queue_free()
	_nodes.clear()
	var entries: Array = _chapter.get("levels", [])
	var i: int = 0
	for entry in entries:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var lid: int = int(entry.get("level_id", 0))
		var node := PlanetNode.new()
		node.setup(
			entry,
			not SaveManager.is_level_unlocked(lid),
			SaveManager.get_level_stars(lid, false),
			false,
			i % 2 == 0
		)
		node.chosen.connect(_on_node_chosen)
		_map.add_child(node)
		_nodes.append(node)
		i += 1


func _layout_nodes() -> void:
	var area: Vector2 = _map.size
	if area.y < 8.0 or _nodes.is_empty():
		return
	var n: int = _nodes.size()
	var pts: PackedVector2Array = PackedVector2Array()
	var top_pad: float = _nodes[0].clearance() + 10.0
	var bot_pad: float = _nodes[n - 1].clearance() + 22.0
	var span: float = maxf(80.0, area.y - top_pad - bot_pad)
	for i in n:
		var t: float = float(i) / float(maxi(1, n - 1))
		var x: float = area.x * (0.30 if i % 2 == 0 else 0.70)
		var y: float = top_pad + t * span
		var node: PlanetNode = _nodes[i]
		node.size = node.custom_minimum_size
		var pc: Vector2 = node.planet_center()
		node.position = Vector2(x, y) - pc
		pts.append(node.position + node.planet_center())
	_path.set_meta("pts", pts)
	_path.points = pts


func _default_level_id() -> int:
	var ids: Array[int] = GameData.chapter_level_ids(_chapter)
	if ids.is_empty():
		return RunState.current_level_id
	var cur: int = RunState.current_level_id
	if cur in ids and SaveManager.is_level_unlocked(cur):
		return cur
	var pick: int = ids[0]
	for lid in ids:
		if SaveManager.is_level_unlocked(lid):
			pick = lid
			if lid not in SaveManager.levels_cleared:
				return lid
	return pick


func _on_node_chosen(level_id: int) -> void:
	if not SaveManager.is_level_unlocked(level_id):
		_flash("通关上一关解锁", StyleBTheme.PATH_ORANGE)
		return
	if _selected_id == level_id and SaveManager.is_nightmare_unlocked(level_id):
		_open_difficulty_picker(level_id)
		return
	_select_level(level_id, false)


func _select_level(level_id: int, enter_now: bool) -> void:
	_selected_id = level_id
	RunState.current_level_id = level_id
	for node in _nodes:
		node.set_current(node.level_id == level_id and not node.locked)
	_layout_nodes()
	_refresh_detail()
	if enter_now:
		_on_level_pressed(level_id)


func _refresh_detail() -> void:
	var entry: Dictionary = GameData.get_level_entry(_selected_id)
	var planet: String = str(entry.get("planet", "earth"))
	GameArt.apply_planet_orb(_preview, planet, false)
	_title_lbl.text = str(entry.get("title", "关卡 %d" % _selected_id))
	_flavor_lbl.text = str(entry.get("flavor", ""))
	var lv: Dictionary = GameData.get_level(_selected_id)
	if bool(lv.get("is_boss_level", false)) or bool(entry.get("boss", false)):
		_flavor_lbl.text = "%s\nBoss漏进终点即失败，不计星。" % _flavor_lbl.text
	for c in _stars_box.get_children():
		c.queue_free()
	var stars: int = SaveManager.get_level_stars(_selected_id, false)
	_stars_box.add_child(MapHud.make_star_row(stars, 28.0))
	if stars >= 3:
		_reward_lbl.text = "三星已领：建筑碎片"
	else:
		_reward_lbl.text = GameData.three_star_reward_text(false)
	var nm_on: bool = SaveManager.is_nightmare_unlocked(_selected_id)
	_nm_lbl.visible = true
	if nm_on:
		var nm_stars: int = SaveManager.get_level_stars(_selected_id, true)
		_nm_lbl.text = "噩梦三星已领：建筑碎片" if nm_stars >= 3 else GameData.three_star_reward_text(true)
	else:
		_nm_lbl.text = "通关本章后可挑战噩梦"
	_enter_btn.disabled = not SaveManager.is_level_unlocked(_selected_id)
	_enter_btn.text = "选择难度" if nm_on else "进入关卡"


func _flash(text: String, col: Color) -> void:
	_toast.visible = true
	_toast.text = text
	StyleBTheme.style_on_space(_toast, col)
	var tw := create_tween()
	tw.tween_interval(1.5)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_toast) and _toast.text == text:
			_toast.visible = false
	)


func _on_level_pressed(level_id: int) -> void:
	if not SaveManager.is_level_unlocked(level_id):
		return
	if SaveManager.is_nightmare_unlocked(level_id):
		_open_difficulty_picker(level_id)
		return
	_enter_level(level_id, false)


func _open_difficulty_picker(level_id: int) -> void:
	call_deferred("_show_difficulty_picker", level_id)


func _enter_level(level_id: int, nightmare: bool) -> void:
	RunState.sandbox_mode = false
	RunState.nightmare_mode = nightmare
	RunState.current_level_id = level_id
	RunState.current_chapter_id = int(_chapter.get("id", 1))
	RunState.hull_hp = int(GameData.config.get("hull_hp_start", 10))
	get_tree().change_scene_to_file("res://scenes/battle/battle.tscn")


func _show_difficulty_picker(level_id: int) -> void:
	_close_picker()
	_picker_ignore_touch_until_ms = Time.get_ticks_msec() + 280
	_picker = CanvasLayer.new()
	_picker.layer = 60
	add_child(_picker)
	var dim := TextureRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.texture = GameArt.tex("res://assets/ui/overlays/dim_72.png")
	dim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dim.stretch_mode = TextureRect.STRETCH_SCALE
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(ev: InputEvent) -> void:
		if Time.get_ticks_msec() < _picker_ignore_touch_until_ms:
			dim.accept_event()
			return
		if (ev is InputEventMouseButton and ev.pressed) or (ev is InputEventScreenTouch and ev.pressed):
			_close_picker()
			dim.accept_event()
	)
	_picker.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picker.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.add_theme_stylebox_override("panel", MapHud.glass_style(StyleBTheme.ACCENT, true))
	center.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 22)
	margin.add_theme_constant_override("margin_bottom", 22)
	panel.add_child(margin)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	margin.add_child(vb)
	var title := Label.new()
	title.text = "选择难度"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	StyleBTheme.style_glow_title(title, 26, Color.WHITE)
	vb.add_child(title)
	var entry: Dictionary = GameData.get_level_entry(level_id)
	var sub := Label.new()
	sub.text = str(entry.get("title", "关卡 %d" % level_id))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 15)
	StyleBTheme.style_label(sub, StyleBTheme.TEXT_DIM)
	vb.add_child(sub)
	var n_stars: int = SaveManager.get_level_stars(level_id, false)
	var nm_stars: int = SaveManager.get_level_stars(level_id, true)
	var n_frag: int = StarRules.fragment_reward(false)
	var nm_frag: int = StarRules.fragment_reward(true)
	var normal_btn := Button.new()
	normal_btn.text = "普通  %s" % ("三星已领碎片" if n_stars >= 3 else "三星得 %d 碎片" % n_frag)
	normal_btn.custom_minimum_size = Vector2(0, 52)
	normal_btn.clip_text = false
	StyleBTheme.style_primary_button(normal_btn)
	normal_btn.pressed.connect(func() -> void:
		_close_picker()
		_enter_level(level_id, false)
	)
	vb.add_child(normal_btn)
	var nm_btn := Button.new()
	nm_btn.text = "噩梦  %s" % ("三星已领碎片" if nm_stars >= 3 else "三星得 %d 碎片" % nm_frag)
	nm_btn.custom_minimum_size = Vector2(0, 52)
	nm_btn.clip_text = false
	StyleBTheme.style_primary_button(nm_btn)
	nm_btn.pressed.connect(func() -> void:
		_close_picker()
		_enter_level(level_id, true)
	)
	vb.add_child(nm_btn)
	var hint := Label.new()
	hint.text = "噩梦：路径更绕、怪物更多。满船体才三星。"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 13)
	StyleBTheme.style_label(hint, StyleBTheme.TEXT_DIM)
	vb.add_child(hint)
	var cancel := Button.new()
	cancel.text = "取消"
	cancel.custom_minimum_size = Vector2(0, 44)
	cancel.clip_text = false
	StyleBTheme.style_secondary_button(cancel)
	cancel.pressed.connect(_close_picker)
	vb.add_child(cancel)
	normal_btn.grab_focus()


func _close_picker() -> void:
	if _picker != null:
		_picker.queue_free()
		_picker = null


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/chapter_select.tscn")
