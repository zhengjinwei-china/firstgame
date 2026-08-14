extends SceneTree

func _initialize() -> void:
	var gd: Node = load("res://scripts/autoload/game_data.gd").new()
	gd._load_all()
	print("towers=", gd.towers.size())
	print("levels=", gd.levels.size())
	var lv: Dictionary = gd.get_level(1)
	print("level1 keys=", lv.keys())
	print("paths=", lv.get("paths", {}).keys())
	print("waves=", lv.get("waves", []).size())
	var cells: Dictionary = MapLayout.collect_path_cells(lv.get("paths", {}))
	print("path_cells=", cells.size())
	quit()
