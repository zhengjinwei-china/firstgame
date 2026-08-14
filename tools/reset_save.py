#!/usr/bin/env python3
"""重置 Orbital Line 本地存档到新游戏状态。"""

import json
from pathlib import Path

SAVE = Path.home() / "Library/Application Support/Godot/app_userdata/Orbital Line/orbital_line_save.json"

payload = {
    "data_cores": 0,
    "tech_unlocked": {"firepower": 0, "engineering": 0, "tactics": 0},
    "iap_owned": [],
    "settings": {
        "music_volume": 0.8,
        "sfx_volume": 0.8,
        "game_speed_default": 1.0,
    },
    "stats": {"runs_started": 0, "runs_won": 0, "runs_lost": 0},
    "max_level_unlocked": 1,
    "levels_cleared": [],
}

SAVE.parent.mkdir(parents=True, exist_ok=True)
SAVE.write_text(json.dumps(payload, ensure_ascii=False, indent="\t") + "\n", encoding="utf-8")
print("SAVE_RESET:", SAVE)
print(SAVE.read_text(encoding="utf-8"))
