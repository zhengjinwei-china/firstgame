class_name MapLayout
extends RefCounted

## 竖屏战场布局：8×10 格（0–8 可造塔，第 9 行出怪口），80px/格

const DESIGN_SIZE := Vector2(640, 1136)
const CELL := 80
const GRID_COLS := 8
const GRID_ROWS := 10
const BUILD_ROWS := 9
const GRID_ORIGIN := Vector2(0, 136)  # 设计坐标原点。长屏垂直偏移在 battle_scene._map_shift，不要改这个 Y。


static func map_bottom_y() -> float:
	return GRID_ORIGIN.y + GRID_ROWS * CELL


static func build_area_bottom_y() -> float:
	return GRID_ORIGIN.y + BUILD_ROWS * CELL


static func min_dock_top_y() -> float:
	# 绿门贴图 + 路径标签的底部留白，建造栏必须在这之下
	return cell_center(Vector2i(4, 9)).y + 52.0


static func bottom_ui_top_y() -> float:
	return min_dock_top_y()


static func grid_to_world(gx: float, gy: float) -> Vector2:
	return GRID_ORIGIN + Vector2(gx * CELL, gy * CELL)


static func cell_center(cell: Vector2i) -> Vector2:
	return grid_to_world(float(cell.x) + 0.5, float(cell.y) + 0.5)


static func world_to_cell(world_pos: Vector2) -> Vector2i:
	var local := world_pos - GRID_ORIGIN
	return Vector2i(
		clampi(floori(local.x / CELL), 0, GRID_COLS - 1),
		clampi(floori(local.y / CELL), 0, GRID_ROWS - 1),
	)


static func waypoint_to_cell(wp: Array) -> Vector2i:
	var cx := int(floor(float(wp[0]) + 0.001))
	var cy := int(floor(float(wp[1]) + 0.001))
	return Vector2i(clampi(cx, 0, GRID_COLS - 1), clampi(cy, 0, GRID_ROWS - 1))


static func waypoint_to_world_center(wp: Array) -> Vector2:
	return cell_center(waypoint_to_cell(wp))


## 将对角跳点拆成「先横后竖」的 90° 折线
static func orthogonalize_cells(cells: Array) -> Array:
	if cells.is_empty():
		return []
	var out: Array = [cells[0]]
	for i in range(1, cells.size()):
		var cur: Vector2i = out[out.size() - 1]
		var nxt: Vector2i = cells[i]
		if cur == nxt:
			continue
		if cur.x != nxt.x and cur.y != nxt.y:
			var mid := Vector2i(nxt.x, cur.y)
			if mid != cur:
				out.append(mid)
			if nxt != mid:
				out.append(nxt)
		else:
			out.append(nxt)
	return out


static func waypoints_to_points(waypoints: Array) -> PackedVector2Array:
	var cells: Array = []
	for wp in waypoints:
		if wp is Array and wp.size() >= 2:
			cells.append(waypoint_to_cell(wp))
	cells = orthogonalize_cells(cells)
	var out := PackedVector2Array()
	for c in cells:
		out.append(cell_center(c))
	return out


static func path_def_to_points(path_def: Dictionary) -> PackedVector2Array:
	if path_def.has("waypoints"):
		return waypoints_to_points(path_def.get("waypoints", []))
	if path_def.has("points"):
		var legacy := PackedVector2Array()
		for p in path_def.get("points", []):
			if p is Array and p.size() >= 2:
				legacy.append(Vector2(float(p[0]), float(p[1])))
		return legacy
	return PackedVector2Array()


static func get_base_position(paths: Dictionary) -> Vector2:
	if paths.has("A"):
		var pts := path_def_to_points(paths["A"])
		if not pts.is_empty():
			return pts[pts.size() - 1]
	return cell_center(Vector2i(3, 0))


static func get_spawn_position(paths: Dictionary, path_id: String) -> Vector2:
	if paths.has(path_id):
		var pts := path_def_to_points(paths[path_id])
		if not pts.is_empty():
			return pts[0]
	return cell_center(Vector2i(0, 9))


static func cell_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


static func collect_path_cells(paths: Dictionary) -> Dictionary:
	var cells: Dictionary = {}
	for path_id in paths:
		var def: Dictionary = paths[path_id]
		if int(def.get("from_wave", 99)) >= 99:
			continue
		var pts := path_def_to_points(def)
		if pts.size() < 2:
			continue
		for i in range(pts.size() - 1):
			var a := world_to_cell(pts[i])
			var b := world_to_cell(pts[i + 1])
			_raster_ortho(a, b, cells)
	return cells


static func _raster_ortho(a: Vector2i, b: Vector2i, cells: Dictionary) -> void:
	# 仅正交步进，绝不斜穿格
	var x := a.x
	var y := a.y
	cells[cell_key(Vector2i(x, y))] = true
	while x != b.x:
		x += 1 if b.x > x else -1
		cells[cell_key(Vector2i(x, y))] = true
	while y != b.y:
		y += 1 if b.y > y else -1
		cells[cell_key(Vector2i(x, y))] = true
