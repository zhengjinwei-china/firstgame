class_name PixelIcons
extends RefCounted

const _UiFontUtil := preload("res://scripts/ui/ui_font_util.gd")

## 程序化像素风绘制（暂无美术资源时用）


static func draw_tower(canvas: CanvasItem, tower_id: String, center: Vector2 = Vector2.ZERO) -> void:
	match tower_id:
		"pulse":
			_draw_pulse_turret(canvas, center)
		"hammer":
			_draw_hammer_cannon(canvas, center)
		"prism":
			_draw_prism_laser(canvas, center)
		"gravity":
			_draw_gravity_ring(canvas, center)
		"mine":
			_draw_mine_pod(canvas, center)
		"relay":
			_draw_relay_antenna(canvas, center)
		"ossuary":
			canvas.draw_circle(center, 12.0, Color("#4ADE80"))
			canvas.draw_circle(center + Vector2(0, -4), 8.0, Color("#E2E8F0"))
		"arcanist":
			canvas.draw_circle(center, 10.0, Color("#7C3AED"))
			canvas.draw_line(center, center + Vector2(0, -18), Color("#C4B5FD"), 3.0)
		"wyrm":
			canvas.draw_circle(center, 12.0, Color("#FB923C"))
			canvas.draw_circle(center + Vector2(0, -10), 6.0, Color("#FDE047"))
		"lich":
			canvas.draw_circle(center, 11.0, Color("#A78BFA"))
			canvas.draw_circle(center + Vector2(0, -12), 5.0, Color("#E9D5FF"))
		_:
			canvas.draw_rect(Rect2(center - Vector2(16, 16), Vector2(32, 32)), Color.CYAN)


static func draw_enemy(canvas: CanvasItem, enemy_id: String, center: Vector2 = Vector2.ZERO, mod: Color = Color.WHITE) -> void:
	match enemy_id:
		"scout":
			_draw_scout_drone(canvas, center, mod)
		"armor":
			_draw_armor_ship(canvas, center, mod)
		"splitter":
			_draw_splitter(canvas, center, mod)
		"shield":
			_draw_shield_ship(canvas, center, mod)
		"boss":
			_draw_boss(canvas, center, mod)
		"skitter":
			_draw_skitter(canvas, center, mod)
		"bulwark":
			_draw_bulwark(canvas, center, mod)
		"hornet":
			_draw_hornet(canvas, center, mod)
		"moth":
			_draw_moth(canvas, center, mod)
		"bomber":
			_draw_bomber(canvas, center, mod)
		_:
			canvas.draw_rect(Rect2(center - Vector2(12, 12), Vector2(24, 24)), mod)


static func _draw_pulse_turret(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p + Vector2(-14, -6), Vector2(28, 16)), Color("#2D3748"))
	c.draw_rect(Rect2(p + Vector2(-4, -18), Vector2(8, 14)), Color("#00E5FF"))
	c.draw_rect(Rect2(p + Vector2(-2, -24), Vector2(4, 8)), Color("#7DF9FF"))
	c.draw_circle(p + Vector2(0, 2), 10.0, Color("#1A202C"))
	c.draw_circle(p + Vector2(0, 2), 6.0, Color("#00E5FF55"))


static func _draw_hammer_cannon(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p + Vector2(-18, -10), Vector2(36, 20)), Color("#4A5568"))
	c.draw_rect(Rect2(p + Vector2(4, -8), Vector2(22, 8)), Color("#FF6B35"))
	c.draw_rect(Rect2(p + Vector2(22, -10), Vector2(8, 12)), Color("#FFB347"))
	c.draw_circle(p + Vector2(-6, 0), 8.0, Color("#2D3748"))


static func _draw_prism_laser(c: CanvasItem, p: Vector2) -> void:
	var pts := PackedVector2Array([p + Vector2(0, -18), p + Vector2(16, 0), p + Vector2(0, 18), p + Vector2(-16, 0)])
	c.draw_colored_polygon(pts, Color("#9F7AEA"))
	c.draw_polyline(pts, Color("#E9D8FD"), 2.0, true)
	c.draw_line(p, p + Vector2(0, -22), Color("#00FFCC"), 3.0)


static func _draw_gravity_ring(c: CanvasItem, p: Vector2) -> void:
	c.draw_arc(p, 16.0, 0, TAU, 24, Color("#63B3ED"), 4.0)
	c.draw_circle(p, 6.0, Color("#3182CE"))
	c.draw_circle(p, 14.0, Color("#63B3ED33"))


static func _draw_mine_pod(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p + Vector2(-12, -12), Vector2(24, 24)), Color("#744210"))
	c.draw_circle(p + Vector2(-6, -6), 3.0, Color("#FF6B35"))
	c.draw_circle(p + Vector2(6, -6), 3.0, Color("#FF6B35"))
	c.draw_circle(p + Vector2(0, 6), 3.0, Color("#FF6B35"))


static func _draw_relay_antenna(c: CanvasItem, p: Vector2) -> void:
	c.draw_rect(Rect2(p + Vector2(-8, -4), Vector2(16, 16)), Color("#2F855A"))
	c.draw_line(p + Vector2(0, -4), p + Vector2(0, -20), Color("#68D391"), 3.0)
	c.draw_line(p + Vector2(-10, -14), p + Vector2(10, -14), Color("#68D391"), 2.0)
	c.draw_arc(p + Vector2(0, -6), 12.0, PI * 1.1, PI * 1.9, 12, Color("#68D39144"), 2.0)


static func _draw_scout_drone(c: CanvasItem, p: Vector2, mod: Color) -> void:
	var body := PackedVector2Array([p + Vector2(0, -8), p + Vector2(9, 3), p + Vector2(0, 7), p + Vector2(-9, 3)])
	c.draw_colored_polygon(body, mod)
	c.draw_circle(p + Vector2(0, -2), 3.0, Color("#FF7A18"))
	# 短粗机械腿，贴身，不向外甩长
	var stub := mod.lightened(0.15)
	for side in [-1.0, 1.0]:
		c.draw_line(p + Vector2(side * 7, -1), p + Vector2(side * 11, 4), stub, 2.4)
		c.draw_line(p + Vector2(side * 8, 3), p + Vector2(side * 11, 8), stub, 2.2)
		c.draw_line(p + Vector2(side * 6, 6), p + Vector2(side * 8, 10), stub, 2.0)


static func _draw_armor_ship(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(-16, -10), Vector2(32, 20)), mod)
	c.draw_rect(Rect2(p + Vector2(-10, -6), Vector2(20, 12)), mod.darkened(0.25))
	c.draw_rect(Rect2(p + Vector2(10, -4), Vector2(8, 8)), mod.lightened(0.2))


static func _draw_splitter(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(-12, -12), Vector2(24, 24)), mod)
	c.draw_line(p + Vector2(-8, -8), p + Vector2(8, 8), Color.WHITE, 2.0)
	c.draw_line(p + Vector2(8, -8), p + Vector2(-8, 8), Color.WHITE, 2.0)


static func _draw_shield_ship(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_circle(p, 14.0, Color("#4299E155"))
	c.draw_rect(Rect2(p + Vector2(-10, -8), Vector2(20, 16)), mod)
	c.draw_arc(p, 14.0, 0, TAU, 20, Color("#63B3ED"), 2.0)


static func _draw_boss(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(-22, -18), Vector2(44, 36)), mod)
	c.draw_rect(Rect2(p + Vector2(-14, -10), Vector2(28, 20)), mod.darkened(0.3))
	c.draw_circle(p + Vector2(0, 0), 8.0, Color("#FF0000"))
	c.draw_line(p + Vector2(-22, 0), p + Vector2(-30, -8), mod.lightened(0.2), 3.0)
	c.draw_line(p + Vector2(22, 0), p + Vector2(30, -8), mod.lightened(0.2), 3.0)


static func _draw_skitter(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -7), p + Vector2(8, -1), p + Vector2(5, 7), p + Vector2(-5, 7), p + Vector2(-8, -1),
	]), mod)
	c.draw_circle(p + Vector2(0, -1), 2.4, Color("#FF7A18"))
	var stub := mod.lightened(0.2)
	for side in [-1.0, 1.0]:
		c.draw_line(p + Vector2(side * 6, 0), p + Vector2(side * 9, 4), stub, 2.2)
		c.draw_line(p + Vector2(side * 7, 4), p + Vector2(side * 9, 8), stub, 2.0)


static func _draw_bulwark(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_rect(Rect2(p + Vector2(-18, -14), Vector2(36, 28)), mod.darkened(0.15))
	c.draw_rect(Rect2(p + Vector2(-14, -10), Vector2(28, 20)), mod)
	c.draw_rect(Rect2(p + Vector2(-20, -6), Vector2(6, 16)), mod.lightened(0.15))
	c.draw_rect(Rect2(p + Vector2(14, -6), Vector2(6, 16)), mod.lightened(0.15))
	c.draw_circle(p + Vector2(0, -2), 5.0, Color("#FF6B35"))


static func _draw_hornet(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -14), p + Vector2(16, 0), p + Vector2(0, 10), p + Vector2(-16, 0),
	]), Color("#FFD166"))
	c.draw_line(p + Vector2(-20, -4), p + Vector2(-8, -2), mod, 2.0)
	c.draw_line(p + Vector2(20, -4), p + Vector2(8, -2), mod, 2.0)
	c.draw_line(p, p + Vector2(0, -20), Color("#00E5FF"), 2.5)
	c.draw_circle(p + Vector2(0, 0), 4.0, Color("#0B1220"))


static func _draw_moth(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(-18, -4), p + Vector2(-6, -12), p + Vector2(0, -2), p + Vector2(6, -12), p + Vector2(18, -4),
		p + Vector2(0, 10),
	]), mod * Color(1, 1, 1, 0.82))
	c.draw_arc(p, 10.0, 0, TAU, 20, Color("#9F7AEA88"), 2.0)
	c.draw_circle(p + Vector2(0, 2), 3.0, Color("#E9D8FD"))


static func _draw_bomber(c: CanvasItem, p: Vector2, mod: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -12), p + Vector2(18, 2), p + Vector2(8, 12), p + Vector2(-8, 12), p + Vector2(-18, 2),
	]), mod.darkened(0.1))
	c.draw_circle(p + Vector2(0, 8), 6.0, Color("#FF6B35"))
	c.draw_circle(p + Vector2(0, 8), 3.0, Color("#FFD166"))
	c.draw_line(p + Vector2(-16, 0), p + Vector2(-24, -6), Color("#00E5FF"), 2.0)
	c.draw_line(p + Vector2(16, 0), p + Vector2(24, -6), Color("#00E5FF"), 2.0)


static func _ui_font() -> Font:
	return _UiFontUtil.get_font()


static func draw_spawn_portal(c: CanvasItem, p: Vector2, path_id: String, alpha: float = 1.0, pulse: float = 1.0) -> void:
	var col := Color(0.1, 1.0, 0.3, alpha)
	var r := 32.0 * pulse
	c.draw_circle(p, r + 14.0, Color(0.1, 1.0, 0.3, alpha * 0.25))
	c.draw_arc(p, r, 0, TAU, 48, col, 5.0)
	c.draw_arc(p, r - 10.0, 0, TAU, 36, Color.WHITE, 3.0)
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(0, -14.0 * pulse),
		p + Vector2(12.0 * pulse, 10.0 * pulse),
		p + Vector2(-12.0 * pulse, 10.0 * pulse),
	]), col)
	c.draw_string(_ui_font(), p + Vector2(-40, 44), "入口%s" % path_id, HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color.WHITE)


static func draw_base_core(c: CanvasItem, p: Vector2, pulse: float = 1.0) -> void:
	var col := Color(1.0, 0.15, 0.25)
	var r := 22.0 * pulse
	c.draw_circle(p, r + 16.0, Color(1.0, 0.2, 0.3, 0.35))
	c.draw_circle(p, r + 6.0, Color(1.0, 0.4, 0.5, 0.55))
	c.draw_rect(Rect2(p + Vector2(-32, -28), Vector2(64, 56)), Color("#334155"))
	c.draw_circle(p, r, col)
	c.draw_circle(p, 8.0, Color.WHITE)
	c.draw_string(_ui_font(), p + Vector2(-40, 46), "基地", HORIZONTAL_ALIGNMENT_CENTER, 80, 16, Color.WHITE)


static func get_branch_color(branch_id: String) -> Color:
	match branch_id:
		"rapid", "overload": return Color("#FFD166")
		"frost", "field", "bind": return Color("#63B3ED")
		"siege", "pierce": return Color("#9F7AEA")
		"blast", "cluster", "napalm": return Color("#FF6B35")
		"damage", "wither": return Color("#FC8181")
		"range", "crown": return Color("#68D391")
		"devour": return Color("#4ADE80")
		"spike": return Color("#E7E5E4")
		"chain": return Color("#C084FC")
		"freeze": return Color("#67E8F9")
		"flame": return Color("#FB923C")
		"lance": return Color("#FDE047")
		_: return Color("#00E5FF")


static func draw_branch_badge(c: CanvasItem, branch_id: String, center: Vector2, radius: float = 14.0) -> void:
	var col := get_branch_color(branch_id)
	c.draw_circle(center, radius + 3.0, Color(0, 0, 0, 0.45))
	c.draw_circle(center, radius, col.darkened(0.15))
	match branch_id:
		"rapid", "overload":
			c.draw_line(center + Vector2(-8, 4), center + Vector2(0, -10), Color.WHITE, 2.5)
			c.draw_line(center + Vector2(0, -10), center + Vector2(8, 4), Color.WHITE, 2.5)
		"frost", "field":
			c.draw_circle(center, radius * 0.45, Color.WHITE, 2.0)
			for i in 4:
				var a := float(i) * TAU / 4.0
				c.draw_line(center, center + Vector2(cos(a), sin(a)) * radius * 0.75, Color.WHITE, 2.0)
		"bind":
			c.draw_arc(center + Vector2(0, 2), radius * 0.55, 0, PI, 12, Color.WHITE, 2.5)
			c.draw_line(center + Vector2(-radius * 0.55, 2), center + Vector2(radius * 0.55, 2), Color.WHITE, 2.5)
		"siege", "pierce":
			c.draw_rect(Rect2(center + Vector2(-7, -7), Vector2(14, 14)), Color.WHITE, false, 2.0)
			c.draw_line(center + Vector2(-9, 9), center + Vector2(9, -9), Color("#FF4444"), 2.5)
		"blast", "napalm", "cluster":
			for i in 6:
				var a := float(i) * TAU / 6.0
				c.draw_line(center, center + Vector2(cos(a), sin(a)) * radius * 0.8, col.lightened(0.35), 2.0)
			c.draw_circle(center, 4.0, Color.WHITE)
		"damage":
			c.draw_line(center + Vector2(0, 8), center + Vector2(0, -8), Color.WHITE, 3.0)
			c.draw_line(center + Vector2(-6, -2), center + Vector2(0, -8), Color.WHITE, 3.0)
			c.draw_line(center + Vector2(6, -2), center + Vector2(0, -8), Color.WHITE, 3.0)
		"range":
			c.draw_arc(center, radius * 0.65, 0, TAU, 24, Color.WHITE, 2.0)
			c.draw_circle(center, 3.0, Color.WHITE)
		_:
			c.draw_circle(center, radius * 0.35, Color.WHITE)


static func draw_tower_with_branch(
	c: CanvasItem,
	tower_id: String,
	branch_id: String,
	center: Vector2,
) -> void:
	draw_tower(c, tower_id, center + Vector2(-12, 4))
	if branch_id != "":
		draw_branch_badge(c, branch_id, center + Vector2(20, -20), 13.0)
