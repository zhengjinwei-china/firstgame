extends SceneTree

## 离屏截取战斗画面，保存到项目根目录 test_battle_capture.png

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	# 确保 autoload 数据就绪
	await process_frame
	RunState.current_level_id = 1
	var scene: Node = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(scene)
	for _i in 10:
		await process_frame
	var tex := root.get_viewport().get_texture()
	if tex == null:
		push_error("capture: no viewport texture")
		quit(1)
		return
	var img: Image = tex.get_image()
	var out_path := ProjectSettings.globalize_path("res://test_battle_capture.png")
	var err := img.save_png(out_path)
	if err != OK:
		push_error("capture: save failed %s" % err)
		quit(1)
		return
	print("CAPTURE_OK:", out_path, " size=", img.get_size())
	quit(0)
