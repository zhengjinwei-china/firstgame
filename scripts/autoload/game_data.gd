extends Node

var config: Dictionary = {}
var combat_balance: Dictionary = {}
var ui_strings: Dictionary = {}
var towers: Array = []
var enemies: Dictionary = {}
var levels: Array = []
var tech_tree: Dictionary = {}
var content_unlock: Dictionary = {}
var chapters: Array = []
var chapter_meta: Dictionary = {}

var _towers_by_id: Dictionary = {}
var _enemies_by_id: Dictionary = {}
var _levels_by_id: Dictionary = {}
var _chapters_by_id: Dictionary = {}
var _chapter_id_by_level: Dictionary = {}
var _level_entry_by_id: Dictionary = {}


func _ready() -> void:
	_load_all()


func reload_combat_balance() -> void:
	combat_balance = _load_json("res://data/combat_balance.json")


func reload_levels() -> void:
	_levels_by_id.clear()
	var level_data: Dictionary = _load_json("res://data/levels.json")
	levels = level_data.get("levels", [])
	for lv in levels:
		_levels_by_id[int(lv["id"])] = lv


func reload_chapters() -> void:
	_chapters_by_id.clear()
	_chapter_id_by_level.clear()
	_level_entry_by_id.clear()
	var data: Dictionary = _load_json("res://data/chapters.json")
	if data.is_empty():
		chapters = []
		chapter_meta = {}
		return
	chapter_meta = data
	chapters = data.get("chapters", [])
	for ch in chapters:
		if typeof(ch) != TYPE_DICTIONARY:
			continue
		var cid: int = int(ch.get("id", 0))
		_chapters_by_id[cid] = ch
		var lv_list: Array = ch.get("levels", [])
		for entry in lv_list:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var lid: int = int(entry.get("level_id", 0))
			_chapter_id_by_level[lid] = cid
			_level_entry_by_id[lid] = entry


func _load_all() -> void:
	config = _load_json("res://data/game_config.json")
	reload_combat_balance()
	ui_strings = _load_json("res://data/ui_strings.json")
	towers = _load_json("res://data/towers.json")
	for t in towers:
		_towers_by_id[t["id"]] = t
	var enemy_list: Array = _load_json("res://data/enemies.json")
	for e in enemy_list:
		enemies[e["id"]] = e
		_enemies_by_id[e["id"]] = e
	reload_levels()
	reload_chapters()
	tech_tree = _load_json("res://data/tech_tree.json")
	content_unlock = _load_json("res://data/content_unlock.json")


func _load_json(path: String):
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("GameData: cannot open %s" % path)
		return {}
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed == null:
		push_error("GameData: invalid JSON at %s" % path)
		return {}
	return parsed


func get_tower(id: String) -> Dictionary:
	var legacy: Dictionary = _towers_by_id.get(id, {})
	var combat := CombatStats.get_tower_def(id)
	if combat.is_empty():
		return legacy
	var merged := combat.duplicate(true)
	merged["build_cost"] = int(combat.get("build_cost", legacy.get("build_cost", 100)))
	if legacy.has("short_tip"):
		merged["short_tip"] = legacy["short_tip"]
	if legacy.has("description"):
		merged["description"] = legacy["description"]
	return merged


func get_enemy(id: String) -> Dictionary:
	var combat := CombatStats.get_enemy_def(id)
	var legacy: Dictionary = _enemies_by_id.get(id, {})
	if combat.is_empty():
		return legacy
	var merged := combat.duplicate(true)
	if legacy.has("short_tip"):
		merged["short_tip"] = legacy["short_tip"]
	if legacy.has("description"):
		merged["description"] = legacy["description"]
	if str(merged.get("name", "")).is_empty() and legacy.has("name"):
		merged["name"] = legacy["name"]
	return merged


func get_level(level_id: int, nightmare: bool = false) -> Dictionary:
	var layout: Dictionary = _levels_by_id.get(level_id, {})
	if layout.is_empty():
		return {}
	var merged := CombatStats.merge_level_with_balance(layout)
	if nightmare:
		merged = LevelMapDesign.apply_nightmare(merged)
	return merged


func get_ui(key: String, fallback: String = "") -> String:
	return ui_strings.get("ui_hints", {}).get(key, fallback)


func get_starter_towers() -> Array:
	return content_unlock.get("starter_towers", ["pulse", "hammer", "prism"]).duplicate()


func get_tower_unlocks() -> Array:
	return content_unlock.get("tower_unlocks", [])


func get_tower_unlock_level(tower_id: String) -> int:
	if tower_id in get_starter_towers():
		return 0
	for u in get_tower_unlocks():
		if str(u.get("tower_id", "")) == tower_id:
			return int(u.get("after_level", 99))
	return 99


func get_tower_unlock_hint(tower_id: String) -> String:
	if tower_id in get_starter_towers():
		return "初始可用"
	if is_relic_tower(tower_id):
		return "用 %d 个建筑碎片兑换" % get_relic_cost(tower_id)
	for u in get_tower_unlocks():
		if str(u.get("tower_id", "")) == tower_id:
			return str(u.get("hint", "通关后解锁"))
	return "尚未开放"


func get_relic_catalog() -> Array:
	return content_unlock.get("fragment_shop", [])


func is_relic_tower(tower_id: String) -> bool:
	for e in get_relic_catalog():
		if str(e.get("tower_id", "")) == tower_id:
			return true
	return false


func get_relic_cost(tower_id: String) -> int:
	for e in get_relic_catalog():
		if str(e.get("tower_id", "")) == tower_id:
			return int(e.get("cost", 0))
	return 0


func get_enemy_first_level(enemy_id: String) -> int:
	var m: Dictionary = content_unlock.get("enemy_first_level", {})
	return int(m.get(enemy_id, 1))


func get_enemy_unlock_hint(enemy_id: String) -> String:
	var lv := get_enemy_first_level(enemy_id)
	return "第%d关会遇到" % lv


func get_chapter(chapter_id: int) -> Dictionary:
	var ch: Variant = _chapters_by_id.get(chapter_id, {})
	if typeof(ch) != TYPE_DICTIONARY:
		return {}
	return ch


func get_chapter_for_level(level_id: int) -> Dictionary:
	return get_chapter(get_chapter_id_for_level(level_id))


func get_chapter_id_for_level(level_id: int) -> int:
	return int(_chapter_id_by_level.get(level_id, 0))


func get_level_entry(level_id: int) -> Dictionary:
	var entry: Variant = _level_entry_by_id.get(level_id, {})
	if typeof(entry) != TYPE_DICTIONARY:
		return {}
	return entry


func chapter_level_ids(chapter: Dictionary) -> Array[int]:
	var ids: Array[int] = []
	var lv_list: Array = chapter.get("levels", [])
	for entry in lv_list:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		ids.append(int(entry.get("level_id", 0)))
	return ids


func chapter_last_level_id(chapter: Dictionary) -> int:
	var ids: Array[int] = chapter_level_ids(chapter)
	if ids.is_empty():
		return 0
	return ids[ids.size() - 1]


func chapter_max_stars(chapter: Dictionary) -> int:
	return chapter_level_ids(chapter).size() * 3


func three_star_reward_text(nightmare: bool = false) -> String:
	var n: int = StarRules.fragment_reward(nightmare)
	var key: String = "nightmare_three_star_reward_text" if nightmare else "three_star_reward_text"
	var tmpl: String = str(chapter_meta.get(key, ""))
	if tmpl.is_empty():
		if nightmare:
			return "噩梦三星：建筑碎片 ×%d（每关首次）" % n
		return "三星通关：建筑碎片 ×%d（每关首次）" % n
	return tmpl.replace("{n}", str(n))
