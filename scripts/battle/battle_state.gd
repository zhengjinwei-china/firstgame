class_name BattleState
extends RefCounted

var hull_hp: int = 10
var hull_hp_max: int = 10
var energy: int = 180
var alloy: int = 0
var current_wave: int = 0
var active_path_count: int = 1
var tech_modifiers: Dictionary = {}
var placed_towers: Array = []
var game_speed: float = 1.0
var is_paused: bool = false
var leak_forgiveness_used: bool = false
var level_id: int = 1
var enemy_hp_scale: float = 1.0
var enemy_avg_level: int = 1
var wave_theme_name: String = ""
var nightmare: bool = false


func reset_for_battle(level: Dictionary = {}) -> void:
	var cfg: Dictionary = GameData.config
	tech_modifiers = SaveManager.get_tech_modifiers()
	level_id = int(level.get("id", 1))
	nightmare = RunState.nightmare_mode and not RunState.sandbox_mode
	enemy_hp_scale = float(level.get("hp_scale", 1.0))
	enemy_avg_level = int(level.get("enemy_avg_level", 1))
	hull_hp_max = int(cfg.get("hull_hp_max", 10))
	var start_hull: int = int(cfg.get("hull_hp_start", 10))
	# Hull is a per-level resource. RunState only carries the value while a battle
	# is active so a victory shortcut cannot leak damage into the next level.
	hull_hp = start_hull
	var base_energy: int = int(level.get("energy_start", cfg.get("energy_start", 180)))
	energy = base_energy + int(tech_modifiers.get("start_energy", 0))
	alloy = SaveManager.alloy
	current_wave = 0
	active_path_count = 1
	placed_towers.clear()
	game_speed = 1.0
	is_paused = false
	leak_forgiveness_used = false
	wave_theme_name = ""


func get_sell_refund_rate() -> float:
	var base: float = GameData.config.get("sell_refund_rate", 0.6)
	return base + float(tech_modifiers.get("sell_refund", 0.0))


func get_build_cost(tower_id: String) -> int:
	var tower := GameData.get_tower(tower_id)
	if tower.is_empty():
		return 9999
	var cost: int = int(tower.get("build_cost", 9999))
	var reduction: float = float(tech_modifiers.get("build_cost_reduction", 0.0))
	cost = int(cost * (1.0 - reduction))
	return max(cost, 0)


func get_damage_multiplier() -> float:
	return 1.0 + float(tech_modifiers.get("damage_multiplier", 0.0))


func on_enemy_leaked(damage: int) -> void:
	if int(tech_modifiers.get("leak_forgiveness", 0)) > 0 and not leak_forgiveness_used:
		leak_forgiveness_used = true
		return
	hull_hp -= damage
	RunState.hull_hp = hull_hp


func on_enemy_killed(enemy_id: String = "", gold_override: int = -1) -> void:
	var gained := 0
	if gold_override >= 0:
		gained += gold_override
	elif not enemy_id.is_empty():
		var data := GameData.get_enemy(enemy_id)
		gained += int(data.get("gold_drop", data.get("energy_reward", GameData.config.get("default_kill_energy", 10))))
	else:
		gained += int(GameData.config.get("default_kill_energy", 10))
	energy += gained


func get_upgrade_cost(tower_id: String, target_level: int) -> int:
	return CombatStats.get_upgrade_cost(tower_id, target_level)


func get_tower_invested_cost(tower_id: String, level: int) -> int:
	var total: int = get_build_cost(tower_id)
	if level >= 2:
		total += get_upgrade_cost(tower_id, 2)
	if level >= 3:
		total += get_upgrade_cost(tower_id, 3)
	return total


func get_tower_sell_refund(tower) -> int:
	if tower == null:
		return 0
	var invested: int = get_tower_invested_cost(str(tower.tower_id), int(tower.level))
	return maxi(0, int(round(float(invested) * get_sell_refund_rate())))


func current_level_enemy_avg() -> int:
	return enemy_avg_level


func add_wave_rewards(wave: Dictionary) -> void:
	var energy_bonus: int = int(wave.get("clear_reward_energy", 0))
	energy_bonus += int(tech_modifiers.get("wave_energy_bonus", 0))
	# 局内造塔/升级都花能量；波次合金奖励并入能量
	energy_bonus += int(wave.get("clear_reward_alloy", 0))
	energy += energy_bonus
