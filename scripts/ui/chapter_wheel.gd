class_name ChapterWheel
extends Control

## 竖向星图：沿航线透视滑动，近大远小，消失点在顶部。

signal chapter_focused(chapter_id: int)
signal chapter_chosen(chapter_id: int)

const SPACING := 268.0
const CARD_H := 280.0
const _NEAR_SCALE := 1.0
const _FAR_K := 0.88

var offset_index: float = 0.0

var _cards: Array[ChapterCard] = []
var _dragging: bool = false
var _last_y: float = 0.0
var _press_y: float = 0.0
var _moved: bool = false
var _velocity: float = 0.0
var _snap_tween: Tween
var _focused_id: int = 0
var _route_line: Line2D


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout_cards)
	_route_line = Line2D.new()
	_route_line.name = "RouteTexture"
	_route_line.width = 18.0
	_route_line.texture = GameArt.map_tex("path_neon")
	_route_line.texture_mode = Line2D.LINE_TEXTURE_TILE
	_route_line.default_color = Color(1, 0.82, 0.42, 0.82)
	_route_line.z_index = -1
	_route_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_route_line)


func set_cards(cards: Array[ChapterCard]) -> void:
	for c in _cards:
		if is_instance_valid(c):
			c.queue_free()
	_cards.clear()
	for c in cards:
		add_child(c)
		_cards.append(c)
	_layout_cards()


func focus_chapter(chapter_id: int, instant: bool = false) -> void:
	var idx: int = _index_of(chapter_id)
	if idx < 0:
		idx = 0
	if instant:
		offset_index = float(idx)
		_layout_cards()
	else:
		_tween_to(float(idx))


func _index_of(chapter_id: int) -> int:
	for i in _cards.size():
		if _cards[i].chapter_id == chapter_id:
			return i
	return -1


func _max_index() -> float:
	return float(maxi(0, _cards.size() - 1))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_nudge(-1.0)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_nudge(1.0)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_begin_drag(mb.position.y)
			else:
				_end_drag(mb.position.y)
			accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_drag_to((event as InputEventMouseMotion).position.y)
		accept_event()
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_begin_drag(st.position.y)
		else:
			_end_drag(st.position.y)
		accept_event()
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if not _dragging:
			_begin_drag(sd.position.y)
		_drag_to(sd.position.y)
		accept_event()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_up"):
		_nudge(-1.0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_nudge(1.0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		var idx: int = _nearest_index()
		if idx >= 0:
			chapter_chosen.emit(_cards[idx].chapter_id)
			get_viewport().set_input_as_handled()


func _nudge(delta: float) -> void:
	_tween_to(clampf(roundf(offset_index) + delta, 0.0, _max_index()))


func _begin_drag(y: float) -> void:
	_kill_snap()
	_dragging = true
	_last_y = y
	_press_y = y
	_moved = false
	_velocity = 0.0


func _drag_to(y: float) -> void:
	var dy: float = y - _last_y
	_last_y = y
	if absf(y - _press_y) > 12.0:
		_moved = true
	offset_index -= dy / SPACING
	offset_index = clampf(offset_index, 0.0, _max_index())
	_velocity = -dy
	_layout_cards()


func _end_drag(y: float) -> void:
	if not _dragging:
		return
	_dragging = false
	if not _moved:
		var idx: int = _hit_index(y)
		if idx >= 0:
			if absf(float(idx) - offset_index) < 0.38:
				chapter_chosen.emit(_cards[idx].chapter_id)
			else:
				_tween_to(float(idx))
			return
	var coast: float = clampf(offset_index + _velocity / SPACING * 0.22, 0.0, _max_index())
	_tween_to(roundf(coast))


func _tween_to(target: float) -> void:
	_kill_snap()
	_snap_tween = create_tween()
	_snap_tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_snap_tween.tween_method(_set_offset, offset_index, target, 0.32)


func _set_offset(v: float) -> void:
	offset_index = v
	_layout_cards()


func _kill_snap() -> void:
	if _snap_tween != null and _snap_tween.is_valid():
		_snap_tween.kill()
	_snap_tween = null


func _nearest_index() -> int:
	if _cards.is_empty():
		return -1
	return clampi(int(round(offset_index)), 0, _cards.size() - 1)


func _hit_index(y: float) -> int:
	var best: int = _nearest_index()
	var best_d: float = 9999.0
	for i in _cards.size():
		var vis: Vector2 = _visual_planet(_cards[i])
		var d: float = absf(y - vis.y)
		if d < best_d:
			best_d = d
			best = i
	if best_d > SPACING * 0.62:
		return _nearest_index()
	return best


func _depth_scale(signed: float) -> float:
	return clampf(1.0 / (1.0 + absf(signed) * _FAR_K), 0.20, _NEAR_SCALE)


func _project_y(signed: float) -> float:
	var focus_y: float = size.y * 0.56
	var vanish_y: float = 56.0
	var floor_y: float = size.y - 52.0
	if signed <= 0.0:
		var t: float = -signed
		var u: float = t / (t + 0.92)
		return lerpf(focus_y, vanish_y, u)
	var t2: float = signed
	var u2: float = t2 / (t2 + 1.05)
	return lerpf(focus_y, floor_y, u2)


func _project_x(card: ChapterCard, signed: float) -> float:
	var near_side: float = 150.0 if card.planet_on_left else size.x - 150.0
	var t: float = absf(signed)
	var u: float = t / (t + 0.85)
	return lerpf(near_side, size.x * 0.5, u * 0.90)


func _edge_fade(y: float) -> float:
	var top_band: float = 130.0
	var bot_band: float = 120.0
	var ft: float = clampf(y / top_band, 0.0, 1.0)
	var fb: float = clampf((size.y - y) / bot_band, 0.0, 1.0)
	ft = ft * ft * (3.0 - 2.0 * ft)
	fb = fb * fb * (3.0 - 2.0 * fb)
	return minf(ft, fb)


func _visual_planet(card: ChapterCard) -> Vector2:
	return card.position + card.pivot_offset


func _layout_cards() -> void:
	if size.y < 8.0 or _cards.is_empty():
		return
	for i in _cards.size():
		var card: ChapterCard = _cards[i]
		var signed: float = float(i) - offset_index
		card.size = Vector2(size.x, CARD_H)
		var s: float = _depth_scale(signed)
		card.scale = Vector2(s, s)
		card.apply_depth(signed)
		var pc: Vector2 = card.planet_center()
		card.pivot_offset = pc
		var target := Vector2(_project_x(card, signed), _project_y(signed))
		card.position = target - pc
		var fade: float = _edge_fade(target.y)
		card.modulate.a *= fade
		card.z_index = int(30.0 - absf(signed) * 10.0)
		if _route_line:
			_route_line.points = PackedVector2Array(_cards.map(func(card: ChapterCard) -> Vector2: return _visual_planet(card)))
	var nidx: int = _nearest_index()
	if nidx >= 0:
		var fid: int = _cards[nidx].chapter_id
		if fid != _focused_id:
			_focused_id = fid
			chapter_focused.emit(fid)
