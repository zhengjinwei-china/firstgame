extends RefCounted

## 原贴图网格蒙皮：顶点跟着迈步/振翅走，UV 不改，避免切割缝。不另画肢体。

const SPRITE_FORWARD := -PI / 2.0
## 48px 怪 ≈ 4px/格。原先 32 是 1.5px/格，每帧重建 1089 顶点会卡。
const GRID := 12

static var _deform_cache: Dictionary = {}
static var _uvs: PackedVector2Array = PackedVector2Array()
static var _idx: PackedInt32Array = PackedInt32Array()
static var _local: PackedVector2Array = PackedVector2Array()
static var _grids_ready := false


static func kind(enemy_id: String, is_flying: bool) -> String:
	if enemy_id in ["boss", "boss_warden", "boss_siren", "boss_colossus", "boss_swarmcore", "boss_singularity"]:
		return "octopod"
	if is_flying:
		if enemy_id == "phase_wisp":
			return "moth"
		if enemy_id == "sunskipper":
			return "hornet"
		if enemy_id == "null_drone":
			return "hover"
		if enemy_id == "bomber":
			return "hover"
		if enemy_id == "moth":
			return "moth"
		return "hornet"
	if enemy_id == "boss":
		return "octopod"
	if enemy_id == "skitter":
		return "hex_fast"
	if enemy_id == "volt_mite":
		return "hex_fast"
	if enemy_id == "scout":
		return "hex_scout"
	if enemy_id in ["armor", "bulwark", "razorback", "siege_crawler", "repair_beetle"]:
		return "hex_heavy"
	return "hex_mid"


static func phase_speed(k: String, move_px: float) -> float:
	match k:
		"hex_fast":
			return 18.5 + move_px * 0.04
		"hex_scout":
			return 15.5 + move_px * 0.035
		"hex_heavy":
			return 7.0 + move_px * 0.02
		"octopod":
			return 7.4 + move_px * 0.02
		"hex_mid":
			return 11.0 + move_px * 0.03
		"hornet":
			return 48.0
		"moth":
			return 26.0
		"hover":
			return 16.0
		_:
			return 10.0


static func sprite_size(enemy_id: String) -> float:
	var s := 48.0
	if enemy_id == "boss":
		s *= 1.55
	elif enemy_id in ["boss_warden", "boss_siren", "boss_colossus", "boss_swarmcore", "boss_singularity"]:
		s *= 1.55
	elif enemy_id in ["scout", "skitter"]:
		s *= 0.92
	elif enemy_id in ["bulwark", "siege_crawler"]:
		s *= 1.06
	elif enemy_id in ["razorback", "crystal_guard", "repair_beetle", "mirror_hydra"]:
		s *= 1.02
	return s


static func mode_id(k: String) -> int:
	match k:
		"octopod":
			return 1
		"hornet":
			return 2
		"moth":
			return 3
		"hover":
			return 4
		_:
			return 0


static func deform(k: String) -> Dictionary:
	var cached: Variant = _deform_cache.get(k)
	if cached is Dictionary:
		return cached
	var d := _deform_make(k)
	_deform_cache[k] = d
	return d


static func _deform_make(k: String) -> Dictionary:
	# 贴图朝下：头/眼在 +Y。side_mask / head_* 把脸和甲壳钉死，只动两侧腿。
	match k:
		"hex_fast":
			return {body_radius = 0.32, stride_amt = 0.085, lift_amt = 0.08, duty = 0.55, leg_count = 6.0, side_mask = 0.16, head_y = 0.04, head_half_x = 0.20, y_span = 0.26}
		"hex_scout":
			return {body_radius = 0.32, stride_amt = 0.078, lift_amt = 0.07, duty = 0.58, leg_count = 6.0, side_mask = 0.16, head_y = 0.04, head_half_x = 0.18, y_span = 0.24}
		"hex_heavy":
			return {body_radius = 0.34, stride_amt = 0.058, lift_amt = 0.06, duty = 0.64, leg_count = 6.0, side_mask = 0.17, head_y = 0.02, head_half_x = 0.18, y_span = 0.26}
		"hex_mid":
			return {body_radius = 0.33, stride_amt = 0.070, lift_amt = 0.07, duty = 0.58, leg_count = 6.0, side_mask = 0.16, head_y = 0.04, head_half_x = 0.18, y_span = 0.24}
		"octopod":
			return {body_radius = 0.30, stride_amt = 0.068, lift_amt = 0.07, duty = 0.60, leg_count = 8.0, side_mask = 0.16, head_y = 0.00, head_half_x = 0.18, y_span = 0.28}
		"hornet":
			return {body_radius = 0.22, stride_amt = 0.0, lift_amt = 0.0, duty = 0.36, leg_count = 0.0, wing_root_x = 0.145, wing_root_y = -0.04}
		"moth":
			return {body_radius = 0.18, stride_amt = 0.0, lift_amt = 0.0, duty = 0.36, leg_count = 0.0, wing_root_x = 0.12, wing_root_y = -0.03}
		"hover":
			return {body_radius = 0.20, stride_amt = 0.0, lift_amt = 0.0, duty = 0.5, leg_count = 0.0}
		_:
			return {body_radius = 0.33, stride_amt = 0.050, lift_amt = 0.06, duty = 0.58, leg_count = 6.0, side_mask = 0.16, head_y = 0.04, head_half_x = 0.18, y_span = 0.24}


static func _smooth(u: float) -> float:
	var x := clampf(u, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


static func warp_local(p: Vector2, k: String, phase: float) -> Vector2:
	return _warp(p, deform(k), mode_id(k), phase)


static func _warp(p: Vector2, d: Dictionary, mode: int, phase: float) -> Vector2:
	if mode == 2 or mode == 3:
		var side := -1.0 if p.x < 0.0 else 1.0
		return _warp_wing_fwd(p, d, phase, side)
	if mode == 4:
		return _warp_hover_fwd(p, phase)
	return _warp_walk_fwd(p, d, phase)


static func _warp_walk_fwd(p: Vector2, d: Dictionary, phase: float) -> Vector2:
	# 左右分带三脚架：只蹬两侧腿。头在 +Y，甲壳和脸不跟腿走。
	var body_r := float(d.get("body_radius", 0.32))
	var stride := float(d.get("stride_amt", 0.05))
	var lift := float(d.get("lift_amt", 0.06))
	var duty := float(d.get("duty", 0.58))
	var n := maxf(float(d.get("leg_count", 6.0)), 2.0)
	var side_mask := float(d.get("side_mask", 0.16))
	var head_y := float(d.get("head_y", 0.04))
	var head_hx := float(d.get("head_half_x", 0.18))
	var y_span := float(d.get("y_span", 0.24))
	var r := p.length()
	var w := smoothstep(body_r * 0.92, body_r + 0.14, r)
	w *= smoothstep(side_mask, side_mask + 0.10, absf(p.x))
	var head_m := (1.0 - smoothstep(head_hx, head_hx + 0.10, absf(p.x))) * smoothstep(head_y, head_y + 0.10, p.y)
	w *= 1.0 - head_m
	if w <= 0.001:
		return p
	var bands := maxf(n * 0.5, 2.0)
	var u := clampf((p.y + y_span) / maxf(y_span * 2.0, 0.001), 0.0, 0.999)
	var band := floorf(u * bands)
	var frac := fposmod(u * bands, 1.0)
	w *= 1.0 - smoothstep(0.38, 0.50, absf(frac - 0.5))
	if w <= 0.001:
		return p
	var side := 0.0 if p.x < 0.0 else 1.0
	var group := fmod(band + side, 2.0)
	var t := wrapf(phase / TAU + group * 0.5, 0.0, 1.0)
	var step := 0.0
	var tuck := 0.0
	if t < duty:
		var u_st: float = t / maxf(duty, 0.001)
		step = lerpf(-stride, stride, u_st)
	else:
		var u_sw := _smooth((t - duty) / maxf(1.0 - duty, 0.001))
		step = lerpf(stride, -stride, u_sw)
		tuck = lift * sin(u_sw * PI)
	var o := p
	o.y += step * w
	o.x *= 1.0 - tuck * w * 0.45
	return o


static func _warp_wing_fwd(p: Vector2, d: Dictionary, phase: float, side: float) -> Vector2:
	var body_r := float(d.get("body_radius", 0.2))
	var root := Vector2(float(d.get("wing_root_x", 0.13)) * side, float(d.get("wing_root_y", -0.03)))
	var rel := p - root
	var wing_m := smoothstep(0.06, 0.14, rel.x * side)
	wing_m *= 1.0 - smoothstep(0.26, 0.46, absf(p.y))
	wing_m *= smoothstep(body_r * 0.55, body_r + 0.06, absf(p.x))
	if wing_m <= 0.001:
		return p
	var wp := wrapf(phase / TAU + (0.0 if side < 0.0 else 0.016), 0.0, 1.0)
	var down := 0.36
	var a := 0.0
	if wp < down:
		a = lerpf(0.62, -0.50, _smooth(wp / down))
	else:
		a = lerpf(-0.50, 0.62, _smooth((wp - down) / (1.0 - down)))
	var openv := maxf(absf(cos(a)), 0.18)
	rel.x *= lerpf(0.20, 1.0, openv)
	rel.y *= lerpf(0.70, 1.0, openv)
	rel = rel.rotated(a * 0.16 * side)
	return p.lerp(root + rel, wing_m)


static func _warp_hover_fwd(p: Vector2, phase: float) -> Vector2:
	var rear := smoothstep(0.06, 0.20, p.y)
	var pulse := 0.80 + 0.20 * absf(sin(phase * 1.7))
	var o := p
	o.y = lerpf(p.y, 0.06 + (p.y - 0.06) * pulse, rear)
	return o


static func _ensure_grid() -> void:
	if _grids_ready:
		return
	_grids_ready = true
	var n := GRID + 1
	_uvs = PackedVector2Array()
	_local = PackedVector2Array()
	_uvs.resize(n * n)
	_local.resize(n * n)
	var i := 0
	for y in n:
		for x in n:
			var uv := Vector2(float(x) / float(GRID), float(y) / float(GRID))
			_uvs[i] = uv
			_local[i] = uv - Vector2(0.5, 0.5)
			i += 1
	_idx = PackedInt32Array()
	var row := n
	for y in GRID:
		for x in GRID:
			var vi := y * row + x
			_idx.append(vi)
			_idx.append(vi + 1)
			_idx.append(vi + row)
			_idx.append(vi + 1)
			_idx.append(vi + row + 1)
			_idx.append(vi + row)


static func grid_uvs_regular() -> PackedVector2Array:
	_ensure_grid()
	return _uvs


static func grid_indices() -> PackedInt32Array:
	_ensure_grid()
	return _idx


static func grid_verts_skinned(size: float, k: String, phase: float) -> PackedVector2Array:
	return grid_verts_skinned_into(PackedVector2Array(), size, k, phase)


static func grid_verts_skinned_into(verts: PackedVector2Array, size: float, k: String, phase: float) -> PackedVector2Array:
	_ensure_grid()
	var n := _local.size()
	if verts.size() != n:
		verts.resize(n)
	var d := deform(k)
	var mode := mode_id(k)
	for i in n:
		verts[i] = _warp(_local[i], d, mode, phase) * size
	return verts


static func foot_travel_px(k: String, size: float) -> float:
	var p := Vector2(0.42, 0.0)
	var a := warp_local(p, k, 0.0)
	var b := warp_local(p, k, 2.2)
	return a.distance_to(b) * size


static func body_height(k: String, phase: float) -> float:
	if k == "hornet":
		return 0.78 + 0.22 * maxf(0.0, -sin(phase))
	if k == "moth":
		return 0.72 + 0.28 * maxf(0.0, -sin(phase))
	if k == "hover":
		return 0.82 + 0.18 * sin(phase * 0.55)
	var plant := absf(sin(phase))
	if k == "hex_heavy" or k == "octopod":
		return 1.0 - 0.22 * plant
	if k == "hex_fast":
		return 1.0 - 0.10 * plant
	return 1.0 - 0.14 * plant


static func walk_roll(k: String, phase: float) -> float:
	var amp := 0.016
	match k:
		"hex_fast":
			amp = 0.018
		"hex_scout":
			amp = 0.016
		"hex_heavy":
			amp = 0.010
		"octopod":
			amp = 0.006
		_:
			amp = 0.014
	return sin(phase) * amp


static func body_origin(k: String, phase: float, height: float, is_flying: bool) -> Vector2:
	if not is_flying:
		return Vector2(sin(phase) * 0.12, (1.0 - height) * 0.7)
	var lift := -height * 1.6
	if k == "hover":
		return Vector2(sin(phase * 0.5) * 0.5, lift + sin(phase * 0.7) * 0.7)
	var thorax := sin(phase) * (0.45 if k == "hornet" else 0.7)
	return Vector2(thorax * 0.12, lift + thorax * 0.18)


static func body_rotation(facing: float, roll: float) -> float:
	return facing - SPRITE_FORWARD + roll
