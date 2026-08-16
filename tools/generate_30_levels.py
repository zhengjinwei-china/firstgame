#!/usr/bin/env python3
"""生成 30 关 + 数值推演报告。

目标：
- 第 1 关教学：无科技也能轻松过
- 第 2 关起整体加难
- 每章第 5 关 Boss（5/10/15/20/25/30）：不点科技必败；带着过关合金点出的科技可过。Boss 漏进终点即失败，不计星。
- 满科技：全程可打，后期仍吃力
"""

from __future__ import annotations

import json
import math
from copy import deepcopy
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVELS_PATH = ROOT / "data" / "levels.json"
BALANCE_PATH = ROOT / "data" / "combat_balance.json"
UNLOCK_PATH = ROOT / "data" / "content_unlock.json"
REPORT_PATH = ROOT / "tools" / "level_curve_report.md"

LEVEL_MULT_PER = 0.06
CELL_PX = 80.0
MOVE_SCALE = 32.0  # enemy speed units → px/s
HULL = 10

# 满科技（与 tech_tree.json 对齐：火力/暴击/压制，无经济节点）
TECH_FULL = {
    "damage_multiplier": 0.36,  # 6+8+10+5+7
    "attack_speed": 0.14,  # 6+8
    "crit_rate": 0.16,  # 5+5+6
    "crit_damage": 0.50,  # 20+30，加在暴击倍率上
    "slow_bonus": 0.20,  # 6+6+8
}
TECH_NONE = {k: 0.0 for k in TECH_FULL}

# 过关三星合金 12，火力优先再压制再暴击（与 tech_tree.json 对齐）
_TECH_PLAN = [
    ("damage_multiplier", 0.06, 15),
    ("attack_speed", 0.06, 30),
    ("damage_multiplier", 0.08, 50),
    ("attack_speed", 0.08, 75),
    ("damage_multiplier", 0.10, 100),
    ("slow_bonus", 0.06, 15),
    ("damage_multiplier", 0.05, 30),
    ("slow_bonus", 0.06, 50),
    ("damage_multiplier", 0.07, 75),
    ("slow_bonus", 0.08, 100),
    ("crit_rate", 0.05, 15),
    ("crit_damage", 0.20, 30),
    ("crit_rate", 0.05, 50),
    ("crit_damage", 0.30, 75),
    ("crit_rate", 0.06, 100),
]


def expected_tech(level_id: int) -> dict:
    """入关时应有的科技：此前每关按三星 +12 合金，火力优先点。"""
    alloy = max(0, (level_id - 1) * 12)
    tech = {k: 0.0 for k in TECH_FULL}
    for key, val, cost in _TECH_PLAN:
        if alloy < cost:
            break
        alloy -= cost
        tech[key] += val
    return tech

TOWER_COST = {"pulse": 80, "hammer": 155, "prism": 100, "gravity": 110, "mine": 160, "relay": 120, "arc": 185, "bastion": 225, "tempest": 215, "frostline": 195, "chrono": 205}
TOWER_DPS = {"pulse": 40.0, "hammer": 22.0, "prism": 40.0, "gravity": 4.8, "mine": 16.5, "relay": 0.0, "arc": 58.0, "bastion": 38.0, "tempest": 57.0, "frostline": 42.0, "chrono": 0.0}
AIR_TOWERS = {"pulse", "prism", "gravity", "arc", "tempest", "frostline"}
# 对 Boss 的有效 DPS 系数（破甲/高伤）
BOSS_DPS_FACTOR = {"pulse": 0.35, "hammer": 1.15, "prism": 0.4, "gravity": 0.15, "mine": 0.7, "relay": 0.0, "arc": 0.55, "bastion": 1.18, "tempest": 0.75, "frostline": 0.35, "chrono": 0.0}

ENEMY_BASE = {
    "scout": {"hp": 32, "def": 0, "speed": 2.0, "gold": 16, "leak": 1, "shield": 0, "split": 0},
    "armor": {"hp": 120, "def": 5, "speed": 0.95, "gold": 32, "leak": 1, "shield": 0, "split": 0},
    "splitter": {"hp": 70, "def": 1, "speed": 1.35, "gold": 20, "leak": 1, "shield": 0, "split": 2},
    "shield": {"hp": 90, "def": 2, "speed": 1.15, "gold": 26, "leak": 1, "shield": 45, "split": 0},
    "boss": {"hp": 1600, "def": 10, "speed": 0.75, "gold": 120, "leak": 3, "shield": 0, "split": 0},
    "skitter": {"hp": 24, "def": 0, "speed": 2.45, "gold": 12, "leak": 1, "shield": 0, "split": 0},
    "bulwark": {"hp": 210, "def": 8, "speed": 0.68, "gold": 40, "leak": 1, "shield": 0, "split": 0},
    "hornet": {"hp": 38, "def": 0, "speed": 2.15, "gold": 18, "leak": 1, "shield": 0, "split": 0, "flying": 1},
    "moth": {"hp": 52, "def": 0, "speed": 1.55, "gold": 20, "leak": 1, "shield": 0, "split": 0, "flying": 1},
    "bomber": {"hp": 88, "def": 2, "speed": 1.2, "gold": 28, "leak": 2, "shield": 0, "split": 0, "flying": 1},
    "volt_mite": {"hp": 28, "def": 0, "speed": 2.8, "gold": 14, "leak": 1, "shield": 0, "split": 0},
    "razorback": {"hp": 150, "def": 6, "speed": 0.86, "gold": 36, "leak": 1, "shield": 0, "split": 0},
    "crystal_guard": {"hp": 112, "def": 2, "speed": 1.0, "gold": 32, "leak": 1, "shield": 72, "split": 0},
    "broodling": {"hp": 64, "def": 1, "speed": 1.48, "gold": 22, "leak": 1, "shield": 0, "split": 3},
    "phase_wisp": {"hp": 46, "def": 0, "speed": 2.35, "gold": 22, "leak": 1, "shield": 0, "split": 0, "flying": 1},
    "sunskipper": {"hp": 70, "def": 1, "speed": 1.82, "gold": 28, "leak": 1, "shield": 34, "split": 0, "flying": 1},
    "null_drone": {"hp": 108, "def": 3, "speed": 1.26, "gold": 36, "leak": 2, "shield": 0, "split": 0, "flying": 1},
    "siege_crawler": {"hp": 270, "def": 10, "speed": 0.56, "gold": 52, "leak": 2, "shield": 0, "split": 0},
    "repair_beetle": {"hp": 98, "def": 2, "speed": 1.06, "gold": 30, "leak": 1, "shield": 38, "split": 0},
    "mirror_hydra": {"hp": 138, "def": 4, "speed": 1.12, "gold": 40, "leak": 1, "shield": 0, "split": 2},
    "boss_warden": {"hp": 800, "def": 8, "speed": 0.66, "gold": 145, "leak": 3, "shield": 0, "split": 0},
    "boss_siren": {"hp": 800, "def": 7, "speed": 0.82, "gold": 165, "leak": 3, "shield": 0, "split": 0},
    "boss_colossus": {"hp": 1800, "def": 12, "speed": 0.52, "gold": 190, "leak": 3, "shield": 0, "split": 0},
    "boss_swarmcore": {"hp": 1950, "def": 9, "speed": 0.9, "gold": 210, "leak": 3, "shield": 0, "split": 0},
    "boss_singularity": {"hp": 2200, "def": 14, "speed": 0.62, "gold": 250, "leak": 3, "shield": 0, "split": 0},
}

BOSS_IDS_BY_LEVEL = {5: "boss_warden", 10: "boss_siren", 15: "boss_colossus", 20: "boss_swarmcore", 25: "boss_singularity", 30: "boss_singularity"}


def is_boss_id(enemy_id: str) -> bool:
    return enemy_id == "boss" or enemy_id.startswith("boss_")

NAMES = {
    1: ("第1关：学转弯", "在转弯内侧摆塔。"),
    2: ("第2关：两路会合", "厚皮怪来了，大炮重点照顾。"),
    3: ("第3关：护盾初现", "护盾怪用激光破盾。"),
    4: ("第4关：分裂潮", "分裂怪优先集火。"),
    5: ("第5关：小型Boss", "章节首领。Boss漏进终点即失败。没点科技很难挡住。"),
    6: ("第6关：空袭初现", "黄蜂绕飞进场，机枪激光优先打飞的。"),
    7: ("第7关：三路施压", "三路同时来，别只守一路。"),
    8: ("第8关：装甲洪流", "厚皮扎堆，多放大炮。"),
    9: ("第9关：迷宫冲刺", "路线变长，升级比多放塔重要。"),
    10: ("第10关：中型Boss", "章节首领。Boss漏进终点即失败。科技火力是门槛。"),
    11: ("第11关：交叉火力", "多路交错，找公共火力点。"),
    12: ("第12关：分裂工厂", "分裂怪密度上升。"),
    13: ("第13关：护盾墙", "护盾+厚皮组合。"),
    14: ("第14关：双空夹击", "黄蜂夜蛾成群，大炮打不到飞的。"),
    15: ("第15关：精英Boss", "章节首领。Boss漏进终点即失败。不点科技过不去。"),
    16: ("第16关：高压三路", "三路高压，经济要紧。"),
    17: ("第17关：重装编队", "大量厚皮+护盾。"),
    18: ("第18关：裂变风暴", "分裂连锁压力。"),
    19: ("第19关：重装空袭", "轰炸蜂漏进基地伤更高，对空不能断。"),
    20: ("第20关：战区Boss", "章节首领。Boss漏进终点即失败。科技没跟上会直接漏穿。"),
    21: ("第21关：钢铁洪流", "装甲海，堆炮与升级。"),
    22: ("第22关：全谱压制", "全种类混编。"),
    23: ("第23关：极限分流", "三路满载。"),
    24: ("第24关：绝境冲刺", "Boss前最后试炼。"),
    25: ("第25关：灾厄Boss", "章节首领。Boss漏进终点即失败。科技是入场券。"),
    26: ("第26关：炼狱序章", "高密度精锐。"),
    27: ("第27关：崩坏航线", "侧翼与飞行同时施压。"),
    28: ("第28关：终焉前夜", "几乎没有喘息。"),
    29: ("第29关：总攻预演", "全怪种极限混编。"),
    30: ("第30关：终极Boss", "终点战。Boss漏进终点即失败。没点满火力很难杀穿。"),
}

BASE_END = [3.5, 0.5]
GRID_COLS = 8
GRID_BUILD_ROWS = 9

# 阶梯路径：每层横向错行 >=2 格，只向前、不折返、不重复踩格。
LADDER_CONFIGS = [
    {"A": (0, 8, 0, 1, [6, 4, 2]), "C": (3, 8, 3, 4, [6, 4, 2]), "B": (7, 8, 6, 7, [6, 4, 2])},
    {"A": (0, 8, 0, 1, [7, 5, 2]), "C": (3, 8, 3, 4, [6, 4, 2]), "B": (7, 8, 6, 7, [7, 5, 2])},
    {"A": (0, 8, 0, 1, [7, 4, 2]), "C": (3, 8, 3, 4, [7, 5, 2]), "B": (7, 8, 6, 7, [7, 4, 2])},
    {"A": (0, 8, 0, 1, [7, 5, 2]), "C": (3, 8, 3, 4, [6, 4, 2]), "B": (7, 8, 6, 7, [6, 4, 2])},
    {"A": (0, 8, 0, 1, [6, 4, 2]), "C": (3, 8, 3, 4, [7, 5, 2]), "B": (7, 8, 6, 7, [7, 5, 2])},
    {"A": (0, 8, 0, 1, [7, 5, 2]), "C": (3, 8, 3, 4, [7, 4, 2]), "B": (7, 8, 6, 7, [6, 4, 2])},
]

# 噩梦：从出生行就开始横折（8/6/4/2），比普通三折更绕；末折在 y=2，避免与基地行折返。
NIGHTMARE_LADDER_CONFIGS = [
    {"A": (0, 8, 0, 1, [8, 6, 4, 2]), "C": (3, 8, 3, 4, [7, 5, 3]), "B": (7, 8, 6, 7, [8, 6, 4, 2])},
    {"A": (0, 8, 0, 1, [8, 5, 3]), "C": (3, 8, 3, 4, [8, 6, 4, 2]), "B": (7, 8, 6, 7, [7, 5, 3])},
    {"A": (0, 8, 0, 1, [8, 6, 3]), "C": (3, 8, 3, 4, [7, 5, 3]), "B": (7, 8, 6, 7, [8, 6, 4, 2])},
    {"A": (0, 8, 0, 1, [7, 5, 3]), "C": (3, 8, 3, 4, [8, 6, 4, 2]), "B": (7, 8, 6, 7, [8, 6, 3])},
    {"A": (0, 8, 0, 1, [8, 6, 4, 2]), "C": (3, 8, 3, 4, [8, 6, 3]), "B": (7, 8, 6, 7, [7, 5, 3])},
    {"A": (0, 8, 0, 1, [8, 6, 4, 2]), "C": (3, 8, 3, 4, [7, 4, 2]), "B": (7, 8, 6, 7, [8, 5, 3])},
]


def _make_ladder_cells(start_x: int, start_y: int, x_min: int, x_max: int, rung_ys: list[int]) -> list[tuple[int, int]]:
    cells = [(start_x, start_y)]
    cx, cy = start_x, start_y
    direction = 1 if start_x == x_min else -1
    for ry in rung_ys:
        while cy > ry:
            cy -= 1
            cells.append((cx, cy))
        tx = x_max if direction > 0 else x_min
        if cx != tx:
            step = 1 if tx > cx else -1
            while cx != tx:
                cx += step
                cells.append((cx, cy))
        direction *= -1
    while cy > 0:
        cy -= 1
        cells.append((cx, cy))
    while cx < 3:
        cx += 1
        cells.append((cx, cy))
    if cells[-1] != (3, 0):
        cells.append((3, 0))
    return cells


def _cells_to_waypoints(cells: list[tuple[int, int]]) -> list[list[float]]:
    wps = [[float(x) + 0.5, float(y) + 0.5] for x, y in cells[:-1]]
    wps.append(BASE_END[:])
    return wps


def _build_ladder_template(cfg: dict) -> dict:
    out = {}
    for i, pid in enumerate(["A", "B", "C"]):
        sx, sy, x_min, x_max, rungs = cfg[pid]
        cells = _make_ladder_cells(sx, sy, x_min, x_max, rungs)
        out[pid] = {"waypoints": _cells_to_waypoints(cells), "from_wave": 1 if i == 0 else (2 if i == 1 else 3)}
    return out


PATH_TEMPLATES = [_build_ladder_template(cfg) for cfg in LADDER_CONFIGS]
NIGHTMARE_PATH_TEMPLATES = [_build_ladder_template(cfg) for cfg in NIGHTMARE_LADDER_CONFIGS]
NM_REPORT_PATH = ROOT / "tools" / "nightmare_curve_report.md"
NM_HP_MULT = 1.28
NM_SPD_MULT = 1.10
NM_BOSS_HP_MULT = 1.35
NM_BOSS_SPD_MULT = 1.06


def _wp_to_cell(wp: list) -> tuple[int, int]:
    cx = int(math.floor(float(wp[0]) + 0.001))
    cy = int(math.floor(float(wp[1]) + 0.001))
    return (max(0, min(GRID_COLS - 1, cx)), max(0, min(GRID_BUILD_ROWS - 1, cy)))


def _orthogonalize_cells(cells: list[tuple[int, int]]) -> list[tuple[int, int]]:
    if not cells:
        return []
    out = [cells[0]]
    for i in range(1, len(cells)):
        cur = out[-1]
        nxt = cells[i]
        if cur == nxt:
            continue
        if cur[0] != nxt[0] and cur[1] != nxt[1]:
            mid = (nxt[0], cur[1])
            if mid != cur:
                out.append(mid)
            if nxt != mid:
                out.append(nxt)
        else:
            out.append(nxt)
    return out


def _path_ordered_steps(waypoints: list) -> list[tuple[int, int]]:
    cells = _orthogonalize_cells([_wp_to_cell(wp) for wp in waypoints])
    if not cells:
        return []
    steps = [cells[0]]
    for i in range(1, len(cells)):
        x, y = steps[-1]
        tx, ty = cells[i]
        while x != tx:
            x += 1 if tx > x else -1
            steps.append((x, y))
        while y != ty:
            y += 1 if ty > y else -1
            steps.append((x, y))
    return steps


def _horizontal_backtrack_count(steps: list[tuple[int, int]]) -> int:
    horiz: list[tuple[int, int, int, int]] = []
    i = 0
    while i < len(steps) - 1:
        x0, y0 = steps[i]
        x1, y1 = steps[i + 1]
        if y0 == y1 and x0 != x1:
            horiz.append((y0, min(x0, x1), max(x0, x1), 1 if x1 > x0 else -1))
            i += abs(x1 - x0)
        else:
            i += 1
    score = 0
    for a in range(len(horiz)):
        y, xa, xb, da = horiz[a]
        for b in range(a + 1, len(horiz)):
            y2, xa2, xb2, db = horiz[b]
            if da != db and abs(y - y2) <= 1:
                ov = max(0, min(xb, xb2) - max(xa, xa2) + 1)
                if ov >= 1:
                    score += 1
    return score


def _bad_enclosed_regions(path_cells: set[tuple[int, int]]) -> list[int]:
    """封闭区内大于 1 格且不可建造 → 无效绕圈。单格中空允许（绕一格转）。"""
    seen: set[tuple[int, int]] = set()
    bad: list[int] = []
    for x in range(GRID_COLS):
        for y in range(GRID_BUILD_ROWS):
            if (x, y) in path_cells or (x, y) in seen:
                continue
            stack = [(x, y)]
            region: list[tuple[int, int]] = []
            touches_border = False
            while stack:
                cx, cy = stack.pop()
                if cx < 0 or cy < 0 or cx >= GRID_COLS or cy >= GRID_BUILD_ROWS:
                    continue
                if (cx, cy) in seen or (cx, cy) in path_cells:
                    continue
                seen.add((cx, cy))
                region.append((cx, cy))
                if cx == 0 or cy == 0 or cx == GRID_COLS - 1 or cy == GRID_BUILD_ROWS - 1:
                    touches_border = True
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    stack.append((cx + dx, cy + dy))
            if not touches_border and len(region) > 1:
                bad.append(len(region))
    return bad


def _validate_single_path(waypoints: list, pid: str, label: str) -> None:
    steps = _path_ordered_steps(waypoints)
    if len(steps) != len(set(steps)):
        raise ValueError(f"{label} path {pid} revisits cells")
    if _horizontal_backtrack_count(steps) > 0:
        raise ValueError(f"{label} path {pid} has fold-back segments")
    enclosed = _bad_enclosed_regions(set(steps))
    if enclosed:
        raise ValueError(f"{label} path {pid} encloses non-buildable pocket: {enclosed}")
    min_len = 12.0 if pid == "C" else 13.0
    plen = path_length_cells(waypoints)
    if plen < min_len:
        raise ValueError(f"{label} path {pid} too short: {plen}")


def _raster_path_cells(waypoints: list) -> set[tuple[int, int]]:
    return set(_path_ordered_steps(waypoints))


def _extract_segments(cells: set[tuple[int, int]]) -> list[tuple[str, int, int, int]]:
    """返回 (orientation, fixed, start, end)，fixed=行或列，start/end 为另一轴范围。"""
    segs: list[tuple[str, int, int, int]] = []
    by_row: dict[int, list[int]] = {}
    by_col: dict[int, list[int]] = {}
    for x, y in cells:
        by_row.setdefault(y, []).append(x)
        by_col.setdefault(x, []).append(y)
    for y, xs in by_row.items():
        xs = sorted(set(xs))
        i = 0
        while i < len(xs):
            j = i
            while j + 1 < len(xs) and xs[j + 1] == xs[j] + 1:
                j += 1
            if j > i:
                segs.append(("h", y, xs[i], xs[j]))
            i = j + 1
    for x, ys in by_col.items():
        ys = sorted(set(ys))
        i = 0
        while i < len(ys):
            j = i
            while j + 1 < len(ys) and ys[j + 1] == ys[j] + 1:
                j += 1
            if j > i:
                segs.append(("v", x, ys[i], ys[j]))
            i = j + 1
    return segs


def _parallel_overlap(segs_a: list, segs_b: list) -> int:
    """统计并列段长度（同向、邻行/邻列、投影重叠 >= 2 格）。"""
    score = 0
    for oa, fa, sa, ea in segs_a:
        for ob, fb, sb, eb in segs_b:
            if oa != ob:
                continue
            if oa == "h":
                if abs(fa - fb) > 1:
                    continue
                # 基地汇合行允许短暂并排
                if fa <= 1 and fb <= 1:
                    continue
                ov = max(0, min(ea, eb) - max(sa, sb) + 1)
                if ov >= 2:
                    score += ov
            else:
                if abs(fa - fb) > 1:
                    continue
                ov = max(0, min(ea, eb) - max(sa, sb) + 1)
                if ov >= 2:
                    score += ov
    return score


def path_layout_metrics(paths: dict) -> dict:
    per_path = {pid: _raster_path_cells(definition["waypoints"]) for pid, definition in paths.items()}
    union = set()
    for cells in per_path.values():
        union |= cells
    parallel = 0
    pids = sorted(per_path.keys())
    for i in range(len(pids)):
        segs_i = _extract_segments(per_path[pids[i]])
        for j in range(i + 1, len(pids)):
            segs_j = _extract_segments(per_path[pids[j]])
            parallel += _parallel_overlap(segs_i, segs_j)
    buildable = GRID_COLS * GRID_BUILD_ROWS - len(union)
    lengths = {pid: path_length_cells(definition["waypoints"]) for pid, definition in paths.items()}
    return {
        "parallel": parallel,
        "buildable": buildable,
        "union_cells": len(union),
        "lengths": lengths,
    }


def validate_path_template(paths: dict, label: str = "") -> None:
    for pid, definition in paths.items():
        _validate_single_path(definition["waypoints"], pid, label)
    metrics = path_layout_metrics(paths)
    min_buildable = {1: 52, 2: 38, 3: 26}.get(len(paths), 26)
    if metrics["parallel"] > 2:
        raise ValueError(f"{label} too many parallel segments: {metrics['parallel']}")
    if metrics["buildable"] < min_buildable:
        raise ValueError(f"{label} too few buildable cells: {metrics['buildable']} (need {min_buildable})")


def level_mult(lv: int) -> float:
    return 1.0 + max(0, lv - 1) * LEVEL_MULT_PER


def unlocked_towers(cleared_before: int) -> list[str]:
    towers = ["pulse", "hammer", "prism"]
    if cleared_before >= 4:
        towers.append("gravity")
    if cleared_before >= 7:
        towers.append("mine")
    if cleared_before >= 9:
        towers.append("relay")
    if cleared_before >= 11:
        towers.append("arc")
    if cleared_before >= 14:
        towers.append("bastion")
    if cleared_before >= 17:
        towers.append("tempest")
    if cleared_before >= 20:
        towers.append("frostline")
    if cleared_before >= 23:
        towers.append("chrono")
    return towers


def path_length_cells(waypoints: list) -> float:
    d = 0.0
    for i in range(len(waypoints) - 1):
        d += abs(waypoints[i][0] - waypoints[i + 1][0]) + abs(waypoints[i][1] - waypoints[i + 1][1])
    return d


def enemy_ehp(eid: str, enemy_level: int, hp_scale: float, nightmare: bool = False) -> float:
    b = ENEMY_BASE[eid]
    lm = level_mult(enemy_level)
    hp = b["hp"] * hp_scale * lm + b["shield"]
    # 分裂：额外 2 个 scout 的部分血量
    if b["split"]:
        hp += ENEMY_BASE["scout"]["hp"] * hp_scale * lm * b["split"] * 0.85
    # 防御使有效血量上升（近似）
    hp *= 1.0 + b["def"] * 0.04
    if nightmare:
        hp *= NM_BOSS_HP_MULT if is_boss_id(eid) else NM_HP_MULT
    return hp


def transit_time(eid: str, path_cells: float, tech: dict, nightmare: bool = False) -> float:
    b = ENEMY_BASE[eid]
    cells = path_cells
    if b.get("flying"):
        cells = 14.0 * 0.72  # 与战斗空中折线最短路程对齐
    spd = b["speed"] * MOVE_SCALE * (1.0 - float(tech.get("enemy_speed_reduction", 0)))
    spd *= 1.0 - float(tech.get("slow_bonus", 0)) * 0.45
    if nightmare:
        spd *= NM_BOSS_SPD_MULT if is_boss_id(eid) else NM_SPD_MULT
    spd = max(spd, 8.0)
    return (cells * CELL_PX) / spd


def estimate_board_dps(level_id: int, energy_budget: float, tech: dict, vs_boss: bool) -> tuple[float, float, dict]:
    towers = unlocked_towers(level_id - 1)
    cost_mult = 1.0 - float(tech.get("build_cost_reduction", 0))
    spend = energy_budget * 0.78
    counts = {t: 0 for t in towers}
    max_towers = min(12, 4 + level_id // 3)
    if vs_boss:
        order = [t for t in ["bastion", "hammer", "tempest", "arc", "mine", "pulse", "prism", "frostline", "gravity", "chrono", "relay"] if t in towers]
    else:
        order = [t for t in ["pulse", "prism", "arc", "tempest", "hammer", "bastion", "mine", "frostline", "gravity", "chrono", "relay"] if t in towers]
    guard = 0
    while spend > 0 and guard < 50:
        guard += 1
        if sum(counts.values()) >= max_towers:
            break
        bought = False
        for t in order:
            c = TOWER_COST[t] * cost_mult
            if spend < c:
                continue
            if vs_boss:
                # Boss 关：至少 2~4 门大炮
                want_hammer = 2 + level_id // 10
                if t != "hammer" and counts.get("hammer", 0) < min(want_hammer, max_towers // 2):
                    if "hammer" in towers and spend >= TOWER_COST["hammer"] * cost_mult:
                        continue
            else:
                if t == "hammer" and counts.get("hammer", 0) >= max(1, sum(counts.values()) // 3):
                    continue
            counts[t] += 1
            spend -= c
            bought = True
            break
        if not bought:
            break
    dmg_mult = 1.0 + float(tech.get("damage_multiplier", 0))
    aspd_mult = 1.0 + float(tech.get("attack_speed", 0))
    crit_extra = 1.0 + float(tech.get("crit_rate", 0)) * float(tech.get("crit_damage", 0))
    upgrade_boost = 1.08 + min(0.35, energy_budget / 2000.0)
    alloy_budget = float(tech.get("_alloy_budget", 0.0))
    if alloy_budget > 0.0:
        upgrade_boost = 1.06 + min(0.38, alloy_budget / 90.0)
    coverage = 0.58 + min(0.28, sum(counts.values()) * 0.025)
    total = 0.0
    air = 0.0
    for t, n in counts.items():
        base = TOWER_DPS[t] * n
        if vs_boss:
            base *= BOSS_DPS_FACTOR.get(t, 0.5)
            if t != "relay":
                base *= 1.0 + float(tech.get("boss_damage", 0))
        total += base
        if t in AIR_TOWERS:
            air += base
    air *= 1.0 + float(tech.get("flying_damage", 0))
    combat = dmg_mult * aspd_mult * crit_extra * upgrade_boost * coverage
    return total * combat, air * combat, counts


def estimate_level_pressure(level: dict, tech: dict, nightmare: bool = False) -> dict:
    eid_level = int(level.get("enemy_avg_level", 1))
    hp_scale = float(level.get("hp_scale", 1.0))
    energy = float(level.get("energy_start", 200)) + float(tech.get("start_energy", 0))
    paths = level["paths"]
    path_lens = {pid: path_length_cells(p["waypoints"]) for pid, p in paths.items()}
    avg_path = sum(path_lens.values()) / max(1, len(path_lens))

    total_ehp = 0.0
    flying_ehp = 0.0
    peak_wave_ehp = 0.0
    boss_ehp = 0.0
    gold = 0.0
    leak_risk = 0.0
    has_boss = False

    for wave in level["waves"]:
        wehp = 0.0
        for sp in wave["spawns"]:
            eid = sp["enemy"]
            cnt = int(sp["count"])
            ehp = enemy_ehp(eid, eid_level, hp_scale, nightmare) * cnt
            wehp += ehp
            total_ehp += ehp
            if ENEMY_BASE[eid].get("flying"):
                flying_ehp += ehp
            gold += ENEMY_BASE[eid]["gold"] * cnt
            if is_boss_id(eid):
                has_boss = True
                boss_ehp += ehp
            # 波内通过时间压力
            pid = sp.get("path", "A")
            tt = transit_time(eid, path_lens.get(pid, avg_path), tech, nightmare)
            # 需要的瞬时 DPS
            need = ehp / max(tt * 0.85, 8.0)
            leak_risk = max(leak_risk, need)
        peak_wave_ehp = max(peak_wave_ehp, wehp)
        energy += float(wave.get("clear_reward_energy", 0)) + float(tech.get("wave_energy_bonus", 0))

    energy += gold * 0.55  # 击杀经济折现
    alloy = 25.0 + float(tech.get("start_alloy", 0))
    for wave in level["waves"]:
        alloy += float(wave.get("clear_reward_alloy", 0))
    tech_est = dict(tech)
    tech_est["_alloy_budget"] = alloy
    board_dps, air_dps, counts = estimate_board_dps(int(level["id"]), energy, tech_est, False)
    air_dps = max(air_dps, 8.0)

    # 通关能力：地面 / 对空分开估，Boss 再用偏破甲的板子
    waves_n = len(level["waves"])
    fight_time = waves_n * transit_time("scout", avg_path, tech, nightmare) * 0.75
    ground_ehp = max(0.0, total_ehp - flying_ehp)
    ratio = ground_ehp / max(board_dps * fight_time, 1.0)
    if flying_ehp > 0.0:
        air_time = waves_n * transit_time("hornet", avg_path, tech, nightmare) * 0.75
        ratio = max(ratio, flying_ehp / max(air_dps * air_time, 1.0))
    boss_ratio = 0.0
    if has_boss:
        boss_dps, _, _ = estimate_board_dps(int(level["id"]), energy, tech_est, True)
        boss_tt = transit_time(next((sp["enemy"] for wave in level["waves"] for sp in wave["spawns"] if is_boss_id(sp["enemy"])), "boss"), avg_path, tech, nightmare)
        boss_ratio = boss_ehp / max(boss_dps * boss_tt * 0.9, 1.0)
        ratio = max(ratio, boss_ratio * 0.85 + ratio * 0.15)

    # 漏怪估计（粗）
    overflow = max(0.0, ratio - 1.0)
    est_leaks = overflow * (6 + int(level["id"]) * 0.35)
    if tech.get("leak_forgiveness"):
        est_leaks = max(0.0, est_leaks - 1.0)
    survive = est_leaks < (HULL - 0.5)
    if has_boss:
        # Boss 漏进终点即失败，不能靠剩余船体拿 1 星过关
        survive = survive and boss_ratio < 1.0

    return {
        "total_ehp": total_ehp,
        "peak_wave_ehp": peak_wave_ehp,
        "boss_ehp": boss_ehp,
        "board_dps": board_dps,
        "energy": energy,
        "counts": counts,
        "ratio": ratio,
        "est_leaks": est_leaks,
        "survive": survive,
        "has_boss": has_boss,
    }


THEME_NAMES = {
    "swarm": "快潮",
    "armor": "装甲墙",
    "shield": "护盾墙",
    "split": "分裂潮",
    "air": "空袭",
    "boss": "Boss",
}


def available_themes(level_id: int) -> list[str]:
    themes = ["swarm"]
    if level_id >= 4:
        themes.append("air")
    if level_id >= 2:
        themes.append("armor")
    if level_id >= 3:
        themes.append("shield")
    if level_id >= 4:
        themes.append("split")
    return themes


def pick_theme(level_id: int, wi: int, n: int, is_boss: bool) -> str:
    if is_boss and wi == n:
        return "boss"
    unlocked = available_themes(level_id)
    if wi == 1:
        return "swarm"
    return unlocked[(wi - 1) % len(unlocked)]


def make_spawn(enemy: str, count: int, interval: float, path: str) -> dict:
    return {"enemy": enemy, "count": count, "interval": round(interval, 2), "path": path}


def _add_spawn(spawns: list, eid: str, count: int, interval: float, path: str) -> None:
    if count > 0:
        spawns.append(make_spawn(eid, count, interval, path))


def theme_spawns(theme: str, level_id: int, wi: int, active: int, paths: list[str], base_count: int) -> list:
    spawns: list = []
    fast = max(0.18, 0.52 - level_id * 0.009 - wi * 0.016)
    mid = max(0.32, 0.76 - level_id * 0.011)
    slow = max(0.46, 1.00 - level_id * 0.013)

    if theme == "swarm":
        for pi in range(active):
            share = max(4, base_count // max(active, 1))
            sk = max(2, int(share * 0.52))
            if level_id >= 6:
                vm = max(1, int(share * 0.16))
                _add_spawn(spawns, "volt_mite", vm, max(0.2, fast - 0.04), paths[pi])
                sk = max(2, sk - vm)
            _add_spawn(spawns, "skitter", sk, fast, paths[pi])
            _add_spawn(spawns, "scout", max(2, share - sk - (int(share * 0.16) if level_id >= 6 else 0)), fast + 0.06, paths[pi])
            if level_id == 4:
                _add_spawn(spawns, "splitter", 1, mid, paths[pi])
        return spawns

    if theme == "armor":
        for pi in range(active):
            share = max(3, int(base_count * 0.52) // max(active, 1))
            tanks = max(2, int(share * 0.72))
            if level_id >= 10:
                _add_spawn(spawns, "crystal_guard", 1, mid * 1.08, paths[pi])
            if level_id >= 8:
                heavy = max(1, tanks // 3)
                if level_id >= 18:
                    _add_spawn(spawns, "siege_crawler", max(1, heavy // 2), slow * 1.12, paths[pi])
                    heavy = max(1, heavy - max(1, heavy // 2))
                _add_spawn(spawns, "bulwark", heavy, slow, paths[pi])
                _add_spawn(spawns, "razorback", max(1, tanks // 4), mid, paths[pi])
                _add_spawn(spawns, "armor", max(1, tanks - heavy - max(1, tanks // 4)), mid, paths[pi])
            else:
                _add_spawn(spawns, "armor", tanks, mid, paths[pi])
            _add_spawn(spawns, "scout", max(1, share - tanks), fast, paths[pi])
        return spawns

    if theme == "shield":
        for pi in range(active):
            share = max(3, int(base_count * 0.55) // max(active, 1))
            sh = max(2, int(share * 0.55))
            if level_id >= 10:
                _add_spawn(spawns, "crystal_guard", max(1, sh // 2), mid * 1.04, paths[pi])
                sh = max(1, sh - max(1, sh // 2))
            _add_spawn(spawns, "shield", sh, mid, paths[pi])
            if level_id >= 16:
                _add_spawn(spawns, "repair_beetle", max(1, int(share * 0.14)), slow, paths[pi])
            _add_spawn(spawns, "armor", max(1, int(share * 0.25)), slow, paths[pi])
            _add_spawn(spawns, "scout", max(1, share - sh - int(share * 0.25)), fast, paths[pi])
        return spawns

    if theme == "split":
        for pi in range(active):
            share = max(3, int(base_count * 0.58) // max(active, 1))
            sp = max(2, int(share * 0.45))
            if level_id >= 12:
                _add_spawn(spawns, "broodling", max(1, sp // 2), mid, paths[pi])
                sp = max(1, sp - max(1, sp // 2))
            if level_id >= 22:
                _add_spawn(spawns, "mirror_hydra", max(1, sp // 3), mid * 1.06, paths[pi])
            _add_spawn(spawns, "splitter", sp, mid, paths[pi])
            _add_spawn(spawns, "scout", max(2, share - sp), fast, paths[pi])
        return spawns

    if theme == "air":
        fly_types = ["hornet"]
        if level_id >= 7:
            fly_types.append("moth")
        if level_id >= 12:
            fly_types.append("bomber")
        if level_id >= 10:
            fly_types.append("phase_wisp")
        if level_id >= 16:
            fly_types.append("sunskipper")
        if level_id >= 22:
            fly_types.append("null_drone")
        fly_n = max(6, int(base_count * 0.72))
        per = max(2, fly_n // max(len(paths), 1))
        for i, pid in enumerate(paths[: max(active, 1)]):
            eid = fly_types[i % len(fly_types)]
            n = per if i < max(active, 1) - 1 else max(2, fly_n - per * i)
            _add_spawn(spawns, eid, n, max(0.32, 0.75 - level_id * 0.008), pid)
            if level_id >= 12 and len(fly_types) > 1:
                alt = fly_types[(i + 1) % len(fly_types)]
                if alt != eid:
                    _add_spawn(spawns, alt, max(1, n // 3), max(0.4, 0.9 - level_id * 0.008), pid)
        if level_id >= 16:
            _add_spawn(spawns, "sunskipper", max(2, fly_n // 9), max(0.34, 0.82 - level_id * 0.006), paths[-1])
        if level_id >= 10:
            _add_spawn(spawns, "phase_wisp", max(1, fly_n // 12), max(0.3, 0.78 - level_id * 0.006), paths[0])
        if level_id >= 22:
            _add_spawn(spawns, "null_drone", max(1, fly_n // 12), max(0.42, 0.94 - level_id * 0.006), paths[0])
        _add_spawn(spawns, "scout", max(2, base_count // 8), mid, paths[0])
        return spawns

    # boss：本体 + 轻侧翼，不把所有种类塞进来
    boss_id = BOSS_IDS_BY_LEVEL.get(level_id, "boss")
    _add_spawn(spawns, boss_id, 1, 2.0, "A")
    flank = max(5, int(5 + level_id * 0.28))
    if len(paths) >= 2:
        _add_spawn(spawns, "skitter", flank, max(0.35, 0.72 - level_id * 0.006), "B")
        _add_spawn(spawns, "scout", max(3, flank // 2), max(0.4, 0.82 - level_id * 0.006), "B")
    if len(paths) >= 3:
        elite = "armor" if level_id >= 10 else "scout"
        _add_spawn(spawns, elite, max(3, flank // 3), max(0.5, 0.9 - level_id * 0.006), "C")
    return spawns


def gen_waves(
    level_id: int,
    is_boss: bool,
    ports: int,
    intensity: float,
    min_waves: int = 0,
    count_mult: float = 1.0,
    early_multi_path: bool = False,
    interval_mult: float = 1.0,
    force_boss_finale: bool = False,
    theme_level_id: int | None = None,
) -> list:
    """intensity: 1.0 = baseline midgame. 每波一个主题，避免全种类混编。"""
    waves = []
    if is_boss:
        n = 4 if level_id <= 10 else 5
    else:
        n = 3 + min(6, (level_id - 1) // 4)  # 3..9
    n = max(n, int(min_waves))
    boss_finale = is_boss or force_boss_finale
    theme_lv = int(theme_level_id) if theme_level_id else level_id

    paths = ["A", "B", "C"][:ports]

    for wi in range(1, n + 1):
        active = 1 if wi == 1 else min(ports, 1 + (wi - 1) // 2)
        if level_id >= 7:
            active = min(ports, 2 if wi < n - 1 else ports)
        if level_id >= 16:
            active = min(ports, max(2, active))
        if early_multi_path:
            active = min(ports, 2 if wi == 1 else ports)
        if boss_finale and wi == n:
            active = ports

        theme = pick_theme(theme_lv, wi, n, boss_finale)
        wave_scale = intensity * (0.75 + 0.08 * wi + 0.03 * level_id)
        base_count = max(10, int(11 + level_id * 1.12 + wi * 2.45 * intensity))
        spawns = theme_spawns(theme, theme_lv, wi, active, paths, base_count)

        if not (boss_finale and wi == n):
            for sp in spawns:
                if not is_boss_id(sp["enemy"]):
                    sp["count"] = max(1, int(round(sp["count"] * wave_scale / max(intensity, 0.01) * (0.9 + 0.1 * intensity))))
        for sp in spawns:
            if not is_boss_id(sp["enemy"]):
                if count_mult != 1.0:
                    sp["count"] = max(sp["count"] + 1, int(round(sp["count"] * count_mult)))
                if interval_mult != 1.0:
                    sp["interval"] = round(max(0.16, float(sp["interval"]) * interval_mult), 2)

        reward_e = int(50 + level_id * 4 + wi * 8)
        reward_a = int(7 + level_id * 0.45 + wi * 1.6)
        if wi == n:
            reward_a += 6 + level_id // 5
        if boss_finale and wi == n:
            reward_e = int(36 + level_id * 2)
            reward_a += 10 + level_id

        waves.append({
            "wave_index": wi,
            "theme": theme,
            "theme_name": THEME_NAMES.get(theme, theme),
            "active_paths": active,
            "clear_reward_energy": reward_e,
            "clear_reward_alloy": reward_a,
            "spawns": spawns,
        })
    return waves


def normalize_path_endpoints(paths: dict) -> dict:
    """所有路径必须汇入同一基地格，避免地图上出现两个「终点」。"""
    if not paths or "A" not in paths:
        return paths
    base_end = list(paths["A"]["waypoints"][-1])
    for pid in paths:
        wps = paths[pid]["waypoints"]
        if wps:
            wps[-1] = base_end[:]
    return paths


def mirror_path_waypoints(waypoints: list) -> list:
    """左右镜像一条路径，保持基地格不变。"""
    if not waypoints:
        return waypoints
    base_x = waypoints[-1][0]
    out = []
    for p in waypoints:
        mx = base_x + (base_x - p[0])
        out.append([max(0.5, min(7.5, mx)), p[1]])
    return out


def deduplicate_paths(paths: dict) -> dict:
    """B/C 若与已有路径完全重合，则错行偏移（避免镜像造成并列）。"""
    seen: dict = {}
    for pid in ["A", "B", "C"]:
        if pid not in paths:
            continue
        key = tuple(tuple(p) for p in paths[pid]["waypoints"])
        if key in seen:
            wps = paths[pid]["waypoints"]
            shift = 1 if pid == "B" else 2
            paths[pid]["waypoints"] = [
                [p[0], max(0.5, min(8.5, p[1] + (shift if j < len(wps) - 1 else 0)))]
                if j < len(wps) - 1
                else p[:]
                for j, p in enumerate(wps)
            ]
            key = tuple(tuple(p) for p in paths[pid]["waypoints"])
        seen[key] = pid
    return normalize_path_endpoints(paths)


def pick_paths(level_id: int, ports: int) -> dict:
    base = deepcopy(PATH_TEMPLATES[(level_id - 1) % len(PATH_TEMPLATES)])
    # 只保留需要的端口
    keys = ["A", "B", "C"][:ports]
    out = {}
    for i, k in enumerate(keys):
        if k in base:
            out[k] = base[k]
        else:
            # 复制 A 并微调
            src = deepcopy(base.get("A") or next(iter(base.values())))
            wps = src["waypoints"]
            # 轻微平移 x，但基地格必须与其他路一致
            shift = (i - 1) * 0.5
            src["waypoints"] = [
                [max(0.5, min(7.5, p[0] + shift)), p[1]] if j < len(wps) - 1 else p[:]
                for j, p in enumerate(wps)
            ]
            out[k] = src
        out[k]["from_wave"] = 1 if i == 0 else (2 if i == 1 else max(3, 2 + level_id // 10))
    out = deduplicate_paths(normalize_path_endpoints(out))
    validate_path_template(out, f"level {level_id}")
    return out


def pick_nightmare_paths(level_id: int) -> dict:
    base = deepcopy(NIGHTMARE_PATH_TEMPLATES[(level_id - 1) % len(NIGHTMARE_PATH_TEMPLATES)])
    out = {}
    for k in ["A", "B", "C"]:
        out[k] = deepcopy(base[k])
        out[k]["from_wave"] = 1
    out = deduplicate_paths(normalize_path_endpoints(out))
    validate_path_template(out, f"nightmare {level_id}")
    return out


def total_enemy_count(level: dict) -> int:
    n = 0
    for wave in level.get("waves", []):
        for sp in wave.get("spawns", []):
            n += int(sp.get("count", 0))
    return n


def bump_waves_to_count(waves: list, target: int) -> None:
    total = 0
    for wave in waves:
        for sp in wave.get("spawns", []):
            total += int(sp.get("count", 0))
    if total >= target:
        return
    scale = float(target) / max(float(total), 1.0)
    for wave in waves:
        for sp in wave.get("spawns", []):
            if is_boss_id(str(sp.get("enemy", ""))):
                continue
            sp["count"] = max(int(sp.get("count", 1)) + 1, int(round(int(sp.get("count", 1)) * scale)))


def merge_balance_onto_level(raw: dict, bal: dict) -> dict:
    lv = deepcopy(raw)
    for key, val in bal.items():
        if key == "name":
            continue
        lv[key] = val
    return lv


def build_nightmare_block(
    lid: int,
    normal: dict,
    chapter_end: dict,
    count_mult: float,
    intensity: float,
    force_boss_finale: bool,
    hp_scale: float,
    energy: int,
) -> dict:
    is_boss = lid % 5 == 0
    chapter_end_id = int(chapter_end["id"])
    min_waves = min(
        max(len(normal.get("waves", [])) + 1, len(chapter_end.get("waves", [])), 4),
        len(normal.get("waves", [])) + 2,
    )
    if is_boss:
        min_waves = max(min_waves, 5)
    enemy_avg = max(int(normal.get("enemy_avg_level", 1)), int(chapter_end.get("enemy_avg_level", 1)))
    paths = pick_nightmare_paths(lid)
    waves = gen_waves(
        lid,
        is_boss,
        3,
        intensity,
        min_waves=min_waves,
        count_mult=count_mult,
        early_multi_path=True,
        interval_mult=0.90,
        force_boss_finale=force_boss_finale,
        theme_level_id=max(lid, chapter_end_id),
    )
    return {
        "paths": paths,
        "waves": waves,
        "hp_scale": round(float(hp_scale), 3),
        "energy_start": int(energy),
        "enemy_avg_level": enemy_avg,
    }


def attach_nightmare_to_existing() -> None:
    """只给现有 30 关补噩梦布局，不重写普通关。"""
    for idx, template in enumerate(NIGHTMARE_PATH_TEMPLATES):
        validate_path_template(template, f"nightmare template {idx + 1}")

    raw_levels = json.loads(LEVELS_PATH.read_text(encoding="utf-8")).get("levels", [])
    bal = json.loads(BALANCE_PATH.read_text(encoding="utf-8"))
    bal_by_id = {int(row["id"]): row for row in bal.get("levels", [])}
    merged = [merge_balance_onto_level(lv, bal_by_id.get(int(lv["id"]), {})) for lv in raw_levels]
    by_id = {int(lv["id"]): lv for lv in merged}

    reports: list[dict] = []
    for chapter in range(1, 7):
        first_id = (chapter - 1) * 5 + 1
        end_id = chapter * 5
        chapter_end = by_id[end_id]
        tech = expected_tech(end_id + 1)
        end_p = estimate_level_pressure(chapter_end, tech, False)
        for intra, lid in enumerate(range(first_id, end_id + 1)):
            normal = by_id[lid]
            count_mult = 1.18 + intra * 0.03
            intensity = 1.10 + intra * 0.02
            force_boss = lid % 5 == 0
            hp_scale = float(normal.get("hp_scale", 1.0)) * (1.10 + intra * 0.04)
            if intra == 0:
                hp_scale = max(hp_scale, float(chapter_end.get("hp_scale", 1.0)) * 0.70)
            energy = int(normal.get("energy_start", 200)) + 28 + intra * 6
            target_mobs = total_enemy_count(normal) + min(80, max(16, int(total_enemy_count(normal) * 0.20)))
            nm = None
            play = None
            p = None
            for _ in range(28):
                nm = build_nightmare_block(
                    lid, normal, chapter_end, count_mult, intensity, force_boss, hp_scale, energy
                )
                bump_waves_to_count(nm["waves"], target_mobs)
                play = deepcopy(normal)
                play["paths"] = nm["paths"]
                play["waves"] = nm["waves"]
                play["hp_scale"] = nm["hp_scale"]
                play["energy_start"] = nm["energy_start"]
                play["enemy_avg_level"] = nm["enemy_avg_level"]
                p = estimate_level_pressure(play, tech, True)
                full = estimate_level_pressure(play, TECH_FULL, True)
                need_floor = p["ratio"] <= end_p["ratio"] * 1.08
                too_hard = (not full["survive"]) or full["ratio"] > 1.34
                if need_floor:
                    if intra == 0 and not force_boss and too_hard:
                        force_boss = True
                    else:
                        count_mult = min(1.48, count_mult * 1.05)
                        hp_scale *= 1.03
                        target_mobs += 6
                    if too_hard:
                        energy = min(520, energy + 12)
                    continue
                if too_hard:
                    energy = min(520, energy + 14)
                    hp_scale *= 0.96
                    continue
                break
            assert nm is not None and p is not None and play is not None
            raw = next(lv for lv in raw_levels if int(lv["id"]) == lid)
            raw["nightmare"] = nm
            reports.append({
                "id": lid,
                "chapter": chapter,
                "intra": intra,
                "end_ratio": end_p["ratio"],
                "nm_ratio": p["ratio"],
                "nm_full_ratio": estimate_level_pressure(play, TECH_FULL, True)["ratio"],
                "nm_full_survive": estimate_level_pressure(play, TECH_FULL, True)["survive"],
                "normal_enemies": total_enemy_count(normal),
                "nm_enemies": total_enemy_count(play),
                "nm_paths": len(nm["paths"]),
                "nm_waves": len(nm["waves"]),
                "hp_scale": nm["hp_scale"],
                "beats_chapter_end": p["ratio"] > end_p["ratio"],
            })

    LEVELS_PATH.write_text(json.dumps({"levels": raw_levels}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    write_nightmare_report(reports)
    print(f"\nWrote nightmare layouts into {LEVELS_PATH}")
    print(f"Wrote {NM_REPORT_PATH}")


def write_nightmare_report(reports: list[dict]) -> None:
    lines = [
        "# 噩梦难度推演",
        "",
        "噩梦在通关本章后解锁。路径三路四段阶梯；怪物数量高于普通；运行时再叠 HP×1.28 / 移速×1.10。",
        "约束：每章第 1 关噩梦压力 > 本章第 5 关普通。",
        "",
        "| 关 | 章 | 普通怪 | 噩梦怪 | 噩梦波 | 路 | hp | 章末普通 ratio | 噩梦 ratio | 满科技 | 第1>第5 |",
        "|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|:---:|",
    ]
    first_ok = True
    more_mobs = True
    for r in reports:
        mark = "Y" if r["beats_chapter_end"] else "N"
        if r["intra"] == 0 and not r["beats_chapter_end"]:
            first_ok = False
        if r["nm_enemies"] <= r["normal_enemies"]:
            more_mobs = False
        lines.append(
            f"| {r['id']} | {r['chapter']} | {r['normal_enemies']} | {r['nm_enemies']} | {r['nm_waves']} | "
            f"{r['nm_paths']} | {r['hp_scale']:.2f} | {r['end_ratio']:.2f} | {r['nm_ratio']:.2f} | "
            f"{r['nm_full_ratio']:.2f} {'OK' if r['nm_full_survive'] else 'FAIL'} | {mark} |"
        )
    lines += [
        "",
        "## 校验",
        f"- 每章噩梦均 > 第5关普通: **{'PASS' if first_ok else 'FAIL'}**",
        f"- 噩梦怪物数 > 普通: **{'PASS' if more_mobs else 'FAIL'}**",
        "",
    ]
    NM_REPORT_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))


def balance_params(level_id: int, is_boss: bool) -> dict:
    enemy_avg = min(14, 1 + (level_id - 1) // 2)
    chapter = (level_id - 1) // 5 + 1  # 1..6
    ports = 1 if level_id == 1 else (2 if level_id <= 4 else 3)

    if level_id == 1:
        hp = 0.90
        intensity = 0.78
        energy = 220
    elif is_boss:
        # 章节首领：血量陡升，开局金只比邻关多一点，逼出科技 DPS
        hp = 2.35 + (chapter - 1) * 0.42
        intensity = 1.18 + (chapter - 1) * 0.10
        energy = 222 + chapter * 8
    elif level_id <= 4:
        hp = 1.12 + (level_id - 2) * 0.10
        intensity = 1.12 + (level_id - 2) * 0.10
        energy = 198 + level_id * 5
    else:
        intra = (level_id - 1) % 5
        hp = 1.35 + (level_id - 6) * 0.085 + intra * 0.04
        intensity = 1.18 + (level_id - 6) * 0.045
        energy = 200 + level_id * 4

    return {
        "enemy_avg_level": enemy_avg,
        "hp_scale": round(hp, 3),
        "energy_start": int(energy),
        "ports": ports,
        "intensity": intensity,
        "wave_count": 0,
        "spawn_port_count": ports,
        "level_rank": level_id,
    }


def tune_levels() -> tuple[list[dict], list[dict], list[dict]]:
    """生成并微调 intensity/hp_scale，使曲线满足约束。"""
    levels = []
    bal_rows = []
    reports = []

    for lid in range(1, 31):
        is_boss = lid % 5 == 0
        bp = balance_params(lid, is_boss)
        name, tip = NAMES[lid]
        paths = pick_paths(lid, bp["ports"])
        waves = gen_waves(lid, is_boss, bp["ports"], bp["intensity"])
        level = {
            "id": lid,
            "name": name,
            "intro": tip,
            "tip": tip,
            "paths": paths,
            "waves": waves,
            "hp_scale": bp["hp_scale"],
            "energy_start": bp["energy_start"],
            "enemy_avg_level": bp["enemy_avg_level"],
        }
        if is_boss:
            level["is_boss_level"] = True

        exp_tech = expected_tech(lid)

        # 微调循环
        for _ in range(36):
            level["waves"] = gen_waves(lid, is_boss, bp["ports"], bp["intensity"])
            level["hp_scale"] = bp["hp_scale"]
            level["energy_start"] = bp["energy_start"]
            level["enemy_avg_level"] = bp["enemy_avg_level"]
            none = estimate_level_pressure(level, TECH_NONE)
            exp = estimate_level_pressure(level, exp_tech)
            full = estimate_level_pressure(level, TECH_FULL)

            ok = True
            if lid == 1:
                if not none["survive"] or none["ratio"] > 0.55:
                    bp["hp_scale"] *= 0.92
                    bp["intensity"] *= 0.94
                    ok = False
                elif none["ratio"] < 0.28:
                    bp["intensity"] *= 1.05
                    ok = False
            elif is_boss:
                # 章节首领：无科技必败；过关科技可过；满科技可过
                # 只用 hp/intensity，不开局金——加金会让无科技也变好打
                if none["survive"] or none["est_leaks"] < 10.0:
                    bp["hp_scale"] *= 1.07
                    bp["intensity"] *= 1.03
                    ok = False
                elif not full["survive"] or full["ratio"] > 1.30:
                    bp["hp_scale"] *= 0.95
                    bp["intensity"] *= 0.96
                    ok = False
                elif not exp["survive"] or exp["est_leaks"] >= 9.5:
                    if none["est_leaks"] > 11.5:
                        bp["hp_scale"] *= 0.97
                    else:
                        bp["hp_scale"] *= 0.985
                    ok = False
                elif exp["ratio"] < 0.92 and none["est_leaks"] >= 13:
                    bp["hp_scale"] *= 1.025
                    ok = False
            elif lid <= 4:
                if not none["survive"]:
                    bp["intensity"] *= 0.94
                    bp["hp_scale"] *= 0.96
                    ok = False
                elif none["ratio"] < 0.72:
                    bp["intensity"] *= 1.07
                    bp["hp_scale"] *= 1.04
                    ok = False
                elif none["ratio"] > 1.05:
                    bp["hp_scale"] *= 0.96
                    ok = False
                if not full["survive"]:
                    bp["intensity"] *= 0.94
                    ok = False
            elif lid <= 9:
                if not full["survive"] or full["ratio"] > 1.28:
                    bp["hp_scale"] *= 0.94
                    bp["intensity"] *= 0.95
                    ok = False
                elif lid <= 7 and none["ratio"] < 1.08:
                    bp["intensity"] *= 1.06
                    bp["hp_scale"] *= 1.04
                    ok = False
                elif lid >= 8 and (none["survive"] and none["est_leaks"] < 8):
                    bp["hp_scale"] *= 1.05
                    bp["intensity"] *= 1.03
                    ok = False
            elif lid <= 14:
                if not full["survive"] or full["ratio"] > 1.30:
                    bp["hp_scale"] *= 0.93
                    bp["intensity"] *= 0.95
                    ok = False
                elif none["survive"] or none["est_leaks"] < 10:
                    bp["intensity"] *= 1.07
                    bp["hp_scale"] *= 1.05
                    ok = False
                elif full["ratio"] < 0.82:
                    bp["intensity"] *= 1.04
                    ok = False
            else:
                if not full["survive"] or full["ratio"] > 1.28:
                    bp["hp_scale"] *= 0.90
                    bp["intensity"] *= 0.92
                    ok = False
                elif none["survive"] or none["ratio"] < 1.55:
                    bp["intensity"] *= 1.06
                    bp["hp_scale"] *= 1.04
                    ok = False
                elif full["ratio"] < 0.90:
                    bp["intensity"] *= 1.03
                    ok = False
            if ok:
                break
            bp["hp_scale"] = max(0.80 if lid == 1 else 1.00, min(5.4, bp["hp_scale"]))
            bp["intensity"] = max(0.55, min(3.4, bp["intensity"]))
            energy_cap = 270 if is_boss and lid <= 15 else (300 if is_boss else 360)
            bp["energy_start"] = max(180, min(energy_cap, int(bp["energy_start"])))

        level["waves"] = gen_waves(lid, is_boss, bp["ports"], bp["intensity"])
        level["hp_scale"] = round(float(bp["hp_scale"]), 3)
        level["energy_start"] = int(bp["energy_start"])
        level["enemy_avg_level"] = bp["enemy_avg_level"]

        none = estimate_level_pressure(level, TECH_NONE)
        exp = estimate_level_pressure(level, expected_tech(lid))
        full = estimate_level_pressure(level, TECH_FULL)
        levels.append(level)
        bal_rows.append({
            "id": lid,
            "name": name,
            "level_rank": lid,
            "wave_count": len(level["waves"]),
            "spawn_port_count": bp["ports"],
            "enemy_avg_level": bp["enemy_avg_level"],
            "hp_scale": round(float(level["hp_scale"]), 3),
            "energy_start": int(level["energy_start"]),
        })
        reports.append({
            "id": lid,
            "boss": is_boss,
            "none": none,
            "exp": exp,
            "full": full,
            "hp_scale": level["hp_scale"],
            "energy_start": int(level["energy_start"]),
            "enemy_avg_level": level["enemy_avg_level"],
            "waves": len(level["waves"]),
        })
    return levels, bal_rows, reports


def write_report(reports: list[dict]) -> None:
    lines = [
        "# 30 关难度推演报告",
        "",
        "判定：`ratio` = 敌方有效血量压力 / 我方预计清场能力（>1 表示偏难）。",
        "`est_leaks` 为估算漏怪；`survive` 表示估算漏怪 < 船体。",
        "",
        "无科技 = 科技树全 0。过关科技 = 此前每关三星 +12 合金、火力优先点。",
        "满科技 = 三条分支点满（攻+36%、攻速+14%、暴击率+16%、暴伤+50%、减速+20%）。",
        "",
        "| 关 | Boss | hp_scale | 开局金 | 无科技 | 过关科技 | 满科技 |",
        "|---:|:---:|---:|---:|:---:|:---:|:---:|",
    ]
    for r in reports:
        n, e, f = r["none"], r["exp"], r["full"]
        def cell(p: dict) -> str:
            return f"{p['ratio']:.2f} / 漏{p['est_leaks']:.1f} / {'OK' if p['survive'] else 'FAIL'}"
        lines.append(
            f"| {r['id']} | {'Y' if r['boss'] else ''} | {r['hp_scale']:.2f} | {r.get('energy_start', 0)} | "
            f"{cell(n)} | {cell(e)} | {cell(f)} |"
        )
    l1_ok = reports[0]["none"]["survive"] and reports[0]["none"]["ratio"] <= 0.60
    rest_harder = all(r["none"]["ratio"] >= 0.65 for r in reports if r["id"] >= 2)
    boss_none_fail = all(not r["none"]["survive"] for r in reports if r["boss"])
    boss_exp_ok = all(r["exp"]["survive"] for r in reports if r["boss"])
    full_ok = all(r["full"]["survive"] for r in reports)
    lines += [
        "",
        "## 校验",
        f"- 第1关教学可过: **{'PASS' if l1_ok else 'FAIL'}**",
        f"- 第2关起无科技压力≥0.65: **{'PASS' if rest_harder else 'FAIL'}**",
        f"- 章节Boss无科技不可过: **{'PASS' if boss_none_fail else 'FAIL'}**",
        f"- 章节Boss过关科技可过: **{'PASS' if boss_exp_ok else 'FAIL'}**",
        f"- 满科技全程可过: **{'PASS' if full_ok else 'FAIL'}**",
        "",
    ]
    REPORT_PATH.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))


def main() -> None:
    for idx, template in enumerate(PATH_TEMPLATES):
        validate_path_template(template, f"template {idx + 1}")

    levels, bal_rows, reports = tune_levels()

    LEVELS_PATH.write_text(json.dumps({"levels": levels}, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    bal = json.loads(BALANCE_PATH.read_text(encoding="utf-8"))
    bal["levels"] = bal_rows
    BALANCE_PATH.write_text(json.dumps(bal, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    unlock = {
        "starter_towers": ["pulse", "hammer", "prism"],
        "tower_unlocks": [
            {"tower_id": "gravity", "after_level": 4, "hint": "通关第4关后解锁"},
            {"tower_id": "mine", "after_level": 7, "hint": "通关第7关后解锁"},
            {"tower_id": "relay", "after_level": 9, "hint": "通关第9关后解锁"},
            {"tower_id": "arc", "after_level": 11, "hint": "通关第11关后解锁"},
            {"tower_id": "bastion", "after_level": 14, "hint": "通关第14关后解锁"},
            {"tower_id": "tempest", "after_level": 17, "hint": "通关第17关后解锁"},
            {"tower_id": "frostline", "after_level": 20, "hint": "通关第20关后解锁"},
            {"tower_id": "chrono", "after_level": 23, "hint": "通关第23关后解锁"},
        ],
        "enemy_first_level": {
            "scout": 1,
            "skitter": 1,
            "armor": 2,
            "shield": 3,
            "splitter": 4,
            "hornet": 4,
            "moth": 7,
            "bulwark": 8,
            "bomber": 12,
            "boss": 5,
            "volt_mite": 6,
            "razorback": 8,
            "crystal_guard": 10,
            "broodling": 12,
            "phase_wisp": 10,
            "sunskipper": 16,
            "null_drone": 22,
            "siege_crawler": 18,
            "repair_beetle": 16,
            "mirror_hydra": 22,
            "boss_warden": 5,
            "boss_siren": 10,
            "boss_colossus": 15,
            "boss_swarmcore": 20,
            "boss_singularity": 25,
        },
    }
    UNLOCK_PATH.write_text(json.dumps(unlock, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")

    write_report(reports)
    print(f"\nWrote {LEVELS_PATH}")
    print(f"Wrote {BALANCE_PATH} levels[]")
    print(f"Wrote {REPORT_PATH}")
    attach_nightmare_to_existing()


if __name__ == "__main__":
    import sys

    if "--nightmare-only" in sys.argv:
        attach_nightmare_to_existing()
    else:
        main()
