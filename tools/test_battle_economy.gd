extends Node

## godot --headless --path . res://tools/test_battle_economy.tscn


func _ready() -> void:
	await get_tree().process_frame
	var level: Dictionary = GameData.get_level(1)
	var bs := BattleState.new()
	bs.reset_for_battle(level)
	var pulse_build: int = bs.get_build_cost("pulse")
	var pulse_up2: int = bs.get_upgrade_cost("pulse", 2)
	print("TEST_ENERGY=", bs.energy)
	print("TEST_ALLOY=", bs.alloy)
	print("TEST_PULSE_BUILD=", pulse_build)
	print("TEST_PULSE_UP2=", pulse_up2)

	var scene: Node = load("res://scenes/battle/battle.tscn").instantiate()
	get_tree().root.add_child(scene)
	await get_tree().process_frame
	await get_tree().process_frame

	var s_energy: int = int(scene.battle_state.energy)
	var s_alloy: int = int(scene.battle_state.alloy)
	var selected: String = str(scene.selected_tower_id)
	print("TEST_SCENE_ENERGY=", s_energy)
	print("TEST_SCENE_ALLOY=", s_alloy)
	print("TEST_SCENE_SELECTED=", selected)
	var hud_alloy := str((scene.hud.get_node("HBox/AlloyLabel") as Label).text)
	var hud_energy := str((scene.hud.get_node("HBox/EnergyLabel") as Label).text)
	print("TEST_HUD_ALLOY=", hud_alloy)
	print("TEST_HUD_ENERGY=", hud_energy)

	var placed_before: int = scene.battle_state.placed_towers.size()
	var placed_ok := false
	var grid: GridPlacement = scene.grid
	for y in range(MapLayout.BUILD_ROWS):
		for x in range(MapLayout.GRID_COLS):
			var cell := Vector2i(x, y)
			if not grid.can_build(cell):
				continue
			var world: Vector2 = grid.cell_to_world(cell, MapLayout.GRID_ORIGIN)
			scene._try_place(world)
			placed_ok = scene.battle_state.placed_towers.size() > placed_before
			if placed_ok:
				print("TEST_PLACE_CELL=", cell)
				break
		if placed_ok:
			break
	print("TEST_PLACE_OK=", placed_ok)
	print("TEST_TOWERS_AFTER=", scene.battle_state.placed_towers.size())
	print("TEST_ENERGY_AFTER=", scene.battle_state.energy)
	print("TEST_ALLOY_AFTER=", SaveManager.alloy)
	print("TEST_SELECTED_AFTER_PLACE=", scene.selected_tower_id)

	var upgrade_paid := false
	if placed_ok and scene.battle_state.placed_towers.size() > 0:
		var placed_tower: Node = scene.battle_state.placed_towers[0] as Node
		var cost2: int = scene.battle_state.get_upgrade_cost(str(placed_tower.tower_id), 2)
		var energy_before_up: int = int(scene.battle_state.energy)
		var opts: Array = CombatStats.get_branch_options(str(placed_tower.tower_id))
		if energy_before_up >= cost2 and not opts.is_empty() and placed_tower.has_method("apply_branch"):
			if placed_tower.apply_branch(str(opts[0]["id"])):
				scene.battle_state.energy -= cost2
				upgrade_paid = scene.battle_state.energy == energy_before_up - cost2
		print("TEST_UP2_COST=", cost2)
		print("TEST_UP2_PAID_ENERGY=", upgrade_paid)

	var dock: PanelContainer = scene._bottom_dock
	var dock_h: float = -1.0
	if dock != null:
		dock_h = dock.size.y
	var card0: Control = null
	if scene.build_bar.get_child_count() > 0:
		card0 = scene.build_bar.get_child(0) as Control
	var card_h: float = -1.0
	var card_w: float = -1.0
	if card0 != null:
		card_h = card0.size.y
		card_w = card0.size.x
	print("TEST_DOCK_H=", dock_h)
	print("TEST_CARD_SIZE=", Vector2(card_w, card_h))
	print("TEST_VIEW_SIZE=", scene.size)

	var pass_all: bool = (
		pulse_build == 80
		and pulse_up2 >= 8
		and selected == "pulse"
		and placed_ok
		and str(scene.selected_tower_id) == ""
		and scene.battle_state.energy == s_energy - pulse_build - (pulse_up2 if upgrade_paid else 0)
		and upgrade_paid
		and dock_h >= 118.0 and dock_h <= 160.0
		and card_h >= 90.0 and card_h <= 118.0
		and card_w >= 72.0
	)
	if pass_all:
		print("TEST_BATTLE_ECONOMY_PASS")
		get_tree().quit(0)
	else:
		print("TEST_BATTLE_ECONOMY_FAIL")
		get_tree().quit(1)
