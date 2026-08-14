class_name ChapterCard
extends Control

## 星图上的章节节点：行星球体 + 玻璃信息条，没有卡片底。

var chapter_id: int = 1
var unlocked: bool = true
var completed: bool = false
var planet_id: String = "earth"
var planet_on_left: bool = true
var _accent: Color = StyleBTheme.GOLD
var _glow: bool = false
var _planet_r: float = 72.0
var _title: String = ""
var _status: String = ""
var _reward: String = ""
var _tex: TextureRect
var _chip: PanelContainer
var _back: Control
var _fx: Control
var _title_lbl: Label
var _status_lbl: Label
var _reward_lbl: Label
var _depth_fog: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)
	_ensure()


func _process(_delta: float) -> void:
	if _glow and unlocked:
		queue_redraw()


func setup(chapter: Dictionary, is_unlocked: bool, is_complete: bool, cleared: int, total: int, stars: int, max_stars: int) -> void:
	chapter_id = int(chapter.get("id", 1))
	unlocked = is_unlocked
	completed = is_complete
	planet_id = str(chapter.get("hero", "earth"))
	planet_on_left = (chapter_id % 2) == 1
	_accent = Color(str(chapter.get("accent", "#FFD166")))
	_title = "第%s章  ·  %s" % [MapHud.cn_num(chapter_id), str(chapter.get("name", ""))]
	_reward = GameData.three_star_reward_text(false)
	if not unlocked:
		_status = str(chapter.get("unlock_hint", "通关上一章解锁"))
		_reward = ""
	elif completed:
		_status = "已完成  %d/%d ★" % [stars, max_stars]
	else:
		_status = "进行中  %d/%d 关" % [cleared, total]
	_ensure()
	_title_lbl.text = _title
	_status_lbl.text = _status
	_reward_lbl.text = _reward
	_reward_lbl.visible = not _reward.is_empty()
	if not unlocked:
		StyleBTheme.style_on_space(_status_lbl, StyleBTheme.TEXT_DIM)
	elif completed:
		StyleBTheme.style_on_space(_status_lbl, StyleBTheme.GOLD)
	else:
		StyleBTheme.style_on_space(_status_lbl, StyleBTheme.ACCENT)
	GameArt.apply_planet_orb(_tex, planet_id, not unlocked)
	_chip.add_theme_stylebox_override("panel", MapHud.glass_style(_accent if unlocked else Color("#64748B"), unlocked and not completed))
	queue_redraw()


func apply_depth(signed_dist: float) -> void:
	var depth: float = absf(signed_dist)
	_glow = depth < 0.38
	var fog: float = clampf(depth / 2.4, 0.0, 1.0)
	_depth_fog = fog
	modulate = Color(1, 1, 1, lerpf(1.0, 0.28, fog))
	_planet_r = lerpf(120.0, 64.0, fog)
	if _chip:
		_chip.modulate = Color(1, 1, 1, lerpf(1.0, 0.35, fog))
	set_process(_glow and unlocked)
	queue_redraw()
	_layout()


func planet_center() -> Vector2:
	var x: float = 132.0 if planet_on_left else size.x - 132.0
	return Vector2(x, size.y * 0.52)


func _ensure() -> void:
	if _tex != null:
		return
	_back = Control.new()
	_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_back.draw.connect(_on_back_draw)
	add_child(_back)
	_tex = TextureRect.new()
	_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_tex.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(_tex)

	_fx = Control.new()
	_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx.draw.connect(_on_fx_draw)
	add_child(_fx)

	_chip = PanelContainer.new()
	_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_chip)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chip.add_child(vb)
	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 20)
	StyleBTheme.style_glow_title(_title_lbl, 20, Color.WHITE)
	StyleBTheme.style_on_space(_title_lbl, Color.WHITE)
	_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_title_lbl)
	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 13)
	StyleBTheme.style_on_space(_status_lbl, StyleBTheme.TEXT_DIM)
	_status_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_status_lbl)
	_reward_lbl = Label.new()
	_reward_lbl.add_theme_font_size_override("font_size", 12)
	StyleBTheme.style_on_space(_reward_lbl, StyleBTheme.GOLD)
	_reward_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(_reward_lbl)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_layout()


func _layout() -> void:
	if _tex == null:
		return
	var pc: Vector2 = planet_center()
	var d: float = _planet_r * 2.0
	_tex.position = pc - Vector2(d, d) * 0.5
	_tex.size = Vector2(d, d)
	var fog: float = _depth_fog
	var chip_w: float = lerpf(minf(260.0, size.x - d - 56.0), 118.0, fog)
	var chip_x: float = pc.x + _planet_r + 12.0 if planet_on_left else pc.x - _planet_r - 12.0 - chip_w
	_chip.position = Vector2(chip_x, pc.y - 40.0)
	_chip.size = Vector2(chip_w, 0)
	_chip.reset_size()
	if _fx:
		_fx.position = Vector2.ZERO
		_fx.size = size
	if _back:
		_back.position = Vector2.ZERO
		_back.size = size


func _draw() -> void:
	_layout()
	if _back:
		_back.queue_redraw()
	if _fx:
		_fx.queue_redraw()


func _on_back_draw() -> void:
	var pc: Vector2 = planet_center()
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
	MapHud.draw_planet_volume(
		_back, pc, _planet_r, GameArt.planet_color(planet_id), _glow and unlocked, pulse
	)


func _on_fx_draw() -> void:
	var pc: Vector2 = planet_center()
	if GameArt.planet_tex(planet_id) == null:
		GameArt.draw_planet(_fx, planet_id, pc, _planet_r, _tex.modulate)
	if _glow and unlocked:
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
		MapHud.draw_select_glow(_fx, pc, _planet_r, StyleBTheme.ACCENT if not completed else StyleBTheme.GOLD, pulse)
	if not unlocked:
		MapHud.draw_hex_lock(_fx, pc, 26.0)
