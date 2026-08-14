class_name CombatQuery
extends RefCounted

## 每帧只扫一次 group，避免每座塔各分配一份敌人/塔列表。

static var enemies: Array = []
static var towers: Array = []
static var _frame: int = -1


static func sync(tree: SceneTree) -> void:
	if tree == null:
		return
	var f := Engine.get_process_frames()
	if f == _frame:
		return
	_frame = f
	enemies = tree.get_nodes_in_group("enemies")
	towers = tree.get_nodes_in_group("towers")
