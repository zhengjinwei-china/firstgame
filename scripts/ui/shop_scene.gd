extends Control

@onready var list: VBoxContainer = %ProductList
@onready var safe: MarginContainer = $Safe
@onready var header_slot: HBoxContainer = $Safe/Layout/HeaderSlot
@onready var hint: Label = $Safe/Layout/Hint


func _ready() -> void:
	StyleBTheme.apply_to(self)
	UiChrome.add_grid_overlay(self)
	UiChrome.apply_safe_margins(safe)
	for child in header_slot.get_children():
		child.queue_free()
	header_slot.add_child(UiChrome.make_header("商店", _on_back_pressed))
	StyleBTheme.style_label(hint, StyleBTheme.TEXT_DIM)
	hint.add_theme_font_size_override("font_size", 13)
	_fill_products()


func _fill_products() -> void:
	for child in list.get_children():
		child.queue_free()
	for product in GameData.config.get("iap_products", []):
		var owned: bool = str(product["id"]) in SaveManager.iap_owned
		var row := PanelContainer.new()
		var accent := StyleBTheme.GOLD if owned else StyleBTheme.ACCENT
		var s := StyleBTheme.make_panel_style(StyleBTheme.BG_CARD, Color(accent.r, accent.g, accent.b, 0.6), 6)
		s.content_margin_left = 14
		s.content_margin_right = 14
		s.content_margin_top = 12
		s.content_margin_bottom = 12
		row.add_theme_stylebox_override("panel", s)
		var inner := HBoxContainer.new()
		inner.add_theme_constant_override("separation", 12)
		row.add_child(inner)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		inner.add_child(col)
		var title := Label.new()
		title.text = str(product["description"])
		title.add_theme_font_size_override("font_size", 16)
		StyleBTheme.style_label(title, StyleBTheme.TEXT)
		col.add_child(title)
		var price := Label.new()
		price.text = "¥%d" % int(product["price_hint_cny"])
		price.add_theme_font_size_override("font_size", 13)
		StyleBTheme.style_label(price, StyleBTheme.GOLD)
		col.add_child(price)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(108, 44)
		if owned:
			btn.text = "已拥有"
			btn.disabled = true
			StyleBTheme.style_secondary_button(btn)
		else:
			btn.text = "购买"
			StyleBTheme.style_primary_button(btn)
			btn.pressed.connect(_on_buy.bind(product["id"]))
		inner.add_child(btn)
		list.add_child(row)


func _on_buy(product_id: String) -> void:
	if product_id not in SaveManager.iap_owned:
		SaveManager.iap_owned.append(product_id)
		SaveManager.save_game()
		_fill_products()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
