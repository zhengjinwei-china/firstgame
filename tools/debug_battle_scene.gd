extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var gd: Node = load("res://scripts/autoload/game_data.gd").new()
	gd.name = "GameData"
	root.add_child(gd)
	gd._load_all()

	var sm: Node = load("res://scripts/autoload/save_manager.gd").new()
	sm.name = "SaveManager"
	root.add_child(sm)

	var rs: Node = load("res://scripts/autoload/run_state.gd").new()
	rs.name = "RunState"
	root.add_child(rs)
	rs.current_level_id = 1

	var battle: PackedScene = load("res://scenes/battle/battle.tscn")
	var scene: Node = battle.instantiate()
	root.add_child(scene)
	await create_timer(0.1).timeout

	var build_bar: HBoxContainer = scene.get_node("BuildBarScroll/BuildBar")
	print("build_bar children=", build_bar.get_child_count())
	var map: Node2D = scene.get_node("MapVisuals")
	var line_count := 0
	for c in map.get_children():
		if c.name.begins_with("PathLine"):
			line_count += 1
	print("map path_lines=", line_count)
	var wm: Node = scene.get_node("WaveManager")
	print("waves=", wm.get_waves().size())
	quit()
