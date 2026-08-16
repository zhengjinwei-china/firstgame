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
	_draw_segment("beam", _from, _to, 14.0, Color(_color, t * 0.75))
	_draw_muzzle(t)
	_draw_texture("hit", _to, Vector2(18.0 * t + 6.0, 18.0 * t + 6.0), Color(_color, t * 0.55))


func _draw_bolt(t: float) -> void:
	var head := _from.lerp(_to, 1.0 - t * 0.15)
	var tail := _from.lerp(_to, clampf(1.0 - t - 0.18, 0.0, 1.0))
	_draw_segment("bolt", tail, head, 16.0, Color(_color, t))
	_draw_texture("hit", head, Vector2(12.0 + 8.0 * t, 12.0 + 8.0 * t), Color(_color, t))
	_draw_muzzle(t)


func _draw_blast(t: float) -> void:
	var s := (1.0 - t) * 96.0 + 28.0
	_draw_texture("blast", _to, Vector2(s, s), Color(_color, t * 0.85))
	_draw_muzzle(t * 0.6)
	_draw_segment("beam", _from, _to, 5.0, Color(_color, t * 0.2))


func _draw_hit(t: float) -> void:
	var s := 18.0 * (1.0 - t) + 10.0
	_draw_texture("hit", _to, Vector2(s, s), Color(_color, t))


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
	_draw_segment("beam", _from, _to, 7.0, Color(_color, t * 0.9))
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


func _draw_muzzle(t: float) -> void:
	var dir := (_to - _from)
	if dir.length_squared() < 4.0:
		_draw_texture("muzzle", _from, Vector2(22.0, 22.0), Color(_color, t))
		return
	dir = dir.normalized()
	_draw_texture_rotated("muzzle", _from + dir * 16.0, Vector2(28.0 + 10.0 * t, 28.0 + 10.0 * t), dir.angle(), Color(_color, t * 0.85))


func _draw_bits(t: float) -> void:
	for b in _bits:
		var p: Vector2 = b["p"]
		var r: float = b["r"]
		_draw_texture("particle", p, Vector2(r * 4.0, r * 4.0), Color(_color, t))


func _draw_texture(name: String, center: Vector2, size: Vector2, mod: Color = Color.WHITE) -> void:
	var texture := GameArt.vfx_tex(name)
	if texture != null:
		GameArt.draw_texture_centered(self, texture, center, size, mod)


func _draw_texture_rotated(name: String, center: Vector2, size: Vector2, angle: float, mod: Color = Color.WHITE) -> void:
	draw_set_transform(center, angle, Vector2.ONE)
	_draw_texture(name, Vector2.ZERO, size, mod)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_segment(name: String, from: Vector2, to: Vector2, thickness: float, mod: Color) -> void:
	var distance := from.distance_to(to)
	if distance < 1.0:
		return
	_draw_texture_rotated(name, (from + to) * 0.5, Vector2(distance, thickness), (to - from).angle(), mod)
