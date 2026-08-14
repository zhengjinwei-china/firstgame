extends Node

## Persistent save: tech tree progress, unlocks, IAP flags, settings.

const SAVE_PATH := "user://orbital_line_save.json"

var alloy: int = 0
var tech_unlocked: Dictionary = {
	"firepower": 0,
	"engineering": 0,
	"tactics": 0,
}
var iap_owned: Array = []
var settings: Dictionary = {
	"music_volume": 0.8,
	"sfx_volume": 0.8,
	"game_speed_default": 1.0,
}
var stats: Dictionary = {
	"runs_started": 0,
	"runs_won": 0,
	"runs_lost": 0,
}
var max_level_unlocked: int = 1
var levels_cleared: Array = []
var unlocked_towers: Array = []
var encountered_enemies: Array = []
var building_fragments: int = 0
var level_stars: Dictionary = {}
var nightmare_stars: Dictionary = {}
var _tech_mods_cache: Dictionary = {}
var _tech_mods_valid := false


func _ready() -> void:
	load_save()
	_ensure_content_defaults()


func load_save() -> void:
	_tech_mods_valid = false
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed == null:
		return
	alloy = int(parsed.get("alloy", parsed.get("data_cores", 0)))
	tech_unlocked = parsed.get("tech_unlocked", tech_unlocked)
	iap_owned = parsed.get("iap_owned", [])
	settings = parsed.get("settings", settings)
	stats = parsed.get("stats", stats)
	max_level_unlocked = int(parsed.get("max_level_unlocked", 1))
	levels_cleared = parsed.get("levels_cleared", [])
	_normalize_levels_cleared()
	unlocked_towers = parsed.get("unlocked_towers", [])
	encountered_enemies = parsed.get("encountered_enemies", [])
	building_fragments = int(parsed.get("building_fragments", 0))
	var ls = parsed.get("level_stars", {})
	level_stars = ls if ls is Dictionary else {}
	var ns = parsed.get("nightmare_stars", {})
	nightmare_stars = ns if ns is Dictionary else {}


func save_game() -> void:
	var payload := {
		"alloy": alloy,
		"tech_unlocked": tech_unlocked,
		"iap_owned": iap_owned,
		"settings": settings,
		"stats": stats,
		"max_level_unlocked": max_level_unlocked,
		"levels_cleared": levels_cleared,
		"unlocked_towers": unlocked_towers,
		"encountered_enemies": encountered_enemies,
		"building_fragments": building_fragments,
		"level_stars": level_stars,
		"nightmare_stars": nightmare_stars,
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(payload, "\t"))


## 清空游玩进度（保留音量等设置），便于反复测试
func reset_all_progress() -> void:
	alloy = 0
	tech_unlocked = {
		"firepower": 0,
		"engineering": 0,
		"tactics": 0,
	}
	iap_owned = []
	stats = {
		"runs_started": 0,
		"runs_won": 0,
		"runs_lost": 0,
	}
	max_level_unlocked = 1
	levels_cleared = []
	unlocked_towers = []
	encountered_enemies = []
	building_fragments = 0
	level_stars = {}
	nightmare_stars = {}
	_ensure_content_defaults()
	_tech_mods_valid = false
	save_game()


func _level_cleared(level_id: int) -> bool:
	for v in levels_cleared:
		if int(v) == level_id:
			return true
	return false


func _normalize_levels_cleared() -> void:
	var normalized: Array = []
	for v in levels_cleared:
		var lid := int(v)
		if lid <= 0 or lid in normalized:
			continue
		normalized.append(lid)
	levels_cleared = normalized


func _backfill_levels_from_progress() -> void:
	var changed := false
	for lid in range(1, maxi(1, max_level_unlocked)):
		if not _level_cleared(lid):
			levels_cleared.append(lid)
			changed = true
	for ch in GameData.chapters:
		if typeof(ch) != TYPE_DICTIONARY:
			continue
		var ids: Array[int] = GameData.chapter_level_ids(ch)
		if ids.is_empty():
			continue
		var last_id: int = ids[ids.size() - 1]
		if not _level_cleared(last_id):
			continue
		for cid_lid in ids:
			if not _level_cleared(cid_lid):
				levels_cleared.append(cid_lid)
				changed = true
	if changed:
		_normalize_levels_cleared()
		save_game()


func _ensure_content_defaults() -> void:
	var changed := false
	_normalize_levels_cleared()
	_backfill_levels_from_progress()
	for tid in GameData.get_starter_towers():
		if tid not in unlocked_towers:
			unlocked_towers.append(tid)
			changed = true
	# 根据已通关进度补发塔解锁（兼容旧存档）
	for u in GameData.get_tower_unlocks():
		var tid := str(u.get("tower_id", ""))
		var need := int(u.get("after_level", 99))
		if tid.is_empty():
			continue
		if tid in unlocked_towers:
			continue
		if need in levels_cleared or _level_cleared(need) or max_level_unlocked > need:
			unlocked_towers.append(tid)
			changed = true
	if "scout" not in encountered_enemies:
		# 不强制写入，等进战斗再记；保持空即可
		pass
	for lid in levels_cleared:
		var key := str(int(lid))
		if int(level_stars.get(key, 0)) < 1:
			level_stars[key] = 1
			changed = true
	if changed:
		save_game()


func get_tech_modifiers() -> Dictionary:
	if _tech_mods_valid:
		return _tech_mods_cache
	var mods := {
		"damage_multiplier": 0.0,
		"attack_speed": 0.0,
		"crit_rate": 0.0,
		"crit_damage": 0.0,
		"slow_bonus": 0.0,
		"start_energy": 0,
		"wave_energy_bonus": 0,
		"sell_refund": 0.0,
		"victory_alloy": 0,
		"build_cost_reduction": 0.0,
		"enemy_speed_reduction": 0.0,
		"flying_damage": 0.0,
		"leak_forgiveness": 0,
		"boss_damage": 0.0,
		"crit_even_waves": 0.0,
		"upgrade_preview": 0,
	}
	for branch in GameData.tech_tree.get("branches", []):
		var branch_id: String = branch["id"]
		var tier: int = tech_unlocked.get(branch_id, 0)
		for node in branch["nodes"]:
			if node["tier"] <= tier:
				var key: String = node["effect_key"]
				if key in mods:
					if typeof(mods[key]) == TYPE_FLOAT:
						mods[key] += float(node["effect_value"])
					else:
						mods[key] += int(node["effect_value"])
	_tech_mods_cache = mods
	_tech_mods_valid = true
	return mods


func can_unlock_tech(branch_id: String) -> bool:
	var branch: Dictionary = {}
	for b in GameData.tech_tree.get("branches", []):
		if b["id"] == branch_id:
			branch = b
			break
	if branch.is_empty():
		return false
	var current: int = tech_unlocked.get(branch_id, 0)
	if current >= branch["nodes"].size():
		return false
	var next_node = branch["nodes"][current]
	return alloy >= int(next_node["cost"])


func unlock_tech(branch_id: String) -> bool:
	if not can_unlock_tech(branch_id):
		return false
	var branch: Dictionary = {}
	for b in GameData.tech_tree.get("branches", []):
		if b["id"] == branch_id:
			branch = b
			break
	var current: int = tech_unlocked.get(branch_id, 0)
	var next_node = branch["nodes"][current]
	alloy -= int(next_node["cost"])
	tech_unlocked[branch_id] = current + 1
	_tech_mods_valid = false
	save_game()
	return true


func is_chapter_unlocked(chapter_id: int) -> bool:
	if chapter_id <= 1:
		return true
	var prev: Dictionary = GameData.get_chapter(chapter_id - 1)
	if prev.is_empty():
		return false
	var last_id: int = GameData.chapter_last_level_id(prev)
	if last_id <= 0:
		return false
	return max_level_unlocked > last_id or _level_cleared(last_id)


func is_chapter_complete(chapter_id: int) -> bool:
	var ch: Dictionary = GameData.get_chapter(chapter_id)
	if ch.is_empty():
		return false
	for lid in GameData.chapter_level_ids(ch):
		if not _level_cleared(lid):
			return false
	return true


func get_chapter_cleared_count(chapter_id: int) -> int:
	var n: int = 0
	var ch: Dictionary = GameData.get_chapter(chapter_id)
	for lid in GameData.chapter_level_ids(ch):
		if _level_cleared(lid):
			n += 1
	return n


func get_chapter_star_sum(chapter_id: int, nightmare: bool = false) -> int:
	var n: int = 0
	var ch: Dictionary = GameData.get_chapter(chapter_id)
	for lid in GameData.chapter_level_ids(ch):
		n += get_level_stars(lid, nightmare)
	return n


func is_level_unlocked(level_id: int) -> bool:
	var ch: Dictionary = GameData.get_chapter_for_level(level_id)
	if not ch.is_empty() and not is_chapter_unlocked(int(ch.get("id", 1))):
		return false
	return level_id <= max_level_unlocked


func is_tower_unlocked(tower_id: String) -> bool:
	return tower_id in unlocked_towers


func exchange_relic_tower(tower_id: String) -> Dictionary:
	if not GameData.is_relic_tower(tower_id):
		return {"ok": false, "reason": "不是星骸塔"}
	if tower_id in unlocked_towers:
		return {"ok": false, "reason": "已拥有"}
	var cost: int = GameData.get_relic_cost(tower_id)
	if cost <= 0:
		return {"ok": false, "reason": "无法兑换"}
	if building_fragments < cost:
		return {"ok": false, "reason": "还差 %d 碎片" % (cost - building_fragments)}
	building_fragments -= cost
	unlocked_towers.append(tower_id)
	save_game()
	return {"ok": true, "cost": cost, "left": building_fragments}


func is_enemy_encountered(enemy_id: String) -> bool:
	return enemy_id in encountered_enemies


func mark_enemy_encountered(enemy_id: String) -> void:
	if enemy_id.is_empty() or enemy_id in encountered_enemies:
		return
	encountered_enemies.append(enemy_id)
	save_game()


## 通关后新解锁的塔 id 列表
func grant_tower_unlocks_for_level(level_id: int) -> Array:
	var newly: Array = []
	for u in GameData.get_tower_unlocks():
		var tid := str(u.get("tower_id", ""))
		var need := int(u.get("after_level", 99))
		if tid.is_empty() or need != level_id:
			continue
		if tid in unlocked_towers:
			continue
		unlocked_towers.append(tid)
		newly.append(tid)
	return newly


func complete_level(level_id: int, _first_time: bool = false) -> Array:
	if not _level_cleared(level_id):
		levels_cleared.append(level_id)
		_normalize_levels_cleared()
	var max_levels := maxi(1, GameData.levels.size())
	if level_id >= max_level_unlocked and level_id < max_levels:
		max_level_unlocked = level_id + 1
	elif level_id >= max_levels:
		max_level_unlocked = max_levels
	var new_towers := grant_tower_unlocks_for_level(level_id)
	save_game()
	return new_towers


func _star_key(level_id: int) -> String:
	return str(level_id)


func get_level_stars(level_id: int, nightmare: bool = false) -> int:
	var bag: Dictionary = nightmare_stars if nightmare else level_stars
	return int(bag.get(_star_key(level_id), 0))


func is_nightmare_unlocked(level_id: int) -> bool:
	if not is_level_unlocked(level_id):
		return false
	var cid: int = GameData.get_chapter_id_for_level(level_id)
	if cid <= 0:
		return false
	return is_chapter_complete(cid)


## 记录本局星级。首次三星才发碎片；合金按星级累计补差，再通 1 点。
func record_run_stars(level_id: int, stars: int, nightmare: bool) -> Dictionary:
	var key := _star_key(level_id)
	var bag: Dictionary = nightmare_stars if nightmare else level_stars
	var prev: int = int(bag.get(key, 0))
	var fragments_gained := 0
	var alloy_gained: int = StarRules.alloy_gained(prev, stars, nightmare)
	if stars >= 3 and prev < 3:
		fragments_gained = StarRules.fragment_reward(nightmare)
		building_fragments += fragments_gained
	if alloy_gained > 0:
		alloy += alloy_gained
	if stars > prev:
		bag[key] = stars
	save_game()
	return {
		"stars": stars,
		"best": get_level_stars(level_id, nightmare),
		"prev": prev,
		"fragments_gained": fragments_gained,
		"alloy_gained": alloy_gained,
		"new_record": stars > prev,
	}
