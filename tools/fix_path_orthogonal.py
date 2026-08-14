#!/usr/bin/env python3
"""Normalize all level waypoints to integer cells and axis-aligned (90°) segments."""

from __future__ import annotations

import json
from pathlib import Path

LEVELS = Path("/Users/zjw/GODOT/firstgame/data/levels.json")
COLS, ROWS = 8, 10


def to_cell(wp) -> list[int]:
    x = int(float(wp[0]) + 1e-6) if float(wp[0]) == int(float(wp[0])) else int(float(wp[0]) // 1)
    # Use floor for half-integers like 3.5 -> 3, 0.5 -> 0, 9.5 -> 9
    x = int(__import__("math").floor(float(wp[0]) + 1e-9))
    y = int(__import__("math").floor(float(wp[1]) + 1e-9))
    x = max(0, min(COLS - 1, x))
    y = max(0, min(ROWS - 1, y))
    return [x, y]


def orthogonalize(cells: list[list[int]]) -> list[list[int]]:
    if not cells:
        return cells
    out = [cells[0]]
    for nxt in cells[1:]:
        cur = out[-1]
        if cur == nxt:
            continue
        if cur[0] != nxt[0] and cur[1] != nxt[1]:
            # Prefer horizontal then vertical (stable corridor feel)
            mid = [nxt[0], cur[1]]
            if mid != cur:
                out.append(mid)
            if nxt != mid:
                out.append(nxt)
        else:
            out.append(nxt)
    # collapse consecutive duplicates
    cleaned = []
    for c in out:
        if not cleaned or cleaned[-1] != c:
            cleaned.append(c)
    return cleaned


def main() -> None:
    data = json.loads(LEVELS.read_text(encoding="utf-8"))
    fixed = 0
    for lv in data["levels"]:
        for pid, pdef in lv.get("paths", {}).items():
            wps = pdef.get("waypoints", [])
            cells = [to_cell(wp) for wp in wps if isinstance(wp, list) and len(wp) >= 2]
            ortho = orthogonalize(cells)
            # store as cell-center style floats x.5 for readability? user asked 90deg - integer cells fine
            # Keep as [x+0.5, y+0.5] so they stay cell centers after floor in MapLayout
            new_wps = [[c[0] + 0.5, c[1] + 0.5] for c in ortho]
            old = pdef.get("waypoints")
            if old != new_wps:
                pdef["waypoints"] = new_wps
                fixed += 1
                print(f"L{lv['id']} path {pid}: {cells} -> {ortho}")
    LEVELS.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"updated {fixed} paths")


if __name__ == "__main__":
    main()
