class_name KillFx
extends Node2D

## 击杀：冲击环 + 金属碎片 + 橙色能量爆

var _life: float = 0.5
var _max_life: float = 0.5
var _color: Color = Color("#FF7A18")
var _bits: Array = []
var _shards: Array = []


static func spawn(parent: Node, at: Vector2, enemy_id: String = "scout") -> void:
	var fx := KillFx.new()
	parent.add_child(fx)
	fx.global_position = at
	fx.z_index = 26
	fx.setup(enemy_id)


func setup(enemy_id: String) -> void:
	match enemy_id:
		"armor", "bulwark":
			_color = Color("#A0AEC0")
		"splitter":
			_color = Color("#B794F4")
		"shield":
			_color = Color("#63B3ED")
		"hornet", "moth", "bomber":
			_color = Color("#F97316")
		"boss":
			_color = Color("#FC8181")
			_max_life = 0.85
		_:
			_color = Color("#FF9F43")
	_life = _max_life
	_bits.clear()
	_shards.clear()
	var n := 10 if enemy_id != "boss" else 18
	for i in n:
		var ang := randf() * TAU
		var spd := randf_range(70.0, 220.0)
		_bits.append({
			"p": Vector2.ZERO,
			"v": Vector2(cos(ang), sin(ang)) * spd,
			"r": randf_range(1.8, 4.8),
		})
	var sn := 5 if enemy_id != "boss" else 9
	for i in sn:
		var ang := randf() * TAU
		_shards.append({
			"p": Vector2.ZERO,
			"v": Vector2(cos(ang), sin(ang)) * randf_range(40.0, 140.0),
			"rot": randf() * TAU,
			"spin": randf_range(-10.0, 10.0),
			"w": randf_range(5.0, 11.0),
			"h": randf_range(2.0, 4.5),
		})
	queue_redraw()


func _process(delta: float) -> void:
	_life -= delta
	for b in _bits:
		b["p"] = b["p"] + b["v"] * delta
		b["v"] = b["v"] * (1.0 - 2.4 * delta) + Vector2(0, 50.0 * delta)
		b["r"] = maxf(0.4, float(b["r"]) - delta * 5.0)
	for s in _shards:
		s["p"] = s["p"] + s["v"] * delta
		s["v"] = s["v"] * (1.0 - 2.0 * delta) + Vector2(0, 70.0 * delta)
		s["rot"] = float(s["rot"]) + float(s["spin"]) * delta
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _draw() -> void:
	var t := clampf(_life / _max_life, 0.0, 1.0)
	var ring := (1.0 - t) * 34.0 + 8.0
	draw_circle(Vector2.ZERO, ring * 0.55, Color(_color, t * 0.28))
	draw_arc(Vector2.ZERO, ring, 0, TAU, 36, Color(_color, t * 0.9), 3.0)
	draw_arc(Vector2.ZERO, ring * 0.7, 0, TAU, 28, Color(1, 1, 1, t * 0.55), 1.6)
	for s in _shards:
		var p: Vector2 = s["p"]
		var rot: float = s["rot"]
		var w: float = s["w"]
		var h: float = s["h"]
		var cs := cos(rot)
		var sn := sin(rot)
		var hx := Vector2(cs, sn) * w * 0.5
		var hy := Vector2(-sn, cs) * h * 0.5
		draw_colored_polygon(
			PackedVector2Array([p + hx + hy, p + hx - hy, p - hx - hy, p - hx + hy]),
			Color(_color.darkened(0.25), t * 0.9),
		)
	for b in _bits:
		var p: Vector2 = b["p"]
		var r: float = b["r"]
		draw_circle(p, r, Color(_color, t))
		draw_circle(p, r * 0.4, Color(1, 1, 1, t * 0.75))
