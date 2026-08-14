extends Control

@onready var title_label: Label = %TitleLabel
@onready var subtitle_label: Label = %SubtitleLabel
@onready var en_label: Label = %EnLabel
@onready var start_btn: Button = %StartButton
@onready var nav_grid: GridContainer = %NavGrid
@onready var safe: MarginContainer = %Safe
@onready var footer_label: Label = %FooterLabel

var _reset_dialog: ConfirmationDialog


func _ready() -> void:
	StyleBTheme.apply_to(self)
	UiChrome.add_grid_overlay(self)
	UiChrome.apply_safe_margins(safe, Vector4(8, 8, 8, 8))

	en_label.text = str(GameData.config.get("game_name", "ORBITAL LINE")).to_upper()
	StyleBTheme.style_label(en_label, StyleBTheme.ACCENT)
	en_label.add_theme_font_size_override("font_size", 13)
	en_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	title_label.text = GameData.config.get("game_name_cn", "轨道防线")
	StyleBTheme.style_glow_title(title_label, 42, Color.WHITE)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	subtitle_label.text = GameData.get_ui("main_menu_subtitle", "太空机甲塔防 · 守卫轨道核心")
	StyleBTheme.style_label(subtitle_label, StyleBTheme.TEXT_DIM)
	subtitle_label.add_theme_font_size_override("font_size", 15)
	subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	start_btn.text = "开始游戏"
	start_btn.custom_minimum_size = Vector2(0, 64)
	StyleBTheme.style_primary_button(start_btn)
	start_btn.add_theme_font_size_override("font_size", 22)
	if not start_btn.pressed.is_connected(_on_start_pressed):
		start_btn.pressed.connect(_on_start_pressed)
	start_btn.grab_focus()
	_pulse_start()

	_fill_nav()
	footer_label.text = "合金 %d  ·  碎片 %d  ·  已通 %d 关" % [
		SaveManager.alloy,
		SaveManager.building_fragments,
		SaveManager.levels_cleared.size(),
	]
	StyleBTheme.style_label(footer_label, StyleBTheme.TEXT_DIM)
	footer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer_label.add_theme_font_size_override("font_size", 13)

	_reset_dialog = ConfirmationDialog.new()
	_reset_dialog.title = "初始化进度"
	_reset_dialog.dialog_text = "将清空关卡、塔解锁、图鉴与永久升级进度。\n音量设置会保留。确定吗？"
	_reset_dialog.ok_button_text = "清空"
	_reset_dialog.cancel_button_text = "取消"
	_reset_dialog.confirmed.connect(_do_reset_progress)
	add_child(_reset_dialog)


func _pulse_start() -> void:
	var tw := create_tween().set_loops()
	tw.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(start_btn, "modulate", Color(1.08, 1.12, 1.15, 1), 0.9)
	tw.tween_property(start_btn, "modulate", Color.WHITE, 0.9)


func _fill_nav() -> void:
	for child in nav_grid.get_children():
		child.queue_free()
	nav_grid.columns = 2
	nav_grid.add_theme_constant_override("h_separation", 12)
	nav_grid.add_theme_constant_override("v_separation", 12)
	nav_grid.add_child(UiChrome.make_nav_card("测试", "刷怪与造塔 UI 沙盒", StyleBTheme.PATH_ORANGE, _on_sandbox_pressed))
	nav_grid.add_child(UiChrome.make_nav_card("图鉴", "塔、敌人与科技档案", StyleBTheme.ACCENT, _on_codex_pressed))
	nav_grid.add_child(UiChrome.make_nav_card("永久升级", "用合金强化全塔", StyleBTheme.GOLD, _on_tech_pressed))
	nav_grid.add_child(UiChrome.make_nav_card("星骸", "碎片兑换强力塔", Color("#C084FC"), _on_relic_pressed))
	nav_grid.add_child(UiChrome.make_nav_card("商店", "皮肤与去广告", StyleBTheme.SPAWN_GREEN, _on_shop_pressed))
	nav_grid.add_child(UiChrome.make_nav_card("初始化", "清空进度重新测", StyleBTheme.BASE_RED, _on_reset_pressed))


func _on_start_pressed() -> void:
	RunState.sandbox_mode = false
	RunState.nightmare_mode = false
	get_tree().change_scene_to_file("res://scenes/ui/chapter_select.tscn")


func _on_sandbox_pressed() -> void:
	RunState.sandbox_mode = true
	RunState.nightmare_mode = false
	RunState.current_level_id = 1
	RunState.hull_hp = int(GameData.config.get("hull_hp_start", 10))
	get_tree().change_scene_to_file("res://scenes/battle/battle.tscn")


func _on_codex_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/codex.tscn")


func _on_tech_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/tech_tree.tscn")


func _on_relic_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/relic_shop.tscn")


func _on_shop_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/ui/shop.tscn")


func _on_reset_pressed() -> void:
	_reset_dialog.popup_centered(Vector2(460, 0))


func _do_reset_progress() -> void:
	SaveManager.reset_all_progress()
	RunState.current_level_id = 1
	RunState.hull_hp = int(GameData.config.get("hull_hp_start", 10))
	RunState.nightmare_mode = false
	RunState.pending_message = "进度已清空，可重新开始测试"
	subtitle_label.text = "进度已初始化"
	subtitle_label.add_theme_color_override("font_color", StyleBTheme.GOLD)
	footer_label.text = "合金 %d  ·  碎片 %d  ·  已通 %d 关" % [
		SaveManager.alloy,
		0,
		0,
	]
