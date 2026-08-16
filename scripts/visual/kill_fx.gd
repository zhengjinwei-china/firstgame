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
		"boss", "boss_warden", "boss_siren", "boss_colossus", "boss_swarmcore", "boss_singularity":
			_color = Color("#FC8181")
			_max_life = 0.85
		_:
			_color = Color("#FF9F43")
	_life = _max_life
	_bits.clear()
	_shards.clear()
	var is_boss := CombatStats.is_boss_enemy(enemy_id)
	var n := 10 if not is_boss else 18
	for i in n:
		var ang := randf() * TAU
		var spd := randf_range(70.0, 220.0)
		_bits.append({
			"p": Vector2.ZERO,
			"v": Vector2(cos(ang), sin(ang)) * spd,
			"r": randf_range(1.8, 4.8),
		})
	var sn := 5 if not is_boss else 9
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
	var ring := (1.0 - t) * 70.0 + 24.0
	var ring_tex := GameArt.vfx_tex("kill")
	if ring_tex != null:
		GameArt.draw_texture_centered(self, ring_tex, Vector2.ZERO, Vector2(ring, ring), Color(_color, t))
	for s in _shards:
		var p: Vector2 = s["p"]
		var rot: float = s["rot"]
		var w: float = s["w"]
		var h: float = s["h"]
		var shard := GameArt.vfx_tex("particle")
		if shard != null:
			draw_set_transform(p, rot, Vector2.ONE)
			GameArt.draw_texture_centered(self, shard, Vector2.ZERO, Vector2(w, h), Color(_color, t * 0.9))
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	for b in _bits:
		var p: Vector2 = b["p"]
		var r: float = b["r"]
		var particle := GameArt.vfx_tex("particle")
		if particle != null:
			GameArt.draw_texture_centered(self, particle, p, Vector2(r * 4.0, r * 4.0), Color(_color, t))
