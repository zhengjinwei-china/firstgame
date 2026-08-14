extends Control

@onready var list: VBoxContainer = %ProductList
@onready var safe: MarginContainer = $Safe
@onready var header_slot: HBoxContainer = $Safe/Layout/HeaderSlot
@onready var hint: Label = $Safe/Layout/Hint
@onready var frag_label: Label = $Safe/Layout/FragLabel


func _ready() -> void:
	GameArt.clear_cache()
	StyleBTheme.apply_to(self)
	UiChrome.add_grid_overlay(self)
	UiChrome.apply_safe_margins(safe)
	for child in header_slot.get_children():
		child.queue_free()
	header_slot.add_child(UiChrome.make_header("星骸兑换", _on_back_pressed))
	StyleBTheme.style_label(hint, StyleBTheme.TEXT_DIM)
	hint.add_theme_font_size_override("font_size", 13)
	hint.text = "三星通关获得建筑碎片。星骸塔比基础塔更强，建造也更贵。"
	_refresh()


func _refresh() -> void:
	frag_label.text = "碎片 %d" % SaveManager.building_fragments
	StyleBTheme.style_glow_title(frag_label, 18, StyleBTheme.GOLD)
	for child in list.get_children():
		child.queue_free()
	for entry in GameData.get_relic_catalog():
		var tid := str(entry.get("tower_id", ""))
		if tid.is_empty():
			continue
		list.add_child(_make_card(tid, int(entry.get("cost", 0))))


func _make_card(tid: String, cost: int) -> Control:
	var def := GameData.get_tower(tid)
	var owned: bool = SaveManager.is_tower_unlocked(tid)
	var row := PanelContainer.new()
	row.add_theme_stylebox_override("panel", StyleBTheme.relic_row_style(owned))
	var inner := HBoxContainer.new()
	inner.add_theme_constant_override("separation", 12)
	row.add_child(inner)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(88, 88)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = GameArt.tower_preview_tex(tid, true)
	if not owned:
		icon.modulate = Color(0.62, 0.66, 0.82, 1.0)
	inner.add_child(icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	inner.add_child(col)

	var title := Label.new()
	title.text = str(def.get("name", tid)) if owned else "？？？"
	title.add_theme_font_size_override("font_size", 18)
	StyleBTheme.style_label(title, StyleBTheme.GOLD)
	col.add_child(title)

	var desc := Label.new()
	desc.text = str(def.get("short_tip", "")) if owned else GameData.get_tower_unlock_hint(tid)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 13)
	StyleBTheme.style_label(desc, StyleBTheme.TEXT_DIM)
	col.add_child(desc)

	var stats := Label.new()
	if owned:
		stats.text = "造价 %d · 射程 %.1f · 可打飞行" % [int(def.get("build_cost", 0)), float(def.get("range_cells", 0.0))]
	else:
		stats.text = "%d 碎片" % cost
	stats.add_theme_font_size_override("font_size", 13)
	StyleBTheme.style_label(stats, StyleBTheme.TEXT)
	col.add_child(stats)

	var btn := Button.new()
	btn.custom_minimum_size = Vector2(120, 48)
	if owned:
		btn.text = "已拥有"
		btn.disabled = true
		StyleBTheme.style_secondary_button(btn)
	elif SaveManager.building_fragments < cost:
		btn.text = "还差 %d" % (cost - SaveManager.building_fragments)
		btn.disabled = true
		StyleBTheme.style_relic_button(btn)
	else:
		btn.text = "兑换"
		StyleBTheme.style_relic_button(btn)
		btn.pressed.connect(_on_exchange.bind(tid))
	inner.add_child(btn)
	return row


func _on_exchange(tid: String) -> void:
	var result := SaveManager.exchange_relic_tower(tid)
	if not bool(result.get("ok", false)):
		hint.text = str(result.get("reason", "无法兑换"))
		return
	hint.text = "已解锁 %s（剩余碎片 %d）" % [GameData.get_tower(tid).get("name", tid), SaveManager.building_fragments]
	_refresh()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
