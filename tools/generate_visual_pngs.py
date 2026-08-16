#!/usr/bin/env python3
"""Generate small RGBA PNGs used by the runtime visual layer.

The game renders these images as sprites and only animates transform/modulate.
Keeping the source here makes the assets reproducible without external art tools.
"""

from __future__ import annotations

import math
import struct
import zlib
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]


def png(path: Path, w: int, h: int, pixels: bytearray) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(pixels[y * stride : (y + 1) * stride])

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    data = b"\x89PNG\r\n\x1a\n"
    data += chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
    data += chunk(b"IDAT", zlib.compress(bytes(raw), 9))
    data += chunk(b"IEND", b"")
    path.write_bytes(data)


def canvas(w: int, h: int) -> bytearray:
    return bytearray(w * h * 4)


def put(p: bytearray, w: int, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    if 0 <= x < w and 0 <= y < len(p) // (w * 4):
        i = (y * w + x) * 4
        p[i : i + 4] = bytes(c)


def blend(p: bytearray, w: int, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    if not (0 <= x < w and 0 <= y < len(p) // (w * 4)):
        return
    i = (y * w + x) * 4
    sa = c[3] / 255.0
    da = p[i + 3] / 255.0
    oa = sa + da * (1.0 - sa)
    if oa <= 0:
        return
    for k in range(3):
        p[i + k] = int((c[k] * sa + p[i + k] * da * (1.0 - sa)) / oa)
    p[i + 3] = int(oa * 255)


def circle(p: bytearray, w: int, cx: float, cy: float, r: float, c: tuple[int, int, int, int], width: float = 0.0) -> None:
    y0, y1 = max(0, int(cy - r - 1)), min(len(p) // (w * 4), int(cy + r + 2))
    x0, x1 = max(0, int(cx - r - 1)), min(w, int(cx + r + 2))
    for y in range(y0, y1):
        for x in range(x0, x1):
            d = math.hypot(x - cx, y - cy)
            if (width <= 0 and d <= r) or (width > 0 and abs(d - r) <= width * 0.5):
                edge = min(1.0, max(0.0, r + 1.0 - d))
                blend(p, w, x, y, (c[0], c[1], c[2], int(c[3] * edge)))


def line(p: bytearray, w: int, a: tuple[float, float], b: tuple[float, float], c: tuple[int, int, int, int], width: float = 1.0) -> None:
    steps = max(1, int(math.dist(a, b) * 2))
    for i in range(steps + 1):
        t = i / steps
        circle(p, w, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, width * 0.5, c)


def polygon(p: bytearray, w: int, points: list[tuple[float, float]], c: tuple[int, int, int, int]) -> None:
    miny = max(0, int(min(y for _, y in points)))
    maxy = min(len(p) // (w * 4), int(max(y for _, y in points)) + 1)
    for y in range(miny, maxy):
        xs: list[float] = []
        for i, a in enumerate(points):
            b = points[(i + 1) % len(points)]
            if (a[1] <= y < b[1]) or (b[1] <= y < a[1]):
                t = (y - a[1]) / (b[1] - a[1])
                xs.append(a[0] + (b[0] - a[0]) * t)
        xs.sort()
        for x0, x1 in zip(xs[::2], xs[1::2]):
            for x in range(max(0, int(x0)), min(w, int(x1) + 1)):
                blend(p, w, x, y, c)


def rect(p: bytearray, w: int, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
    h = len(p) // (w * 4)
    for y in range(max(0, y0), min(h, y1)):
        for x in range(max(0, x0), min(w, x1)):
            blend(p, w, x, y, c)


def save_fx(name: str, w: int, h: int, draw) -> None:
    p = canvas(w, h)
    draw(p, w, h)
    png(ROOT / "assets" / "vfx" / f"{name}.png", w, h, p)


def main() -> None:
    save_fx("beam", 256, 32, lambda p, w, h: (
        [blend(p, w, x, y, (0, 229, 255, int(255 * (1 - abs(y - h / 2) / (h / 2)) ** 1.7))) for x in range(w) for y in range(h)]
    ))
    save_fx("bolt", 128, 24, lambda p, w, h: (
        polygon(p, w, [(4, 12), (92, 4), (124, 12), (92, 20)], (255, 255, 255, 230)),
        circle(p, w, 106, 12, 9, (255, 255, 255, 190)),
    ))
    save_fx("blast", 128, 128, lambda p, w, h: (
        circle(p, w, 64, 64, 52, (255, 255, 255, 100), 5),
        circle(p, w, 64, 64, 32, (255, 255, 255, 190), 3),
        [line(p, w, (64, 64), (64 + math.cos(i * math.pi / 4) * 58, 64 + math.sin(i * math.pi / 4) * 58), (255, 255, 255, 130), 2) for i in range(8)],
    ))
    save_fx("hit", 64, 64, lambda p, w, h: (
        circle(p, w, 32, 32, 22, (255, 255, 255, 150), 3),
        [line(p, w, (32 + math.cos(i * math.pi / 4) * 9, 32 + math.sin(i * math.pi / 4) * 9), (32 + math.cos(i * math.pi / 4) * 28, 32 + math.sin(i * math.pi / 4) * 28), (255, 255, 255, 190), 2) for i in range(8)],
    ))
    save_fx("breath", 128, 256, lambda p, w, h: (
        polygon(p, w, [(64, 4), (122, 244), (6, 244)], (255, 140, 40, 120)),
        polygon(p, w, [(64, 16), (96, 238), (32, 238)], (255, 230, 120, 120)),
    ))
    save_fx("upgrade", 128, 128, lambda p, w, h: (
        circle(p, w, 64, 64, 52, (0, 229, 255, 180), 4),
        circle(p, w, 64, 64, 32, (255, 255, 255, 140), 2),
        [line(p, w, (64, 64), (64 + math.cos(i * math.pi / 4 + math.pi / 8) * 48, 64 + math.sin(i * math.pi / 4 + math.pi / 8) * 48), (0, 229, 255, 150), 2) for i in range(8)],
    ))
    save_fx("kill", 128, 128, lambda p, w, h: (
        circle(p, w, 64, 64, 42, (255, 159, 67, 180), 4),
        [line(p, w, (64, 64), (64 + math.cos(i * math.pi / 5) * 54, 64 + math.sin(i * math.pi / 5) * 54), (255, 255, 255, 150), 3) for i in range(5)],
    ))
    save_fx("aura", 160, 160, lambda p, w, h: (
        circle(p, w, 80, 80, 62, (255, 255, 255, 125), 4),
        circle(p, w, 80, 80, 48, (255, 255, 255, 255), 2),
        circle(p, w, 80, 80, 24, (255, 255, 255, 90)),
    ))
    save_fx("ring", 128, 128, lambda p, w, h: (
        circle(p, w, 64, 64, 48, (255, 255, 255, 210), 4),
        circle(p, w, 64, 64, 38, (255, 255, 255, 255), 2),
    ))
    save_fx("tether", 256, 16, lambda p, w, h: (
        [blend(p, w, x, y, (167, 139, 250, int(210 * (1 - abs(y - 8) / 8)))) for x in range(w) for y in range(h)],
    ))
    save_fx("muzzle", 64, 64, lambda p, w, h: (
        polygon(p, w, [(5, 32), (50, 20), (59, 32), (50, 44)], (255, 255, 255, 220)),
        circle(p, w, 10, 32, 9, (255, 255, 255, 210)),
    ))
    save_fx("branch", 128, 128, lambda p, w, h: (
        circle(p, w, 64, 64, 48, (255, 255, 255, 150), 4),
        circle(p, w, 64, 64, 19, (255, 255, 255, 140), 3),
        [line(p, w, (64, 64), (64 + math.cos(i * math.pi / 2) * 38, 64 + math.sin(i * math.pi / 2) * 38), (255, 255, 255, 150), 3) for i in range(4)],
    ))
    save_fx("shield", 128, 128, lambda p, w, h: circle(p, w, 64, 64, 46, (99, 179, 237, 210), 5))
    save_fx("shadow", 128, 48, lambda p, w, h: (
        [blend(p, w, x, y, (0, 0, 0, int(110 * max(0.0, 1 - (((x - 64) / 62) ** 2 + ((y - 24) / 22) ** 2))))) for x in range(w) for y in range(h)],
    ))
    save_fx("map_deck", 660, 820, lambda p, w, h: (
        rect(p, w, 0, 0, w, h, (20, 28, 44, 225)),
        rect(p, w, 6, 6, w - 6, h - 6, (42, 63, 94, 145)),
        line(p, w, (8, 8), (w - 8, 8), (99, 179, 237, 150), 3),
        line(p, w, (w - 8, 8), (w - 8, h - 8), (99, 179, 237, 70), 3),
        line(p, w, (w - 8, h - 8), (8, h - 8), (99, 179, 237, 70), 3),
        line(p, w, (8, h - 8), (8, 8), (99, 179, 237, 120), 3),
    ))
    save_fx("map_grid", 640, 800, lambda p, w, h: (
        [line(p, w, (x, 0), (x, h), (99, 179, 237, 38), 1) for x in range(0, w + 1, 80)],
        [line(p, w, (0, y), (w, y), (99, 179, 237, 38), 1) for y in range(0, h + 1, 80)],
    ))
    save_fx("map_header_dim", 640, 136, lambda p, w, h: rect(p, w, 0, 0, w, h, (11, 18, 32, 100)))
    save_fx("chevron", 32, 24, lambda p, w, h: polygon(p, w, [(4, 12), (25, 4), (29, 12), (25, 20)], (255, 239, 180, 200)))
    save_fx("particle", 16, 16, lambda p, w, h: circle(p, w, 8, 8, 7, (255, 255, 255, 240)))
    for name in ("hp_track", "hp_green", "hp_yellow", "hp_red", "shield_fill"):
        color = {"hp_track": (11, 18, 32, 230), "hp_green": (34, 197, 94, 240), "hp_yellow": (234, 179, 8, 240), "hp_red": (239, 68, 68, 240), "shield_fill": (56, 189, 248, 240)}[name]
        save_fx(name, 64, 8, lambda p, w, h, color=color: [blend(p, w, x, y, color) for x in range(w) for y in range(h)])

    branch_ids = ["rapid", "overload", "frost", "freeze", "field", "bind", "siege", "pierce", "spike", "devour", "blast", "cluster", "napalm", "flame", "lance", "damage", "wither", "range", "crown", "chain"]
    colors = {
        "rapid": (255, 209, 102, 255), "overload": (255, 209, 102, 255), "frost": (99, 179, 237, 255), "freeze": (103, 232, 249, 255),
        "field": (99, 179, 237, 255), "bind": (99, 179, 237, 255), "siege": (159, 122, 234, 255), "pierce": (159, 122, 234, 255),
        "spike": (231, 229, 228, 255), "devour": (74, 222, 128, 255), "blast": (255, 107, 53, 255), "cluster": (255, 107, 53, 255),
        "napalm": (255, 107, 53, 255), "flame": (251, 146, 60, 255), "lance": (253, 224, 71, 255), "damage": (252, 129, 129, 255),
        "wither": (252, 129, 129, 255), "range": (104, 211, 145, 255), "crown": (104, 211, 145, 255), "chain": (192, 132, 252, 255),
    }
    for branch in branch_ids:
        c = colors[branch]
        p = canvas(64, 64)
        circle(p, 64, 32, 32, 28, (0, 0, 0, 150))
        circle(p, 64, 32, 32, 25, c)
        circle(p, 64, 32, 32, 12, (255, 255, 255, 210), 3)
        png(ROOT / "assets" / "ui" / "branch_badges" / f"{branch}.png", 64, 64, p)


if __name__ == "__main__":
    main()
