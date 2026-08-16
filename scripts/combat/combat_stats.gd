class_name CombatStats
extends RefCounted

## 统一数值表入口：改 data/combat_balance.xlsx（保存后自动同步 JSON）


static func _balance() -> Dictionary:
	return GameData.combat_balance


static func get_tower_def(tower_id: String) -> Dictionary:
	for t in _balance().get("towers", []):
		if t.get("id", "") == tower_id:
			return t
	return {}


static func get_enemy_def(enemy_id: String) -> Dictionary:
	for e in _balance().get("enemies", []):
		if e.get("id", "") == enemy_id:
			return e
	return {}


static func is_boss_enemy(enemy_id: String) -> bool:
	var def := get_enemy_def(enemy_id)
	return bool(def.get("is_boss", false)) or enemy_id == "boss"


static func get_level_balance(level_id: int) -> Dictionary:
	for lv in _balance().get("levels", []):
		if int(lv.get("id", 0)) == level_id:
			return lv
	return {}


static func get_tower_combat(tower_id: String, level: int, branch_id: String = "") -> Dictionary:
	var def := get_tower_def(tower_id)
	if def.is_empty():
		return {}
	var stats: Dictionary = {}
	var base_hp: float = float(def.get("hp", 80))
	var base_defense: float = float(def.get("defense", 0))
	var range_cells: float = float(def.get("range_cells", 3.0))

	if level <= 1:
		stats = def.get("level_1", {}).duplicate(true)
	elif level == 2:
		if branch_id.is_empty():
			return {}
		var branches: Dictionary = def.get("branches", {})
		if not branches.has(branch_id):
			return {}
		stats = branches[branch_id].get("level_2", {}).duplicate(true)
	elif level >= 3:
		if branch_id.is_empty():
			return {}
		var branches3: Dictionary = def.get("branches", {})
		if not branches3.has(branch_id):
			return {}
		stats = branches3[branch_id].get("level_3", {}).duplicate(true)

	stats["name"] = def.get("name", tower_id)
	stats["hp"] = base_hp
	stats["defense"] = base_defense
	stats["range_cells"] = range_cells + float(stats.get("range_bonus_cells", 0.0))
	stats["tower_id"] = tower_id
	stats["level"] = level
	stats["branch_id"] = branch_id
	var default_air := tower_id in ["pulse", "prism", "gravity", "arc", "tempest", "frostline", "chrono", "ossuary", "arcanist", "wyrm", "lich"]
	stats["hits_flying"] = bool(def.get("hits_flying", default_air))
	stats["prefer_flying"] = bool(def.get("prefer_flying", tower_id in ["pulse", "prism", "arcanist"]))
	return stats


static func get_branch_options(tower_id: String) -> Array:
	var def := get_tower_def(tower_id)
	var branches: Dictionary = def.get("branches", {})
	var out: Array = []
	for bid in branches:
		var b: Dictionary = branches[bid]
		out.append({
			"id": bid,
			"name": b.get("name", bid),
			"tip": b.get("tip", ""),
		})
	return out


static func get_upgrade_cost(tower_id: String, target_level: int) -> int:
	var def := get_tower_def(tower_id)
	if def.is_empty():
		return 9999
	var build_cost: int = int(def.get("build_cost", 100))
	var ratios: Dictionary = _balance().get("upgrade_cost_ratio", {})
	if target_level == 2:
		return maxi(8, int(build_cost * float(ratios.get("to_level_2", 0.22))))
	if target_level == 3:
		return maxi(12, int(build_cost * float(ratios.get("to_level_3", 0.38))))
	return 0


static func get_enemy_combat(enemy_id: String, hp_scale: float = 1.0, enemy_level: int = 1, speed_scale: float = 1.0) -> Dictionary:
	var def := get_enemy_def(enemy_id)
	if def.is_empty():
		return {}
	# 温和成长：每级约 +6%（避免与 hp_scale 叠加后中后期失控）
	var level_mult := 1.0 + float(enemy_level - 1) * 0.06
	var stats := def.duplicate(true)
	stats["hp"] = float(def.get("hp", 40)) * hp_scale * level_mult
	stats["attack"] = float(def.get("attack", 1)) * level_mult
	stats["defense"] = float(def.get("defense", 0)) * level_mult
	stats["move_speed"] = float(def.get("move_speed", 1.0)) * speed_scale
	stats["gold_drop"] = int(def.get("gold_drop", 10))
	stats["is_flying"] = bool(def.get("is_flying", false))
	stats["leak_damage"] = int(def.get("leak_damage", 1))
	stats["split_count"] = int(def.get("split_count", 0))
	stats["split_hp_ratio"] = float(def.get("split_hp_ratio", 0.55))
	stats["split_id"] = str(def.get("split_id", "scout"))
	stats["is_boss"] = bool(def.get("is_boss", false)) or enemy_id == "boss"
	stats["phases"] = def.get("phases", [])
	return stats


static func merge_level_with_balance(layout: Dictionary) -> Dictionary:
	var merged := layout.duplicate(true)
	var bal := get_level_balance(int(layout.get("id", 1)))
	for key in bal:
		if key == "name":
			continue
		merged[key] = bal[key]
	if bal.has("name"):
		merged["balance_name"] = bal["name"]
	for wave in merged.get("waves", []):
		if not wave.has("monster_count"):
			var total := 0
			for sp in wave.get("spawns", []):
				total += int(sp.get("count", 0))
			wave["monster_count"] = total
		if not wave.has("enemy_level"):
			wave["enemy_level"] = int(merged.get("enemy_avg_level", 1))
	return merged


static func calc_damage(
	raw_attack: float,
	crit_rate: float,
	crit_damage: float,
	target_defense: float,
	armor_pierce: float = 0.0,
) -> float:
	var dmg := raw_attack
	if randf() < crit_rate:
		dmg *= crit_damage
	var effective_def := maxf(0.0, target_defense * (1.0 - armor_pierce))
	dmg = maxf(1.0, dmg - effective_def * 0.5)
	return dmg
