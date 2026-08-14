#!/usr/bin/env python3
"""
战斗平衡表：Excel ↔ JSON 同步

编辑 data/combat_balance.xlsx，保存后 Godot 编辑器插件会自动同步：
  - combat_balance.json（塔 / 敌人 / 关卡 meta）
  - levels.json（关卡波次、路径开放波次、能量/HP 缩放）

手动运行:
  python3 tools/sync_combat_balance.py          # xlsx → json
  python3 tools/sync_combat_balance.py --init   # 从 json 生成 xlsx
"""

from __future__ import annotations

import argparse
import json
import sys
from collections import defaultdict
from pathlib import Path

try:
    from openpyxl import Workbook, load_workbook
    from openpyxl.styles import Font, PatternFill
except ImportError:
    print("缺少 openpyxl，请先运行: pip3 install -r tools/requirements.txt", file=sys.stderr)
    sys.exit(1)

ROOT = Path(__file__).resolve().parent.parent
XLSX_PATH = ROOT / "data" / "combat_balance.xlsx"
JSON_PATH = ROOT / "data" / "combat_balance.json"
LEVELS_PATH = ROOT / "data" / "levels.json"

STAT_COLS = [
    ("attack", "攻击"),
    ("attack_speed", "攻速"),
    ("crit_rate", "暴击率"),
    ("crit_damage", "暴击伤害"),
    ("max_targets", "最大目标"),
    ("aoe_range_cells", "AOE范围"),
    ("slow_on_hit", "减速"),
    ("split_shots", "分裂弹"),
    ("range_bonus_cells", "射程加成"),
    ("buff_nearby", "相邻增益"),
    ("armor_pierce", "穿甲"),
    ("shield_pierce", "穿盾"),
    ("execute_hp_ratio", "斩杀血线"),
    ("cone_angle_deg", "扇角"),
]

WAVE_HEADERS = [
    "关卡ID",
    "波次",
    "活跃路径数",
    "清波能量",
    "清波合金",
    "敌人ID",
    "数量",
    "出怪间隔",
    "路径",
]

PATH_HEADERS = ["关卡ID", "路径ID", "开放波次", "说明"]


def _cell_val(raw):
    if raw is None:
        return None
    if isinstance(raw, str) and raw.strip() == "":
        return None
    return raw


def _to_number(raw, as_int: bool = False):
    val = _cell_val(raw)
    if val is None:
        return None
    if isinstance(val, bool):
        return int(val) if as_int else float(val)
    if isinstance(val, (int, float)):
        return int(val) if as_int else float(val)
    text = str(val).strip()
    if text == "":
        return None
    num = float(text)
    return int(num) if as_int and num == int(num) else num


def _style_header(ws, headers: list[str]) -> None:
    ws.append(headers)
    header_font = Font(bold=True, color="FFFFFF")
    header_fill = PatternFill("solid", fgColor="2B579A")
    for col in range(1, len(headers) + 1):
        cell = ws.cell(row=1, column=col)
        cell.font = header_font
        cell.fill = header_fill
    ws.freeze_panes = "A2"


def _read_rows(ws) -> list[dict]:
    rows = list(ws.iter_rows(values_only=True))
    if len(rows) < 2:
        return []
    headers = [str(h).strip() if h is not None else "" for h in rows[0]]
    out: list[dict] = []
    for row in rows[1:]:
        if row is None or all(_cell_val(c) is None for c in row):
            continue
        item = {}
        for i, key in enumerate(headers):
            if not key:
                continue
            if i < len(row):
                item[key] = row[i]
        out.append(item)
    return out


def _load_levels_layout() -> list[dict]:
    if not LEVELS_PATH.exists():
        return []
    data = json.loads(LEVELS_PATH.read_text(encoding="utf-8"))
    return data.get("levels", [])


def _export_wave_sheet(wb: Workbook, layout_levels: list[dict]) -> None:
    ws = wb.create_sheet("关卡_波次")
    _style_header(ws, WAVE_HEADERS)
    for lv in sorted(layout_levels, key=lambda x: int(x.get("id", 0))):
        lid = lv.get("id", 0)
        for wave in lv.get("waves", []):
            wi = wave.get("wave_index", 0)
            active = wave.get("active_paths", 1)
            reward_e = wave.get("clear_reward_energy", 0)
            reward_a = wave.get("clear_reward_alloy", 0)
            for sp in wave.get("spawns", []):
                ws.append([
                    lid,
                    wi,
                    active,
                    reward_e,
                    reward_a,
                    sp.get("enemy", "scout"),
                    sp.get("count", 1),
                    sp.get("interval", 0.8),
                    sp.get("path", "A"),
                ])
    for col, w in zip("ABCDEFGHI", [8, 6, 10, 10, 10, 10, 6, 10, 6]):
        ws.column_dimensions[col].width = w


def _export_path_sheet(wb: Workbook, layout_levels: list[dict]) -> None:
    ws = wb.create_sheet("关卡_路径")
    _style_header(ws, PATH_HEADERS)
    for lv in sorted(layout_levels, key=lambda x: int(x.get("id", 0))):
        lid = lv.get("id", 0)
        for pid in sorted(lv.get("paths", {}).keys()):
            pdef = lv["paths"][pid]
            ws.append([lid, pid, pdef.get("from_wave", 1), ""])
    for col, w in zip("ABCD", [8, 8, 10, 20]):
        ws.column_dimensions[col].width = w


def json_to_xlsx(data: dict, layout_levels: list[dict] | None = None) -> None:
    if layout_levels is None:
        layout_levels = _load_levels_layout()

    wb = Workbook()
    wb.remove(wb.active)

    ws_cfg = wb.create_sheet("配置")
    _style_header(ws_cfg, ["键", "值", "说明"])
    ratios = data.get("upgrade_cost_ratio", {})
    ws_cfg.append(["to_level_2", ratios.get("to_level_2", 0.5), "升到2级费用 = 建造费 × 此值"])
    ws_cfg.append(["to_level_3", ratios.get("to_level_3", 1.0), "升到3级费用 = 建造费 × 此值"])
    ws_cfg.column_dimensions["A"].width = 16
    ws_cfg.column_dimensions["B"].width = 10
    ws_cfg.column_dimensions["C"].width = 36

    ws_base = wb.create_sheet("塔_基础")
    _style_header(ws_base, ["塔ID", "名称", "建造费用", "射程格", "生命值", "防御", "对空", "优先打飞"])
    for t in data.get("towers", []):
        ws_base.append([
            t.get("id", ""),
            t.get("name", ""),
            t.get("build_cost", 0),
            t.get("range_cells", 0),
            t.get("hp", 0),
            t.get("defense", 0),
            1 if t.get("hits_flying", False) else 0,
            1 if t.get("prefer_flying", False) else 0,
        ])
    for col, w in zip("ABCDEFGH", [12, 14, 10, 10, 10, 8, 8, 10]):
        ws_base.column_dimensions[col].width = w

    combat_headers = ["塔ID", "分支ID", "等级", "分支名", "分支说明"] + [cn for _, cn in STAT_COLS]
    ws_combat = wb.create_sheet("塔_战斗")
    _style_header(ws_combat, combat_headers)
    stat_keys = [k for k, _ in STAT_COLS]

    for t in data.get("towers", []):
        tid = t.get("id", "")
        l1 = t.get("level_1", {})
        row = [tid, "", 1, "", ""]
        for key in stat_keys:
            row.append(l1.get(key, 0) if key in l1 else "")
        ws_combat.append(row)

        for bid, branch in t.get("branches", {}).items():
            for lvl_key, lvl_num in [("level_2", 2), ("level_3", 3)]:
                stats = branch.get(lvl_key, {})
                row = [
                    tid,
                    bid,
                    lvl_num,
                    branch.get("name", "") if lvl_num == 2 else "",
                    branch.get("tip", "") if lvl_num == 2 else "",
                ]
                for key in stat_keys:
                    row.append(stats.get(key, 0) if key in stats else "")
                ws_combat.append(row)

    ws_combat.column_dimensions["A"].width = 12
    ws_combat.column_dimensions["B"].width = 12
    ws_combat.column_dimensions["E"].width = 22

    ws_enemy = wb.create_sheet("敌人")
    _style_header(
        ws_enemy,
        ["敌人ID", "名称", "生命", "攻击", "防御", "移速", "金币", "漏怪伤害", "分裂数", "分裂生命比", "护盾生命"],
    )
    for e in data.get("enemies", []):
        ws_enemy.append([
            e.get("id", ""),
            e.get("name", ""),
            e.get("hp", 0),
            e.get("attack", 0),
            e.get("defense", 0),
            e.get("move_speed", 0),
            e.get("gold_drop", 0),
            e.get("leak_damage", 0),
            e.get("split_count", ""),
            e.get("split_hp_ratio", ""),
            e.get("shield_hp", ""),
        ])

    ws_level = wb.create_sheet("关卡")
    _style_header(
        ws_level,
        ["关卡ID", "名称", "难度等级", "波次数", "出生口数", "敌人平均等级", "生命缩放", "初始能量"],
    )
    for lv in data.get("levels", []):
        ws_level.append([
            lv.get("id", 0),
            lv.get("name", ""),
            lv.get("level_rank", 0),
            lv.get("wave_count", 0),
            lv.get("spawn_port_count", 0),
            lv.get("enemy_avg_level", 0),
            lv.get("hp_scale", 1.0),
            lv.get("energy_start", 0),
        ])

    _export_wave_sheet(wb, layout_levels)
    _export_path_sheet(wb, layout_levels)

    XLSX_PATH.parent.mkdir(parents=True, exist_ok=True)
    wb.save(XLSX_PATH)
    print(f"已生成 Excel: {XLSX_PATH}")


def _stats_from_row(row: dict) -> dict:
    stats: dict = {}
    cn_to_key = {cn: key for key, cn in STAT_COLS}
    for cn, key in cn_to_key.items():
        val = _to_number(row.get(cn))
        if val is None:
            continue
        if key in ("max_targets", "split_shots"):
            stats[key] = int(val)
        else:
            stats[key] = float(val)
    return stats


def _parse_combat_balance(wb) -> dict:
    ratios: dict = {"to_level_2": 0.5, "to_level_3": 1.0}
    if "配置" in wb.sheetnames:
        for row in _read_rows(wb["配置"]):
            key = str(_cell_val(row.get("键")) or "").strip()
            if key:
                ratios[key] = _to_number(row.get("值"), as_int=False)

    tower_base: dict[str, dict] = {}
    if "塔_基础" in wb.sheetnames:
        for row in _read_rows(wb["塔_基础"]):
            tid = str(_cell_val(row.get("塔ID")) or "").strip()
            if not tid:
                continue
            tower_base[tid] = {
                "id": tid,
                "name": str(_cell_val(row.get("名称")) or tid),
                "build_cost": int(_to_number(row.get("建造费用"), as_int=True) or 0),
                "range_cells": float(_to_number(row.get("射程格")) or 0),
                "hp": int(_to_number(row.get("生命值"), as_int=True) or 0),
                "defense": int(_to_number(row.get("防御"), as_int=True) or 0),
                "hits_flying": bool(int(_to_number(row.get("对空"), as_int=True) or 0)),
                "prefer_flying": bool(int(_to_number(row.get("优先打飞"), as_int=True) or 0)),
                "level_1": {},
                "branches": {},
            }

    if "塔_战斗" in wb.sheetnames:
        for row in _read_rows(wb["塔_战斗"]):
            tid = str(_cell_val(row.get("塔ID")) or "").strip()
            if not tid:
                continue
            if tid not in tower_base:
                tower_base[tid] = {
                    "id": tid,
                    "name": tid,
                    "build_cost": 100,
                    "range_cells": 3.0,
                    "hp": 80,
                    "defense": 0,
                    "level_1": {},
                    "branches": {},
                }
            level = int(_to_number(row.get("等级"), as_int=True) or 1)
            branch_id = str(_cell_val(row.get("分支ID")) or "").strip()
            stats = _stats_from_row(row)

            if level <= 1:
                tower_base[tid]["level_1"] = stats
            else:
                if not branch_id:
                    print(f"警告: 塔 {tid} 等级 {level} 缺少分支ID，已跳过", file=sys.stderr)
                    continue
                branches = tower_base[tid]["branches"]
                if branch_id not in branches:
                    branches[branch_id] = {
                        "name": str(_cell_val(row.get("分支名")) or branch_id),
                        "tip": str(_cell_val(row.get("分支说明")) or ""),
                    }
                else:
                    name = _cell_val(row.get("分支名"))
                    tip = _cell_val(row.get("分支说明"))
                    if name:
                        branches[branch_id]["name"] = str(name)
                    if tip:
                        branches[branch_id]["tip"] = str(tip)
                branches[branch_id][f"level_{level}"] = stats

    towers = list(tower_base.values())
    towers.sort(key=lambda t: t.get("id", ""))

    enemies: list[dict] = []
    if "敌人" in wb.sheetnames:
        for row in _read_rows(wb["敌人"]):
            eid = str(_cell_val(row.get("敌人ID")) or "").strip()
            if not eid:
                continue
            enemy = {
                "id": eid,
                "name": str(_cell_val(row.get("名称")) or eid),
                "hp": int(_to_number(row.get("生命"), as_int=True) or 0),
                "attack": int(_to_number(row.get("攻击"), as_int=True) or 0),
                "defense": int(_to_number(row.get("防御"), as_int=True) or 0),
                "move_speed": float(_to_number(row.get("移速")) or 0),
                "gold_drop": int(_to_number(row.get("金币"), as_int=True) or 0),
                "leak_damage": int(_to_number(row.get("漏怪伤害"), as_int=True) or 0),
            }
            for opt, col in [
                ("split_count", "分裂数"),
                ("split_hp_ratio", "分裂生命比"),
                ("shield_hp", "护盾生命"),
            ]:
                val = _to_number(row.get(col))
                if val is not None:
                    enemy[opt] = int(val) if opt == "split_count" else float(val)
            enemies.append(enemy)

    levels: list[dict] = []
    if "关卡" in wb.sheetnames:
        for row in _read_rows(wb["关卡"]):
            lid = _to_number(row.get("关卡ID"), as_int=True)
            if lid is None:
                continue
            levels.append({
                "id": int(lid),
                "name": str(_cell_val(row.get("名称")) or ""),
                "level_rank": int(_to_number(row.get("难度等级"), as_int=True) or 0),
                "wave_count": int(_to_number(row.get("波次数"), as_int=True) or 0),
                "spawn_port_count": int(_to_number(row.get("出生口数"), as_int=True) or 0),
                "enemy_avg_level": int(_to_number(row.get("敌人平均等级"), as_int=True) or 0),
                "hp_scale": float(_to_number(row.get("生命缩放")) or 1.0),
                "energy_start": int(_to_number(row.get("初始能量"), as_int=True) or 0),
            })
    levels.sort(key=lambda lv: lv.get("id", 0))

    return {
        "upgrade_cost_ratio": ratios,
        "towers": towers,
        "enemies": enemies,
        "levels": levels,
    }


def _parse_waves(wb) -> dict[int, list[dict]]:
    waves_by_level: dict[int, list[dict]] = {}
    if "关卡_波次" not in wb.sheetnames:
        return waves_by_level

    wave_meta: dict[tuple[int, int], dict] = {}
    for row in _read_rows(wb["关卡_波次"]):
        lid_raw = _to_number(row.get("关卡ID"), as_int=True)
        wi_raw = _to_number(row.get("波次"), as_int=True)
        if lid_raw is None or wi_raw is None:
            continue
        lid = int(lid_raw)
        wi = int(wi_raw)
        key = (lid, wi)
        if key not in wave_meta:
            wave_meta[key] = {
                "wave_index": wi,
                "active_paths": int(_to_number(row.get("活跃路径数"), as_int=True) or 1),
                "clear_reward_energy": int(_to_number(row.get("清波能量"), as_int=True) or 0),
                "clear_reward_alloy": int(_to_number(row.get("清波合金"), as_int=True) or 0),
                "spawns": [],
            }
        eid = str(_cell_val(row.get("敌人ID")) or "").strip()
        if not eid:
            continue
        wave_meta[key]["spawns"].append({
            "enemy": eid,
            "count": int(_to_number(row.get("数量"), as_int=True) or 1),
            "interval": float(_to_number(row.get("出怪间隔")) or 0.8),
            "path": str(_cell_val(row.get("路径")) or "A").strip().upper(),
        })

    for (lid, _wi), wave in sorted(wave_meta.items(), key=lambda item: (item[0][0], item[0][1])):
        waves_by_level.setdefault(lid, []).append(wave)

    return waves_by_level


def _parse_path_unlocks(wb) -> dict[tuple[int, str], int]:
    unlocks: dict[tuple[int, str], int] = {}
    if "关卡_路径" not in wb.sheetnames:
        return unlocks
    for row in _read_rows(wb["关卡_路径"]):
        lid_raw = _to_number(row.get("关卡ID"), as_int=True)
        pid = str(_cell_val(row.get("路径ID")) or "").strip().upper()
        from_wave = _to_number(row.get("开放波次"), as_int=True)
        if lid_raw is None or not pid or from_wave is None:
            continue
        unlocks[(int(lid_raw), pid)] = int(from_wave)
    return unlocks


def _apply_levels_updates(
    combat_levels: list[dict],
    waves_by_level: dict[int, list[dict]],
    path_unlocks: dict[tuple[int, str], int],
) -> int:
    if not LEVELS_PATH.exists():
        print(f"警告: 找不到 {LEVELS_PATH}", file=sys.stderr)
        return 0

    level_data = json.loads(LEVELS_PATH.read_text(encoding="utf-8"))
    layout_levels: list[dict] = level_data.get("levels", [])
    bal_by_id = {int(lv["id"]): lv for lv in combat_levels}
    updated = 0

    for lv in layout_levels:
        lid = int(lv.get("id", 0))
        changed = False

        if lid in waves_by_level:
            lv["waves"] = waves_by_level[lid]
            changed = True

        paths: dict = lv.get("paths", {})
        for (plid, pid), from_wave in path_unlocks.items():
            if plid == lid and pid in paths:
                paths[pid]["from_wave"] = from_wave
                changed = True

        if lid in bal_by_id:
            bal = bal_by_id[lid]
            for key in ("energy_start", "hp_scale"):
                if key in bal:
                    lv[key] = bal[key]
                    changed = True
            if bal.get("name"):
                lv["name"] = bal["name"]
                changed = True

        if changed:
            updated += 1

    LEVELS_PATH.write_text(
        json.dumps(level_data, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return updated


def xlsx_to_all() -> tuple[dict, int]:
    if not XLSX_PATH.exists():
        raise FileNotFoundError(f"找不到 {XLSX_PATH}，请先运行 --init")

    wb = load_workbook(XLSX_PATH, data_only=True)
    combat = _parse_combat_balance(wb)
    waves = _parse_waves(wb)
    paths = _parse_path_unlocks(wb)
    levels_updated = _apply_levels_updates(combat.get("levels", []), waves, paths)
    return combat, levels_updated


def write_json(data: dict) -> None:
    JSON_PATH.write_text(
        json.dumps(data, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"已写入 JSON: {JSON_PATH}")


def main() -> int:
    parser = argparse.ArgumentParser(description="战斗平衡表 Excel ↔ JSON")
    parser.add_argument(
        "--init",
        action="store_true",
        help="从 combat_balance.json + levels.json 生成 combat_balance.xlsx",
    )
    args = parser.parse_args()

    if args.init:
        if not JSON_PATH.exists():
            print(f"找不到 {JSON_PATH}", file=sys.stderr)
            return 1
        data = json.loads(JSON_PATH.read_text(encoding="utf-8"))
        layout_levels = _load_levels_layout()
        json_to_xlsx(data, layout_levels)
        return 0

    combat, levels_updated = xlsx_to_all()
    write_json(combat)
    if levels_updated:
        print(f"已写入关卡: {LEVELS_PATH}（更新 {levels_updated} 关）")
    else:
        print(f"关卡布局未变: {LEVELS_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
