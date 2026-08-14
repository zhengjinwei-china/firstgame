#!/usr/bin/env python3
"""Fit planet icons: strip outer HUD frames, keep dark limbs, crop edge-to-edge."""

from __future__ import annotations

import math
import os

from PIL import Image, ImageChops, ImageFilter

SRC_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets", "ui", "planets"))
SIZE = 1024

FIT_ONLY = {
    "planet_saturn.png",
    "planet_saturn_ring.png",
    "planet_asteroid_belt.png",
    "planet_heliopause.png",
    "planet_sun.png",
    "planet_haumea.png",
    "planet_proteus.png",
}


def lum(px: tuple[int, int, int, int]) -> int:
    return max(px[0], px[1], px[2])


def has_outer_hud(im: Image.Image) -> bool:
    w, h = im.size
    pix = im.load()
    band = max(8, int(min(w, h) * 0.07))
    bright = 0
    total = 0
    for y in range(h):
        for x in range(w):
            if x > band and y > band and x < w - band and y < h - band:
                continue
            total += 1
            if lum(pix[x, y]) > 70:
                bright += 1
    return total > 0 and (bright / float(total)) > 0.045


def inset_hud(im: Image.Image) -> Image.Image:
    w, h = im.size
    m = int(min(w, h) * 0.10)
    return im.crop((m, m, w - m, h - m))


def limb_radius(im: Image.Image) -> float:
    w, h = im.size
    pix = im.load()
    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    maxr = min(cx, cy)
    prev = 255.0
    found = maxr * 0.92
    for r in range(int(maxr * 0.28), int(maxr)):
        acc = 0.0
        n = 56
        for i in range(n):
            ang = (i / float(n)) * math.tau
            x = int(cx + math.cos(ang) * r)
            y = int(cy + math.sin(ang) * r)
            x = min(w - 1, max(0, x))
            y = min(h - 1, max(0, y))
            acc += lum(pix[x, y])
        avg = acc / float(n)
        if prev > 36.0 and avg < 16.0:
            found = float(r)
            break
        prev = avg
    return found


def circularize(im: Image.Image, radius: float, fill: float = 1.0) -> Image.Image:
    w, h = im.size
    cx = (w - 1) * 0.5
    cy = (h - 1) * 0.5
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    src = im.convert("RGBA")
    sp = src.load()
    dp = out.load()
    r_in = max(1.0, radius - 1.5)
    r_out = radius + 2.2
    for y in range(h):
        for x in range(w):
            d = math.hypot(x - cx, y - cy)
            r, g, b, a = sp[x, y]
            if d <= r_in:
                dp[x, y] = (r, g, b, 255)
            elif d >= r_out:
                dp[x, y] = (r, g, b, 0)
            else:
                t = (d - r_in) / max(0.001, r_out - r_in)
                dp[x, y] = (r, g, b, int(255 * (1.0 - t)))
    box = bbox_alpha(out, 20)
    if box:
        out = out.crop(box)
    return fit_square(out, SIZE, fill)


def knock_exterior(im: Image.Image) -> Image.Image:
    """Flood-fill near-black from corners; keep dark interior of the body."""
    im = im.convert("RGBA")
    w, h = im.size
    pix = im.load()
    seen = bytearray(w * h)
    stack = [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (w // 2, h - 1)]
    while stack:
        x, y = stack.pop()
        if x < 0 or y < 0 or x >= w or y >= h:
            continue
        i = y * w + x
        if seen[i]:
            continue
        seen[i] = 1
        r, g, b, _a = pix[x, y]
        if max(r, g, b) > 22:
            continue
        pix[x, y] = (r, g, b, 0)
        stack.extend(((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)))
    return im


def bbox_alpha(im: Image.Image, thresh: int = 18) -> tuple[int, int, int, int] | None:
    pix = im.load()
    w, h = im.size
    minx, miny, maxx, maxy = w, h, 0, 0
    found = False
    for y in range(h):
        for x in range(w):
            if pix[x, y][3] > thresh:
                found = True
                minx = min(minx, x)
                miny = min(miny, y)
                maxx = max(maxx, x)
                maxy = max(maxy, y)
    if not found:
        return None
    pad = 2
    return (max(0, minx - pad), max(0, miny - pad), min(w, maxx + 1 + pad), min(h, maxy + 1 + pad))


def fit_square(im: Image.Image, size: int, fill: float) -> Image.Image:
    bw, bh = im.size
    scale = (size * fill) / float(max(bw, bh))
    nw = max(1, int(round(bw * scale)))
    nh = max(1, int(round(bh * scale)))
    fitted = im.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(fitted, ((size - nw) // 2, (size - nh) // 2), fitted)
    return canvas


def process_file(name: str) -> None:
    path = os.path.join(SRC_DIR, name)
    im = Image.open(path).convert("RGBA")
    if has_outer_hud(im):
        im = inset_hud(im)
        print("  stripped hud", name)
    if name in FIT_ONLY:
        im = knock_exterior(im)
        box = bbox_alpha(im)
        if box:
            im = im.crop(box)
        out = fit_square(im, SIZE, 1.0)
    else:
        r = limb_radius(im)
        out = circularize(im, r, 1.0)
    out.save(path, "PNG")
    print("ok", name)


def main() -> None:
    names = sorted(f for f in os.listdir(SRC_DIR) if f.startswith("planet_") and f.endswith(".png"))
    for name in names:
        process_file(name)


if __name__ == "__main__":
    main()
