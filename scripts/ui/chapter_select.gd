extends Control

var _wheel: ChapterWheel
var _toast: Label


func _ready() -> void:
	_build()
	var cards: Array[ChapterCard] = []
	for ch in GameData.chapters:
		if typeof(ch) != TYPE_DICTIONARY:
			continue
		var cid: int = int(ch.get("id", 0))
		var card := ChapterCard.new()
		var total: int = GameData.chapter_level_ids(ch).size()
		card.setup(
			ch,
			SaveManager.is_chapter_unlocked(cid),
			SaveManager.is_chapter_complete(cid),
			SaveManager.get_chapter_cleared_count(cid),
			total,
			SaveManager.get_chapter_star_sum(cid, false),
			GameData.chapter_max_stars(ch)
		)
		cards.append(card)
	_wheel.set_cards(cards)
	_wheel.chapter_chosen.connect(_on_chapter_chosen)
	_wheel.focus_mode = Control.FOCUS_ALL
	_wheel.grab_focus()
	var focus_id: int = _default_focus_chapter()
	await get_tree().process_frame
	_wheel.focus_chapter(focus_id, true)
	if RunState.pending_message:
		_flash(RunState.pending_message, StyleBTheme.GOLD)
		RunState.pending_message = ""


func _build() -> void:
	var bg := TextureRect.new()
	bg.name = "Bg"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.texture = GameArt.route_bg()
	add_child(bg)

	var safe := UiChrome.safe_insets()

	var bot_fade := TextureRect.new()
	bot_fade.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bot_fade.offset_top = -88.0
	bot_fade.texture = GameArt.tex("res://assets/ui/overlays/dim_42.png")
	bot_fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot_fade.stretch_mode = TextureRect.STRETCH_SCALE
	bot_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_fade)

	_wheel = ChapterWheel.new()
	_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_wheel.offset_top = safe.y + 56.0
	_wheel.offset_bottom = -64.0
	_wheel.clip_contents = true
	add_child(_wheel)

	var top := PanelContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = safe.y + 56.0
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
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	pad.add_child(row)
	row.add_child(MapHud.make_back_button(_on_back_pressed))
	var title := Label.new()
	title.text = "航线选章"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	StyleBTheme.style_glow_title(title, 22, Color.WHITE)
	row.add_child(title)
	row.add_child(MapHud.make_frag_chip(SaveManager.building_fragments))

	var foot := Label.new()
	foot.text = "通关一章全部关卡，方可进入下一章"
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	foot.offset_top = -safe.w - 36.0
	foot.offset_bottom = -safe.w
	foot.offset_left = 24.0
	foot.offset_right = -24.0
	foot.z_index = 80
	foot.add_theme_font_size_override("font_size", 13)
	StyleBTheme.style_on_space(foot, Color(1.0, 0.96, 0.88, 1))
	add_child(foot)

	_toast = Label.new()
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = safe.y + 64.0
	_toast.offset_bottom = safe.y + 96.0
	_toast.offset_left = -220.0
	_toast.offset_right = 220.0
	_toast.visible = false
	_toast.add_theme_font_size_override("font_size", 14)
	add_child(_toast)


func _default_focus_chapter() -> int:
	var cur: int = RunState.current_chapter_id
	if cur > 0 and SaveManager.is_chapter_unlocked(cur):
		return cur
	var last_unlocked: int = 1
	for ch in GameData.chapters:
		if typeof(ch) != TYPE_DICTIONARY:
			continue
		var cid: int = int(ch.get("id", 0))
		if SaveManager.is_chapter_unlocked(cid):
			last_unlocked = cid
			if not SaveManager.is_chapter_complete(cid):
				return cid
	return last_unlocked


func _on_chapter_chosen(chapter_id: int) -> void:
	if not SaveManager.is_chapter_unlocked(chapter_id):
		var ch: Dictionary = GameData.get_chapter(chapter_id)
		_flash(str(ch.get("unlock_hint", "通关上一章解锁")), StyleBTheme.PATH_ORANGE)
		return
	RunState.current_chapter_id = chapter_id
	var ids: Array[int] = GameData.chapter_level_ids(GameData.get_chapter(chapter_id))
	if not ids.is_empty():
		var pick: int = ids[0]
		for lid in ids:
			if SaveManager.is_level_unlocked(lid) and lid not in SaveManager.levels_cleared:
				pick = lid
				break
			if SaveManager.is_level_unlocked(lid):
				pick = lid
		RunState.current_level_id = pick
	get_tree().change_scene_to_file("res://scenes/ui/level_select.tscn")


func _flash(text: String, col: Color) -> void:
	_toast.visible = true
	_toast.text = text
	StyleBTheme.style_on_space(_toast, col)
	var tw := create_tween()
	tw.tween_interval(1.6)
	tw.tween_callback(func() -> void:
		if is_instance_valid(_toast) and _toast.text == text:
			_toast.visible = false
	)


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
