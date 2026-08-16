#!/usr/bin/env python3
"""Rough level difficulty estimate for Orbital Line."""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LEVELS = json.loads((ROOT / "data/levels.json").read_text())
BALANCE = json.loads((ROOT / "data/combat_balance.json").read_text())

ENEMIES = {e["id"]: e for e in BALANCE["enemies"]}
LEVEL_BAL = {int(l["id"]): l for l in BALANCE["levels"]}
RUNTIME_LEVEL_HP_GROWTH = 0.06


def enemy_hp(enemy_id: str, hp_scale: float, enemy_level: int) -> float:
    base = ENEMIES[enemy_id]["hp"]
    # Keep the report in lockstep with CombatStats.get_enemy_combat().
    level_mult = 1.0 + (enemy_level - 1) * RUNTIME_LEVEL_HP_GROWTH
    return base * hp_scale * level_mult


def analyze_level(level_id: int) -> dict:
    lv = next(l for l in LEVELS["levels"] if l["id"] == level_id)
    bal = LEVEL_BAL[level_id]
    hp_scale = float(bal.get("hp_scale", lv.get("hp_scale", 1.0)))
    enemy_level = int(bal.get("enemy_avg_level", 7))
    energy = int(bal.get("energy_start", lv.get("energy_start", 180)))

    total_hp = 0.0
    total_count = 0
    wave_info = []
    for wave in lv.get("waves", []):
        whp = 0.0
        wcount = 0
        for sp in wave.get("spawns", []):
            eid = sp["enemy"]
            cnt = sp["count"]
            hp = enemy_hp(eid, hp_scale, enemy_level)
            if eid == "splitter":
                hp *= 1 + cnt * 0.35 * 2 / max(cnt, 1)  # rough split bonus
            whp += hp * cnt
            wcount += cnt
        total_hp += whp
        total_count += wcount
        wave_info.append(
            {
                "wave": wave["wave_index"],
                "paths": wave.get("active_paths", 1),
                "enemies": wcount,
                "hp_pool": round(whp),
                "reward": wave.get("clear_reward_energy", 0),
            }
        )

    rewards = sum(w["reward"] for w in wave_info)
    towers_affordable = energy // 100

    return {
        "id": level_id,
        "name": lv["name"],
        "energy_start": energy,
        "hp_scale": hp_scale,
        "enemy_level": enemy_level,
        "total_enemies": total_count,
        "total_hp_pool": round(total_hp),
        "wave_rewards": rewards,
        "budget_towers_at_start": towers_affordable,
        "waves": wave_info,
    }


if __name__ == "__main__":
    for lid in range(5, 9):
        r = analyze_level(lid)
        print(f"\n=== L{lid} {r['name']} ===")
        print(
            f"  能量{r['energy_start']} | 敌Lv{r['enemy_level']} | hp×{r['hp_scale']} | "
            f"总怪{r['total_enemies']} | 总HP池{r['total_hp_pool']} | 波次奖励+{r['wave_rewards']}"
        )
        for w in r["waves"]:
            print(
                f"  W{w['wave']}: {w['paths']}路 {w['enemies']}怪 HP池{w['hp_pool']} +{w['reward']}能量"
            )
