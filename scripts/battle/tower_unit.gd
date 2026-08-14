extends Node2D

signal sold
signal upgraded

@export var tower_id: String = "pulse"

const DRAW_SIZE := 96.0 # 原 64，放大 50%
const _UpgradeFx := preload("res://scripts/visual/upgrade_fx.gd")

var level: int = 1
var branch_id: String = ""
var cell: Vector2i = Vector2i.ZERO
var _stats: Dictionary = {}
var _cooldown: float = 0.0
var _pulse: float = 0.0
var _selected: bool = false
var _aim_angle: float = PI * 0.5 # 默认朝下
var _has_aim: bool = true
var _muzzle: float = 0.0
var _battle: Node
var _cached_range_px: float = 0.0
var _cached_dmg_mult: float = 1.0
var _aura_dirty: bool = true
var _aura_age: float = 0.0
var _aim_age: float = 0.0
var _last_drawn_aim: float = -99.0
var _last_targets: Array = []
var _soul_stacks: int = 0


func setup(id: String, at_cell: Vector2i) -> void:
	tower_id = id
	cell = at_cell
	_aim_angle = PI * 0.5
	_has_aim = true
	add_to_group("towers")
	if is_inside_tree():
		_battle = get_tree().get_first_node_in_group("battle_scene")
	_aura_dirty = true
	_refresh_stats()
	queue_redraw()


func _refresh_stats() -> void:
	_stats = CombatStats.get_tower_combat(tower_id, level, branch_id)


func get_stats() -> Dictionary:
	return _stats


func set_selected(on: bool) -> void:
	_selected = on
	queue_redraw()


func get_upgrade_cost(target_level: int) -> int:
	return CombatStats.get_upgrade_cost(tower_id, target_level)


func can_upgrade_to(target_level: int) -> bool:
	if target_level == 2:
		return level == 1
	if target_level == 3:
		return level == 2 and not branch_id.is_empty()
	return false


func apply_branch(branch: String) -> bool:
	if level != 1:
		return false
	branch_id = branch
	level = 2
	_refresh_stats()
	_aura_dirty = true
	get_tree().call_group("towers", "invalidate_aura")
	upgraded.emit()
	_UpgradeFx.spawn(get_parent() if get_parent() else self, global_position, PixelIcons.get_branch_color(branch_id))
	queue_redraw()
	return true


func upgrade_to_three() -> bool:
	if level != 2 or branch_id.is_empty():
		return false
	level = 3
	_refresh_stats()
	_aura_dirty = true
	get_tree().call_group("towers", "invalidate_aura")
	upgraded.emit()
	_UpgradeFx.spawn(get_parent() if get_parent() else self, global_position, PixelIcons.get_branch_color(branch_id))
	queue_redraw()
	return true


func invalidate_aura() -> void:
	_aura_dirty = true


func _tech() -> Dictionary:
	if _battle != null and is_instance_valid(_battle) and "battle_state" in _battle:
		return _battle.battle_state.tech_modifiers
	return SaveManager.get_tech_modifiers()


func _current_wave() -> int:
	if _battle != null and is_instance_valid(_battle) and "battle_state" in _battle:
		return int(_battle.battle_state.current_wave)
	return 0


func _process(delta: float) -> void:
	_pulse += delta
	_aura_age += delta
	_aim_age += delta
	if _muzzle > 0.0:
		_muzzle = maxf(0.0, _muzzle - delta * 8.0)
	if _stats.is_empty():
		return
	if _battle == null and is_inside_tree():
		_battle = get_tree().get_first_node_in_group("battle_scene")
	if _aura_age >= 0.35:
		_aura_age = 0.0
		_aura_dirty = true
	CombatQuery.sync(get_tree())
	var atk_speed: float = float(_stats.get("attack_speed", 0.0))
	atk_speed *= 1.0 + float(_tech().get("attack_speed", 0.0))
	var fire_ready := atk_speed > 0.0 and _cooldown <= delta
	if fire_ready or _aim_age >= 0.05:
		_aim_age = 0.0
		_last_targets = _find_targets()
	if not _last_targets.is_empty() and is_instance_valid(_last_targets[0]):
		_aim_toward((_last_targets[0] as Node2D).global_position, delta)
	var need_redraw := _muzzle > 0.0 or _selected or level >= 2 or GameData.is_relic_tower(tower_id)
	if need_redraw or absf(angle_difference(_aim_angle, _last_drawn_aim)) > 0.04:
		_last_drawn_aim = _aim_angle
		queue_redraw()
	if atk_speed <= 0.0:
		return
	_cooldown -= delta
	if _cooldown > 0.0:
		return
	if _last_targets.is_empty():
		_last_targets = _find_targets()
	if _last_targets.is_empty():
		return
	for target in _last_targets:
		if is_instance_valid(target):
			_fire_at(target, _last_targets)
	_cooldown = 1.0 / atk_speed


func _aim_toward(world_pos: Vector2, delta: float) -> void:
	var desired := (world_pos - global_position).angle()
	if not _has_aim:
		_aim_angle = desired
		_has_aim = true
	else:
		_aim_angle = lerp_angle(_aim_angle, desired, clampf(delta * 10.0, 0.0, 1.0))


func _refresh_aura() -> void:
	if not _aura_dirty:
		return
	_aura_dirty = false
	if is_inside_tree():
		CombatQuery.sync(get_tree())
	var range_cells: float = float(_stats.get("range_cells", 3.0))
	var mult := 1.0
	var neighbor_r := MapLayout.CELL * 2.2
	var neighbor_r2 := neighbor_r * neighbor_r
	for t in CombatQuery.towers:
		if t == self or not is_instance_valid(t):
			continue
		if not t.has_method("get_stats"):
			continue
		if global_position.distance_squared_to(t.global_position) > neighbor_r2:
			continue
		var ts: Dictionary = t.get_stats()
		range_cells += float(ts.get("range_bonus_cells", 0.0))
		mult += float(ts.get("buff_nearby", 0.0))
	_cached_range_px = range_cells * MapLayout.CELL
	_cached_dmg_mult = mult + float(_tech().get("damage_multiplier", 0.0))


func _range_px() -> float:
	_refresh_aura()
	return _cached_range_px


func _find_targets() -> Array:
	var max_targets: int = int(_stats.get("max_targets", 1))
	if max_targets <= 0:
		return []
	var range_px := _range_px()
	var range_sq := range_px * range_px
	var hits_flying: bool = bool(_stats.get("hits_flying", true))
	var hits_ground: bool = bool(_stats.get("hits_ground", true))
	var prefer_flying: bool = bool(_stats.get("prefer_flying", false))
	var best: Array = []
	var best_key: Array = []
	for e in CombatQuery.enemies:
		if not is_instance_valid(e):
			continue
		if global_position.distance_squared_to(e.global_position) > range_sq:
			continue
		var flying: bool = e.has_method("is_flying_enemy") and e.is_flying_enemy()
		if flying and not hits_flying:
			continue
		if not flying and not hits_ground:
			continue
		if not e.has_method("get_progress_ratio"):
			continue
		var key: float = e.get_progress_ratio()
		if prefer_flying and flying:
			key += 2.0
		if best.size() < max_targets:
			best.append(e)
			best_key.append(key)
			continue
		var worst_i := 0
		var worst_k: float = best_key[0]
		for i in best.size():
			if best_key[i] < worst_k:
				worst_k = best_key[i]
				worst_i = i
		if key > worst_k:
			best[worst_i] = e
			best_key[worst_i] = key
	if best.size() > 1:
		var order: Array = []
		for i in best.size():
			order.append(i)
		order.sort_custom(func(a, b): return best_key[a] > best_key[b])
		var sorted: Array = []
		for i in order:
			sorted.append(best[i])
		return sorted
	return best


func _damage_multiplier() -> float:
	_refresh_aura()
	return _cached_dmg_mult


func _fire_at(target: Node2D, nearby: Array = []) -> void:
	if not target.has_method("take_damage"):
		return
	var tech := _tech()
	var raw: float = float(_stats.get("attack", 0.0)) * _damage_multiplier()
	var eid := ""
	if target.has_method("get_enemy_id"):
		eid = str(target.get_enemy_id())
	if eid == "boss":
		raw *= 1.0 + float(tech.get("boss_damage", 0.0))
	if target.has_method("is_flying_enemy") and target.is_flying_enemy():
		raw *= 1.0 + float(tech.get("flying_damage", 0.0))
	raw *= 1.0 + 0.06 * float(_soul_stacks)
	var crit_rate: float = float(_stats.get("crit_rate", 0.0))
	crit_rate += float(tech.get("crit_rate", 0.0))
	var wave := _current_wave()
	if wave > 0 and wave % 2 == 0:
		crit_rate += float(tech.get("crit_even_waves", 0.0))
	crit_rate = clampf(crit_rate, 0.0, 0.8)
	var crit_dmg: float = float(_stats.get("crit_damage", 1.5))
	crit_dmg += float(tech.get("crit_damage", 0.0))
	var armor_pierce: float = float(_stats.get("armor_pierce", 0.0))
	var target_def: float = 0.0
	if target.has_method("get_defense"):
		target_def = target.get_defense()
	var dmg := CombatStats.calc_damage(raw, crit_rate, crit_dmg, target_def, armor_pierce)
	var execute_ratio := float(_stats.get("execute_hp_ratio", 0.0))
	var executed := false
	if execute_ratio > 0.0 and eid != "boss" and target.has_method("get_hp_ratio"):
		if float(target.get_hp_ratio()) <= execute_ratio:
			dmg *= 6.0
			executed = true

	var base_slow := float(_stats.get("slow_on_hit", 0.0))
	var slow := base_slow
	if base_slow > 0.0:
		slow += float(tech.get("slow_bonus", 0.0))
	var shield_pierce: float = float(_stats.get("shield_pierce", 0.0))
	var aoe: float = float(_stats.get("aoe_range_cells", 0.0))
	var cone := float(_stats.get("cone_angle_deg", 0.0))
	if cone > 0.0 and aoe > 0.0:
		target.take_damage(dmg, slow, armor_pierce, shield_pierce)
		_note_kill(target)
		var range_sq := (aoe * MapLayout.CELL) * (aoe * MapLayout.CELL)
		var half := deg_to_rad(cone * 0.5)
		var aim := Vector2(cos(_aim_angle), sin(_aim_angle))
		for e in CombatQuery.enemies:
			if not is_instance_valid(e) or e == target:
				continue
			if global_position.distance_squared_to(e.global_position) > range_sq:
				continue
			if absf(aim.angle_to(e.global_position - global_position)) > half:
				continue
			if e.has_method("take_damage"):
				e.take_damage(dmg * 0.85, slow, armor_pierce, shield_pierce)
				_note_kill(e)
	elif aoe > 0.0:
		target.take_damage(dmg, slow, armor_pierce, shield_pierce)
		_note_kill(target)
		var aoe_sq := (aoe * MapLayout.CELL) * (aoe * MapLayout.CELL)
		for e in CombatQuery.enemies:
			if not is_instance_valid(e) or e == target:
				continue
			if e.global_position.distance_squared_to(target.global_position) <= aoe_sq:
				if e.has_method("take_damage"):
					e.take_damage(dmg * 0.85, slow, armor_pierce, shield_pierce)
					_note_kill(e)
	else:
		target.take_damage(dmg, slow, armor_pierce, shield_pierce)
		_note_kill(target)

	var splits: int = int(_stats.get("split_shots", 0))
	if splits > 0:
		var extras: Array = nearby if not nearby.is_empty() else _last_targets
		var count := 0
		for e in extras:
			if e == target or not is_instance_valid(e):
				continue
			if count >= splits - 1:
				break
			if e.has_method("take_damage"):
				e.take_damage(dmg * 0.6, base_slow, armor_pierce, shield_pierce)
				_note_kill(e)
				count += 1
				_spawn_fx(e.global_position, false)

	_spawn_fx(target.global_position, aoe > 0.0)
	if executed:
		CombatFx.spawn_execute(get_parent() if get_parent() else self, target.global_position)
	_muzzle = 1.0


func _spawn_fx(to_global: Vector2, aoe: bool) -> void:
	var parent := get_parent()
	if parent == null:
		parent = self
	CombatFx.spawn(parent, global_position, to_global, tower_id, aoe)


func _draw() -> void:
	# 阴影与底座固定；只有枪管转向目标
	draw_circle(Vector2(0, 16), 20.0, Color(0, 0, 0, 0.22))
	draw_arc(Vector2.ZERO, 30.0, 0, TAU, 40, Color("#00E5FF33"), 2.0)
	if level >= 3:
		_draw_level3_aura()
	elif level >= 2:
		_draw_branch_underlay()
	var tint := _branch_tint()
	GameArt.draw_tower_layered(
		self,
		tower_id,
		Vector2.ZERO,
		DRAW_SIZE,
		_aim_angle if _has_aim else PI * 0.5,
		GameArt.head_rotates(tower_id),
		tint,
		level,
		branch_id,
	)
	_draw_relic_fx()
	if level >= 2:
		_draw_branch_overlay()
		PixelIcons.draw_branch_badge(self, branch_id, Vector2(28, -30), 11.0 if level < 3 else 13.0)
	if _selected:
		var rng := _range_px()
		draw_arc(Vector2.ZERO, rng, 0, TAU, 64, Color("#00E5FF44"), 2.5)
	if _muzzle > 0.0:
		_draw_muzzle()


func _branch_tint() -> Color:
	if branch_id.is_empty() or level < 2:
		return Color.WHITE
	var c := PixelIcons.get_branch_color(branch_id)
	var mix := 0.22 if level == 2 else 0.38
	return Color.WHITE.lerp(c, mix)


func _draw_branch_underlay() -> void:
	var c := PixelIcons.get_branch_color(branch_id)
	var a := 0.12 + 0.04 * sin(_pulse * 3.0)
	draw_circle(Vector2.ZERO, 38.0, Color(c.r, c.g, c.b, a))


func _draw_level3_aura() -> void:
	var c := PixelIcons.get_branch_color(branch_id)
	var pulse := 0.55 + 0.45 * sin(_pulse * 4.0)
	draw_circle(Vector2.ZERO, 48.0 + pulse * 4.0, Color(c.r, c.g, c.b, 0.10 + 0.06 * pulse))
	draw_arc(Vector2.ZERO, 42.0 + pulse * 3.0, 0, TAU, 48, Color(c.r, c.g, c.b, 0.35 + 0.25 * pulse), 2.0)
	draw_arc(Vector2.ZERO, 52.0 + pulse * 2.0, _pulse, _pulse + TAU * 0.55, 28, Color(1, 1, 1, 0.18 + 0.12 * pulse), 1.5)
	# 环绕光点
	for i in 6:
		var a := _pulse * 2.2 + float(i) * TAU / 6.0
		var r := 46.0 + sin(_pulse * 5.0 + float(i)) * 3.0
		var p := Vector2(cos(a), sin(a)) * r
		draw_circle(p, 2.2 + pulse, Color(1, 1, 1, 0.55))
		draw_circle(p, 4.5, Color(c.r, c.g, c.b, 0.25))


func _draw_branch_overlay() -> void:
	match branch_id:
		"frost", "freeze":
			_draw_frost_fx()
		"rapid":
			_draw_rapid_fx()
		"siege", "pierce", "spike", "devour":
			_draw_pierce_fx()
		"blast", "cluster", "napalm", "flame", "lance":
			_draw_fire_fx()
		"field", "bind":
			_draw_field_fx()
		"overload", "chain":
			_draw_overload_fx()
		"damage", "wither":
			_draw_buff_fx(Color("#FC8181"))
		"range", "crown":
			_draw_buff_fx(Color("#68D391"))
		_:
			_draw_buff_fx(PixelIcons.get_branch_color(branch_id))


func _draw_muzzle() -> void:
	var dir := Vector2(cos(_aim_angle), sin(_aim_angle))
	var side := Vector2(-dir.y, dir.x)
	var origin := dir * 28.0
	var tip := dir * (42.0 + 10.0 * _muzzle)
	var col := Color("#00E5FF")
	match tower_id:
		"hammer", "mine":
			col = Color("#FF7A18")
		"prism":
			col = Color("#C4B5FD")
		"gravity":
			col = Color("#38BDF8")
		"relay":
			col = Color("#34D399")
		"ossuary":
			col = Color("#4ADE80")
		"arcanist":
			col = Color("#C084FC")
		"wyrm":
			col = Color("#FB923C")
		"lich":
			col = Color("#A78BFA")
	draw_colored_polygon(
		PackedVector2Array([
			origin + side * 4.0,
			origin - side * 4.0,
			tip,
		]),
		Color(col.r, col.g, col.b, _muzzle),
	)
	draw_circle(origin, 5.0 * _muzzle + 2.0, Color(1, 1, 1, _muzzle))


func _draw_frost_fx() -> void:
	var icy := Color(0.55, 0.85, 1.0, 0.55 if level < 3 else 0.8)
	# 冰晶尖刺
	for i in (4 if level < 3 else 6):
		var a := float(i) * TAU / float(4 if level < 3 else 6) + _pulse * 0.4
		var tip := Vector2(cos(a), sin(a)) * (34.0 if level < 3 else 40.0)
		var side := Vector2(-sin(a), cos(a)) * 5.0
		draw_colored_polygon(PackedVector2Array([tip, tip * 0.45 + side, tip * 0.45 - side]), icy)
	# 飘落冰屑
	for i in (3 if level < 3 else 6):
		var t := fmod(_pulse * 0.7 + float(i) * 0.37, 1.0)
		var x := sin(_pulse * 1.3 + float(i) * 2.1) * 18.0
		var y := lerpf(-36.0, 18.0, t)
		draw_circle(Vector2(x, y), 1.6 if level < 3 else 2.2, Color(0.8, 0.95, 1.0, 0.7 * (1.0 - t)))
	if level >= 3:
		draw_arc(Vector2.ZERO, 30.0, 0, TAU, 36, Color(0.6, 0.9, 1.0, 0.35 + 0.2 * sin(_pulse * 5.0)), 2.0)


func _draw_rapid_fx() -> void:
	var col := Color(1.0, 0.85, 0.35, 0.55 if level < 3 else 0.85)
	for i in (2 if level < 3 else 4):
		var a := _aim_angle + PI + (float(i) - 1.0) * 0.18
		var p0 := Vector2(cos(a), sin(a)) * 18.0
		var p1 := Vector2(cos(a), sin(a)) * (34.0 + sin(_pulse * 12.0 + float(i)) * 4.0)
		draw_line(p0, p1, col, 2.0 if level < 3 else 2.8)
	if level >= 3:
		draw_circle(Vector2.ZERO, 10.0 + sin(_pulse * 10.0) * 2.0, Color(1.0, 0.9, 0.4, 0.25))


func _draw_pierce_fx() -> void:
	var col := Color(0.7, 0.45, 1.0, 0.5 if level < 3 else 0.8)
	var dir := Vector2(cos(_aim_angle), sin(_aim_angle))
	draw_line(dir * 12.0, dir * (36.0 if level < 3 else 44.0), col, 2.5)
	if level >= 3:
		draw_circle(dir * 40.0, 4.0 + sin(_pulse * 8.0) * 1.5, Color(1, 1, 1, 0.7))
		draw_arc(Vector2.ZERO, 28.0, _aim_angle - 0.5, _aim_angle + 0.5, 12, col, 2.0)


func _draw_fire_fx() -> void:
	var hot := Color(1.0, 0.45, 0.15, 0.45 if level < 3 else 0.7)
	for i in (3 if level < 3 else 5):
		var a := _pulse * 3.0 + float(i) * TAU / 5.0
		var r := 22.0 + sin(_pulse * 6.0 + float(i)) * 6.0
		var p := Vector2(cos(a), sin(a) - 0.35) * r
		draw_circle(p, 4.0 if level < 3 else 5.5, hot)
		draw_circle(p + Vector2(0, -3), 2.0, Color(1.0, 0.85, 0.3, 0.55))
	if level >= 3:
		draw_circle(Vector2(0, -8), 20.0 + sin(_pulse * 5.0) * 3.0, Color(1.0, 0.35, 0.1, 0.18))


func _draw_field_fx() -> void:
	var col := Color(0.4, 0.75, 1.0, 0.35 if level < 3 else 0.55)
	var r := 26.0 + sin(_pulse * 3.5) * 3.0
	draw_arc(Vector2.ZERO, r, 0, TAU, 40, col, 2.0)
	if level >= 3:
		draw_arc(Vector2.ZERO, r + 8.0, -_pulse, -_pulse + TAU * 0.7, 24, Color(0.7, 0.9, 1.0, 0.4), 1.5)
		draw_circle(Vector2.ZERO, 8.0, Color(0.5, 0.85, 1.0, 0.2 + 0.1 * sin(_pulse * 4.0)))


func _draw_overload_fx() -> void:
	var col := Color(1.0, 0.55, 0.9, 0.5 if level < 3 else 0.8)
	for i in (3 if level < 3 else 5):
		var a := _pulse * 5.0 + float(i) * 1.7
		var p0 := Vector2(cos(a), sin(a)) * 12.0
		var p1 := Vector2(cos(a + 0.4), sin(a + 0.4)) * 30.0
		draw_line(p0, p1, col, 1.8)
	if level >= 3:
		draw_circle(Vector2.ZERO, 14.0 + sin(_pulse * 9.0) * 3.0, Color(1.0, 0.7, 1.0, 0.22))


func _draw_buff_fx(col: Color) -> void:
	var a := 0.3 if level < 3 else 0.55
	draw_arc(Vector2.ZERO, 32.0 + sin(_pulse * 3.0) * 2.0, 0, TAU, 36, Color(col.r, col.g, col.b, a), 2.0)
	if level >= 3:
		for i in 4:
			var ang := _pulse * 2.0 + float(i) * TAU / 4.0
			var p := Vector2(cos(ang), sin(ang)) * 36.0
			draw_circle(p, 2.5, Color(col.r, col.g, col.b, 0.7))


func _note_kill(enemy: Node) -> void:
	if not GameData.is_relic_tower(tower_id):
		return
	if not is_instance_valid(enemy):
		_soul_stacks = mini(_soul_stacks + 1, 8)
		return
	if enemy.has_method("get_hp") and float(enemy.get_hp()) <= 0.0:
		_soul_stacks = mini(_soul_stacks + 1, 8)


func _draw_relic_fx() -> void:
	if not GameData.is_relic_tower(tower_id):
		return
	var aura := GameArt.vfx_tex("lv3_aura")
	if level >= 3 and aura != null:
		var s := 90.0 + sin(_pulse * 4.0) * 6.0
		draw_set_transform(Vector2.ZERO, _pulse * 0.55, Vector2.ONE)
		GameArt.draw_texture_centered(self, aura, Vector2.ZERO, Vector2(s, s), Color(1, 1, 1, 0.5))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ring := GameArt.vfx_tex("rune_ring")
	if tower_id == "arcanist" and ring != null:
		var rs := 72.0 if level < 3 else 88.0
		draw_set_transform(Vector2.ZERO, -_pulse * 1.15, Vector2.ONE)
		GameArt.draw_texture_centered(self, ring, Vector2.ZERO, Vector2(rs, rs), Color(1, 1, 1, 0.72))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var orb := GameArt.vfx_tex("soul_orb")
	if tower_id == "ossuary" and orb != null and level < 3:
		var n := 2 + mini(_soul_stacks, 4)
		for i in n:
			var a := _pulse * 2.0 + float(i) * TAU / float(n)
			var p := Vector2(cos(a), sin(a)) * (26.0 + float(level) * 4.0)
			GameArt.draw_texture_centered(self, orb, p, Vector2(16, 16))
	if tower_id == "lich":
		_draw_lich_tethers()


func _draw_lich_tethers() -> void:
	var neighbor_r2 := (MapLayout.CELL * 2.2) * (MapLayout.CELL * 2.2)
	var col := Color(0.66, 0.55, 1.0, 0.45 + 0.2 * sin(_pulse * 3.0))
	for t in CombatQuery.towers:
		if t == self or not is_instance_valid(t):
			continue
		if global_position.distance_squared_to(t.global_position) > neighbor_r2:
			continue
		var to_local: Vector2 = to_local(t.global_position)
		draw_line(Vector2.ZERO, to_local, col, 2.0)
		var mid := to_local * 0.5
		var orb := GameArt.vfx_tex("soul_orb")
		if orb != null:
			GameArt.draw_texture_centered(self, orb, mid, Vector2(12, 12), Color(0.75, 0.55, 1.0, 0.8))
		else:
			draw_circle(mid, 3.0, Color(0.85, 0.7, 1.0, 0.8))
