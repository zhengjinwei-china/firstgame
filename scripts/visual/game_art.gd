class_name GameArt
extends RefCounted

## Style B 扁平矢量素材加载与绘制（缺图时回退 PixelIcons）

static var _cache: Dictionary = {}
static var _missing: Dictionary = {}


static func clear_cache() -> void:
	_cache.clear()
	_missing.clear()


static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
		if t != null and t.get_width() < 2:
			t = null
	# .import 指错缓存时 load 会失败；直接读 PNG，避免只剩底座
	if t == null and FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK and not img.is_empty():
			t = ImageTexture.create_from_image(img)
	if t != null:
		_cache[path] = t
		return t
	_missing[path] = true
	return null


static func tower_tex(tower_id: String) -> Texture2D:
	return tex("res://assets/towers/%s.png" % tower_id)


## 商店/图鉴缩略图：整塔 PNG，未解锁用剪影
static func tower_preview_tex(tower_id: String, unlocked: bool = true) -> Texture2D:
	if not unlocked:
		var sil := tower_silhouette_tex(tower_id)
		if sil != null:
			return sil
	var full := tower_tex(tower_id)
	if full != null:
		return full
	return tower_head_tex(tower_id, 1)


static func tower_pad_tex() -> Texture2D:
	return tex("res://assets/towers/tower_pad.png")


static func tower_head_tex(tower_id: String, level: int = 1, _branch_id: String = "") -> Texture2D:
	if level >= 3:
		var t3 := tex("res://assets/towers/%s_head_l3.png" % tower_id)
		if t3 != null:
			return t3
	if level >= 2:
		var t2 := tex("res://assets/towers/%s_head_l2.png" % tower_id)
		if t2 != null:
			return t2
	var head := tex("res://assets/towers/%s_head.png" % tower_id)
	if head != null:
		return head
	return tower_tex(tower_id)


static func vfx_tex(name: String) -> Texture2D:
	return tex("res://assets/vfx/%s.png" % name)


static func enemy_tex(enemy_id: String) -> Texture2D:
	return tex("res://assets/enemies/%s.png" % enemy_id)


static func map_tex(name: String) -> Texture2D:
	return tex("res://assets/map/%s.png" % name)


static func ui_tex(name: String) -> Texture2D:
	return tex("res://assets/ui/%s.png" % name)


static func draw_texture_centered(canvas: CanvasItem, texture: Texture2D, center: Vector2, size: Vector2, mod: Color = Color.WHITE) -> void:
	if texture == null:
		return
	var rect := Rect2(center - size * 0.5, size)
	canvas.draw_texture_rect(texture, rect, false, mod)


static func draw_tower(canvas: CanvasItem, tower_id: String, center: Vector2 = Vector2.ZERO, size: float = 56.0, mod: Color = Color.WHITE) -> void:
	draw_tower_layered(canvas, tower_id, center, size, 0.0, false, mod)


static func tower_silhouette_tex(tower_id: String) -> Texture2D:
	return tex("res://assets/towers/%s_silhouette.png" % tower_id)


static func enemy_silhouette_tex(enemy_id: String) -> Texture2D:
	return tex("res://assets/enemies/%s_silhouette.png" % enemy_id)


## 未解锁：剪影贴图（缺图时回退为黑色色块）
static func draw_tower_silhouette(canvas: CanvasItem, tower_id: String, center: Vector2 = Vector2.ZERO, size: float = 56.0) -> void:
	var t := tower_silhouette_tex(tower_id)
	if t != null:
		draw_texture_centered(canvas, t, center, Vector2(size, size))
		return
	draw_tower(canvas, tower_id, center, size, Color(0.08, 0.1, 0.14, 1))
	canvas.draw_arc(center, size * 0.38, 0, TAU, 24, Color(0, 0.9, 1, 0.45), 1.5)


static func draw_enemy_silhouette(canvas: CanvasItem, enemy_id: String, center: Vector2 = Vector2.ZERO, size: float = 40.0) -> void:
	var t := enemy_silhouette_tex(enemy_id)
	if t != null:
		var s := size
		if enemy_id == "boss":
			s = size * 1.55
		draw_texture_centered(canvas, t, center, Vector2(s, s))
		return
	draw_enemy(canvas, enemy_id, center, Color(0.08, 0.1, 0.14, 1), size)
	canvas.draw_arc(center, size * 0.42, 0, TAU, 24, Color(0, 0.9, 1, 0.45), 1.5)


## 角色塔（星骸）头部含完整立绘，不能跟瞄准一起转；只有炮塔枪管转。
static func head_rotates(tower_id: String) -> bool:
	match tower_id:
		"ossuary", "arcanist", "wyrm", "lich":
			return false
		_:
			return true


## 底座固定 + 枪管可旋转（aim_radians：世界朝向角，炮口默认朝上）
static func draw_tower_layered(
	canvas: CanvasItem,
	tower_id: String,
	center: Vector2 = Vector2.ZERO,
	size: float = 56.0,
	aim_radians: float = 0.0,
	rotate_head: bool = false,
	mod: Color = Color.WHITE,
	level: int = 1,
	branch_id: String = "",
) -> void:
	var pad := tower_pad_tex()
	var head := tower_head_tex(tower_id, level, branch_id)
	if pad == null and head == null:
		var legacy := tower_tex(tower_id)
		if legacy != null:
			draw_texture_centered(canvas, legacy, center, Vector2(size, size), mod)
		else:
			PixelIcons.draw_tower(canvas, tower_id, center)
			if mod.r + mod.g + mod.b < 0.1:
				canvas.draw_circle(center, size * 0.35, Color(0, 0, 0, 0.85))
		return
	# 底座：始终不转
	if pad != null:
		draw_texture_centered(canvas, pad, center + Vector2(0, size * 0.06), Vector2(size * 0.95, size * 0.95), mod)
	elif tower_tex(tower_id) != null and head == null:
		draw_texture_centered(canvas, tower_tex(tower_id), center, Vector2(size, size), mod)
		return
	# 枪管：仅头部旋转。角色塔立绘不转，画大一点盖住底座。
	if head != null:
		var head_size := size * (1.05 if not rotate_head else 0.82)
		if rotate_head:
			var rot := aim_radians + PI * 0.5 # 贴图默认朝上
			canvas.draw_set_transform(center, rot, Vector2.ONE)
			draw_texture_centered(canvas, head, Vector2.ZERO, Vector2(head_size, head_size), mod)
			canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			draw_texture_centered(canvas, head, center - Vector2(0, size * 0.08), Vector2(head_size, head_size), mod)


static func draw_enemy(canvas: CanvasItem, enemy_id: String, center: Vector2 = Vector2.ZERO, mod: Color = Color.WHITE, size: float = 40.0) -> void:
	var t := enemy_tex(enemy_id)
	if t != null:
		var s := size
		if enemy_id == "boss":
			s = size * 1.55
		draw_texture_centered(canvas, t, center, Vector2(s, s), mod)
		return
	PixelIcons.draw_enemy(canvas, enemy_id, center, mod)


static func draw_spawn(canvas: CanvasItem, center: Vector2, path_id: String = "", alpha: float = 1.0, pulse: float = 1.0) -> void:
	var t := map_tex("marker_spawn")
	if t != null:
		var s := 70.0 * pulse
		draw_texture_centered(canvas, t, center, Vector2(s, s), Color(1, 1, 1, alpha))
		if path_id != "":
			canvas.draw_string(
				ThemeDB.fallback_font,
				center + Vector2(-36, 34),
				path_id,
				HORIZONTAL_ALIGNMENT_CENTER,
				72,
				14,
				Color(0.7, 1.0, 0.75, alpha * 0.85),
			)
		return
	PixelIcons.draw_spawn_portal(canvas, center, path_id, alpha, pulse)


static func draw_base(canvas: CanvasItem, center: Vector2, pulse: float = 1.0) -> void:
	var t := map_tex("marker_base")
	if t != null:
		var s := 82.0 * pulse
		draw_texture_centered(canvas, t, center, Vector2(s, s))
		return
	PixelIcons.draw_base_core(canvas, center, pulse)


static func draw_tower_with_branch(canvas: CanvasItem, tower_id: String, branch_id: String, center: Vector2 = Vector2.ZERO, size: float = 64.0) -> void:
	var tint := Color.WHITE
	if branch_id != "":
		var c := PixelIcons.get_branch_color(branch_id)
		tint = Color.WHITE.lerp(c, 0.28)
		canvas.draw_circle(center, size * 0.42, Color(c.r, c.g, c.b, 0.18))
	draw_tower_layered(canvas, tower_id, center, size, 0.0, false, tint, 2, branch_id)
	if branch_id != "":
		PixelIcons.draw_branch_badge(canvas, branch_id, center + Vector2(size * 0.28, -size * 0.28))


static func planet_tex(planet_id: String) -> Texture2D:
	return tex("res://assets/ui/planets/planet_%s.png" % planet_id)


static func planet_is_wide(planet_id: String) -> bool:
	match planet_id:
		"saturn", "saturn_ring", "asteroid_belt", "heliopause", "haumea", "proteus", "sun":
			return true
		_:
			return false


static func route_bg() -> Texture2D:
	return tex("res://assets/ui/bgs/bg_route.png")


static func chapter_bg(chapter_id: int) -> Texture2D:
	return tex("res://assets/ui/bgs/bg_ch%d.png" % chapter_id)


static func planet_color(planet_id: String) -> Color:
	match planet_id:
		"sun":
			return Color("#FFC14A")
		"mercury":
			return Color("#9A8F7A")
		"venus":
			return Color("#D4B36A")
		"earth":
			return Color("#3B82F6")
		"mars":
			return Color("#C45C3E")
		"asteroid_belt":
			return Color("#8B7355")
		"jupiter":
			return Color("#E8B07A")
		"io":
			return Color("#E6C15A")
		"europa":
			return Color("#C9E4F0")
		"ganymede":
			return Color("#8A7A68")
		"callisto":
			return Color("#5C574E")
		"saturn", "saturn_ring":
			return Color("#F0D9A0")
		"titan":
			return Color("#D18A3A")
		"enceladus":
			return Color("#E8F4FF")
		"iapetus":
			return Color("#A09080")
		"uranus":
			return Color("#7EC8C8")
		"miranda", "ariel", "umbriel", "titania":
			return Color("#9BB0B8")
		"neptune":
			return Color("#3B6FD6")
		"triton":
			return Color("#D8C4C8")
		"proteus", "nereid", "larissa":
			return Color("#6B7280")
		"pluto":
			return Color("#C9B8A6")
		"charon":
			return Color("#8B7D79")
		"eris":
			return Color("#E2E8F0")
		"haumea":
			return Color("#F1E6D0")
		"heliopause":
			return Color("#7DD3FC")
		_:
			return Color("#64748B")


static func make_planet_material() -> ShaderMaterial:
	return make_planet_orb_material("earth", false)


static func make_planet_orb_material(planet_id: String, locked: bool) -> ShaderMaterial:
	var sh: Shader = load("res://assets/ui/shaders/planet_orb.gdshader") as Shader
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("clip_sphere", 0.0 if planet_is_wide(planet_id) else 1.0)
	mat.set_shader_parameter("locked", 1.0 if locked else 0.0)
	var c: Color = planet_color(planet_id)
	mat.set_shader_parameter("rim_color", Color(clampf(c.r * 0.35 + 0.45, 0, 1), clampf(c.g * 0.4 + 0.55, 0, 1), clampf(c.b * 0.35 + 0.72, 0, 1), 1.0))
	return mat


static func apply_planet_orb(rect: TextureRect, planet_id: String, locked: bool) -> void:
	rect.texture = planet_tex(planet_id)
	rect.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if planet_is_wide(planet_id)
		else TextureRect.STRETCH_KEEP_ASPECT_COVERED
	)
	rect.modulate = Color.WHITE
	rect.material = make_planet_orb_material(planet_id, locked)


static func draw_planet(canvas: CanvasItem, planet_id: String, center: Vector2, radius: float, mod: Color = Color.WHITE) -> void:
	var t := planet_tex(planet_id)
	if t != null:
		draw_texture_centered(canvas, t, center, Vector2(radius * 2.0, radius * 2.0), mod)
		return
	var col := planet_color(planet_id)
	canvas.draw_circle(center, radius, Color(col.r, col.g, col.b, mod.a))
	canvas.draw_circle(center + Vector2(-radius * 0.28, -radius * 0.28), radius * 0.32, Color(1, 1, 1, 0.16 * mod.a))
	canvas.draw_arc(center, radius, 0.0, TAU, 40, Color(col.r, col.g, col.b, 0.45 * mod.a), 2.0, true)
