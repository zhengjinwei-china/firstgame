extends SceneTree

## 自动摆塔 + 跑关模拟（估算漏怪）

const ENERGY_PER_PULSE := 100
const PULSE_DPS := 8.0 * 4.0  # attack * attack_speed rough


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var gd: Node = load("res://scripts/autoload/game_data.gd").new()
	gd.name = "GameData"
	root.add_child(gd)
	gd._load_all()

	var rs: Node = load("res://scripts/autoload/run_state.gd").new()
	rs.name = "RunState"
	root.add_child(rs)

	var level_id := 7
	rs.current_level_id = level_id
	var level: Dictionary = gd.get_level(level_id)
	level = LevelMapDesign.finalize_level(level)

	var bs := BattleState.new()
	bs.reset_for_battle(level)
	var hp_scale: float = bs.enemy_hp_scale
	var enemy_level: int = bs.enemy_avg_level

	print("=== 模拟第 %d 关 ===" % level_id)
	print("起始能量: %d | 敌均级: %d | hp_scale: %.2f" % [bs.energy, enemy_level, hp_scale])

	var path_cells: Dictionary = MapLayout.collect_path_cells(level.get("paths", {}))
	var grid := GridPlacement.new()
	grid.setup_buildable(MapLayout.GRID_COLS, MapLayout.GRID_ROWS, path_cells)

	# 在可建格子上尽量摆机枪塔
	var placed := 0
	for y in range(MapLayout.GRID_ROWS):
		if placed >= 5:
			break
		for x in range(MapLayout.GRID_COLS):
			if placed >= 5:
				break
			var cell := Vector2i(x, y)
			if not grid.can_build(cell):
				continue
			if bs.energy < ENERGY_PER_PULSE:
				break
			grid.place(cell, null)
			bs.energy -= ENERGY_PER_PULSE
			placed += 1

	# 估算 DPS 与每波 HP 池
	var waves: Array = level.get("waves", [])
	var total_leak_estimate := 0.0
	var dps := PULSE_DPS * placed * 0.65  # 覆盖率折扣

	for wave in waves:
		var wave_hp := 0.0
		var wave_count := 0
		var duration := 0.0
		for sp in wave.get("spawns", []):
			var eid: String = sp["enemy"]
			var cnt: int = sp["count"]
			var interval: float = sp.get("interval", 0.8)
			var stats: Dictionary = CombatStats.get_enemy_combat(eid, hp_scale, enemy_level)
			wave_hp += float(stats.get("hp", 40)) * cnt
			if eid == "splitter":
				wave_hp += float(stats.get("hp", 90)) * 0.35 * 2 * cnt
			wave_count += cnt
			duration += interval * cnt
		var kill_ratio := clampf(dps * duration / maxf(wave_hp, 1.0), 0.0, 1.0)
		var leak_est := (1.0 - kill_ratio) * float(wave_count) * 0.8
		total_leak_estimate += leak_est
		var reward: int = wave.get("clear_reward_energy", 0)
		bs.energy += reward
		if bs.energy >= ENERGY_PER_PULSE and placed < 8:
			bs.energy -= ENERGY_PER_PULSE
			placed += 1
			dps = PULSE_DPS * placed * 0.65
		print(
			"W%d: %d怪 HP%.0f 约%.0fs | 塔%d DPS~%.0f 击杀率~%.0f%% 预估漏%.1f"
			% [
				wave.get("wave_index", 0),
				wave_count,
				wave_hp,
				duration,
				placed,
				dps,
				kill_ratio * 100,
				leak_est,
			]
		)

	print("预估总漏怪: %.1f (基地10HP)" % total_leak_estimate)
	print("结论: ", "极难/必败" if total_leak_estimate > 8 else ("偏难" if total_leak_estimate > 4 else "合理"))
	quit()
