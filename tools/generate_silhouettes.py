#!/usr/bin/env python3
"""从现有塔/怪贴图生成图鉴未解锁剪影 PNG。"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
TOWERS = ROOT / "assets" / "towers"
ENEMIES = ROOT / "assets" / "enemies"
SIZE = 512
FILL = (18, 24, 38, 255)
OUTLINE = (0, 229, 255, 210)

TOWER_IDS = ["pulse", "hammer", "prism", "gravity", "mine", "relay", "arc", "bastion", "tempest", "frostline", "chrono", "ossuary", "arcanist", "wyrm", "lich"]
ENEMY_IDS = ["scout", "armor", "splitter", "shield", "boss", "skitter", "bulwark", "hornet", "moth", "bomber", "volt_mite", "razorback", "crystal_guard", "broodling", "phase_wisp", "sunskipper", "null_drone", "siege_crawler", "repair_beetle", "mirror_hydra", "boss_warden", "boss_siren", "boss_colossus", "boss_swarmcore", "boss_singularity"]


def to_silhouette(src: Image.Image) -> Image.Image:
    im = src.convert("RGBA")
    alpha = im.split()[-1]
    mask = alpha.point(lambda a: 255 if a > 24 else 0)
    solid = Image.new("RGBA", im.size, FILL)
    solid.putalpha(mask)
    ring = mask.filter(ImageFilter.MaxFilter(5))
    outline_mask = ImageChops.subtract(ring, mask)
    outline = Image.new("RGBA", im.size, OUTLINE)
    outline.putalpha(outline_mask)
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(solid)
    out.alpha_composite(outline)
    return out


def composite_tower(tid: str) -> Image.Image:
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pad = TOWERS / "tower_pad.png"
    head = TOWERS / f"{tid}_head.png"
    body = TOWERS / f"{tid}.png"
    if pad.exists():
        p = Image.open(pad).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
        canvas.alpha_composite(p)
    if head.exists():
        h = Image.open(head).convert("RGBA").resize((int(SIZE * 0.86), int(SIZE * 0.86)), Image.Resampling.LANCZOS)
        ox = (SIZE - h.size[0]) // 2
        oy = max(0, (SIZE - h.size[1]) // 2 - 18)
        canvas.alpha_composite(h, (ox, oy))
    elif body.exists():
        b = Image.open(body).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
        canvas.alpha_composite(b)
    return canvas


def draw_enemy_shape(eid: str) -> Image.Image:
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    c = SIZE // 2
    col = (255, 255, 255, 255)

    def poly(pts: list[tuple[float, float]]) -> None:
        d.polygon([(c + x, c + y) for x, y in pts], fill=col)

    def circ(x: float, y: float, r: float) -> None:
        d.ellipse((c + x - r, c + y - r, c + x + r, c + y + r), fill=col)

    def rect(x: float, y: float, w: float, h: float) -> None:
        d.rectangle((c + x, c + y, c + x + w, c + y + h), fill=col)

    s = 9.0
    if eid == "skitter":
        poly([(0, -8 * s), (10 * s, -2 * s), (6 * s, 8 * s), (-6 * s, 8 * s), (-10 * s, -2 * s)])
        circ(0, -2 * s, 3 * s)
    elif eid == "bulwark":
        rect(-18 * s, -14 * s, 36 * s, 28 * s)
        circ(0, -2 * s, 5 * s)
    elif eid == "hornet":
        poly([(0, -14 * s), (16 * s, 0), (0, 10 * s), (-16 * s, 0)])
        circ(0, 0, 4 * s)
    elif eid == "moth":
        poly([(-18 * s, -4 * s), (-6 * s, -12 * s), (0, -2 * s), (6 * s, -12 * s), (18 * s, -4 * s), (0, 10 * s)])
        circ(0, 2 * s, 3 * s)
    elif eid == "bomber":
        poly([(0, -12 * s), (18 * s, 2 * s), (8 * s, 12 * s), (-8 * s, 12 * s), (-18 * s, 2 * s)])
        circ(0, 8 * s, 6 * s)
    else:
        circ(0, 0, 14 * s)
    return im


def save(path: Path, im: Image.Image) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, "PNG")
    print(f"wrote {path.relative_to(ROOT)}")


def main() -> None:
    for tid in TOWER_IDS:
        src = composite_tower(tid)
        save(TOWERS / f"{tid}_silhouette.png", to_silhouette(src))
    for eid in ENEMY_IDS:
        src_path = ENEMIES / f"{eid}.png"
        if src_path.exists():
            src = Image.open(src_path)
        else:
            src = draw_enemy_shape(eid)
        save(ENEMIES / f"{eid}_silhouette.png", to_silhouette(src))


if __name__ == "__main__":
    main()
