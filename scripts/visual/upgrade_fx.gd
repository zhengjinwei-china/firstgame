class_name UpgradeFx
extends Node2D

## 升塔爆发：切角光环上涌

var _life: float = 0.55
var _max_life: float = 0.55
var _color: Color = Color("#00E5FF")
var _bits: Array = []


static func spawn(parent: Node, at: Vector2, color: Color = Color("#00E5FF")) -> void:
	var fx: Node2D = (preload("res://scripts/visual/upgrade_fx.gd") as GDScript).new()
	parent.add_child(fx)
	fx.global_position = at
	fx.z_index = 28
	fx.set("_color", color)
	fx.call("_seed")


func _seed() -> void:
	_bits.clear()
	for i in 14:
		var ang := randf() * TAU
		_bits.append({
			"p": Vector2(cos(ang), sin(ang)) * 8.0,
			"v": Vector2(cos(ang), sin(ang) - 1.2) * randf_range(40.0, 110.0),
			"r": randf_range(1.8, 3.6),
		})
	queue_redraw()


func _process(delta: float) -> void:
	_life -= delta
	for b in _bits:
		b["p"] = b["p"] + b["v"] * delta
		b["v"] = b["v"] * (1.0 - 1.6 * delta) + Vector2(0, -30.0 * delta)
	queue_redraw()
	if _life <= 0.0:
		queue_free()


func _draw() -> void:
	var t := clampf(_life / _max_life, 0.0, 1.0)
	var r := 18.0 + (1.0 - t) * 42.0
	_draw_octagon(r, Color(_color, t * 0.85), 2.6)
	_draw_octagon(r * 0.62, Color(1, 1, 1, t * 0.5), 1.5)
	draw_circle(Vector2.ZERO, 16.0 * t, Color(_color, t * 0.35))
	for b in _bits:
		draw_circle(b["p"], b["r"], Color(_color, t))
		draw_circle(b["p"], float(b["r"]) * 0.4, Color(1, 1, 1, t * 0.8))


func _draw_octagon(radius: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0 + PI / 8.0
		pts.append(Vector2(cos(a), sin(a)) * radius)
	pts.append(pts[0])
	draw_polyline(pts, color, width, true)
