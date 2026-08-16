class_name StarRules
extends RefCounted

## 三星与噩梦数值。船体满血 = 三星；噩梦加血为主、加速为辅。


static func star_cfg() -> Dictionary:
	return GameData.config.get("stars", {})


static func nightmare_cfg() -> Dictionary:
	return GameData.config.get("nightmare", {})


static func from_hull(hull: int, hull_max: int = 10) -> int:
	if hull <= 0:
		return 0
	var three: int = int(star_cfg().get("three_star_hull", hull_max))
	var two: int = int(star_cfg().get("two_star_hull", 7))
	if hull >= three:
		return 3
	if hull >= two:
		return 2
	return 1


## Boss 漏进终点直接失败，不按船体给 1 星。
static func leak_is_instant_defeat(enemy_id: String) -> bool:
	return CombatStats.is_boss_enemy(enemy_id)


static func fragment_reward(nightmare: bool) -> int:
	if nightmare:
		return int(star_cfg().get("nightmare_three_star_fragments", 2))
	return int(star_cfg().get("normal_three_star_fragments", 1))


static func nightmare_hp_mult(enemy_id: String) -> float:
	var n := nightmare_cfg()
	if CombatStats.is_boss_enemy(enemy_id):
		return float(n.get("boss_hp_mult", n.get("hp_mult", 1.28)))
	return float(n.get("hp_mult", 1.28))


static func nightmare_speed_mult(enemy_id: String) -> float:
	var n := nightmare_cfg()
	if CombatStats.is_boss_enemy(enemy_id):
		return float(n.get("boss_speed_mult", n.get("speed_mult", 1.10)))
	return float(n.get("speed_mult", 1.10))


static func _alloy_table(nightmare: bool) -> Array:
	var key := "nightmare_alloy" if nightmare else "normal_alloy"
	var fallback: Array = [0, 6, 10, 16] if nightmare else [0, 5, 8, 12]
	return star_cfg().get(key, fallback)


static func first_clear_alloy(stars: int, nightmare: bool = false) -> int:
	var table := _alloy_table(nightmare)
	if table.is_empty():
		return 0
	var i := clampi(stars, 0, table.size() - 1)
	return int(table[i])


## 首次按最高星累计补差；同星或更低再通只给 repeat_alloy。
static func alloy_gained(prev_stars: int, stars: int, nightmare: bool = false) -> int:
	if stars <= 0:
		return 0
	if stars <= prev_stars:
		return int(star_cfg().get("repeat_alloy", 1))
	return first_clear_alloy(stars, nightmare) - first_clear_alloy(prev_stars, nightmare)
