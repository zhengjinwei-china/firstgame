extends Control

const ENEMY_SCENE := preload("res://scenes/battle/enemy_unit.tscn")
const TOWER_SCENE := preload("res://scenes/battle/tower_unit.tscn")
const TOWER_BUILD_CARD := preload("res://scripts/ui/tower_build_card.gd")
const TOWER_INSPECT_PANEL := preload("res://scripts/ui/tower_inspect_panel.gd")
const VICTORY_POPUP := preload("res://scripts/ui/victory_popup.gd")
const SANDBOX_SPAWN_PANEL := preload("res://scripts/ui/sandbox_spawn_panel.gd")
const _UiFontUtil := preload("res://scripts/ui/ui_font_util.gd")

const TOP_BTN_SIZE := Vector2(56, 36)
const DOCK_SIDE_MARGIN := 8.0
const BUILD_BAR_H := 118.0
const BUILD_CARD_GAP := 8.0
const DOCK_CHROME_V := 16.0
const START_BTN_SIZE := Vector2(280, 68)
const HUD_BODY_H := 100.0
const GRID_EDGE_GAP := 12.0

var paths: Node2D
var towers_root: Node2D
var enemies_root: Node2D
var wave_manager: WaveManager
var hud: Control
var build_bar: HBoxContainer
var status_label: Label
var level_title_label: Label
var legend_label: Label
var map_visuals: Node2D
var start_button: Button
var tower_inspect: Control
var _bottom_dock: PanelContainer
var _dock_margin: MarginContainer
var _manage_btn: Button
var _manage_menu: PanelContainer
var _start_pulse_tween: Tween

var current_level: Dictionary = {}
var battle_state := BattleState.new()
var grid := GridPlacement.new()
var selected_tower_id: String = ""
var _selected_card: PanelContainer = null
var _defeated: bool = false
var _won: bool = false
var _prep_phase: bool = true
var _battle_started: bool = false
var _path_cells: Dictionary = {}
var _upgrade_panel_ignore_until_frame: int = -1
var _upgrade_panel_open_msec: int = 0
var _last_touch_input_msec: int = 0
var _sandbox: bool = false
var _spawn_panel: Control
var _sandbox_spawn_btn: Button
## 战场 Node2D 相对 MapLayout.GRID_ORIGIN 的画布偏移（只动 Y）。点击/寻路仍用设计坐标。
var _map_shift: Vector2 = Vector2.ZERO


func _ready() -> void:
	add_to_group("battle_scene")
	paths = $Paths
	towers_root = $Towers
	enemies_root = $Enemies
	wave_manager = $WaveManager
	hud = $HUD
	build_bar = $BottomDock/MarginContainer/CardScroll/BuildBar
	status_label = $StatusLabel
	level_title_label = $LevelTitleLabel
	legend_label = $LegendLabel
	map_visuals = $MapVisuals
	_bottom_dock = $BottomDock
	_dock_margin = $BottomDock/MarginContainer
	start_button = $StartButton

	_apply_style_b_ui()
	_ensure_fullscreen_bg()
	GameArt.clear_cache()

	tower_inspect = TOWER_INSPECT_PANEL.new()
	tower_inspect.branch_chosen.connect(_on_tower_branch_chosen)
	tower_inspect.upgrade_to_three.connect(_on_tower_upgrade_three)
	add_child(tower_inspect)
	tower_inspect.z_index = 200
	tower_inspect.hide_panel()

	current_level = GameData.get_level(RunState.current_level_id, RunState.nightmare_mode and not RunState.sandbox_mode)
	if current_level.is_empty():
		current_level = GameData.get_level(1, RunState.nightmare_mode and not RunState.sandbox_mode)
	current_level = LevelMapDesign.finalize_level(current_level)
	_path_cells = MapLayout.collect_path_cells(current_level.get("paths", {}))

	battle_state.reset_for_battle(current_level)
	grid.setup_buildable(MapLayout.GRID_COLS, MapLayout.BUILD_ROWS, _path_cells)
	_build_paths_from_level(current_level)
	_refresh_map(true)

	hud.bind_state(battle_state)
	hud.refresh()
	var mission := str(current_level.get("name", "战斗"))
	if battle_state.nightmare:
		mission = "噩梦 · %s" % mission
	hud.call("set_mission", mission)
	if battle_state.nightmare and bool(current_level.get("is_boss_level", false)):
		_set_status("噩梦Boss关：Boss漏进终点即失败，不计星。满船体才三星。")
	elif battle_state.nightmare:
		_set_status("噩梦：路径更绕、怪物更多。满船体才三星。")
	elif bool(current_level.get("is_boss_level", false)):
		_set_status("Boss关：Boss漏进终点即失败，不计星。摆好塔后点【开始战斗】")
	else:
		_set_status("绿门进、红基地出。摆好塔后点【开始战斗】")
	_setup_build_bar()
	_setup_start_button()
	_setup_ui_layers()
	_layout_bottom_ui()
	call_deferred("_layout_bottom_ui")
	_setup_top_right_buttons()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_on_viewport_size_changed):
		vp.size_changed.connect(_on_viewport_size_changed)

	wave_manager.setup(battle_state)
	wave_manager.setup_from_level(current_level)
	wave_manager.spawn_enemy.connect(_on_spawn_enemy)
	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.all_waves_cleared.connect(_on_victory)
	if RunState.sandbox_mode:
		_apply_sandbox()

	if "--capture" in OS.get_cmdline_args():
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var tex := get_viewport().get_texture()
		if tex:
			var img := tex.get_image()
			var out := ProjectSettings.globalize_path("res://test_battle_capture.png")
			img.save_png(out)
			print("CAPTURE_OK:", out, " viewport=", get_viewport().get_visible_rect().size)
		else:
			push_error("CAPTURE_FAILED: no viewport texture (headless?)")
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		_layout_bottom_ui()


func _on_viewport_size_changed() -> void:
	if is_node_ready():
		_layout_bottom_ui()


func _apply_style_b_ui() -> void:
	if level_title_label:
		level_title_label.visible = false
	if status_label:
		status_label.visible = false
	if legend_label:
		legend_label.visible = false
	if _bottom_dock:
		var dock_bg := StyleBTheme.make_panel_style(Color("#0B1220F2"), StyleBTheme.ACCENT_SOFT, 6)
		dock_bg.content_margin_left = 0
		dock_bg.content_margin_right = 0
		dock_bg.content_margin_top = 0
		dock_bg.content_margin_bottom = 0
		dock_bg.shadow_size = 10
		_bottom_dock.add_theme_stylebox_override("panel", dock_bg)


func _setup_start_button() -> void:
	start_button.visible = true
	start_button.mouse_filter = Control.MOUSE_FILTER_STOP
	start_button.focus_mode = Control.FOCUS_NONE
	start_button.text = "开始战斗"
	start_button.custom_minimum_size = START_BTN_SIZE
	start_button.add_theme_font_size_override("font_size", 28)
	start_button.add_theme_font_override("font", _UiFontUtil.get_font())
	_style_start_battle_button(start_button)
	if not start_button.pressed.is_connected(_on_start_battle_pressed):
		start_button.pressed.connect(_on_start_battle_pressed)
	_layout_start_button()
	_play_start_button_pulse()


func _style_start_battle_button(btn: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("#0D9488EE")
	normal.border_color = Color("#5EEAD4")
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(6)
	normal.content_margin_left = 28
	normal.content_margin_right = 28
	normal.content_margin_top = 16
	normal.content_margin_bottom = 16
	normal.shadow_color = Color("#00E5FF66")
	normal.shadow_size = 14
	normal.shadow_offset = Vector2(0, 4)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("#14B8A6F0")
	hover.border_color = Color("#99F6E4")
	hover.shadow_color = Color("#00E5FF88")
	hover.shadow_size = 18

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("#0F766EF5")
	pressed.border_color = Color("#5EEAD4")
	pressed.shadow_size = 8
	pressed.shadow_offset = Vector2(0, 2)

	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", normal)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color("#E0F2FE"))
	btn.add_theme_color_override("font_outline_color", Color("#042F2EAA"))
	btn.add_theme_constant_override("outline_size", 4)
	btn.clip_text = false


func _layout_start_button() -> void:
	if start_button == null:
		return
	var center := _design_to_canvas(
		MapLayout.GRID_ORIGIN
		+ Vector2(float(MapLayout.GRID_COLS * MapLayout.CELL) * 0.5, float(MapLayout.GRID_ROWS * MapLayout.CELL) * 0.5)
	)
	start_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
	start_button.grow_horizontal = Control.GROW_DIRECTION_END
	start_button.grow_vertical = Control.GROW_DIRECTION_END
	var half := START_BTN_SIZE * 0.5
	start_button.offset_left = center.x - half.x
	start_button.offset_right = center.x + half.x
	start_button.offset_top = center.y - half.y
	start_button.offset_bottom = center.y + half.y
	start_button.pivot_offset = half
	start_button.z_index = 80


func _play_start_button_pulse() -> void:
	if start_button == null:
		return
	_stop_start_button_pulse()
	start_button.scale = Vector2.ONE
	_start_pulse_tween = create_tween()
	_start_pulse_tween.set_loops()
	_start_pulse_tween.set_trans(Tween.TRANS_SINE)
	_start_pulse_tween.set_ease(Tween.EASE_IN_OUT)
	_start_pulse_tween.tween_property(start_button, "scale", Vector2(1.045, 1.045), 0.9)
	_start_pulse_tween.tween_property(start_button, "scale", Vector2.ONE, 0.9)


func _stop_start_button_pulse() -> void:
	if _start_pulse_tween != null:
		_start_pulse_tween.kill()
		_start_pulse_tween = null
	if start_button != null:
		start_button.scale = Vector2.ONE


func _setup_ui_layers() -> void:
	hud.z_index = 40
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_title_label.z_index = 40
	status_label.z_index = 40
	if start_button:
		start_button.z_index = 80
	if _bottom_dock:
		_bottom_dock.z_index = 220
		_bottom_dock.mouse_filter = Control.MOUSE_FILTER_STOP


func _ensure_fullscreen_bg() -> void:
	if has_node("BattleBgFill"):
		return
	var bg := ColorRect.new()
	bg.name = "BattleBgFill"
	bg.color = StyleBTheme.BG_DEEP
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.z_index = -10
	add_child(bg)
	move_child(bg, 0)


func _canvas_safe_insets() -> Vector4:
	## left, top, right, bottom in this scene's canvas pixels.
	## Desktop/editor: 0. iOS Home 条/刘海必须用 screen_transform，不能拿窗口像素直接减。
	if not (OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android")):
		return Vector4.ZERO
	var vp := get_viewport()
	if vp == null:
		return Vector4.ZERO
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if safe.size.x <= 1.0 or safe.size.y <= 1.0:
		return Vector4.ZERO
	var xf: Transform2D = vp.get_screen_transform()
	if absf(xf.get_scale().x) < 0.0001 or absf(xf.get_scale().y) < 0.0001:
		xf = vp.get_final_transform()
	if absf(xf.get_scale().x) < 0.0001 or absf(xf.get_scale().y) < 0.0001:
		return Vector4.ZERO
	var to_canvas: Transform2D = xf.affine_inverse()
	var tl: Vector2 = to_canvas * safe.position
	var br: Vector2 = to_canvas * safe.end
	var vis: Rect2 = vp.get_visible_rect()
	var left: float = maxf(0.0, tl.x - vis.position.x)
	var top: float = maxf(0.0, tl.y - vis.position.y)
	var right: float = maxf(0.0, vis.end.x - br.x)
	var bottom: float = maxf(0.0, vis.end.y - br.y)
	# 坐标系错了时会算出几百像素，把建造栏拉满屏。Home 条/岛最多也就这一档。
	top = minf(top, 96.0)
	bottom = minf(bottom, 64.0)
	left = minf(left, 48.0)
	right = minf(right, 48.0)
	return Vector4(left, top, right, bottom)


func _dock_content_height() -> float:
	return BUILD_BAR_H + DOCK_CHROME_V


func _layout_top_chrome(top_pad: float) -> void:
	if hud:
		hud.offset_left = 0
		hud.offset_right = 0
		hud.offset_top = top_pad
		hud.offset_bottom = top_pad + HUD_BODY_H
	if level_title_label:
		level_title_label.visible = false
	if status_label:
		status_label.visible = false


func _design_to_canvas(design_pos: Vector2) -> Vector2:
	return design_pos + _map_shift


func _canvas_to_design(canvas_pos: Vector2) -> Vector2:
	return canvas_pos - _map_shift


func _apply_battle_map_shift(hud_bottom: float, dock_top: float) -> void:
	## 把 800px 网格垂直放进 HUD 底与建造栏顶之间。expand 长屏不能钉死 GRID_ORIGIN.y。
	var grid_h := float(MapLayout.GRID_ROWS * MapLayout.CELL)
	var avail_top := hud_bottom + GRID_EDGE_GAP
	var avail_bot := dock_top - GRID_EDGE_GAP
	var avail_h := avail_bot - avail_top
	var start_y: float = avail_top
	if avail_h > grid_h:
		start_y = avail_top + (avail_h - grid_h) * 0.5
	_map_shift = Vector2(0.0, start_y - MapLayout.GRID_ORIGIN.y)
	_sync_map_layers()


func _sync_map_layers() -> void:
	if map_visuals:
		map_visuals.position = _map_shift
	if paths:
		paths.position = _map_shift
	if towers_root:
		towers_root.position = _map_shift
	if enemies_root:
		enemies_root.position = _map_shift


func _layout_bottom_ui() -> void:
	if _bottom_dock == null:
		return
	var insets: Vector4 = _canvas_safe_insets()
	var chrome_h: float = _dock_content_height()
	var view_h: float = size.y
	if view_h < 2.0:
		view_h = MapLayout.DESIGN_SIZE.y
	var bottom_pad: float = insets.w
	var dock_top: float = view_h - chrome_h - bottom_pad
	var hud_bottom := insets.y + HUD_BODY_H
	var spawn_safe: float = MapLayout.min_dock_top_y()
	if dock_top < spawn_safe:
		bottom_pad = maxf(0.0, view_h - chrome_h - spawn_safe)
		dock_top = view_h - chrome_h - bottom_pad

	_bottom_dock.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bottom_dock.offset_left = DOCK_SIDE_MARGIN + insets.x
	_bottom_dock.offset_right = -(DOCK_SIDE_MARGIN + insets.z)
	_bottom_dock.offset_bottom = -bottom_pad
	_bottom_dock.offset_top = -(bottom_pad + chrome_h)
	_bottom_dock.clip_contents = true
	_bottom_dock.custom_minimum_size = Vector2(0.0, chrome_h)

	if _dock_margin:
		_dock_margin.add_theme_constant_override("margin_bottom", 8)
		_dock_margin.add_theme_constant_override("margin_left", 8)
		_dock_margin.add_theme_constant_override("margin_right", 8)
		_dock_margin.add_theme_constant_override("margin_top", 8)

	_layout_top_chrome(insets.y)
	_apply_battle_map_shift(hud_bottom, dock_top)
	var spawn_canvas_y: float = MapLayout.min_dock_top_y() + _map_shift.y
	if dock_top < spawn_canvas_y:
		var extra: float = spawn_canvas_y - dock_top
		_map_shift.y = maxf(hud_bottom + GRID_EDGE_GAP - MapLayout.GRID_ORIGIN.y, _map_shift.y - extra)
		_sync_map_layers()
	if _manage_menu:
		_manage_menu.offset_top = insets.y + HUD_BODY_H + 8.0
		_manage_menu.offset_bottom = _manage_menu.offset_top + 92.0
	_layout_build_bar_cards()
	_layout_start_button()
	_layout_sandbox_panel(insets, dock_top)
	if legend_label:
		legend_label.visible = false


func _setup_top_right_buttons() -> void:
	var mb: Variant = hud.get("manage_btn")
	if mb is Button:
		_manage_btn = mb as Button
		if not _manage_btn.pressed.is_connected(_toggle_manage_menu):
			_manage_btn.pressed.connect(_toggle_manage_menu)
	if hud:
		hud.process_mode = Node.PROCESS_MODE_ALWAYS

	_manage_menu = PanelContainer.new()
	_manage_menu.name = "ManageMenu"
	_manage_menu.visible = false
	_manage_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_manage_menu.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_manage_menu.offset_left = -188.0
	_manage_menu.offset_top = 108.0
	_manage_menu.offset_right = -12.0
	_manage_menu.offset_bottom = 200.0
	StyleBTheme.style_panel(_manage_menu)
	_manage_menu.z_index = 71
	_manage_menu.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_manage_menu)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	margin.add_child(vb)
	_manage_menu.add_child(margin)

	var restart_btn := Button.new()
	restart_btn.text = "重新开始"
	restart_btn.custom_minimum_size = Vector2(0, 36)
	restart_btn.pressed.connect(_on_restart_level)
	StyleBTheme.style_secondary_button(restart_btn)
	vb.add_child(restart_btn)

	var exit_btn := Button.new()
	exit_btn.text = "退出本关"
	exit_btn.custom_minimum_size = Vector2(0, 36)
	exit_btn.pressed.connect(_on_exit_level)
	StyleBTheme.style_secondary_button(exit_btn)
	vb.add_child(exit_btn)


func _toggle_manage_menu() -> void:
	_manage_menu.visible = not _manage_menu.visible


func _hide_manage_menu() -> void:
	_manage_menu.visible = false


func _on_restart_level() -> void:
	_hide_manage_menu()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/battle/battle.tscn")


func _on_exit_level() -> void:
	_hide_manage_menu()
	get_tree().paused = false
	if _sandbox:
		RunState.sandbox_mode = false
		RunState.nightmare_mode = false
		Engine.time_scale = 1.0
		get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
		return
	RunState.nightmare_mode = false
	var cid: int = GameData.get_chapter_id_for_level(RunState.current_level_id)
	if cid > 0:
		RunState.current_chapter_id = cid
	get_tree().change_scene_to_file("res://scenes/ui/level_select.tscn")


func _apply_sandbox() -> void:
	_sandbox = true
	RunState.nightmare_mode = false
	battle_state.nightmare = false
	_prep_phase = false
	_battle_started = true
	battle_state.energy = 9999
	battle_state.game_speed = 1.0
	Engine.time_scale = 1.0
	battle_state.wave_theme_name = "测试"
	_stop_start_button_pulse()
	if start_button:
		start_button.visible = false
		start_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if map_visuals:
		map_visuals.set_prep_mode(false)
	_sandbox_refresh_map()
	_setup_build_bar()
	_setup_sandbox_panel()
	_sandbox_scatter_towers()
	if hud:
		hud.call("set_mission", "UI 测试")
	_set_status("点【出怪】选怪物，底部免费造塔")
	hud.refresh()
	call_deferred("_layout_bottom_ui")


func _sandbox_refresh_map() -> void:
	var path_defs: Dictionary = current_level.get("paths", {})
	var ids: Array = []
	var spawns: Array = []
	for path_id in ["A", "B", "C"]:
		if not path_defs.has(path_id):
			continue
		ids.append(path_id)
		var def: Dictionary = path_defs[path_id]
		var pts: PackedVector2Array = MapLayout.path_def_to_points(def)
		if pts.is_empty():
			continue
		spawns.append({"id": path_id, "pos": pts[0], "active": true})
	map_visuals.setup(
		_path_cells,
		spawns,
		_get_base_position(current_level),
		path_defs,
		ids,
		false,
	)


func _setup_sandbox_panel() -> void:
	if _sandbox_spawn_btn == null:
		_sandbox_spawn_btn = Button.new()
		_sandbox_spawn_btn.name = "SandboxSpawnBtn"
		_sandbox_spawn_btn.text = "出怪"
		_sandbox_spawn_btn.custom_minimum_size = Vector2(96, 44)
		_sandbox_spawn_btn.focus_mode = Control.FOCUS_ALL
		_sandbox_spawn_btn.z_index = 150
		StyleBTheme.style_primary_button(_sandbox_spawn_btn)
		_sandbox_spawn_btn.add_theme_font_size_override("font_size", 16)
		_sandbox_spawn_btn.pressed.connect(_toggle_sandbox_spawn_popup)
		add_child(_sandbox_spawn_btn)
	if _spawn_panel != null:
		return
	_spawn_panel = SANDBOX_SPAWN_PANEL.new()
	_spawn_panel.name = "SandboxSpawnPanel"
	_spawn_panel.spawn_requested.connect(_sandbox_spawn_enemy)
	_spawn_panel.scatter_requested.connect(_on_sandbox_scatter_pressed)
	add_child(_spawn_panel)


func _toggle_sandbox_spawn_popup() -> void:
	if _spawn_panel == null:
		return
	if _spawn_panel.has_method("is_open") and _spawn_panel.is_open():
		_spawn_panel.hide_popup()
	else:
		if tower_inspect:
			tower_inspect.hide_panel()
		_hide_manage_menu()
		_spawn_panel.show_popup()


func _on_sandbox_scatter_pressed() -> void:
	_sandbox_scatter_towers()
	if _spawn_panel and _spawn_panel.has_method("hide_popup"):
		_spawn_panel.hide_popup()


func _layout_sandbox_panel(insets: Vector4, dock_top: float) -> void:
	if _spawn_panel:
		_spawn_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
		_spawn_panel.offset_left = 0
		_spawn_panel.offset_top = 0
		_spawn_panel.offset_right = 0
		_spawn_panel.offset_bottom = 0
	if _sandbox_spawn_btn == null:
		return
	var left := 10.0 + insets.x
	var top := insets.y + 108.0
	_sandbox_spawn_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_sandbox_spawn_btn.offset_left = left
	_sandbox_spawn_btn.offset_top = top
	_sandbox_spawn_btn.offset_right = left + 96.0
	_sandbox_spawn_btn.offset_bottom = top + 44.0
	_sandbox_spawn_btn.z_index = 150
	# 避免贴到底栏
	if _sandbox_spawn_btn.offset_bottom > dock_top - 8.0:
		_sandbox_spawn_btn.offset_top = maxf(insets.y + 8.0, dock_top - 52.0)
		_sandbox_spawn_btn.offset_bottom = _sandbox_spawn_btn.offset_top + 44.0


func _spawn_tower_at_cell(tower_id: String, cell: Vector2i) -> Node:
	if not grid.can_build(cell):
		return null
	var tower := TOWER_SCENE.instantiate()
	towers_root.add_child(tower)
	tower.position = grid.cell_to_world(cell, MapLayout.GRID_ORIGIN)
	tower.setup(tower_id, cell)
	if not grid.place(cell, tower):
		tower.queue_free()
		return null
	battle_state.placed_towers.append(tower)
	get_tree().call_group("towers", "invalidate_aura")
	return tower


func _sandbox_scatter_towers() -> void:
	var free_cells: Array = []
	for key in grid.buildable_cells:
		if grid.occupied.has(key):
			continue
		var cell := _parse_cell_key(str(key))
		if cell.x < 3:
			continue
		free_cells.append(cell)
	free_cells.shuffle()
	var placed := 0
	var i := 0
	for tower in GameData.towers:
		if i >= free_cells.size():
			break
		var tid := str(tower["id"])
		if _spawn_tower_at_cell(tid, free_cells[i]) != null:
			placed += 1
		i += 1
	if hud:
		hud.refresh()
	if placed <= 0:
		_set_status("没有空位了，点空地自己造塔")
	else:
		_set_status("已随机摆 %d 座塔。点【出怪】刷怪，点塔看升级 UI" % placed)


func _sandbox_spawn_enemy(enemy_id: String) -> void:
	var cap: int = int(GameData.config.get("max_enemies_on_screen", 50))
	if wave_manager.living_enemy_count() >= cap:
		_set_status("场上怪太多了")
		return
	var path_node: Path2D = paths.get_node_or_null("PathA") as Path2D
	if path_node == null and paths.get_child_count() > 0:
		path_node = paths.get_child(0) as Path2D
	if path_node == null:
		_set_status("这条关没有路线，无法出怪")
		return
	_spawn_enemy_on_path(enemy_id, path_node, 1, 0.0, false)
	var ename := str(GameData.get_enemy(enemy_id).get("name", enemy_id))
	_set_status("已放出【%s】。再点【出怪】可继续刷" % ename)


func _parse_cell_key(key: String) -> Vector2i:
	var parts := key.split(",")
	if parts.size() < 2:
		return Vector2i.ZERO
	return Vector2i(int(parts[0]), int(parts[1]))


func _on_start_battle_pressed() -> void:
	if not _prep_phase or _battle_started:
		return
	_battle_started = true
	_prep_phase = false
	_stop_start_button_pulse()
	start_button.visible = false
	map_visuals.set_prep_mode(false)
	_set_status("第 1 波开始！守住红基地")
	wave_manager.start_next_wave()


func _build_paths_from_level(level: Dictionary) -> void:
	for child in paths.get_children():
		child.queue_free()
	var path_defs: Dictionary = level.get("paths", {})
	for path_id in ["A", "B", "C"]:
		if not path_defs.has(path_id):
			continue
		var def: Dictionary = path_defs[path_id]
		var pts: PackedVector2Array = MapLayout.path_def_to_points(def)
		var curve := Curve2D.new()
		for i in pts.size():
			curve.add_point(pts[i])
		var path_node := Path2D.new()
		path_node.name = "Path%s" % path_id
		path_node.curve = curve
		path_node.visible = false
		paths.add_child(path_node)


func _get_base_position(level: Dictionary) -> Vector2:
	return MapLayout.get_base_position(level.get("paths", {}))


func _collect_spawns(level: Dictionary, active_paths: int, prep: bool = false) -> Array:
	var spawns: Array = []
	var path_defs: Dictionary = level.get("paths", {})
	var current_wave := maxi(1, battle_state.current_wave)
	var shown := 0
	for path_id in ["A", "B", "C"]:
		if not path_defs.has(path_id):
			continue
		var def: Dictionary = path_defs[path_id]
		var pts: PackedVector2Array = MapLayout.path_def_to_points(def)
		if pts.is_empty():
			continue
		var spawn_pos: Vector2 = pts[0]
		var from_wave: int = int(def.get("from_wave", 99))
		if prep:
			if not LevelMapDesign.get_prep_path_ids(level).has(path_id):
				continue
			spawns.append({
				"id": path_id,
				"pos": spawn_pos,
				"active": from_wave <= 1,
			})
			continue
		var unlocked := from_wave <= current_wave
		var active := unlocked and shown < active_paths
		if active:
			shown += 1
		if unlocked:
			spawns.append({
				"id": path_id,
				"pos": spawn_pos,
				"active": active,
			})
	return spawns


func _get_active_path_ids(active_paths: int) -> Array:
	var ids: Array = []
	var path_defs: Dictionary = current_level.get("paths", {})
	var current_wave := maxi(1, battle_state.current_wave)
	var shown := 0
	for path_id in ["A", "B", "C"]:
		if not path_defs.has(path_id):
			continue
		var from_wave: int = int(path_defs[path_id].get("from_wave", 99))
		if from_wave <= current_wave and shown < active_paths:
			ids.append(path_id)
			shown += 1
	return ids


func _refresh_map(prep: bool = _prep_phase, active_paths: int = 1) -> void:
	var prep_path_ids: Array = LevelMapDesign.get_prep_path_ids(current_level) if prep else _get_active_path_ids(active_paths)
	map_visuals.setup(
		_path_cells,
		_collect_spawns(current_level, active_paths, prep),
		_get_base_position(current_level),
		current_level.get("paths", {}),
		prep_path_ids if prep else _get_active_path_ids(active_paths),
		prep,
	)


func _layout_build_bar_cards() -> void:
	if build_bar == null:
		return
	var count: int = build_bar.get_child_count()
	if count <= 0:
		return
	build_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	build_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	build_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	build_bar.add_theme_constant_override("separation", int(BUILD_CARD_GAP))
	var side: float = DOCK_SIDE_MARGIN * 2.0 + 16.0
	var bar_w: float = size.x - side
	if _bottom_dock != null and _bottom_dock.size.x > 32.0:
		bar_w = _bottom_dock.size.x - 16.0
	bar_w = maxf(bar_w, 120.0)
	var bar_h: float = BUILD_BAR_H - 16.0
	var total_gap: float = BUILD_CARD_GAP * maxf(0.0, float(count - 1))
	var card_w: float = floor((bar_w - total_gap) / float(count))
	card_w = clampf(card_w, 88.0, 196.0)
	var need_w: float = card_w * float(count) + total_gap
	build_bar.custom_minimum_size = Vector2(need_w, bar_h)
	if need_w > bar_w + 1.0:
		build_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	else:
		build_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for child in build_bar.get_children():
		if not child is PanelContainer:
			continue
		child.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		child.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if child.has_method("apply_layout"):
			child.apply_layout(Vector2(card_w, bar_h))


func _setup_build_bar() -> void:
	var sandbox := RunState.sandbox_mode
	if not sandbox:
		var changed := false
		for tid in GameData.get_starter_towers():
			if tid not in SaveManager.unlocked_towers:
				SaveManager.unlocked_towers.append(tid)
				changed = true
		if changed:
			SaveManager.save_game()
	for child in build_bar.get_children():
		child.queue_free()
	var first_card: PanelContainer = null
	var first_id := ""
	for tower in GameData.towers:
		var tid := str(tower["id"])
		if not sandbox and not SaveManager.is_tower_unlocked(tid):
			continue
		var def := GameData.get_tower(tid)
		if def.is_empty():
			continue
		var card: PanelContainer = TOWER_BUILD_CARD.new()
		card.setup(def)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		card.card_pressed.connect(func(): _select_tower(tid, card))
		build_bar.add_child(card)
		if first_card == null:
			first_card = card
			first_id = tid
	if first_card != null:
		_select_tower(first_id, first_card)
	else:
		_clear_tower_selection()
	call_deferred("_layout_build_bar_cards")


func _select_tower(tower_id: String, card: PanelContainer) -> void:
	if tower_inspect:
		tower_inspect.hide_panel()
	if selected_tower_id == tower_id:
		# 同一次点击的 Touch+Mouse 会进来两次，不能当成取消选中
		return
	selected_tower_id = tower_id
	for child in build_bar.get_children():
		if child is PanelContainer and child.has_method("set_selected"):
			child.set_selected(child == card)
	_selected_card = card
	var t := GameData.get_tower(tower_id)
	if _sandbox:
		_set_status("已选【%s】，点空地免费放置" % t.get("name", ""))
	else:
		_set_status("已选【%s】，造塔花 %d 能量（还剩 %d）" % [t.get("name", ""), battle_state.get_build_cost(tower_id), battle_state.energy])


func _clear_tower_selection() -> void:
	selected_tower_id = ""
	_selected_card = null
	for child in build_bar.get_children():
		if child is PanelContainer and child.has_method("set_selected"):
			child.set_selected(false)


func _unhandled_input(event: InputEvent) -> void:
	if _defeated or _won:
		return
	if not _is_dismiss_input(event):
		return
	if _should_ignore_emulated_mouse(event):
		return
	# 升级确认的同一下点击不能再打开面板，否则会盖住底栏
	if _is_upgrade_panel_open_debounce():
		get_viewport().set_input_as_handled()
		return

	var canvas_pos: Vector2 = _event_global_pos(event)
	var design_pos: Vector2 = _canvas_to_design(canvas_pos)

	if _manage_menu.visible:
		if not _control_hit(_manage_menu, canvas_pos) and not _control_hit(_manage_btn, canvas_pos):
			_hide_manage_menu()
			get_viewport().set_input_as_handled()
		return

	if _is_ui_click(canvas_pos):
		if tower_inspect and tower_inspect.visible:
			tower_inspect.hide_panel()
		return

	_hide_manage_menu()

	var existing: Node = _tower_at(canvas_pos, design_pos)
	if existing != null:
		tower_inspect.show_tower(existing as Node2D, battle_state)
		_mark_upgrade_panel_opened()
		_set_status("选升级方向（花能量），点外部关闭")
		get_viewport().set_input_as_handled()
		return

	if tower_inspect.visible:
		if tower_inspect.is_point_in_popup(canvas_pos):
			get_viewport().set_input_as_handled()
			return
		tower_inspect.hide_panel()
		_set_status("已关闭升级面板")
		get_viewport().set_input_as_handled()
		return

	_try_place(design_pos)
	get_viewport().set_input_as_handled()


func _is_ui_click(canvas_pos: Vector2) -> bool:
	if _control_hit(start_button, canvas_pos):
		return true
	if _bottom_dock and _control_hit(_bottom_dock, canvas_pos):
		return true
	if _control_hit(hud, canvas_pos):
		return true
	if _sandbox_spawn_btn and _control_hit(_sandbox_spawn_btn, canvas_pos):
		return true
	if _spawn_panel and _spawn_panel.visible:
		return true
	if _control_hit(_manage_btn, canvas_pos):
		return true
	if _manage_menu.visible and _control_hit(_manage_menu, canvas_pos):
		return true
	if tower_inspect.visible and tower_inspect.is_point_in_popup(canvas_pos):
		return true
	return false


func _control_hit(ctrl: Control, canvas_pos: Vector2) -> bool:
	if ctrl == null or not ctrl.visible:
		return false
	var local := ctrl.get_global_transform_with_canvas().affine_inverse() * canvas_pos
	return Rect2(Vector2.ZERO, ctrl.size).has_point(local)


func _is_dismiss_input(event: InputEvent) -> bool:
	if event is InputEventScreenTouch and event.pressed:
		_last_touch_input_msec = Time.get_ticks_msec()
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		return true
	return false


func _should_ignore_emulated_mouse(event: InputEvent) -> bool:
	if not (event is InputEventMouseButton):
		return false
	if OS.has_feature("mobile") or OS.has_feature("ios") or OS.has_feature("android"):
		return true
	return Time.get_ticks_msec() - _last_touch_input_msec < 120


func _event_global_pos(event: InputEvent) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2.ZERO
	var canvas_xform := vp.get_canvas_transform().affine_inverse()
	if event is InputEventMouseButton:
		return canvas_xform * (event as InputEventMouseButton).position
	if event is InputEventScreenTouch:
		return canvas_xform * (event as InputEventScreenTouch).position
	return Vector2.ZERO


func _mark_upgrade_panel_opened() -> void:
	_upgrade_panel_open_msec = Time.get_ticks_msec()
	_upgrade_panel_ignore_until_frame = Engine.get_process_frames() + 3


func _is_upgrade_panel_open_debounce() -> bool:
	if Engine.get_process_frames() <= _upgrade_panel_ignore_until_frame:
		return true
	return Time.get_ticks_msec() - _upgrade_panel_open_msec < 300


func _tower_at(canvas_pos: Vector2, design_pos: Vector2) -> Node:
	var cell := grid.world_to_cell(design_pos, MapLayout.GRID_ORIGIN)
	var direct: Node = grid.get_tower_at(cell)
	if direct != null:
		return direct
	var best: Node = null
	var best_dist := MapLayout.CELL * 0.5
	for key in grid.occupied:
		var t: Node = grid.occupied[key]
		if t is Node2D:
			var tp := (t as Node2D).get_global_transform_with_canvas().origin
			var dist := tp.distance_to(canvas_pos)
			if dist < best_dist:
				best_dist = dist
				best = t
	return best


func _screen_to_design(screen_pos: Vector2) -> Vector2:
	return get_viewport().get_canvas_transform().affine_inverse() * screen_pos


func _try_place(design_pos: Vector2) -> void:
	if not _is_in_grid_area(design_pos):
		_set_status("这里不能放塔")
		return
	if selected_tower_id.is_empty():
		_set_status("先在下面选一座塔")
		return
	if not _sandbox:
		var cap: int = int(GameData.config.get("max_towers_per_run", 12))
		var live: Array = []
		for t in battle_state.placed_towers:
			if is_instance_valid(t):
				live.append(t)
		battle_state.placed_towers = live
		if live.size() >= cap:
			_set_status("这座战场最多 %d 座塔" % cap)
			return
		var cost := battle_state.get_build_cost(selected_tower_id)
		if battle_state.energy < cost:
			_set_status("能量不够（要 %d，只有 %d）" % [cost, battle_state.energy])
			return
	var cell := grid.world_to_cell(design_pos, MapLayout.GRID_ORIGIN)
	if not grid.can_build(cell):
		_set_status("这里不能放塔")
		return
	var placed_id := selected_tower_id
	if not _sandbox:
		battle_state.energy -= battle_state.get_build_cost(placed_id)
	var tower := _spawn_tower_at_cell(placed_id, cell)
	if tower == null:
		if not _sandbox:
			battle_state.energy += battle_state.get_build_cost(placed_id)
		_set_status("这里不能放塔")
		return
	tower_inspect.hide_panel()
	hud.refresh()
	var tname := str(GameData.get_tower(placed_id).get("name", placed_id))
	_clear_tower_selection()
	if _sandbox:
		_set_status("已放置【%s】。点塔看升级 UI，或再选塔继续造" % tname)
	else:
		_set_status("已放置【%s】。点这座塔可升级（花能量），或再选塔继续造" % tname)


func _is_in_grid_area(design_pos: Vector2) -> bool:
	var local: Vector2 = design_pos - MapLayout.GRID_ORIGIN
	if local.x < 0 or local.y < 0:
		return false
	if local.x >= MapLayout.GRID_COLS * MapLayout.CELL:
		return false
	if local.y >= MapLayout.BUILD_ROWS * MapLayout.CELL:
		return false
	var cell := grid.world_to_cell(design_pos, MapLayout.GRID_ORIGIN)
	return grid.is_in_grid(cell)


func _set_status(text: String) -> void:
	if hud:
		hud.call("set_status", text)
	if status_label:
		status_label.visible = false


func _process(_delta: float) -> void:
	hud.refresh()
	if not _sandbox and not _defeated and battle_state.hull_hp <= 0:
		_on_defeat()


func _on_wave_started(_wave_index: int, active_paths: int) -> void:
	var path_defs: Dictionary = current_level.get("paths", {})
	var current_wave := battle_state.current_wave
	var shown := 0
	for path_id in ["A", "B", "C"]:
		var path_node: Path2D = paths.get_node_or_null("Path%s" % path_id) as Path2D
		if path_node == null:
			continue
		var def: Dictionary = path_defs.get(path_id, {})
		var from_wave: int = int(def.get("from_wave", 99))
		var visible := from_wave <= current_wave and shown < active_paths
		path_node.visible = visible
		if visible:
			shown += 1
	_refresh_map(false, active_paths)
	var theme_name := ""
	var waves: Array = current_level.get("waves", [])
	var wi := current_wave - 1
	if wi >= 0 and wi < waves.size():
		var wave_def: Dictionary = waves[wi] as Dictionary
		theme_name = str(wave_def.get("theme_name", ""))
	battle_state.wave_theme_name = theme_name
	if theme_name != "":
		_set_status("第 %d 波【%s】！守住红基地" % [current_wave, theme_name])
	else:
		_set_status("第 %d 波！守住红基地" % current_wave)


func _on_spawn_enemy(enemy_id: String, path_id: String, enemy_level: int = 1) -> void:
	var path_node: Path2D = paths.get_node_or_null("Path%s" % path_id) as Path2D
	if path_node == null:
		path_node = paths.get_node("PathA") as Path2D
	_spawn_enemy_on_path(enemy_id, path_node, enemy_level, 0.0, false)


func _spawn_enemy_on_path(
	enemy_id: String,
	path_node: Path2D,
	enemy_level: int,
	start_progress: float = 0.0,
	count_as_extra: bool = false,
	hp_mult: float = 1.0,
) -> void:
	if not _sandbox:
		SaveManager.mark_enemy_encountered(enemy_id)
	if count_as_extra:
		wave_manager.notify_enemy_spawned()
	var enemy := ENEMY_SCENE.instantiate()
	enemy.add_to_group("enemies")
	enemy.died.connect(func():
		var gold: int = int(enemy.get_gold_drop()) if enemy.has_method("get_gold_drop") else -1
		KillFx.spawn(enemies_root, enemy.global_position, enemy_id)
		wave_manager.notify_enemy_removed(true, enemy_id, gold)
	)
	enemy.leaked.connect(func(): _on_enemy_leaked(enemy_id); wave_manager.notify_enemy_removed(false))
	enemy.request_split.connect(func(split_id: String, count: int, progress: float):
		var ratio: float = 0.55
		if enemy.has_method("get_split_hp_ratio"):
			ratio = float(enemy.get_split_hp_ratio())
		for i in count:
			_spawn_enemy_on_path(split_id, path_node, enemy_level, progress + float(i) * 6.0, true, ratio)
	)
	if enemy.has_signal("request_summon"):
		enemy.request_summon.connect(func(summon_id: String, count: int):
			for i in count:
				_spawn_enemy_on_path(summon_id, path_node, enemy_level, 0.0, true)
		)
	enemies_root.add_child(enemy)
	var nm_hp := 1.0
	var nm_spd := 1.0
	if battle_state.nightmare:
		nm_hp = StarRules.nightmare_hp_mult(enemy_id)
		nm_spd = StarRules.nightmare_speed_mult(enemy_id)
	var spawn_hp_scale: float = battle_state.enemy_hp_scale * hp_mult * nm_hp
	enemy.setup(enemy_id, path_node, spawn_hp_scale, enemy_level, nm_spd, nm_hp)
	if enemy.has_method("is_flying_enemy") and enemy.is_flying_enemy():
		var curve := path_node.curve
		var spawn_pos: Vector2 = path_node.global_position
		if curve != null:
			var spawn_local := curve.sample_baked(start_progress)
			spawn_pos = path_node.global_transform * spawn_local + Vector2(0, -28)
			enemy.global_position = spawn_pos
		var base_pos: Vector2 = _design_to_canvas(_get_base_position(current_level))
		enemy.set_fly_route(_make_air_route(spawn_pos, base_pos, path_node.name))
	elif start_progress > 0.0:
		enemy.set_path_progress(start_progress)


func _make_air_route(from: Vector2, to: Vector2, path_name: String) -> PackedVector2Array:
	var min_len: float = 14.0 * float(MapLayout.CELL) * 0.72
	var side: float = 1.0 if from.x < MapLayout.DESIGN_SIZE.x * 0.5 else -1.0
	if path_name.ends_with("B"):
		side = -1.0
	elif path_name.ends_with("A"):
		side = 1.0
	var x_lo := 48.0
	var x_hi: float = MapLayout.DESIGN_SIZE.x - 48.0
	var p1 := Vector2(clampf(from.x + side * 240.0, x_lo, x_hi), from.y - 80.0)
	var p2 := Vector2(clampf(to.x - side * 200.0, x_lo, x_hi), lerpf(from.y, to.y, 0.42))
	var p3 := Vector2(clampf(to.x + side * 36.0, x_lo, x_hi), to.y + 96.0)
	var pts := PackedVector2Array([from, p1, p2, p3, to])
	var total := 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	if total < min_len:
		p1.x = clampf(from.x + side * 340.0, x_lo, x_hi)
		pts[1] = p1
	return pts


func _on_tower_branch_chosen(branch_id: String) -> void:
	var tower = tower_inspect.get_tower_ref()
	if tower == null:
		return
	var cost := battle_state.get_upgrade_cost(tower.tower_id, 2)
	if not _sandbox and battle_state.energy < cost:
		_set_status("升级要 %d 能量（只有 %d）" % [cost, battle_state.energy])
		return
	if not tower.apply_branch(branch_id):
		return
	if not _sandbox:
		battle_state.energy -= cost
	tower_inspect.hide_panel()
	_mark_upgrade_panel_opened()
	hud.refresh()
	var bname := branch_id
	var branches: Dictionary = CombatStats.get_tower_def(tower.tower_id).get("branches", {})
	if branches.has(branch_id):
		bname = str(branches[branch_id].get("name", branch_id))
	_set_status("升到 2 级：【%s】" % bname)


func _on_tower_upgrade_three() -> void:
	var tower = tower_inspect.get_tower_ref()
	if tower == null:
		return
	var cost := battle_state.get_upgrade_cost(tower.tower_id, 3)
	if not _sandbox and battle_state.energy < cost:
		_set_status("升级要 %d 能量（只有 %d）" % [cost, battle_state.energy])
		return
	if not tower.upgrade_to_three():
		return
	if not _sandbox:
		battle_state.energy -= cost
	tower_inspect.hide_panel()
	_mark_upgrade_panel_opened()
	hud.refresh()
	_set_status("升到 3 级了！")


func _on_enemy_leaked(enemy_id: String) -> void:
	if _sandbox:
		return
	if StarRules.leak_is_instant_defeat(enemy_id):
		battle_state.hull_hp = 0
		RunState.hull_hp = 0
		_on_defeat("boss")
		return
	var data := GameData.get_enemy(enemy_id)
	battle_state.on_enemy_leaked(data.get("leak_damage", 1))
	if battle_state.hull_hp <= 0:
		_on_defeat()


func _on_victory() -> void:
	if _sandbox or _won or _defeated:
		return
	if battle_state.hull_hp <= 0:
		_on_defeat()
		return
	_won = true
	var lid := int(current_level.get("id", 1))
	var nightmare := battle_state.nightmare
	var stars: int = StarRules.from_hull(battle_state.hull_hp, battle_state.hull_hp_max)
	var first := (not nightmare) and lid not in SaveManager.levels_cleared
	var new_towers: Array = []
	var nightmare_unlocked := false
	if not nightmare:
		var cid: int = GameData.get_chapter_id_for_level(lid)
		var chapter_was_complete := cid > 0 and SaveManager.is_chapter_complete(cid)
		new_towers = SaveManager.complete_level(lid, first)
		nightmare_unlocked = cid > 0 and (not chapter_was_complete) and SaveManager.is_chapter_complete(cid)
	var star_result: Dictionary = SaveManager.record_run_stars(lid, stars, nightmare)
	_set_status("过关！怪物已全部消灭")
	get_tree().paused = true
	var next_id := lid + 1
	var has_next := false
	for lv in GameData.levels:
		if int(lv.get("id", -1)) == next_id:
			has_next = SaveManager.is_level_unlocked(next_id)
			break
	var unlock_names: Array = []
	for tid in new_towers:
		var t := GameData.get_tower(str(tid))
		unlock_names.append(str(t.get("name", tid)))
	var popup: CanvasLayer = VICTORY_POPUP.new()
	popup.setup({
		"level_name": str(current_level.get("name", "本关")),
		"has_next": has_next,
		"unlock_names": unlock_names,
		"stars": stars,
		"best": int(star_result.get("best", stars)),
		"nightmare": nightmare,
		"alloy_gained": int(star_result.get("alloy_gained", 0)),
		"alloy_total": SaveManager.alloy,
		"fragments_gained": int(star_result.get("fragments_gained", 0)),
		"fragments_total": SaveManager.building_fragments,
		"nightmare_unlocked": nightmare_unlocked,
	})
	popup.tech_pressed.connect(_on_victory_tech)
	popup.next_level_pressed.connect(_on_victory_next.bind(next_id))
	popup.home_pressed.connect(_on_victory_home)
	add_child(popup)


func _on_victory_tech() -> void:
	get_tree().paused = false
	RunState.nightmare_mode = false
	get_tree().change_scene_to_file("res://scenes/ui/tech_tree.tscn")


func _on_victory_next(next_id: int) -> void:
	get_tree().paused = false
	RunState.nightmare_mode = false
	if not SaveManager.is_level_unlocked(next_id):
		var cid: int = GameData.get_chapter_id_for_level(RunState.current_level_id)
		if cid > 0:
			RunState.current_chapter_id = cid
		get_tree().change_scene_to_file("res://scenes/ui/level_select.tscn")
		return
	RunState.current_level_id = next_id
	var next_cid: int = GameData.get_chapter_id_for_level(next_id)
	if next_cid > 0:
		RunState.current_chapter_id = next_cid
	get_tree().change_scene_to_file("res://scenes/battle/battle.tscn")


func _on_victory_home() -> void:
	get_tree().paused = false
	RunState.nightmare_mode = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _on_defeat(reason: String = "") -> void:
	if _sandbox or _defeated or _won:
		return
	_defeated = true
	get_tree().paused = false
	if reason == "boss":
		RunState.pending_message = GameData.get_ui("defeat_boss", "Boss突破终点，失败了")
	else:
		RunState.pending_message = GameData.get_ui("defeat", "失败了，再试一次")
	var cid: int = GameData.get_chapter_id_for_level(RunState.current_level_id)
	if cid > 0:
		RunState.current_chapter_id = cid
	get_tree().change_scene_to_file("res://scenes/ui/level_select.tscn")
