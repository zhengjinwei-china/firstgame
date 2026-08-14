extends Node

## 作为主场景运行：Godot --path . res://tools/autoplay_runner.tscn


func _ready() -> void:
	await get_tree().process_frame
	var fails: Array = []
	for level_id in range(1, 31):
		var ok := await _play_level(level_id)
		print("AUTO L%d: %s" % [level_id, "PASS" if ok else "FAIL"])
		if not ok:
			fails.append(level_id)
	if fails.is_empty():
		print("AUTO_ALL_PASS")
		get_tree().quit(0)
	else:
		print("AUTO_FAILS:", fails)
		get_tree().quit(1)


func _play_level(level_id: int) -> bool:
	RunState.current_level_id = level_id
	RunState.hull_hp = 10
	SaveManager.tech_unlocked = {"firepower": 0, "engineering": 0, "tactics": 0}
	# 连测时解锁全部塔
	SaveManager.unlocked_towers.clear()
	for t in GameData.towers:
		SaveManager.unlocked_towers.append(str(t["id"]))

	var scene: Node = load("res://scenes/battle/battle.tscn").instantiate()
	get_tree().root.add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var wm: WaveManager = scene.wave_manager
	if wm.all_waves_cleared.is_connected(scene._on_victory):
		wm.all_waves_cleared.disconnect(scene._on_victory)
	wm.all_waves_cleared.connect(func(): scene._won = true)
	# 关掉战斗场景自身 _process，避免失败时切场景打断连测
	scene.set_process(false)

	_auto_build(scene)
	scene._on_start_battle_pressed()

	var timeout := 240.0
	var t := 0.0
	while t < timeout:
		await get_tree().process_frame
		t += get_process_delta_time()
		if int(t * 8.0) % 12 == 0:
			_auto_build(scene)
			_auto_upgrade(scene)
		if scene._won:
			print("  L%d win hull=%d towers=%d energy=%d" % [
				level_id, scene.battle_state.hull_hp, scene.battle_state.placed_towers.size(), scene.battle_state.energy
			])
			scene.queue_free()
			await get_tree().process_frame
			return true
		if scene._defeated or scene.battle_state.hull_hp <= 0:
			print("  L%d lose hull=%d wave=%d towers=%d energy=%d" % [
				level_id, scene.battle_state.hull_hp, scene.battle_state.current_wave,
				scene.battle_state.placed_towers.size(), scene.battle_state.energy
			])
			scene.queue_free()
			await get_tree().process_frame
			return false

	print("  L%d timeout hull=%d wave=%d" % [level_id, scene.battle_state.hull_hp, scene.battle_state.current_wave])
	scene.queue_free()
	await get_tree().process_frame
	return false


func _auto_build(battle: Node) -> void:
	var grid: GridPlacement = battle.grid
	var bs: BattleState = battle.battle_state
	battle.selected_tower_id = "pulse"
	var cost: int = bs.get_build_cost("pulse")
	var candidates: Array = []
	for y in range(MapLayout.GRID_ROWS):
		for x in range(MapLayout.GRID_COLS):
			candidates.append(Vector2i(x, y))
	for cell in candidates:
		if bs.energy < cost:
			break
		if not grid.can_build(cell):
			continue
		# 留一点能量继续造塔
		if bs.energy - cost < 40 and bs.placed_towers.size() >= 3:
			break
		bs.energy -= cost
		var tower = load("res://scenes/battle/tower_unit.tscn").instantiate()
		battle.towers_root.add_child(tower)
		tower.position = grid.cell_to_world(cell, MapLayout.GRID_ORIGIN)
		tower.setup("pulse", cell)
		grid.place(cell, tower)
		bs.placed_towers.append(tower)


func _auto_upgrade(battle: Node) -> void:
	var bs: BattleState = battle.battle_state
	for tower in bs.placed_towers:
		if tower == null or not is_instance_valid(tower):
			continue
		if int(tower.level) == 1:
			var cost2: int = bs.get_upgrade_cost(str(tower.tower_id), 2)
			if bs.energy >= cost2:
				var opts: Array = CombatStats.get_branch_options(str(tower.tower_id))
				if opts.is_empty():
					continue
				if tower.apply_branch(str(opts[0]["id"])):
					bs.energy -= cost2
		elif int(tower.level) == 2:
			var cost3: int = bs.get_upgrade_cost(str(tower.tower_id), 3)
			if bs.energy >= cost3 and tower.upgrade_to_three():
				bs.energy -= cost3
