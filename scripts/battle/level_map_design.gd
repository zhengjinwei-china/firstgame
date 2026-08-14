class_name LevelMapDesign
extends RefCounted

## 关卡路径预处理：去掉占位假路径；套上噩梦布局。


static func apply_nightmare(level: Dictionary) -> Dictionary:
	var out := level.duplicate(true)
	var nm: Variant = out.get("nightmare", {})
	if typeof(nm) != TYPE_DICTIONARY or (nm as Dictionary).is_empty():
		out.erase("nightmare")
		return out
	var bag: Dictionary = nm
	if bag.has("paths"):
		out["paths"] = (bag["paths"] as Dictionary).duplicate(true)
	if bag.has("waves"):
		out["waves"] = (bag["waves"] as Array).duplicate(true)
	for key in ["hp_scale", "energy_start", "enemy_avg_level"]:
		if bag.has(key):
			out[key] = bag[key]
	for wave in out.get("waves", []):
		if typeof(wave) != TYPE_DICTIONARY:
			continue
		var total := 0
		for sp in wave.get("spawns", []):
			total += int(sp.get("count", 0))
		wave["monster_count"] = total
		if not wave.has("enemy_level"):
			wave["enemy_level"] = int(out.get("enemy_avg_level", 1))
	out.erase("nightmare")
	return out


static func finalize_level(level: Dictionary) -> Dictionary:
	var prepared := level.duplicate(true)
	var paths: Dictionary = prepared.get("paths", {})
	for pid in ["B", "C"]:
		if paths.has(pid) and int(paths[pid].get("from_wave", 99)) >= 99:
			paths.erase(pid)
	prepared["paths"] = _normalize_path_endpoints(paths)
	prepared.erase("blocked")
	return prepared


static func _normalize_path_endpoints(paths: Dictionary) -> Dictionary:
	if not paths.has("A"):
		return paths
	var a_wps: Array = paths["A"].get("waypoints", [])
	if a_wps.is_empty():
		return paths
	var base_end: Array = (a_wps[-1] as Array).duplicate()
	for pid in paths:
		var wps: Array = paths[pid].get("waypoints", [])
		if wps.is_empty():
			continue
		wps[wps.size() - 1] = base_end.duplicate()
	return paths


static func get_prep_path_ids(level: Dictionary) -> Array:
	var ids: Array = []
	for pid in ["A", "B", "C"]:
		if not level.get("paths", {}).has(pid):
			continue
		if int(level["paths"][pid].get("from_wave", 99)) < 99:
			ids.append(pid)
	return ids
