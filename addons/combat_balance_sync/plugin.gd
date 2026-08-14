@tool
extends EditorPlugin

const XLSX_PATH := "res://data/combat_balance.xlsx"
const JSON_PATH := "res://data/combat_balance.json"
const LEVELS_PATH := "res://data/levels.json"

var _last_mtime: int = 0
var _syncing: bool = false
var _debounce_left: float = 0.0


func _enter_tree() -> void:
	_last_mtime = _xlsx_mtime()
	set_process(true)
	print("[平衡表] 已启用 Excel 自动同步（含关卡波次），编辑 data/combat_balance.xlsx 即可")


func _exit_tree() -> void:
	set_process(false)


func _process(delta: float) -> void:
	if _syncing:
		return
	var mtime := _xlsx_mtime()
	if mtime <= 0:
		return
	if mtime != _last_mtime:
		_debounce_left = 0.6
		_last_mtime = mtime
		return
	if _debounce_left > 0.0:
		_debounce_left -= delta
		if _debounce_left <= 0.0:
			_run_sync()


func _xlsx_mtime() -> int:
	if not FileAccess.file_exists(XLSX_PATH):
		return 0
	return FileAccess.get_modified_time(XLSX_PATH)


func _run_sync() -> void:
	if _syncing or not FileAccess.file_exists(XLSX_PATH):
		return
	_syncing = true

	var project_root := ProjectSettings.globalize_path("res://")
	var script_path := project_root.path_join("tools/sync_combat_balance.py")
	var output: Array = []
	var exit_code := OS.execute("python3", [script_path], output, true)

	if exit_code != 0:
		push_error("[平衡表] 同步失败，请确认已安装 openpyxl: pip3 install -r tools/requirements.txt")
		for line in output:
			push_error(str(line))
		_syncing = false
		return

	EditorInterface.get_resource_filesystem().update_file(JSON_PATH)
	EditorInterface.get_resource_filesystem().update_file(LEVELS_PATH)
	var game_data := get_tree().root.get_node_or_null("GameData")
	if game_data:
		if game_data.has_method("reload_combat_balance"):
			game_data.reload_combat_balance()
		if game_data.has_method("reload_levels"):
			game_data.reload_levels()

	print("[平衡表] Excel 已同步 → combat_balance.json + levels.json")
	_syncing = false
