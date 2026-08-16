extends Control

var battle_state: BattleState

var speed_btn: Button
var pause_btn: Button
var manage_btn: Button

var _hull_chip: PanelContainer
var _wave_chip: PanelContainer
var _energy_chip: PanelContainer
var _alloy_chip: PanelContainer
var _mission_label: Label
var _status_label: Label
var _stars_label: Label
var _refresh_key: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	for child in get_children():
		child.queue_free()

	var safe := MarginContainer.new()
	safe.name = "Safe"
	safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.add_theme_constant_override("margin_left", 10)
	safe.add_theme_constant_override("margin_right", 10)
	safe.add_theme_constant_override("margin_top", 4)
	safe.add_theme_constant_override("margin_bottom", 0)
	add_child(safe)

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 6)
	safe.add_child(vb)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	vb.add_child(row)

	_hull_chip = UiChrome.make_stat_chip("船体", "10/10", StyleBTheme.BASE_RED, "icon_hull")
	_wave_chip = UiChrome.make_stat_chip("波次", "准备", StyleBTheme.PATH_ORANGE, "icon_wave")
	_energy_chip = UiChrome.make_stat_chip("能量", "0", StyleBTheme.ACCENT, "icon_energy")
	_alloy_chip = UiChrome.make_stat_chip("合金", "0", StyleBTheme.GOLD, "icon_alloy")
	for c in [_hull_chip, _wave_chip, _energy_chip, _alloy_chip]:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(c)

	var btns := HBoxContainer.new()
	btns.mouse_filter = Control.MOUSE_FILTER_STOP
	btns.add_theme_constant_override("separation", 6)
	row.add_child(btns)

	speed_btn = Button.new()
	speed_btn.name = "SpeedButton"
	speed_btn.text = "1x"
	speed_btn.custom_minimum_size = Vector2(52, 44)
	speed_btn.focus_mode = Control.FOCUS_NONE
	StyleBTheme.style_ghost_button(speed_btn)
	speed_btn.pressed.connect(_on_speed_pressed)
	btns.add_child(speed_btn)

	pause_btn = Button.new()
	pause_btn.name = "PauseButton"
	pause_btn.text = "暂停"
	pause_btn.custom_minimum_size = Vector2(64, 44)
	pause_btn.focus_mode = Control.FOCUS_NONE
	StyleBTheme.style_ghost_button(pause_btn)
	pause_btn.pressed.connect(_on_pause_pressed)
	btns.add_child(pause_btn)

	manage_btn = Button.new()
	manage_btn.name = "ManageButton"
	manage_btn.text = "管理"
	manage_btn.custom_minimum_size = Vector2(64, 44)
	manage_btn.focus_mode = Control.FOCUS_NONE
	StyleBTheme.style_ghost_button(manage_btn)
	btns.add_child(manage_btn)

	var info := HBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_theme_constant_override("separation", 12)
	vb.add_child(info)

	_mission_label = Label.new()
	_mission_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_mission_label.add_theme_font_size_override("font_size", 14)
	StyleBTheme.style_label(_mission_label, StyleBTheme.TEXT)
	info.add_child(_mission_label)

	_stars_label = Label.new()
	_stars_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stars_label.add_theme_font_size_override("font_size", 16)
	_stars_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	StyleBTheme.style_label(_stars_label, StyleBTheme.GOLD)
	info.add_child(_stars_label)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	StyleBTheme.style_label(_status_label, StyleBTheme.ACCENT)
	info.add_child(_status_label)


func bind_state(state: BattleState) -> void:
	battle_state = state
	refresh()


func set_mission(text: String) -> void:
	if _mission_label:
		_mission_label.text = text


func set_status(text: String) -> void:
	if _status_label:
		_status_label.text = text


func refresh() -> void:
	if battle_state == null:
		return
	var key := "%d/%d|%d|%s|%d|%d|%.0f|%s" % [
		battle_state.hull_hp,
		battle_state.hull_hp_max,
		battle_state.current_wave,
		battle_state.wave_theme_name,
		battle_state.energy,
		SaveManager.alloy,
		battle_state.game_speed,
		"1" if battle_state.is_paused else "0",
	]
	if key == _refresh_key:
		return
	_refresh_key = key
	UiChrome.set_chip_value(_hull_chip, "%d/%d" % [battle_state.hull_hp, battle_state.hull_hp_max])
	if RunState.sandbox_mode:
		UiChrome.set_chip_value(_wave_chip, "测试")
	elif battle_state.current_wave <= 0:
		UiChrome.set_chip_value(_wave_chip, "准备")
	elif battle_state.wave_theme_name != "":
		UiChrome.set_chip_value(_wave_chip, "%d · %s" % [battle_state.current_wave, battle_state.wave_theme_name])
	else:
		UiChrome.set_chip_value(_wave_chip, "第 %d 波" % battle_state.current_wave)
	UiChrome.set_chip_value(_energy_chip, str(battle_state.energy))
	UiChrome.set_chip_value(_alloy_chip, str(SaveManager.alloy))
	if _stars_label:
		if RunState.sandbox_mode:
			_stars_label.visible = false
		else:
			_stars_label.visible = true
			var stars: int = StarRules.from_hull(battle_state.hull_hp, battle_state.hull_hp_max)
			_stars_label.text = "★".repeat(stars) + "☆".repeat(3 - stars)
			_stars_label.add_theme_color_override("font_color", StyleBTheme.GOLD if stars >= 3 else StyleBTheme.TEXT)
	if speed_btn:
		speed_btn.text = "%.0fx" % battle_state.game_speed
	if pause_btn:
		pause_btn.text = "继续" if battle_state.is_paused else "暂停"


func _on_speed_pressed() -> void:
	if battle_state == null:
		return
	battle_state.game_speed = 2.0 if battle_state.game_speed <= 1.0 else 1.0
	# Timers, movement, attack cooldowns and effects all use the same engine clock.
	# WaveManager deliberately does not divide timer durations a second time.
	Engine.time_scale = battle_state.game_speed
	speed_btn.text = "%.0fx" % battle_state.game_speed


func _on_pause_pressed() -> void:
	if battle_state == null:
		return
	battle_state.is_paused = not battle_state.is_paused
	get_tree().paused = battle_state.is_paused
	pause_btn.text = "继续" if battle_state.is_paused else "暂停"
	pause_btn.process_mode = Node.PROCESS_MODE_ALWAYS
