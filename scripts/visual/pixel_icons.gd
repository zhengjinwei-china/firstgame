class_name PixelIcons
extends RefCounted

## Texture-only compatibility helpers. Runtime visuals are authored PNG assets;
## this class keeps older call sites working without procedural geometry.

static var _cache: Dictionary = {}


static func _tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var texture := load(path) as Texture2D
	if texture != null:
		_cache[path] = texture
	return texture


static func _draw_center(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, mod: Color = Color.WHITE) -> void:
	if texture == null:
		return
	canvas.draw_texture_rect(texture, Rect2(center - size * 0.5, size), false, mod)


static func draw_tower(canvas: CanvasItem, tower_id: String, center: Vector2 = Vector2.ZERO) -> void:
	_draw_center(canvas, _tex("res://assets/towers/%s.png" % tower_id), center, Vector2(56, 56))


static func draw_enemy(canvas: CanvasItem, enemy_id: String, center: Vector2 = Vector2.ZERO, mod: Color = Color.WHITE) -> void:
	var size := 64.0 if enemy_id == "boss" else 48.0
	_draw_center(canvas, _tex("res://assets/enemies/%s.png" % enemy_id), center, Vector2(size, size), mod)


static func draw_spawn_portal(canvas: CanvasItem, center: Vector2, _path_id: String, alpha: float = 1.0, pulse: float = 1.0) -> void:
	_draw_center(canvas, _tex("res://assets/map/marker_spawn.png"), center, Vector2(70, 70) * pulse, Color(1, 1, 1, alpha))


static func draw_base_core(canvas: CanvasItem, center: Vector2, pulse: float = 1.0) -> void:
	_draw_center(canvas, _tex("res://assets/map/marker_base.png"), center, Vector2(82, 82) * pulse)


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
		"cloud": return Color("#A786FF")
		"impact": return Color("#FF9C52")
		"shard": return Color("#75F0E8")
		"haste": return Color("#FFD166")
		"refraction": return Color("#68D391")
		_: return Color("#00E5FF")


static func draw_branch_badge(canvas: CanvasItem, branch_id: String, center: Vector2, radius: float = 14.0) -> void:
	var texture := _tex("res://assets/ui/branch_badges/%s.png" % branch_id)
	if texture == null:
		texture = _tex("res://assets/vfx/branch.png")
	_draw_center(canvas, texture, center, Vector2(radius * 2.0, radius * 2.0))


static func draw_tower_with_branch(canvas: CanvasItem, tower_id: String, branch_id: String, center: Vector2) -> void:
	draw_tower(canvas, tower_id, center + Vector2(-12, 4))
	if branch_id != "":
		draw_branch_badge(canvas, branch_id, center + Vector2(20, -20), 13.0)
