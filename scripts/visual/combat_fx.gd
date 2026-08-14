class_name CombatFx
extends Node2D

## 打击特效：枪口焰、弹道、命中火花、爆炸环

const MAX_LIVE := 28

static var live_count: int = 0

var _life: float = 0.28
var _max_life: float = 0.28
var _from: Vector2 = Vector2.ZERO
var _to: Vector2 = Vector2.ZERO
var _color: Color = Color("#00E5FF")
var _kind: String = "beam"  # beam | bolt | blast | hit
var _bits: Array = []


static func spawn(parent: Node, from: Vector2, to: Vector2, tower_id: String = "pulse", aoe: bool = false) -> void:
	if parent == null or live_count >= MAX_LIVE:
		return
	var fx := CombatFx.new()
	parent.add_child(fx)
	fx.z_index = 22
	fx.setup(fx.to_local(from), fx.to_local(to), tower_id, aoe)


static func spawn_hit(parent: Node, at: Vector2, color: Color = Color("#FF9F43")) -> void:
	if parent == null or live_count >= MAX_LIVE:
		return
	var fx := CombatFx.new()
	parent.add_child(fx)
	fx.z_index = 24
	fx.setup_hit(fx.to_local(at), color)


func _enter_tree() -> void:
	live_count += 1


func _exit_tree() -> void:
	live_count = maxi(live_count - 1, 0)


func setup(from: Vector2, to: Vector2, tower_id: String, aoe: bool) -> void:
	_from = from
	_to = to
	match tower_id:
		"hammer":
			_color = Color("#FF7A18")
			_kind = "bolt"
			_max_life = 0.22
		"prism":
			_color = Color("#C4B5FD")
			_kind = "beam"
			_max_life = 0.26
		"gravity":
			_color = Color("#38BDF8")
			_kind = "beam"
			_max_life = 0.34
		"mine":
			_color = Color("#F59E0B")
			_kind = "blast"
			_max_life = 0.4
		"relay":
			_color = Color("#34D399")
			_kind = "beam"
			_max_life = 0.22
		"ossuary":
			_color = Color("#4ADE80")
			_kind = "soul"
			_max_life = 0.22
		"arcanist":
			_color = Color("#C084FC")
			_kind = "chain"
			_max_life = 0.28
		"wyrm":
			_color = Color("#FB923C")
			_kind = "breath"
			_max_life = 0.36
		"lich":
			_color = Color("#A78BFA")
			_kind = "beam"
			_max_life = 0.26
		_:
			_color = Color("#00E5FF")
			_kind = "bolt"
			_max_life = 0.18
	if aoe and _kind != "breath" and _kind != "soul" and _kind != "chain":
		_kind = "blast"
		_max_life = maxf(_max_life, 0.36)
	_life = _max_life
	_seed_bits(6 if _kind == "blast" or _kind == "breath" else 4)
	queue_redraw()


static func spawn_execute(parent: Node, at: Vector2) -> void:
	if parent == null or live_count >= MAX_LIVE:
		return
	var fx := CombatFx.new()
	parent.add_child(fx)
	fx.z_index = 26
	var local := fx.to_local(at)
	fx._from = local
	fx._to = local
	fx._color = Color("#4ADE80")
	fx._kind = "execute"
	fx._max_life = 0.32
	fx._life = 0.32
	fx._seed_bits(8)
	fx.queue_redraw()


func setup_hit(at: Vector2, color: Color) -> void:
	_from = at
	_to = at
	_color = color
	_kind = "hit"
	_max_life = 0.18
	_life = _max_life
	_seed_bits(5)
	queue_redraw()


func _seed_bits(n: int) -> void:
	_bits.clear()
	for i in n:
		var ang := randf() * TAU
		var spd := randf_range(50.0, 180.0)
		_bits.append({
			"p": _to,
			"v": Vector2(cos(ang), sin(ang)) * spd,
			"r": randf_range(1.6, 3.4),
		})


func _process(delta: float) -> void:
	_life -= delta
	for b in _bits:
		b["p"] = b["p"] + b["v"] * delta
		b["v"] = b["v"] * (1.0 - 4.5 * delta)
		b["r"] = maxf(0.2, float(b["r"]) - delta * 8.0)
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _draw() -> void:
	var t := clampf(_life / _max_life, 0.0, 1.0)
	match _kind:
		"bolt":
			_draw_bolt(t)
		"blast":
			_draw_blast(t)
		"hit":
			_draw_hit(t)
		"soul":
			_draw_soul(t)
		"chain":
			_draw_chain(t)
		"breath":
			_draw_breath(t)
		"execute":
			_draw_execute(t)
		_:
			_draw_beam(t)
	_draw_bits(t)


func _draw_beam(t: float) -> void:
	draw_line(_from, _to, Color(_color, t * 0.22), 10.0)
	draw_line(_from, _to, Color(_color, t * 0.7), 4.0)
	draw_line(_from, _to, Color(1, 1, 1, t * 0.85), 1.6)
	_draw_muzzle(t)
	draw_circle(_to, 7.0 * t + 3.0, Color(_color, t * 0.45))
	draw_circle(_to, 3.0 * t + 1.5, Color.WHITE)


func _draw_bolt(t: float) -> void:
	var head := _from.lerp(_to, 1.0 - t * 0.15)
	var tail := _from.lerp(_to, clampf(1.0 - t - 0.18, 0.0, 1.0))
	draw_line(tail, head, Color(_color, t * 0.35), 8.0)
	draw_line(tail, head, Color(_color, t), 3.2)
	draw_circle(head, 5.0 + 3.0 * t, Color(_color, t))
	draw_circle(head, 2.4, Color.WHITE)
	_draw_muzzle(t)
	if t < 0.45:
		draw_circle(_to, 10.0 * (0.45 - t) / 0.45, Color(_color, t * 0.5))


func _draw_blast(t: float) -> void:
	var r := (1.0 - t) * 48.0 + 10.0
	draw_circle(_to, r, Color(_color, t * 0.22))
	draw_arc(_to, r, 0, TAU, 40, Color(_color, t * 0.9), 3.5)
	draw_arc(_to, r * 0.62, 0, TAU, 32, Color(1, 1, 1, t * 0.55), 2.0)
	_draw_muzzle(t * 0.6)
	draw_line(_from, _to, Color(_color, t * 0.25), 2.0)


func _draw_hit(t: float) -> void:
	draw_circle(_to, 12.0 * (1.0 - t) + 4.0, Color(_color, t * 0.4))
	draw_arc(_to, 10.0 * (1.0 - t) + 6.0, 0, TAU, 20, Color(1, 1, 1, t), 1.8)


func _draw_soul(t: float) -> void:
	_draw_bolt(t)
	var orb := GameArt.vfx_tex("soul_orb")
	if orb == null:
		return
	var head := _from.lerp(_to, 1.0 - t * 0.12)
	var sz := 22.0 + 10.0 * t
	GameArt.draw_texture_centered(self, orb, head, Vector2(sz, sz), Color(1, 1, 1, t))


func _draw_chain(t: float) -> void:
	_draw_beam(t)
	var dir := _to - _from
	var n := dir.normalized() if dir.length_squared() > 4.0 else Vector2.UP
	var side := Vector2(-n.y, n.x)
	var mid := _from.lerp(_to, 0.5) + side * (8.0 * sin(t * 18.0))
	draw_line(_from, mid, Color(_color, t * 0.9), 2.4)
	draw_line(mid, _to, Color(1, 1, 1, t * 0.8), 1.6)
	var orb := GameArt.vfx_tex("soul_orb")
	if orb != null:
		GameArt.draw_texture_centered(self, orb, _to, Vector2(18, 18), Color(0.85, 0.7, 1.0, t))


func _draw_breath(t: float) -> void:
	_draw_blast(t)
	var tex := GameArt.vfx_tex("dragon_breath")
	if tex == null:
		return
	var dist := maxf(_from.distance_to(_to), 24.0)
	var ang := (_to - _from).angle() + PI * 0.5
	draw_set_transform(_from, ang, Vector2.ONE)
	GameArt.draw_texture_centered(self, tex, Vector2(0, -dist * 0.45), Vector2(70.0, dist + 18.0), Color(1, 1, 1, t * 0.9))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_execute(t: float) -> void:
	var tex := GameArt.vfx_tex("execute")
	var s := 36.0 + (1.0 - t) * 28.0
	if tex != null:
		GameArt.draw_texture_centered(self, tex, _to, Vector2(s, s), Color(1, 1, 1, t))
	else:
		draw_circle(_to, s * 0.4, Color(_color, t * 0.5))
		draw_arc(_to, s * 0.5, 0, TAU, 24, Color(1, 1, 1, t), 2.0)


func _draw_muzzle(t: float) -> void:
	var dir := (_to - _from)
	if dir.length_squared() < 4.0:
		draw_circle(_from, 6.0 * t + 2.0, Color(_color, t))
		return
	dir = dir.normalized()
	var side := Vector2(-dir.y, dir.x)
	var tip := _from + dir * (10.0 + 8.0 * t)
	draw_colored_polygon(
		PackedVector2Array([
			_from + side * 3.0,
			_from - side * 3.0,
			tip,
		]),
		Color(_color, t * 0.85),
	)
	draw_circle(_from, 4.5 * t + 2.0, Color(1, 1, 1, t))


func _draw_bits(t: float) -> void:
	for b in _bits:
		var p: Vector2 = b["p"]
		var r: float = b["r"]
		draw_circle(p, r, Color(_color, t))
		draw_circle(p, r * 0.4, Color(1, 1, 1, t * 0.8))
