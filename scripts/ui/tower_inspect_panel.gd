extends Control

## 紧凑升级弹窗：2×2 地图格大小，点外部关闭

signal branch_chosen(branch_id: String)
signal upgrade_to_three
signal sell_requested
signal closed

const POPUP_SIZE := Vector2(MapLayout.CELL * 2, MapLayout.CELL * 2)

var _tower: Node2D = null
var _overlay: TextureRect
var _popup: Panel
var _title_label: Label
var _content_box: VBoxContainer
var _upgrade_btn: Button
var _sell_btn: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_build_ui()


func _build_ui() -> void:
	_overlay = TextureRect.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.texture = GameArt.tex("res://assets/ui/overlays/dim_35.png")
	_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	_popup = Panel.new()
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	_popup.clip_contents = true
	_popup.custom_minimum_size = POPUP_SIZE
	_popup.size = POPUP_SIZE
	add_child(_popup)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.set_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 6)
	margin.add_theme_constant_override("margin_right", 6)
	margin.add_theme_constant_override("margin_top", 5)
	margin.add_theme_constant_override("margin_bottom", 5)
	_popup.add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 4)
	margin.add_child(root_vb)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 11)
	StyleBTheme.style_label(_title_label, StyleBTheme.ACCENT)
	root_vb.add_child(_title_label)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 3)
	root_vb.add_child(_content_box)

	_upgrade_btn = Button.new()
	_upgrade_btn.custom_minimum_size = Vector2(0, 28)
	_upgrade_btn.add_theme_font_size_override("font_size", 10)
	_upgrade_btn.visible = false
	_upgrade_btn.pressed.connect(_on_upgrade_three)
	root_vb.add_child(_upgrade_btn)

	_sell_btn = Button.new()
	_sell_btn.custom_minimum_size = Vector2(0, 24)
	_sell_btn.add_theme_font_size_override("font_size", 9)
	_sell_btn.visible = false
	_sell_btn.pressed.connect(func() -> void: sell_requested.emit())
	root_vb.add_child(_sell_btn)

	StyleBTheme.style_compact_inspect(_popup)
	StyleBTheme.style_compact_button(_upgrade_btn, StyleBTheme.ACCENT)
	StyleBTheme.style_compact_button(_sell_btn, StyleBTheme.PATH_ORANGE)


func show_tower(tower: Node2D, battle_state: BattleState) -> void:
	_tower = tower
	if _tower == null or not _tower.has_method("get_stats"):
		hide_panel()
		return

	_tower.set_selected(true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = true
	StyleBTheme.style_compact_inspect(_popup)
	_lock_popup_size()

	var stats: Dictionary = _tower.get_stats()
	var def := GameData.get_tower(_tower.tower_id)
	var name_str: String = stats.get("name", def.get("name", "塔"))
	_title_label.text = name_str

	_clear_content()
	_upgrade_btn.visible = false
	_sell_btn.visible = true
	_sell_btn.text = "出售 +%d 能量" % battle_state.get_tower_sell_refund(_tower)

	if _tower.level == 1:
		var cost2: int = battle_state.get_upgrade_cost(_tower.tower_id, 2)
		var can_pay := battle_state.energy >= cost2
		_add_hint("选 2 级方向（%d 能量，现有 %d）" % [cost2, battle_state.energy])
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_content_box.add_child(row)
		for opt in CombatStats.get_branch_options(_tower.tower_id):
			row.add_child(_make_branch_button(opt, cost2, can_pay))
	elif _tower.level == 2:
		var cost3: int = battle_state.get_upgrade_cost(_tower.tower_id, 3)
		var branch_name: String = str(_tower.branch_id)
		var branches: Dictionary = CombatStats.get_tower_def(_tower.tower_id).get("branches", {})
		if branches.has(_tower.branch_id):
			branch_name = str(branches[_tower.branch_id].get("name", _tower.branch_id))
		_add_hint("【%s】→ 3 级（%d 能量，现有 %d）" % [branch_name, cost3, battle_state.energy])
		_upgrade_btn.text = "升级" if battle_state.energy >= cost3 else "能量不足"
		_upgrade_btn.disabled = battle_state.energy < cost3
	_upgrade_btn.visible = true
	else:
		_add_hint("已满级")

	call_deferred("_position_popup_near_tower", _tower)


func get_tower_ref() -> Node2D:
	return _tower


func is_point_in_popup(canvas_pos: Vector2) -> bool:
	if _popup == null or not visible:
		return false
	var local := _popup.get_global_transform_with_canvas().affine_inverse() * canvas_pos
	return Rect2(Vector2.ZERO, _popup.size).has_point(local)


func hide_panel() -> void:
	if _tower != null and is_instance_valid(_tower) and _tower.has_method("set_selected"):
		_tower.set_selected(false)
	_tower = null
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	closed.emit()


func _lock_popup_size() -> void:
	_popup.custom_minimum_size = POPUP_SIZE
	_popup.size = POPUP_SIZE


func _position_popup_near_tower(tower: Node2D) -> void:
	if tower == null or not is_instance_valid(tower):
		return
	_lock_popup_size()
	var view_size := _view_size()
	var tower_canvas := tower.get_global_transform_with_canvas().origin
	var tower_local := get_global_transform_with_canvas().affine_inverse() * tower_canvas
	var pos := tower_local + Vector2(-POPUP_SIZE.x * 0.5, -POPUP_SIZE.y - 12.0)
	var max_x := maxf(6.0, view_size.x - POPUP_SIZE.x - 6.0)
	var max_y := maxf(96.0, view_size.y - POPUP_SIZE.y - 108.0)
	pos.x = clampf(pos.x, 6.0, max_x)
	pos.y = clampf(pos.y, 96.0, max_y)
	_popup.position = pos


func _view_size() -> Vector2:
	if size.x >= 10.0 and size.y >= 10.0:
		return size
	var host := get_parent() as Control
	if host != null and host.size.x >= 10.0 and host.size.y >= 10.0:
		return host.size
	return MapLayout.DESIGN_SIZE


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and visible and _tower != null:
		_position_popup_near_tower(_tower)


func _make_branch_button(branch: Dictionary, cost: int, can_pay: bool) -> Button:
	var bid: String = branch.get("id", "")
	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.clip_text = false
	btn.add_theme_font_size_override("font_size", 9)
	btn.text = "%s\n%d" % [branch.get("name", bid), cost] if can_pay else "%s\n能量不足" % branch.get("name", bid)
	btn.disabled = not can_pay
	StyleBTheme.style_compact_button(btn, PixelIcons.get_branch_color(bid))
	btn.add_theme_color_override("font_color", PixelIcons.get_branch_color(bid))
	if can_pay:
		btn.pressed.connect(func(): branch_chosen.emit(bid))
	return btn


func _add_hint(text: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 9)
	StyleBTheme.style_label(lbl, StyleBTheme.TEXT_DIM)
	_content_box.add_child(lbl)


func _clear_content() -> void:
	for c in _content_box.get_children():
		c.queue_free()


func _on_upgrade_three() -> void:
	upgrade_to_three.emit()
