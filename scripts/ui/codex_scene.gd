extends Control

@onready var content: VBoxContainer = $Safe/Layout/Scroll/Content
@onready var safe: MarginContainer = $Safe
@onready var header_slot: HBoxContainer = $Safe/Layout/HeaderSlot

var _hint_dialog: AcceptDialog


func _ready() -> void:
	StyleBTheme.apply_to(self)
	UiChrome.add_grid_overlay(self)
	UiChrome.apply_safe_margins(safe)
	for child in header_slot.get_children():
		child.queue_free()
	header_slot.add_child(UiChrome.make_header("图鉴", _on_back_pressed))
	_hint_dialog = AcceptDialog.new()
	_hint_dialog.title = "图鉴"
	_hint_dialog.ok_button_text = "知道了"
	_hint_dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_hint_dialog)
	_build_codex()


func _build_codex() -> void:
	for child in content.get_children():
		child.queue_free()
	_add_section("炮塔", _tower_entries())
	_add_section("敌人", _enemy_entries())
	_add_section("永久升级", _tech_entries())


func _add_section(title: String, entries: Array) -> void:
	var h := Label.new()
	h.text = title
	h.add_theme_font_size_override("font_size", 18)
	StyleBTheme.style_glow_title(h, 18, StyleBTheme.ACCENT)
	content.add_child(h)
	for e in entries:
		var box := PanelContainer.new()
		var ps := StyleBTheme.make_panel_style(StyleBTheme.BG_CARD, StyleBTheme.ACCENT_SOFT, 6)
		ps.content_margin_left = 10
		ps.content_margin_right = 10
		ps.content_margin_top = 8
		ps.content_margin_bottom = 8
		box.add_theme_stylebox_override("panel", ps)
		var wrap := MarginContainer.new()
		wrap.add_theme_constant_override("margin_left", 4)
		wrap.add_theme_constant_override("margin_right", 4)
		wrap.add_theme_constant_override("margin_top", 2)
		wrap.add_theme_constant_override("margin_bottom", 2)
		box.add_child(wrap)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		wrap.add_child(row)
		var icon := Control.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var eid: String = str(e.get("id", ""))
		var kind: String = str(e.get("kind", ""))
		var unlocked: bool = bool(e.get("unlocked", true))
		icon.draw.connect(func():
			icon.draw_rect(Rect2(Vector2.ZERO, icon.size), Color("#0B1220"))
			if kind == "tower":
				if unlocked:
					GameArt.draw_tower(icon, eid, icon.size * 0.5, 50.0)
				else:
					GameArt.draw_tower_silhouette(icon, eid, icon.size * 0.5, 50.0)
			elif kind == "enemy":
				if unlocked:
					GameArt.draw_enemy(icon, eid, icon.size * 0.5, Color.WHITE, 44.0)
				else:
					GameArt.draw_enemy_silhouette(icon, eid, icon.size * 0.5, 44.0)
		)
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var t := Label.new()
		t.text = e["title"]
		t.add_theme_font_size_override("font_size", 15)
		t.add_theme_color_override("font_color", StyleBTheme.TEXT if unlocked else StyleBTheme.TEXT_DIM)
		var d := Label.new()
		d.text = e["desc"]
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.add_theme_color_override("font_color", StyleBTheme.TEXT_DIM)
		v.add_child(t)
		v.add_child(d)
		if kind == "tower" or kind == "enemy":
			row.add_child(icon)
		row.add_child(v)
		content.add_child(box)
		icon.queue_redraw()
		if kind == "tower" or kind == "enemy":
			box.gui_input.connect(func(ev: InputEvent):
				if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
					_on_entry_pressed(e)
			)
			box.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _on_entry_pressed(e: Dictionary) -> void:
	var unlocked: bool = bool(e.get("unlocked", true))
	var kind: String = str(e.get("kind", ""))
	var msg := ""
	if unlocked:
		msg = "%s\n\n%s" % [e.get("title", ""), e.get("desc", "")]
	else:
		msg = str(e.get("lock_hint", "尚未解锁"))
		if kind == "tower":
			msg = "尚未解锁此塔。\n%s" % e.get("lock_hint", "")
		elif kind == "enemy":
			msg = "尚未遭遇此怪物。\n%s" % e.get("lock_hint", "")
	_hint_dialog.dialog_text = msg
	_hint_dialog.popup_centered(Vector2(420, 0))


func _tower_entries() -> Array:
	var out: Array = []
	for t in GameData.towers:
		var tid := str(t["id"])
		var def := GameData.get_tower(tid)
		var unlocked := SaveManager.is_tower_unlocked(tid)
		var lock_hint := GameData.get_tower_unlock_hint(tid)
		var flavor := "%s\n%s" % [def.get("short_tip", t.get("short_tip", "")), def.get("description", t.get("description", ""))]
		var air := "可打飞行" if bool(def.get("hits_flying", tid in ["pulse", "prism", "gravity"])) else "只打地面"
		var stats := "造价 %d · 射程 %.1f 格 · %s" % [
			int(def.get("build_cost", 0)),
			float(def.get("range_cells", 0.0)),
			air,
		]
		out.append({
			"id": tid,
			"kind": "tower",
			"unlocked": unlocked,
			"lock_hint": lock_hint,
			"title": def.get("name", t.get("name", "")) if unlocked else "？？？",
			"desc": ("%s\n%s" % [flavor, stats]) if unlocked else lock_hint,
		})
	return out


func _enemy_entries() -> Array:
	var out: Array = []
	for id in GameData.enemies:
		var eid := str(id)
		var e: Dictionary = GameData.get_enemy(eid)
		if e.is_empty():
			e = GameData.enemies[id]
		var unlocked := SaveManager.is_enemy_encountered(eid)
		var lock_hint := GameData.get_enemy_unlock_hint(eid)
		var flavor := str(e.get("description", e.get("short_tip", "")))
		var bits: Array[String] = [
			"生命 %d" % int(e.get("hp", 0)),
			"移速 %.2f" % float(e.get("move_speed", 0.0)),
		]
		if StarRules.leak_is_instant_defeat(eid):
			bits.append("漏进终点即失败")
		else:
			bits.append("漏伤 %d" % int(e.get("leak_damage", 1)))
		if bool(e.get("is_flying", false)):
			bits.append("飞行")
		if int(e.get("shield_hp", 0)) > 0:
			bits.append("护盾 %d" % int(e.get("shield_hp", 0)))
		var stats := " · ".join(PackedStringArray(bits))
		out.append({
			"id": eid,
			"kind": "enemy",
			"unlocked": unlocked,
			"lock_hint": lock_hint,
			"title": e.get("name", eid) if unlocked else "？？？",
			"desc": ("%s\n%s" % [flavor, stats]) if unlocked else lock_hint,
		})
	return out


func _tech_entries() -> Array:
	var out: Array = []
	for branch in GameData.tech_tree.get("branches", []):
		for node in branch.get("nodes", []):
			out.append({
				"title": "%s Lv.%d" % [branch.get("name", ""), node.get("tier", 0)],
				"desc": node.get("description", ""),
				"unlocked": true,
			})
	return out


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
