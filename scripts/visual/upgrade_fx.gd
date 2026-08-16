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
	var s := 42.0 + (1.0 - t) * 78.0
	var texture := GameArt.vfx_tex("upgrade")
	if texture != null:
		GameArt.draw_texture_centered(self, texture, Vector2.ZERO, Vector2(s, s), Color(1, 1, 1, t))
	for b in _bits:
		var r: float = b["r"]
		var particle := GameArt.vfx_tex("particle")
		if particle != null:
			GameArt.draw_texture_centered(self, particle, b["p"], Vector2(r * 4.0, r * 4.0), Color(_color, t))
