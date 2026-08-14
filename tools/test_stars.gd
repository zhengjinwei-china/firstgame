extends Node

## godot --headless --path . res://tools/test_stars.tscn


func _ready() -> void:
	await get_tree().process_frame
	_assert_eq("hull10", StarRules.from_hull(10, 10), 3)
	_assert_eq("hull9", StarRules.from_hull(9, 10), 2)
	_assert_eq("hull7", StarRules.from_hull(7, 10), 2)
	_assert_eq("hull6", StarRules.from_hull(6, 10), 1)
	_assert_eq("hull1", StarRules.from_hull(1, 10), 1)
	_assert_eq("hull0", StarRules.from_hull(0, 10), 0)
	if not StarRules.leak_is_instant_defeat("boss"):
		push_error("boss leak should be instant defeat, 0 stars")
		get_tree().quit(1)
		return
	if StarRules.leak_is_instant_defeat("scout"):
		push_error("scout leak should not be instant defeat")
		get_tree().quit(1)
		return
	_assert_eq("frag_n", StarRules.fragment_reward(false), 1)
	_assert_eq("frag_nm", StarRules.fragment_reward(true), 2)
	var hp: float = StarRules.nightmare_hp_mult("scout")
	var spd: float = StarRules.nightmare_speed_mult("scout")
	if hp < 1.2 or hp > 1.4 or spd < 1.05 or spd > 1.15:
		push_error("nightmare multipliers out of range hp=%s spd=%s" % [hp, spd])
		get_tree().quit(1)
		return
	var boss_spd: float = StarRules.nightmare_speed_mult("boss")
	if boss_spd >= spd:
		push_error("boss should be slower-scaled than trash")
		get_tree().quit(1)
		return
	var stats: Dictionary = CombatStats.get_enemy_combat("scout", 1.0, 1, 1.10)
	if float(stats.get("move_speed", 0.0)) <= 0.0:
		push_error("speed_scale not applied")
		get_tree().quit(1)
		return

	var before_frag: int = SaveManager.building_fragments
	var before_alloy: int = SaveManager.alloy
	var first: Dictionary = SaveManager.record_run_stars(99, 3, false)
	if int(first.get("fragments_gained", 0)) != 1:
		push_error("first 3-star should grant 1 fragment")
		get_tree().quit(1)
		return
	if int(first.get("alloy_gained", 0)) != 12:
		push_error("first 3-star should grant 12 alloy")
		get_tree().quit(1)
		return
	var second: Dictionary = SaveManager.record_run_stars(99, 3, false)
	if int(second.get("fragments_gained", 0)) != 0:
		push_error("repeat 3-star should not grant fragments")
		get_tree().quit(1)
		return
	if int(second.get("alloy_gained", 0)) != 1:
		push_error("repeat 3-star should grant 1 alloy")
		get_tree().quit(1)
		return
	if SaveManager.is_nightmare_unlocked(99):
		push_error("per-level 3-star should not unlock nightmare")
		get_tree().quit(1)
		return
	var prev_cleared: Array = SaveManager.levels_cleared.duplicate()
	SaveManager.levels_cleared = [1, 2, 3, 4, 5]
	if not SaveManager.is_nightmare_unlocked(1) or not SaveManager.is_nightmare_unlocked(5):
		push_error("chapter complete should unlock nightmare")
		get_tree().quit(1)
		return
	SaveManager.levels_cleared = [1, 2, 3, 4]
	if SaveManager.is_nightmare_unlocked(1):
		push_error("incomplete chapter should not unlock nightmare")
		get_tree().quit(1)
		return
	SaveManager.levels_cleared = prev_cleared
	var prev_max: int = SaveManager.max_level_unlocked
	SaveManager.max_level_unlocked = 6
	SaveManager.levels_cleared = [5]
	SaveManager._backfill_levels_from_progress()
	if not SaveManager.is_nightmare_unlocked(1):
		push_error("backfill from max_level should unlock chapter nightmare")
		get_tree().quit(1)
		return
	SaveManager.max_level_unlocked = prev_max
	SaveManager.levels_cleared = prev_cleared
	var nm: Dictionary = SaveManager.record_run_stars(99, 3, true)
	if int(nm.get("fragments_gained", 0)) != 2:
		push_error("nightmare 3-star should grant 2 fragments")
		get_tree().quit(1)
		return
	if int(nm.get("alloy_gained", 0)) != 16:
		push_error("nightmare 3-star should grant 16 alloy")
		get_tree().quit(1)
		return
	if SaveManager.building_fragments != before_frag + 3:
		push_error("fragment total mismatch")
		get_tree().quit(1)
		return
	SaveManager.level_stars.erase("99")
	SaveManager.nightmare_stars.erase("99")
	SaveManager.building_fragments = before_frag
	SaveManager.alloy = before_alloy
	SaveManager.save_game()

	_assert_eq("a1", StarRules.alloy_gained(0, 1, false), 5)
	_assert_eq("a2", StarRules.alloy_gained(0, 2, false), 8)
	_assert_eq("a3", StarRules.alloy_gained(0, 3, false), 12)
	_assert_eq("a1to3", StarRules.alloy_gained(1, 3, false), 7)
	_assert_eq("a2to3", StarRules.alloy_gained(2, 3, false), 4)
	_assert_eq("arep", StarRules.alloy_gained(3, 3, false), 1)
	_assert_eq("aworse", StarRules.alloy_gained(3, 1, false), 1)
	_assert_eq("nm3", StarRules.alloy_gained(0, 3, true), 16)
	_assert_eq("nmrep", StarRules.alloy_gained(3, 3, true), 1)

	print("TEST_STARS_OK")
	get_tree().quit(0)


func _assert_eq(label: String, got: int, want: int) -> void:
	if got != want:
		push_error("FAIL %s got=%d want=%d" % [label, got, want])
		get_tree().quit(1)
