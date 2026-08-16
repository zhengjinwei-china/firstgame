extends Node2D

## Style B 地图：对齐参考图的柔光能量路径（投射在金属地砖上）

const DESIGN_SIZE := Vector2(640, 1136)

@export var grid_origin: Vector2 = MapLayout.GRID_ORIGIN
@export var grid_cols: int = MapLayout.GRID_COLS
@export var grid_rows: int = MapLayout.GRID_ROWS
@export var cell_size: int = MapLayout.CELL

var _path_defs: Dictionary = {}
var _path_cells: Dictionary = {}
var _spawns: Array = []
var _base_pos: Vector2 = Vector2.ZERO
var _anim_time: float = 0.0
var _prep_mode: bool = true
var _active_path_ids: Array = []
var _path_lines: Array = []
var _chevrons: Array[Sprite2D] = []
var _marker_nodes: Array[Sprite2D] = []
var _paths_built_for: String = ""
var _static_floor


class StaticFloor extends Node2D:
	var grid_origin: Vector2 = MapLayout.GRID_ORIGIN
	var grid_cols: int = MapLayout.GRID_COLS
	var grid_rows: int = MapLayout.GRID_ROWS
	var cell_size: int = MapLayout.CELL
	var path_cells: Dictionary = {}

	func sync_visuals() -> void:
		for child in get_children():
			child.free()
		var bg := Sprite2D.new()
		bg.texture = GameArt.map_tex("bg_battle")
		bg.position = MapLayout.DESIGN_SIZE * 0.5
		bg.scale = Vector2(MapLayout.DESIGN_SIZE.x / 1024.0, MapLayout.DESIGN_SIZE.y / 1536.0)
		bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(bg)
		var header := Sprite2D.new()
		header.texture = GameArt.vfx_tex("map_header_dim")
		header.position = Vector2(MapLayout.DESIGN_SIZE.x * 0.5, grid_origin.y * 0.5)
		add_child(header)
		var deck := Sprite2D.new()
		deck.texture = GameArt.vfx_tex("map_deck")
		deck.position = grid_origin + Vector2(grid_cols * cell_size, grid_rows * cell_size) * 0.5
		add_child(deck)
		for x in grid_cols:
			for y in grid_rows:
				var tile := Sprite2D.new()
				tile.texture = GameArt.map_tex("tile_path" if path_cells.has(MapLayout.cell_key(Vector2i(x, y))) else "tile_build")
				tile.position = grid_origin + Vector2((x + 0.5) * cell_size, (y + 0.5) * cell_size)
				tile.scale = Vector2(cell_size / 128.0, cell_size / 128.0)
				tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				add_child(tile)
		var grid := Sprite2D.new()
		grid.texture = GameArt.vfx_tex("map_grid")
		grid.position = grid_origin + Vector2(grid_cols * cell_size, grid_rows * cell_size) * 0.5
		add_child(grid)


func _ready() -> void:
	_static_floor = StaticFloor.new()
	_static_floor.name = "StaticFloor"
	_static_floor.z_index = -1
	add_child(_static_floor)
	_sync_static_floor()
	set_process(true)


func setup(
	path_cells: Dictionary,
	spawns: Array,
	base_pos: Vector2,
	path_defs: Dictionary = {},
	active_path_ids: Array = [],
	prep_mode: bool = true,
) -> void:
	grid_origin = MapLayout.GRID_ORIGIN
	grid_cols = MapLayout.GRID_COLS
	grid_rows = MapLayout.GRID_ROWS
	cell_size = MapLayout.CELL
	_path_cells = path_cells
	_spawns = spawns
	_base_pos = base_pos
	_path_defs = path_defs
	_active_path_ids = active_path_ids
	_prep_mode = prep_mode
	var key := ",".join(_path_defs.keys())
	if key != _paths_built_for or _path_lines.is_empty():
		_build_line2d_paths()
		_paths_built_for = key
	else:
		_update_line_visibility()
	_sync_static_floor()
	_rebuild_chevrons()
	_rebuild_markers()


func set_prep_mode(enabled: bool) -> void:
	_prep_mode = enabled
	_update_line_visibility()
	_rebuild_chevrons()


func _process(delta: float) -> void:
	_anim_time += delta
	_update_chevrons()
	_update_markers()


func _clear_path_lines() -> void:
	# 必须立刻 free：queue_free 会在同帧叠加旧线，路径越刷越亮
	var doomed: Array = []
	for item in _path_lines:
		for n in item.get("nodes", []):
			if is_instance_valid(n):
				doomed.append(n)
	_path_lines.clear()
	for child in get_children():
		if str(child.name).begins_with("PathLine") and is_instance_valid(child) and child not in doomed:
			doomed.append(child)
	for n in doomed:
		if is_instance_valid(n):
			n.free()


func _build_line2d_paths() -> void:
	_clear_path_lines()

	# 只留两层：外晕 + 主体。多路径交汇时层数少，不易叠爆
	for path_id in ["A", "B", "C"]:
		if not _path_defs.has(path_id):
			continue
		var pts := _get_path_points(path_id)
		if pts.size() < 2:
			continue

		var nodes: Array = []
		nodes.append(_make_path_line(
			"PathLineHalo_%s" % path_id, pts, 34.0,
			Color(1.0, 0.55, 0.16, 0.10), 1
		))
		nodes.append(_make_path_line(
			"PathLineBody_%s" % path_id, pts, 20.0,
			Color(1.0, 0.68, 0.22, 0.22), 2
		))
		_path_lines.append({"id": path_id, "nodes": nodes})
	_update_line_visibility()


func _make_path_line(line_name: String, pts: PackedVector2Array, width: float, color: Color, z: int) -> Line2D:
	var line := Line2D.new()
	line.name = line_name
	line.points = pts
	line.width = width
	line.default_color = color
	line.antialiased = true
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.texture = GameArt.map_tex("path_conduit")
	line.texture_mode = Line2D.LINE_TEXTURE_TILE
	line.z_index = z
	# 不用加法混色，避免交汇处越叠越白
	line.modulate = Color(1, 1, 1, 1)
	add_child(line)
	return line


func _update_line_visibility() -> void:
	for item in _path_lines:
		var path_id: String = item.id
		var show: bool = _active_path_ids.has(path_id)
		# 预备阶段未激活路径更淡；交汇时靠透明度控制，不再叠多层高亮
		var a := 1.0 if show else (0.35 if _prep_mode else 0.12)
		for n in item.nodes:
			if not is_instance_valid(n):
				continue
			n.visible = show or _prep_mode
			n.modulate = Color(1, 1, 1, a)


func _get_path_points(path_id: String) -> PackedVector2Array:
	if not _path_defs.has(path_id):
		return PackedVector2Array()
	return MapLayout.path_def_to_points(_path_defs[path_id])


func _sync_static_floor() -> void:
	if _static_floor == null:
		return
	_static_floor.grid_origin = grid_origin
	_static_floor.grid_cols = grid_cols
	_static_floor.grid_rows = grid_rows
	_static_floor.cell_size = cell_size
	_static_floor.path_cells = _path_cells
	_static_floor.sync_visuals()


func _rebuild_chevrons() -> void:
	for node in _chevrons:
		if is_instance_valid(node):
			node.free()
	_chevrons.clear()
	for path_id in ["A", "B", "C"]:
		if not _path_defs.has(path_id):
			continue
		var points := _get_path_points(path_id)
		if points.size() < 2:
			continue
		var total := 0.0
		var seg_lens: Array = []
		for i in range(points.size() - 1):
			var d := points[i].distance_to(points[i + 1])
			seg_lens.append(d)
			total += d
		if total <= 0.0:
			continue
		var spacing := 64.0
		var dist := 0.0
		while dist < total:
			var pos := _point_at_distance(points, seg_lens, dist)
			var dir := _dir_at_distance(points, seg_lens, dist)
			var chevron := Sprite2D.new()
			chevron.texture = GameArt.vfx_tex("chevron")
			chevron.position = pos
			chevron.rotation = dir.angle()
			chevron.z_index = 3
			chevron.set_meta("path_id", path_id)
			add_child(chevron)
			_chevrons.append(chevron)
			dist += spacing


func _update_chevrons() -> void:
	for chevron in _chevrons:
		if not is_instance_valid(chevron):
			continue
		var path_id := str(chevron.get_meta("path_id", ""))
		var active := _active_path_ids.has(path_id)
		chevron.modulate = Color(1, 1, 1, 0.34 if active else (0.12 if _prep_mode else 0.0))


func _rebuild_markers() -> void:
	for node in _marker_nodes:
		if is_instance_valid(node):
			node.free()
	_marker_nodes.clear()
	if _base_pos != Vector2.ZERO:
		var base := Sprite2D.new()
		base.texture = GameArt.map_tex("marker_base")
		base.position = _base_pos
		base.z_index = 4
		base.set_meta("marker_kind", "base")
		add_child(base)
		_marker_nodes.append(base)
	for sp in _spawns:
		var spawn := Sprite2D.new()
		spawn.texture = GameArt.map_tex("marker_spawn")
		spawn.position = sp.get("pos", Vector2.ZERO)
		spawn.z_index = 4
		spawn.set_meta("marker_kind", "spawn")
		spawn.set_meta("path_id", str(sp.get("id", "?")))
		spawn.set_meta("active", bool(sp.get("active", true)))
		add_child(spawn)
		_marker_nodes.append(spawn)


func _update_markers() -> void:
	for marker in _marker_nodes:
		if not is_instance_valid(marker):
			continue
		var kind := str(marker.get_meta("marker_kind", ""))
		var pulse := 0.92 + 0.08 * sin(_anim_time * (4.0 if kind == "base" else 5.0))
		marker.scale = Vector2.ONE * pulse * (0.16 if kind == "base" else 0.14)
		if kind == "spawn":
			marker.modulate = Color(1, 1, 1, 1.0 if bool(marker.get_meta("active", true)) else 0.5)


func _point_at_distance(points: PackedVector2Array, seg_lens: Array, dist: float) -> Vector2:
	var acc := 0.0
	for i in seg_lens.size():
		var seg: float = seg_lens[i]
		if acc + seg >= dist:
			var t := (dist - acc) / seg if seg > 0.0 else 0.0
			return points[i].lerp(points[i + 1], t)
		acc += seg
	return points[points.size() - 1]


func _dir_at_distance(points: PackedVector2Array, seg_lens: Array, dist: float) -> Vector2:
	var acc := 0.0
	for i in seg_lens.size():
		var seg: float = seg_lens[i]
		if acc + seg >= dist:
			var d := points[i + 1] - points[i]
			return d.normalized() if d.length_squared() > 0.0001 else Vector2.DOWN
		acc += seg
	var last := points[points.size() - 1] - points[points.size() - 2]
	return last.normalized() if last.length_squared() > 0.0001 else Vector2.DOWN
