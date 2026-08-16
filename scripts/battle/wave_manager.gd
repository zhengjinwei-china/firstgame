class_name WaveManager
extends Node

signal wave_started(wave_index: int, active_paths: int)
signal wave_cleared(wave_index: int)
signal all_waves_cleared
signal spawn_enemy(enemy_id: String, path_id: String, enemy_level: int)

var battle_state: BattleState
var wave_set: Dictionary = {}
var _spawning: bool = false
var _enemies_alive: int = 0
var _spawn_complete: bool = false
var _clearing: bool = false
var _level_finished: bool = false


func setup(state: BattleState) -> void:
	battle_state = state


func setup_from_level(level: Dictionary) -> void:
	var waves: Array = level.get("waves", [])
	wave_set = {"id": "level_%d" % level.get("id", 0), "waves": waves}


func get_waves() -> Array:
	return wave_set.get("waves", [])


func start_next_wave() -> void:
	if _spawning or _clearing or _level_finished:
		return
	var waves := get_waves()
	if battle_state.current_wave >= waves.size():
		_finish_level_if_clear()
		return
	var wave: Dictionary = waves[battle_state.current_wave]
	battle_state.current_wave += 1
	battle_state.active_path_count = wave.get("active_paths", 1)
	_clearing = false
	wave_started.emit(wave["wave_index"], battle_state.active_path_count)
	_spawn_wave(wave)


func _spawn_wave(wave: Dictionary) -> void:
	_spawning = true
	_spawn_complete = false
	# 每条路线从 t=0 开始自己的出怪时间轴，再合并排序。这样 A/B/C
	# 会真正同时施压，同时仍保持同一路线内的敌人顺序。
	var events: Array[Dictionary] = []
	var enemy_level: int = int(wave.get("enemy_level", battle_state.current_level_enemy_avg()))
	var stream_order: int = 0
	for spawn in wave.get("spawns", []):
		var enemy_id: String = str(spawn.get("enemy", "scout"))
		var count: int = maxi(0, int(spawn.get("count", 0)))
		var interval: float = maxf(0.01, float(spawn.get("interval", 0.8)))
		var path_id: String = str(spawn.get("path", "A"))
		# 同一路线的多个 spawn 段应当接续，而不是互相覆盖。
		var path_elapsed: float = 0.0
		for existing in events:
			if str(existing.get("path", "")) == path_id:
				path_elapsed = maxf(path_elapsed, float(existing.get("at", 0.0)) + interval)
		for i in count:
			events.append({
				"at": path_elapsed + float(i) * interval,
				"order": stream_order,
				"enemy": enemy_id,
				"path": path_id,
				"enemy_level": enemy_level,
			})
		stream_order += 1
	events.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var at_a: float = float(a.get("at", 0.0))
		var at_b: float = float(b.get("at", 0.0))
		if is_equal_approx(at_a, at_b):
			return int(a.get("order", 0)) < int(b.get("order", 0))
		return at_a < at_b
	)

	var elapsed: float = 0.0
	for event in events:
		var wait_time: float = maxf(0.0, float(event.get("at", 0.0)) - elapsed)
		if wait_time > 0.0:
			await get_tree().create_timer(wait_time).timeout
		elapsed = float(event.get("at", elapsed))
		if battle_state == null or not is_instance_valid(self):
			return
		if battle_state.is_paused:
			await _wait_unpaused()
		var cap: int = int(GameData.config.get("max_enemies_on_screen", 50))
		while living_enemy_count() >= cap:
			await get_tree().process_frame
			if battle_state == null or not is_instance_valid(self):
				return
			if battle_state.is_paused:
				await _wait_unpaused()
		_enemies_alive += 1
		spawn_enemy.emit(
			str(event.get("enemy", "scout")),
			str(event.get("path", "A")),
			int(event.get("enemy_level", enemy_level)),
		)
	_spawning = false
	_spawn_complete = true
	_try_clear_wave()


func _wait_unpaused() -> void:
	while battle_state.is_paused:
		await get_tree().process_frame


func notify_enemy_spawned() -> void:
	_enemies_alive += 1


func notify_enemy_removed(killed: bool = true, enemy_id: String = "", gold: int = -1) -> void:
	_enemies_alive = max(_enemies_alive - 1, 0)
	if killed and battle_state != null:
		battle_state.on_enemy_killed(enemy_id, gold)
	# 等 queue_free 生效后再检查，避免把正在死亡的怪算进场上
	call_deferred("_try_clear_wave")


func living_enemy_count() -> int:
	if not is_inside_tree():
		return maxi(_enemies_alive, 0)
	var n := 0
	for e in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(e) and not e.is_queued_for_deletion():
			n += 1
	return n


func _try_clear_wave() -> void:
	if _level_finished or _clearing or _spawning or not _spawn_complete:
		return
	var live := living_enemy_count()
	# 场上已空时校正计数，防止计数器卡死导致永不结算
	if live == 0:
		_enemies_alive = 0
	if _enemies_alive > 0 or live > 0:
		return
	_clearing = true
	_spawn_complete = false
	_on_wave_cleared()


func _on_wave_cleared() -> void:
	var waves := get_waves()
	var idx: int = battle_state.current_wave - 1
	if idx >= 0 and idx < waves.size():
		battle_state.add_wave_rewards(waves[idx])
	wave_cleared.emit(battle_state.current_wave)
	if battle_state.current_wave >= waves.size():
		_finish_level_if_clear()
	else:
		var wait: float = float(GameData.config.get("wave_interval_seconds", 8))
		await get_tree().create_timer(wait).timeout
		_clearing = false
		start_next_wave()


func _finish_level_if_clear() -> void:
	if _level_finished:
		return
	# 再等一帧，避免最后一只怪刚 queue_free 时误判场上已空
	call_deferred("_confirm_level_clear")


func _confirm_level_clear() -> void:
	if _level_finished:
		return
	if _spawning or living_enemy_count() > 0 or _enemies_alive > 0:
		_clearing = false
		_spawn_complete = true
		return
	_level_finished = true
	all_waves_cleared.emit()
