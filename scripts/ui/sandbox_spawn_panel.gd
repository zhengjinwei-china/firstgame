extends Control

## 沙盒出怪弹窗：点外部或关闭后收起，不挡战场

signal spawn_requested(enemy_id: String)
signal scatter_requested

var _overlay: TextureRect
var _popup: PanelContainer
var _list: VBoxContainer
var _first_btn: Button
var _close_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	z_index = 180
	visible = false
	_build_ui()
	_fill_enemies()


func _build_ui() -> void:
	_overlay = TextureRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.texture = GameArt.tex("res://assets/ui/overlays/dim_42.png")
	_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.gui_input.connect(_on_overlay_input)
	add_child(_overlay)

	var shell := MarginContainer.new()
	shell.set_anchors_preset(Control.PRESET_FULL_RECT)
	shell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell.add_theme_constant_override("margin_left", 36)
	shell.add_theme_constant_override("margin_right", 36)
	shell.add_theme_constant_override("margin_top", 120)
	shell.add_theme_constant_override("margin_bottom", 160)
	add_child(shell)

	_popup = PanelContainer.new()
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popup.size_flags_vertical = Control.SIZE_EXPAND_FILL
	StyleBTheme.style_modal(_popup)
	shell.add_child(_popup)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_popup.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(vb)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vb.add_child(header)

	var title := Label.new()
	title.text = "选择怪物"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 18)
	StyleBTheme.style_glow_title(title, 18, StyleBTheme.TEXT)
	header.add_child(title)

	_close_btn = Button.new()
	_close_btn.text = "关闭"
	_close_btn.custom_minimum_size = Vector2(88, 40)
	_close_btn.focus_mode = Control.FOCUS_ALL
	StyleBTheme.style_ghost_button(_close_btn)
	_close_btn.pressed.connect(hide_popup)
	header.add_child(_close_btn)

	var scatter := Button.new()
	scatter.text = "随机摆塔"
	scatter.custom_minimum_size = Vector2(0, 40)
	scatter.focus_mode = Control.FOCUS_ALL
	StyleBTheme.style_secondary_button(scatter)
	scatter.pressed.connect(func(): scatter_requested.emit())
	vb.add_child(scatter)

	var hint := Label.new()
	hint.text = "点名称出怪，弹窗会收起，方便看效果"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	StyleBTheme.style_label(hint, StyleBTheme.TEXT_DIM)
	vb.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)

	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


func _fill_enemies() -> void:
	for child in _list.get_children():
		child.queue_free()
	_first_btn = null
	for eid in GameData.enemies:
		var id := str(eid)
		var def := GameData.get_enemy(id)
		_list.add_child(_make_enemy_button(id, str(def.get("name", id))))


func _make_enemy_button(enemy_id: String, enemy_name: String) -> Control:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, 44)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 8)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(36, 36)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = GameArt.enemy_tex(enemy_id)
	row.add_child(icon)

	var btn := Button.new()
	btn.text = enemy_name
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 44)
	btn.focus_mode = Control.FOCUS_ALL
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = false
	StyleBTheme.style_ghost_button(btn)
	btn.add_theme_font_size_override("font_size", 16)
	btn.add_theme_stylebox_override("focus", btn.get_theme_stylebox("hover"))
	btn.pressed.connect(func():
		spawn_requested.emit(enemy_id)
		hide_popup()
	)
	row.add_child(btn)
	if _first_btn == null:
		_first_btn = btn
	return row


func show_popup() -> void:
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	if _first_btn and is_instance_valid(_first_btn):
		_first_btn.grab_focus()
	else:
		_close_btn.grab_focus()


func hide_popup() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func is_open() -> bool:
	return visible


func is_point_in_popup(canvas_pos: Vector2) -> bool:
	if not visible or _popup == null:
		return false
	var local := _popup.get_global_transform_with_canvas().affine_inverse() * canvas_pos
	return Rect2(Vector2.ZERO, _popup.size).has_point(local)


func _on_overlay_input(event: InputEvent) -> void:
	var local := Vector2.ZERO
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		local = (event as InputEventMouseButton).position
	elif event is InputEventScreenTouch and event.pressed:
		local = (event as InputEventScreenTouch).position
	else:
		return
	var canvas: Vector2 = _overlay.get_global_transform_with_canvas() * local
	if is_point_in_popup(canvas):
		return
	hide_popup()
	accept_event()
