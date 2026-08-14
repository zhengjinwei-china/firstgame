extends Control

@onready var branches: VBoxContainer = %Branches
@onready var cores_label: Label = %CoresLabel
@onready var safe: MarginContainer = $Safe
@onready var header_slot: HBoxContainer = $Safe/Layout/HeaderSlot


func _ready() -> void:
	StyleBTheme.apply_to(self)
	UiChrome.add_grid_overlay(self)
	UiChrome.apply_safe_margins(safe)
	for child in header_slot.get_children():
		child.queue_free()
	header_slot.add_child(UiChrome.make_header("永久升级", _on_back_pressed))
	_refresh()


func _refresh() -> void:
	cores_label.text = "合金  %d    过关按星级获得，用来点科技" % SaveManager.alloy
	StyleBTheme.style_label(cores_label, StyleBTheme.GOLD)
	cores_label.add_theme_font_size_override("font_size", 15)
	for child in branches.get_children():
		child.queue_free()
	for branch in GameData.tech_tree.get("branches", []):
		var box := PanelContainer.new()
		var accent := StyleBTheme.ACCENT
		match str(branch.get("id", "")):
			"firepower":
				accent = StyleBTheme.BASE_RED
			"engineering":
				accent = StyleBTheme.PATH_ORANGE
			"tactics":
				accent = StyleBTheme.ACCENT
			_:
				accent = StyleBTheme.ACCENT
		var s := StyleBTheme.make_panel_style(StyleBTheme.BG_CARD, Color(accent.r, accent.g, accent.b, 0.65), 6)
		s.content_margin_left = 16
		s.content_margin_right = 16
		s.content_margin_top = 14
		s.content_margin_bottom = 14
		box.add_theme_stylebox_override("panel", s)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 10)
		box.add_child(inner)

		var tier: int = SaveManager.tech_unlocked.get(branch["id"], 0)
		var title := Label.new()
		title.text = "%s   Lv.%d / 5" % [branch["name"], tier]
		title.add_theme_font_size_override("font_size", 18)
		StyleBTheme.style_label(title, Color.WHITE)
		inner.add_child(title)

		var desc := Label.new()
		desc.text = str(branch.get("desc", ""))
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 13)
		StyleBTheme.style_label(desc, StyleBTheme.TEXT_DIM)
		inner.add_child(desc)

		inner.add_child(UiChrome.make_tier_pips(tier, 5, accent))

		var next_tip := Label.new()
		var nodes: Array = branch.get("nodes", [])
		if tier < nodes.size():
			var node: Dictionary = nodes[tier]
			next_tip.text = "下级：%s · 花费 %d 合金" % [node.get("description", ""), int(node.get("cost", 0))]
		else:
			next_tip.text = "本支已满级"
		next_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		next_tip.add_theme_font_size_override("font_size", 12)
		StyleBTheme.style_label(next_tip, accent)
		inner.add_child(next_tip)

		var btn := Button.new()
		btn.text = "升下一级"
		btn.custom_minimum_size = Vector2(0, 48)
		btn.disabled = not SaveManager.can_unlock_tech(branch["id"])
		btn.pressed.connect(_on_unlock.bind(branch["id"]))
		if btn.disabled:
			StyleBTheme.style_secondary_button(btn)
		else:
			StyleBTheme.style_primary_button(btn)
		inner.add_child(btn)
		branches.add_child(box)


func _on_unlock(branch_id: String) -> void:
	if SaveManager.unlock_tech(branch_id):
		_refresh()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
