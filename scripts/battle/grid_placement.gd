class_name GridPlacement
extends RefCounted

## 造塔格：全图减去固定路线格。

var occupied: Dictionary = {}  # "x,y" -> tower ref
var buildable_cells: Dictionary = {}  # "x,y" -> true


func setup_buildable(cols: int, rows: int, path_cells: Dictionary) -> void:
	buildable_cells.clear()
	for x in cols:
		for y in rows:
			var cell := Vector2i(x, y)
			var key := _cell_key(cell)
			if path_cells.has(key):
				continue
			buildable_cells[key] = true


func _cell_key(cell: Vector2i) -> String:
	return MapLayout.cell_key(cell)


func world_to_cell(world_pos: Vector2, origin: Vector2) -> Vector2i:
	var local := world_pos - origin
	return Vector2i(floori(local.x / MapLayout.CELL), floori(local.y / MapLayout.CELL))


func cell_to_world(cell: Vector2i, origin: Vector2) -> Vector2:
	return origin + Vector2(cell.x * MapLayout.CELL + MapLayout.CELL * 0.5, cell.y * MapLayout.CELL + MapLayout.CELL * 0.5)


func is_in_grid(cell: Vector2i) -> bool:
	return buildable_cells.has(_cell_key(cell))


func can_build(cell: Vector2i) -> bool:
	return is_in_grid(cell) and not occupied.has(_cell_key(cell))


func place(cell: Vector2i, tower_ref) -> bool:
	if not can_build(cell):
		return false
	occupied[_cell_key(cell)] = tower_ref
	return true


func remove(cell: Vector2i) -> void:
	occupied.erase(_cell_key(cell))


func get_tower_at(cell: Vector2i):
	return occupied.get(_cell_key(cell), null)
