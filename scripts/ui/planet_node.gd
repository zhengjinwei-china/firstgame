class_name PlanetNode
extends Control

signal chosen(level_id: int)

var level_id: int = 1
var planet_id: String = "earth"
var title_text: String = ""
var locked: bool = false
var is_boss: bool = false
var is_current: bool = false
var stars: int = 0
var label_on_right: bool = true
var _r: float = 72.0
var _tex: TextureRect
var _name: Label
var _name_chip: PanelContainer
var _back: TextureRect
var _fx: Control
var _lock_icon: TextureRect
var _star_row: HBoxContainer
var _built: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	_ensure()


func setup(entry: Dictionary, is_locked: bool, star_count: int, selected: bool, on_right: bool) -> void:
	level_id = int(entry.get("level_id", 1))
	planet_id = str(entry.get("planet", "earth"))
	title_text = str(entry.get("title", "关卡 %d" % level_id))
	locked = is_locked
	is_boss = bool(entry.get("boss", false))
	is_current = selected
	stars = star_count
	label_on_right = on_right
	_refresh_radius()
	_ensure()
	_name.text = "%d  %s" % [level_id, title_text]
	StyleBTheme.style_on_space(_name, StyleBTheme.TEXT_DIM if locked else Color(1, 0.97, 0.9, 1))
	GameArt.apply_planet_orb(_tex, planet_id, locked)
	_refresh_fx()
	_apply_size()
	set_process(is_current and not locked)
	_refresh_fx()
	queue_redraw()
	_layout()


func set_current(on: bool) -> void:
	is_current = on
	_refresh_radius()
	_apply_size()
	set_process(is_current and not locked)
	queue_redraw()
	_layout()


func _refresh_radius() -> void:
	_r = 86.0 if is_boss else 74.0
	if is_current and not locked:
		_r += 8.0


func _apply_size() -> void:
	custom_minimum_size = Vector2(320, _r * 2.0 + 44.0)
	size = custom_minimum_size


func planet_center() -> Vector2:
	return Vector2(_r + 6.0 if label_on_right else size.x - _r - 6.0, _r + 4.0)


func clearance() -> float:
	return _r * 1.24 + 8.0


func _ensure() -> void:
	if _built:
		return
	_built = true
	_back = TextureRect.new()
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_back.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_back.texture = MapHud.select_glow_tex()
	add_child(_back)
	_tex = TextureRect.new()
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_tex)
	_name_chip = PanelContainer.new()
	_name_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleBTheme.style_hud_chip(_name_chip)
	add_child(_name_chip)
	_name = Label.new()
	_name.autowrap_mode = TextServer.AUTOWRAP_OFF
	_name.clip_text = false
	_name.add_theme_font_size_override("font_size", 15)
	_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleBTheme.style_on_space(_name, Color(1, 0.97, 0.9, 1))
	_name_chip.add_child(_name)
	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx)
	_lock_icon = TextureRect.new()
	_lock_icon.texture = StyleBTheme.frame_tex("lock")
	_lock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_lock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(_lock_icon)
	_star_row = MapHud.make_star_row(stars, 22.0)
	_star_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.add_child(_star_row)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	if not _built:
		return
	var pc: Vector2 = planet_center()
	var d: float = _r * 2.0
	_tex.position = pc - Vector2(d, d) * 0.5
	_tex.size = Vector2(d, d)
	_name_chip.reset_size()
	var ns: Vector2 = _name_chip.get_combined_minimum_size()
	ns.x = maxf(ns.x, 72.0)
	ns.y = maxf(ns.y, 28.0)
	_name_chip.size = ns
	if label_on_right:
		_name_chip.position = Vector2(pc.x + _r + 8.0, pc.y - ns.y * 0.5)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		_name_chip.position = Vector2(pc.x - _r - 8.0 - ns.x, pc.y - ns.y * 0.5)
		_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if _fx:
		_fx.position = Vector2.ZERO
		_fx.size = size
		_lock_icon.position = pc - Vector2(28, 28)
		_lock_icon.size = Vector2(56, 56)
		_star_row.position = Vector2(pc.x - 42, pc.y + _r + 4)
		_star_row.size = Vector2(84, 28)
	if _back:
		_back.position = pc - Vector2(_r * 1.18, _r * 1.18)
		_back.size = Vector2(_r * 2.36, _r * 2.36)


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
	or (event is InputEventScreenTouch and event.pressed):
		chosen.emit(level_id)
		accept_event()


func _process(_delta: float) -> void:
	if is_current and not locked:
		var pulse: float = 0.62 + 0.38 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004))
		_back.modulate.a = pulse


func _refresh_fx() -> void:
	if _back == null:
		return
	_back.visible = is_current and not locked
	_back.modulate = Color(0.2, 0.9, 1.0, 0.8)
	_lock_icon.visible = locked
	_star_row.visible = not locked
	if _star_row != null:
		for child in _star_row.get_children():
			if child is TextureRect:
				var i: int = child.get_index()
				child.modulate = Color.WHITE if i < stars else Color(0.22, 0.24, 0.28, 0.55)
