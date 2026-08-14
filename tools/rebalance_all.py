#!/usr/bin/env python3
"""全量重做塔防难度曲线，并自测 L1–L10。

设计原则（参考常见 TD）：
- 清波后约能买 1 座有用塔（≈1.0–1.3× 廉价塔造价）
- 敌 HP 温和成长，避免「等级倍率 × hp_scale」双重暴涨
- 多路开放延后；尖峰波后留喘息波
- 无科技也应能通关（科技是舒适度，不是硬门槛）
"""

from __future__ import annotations

import json
import math
from copy import deepcopy
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BALANCE_PATH = ROOT / "data" / "combat_balance.json"
LEVELS_PATH = ROOT / "data" / "levels.json"

# 敌人等级倍率（与 CombatStats 一致，会同步改脚本）
LEVEL_MULT_PER_RANK = 0.06


def level_mult(enemy_level: int) -> float:
    return 1.0 + max(0, enemy_level - 1) * LEVEL_MULT_PER_RANK


# ---------------------------------------------------------------------------
# Balance tables
# ---------------------------------------------------------------------------

BALANCE = {
    "upgrade_cost_ratio": {"to_level_2": 0.5, "to_level_3": 1.0},
    "towers": [
        {
            "id": "pulse",
            "name": "机枪塔",
            "build_cost": 80,
            "range_cells": 1.5,
            "hp": 80,
            "defense": 0,
            "level_1": {
                "attack": 10,
                "attack_speed": 4.0,
                "crit_rate": 0.05,
                "crit_damage": 1.5,
                "max_targets": 1,
                "aoe_range_cells": 0.0,
            },
            "branches": {
                "rapid": {
                    "name": "速射",
                    "tip": "射速大幅提升",
                    "level_2": {
                        "attack": 12,
                        "attack_speed": 5.5,
                        "crit_rate": 0.08,
                        "crit_damage": 1.5,
                        "max_targets": 1,
                        "aoe_range_cells": 0.0,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 16,
                        "attack_speed": 6.5,
                        "crit_rate": 0.12,
                        "crit_damage": 1.8,
                        "max_targets": 2,
                        "aoe_range_cells": 0.0,
                        "slow_on_hit": 0.0,
                        "split_shots": 2,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                },
                "frost": {
                    "name": "寒霜",
                    "tip": "攻击附带减速",
                    "level_2": {
                        "attack": 11,
                        "attack_speed": 4.2,
                        "crit_rate": 0.05,
                        "crit_damage": 1.5,
                        "max_targets": 1,
                        "aoe_range_cells": 0.0,
                        "slow_on_hit": 0.28,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 14,
                        "attack_speed": 4.8,
                        "crit_rate": 0.08,
                        "crit_damage": 1.6,
                        "max_targets": 1,
                        "aoe_range_cells": 1.0,
                        "slow_on_hit": 0.4,
                        "split_shots": 0,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                    },
                },
            },
        },
        {
            "id": "hammer",
            "name": "重炮塔",
            "build_cost": 140,
            "range_cells": 2.0,
            "hp": 120,
            "defense": 2,
            "level_1": {
                "attack": 55,
                "attack_speed": 0.7,
                "crit_rate": 0.1,
                "crit_damage": 2.0,
                "max_targets": 1,
                "aoe_range_cells": 0.0,
            },
            "branches": {
                "siege": {
                    "name": "攻城",
                    "tip": "对高护甲额外伤害",
                    "level_2": {
                        "attack": 70,
                        "attack_speed": 0.75,
                        "crit_rate": 0.12,
                        "crit_damage": 2.2,
                        "max_targets": 1,
                        "aoe_range_cells": 0.0,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                        "armor_pierce": 0.35,
                    },
                    "level_3": {
                        "attack": 95,
                        "attack_speed": 0.85,
                        "crit_rate": 0.18,
                        "crit_damage": 2.5,
                        "max_targets": 1,
                        "aoe_range_cells": 1.0,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                        "armor_pierce": 0.55,
                    },
                },
                "blast": {
                    "name": "爆破",
                    "tip": "范围爆炸伤害",
                    "level_2": {
                        "attack": 60,
                        "attack_speed": 0.65,
                        "crit_rate": 0.08,
                        "crit_damage": 1.8,
                        "max_targets": 3,
                        "aoe_range_cells": 1.5,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                        "armor_pierce": 0.0,
                    },
                    "level_3": {
                        "attack": 80,
                        "attack_speed": 0.7,
                        "crit_rate": 0.1,
                        "crit_damage": 2.0,
                        "max_targets": 5,
                        "aoe_range_cells": 2.0,
                        "slow_on_hit": 0.1,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                        "armor_pierce": 0.0,
                    },
                },
            },
        },
        {
            "id": "prism",
            "name": "激光塔",
            "build_cost": 100,
            "range_cells": 1.75,
            "hp": 90,
            "defense": 0,
            "level_1": {
                "attack": 8,
                "attack_speed": 5.0,
                "crit_rate": 0.0,
                "crit_damage": 1.5,
                "max_targets": 1,
                "aoe_range_cells": 0.0,
                "shield_pierce": 0.25,
            },
            "branches": {
                "pierce": {
                    "name": "穿盾",
                    "tip": "强化破盾",
                    "level_2": {
                        "attack": 10,
                        "attack_speed": 5.2,
                        "crit_rate": 0.05,
                        "crit_damage": 1.6,
                        "max_targets": 1,
                        "aoe_range_cells": 0.0,
                        "shield_pierce": 0.5,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 14,
                        "attack_speed": 5.8,
                        "crit_rate": 0.1,
                        "crit_damage": 1.8,
                        "max_targets": 2,
                        "aoe_range_cells": 0.0,
                        "shield_pierce": 0.75,
                        "slow_on_hit": 0.0,
                        "split_shots": 2,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                    },
                },
                "overload": {
                    "name": "过载",
                    "tip": "高伤害低射速",
                    "level_2": {
                        "attack": 14,
                        "attack_speed": 3.8,
                        "crit_rate": 0.15,
                        "crit_damage": 2.0,
                        "max_targets": 1,
                        "aoe_range_cells": 0.0,
                        "shield_pierce": 0.35,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 22,
                        "attack_speed": 4.2,
                        "crit_rate": 0.2,
                        "crit_damage": 2.4,
                        "max_targets": 1,
                        "aoe_range_cells": 1.0,
                        "shield_pierce": 0.45,
                        "slow_on_hit": 0.0,
                        "split_shots": 3,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                },
            },
        },
        {
            "id": "gravity",
            "name": "减速塔",
            "build_cost": 110,
            "range_cells": 1.5,
            "hp": 100,
            "defense": 1,
            "level_1": {
                "attack": 4,
                "attack_speed": 1.2,
                "crit_rate": 0.0,
                "crit_damage": 1.0,
                "max_targets": 6,
                "aoe_range_cells": 0.0,
                "slow_on_hit": 0.3,
            },
            "branches": {
                "field": {
                    "name": "力场",
                    "tip": "范围减速",
                    "level_2": {
                        "attack": 5,
                        "attack_speed": 1.2,
                        "crit_rate": 0.0,
                        "crit_damage": 1.0,
                        "max_targets": 8,
                        "aoe_range_cells": 2.0,
                        "slow_on_hit": 0.38,
                        "split_shots": 0,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 6,
                        "attack_speed": 1.4,
                        "crit_rate": 0.0,
                        "crit_damage": 1.0,
                        "max_targets": 10,
                        "aoe_range_cells": 2.5,
                        "slow_on_hit": 0.48,
                        "split_shots": 0,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                    },
                },
                "bind": {
                    "name": "束缚",
                    "tip": "单目标强减速+伤害",
                    "level_2": {
                        "attack": 10,
                        "attack_speed": 0.9,
                        "crit_rate": 0.05,
                        "crit_damage": 1.5,
                        "max_targets": 1,
                        "aoe_range_cells": 0.0,
                        "slow_on_hit": 0.55,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 15,
                        "attack_speed": 1.1,
                        "crit_rate": 0.08,
                        "crit_damage": 1.8,
                        "max_targets": 2,
                        "aoe_range_cells": 0.5,
                        "slow_on_hit": 0.7,
                        "split_shots": 0,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                    },
                },
            },
        },
        {
            "id": "mine",
            "name": "炸弹塔",
            "build_cost": 160,
            "range_cells": 1.5,
            "hp": 110,
            "defense": 0,
            "level_1": {
                "attack": 30,
                "attack_speed": 0.55,
                "crit_rate": 0.05,
                "crit_damage": 1.8,
                "max_targets": 6,
                "aoe_range_cells": 1.3,
            },
            "branches": {
                "cluster": {
                    "name": "集束",
                    "tip": "分裂小炸弹",
                    "level_2": {
                        "attack": 38,
                        "attack_speed": 0.6,
                        "crit_rate": 0.08,
                        "crit_damage": 2.0,
                        "max_targets": 8,
                        "aoe_range_cells": 1.6,
                        "slow_on_hit": 0.0,
                        "split_shots": 3,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 55,
                        "attack_speed": 0.65,
                        "crit_rate": 0.1,
                        "crit_damage": 2.2,
                        "max_targets": 10,
                        "aoe_range_cells": 2.0,
                        "slow_on_hit": 0.1,
                        "split_shots": 5,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                    },
                },
                "napalm": {
                    "name": "燃烧",
                    "tip": "大范围持续伤害",
                    "level_2": {
                        "attack": 34,
                        "attack_speed": 0.5,
                        "crit_rate": 0.05,
                        "crit_damage": 1.8,
                        "max_targets": 12,
                        "aoe_range_cells": 2.0,
                        "slow_on_hit": 0.2,
                        "split_shots": 0,
                        "range_bonus_cells": 0.0,
                        "buff_nearby": 0.0,
                    },
                    "level_3": {
                        "attack": 50,
                        "attack_speed": 0.55,
                        "crit_rate": 0.08,
                        "crit_damage": 2.0,
                        "max_targets": 15,
                        "aoe_range_cells": 2.5,
                        "slow_on_hit": 0.3,
                        "split_shots": 0,
                        "range_bonus_cells": 0.25,
                        "buff_nearby": 0.0,
                    },
                },
            },
        },
        {
            "id": "relay",
            "name": "增益塔",
            "build_cost": 120,
            "range_cells": 1.25,
            "hp": 70,
            "defense": 0,
            "level_1": {
                "attack": 0,
                "attack_speed": 0.0,
                "crit_rate": 0.0,
                "crit_damage": 1.0,
                "max_targets": 0,
                "aoe_range_cells": 0.0,
                "buff_nearby": 0.15,
            },
            "branches": {
                "damage": {
                    "name": "火力",
                    "tip": "相邻塔伤害提升",
                    "level_2": {
                        "attack": 0,
                        "attack_speed": 0.0,
                        "crit_rate": 0.0,
                        "crit_damage": 1.0,
                        "max_targets": 0,
                        "aoe_range_cells": 0.0,
                        "buff_nearby": 0.22,
                        "range_bonus_cells": 0.0,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                    },
                    "level_3": {
                        "attack": 0,
                        "attack_speed": 0.0,
                        "crit_rate": 0.0,
                        "crit_damage": 1.0,
                        "max_targets": 0,
                        "aoe_range_cells": 0.0,
                        "buff_nearby": 0.32,
                        "range_bonus_cells": 0.25,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                    },
                },
                "range": {
                    "name": "射程",
                    "tip": "相邻塔射程扩大",
                    "level_2": {
                        "attack": 0,
                        "attack_speed": 0.0,
                        "crit_rate": 0.0,
                        "crit_damage": 1.0,
                        "max_targets": 0,
                        "aoe_range_cells": 0.0,
                        "buff_nearby": 0.12,
                        "range_bonus_cells": 0.25,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                    },
                    "level_3": {
                        "attack": 0,
                        "attack_speed": 0.0,
                        "crit_rate": 0.0,
                        "crit_damage": 1.0,
                        "max_targets": 0,
                        "aoe_range_cells": 0.0,
                        "buff_nearby": 0.18,
                        "range_bonus_cells": 0.75,
                        "slow_on_hit": 0.0,
                        "split_shots": 0,
                    },
                },
            },
        },
    ],
    "enemies": [
        {
            "id": "scout",
            "name": "轻型无人机",
            "hp": 32,
            "attack": 2,
            "defense": 0,
            "move_speed": 2.0,
            "gold_drop": 16,
            "leak_damage": 1,
        },
        {
            "id": "armor",
            "name": "装甲艇",
            "hp": 120,
            "attack": 5,
            "defense": 5,
            "move_speed": 0.95,
            "gold_drop": 32,
            "leak_damage": 1,
        },
        {
            "id": "splitter",
            "name": "分裂体",
            "hp": 70,
            "attack": 3,
            "defense": 1,
            "move_speed": 1.35,
            "gold_drop": 20,
            "leak_damage": 1,
            "split_count": 2,
            "split_hp_ratio": 0.3,
        },
        {
            "id": "shield",
            "name": "护盾舰",
            "hp": 90,
            "attack": 4,
            "defense": 2,
            "move_speed": 1.15,
            "gold_drop": 26,
            "leak_damage": 1,
            "shield_hp": 45,
        },
        {
            "id": "boss",
            "name": "Boss：母舰核心",
            "hp": 1600,
            "attack": 12,
            "defense": 10,
            "move_speed": 0.75,
            "gold_drop": 120,
            "leak_damage": 3,
        },
    ],
    "levels": [
        {"id": 1, "name": "第1关 · 弯折击杀", "level_rank": 1, "wave_count": 3, "spawn_port_count": 1, "enemy_avg_level": 1, "hp_scale": 0.9, "energy_start": 220},
        {"id": 2, "name": "第2关 · 双线合流", "level_rank": 2, "wave_count": 5, "spawn_port_count": 2, "enemy_avg_level": 1, "hp_scale": 0.95, "energy_start": 200},
        {"id": 3, "name": "第3关 · 长直脊背", "level_rank": 3, "wave_count": 5, "spawn_port_count": 2, "enemy_avg_level": 2, "hp_scale": 1.0, "energy_start": 210},
        {"id": 4, "name": "第4关 · 早拆晚合", "level_rank": 4, "wave_count": 6, "spawn_port_count": 2, "enemy_avg_level": 2, "hp_scale": 1.05, "energy_start": 220},
        {"id": 5, "name": "第5关 · 三路星汇", "level_rank": 5, "wave_count": 6, "spawn_port_count": 3, "enemy_avg_level": 3, "hp_scale": 1.1, "energy_start": 230},
        {"id": 6, "name": "第6关 · 回字形", "level_rank": 6, "wave_count": 7, "spawn_port_count": 3, "enemy_avg_level": 3, "hp_scale": 1.15, "energy_start": 240},
        {"id": 7, "name": "第7关 · 阶梯峡谷", "level_rank": 7, "wave_count": 7, "spawn_port_count": 3, "enemy_avg_level": 4, "hp_scale": 1.18, "energy_start": 250},
        {"id": 8, "name": "第8关 · 侧翼包抄", "level_rank": 8, "wave_count": 8, "spawn_port_count": 3, "enemy_avg_level": 4, "hp_scale": 1.22, "energy_start": 260},
        {"id": 9, "name": "第9关 · 终极迷宫", "level_rank": 9, "wave_count": 8, "spawn_port_count": 3, "enemy_avg_level": 5, "hp_scale": 1.28, "energy_start": 270},
        {"id": 10, "name": "第10关 · Boss 决战", "level_rank": 10, "wave_count": 4, "spawn_port_count": 3, "enemy_avg_level": 5, "hp_scale": 1.1, "energy_start": 280},
    ],
}

# 路径开放波次（from_wave）
PATH_UNLOCKS = {
    1: {"A": 1},
    2: {"A": 1, "B": 3},
    3: {"A": 1, "B": 3},
    4: {"A": 1, "B": 2},
    5: {"A": 1, "B": 2, "C": 5},
    6: {"A": 1, "B": 3, "C": 5},
    7: {"A": 1, "B": 2, "C": 5},
    8: {"A": 1, "B": 3, "C": 5},
    9: {"A": 1, "B": 2, "C": 4},
    10: {"A": 1, "B": 2, "C": 3},
}

# 波次表：每关 list[wave]，wave = {active_paths, energy, alloy, spawns:[(enemy,count,interval,path),...]}
WAVES = {
    1: [
        {"ap": 1, "e": 60, "a": 0, "spawns": [("scout", 5, 1.2, "A")]},
        {"ap": 1, "e": 70, "a": 5, "spawns": [("scout", 7, 1.0, "A")]},
        {"ap": 1, "e": 80, "a": 10, "spawns": [("scout", 9, 0.9, "A")]},
    ],
    2: [
        {"ap": 1, "e": 50, "a": 0, "spawns": [("scout", 6, 1.1, "A")]},
        {"ap": 1, "e": 55, "a": 5, "spawns": [("scout", 8, 1.0, "A")]},
        {"ap": 2, "e": 65, "a": 10, "spawns": [("scout", 5, 1.0, "A"), ("scout", 5, 1.0, "B")]},
        {"ap": 2, "e": 70, "a": 15, "spawns": [("scout", 6, 0.9, "A"), ("scout", 4, 1.0, "B")]},
        {"ap": 2, "e": 90, "a": 20, "spawns": [("scout", 7, 0.85, "A"), ("scout", 6, 0.9, "B")]},
    ],
    3: [
        {"ap": 1, "e": 50, "a": 0, "spawns": [("scout", 7, 1.0, "A")]},
        {"ap": 1, "e": 55, "a": 5, "spawns": [("scout", 8, 0.95, "A")]},
        {"ap": 2, "e": 65, "a": 10, "spawns": [("scout", 5, 0.95, "A"), ("scout", 5, 0.95, "B")]},
        {"ap": 2, "e": 75, "a": 15, "spawns": [("armor", 1, 1.5, "A"), ("scout", 6, 0.9, "B")]},
        {"ap": 2, "e": 95, "a": 25, "spawns": [("scout", 7, 0.85, "A"), ("armor", 1, 1.4, "B"), ("scout", 4, 0.95, "B")]},
    ],
    4: [
        {"ap": 1, "e": 50, "a": 0, "spawns": [("scout", 7, 1.0, "A")]},
        {"ap": 2, "e": 55, "a": 5, "spawns": [("scout", 5, 0.95, "A"), ("scout", 5, 0.95, "B")]},
        {"ap": 2, "e": 65, "a": 10, "spawns": [("scout", 6, 0.9, "A"), ("armor", 1, 1.4, "B")]},
        {"ap": 2, "e": 70, "a": 15, "spawns": [("shield", 1, 1.4, "A"), ("scout", 6, 0.9, "B")]},
        {"ap": 2, "e": 80, "a": 20, "spawns": [("scout", 6, 0.85, "A"), ("splitter", 2, 1.1, "B")]},
        {"ap": 2, "e": 100, "a": 30, "spawns": [("armor", 2, 1.3, "A"), ("scout", 7, 0.85, "B")]},
    ],
    5: [
        {"ap": 1, "e": 50, "a": 0, "spawns": [("scout", 7, 1.0, "A")]},
        {"ap": 2, "e": 55, "a": 5, "spawns": [("scout", 5, 0.95, "A"), ("scout", 5, 0.95, "B")]},
        {"ap": 2, "e": 65, "a": 10, "spawns": [("armor", 1, 1.4, "A"), ("scout", 6, 0.9, "B")]},
        {"ap": 2, "e": 75, "a": 15, "spawns": [("shield", 1, 1.3, "A"), ("splitter", 2, 1.1, "B")]},
        {"ap": 3, "e": 85, "a": 20, "spawns": [("scout", 5, 0.9, "C"), ("scout", 4, 0.95, "A"), ("scout", 4, 0.95, "B")]},
        {"ap": 3, "e": 110, "a": 35, "spawns": [("armor", 1, 1.3, "A"), ("shield", 1, 1.3, "B"), ("scout", 8, 0.8, "C")]},
    ],
    6: [
        {"ap": 1, "e": 50, "a": 0, "spawns": [("scout", 6, 1.0, "A"), ("skitter", 2, 1.3, "A")]},
        {"ap": 1, "e": 55, "a": 5, "spawns": [("scout", 8, 0.9, "A")]},
        {"ap": 2, "e": 65, "a": 10, "spawns": [("scout", 5, 0.95, "A"), ("scout", 5, 0.95, "B")]},
        {"ap": 2, "e": 75, "a": 15, "spawns": [("skitter", 3, 1.1, "A"), ("armor", 1, 1.4, "B")]},
        {"ap": 3, "e": 85, "a": 20, "spawns": [("scout", 5, 0.9, "C"), ("shield", 1, 1.3, "A"), ("scout", 4, 0.95, "B")]},
        {"ap": 3, "e": 90, "a": 25, "spawns": [("splitter", 2, 1.1, "A"), ("skitter", 3, 1.0, "B"), ("scout", 5, 0.9, "C")]},
        {"ap": 3, "e": 120, "a": 40, "spawns": [("armor", 2, 1.2, "A"), ("shield", 1, 1.3, "B"), ("scout", 7, 0.85, "C")]},
    ],
    7: [
        {"ap": 1, "e": 55, "a": 0, "spawns": [("scout", 7, 1.0, "A")]},
        {"ap": 2, "e": 60, "a": 5, "spawns": [("scout", 5, 0.95, "A"), ("scout", 5, 0.95, "B")]},
        {"ap": 2, "e": 70, "a": 10, "spawns": [("armor", 1, 1.4, "A"), ("scout", 6, 0.9, "B")]},
        {"ap": 2, "e": 80, "a": 15, "spawns": [("shield", 1, 1.3, "A"), ("splitter", 2, 1.1, "B"), ("scout", 3, 1.0, "A")]},
        {"ap": 3, "e": 90, "a": 20, "spawns": [("scout", 5, 0.9, "C"), ("skitter", 2, 1.1, "B"), ("scout", 4, 0.95, "A")]},
        {"ap": 3, "e": 100, "a": 25, "spawns": [("armor", 1, 1.3, "A"), ("shield", 1, 1.3, "B"), ("scout", 6, 0.85, "C")]},
        {"ap": 3, "e": 130, "a": 45, "spawns": [("skitter", 2, 1.0, "A"), ("splitter", 2, 1.0, "B"), ("armor", 1, 1.2, "C"), ("scout", 4, 0.9, "C")]},
    ],
    8: [
        {"ap": 1, "e": 55, "a": 0, "spawns": [("scout", 6, 1.0, "A"), ("armor", 1, 1.5, "A")]},
        {"ap": 1, "e": 60, "a": 5, "spawns": [("scout", 8, 0.9, "A")]},
        {"ap": 2, "e": 70, "a": 10, "spawns": [("scout", 5, 0.95, "A"), ("scout", 5, 0.95, "B")]},
        {"ap": 2, "e": 80, "a": 15, "spawns": [("armor", 2, 1.3, "A"), ("skitter", 3, 1.1, "B")]},
        {"ap": 3, "e": 90, "a": 20, "spawns": [("scout", 5, 0.9, "C"), ("shield", 1, 1.3, "A"), ("scout", 4, 0.95, "B")]},
        {"ap": 3, "e": 95, "a": 25, "spawns": [("splitter", 2, 1.1, "A"), ("armor", 1, 1.3, "B"), ("scout", 6, 0.85, "C")]},
        {"ap": 3, "e": 105, "a": 30, "spawns": [("shield", 2, 1.2, "A"), ("skitter", 3, 1.0, "B"), ("scout", 5, 0.9, "C")]},
        {"ap": 3, "e": 140, "a": 50, "spawns": [("armor", 2, 1.2, "A"), ("shield", 1, 1.2, "B"), ("splitter", 2, 1.0, "C"), ("scout", 5, 0.85, "C")]},
    ],
    9: [
        {"ap": 1, "e": 55, "a": 0, "spawns": [("scout", 7, 0.95, "A")]},
        {"ap": 2, "e": 65, "a": 5, "spawns": [("scout", 5, 0.9, "A"), ("scout", 5, 0.9, "B")]},
        {"ap": 2, "e": 75, "a": 10, "spawns": [("armor", 1, 1.3, "A"), ("skitter", 3, 1.0, "B")]},
        {"ap": 3, "e": 85, "a": 15, "spawns": [("scout", 5, 0.9, "C"), ("shield", 1, 1.3, "A"), ("scout", 4, 0.95, "B")]},
        {"ap": 3, "e": 95, "a": 20, "spawns": [("splitter", 2, 1.0, "A"), ("armor", 1, 1.3, "B"), ("skitter", 3, 1.0, "C")]},
        {"ap": 3, "e": 100, "a": 25, "spawns": [("shield", 2, 1.2, "A"), ("scout", 6, 0.85, "B"), ("scout", 5, 0.9, "C")]},
        {"ap": 3, "e": 110, "a": 30, "spawns": [("armor", 2, 1.2, "A"), ("skitter", 3, 1.0, "B"), ("splitter", 2, 1.0, "C")]},
        {"ap": 3, "e": 150, "a": 55, "spawns": [("armor", 2, 1.15, "A"), ("shield", 2, 1.15, "B"), ("skitter", 3, 0.95, "C"), ("scout", 6, 0.8, "C")]},
    ],
    10: [
        {"ap": 1, "e": 70, "a": 10, "spawns": [("scout", 8, 0.9, "A"), ("armor", 1, 1.4, "A")]},
        {"ap": 2, "e": 90, "a": 20, "spawns": [("scout", 5, 0.9, "A"), ("shield", 1, 1.3, "B"), ("skitter", 3, 1.0, "B")]},
        {"ap": 3, "e": 110, "a": 30, "spawns": [("armor", 2, 1.2, "A"), ("splitter", 2, 1.0, "B"), ("scout", 6, 0.85, "C")]},
        {"ap": 3, "e": 0, "a": 60, "spawns": [("boss", 1, 1.0, "A"), ("scout", 6, 1.0, "B"), ("scout", 6, 1.0, "C")]},
    ],
}


def enemy_map() -> dict:
    return {e["id"]: e for e in BALANCE["enemies"]}


def tower_dps_pulse_l1() -> float:
    t = next(x for x in BALANCE["towers"] if x["id"] == "pulse")
    return float(t["level_1"]["attack"]) * float(t["level_1"]["attack_speed"])


def eff_hp(enemy_id: str, hp_scale: float, enemy_level: int) -> float:
    e = enemy_map()[enemy_id]
    lm = level_mult(enemy_level)
    hp = float(e["hp"]) * hp_scale * lm
    hp += float(e.get("shield_hp", 0)) * hp_scale * lm
    # 护甲大约抵消部分 DPS：按 0.5*def 等效额外 HP（与游戏公式近似）
    path_time = 14.0  # 秒，中等路径
    def_dps_loss = float(e.get("defense", 0)) * 0.5 * lm * (4.0)  # ~4 hits/s from pulse
    hp += def_dps_loss * path_time * 0.15
    if enemy_id == "splitter":
        hp *= 1.0 + 2 * float(e.get("split_hp_ratio", 0.3))
    return hp


def path_time(enemy_id: str) -> float:
    e = enemy_map()[enemy_id]
    # 平均路径约 12 格 × 80px / (spd*32)
    return 12.0 * 80.0 / max(0.4, float(e["move_speed"]) * 32.0)


def simulate_level(level_id: int, damage_mult: float = 1.0) -> dict:
    bal = next(x for x in BALANCE["levels"] if x["id"] == level_id)
    waves = WAVES[level_id]
    pulse_cost = next(x for x in BALANCE["towers"] if x["id"] == "pulse")["build_cost"]
    energy = int(bal["energy_start"])
    hp_scale = float(bal["hp_scale"])
    elv = int(bal["enemy_avg_level"])
    towers = 0
    # 开局尽量造塔
    while energy >= pulse_cost and towers < 3:
        energy -= pulse_cost
        towers += 1

    base_dps = tower_dps_pulse_l1() * damage_mult
    # 覆盖率：单路 0.85，多路按路径分摊但仍有共享火力
    total_leaks = 0.0
    details = []

    for wi, wave in enumerate(waves, start=1):
        ap = int(wave["ap"])
        coverage = 0.85 if ap == 1 else (0.7 if ap == 2 else 0.55)
        dps = base_dps * towers * coverage
        # 升级：有钱就升 1 座到 L2（+40% DPS 近似）
        upgrade_cost = int(pulse_cost * 0.5)
        if energy >= upgrade_cost and towers >= 2 and wi >= 2:
            energy -= upgrade_cost
            dps *= 1.25

        wave_hp = 0.0
        wave_count = 0
        wave_gold = 0
        duration = 0.0
        path_pressure = {}
        for eid, cnt, interval, path in wave["spawns"]:
            ehp = eff_hp(eid, hp_scale, elv)
            wave_hp += ehp * cnt
            wave_count += cnt
            wave_gold += int(enemy_map()[eid]["gold_drop"]) * cnt
            duration = max(duration, interval * cnt + path_time(eid))
            path_pressure[path] = path_pressure.get(path, 0.0) + ehp * cnt

        # 多路时 DPS 按路径压力分摊
        if ap > 1 and path_pressure:
            leak_frac = 0.0
            for path, php in path_pressure.items():
                share = php / max(wave_hp, 1.0)
                path_dps = dps * max(0.35, share + 0.15)
                kill = min(1.0, path_dps * duration / max(php, 1.0))
                leak_frac += share * (1.0 - kill)
        else:
            kill = min(1.0, dps * duration / max(wave_hp, 1.0))
            leak_frac = 1.0 - kill

        leaks = leak_frac * wave_count
        # 漏怪不拿满额金币
        energy += int(wave_gold * (1.0 - leak_frac * 0.6))
        energy += int(wave["e"])
        # 清波后补塔
        while energy >= pulse_cost and towers < 10:
            energy -= pulse_cost
            towers += 1
            dps = base_dps * towers * coverage

        total_leaks += leaks
        details.append(
            {
                "wave": wi,
                "ap": ap,
                "enemies": wave_count,
                "hp": round(wave_hp),
                "towers": towers,
                "dps": round(dps),
                "leaks": round(leaks, 2),
                "energy": energy,
            }
        )

    return {
        "id": level_id,
        "leaks": round(total_leaks, 2),
        "pass": total_leaks < 8.0,  # 基地 10 HP，留一点余量
        "details": details,
    }


def apply_to_levels_json() -> None:
    data = json.loads(LEVELS_PATH.read_text(encoding="utf-8"))
    bal_by_id = {int(x["id"]): x for x in BALANCE["levels"]}
    for lv in data["levels"]:
        lid = int(lv["id"])
        bal = bal_by_id[lid]
        lv["name"] = bal["name"]
        lv["energy_start"] = bal["energy_start"]
        lv["hp_scale"] = bal["hp_scale"]

        # 路径开放
        unlocks = PATH_UNLOCKS.get(lid, {})
        for pid, fw in unlocks.items():
            if pid in lv.get("paths", {}):
                lv["paths"][pid]["from_wave"] = fw
        # 去掉未声明路径的假路径？保留地图，只改 from_wave；若地图有路径但不在 unlocks，保持原值

        waves = []
        for i, w in enumerate(WAVES[lid], start=1):
            waves.append(
                {
                    "wave_index": i,
                    "active_paths": w["ap"],
                    "clear_reward_energy": w["e"],
                    "clear_reward_alloy": w["a"],
                    "spawns": [
                        {
                            "enemy": eid,
                            "count": cnt,
                            "interval": interval,
                            "path": path,
                        }
                        for eid, cnt, interval, path in w["spawns"]
                    ],
                }
            )
        lv["waves"] = waves
    LEVELS_PATH.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")


def main() -> int:
    # 自测（无科技）
    print("=== 自测（无科技 damage×1.0）===")
    fails = []
    for lid in range(1, 11):
        r = simulate_level(lid, 1.0)
        mark = "PASS" if r["pass"] else "FAIL"
        print(f"L{lid}: {mark} 预估漏怪={r['leaks']}")
        if not r["pass"]:
            fails.append(r)
            for d in r["details"]:
                print(f"  W{d['wave']}: 塔{d['towers']} DPS{d['dps']} HP{d['hp']} 漏{d['leaks']}")

    if fails:
        print(f"\n失败 {len(fails)} 关，请收紧波次后再写盘")
        return 1

    BALANCE_PATH.write_text(json.dumps(BALANCE, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    apply_to_levels_json()
    print(f"\n已写入 {BALANCE_PATH}")
    print(f"已写入 {LEVELS_PATH}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
