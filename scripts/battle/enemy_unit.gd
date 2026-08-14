extends Node2D

signal died
signal leaked
signal request_split(split_id: String, count: int, progress: float)
signal request_summon(summon_id: String, count: int)

const _Locomotion := preload("res://scripts/visual/enemy_locomotion.gd")

@export var enemy_id: String = "scout"

var _stats: Dictionary = {}
var _hp: float = 0.0
var _max_hp: float = 0.0
var _shield_hp: float = 0.0
var _defense: float = 0.0
var _path: Path2D
var _progress: float = 0.0
var _speed: float = 1.0
var _slow_factor: float = 1.0
var _slow_timer: float = 0.0
var _anim: float = 0.0
var _gait: float = 0.0
var _facing: float = 0.0
var _prev_facing: float = 0.0
var _bank: float = 0.0
var _is_flying: bool = false
var _fly_points: PackedVector2Array = PackedVector2Array()
var _fly_index: int = 0
var _fly_target: Vector2 = Vector2.ZERO
var _fly_total: float = 1.0
var _fly_traveled: float = 0.0
var _phase_fired: Dictionary = {}
var _path_length: float = 1.0
var _hit_flash: float = 0.0
var _loco_kind: String = "hex_mid"
var _body: MeshInstance2D
var _shadow: Node2D
var _mesh: ArrayMesh
var _mesh_uvs: PackedVector2Array
var _mesh_idx: PackedInt32Array
var _mesh_verts: PackedVector2Array
var _mesh_arrays: Array = []
var _pose_height: float = 1.0
var _last_shadow_h: float = -1.0
var _mesh_skip: int = 0
var _sprite_size: float = 48.0

const TURN_SPEED := 16.0


func setup(id: String, path: Path2D, hp_scale: float = 1.0, enemy_level: int = 1, speed_scale: float = 1.0, shield_scale: float = 1.0) -> void:
	enemy_id = id
	_path = path
	_stats = CombatStats.get_enemy_combat(id, hp_scale, enemy_level, speed_scale)
	_max_hp = float(_stats.get("hp", 40))
	_hp = _max_hp
	_defense = float(_stats.get("defense", 0))
	var speed_mult := 1.0 - float(SaveManager.get_tech_modifiers().get("enemy_speed_reduction", 0.0))
	_speed = float(_stats.get("move_speed", 1.0)) * 32.0 * clampf(speed_mult, 0.7, 1.0)
	_shield_hp = float(_stats.get("shield_hp", 0)) * shield_scale
	_is_flying = bool(_stats.get("is_flying", false))
	_loco_kind = _Locomotion.kind(enemy_id, _is_flying)
	_sprite_size = _Locomotion.sprite_size(enemy_id)
	_gait = randf() * TAU
	_ensure_visuals()
	if enemy_id == "boss":
		scale = Vector2(1.85, 1.85)
	if _path != null and not _is_flying:
		_init_facing_from_path()
		if _path.curve != null:
			_path_length = maxf(_path.curve.get_baked_length(), 1.0)
	_prev_facing = _facing
	queue_redraw()


func is_flying_enemy() -> bool:
	return _is_flying


func set_fly_target(world_target: Vector2) -> void:
	set_fly_route(PackedVector2Array([global_position, world_target]))


func set_fly_route(points: PackedVector2Array) -> void:
	_fly_points = PackedVector2Array()
	for p in points:
		if _fly_points.is_empty() or _fly_points[_fly_points.size() - 1].distance_to(p) > 4.0:
			_fly_points.append(p)
	if _fly_points.size() < 2:
		_fly_points = PackedVector2Array([global_position, global_position + Vector2(0, -80)])
	_fly_index = 0
	_fly_traveled = 0.0
	_fly_total = 0.0
	for i in range(_fly_points.size() - 1):
		_fly_total += _fly_points[i].distance_to(_fly_points[i + 1])
	_fly_total = maxf(_fly_total, 80.0)
	var dir: Vector2 = _fly_points[1] - _fly_points[0]
	if dir.length_squared() > 0.01:
		_facing = dir.angle()
	_fly_target = _fly_points[1]


func _init_facing_from_path() -> void:
	if _path == null or _path.curve == null:
		return
	var curve := _path.curve
	var total := curve.get_baked_length()
	if total <= 0.0:
		return
	var p0 := curve.sample_baked(0.0)
	var p1 := curve.sample_baked(minf(6.0, total))
	var dir := p1 - p0
	if dir.length_squared() > 0.01:
		_facing = dir.angle()


func get_defense() -> float:
	return _defense


func get_hp() -> float:
	return _hp


func get_hp_ratio() -> float:
	return clampf(_hp / maxf(_max_hp, 1.0), 0.0, 1.0)


func get_progress() -> float:
	if _is_flying:
		return _fly_traveled
	return _progress


func get_progress_ratio() -> float:
	if _is_flying:
		return clampf(_fly_traveled / maxf(_fly_total, 1.0), 0.0, 1.0)
	return clampf(_progress / maxf(_path_length, 1.0), 0.0, 1.0)


func get_enemy_id() -> String:
	return enemy_id


func get_gold_drop() -> int:
	return int(_stats.get("gold_drop", 10))


func get_split_hp_ratio() -> float:
	return float(_stats.get("split_hp_ratio", 0.55))


func set_path_progress(progress: float) -> void:
	_progress = maxf(progress, 0.0)


func _physics_process(delta: float) -> void:
	if _slow_timer > 0.0:
		_slow_timer -= delta
	else:
		_slow_factor = 1.0
	_anim += delta
	_gait += delta * _Locomotion.phase_speed(_loco_kind, _speed) * _slow_factor
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta * 6.0)
	if _is_flying:
		_process_flying(delta)
		return
	if _path == null or _path.curve == null:
		return
	var curve := _path.curve
	var total := _path_length
	_progress += _speed * _slow_factor * delta
	if _progress >= total:
		_leak_now()
		return
	var pos := curve.sample_baked(_progress)
	var pos_back := curve.sample_baked(maxf(_progress - 4.0, 0.0))
	var pos_front := curve.sample_baked(minf(_progress + 4.0, total))
	var dir := pos_front - pos_back
	if dir.length_squared() > 0.01:
		var target := dir.angle()
		_facing = lerp_angle(_facing, target, clampf(delta * TURN_SPEED, 0.0, 1.0))
	_update_bank(delta)
	global_position = _path.global_transform * pos
	_sync_pose()
	_maybe_sync_mesh()
	if _shield_hp > 0.0 or ((_body == null or not _body.visible) and _hit_flash > 0.0):
		queue_redraw()


func _process_flying(delta: float) -> void:
	if _fly_points.size() < 2:
		_leak_now()
		return
	if _fly_index >= _fly_points.size() - 1:
		_leak_now()
		return
	_fly_target = _fly_points[_fly_index + 1]
	var to_target := _fly_target - global_position
	var dist := to_target.length()
	if dist <= 16.0:
		_fly_index += 1
		if _fly_index >= _fly_points.size() - 1:
			_leak_now()
			return
		_sync_pose()
		return
	var step := _speed * _slow_factor * delta
	step = minf(step, dist)
	var dir := to_target / dist
	global_position += dir * step
	_fly_traveled += step
	_facing = lerp_angle(_facing, dir.angle(), clampf(delta * TURN_SPEED, 0.0, 1.0))
	_update_bank(delta)
	_sync_pose()
	_maybe_sync_mesh()
	if _shield_hp > 0.0 or ((_body == null or not _body.visible) and _hit_flash > 0.0):
		queue_redraw()


func _update_bank(delta: float) -> void:
	var turn := angle_difference(_facing, _prev_facing) / maxf(delta, 0.0001)
	var target := clampf(turn * 0.032, -0.26, 0.26)
	if not _is_flying:
		target *= 0.28
	_bank = lerpf(_bank, target, clampf(delta * 10.0, 0.0, 1.0))
	_prev_facing = _facing


func _ensure_visuals() -> void:
	if _shadow == null:
		_shadow = Node2D.new()
		_shadow.name = "Shadow"
		_shadow.z_index = -2
		_shadow.draw.connect(_draw_shadow)
		add_child(_shadow)
	if _body == null:
		_mesh = ArrayMesh.new()
		_body = MeshInstance2D.new()
		_body.name = "Body"
		_body.z_index = -1
		_body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_body.mesh = _mesh
		add_child(_body)
		_mesh_arrays.resize(Mesh.ARRAY_MAX)
	var art := GameArt.enemy_tex(enemy_id)
	_body.texture = art
	_body.visible = art != null
	_mesh_uvs = _Locomotion.grid_uvs_regular()
	_mesh_idx = _Locomotion.grid_indices()
	_sync_pose()
	_sync_mesh()


func _maybe_sync_mesh() -> void:
	_mesh_skip += 1
	if _mesh_skip < 2:
		return
	_mesh_skip = 0
	_sync_mesh()


func _sync_mesh() -> void:
	if _body == null or _mesh == null or not _body.visible:
		return
	if _mesh_arrays.size() < Mesh.ARRAY_MAX:
		_mesh_arrays.resize(Mesh.ARRAY_MAX)
	_mesh_verts = _Locomotion.grid_verts_skinned_into(_mesh_verts, _sprite_size, _loco_kind, _gait)
	_mesh_arrays[Mesh.ARRAY_VERTEX] = _mesh_verts
	_mesh_arrays[Mesh.ARRAY_TEX_UV] = _mesh_uvs
	_mesh_arrays[Mesh.ARRAY_INDEX] = _mesh_idx
	_mesh.clear_surfaces()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _mesh_arrays)


func _sync_pose() -> void:
	if _body == null:
		return
	_pose_height = _Locomotion.body_height(_loco_kind, _gait)
	var roll := _bank
	if not _is_flying:
		roll += _Locomotion.walk_roll(_loco_kind, _gait)
	_body.position = _Locomotion.body_origin(_loco_kind, _gait, _pose_height, _is_flying)
	_body.rotation = _Locomotion.body_rotation(_facing, roll)
	_body.modulate = Color.WHITE.lerp(Color(1.0, 0.55, 0.25), _hit_flash)
	if _shadow and absf(_pose_height - _last_shadow_h) > 0.05:
		_last_shadow_h = _pose_height
		_shadow.queue_redraw()


func _draw_shadow() -> void:
	_Locomotion.draw_shadow(_shadow, _is_flying, _sprite_size, _pose_height)


func _leak_now() -> void:
	if is_in_group("enemies"):
		remove_from_group("enemies")
	leaked.emit()
	queue_free()


func take_damage(amount: float, slow_on_hit: float = 0.0, _armor_pierce: float = 0.0, shield_pierce: float = 0.0) -> void:
	# amount 已在塔侧结算完防御/暴击，这里不再二次扣防
	if slow_on_hit > 0.0:
		_slow_factor = clampf(1.0 - slow_on_hit, 0.2, 1.0)
		_slow_timer = 1.5
	var dmg := maxf(amount, 0.0)
	if _shield_hp > 0.0:
		var vs_shield := dmg * (1.0 + maxf(shield_pierce, 0.0))
		if vs_shield >= _shield_hp:
			var used_ratio := _shield_hp / maxf(vs_shield, 0.001)
			_shield_hp = 0.0
			dmg *= maxf(0.0, 1.0 - used_ratio)
		else:
			_shield_hp -= vs_shield
			_hit_flash = 0.7
			_sync_pose()
			queue_redraw()
			return
	_hp -= dmg
	_hit_flash = 1.0
	_sync_pose()
	queue_redraw()
	_check_boss_phases()
	if _hp <= 0.0:
		var split_n := int(_stats.get("split_count", 0))
		if split_n > 0 and enemy_id == "splitter":
			request_split.emit("scout", split_n, _progress)
		if is_in_group("enemies"):
			remove_from_group("enemies")
		died.emit()
		queue_free()


func _check_boss_phases() -> void:
	if enemy_id != "boss" or _max_hp <= 0.0:
		return
	var phases: Array = _stats.get("phases", [])
	if phases.is_empty():
		return
	var ratio := clampf(_hp / _max_hp, 0.0, 1.0)
	for i in phases.size():
		if bool(_phase_fired.get(i, false)):
			continue
		var ph: Dictionary = phases[i]
		var threshold := float(ph.get("hp_threshold", 1.0))
		if threshold <= 0.01:
			threshold = 0.15
		if ratio > threshold:
			continue
		_phase_fired[i] = true
		if ph.has("shield_hp"):
			_shield_hp += float(ph.get("shield_hp", 0.0))
		if ph.has("speed_modifier"):
			_speed *= 1.0 + float(ph.get("speed_modifier", 0.0))
		var summon_n := int(ph.get("summon_count", 0))
		if summon_n > 0:
			request_summon.emit(str(ph.get("summon_id", "scout")), summon_n)


func _draw() -> void:
	if _body == null or not _body.visible:
		var flash := Color.WHITE.lerp(Color(1.0, 0.55, 0.25), _hit_flash)
		var origin := _Locomotion.body_origin(_loco_kind, _gait, _pose_height, _is_flying)
		_Locomotion.draw_shadow(self, _is_flying, _sprite_size, _pose_height)
		draw_set_transform(origin, _Locomotion.body_rotation(_facing, _bank), Vector2.ONE)
		GameArt.draw_enemy(self, enemy_id, Vector2.ZERO, flash, _sprite_size)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_hp_bar()
	if _shield_hp > 0.0:
		var pulse := 0.65 + 0.35 * sin(_anim * 6.0)
		draw_arc(Vector2.ZERO, 24.0, 0, TAU, 36, Color(0.4, 0.85, 1.0, 0.35 * pulse), 3.0)
		draw_arc(Vector2.ZERO, 24.0, 0, TAU, 36, Color(0.55, 0.95, 1.0, 0.85), 1.5)


func _draw_hp_bar() -> void:
	if _max_hp <= 0.0:
		return
	var ratio := clampf(_hp / _max_hp, 0.0, 1.0)
	var bar_w := 46.0 if enemy_id == "boss" else 34.0
	var bar_h := 5.0
	var y := -32.0 if enemy_id != "boss" else -40.0
	var x0 := -bar_w * 0.5
	draw_rect(Rect2(x0 - 2, y - 2, bar_w + 4, bar_h + 4), Color(0.04, 0.07, 0.12, 0.9))
	draw_rect(Rect2(x0 - 2, y - 2, bar_w + 4, bar_h + 4), Color("#00E5FF88"), false, 1.0)
	draw_rect(Rect2(x0, y, bar_w, bar_h), Color("#0B1220"))
	var fill := Color("#22C55E")
	if ratio < 0.55:
		fill = Color("#EAB308")
	if ratio < 0.28:
		fill = Color("#EF4444")
	var fw := bar_w * ratio
	if fw > 0.5:
		draw_rect(Rect2(x0, y, fw, bar_h), fill)
		draw_rect(Rect2(x0, y, fw, 1.6), Color(1, 1, 1, 0.4))
	if _shield_hp > 0.0:
		var sh := clampf(_shield_hp / maxf(_max_hp * 0.6, 1.0), 0.0, 1.0)
		draw_rect(Rect2(x0, y - 3, bar_w * sh, 2.0), Color("#38BDF8"))
