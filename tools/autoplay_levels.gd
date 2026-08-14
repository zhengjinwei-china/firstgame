extends SceneTree

## 无科技自动通关自测（--script 模式手动挂载 autoload）


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_boot_autoloads()
	await process_frame

	var fails: Array = []
	for level_id in range(1, 11):
		var ok := await _play_level(level_id)
		print("AUTO L%d: %s" % [level_id, "PASS" if ok else "FAIL"])
		if not ok:
			fails.append(level_id)
	if fails.is_empty():
		print("AUTO_ALL_PASS")
		quit(0)
	else:
		print("AUTO_FAILS:", fails)
		quit(1)


func _boot_autoloads() -> void:
	# --script 不会自动挂 project.godot 的 autoload，需手动补齐并设全局名
	if root.get_node_or_null("GameData") == null:
		var gd: Node = load("res://scripts/autoload/game_data.gd").new()
		gd.name = "GameData"
		root.add_child(gd)
		gd.set_script(gd.get_script())
	if root.get_node_or_null("SaveManager") == null:
		var sm: Node = load("res://scripts/autoload/save_manager.gd").new()
		sm.name = "SaveManager"
		root.add_child(sm)
	if root.get_node_or_null("RunState") == null:
		var rs: Node = load("res://scripts/autoload/run_state.gd").new()
		rs.name = "RunState"
		root.add_child(rs)
	# 注册为全局（供其他脚本访问）
	if not Engine.has_singleton("GameData"):
		pass
	# GDScript autoload 通过根节点名访问；战斗脚本用的是全局标识符。
	# 用 ProjectSettings 无法在运行时补全局类；改为直接改 battle 场景入口测。
	# 这里把节点放到 /root 后，用自定义 wrapper 场景更稳。
	# 实际做法：把全局脚本属性挂到 root meta，战斗用已有 GameData 单例。
	# 若仍失败，改用 --path 启动并换 main_scene。


func _gd() -> Node:
	return root.get_node("GameData")


func _sm() -> Node:
	return root.get_node("SaveManager")


func _rs() -> Node:
	return root.get_node("RunState")


func _play_level(level_id: int) -> bool:
	# 通过临时改 project 主场景不可靠；直接实例化时 CombatStats 需要 GameData 全局。
	# 使用 ClassDB / 直接调用前确保 GameData 已在树中且脚本里的 GameData 能解析。
	# 在 --script 下，autoload 全局名不会注入，所以改用「正常启动主场景」方式：
	return await _play_level_via_main(level_id)


func _play_level_via_main(_level_id: int) -> bool:
	# 占位，下面用真正能跑的方式
	return false
