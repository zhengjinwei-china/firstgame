#!/usr/bin/env python3
"""Generate tiny runtime UI textures without adding an image dependency."""

import struct
import zlib
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def save_rgba(path: Path, width: int, height: int, pixels: bytes) -> None:
    raw = b"".join(b"\x00" + pixels[y * width * 4 : (y + 1) * width * 4] for y in range(height))

    def chunk(kind: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data) & 0xFFFFFFFF)

    png = b"\x89PNG\r\n\x1a\n"
    png += chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
    png += chunk(b"IDAT", zlib.compress(raw, 9))
    png += chunk(b"IEND", b"")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(png)


def solid(width: int, height: int, color: tuple[int, int, int, int]) -> bytes:
    return bytes(color) * (width * height)


def grid() -> bytes:
    pixels = bytearray(solid(80, 80, (0, 0, 0, 0)))
    for y in range(80):
        for x in range(80):
            if x in (0, 40) or y in (0, 40):
                i = (y * 80 + x) * 4
                pixels[i : i + 4] = bytes((0, 229, 255, 20))
    return bytes(pixels)


def icon_tile() -> bytes:
    pixels = bytearray(solid(64, 64, (21, 34, 56, 255)))
    for y in range(64):
        for x in range(64):
            if x in (0, 63) or y in (0, 63):
                i = (y * 64 + x) * 4
                pixels[i : i + 4] = bytes((0, 229, 255, 90))
    return bytes(pixels)


def rule() -> bytes:
    return bytes((0, 229, 255, 220)) * (128 * 2)


def pip(color: tuple[int, int, int, int]) -> bytes:
    return bytes(color) * (18 * 10)


def lock() -> bytes:
    pixels = bytearray(solid(64, 64, (0, 0, 0, 0)))
    for y in range(24, 46):
        for x in range(19, 45):
            if x in (19, 44) or y in (24, 45):
                i = (y * 64 + x) * 4
                pixels[i : i + 4] = bytes((232, 238, 248, 230))
    for y in range(16, 25):
        for x in range(24, 40):
            if x in (24, 39) or y == 16:
                i = (y * 64 + x) * 4
                pixels[i : i + 4] = bytes((232, 238, 248, 230))
    return bytes(pixels)


for name, width, height, pixels in [
    ("dim_72.png", 4, 4, solid(4, 4, (0, 0, 0, 184))),
    ("dim_35.png", 4, 4, solid(4, 4, (0, 0, 0, 89))),
    ("dim_42.png", 4, 4, solid(4, 4, (0, 0, 0, 107))),
    ("grid_cyan.png", 80, 80, grid()),
    ("icon_tile.png", 64, 64, icon_tile()),
    ("rule_cyan.png", 128, 2, rule()),
    ("pip_on.png", 18, 10, pip((0, 229, 255, 220))),
    ("pip_off.png", 18, 10, pip((30, 41, 59, 220))),
    ("lock.png", 64, 64, lock()),
]:
    out = ROOT / ("assets/ui/overlays" if name.startswith("dim_") or name.startswith("grid_") or name.startswith("rule_") else "assets/ui/frames") / name
    save_rgba(out, width, height, pixels)
    print(out)
