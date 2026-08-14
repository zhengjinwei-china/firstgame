#!/usr/bin/env python3
"""把生成的星骸塔/特效图抠成透明 512 PNG，并绘制可用的九宫格框。"""

from __future__ import annotations

import hashlib
from collections import deque
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = Path("/Users/zjw/.cursor/projects/Users-zjw-GODOT-firstgame/assets")
TOWERS = ROOT / "assets" / "towers"
VFX = ROOT / "assets" / "vfx"
FRAMES = ROOT / "assets" / "ui" / "frames"
SIZE = 512

HEADS = [
    "ossuary_head.png",
    "ossuary_head_l3.png",
    "arcanist_head.png",
    "arcanist_head_l3.png",
    "wyrm_head.png",
    "wyrm_head_l3.png",
    "lich_head.png",
    "lich_head_l3.png",
]
FX = [
    ("fx_soul_orb.png", "soul_orb.png"),
    ("fx_rune_ring.png", "rune_ring.png"),
    ("fx_dragon_breath.png", "dragon_breath.png"),
    ("fx_execute.png", "execute.png"),
    ("fx_lv3_aura.png", "lv3_aura.png"),
]


def _sat_lum(r: int, g: int, b: int) -> tuple[float, float]:
    mx = max(r, g, b)
    mn = min(r, g, b)
    lum = (r + g + b) / 3.0
    sat = (mx - mn) / 255.0
    return sat, lum


def _is_leftover_fill(r: int, g: int, b: int, a: int) -> bool:
    """AI 图没抠干净的白底 / 浅灰棋盘格。高光骨骼留在连通块外，不会被洪水填掉。"""
    if a < 20:
        return True
    sat, lum = _sat_lum(r, g, b)
    if sat < 0.16 and lum >= 208:
        return True
    if sat < 0.10 and lum >= 188:
        return True
    return False


def knockout(src: Image.Image) -> Image.Image:
    im = src.convert("RGBA")
    w, h = im.size
    px = im.load()

    # 去掉贴边黄底标签条
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 8:
                continue
            sat, lum = _sat_lum(r, g, b)
            near_edge = y < 70 or y > h - 70 or x < 8 or x > w - 8
            if near_edge and r > 160 and g > 110 and b < 90 and sat > 0.28:
                px[x, y] = (0, 0, 0, 0)

    # 从透明边洪水填掉连着的白底，避免把角色身上的小块高光挖穿
    seen = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            edge = x == 0 or y == 0 or x == w - 1 or y == h - 1
            if a < 20 or (edge and _is_leftover_fill(r, g, b, a)):
                q.append((x, y))
                seen[y * w + x] = 1

    while q:
        x, y = q.popleft()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            nx, ny = x + dx, y + dy
            if nx < 0 or ny < 0 or nx >= w or ny >= h:
                continue
            i = ny * w + nx
            if seen[i]:
                continue
            r, g, b, a = px[nx, ny]
            if _is_leftover_fill(r, g, b, a):
                seen[i] = 1
                q.append((nx, ny))

    # 白边抗锯齿：贴着透明的浅色像素收一圈
    kill: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a < 20:
                continue
            sat, lum = _sat_lum(r, g, b)
            if not (sat < 0.22 and lum >= 200):
                continue
            trans_n = 0
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if nx < 0 or ny < 0 or nx >= w or ny >= h or px[nx, ny][3] < 20:
                    trans_n += 1
            if trans_n >= 2:
                kill.append((x, y))
    for x, y in kill:
        px[x, y] = (0, 0, 0, 0)

    # 封闭内圈的大块白底（符文环中心）连不到边缘，按连通块清掉
    drop_large_fill_blobs(im, min_size=2500)
    return im


def drop_large_fill_blobs(im: Image.Image, min_size: int = 2500) -> None:
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    dirs8 = ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1))
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if seen[i]:
                continue
            r, g, b, a = px[x, y]
            if a < 20 or not _is_leftover_fill(r, g, b, a):
                continue
            blob: list[tuple[int, int]] = []
            q: deque[tuple[int, int]] = deque([(x, y)])
            seen[i] = 1
            while q:
                cx, cy = q.popleft()
                blob.append((cx, cy))
                for dx, dy in dirs8:
                    nx, ny = cx + dx, cy + dy
                    if nx < 0 or ny < 0 or nx >= w or ny >= h:
                        continue
                    ni = ny * w + nx
                    if seen[ni]:
                        continue
                    rr, gg, bb, aa = px[nx, ny]
                    if aa >= 20 and _is_leftover_fill(rr, gg, bb, aa):
                        seen[ni] = 1
                        q.append((nx, ny))
            if len(blob) >= min_size:
                for bx, by in blob:
                    px[bx, by] = (0, 0, 0, 0)


def crop_pad(im: Image.Image, canvas: int = SIZE, pad_ratio: float = 0.08) -> Image.Image:
    alpha = im.split()[-1]
    bbox = alpha.getbbox()
    if bbox is None:
        return Image.new("RGBA", (canvas, canvas), (0, 0, 0, 0))
    cropped = im.crop(bbox)
    cw, ch = cropped.size
    side = int(max(cw, ch) * (1.0 + pad_ratio * 2))
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.paste(cropped, ((side - cw) // 2, (side - ch) // 2), cropped)
    return square.resize((canvas, canvas), Image.Resampling.LANCZOS)


def save(path: Path, im: Image.Image) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    im.save(path, "PNG")
    print(f"wrote {path.relative_to(ROOT)}")


def process_named(src_name: str, dst: Path) -> Image.Image | None:
    src = SRC / src_name
    if not src.exists():
        print(f"missing {src}")
        return None
    im = knockout(Image.open(src))
    im = crop_pad(im)
    save(dst, im)
    return im


def make_cut_panel(
    size: int,
    fill: tuple[int, int, int, int],
    border: tuple[int, int, int, int],
    glow: tuple[int, int, int, int],
    cut: int,
    border_w: int,
) -> Image.Image:
    im = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def octagon(inset: int) -> list[tuple[int, int]]:
        c = cut + inset // 4
        x0, y0 = inset, inset
        x1, y1 = size - 1 - inset, size - 1 - inset
        return [
            (x0 + c, y0),
            (x1 - c, y0),
            (x1, y0 + c),
            (x1, y1 - c),
            (x1 - c, y1),
            (x0 + c, y1),
            (x0, y1 - c),
            (x0, y0 + c),
        ]

    glow_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    gd.polygon(octagon(6), fill=glow)
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(8))
    im = Image.alpha_composite(im, glow_layer)
    d = ImageDraw.Draw(im)
    d.polygon(octagon(10), fill=border)
    d.polygon(octagon(10 + border_w), fill=fill)
    # 内圈紫辉
    inner = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    idraw = ImageDraw.Draw(inner)
    idraw.polygon(octagon(18 + border_w), outline=(168, 85, 247, 90), width=2)
    im = Image.alpha_composite(im, inner)
    return im


def draw_mini_skull(d: ImageDraw.ImageDraw, cx: int, cy: int, s: int, col: tuple[int, int, int, int]) -> None:
    d.ellipse((cx - s, cy - s, cx + s, cy + int(s * 0.85)), fill=col)
    eye = (20, 20, 28, 220)
    d.ellipse((cx - int(s * 0.55), cy - int(s * 0.25), cx - int(s * 0.12), cy + int(s * 0.18)), fill=eye)
    d.ellipse((cx + int(s * 0.12), cy - int(s * 0.25), cx + int(s * 0.55), cy + int(s * 0.18)), fill=eye)
    d.polygon(
        [(cx, cy + int(s * 0.15)), (cx - int(s * 0.18), cy + int(s * 0.55)), (cx + int(s * 0.18), cy + int(s * 0.55))],
        fill=eye,
    )


def make_row_panel(
    width: int,
    height: int,
    fill: tuple[int, int, int, int],
    border: tuple[int, int, int, int],
    glow: tuple[int, int, int, int],
    cut: int,
    border_w: int,
) -> Image.Image:
    im = Image.new("RGBA", (width, height), (0, 0, 0, 0))

    def octagon(inset: int) -> list[tuple[int, int]]:
        c = cut + inset // 4
        x0, y0 = inset, inset
        x1, y1 = width - 1 - inset, height - 1 - inset
        return [
            (x0 + c, y0),
            (x1 - c, y0),
            (x1, y0 + c),
            (x1, y1 - c),
            (x1 - c, y1),
            (x0 + c, y1),
            (x0, y1 - c),
            (x0, y0 + c),
        ]

    glow_layer = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow_layer)
    gd.polygon(octagon(2), fill=glow)
    glow_layer = glow_layer.filter(ImageFilter.GaussianBlur(2))
    im = Image.alpha_composite(im, glow_layer)
    d = ImageDraw.Draw(im)
    d.polygon(octagon(3), fill=border)
    d.polygon(octagon(3 + border_w), fill=fill)
    inner = Image.new("RGBA", (width, height), (0, 0, 0, 0))
    idraw = ImageDraw.Draw(inner)
    idraw.polygon(octagon(6 + border_w), outline=(168, 85, 247, 70), width=1)
    im = Image.alpha_composite(im, inner)
    return im


def make_relic_frames() -> None:
    card = make_cut_panel(SIZE, (18, 28, 48, 235), (255, 209, 102, 255), (255, 209, 102, 70), 48, 8)
    d = ImageDraw.Draw(card)
    skull_col = (226, 232, 240, 230)
    for cx, cy in ((56, 56), (SIZE - 56, 56), (56, SIZE - 56), (SIZE - 56, SIZE - 56)):
        draw_mini_skull(d, cx, cy, 14, skull_col)
    save(FRAMES / "relic_card_9slice.png", card)

    sel = make_cut_panel(SIZE, (28, 22, 52, 245), (255, 230, 140, 255), (192, 132, 252, 110), 48, 10)
    d = ImageDraw.Draw(sel)
    for cx, cy in ((56, 56), (SIZE - 56, 56), (56, SIZE - 56), (SIZE - 56, SIZE - 56)):
        draw_mini_skull(d, cx, cy, 15, (250, 250, 255, 255))
    save(FRAMES / "relic_card_selected_9slice.png", sel)

    panel = make_cut_panel(SIZE, (14, 22, 40, 242), (196, 132, 252, 255), (0, 229, 255, 50), 40, 7)
    save(FRAMES / "relic_panel_9slice.png", panel)

    btn = make_cut_panel(256, (15, 90, 80, 255), (255, 209, 102, 255), (255, 209, 102, 80), 28, 6)
    btn = btn.resize((512, 192), Image.Resampling.LANCZOS)
    save(FRAMES / "button_relic_9slice.png", btn)
    hover = make_cut_panel(256, (20, 130, 110, 255), (255, 236, 170, 255), (255, 236, 170, 100), 28, 6)
    hover = hover.resize((512, 192), Image.Resampling.LANCZOS)
    save(FRAMES / "button_relic_hover_9slice.png", hover)

    # 兑换列表横条：细金边，九宫格拉宽后仍是细框而不是黄条
    row = make_row_panel(512, 128, (18, 24, 42, 235), (255, 209, 102, 255), (255, 209, 102, 40), 14, 3)
    rd = ImageDraw.Draw(row)
    for cx, cy in ((18, 18), (512 - 18, 18), (18, 128 - 18), (512 - 18, 128 - 18)):
        draw_mini_skull(rd, cx, cy, 7, (226, 232, 240, 220))
    save(FRAMES / "relic_row_9slice.png", row)
    owned = make_row_panel(512, 128, (28, 22, 52, 242), (255, 230, 140, 255), (192, 132, 252, 55), 14, 3)
    od = ImageDraw.Draw(owned)
    for cx, cy in ((18, 18), (512 - 18, 18), (18, 128 - 18), (512 - 18, 128 - 18)):
        draw_mini_skull(od, cx, cy, 7, (250, 250, 255, 230))
    save(FRAMES / "relic_row_owned_9slice.png", owned)


def composite_full(tid: str) -> None:
    canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    pad_path = TOWERS / "tower_pad.png"
    head_path = TOWERS / f"{tid}_head.png"
    if pad_path.exists():
        pad = Image.open(pad_path).convert("RGBA").resize((SIZE, SIZE), Image.Resampling.LANCZOS)
        canvas.alpha_composite(pad)
    if head_path.exists():
        head = Image.open(head_path).convert("RGBA").resize((int(SIZE * 0.86), int(SIZE * 0.86)), Image.Resampling.LANCZOS)
        ox = (SIZE - head.size[0]) // 2
        oy = max(0, (SIZE - head.size[1]) // 2 - 18)
        canvas.alpha_composite(head, (ox, oy))
    save(TOWERS / f"{tid}.png", canvas)


def to_silhouette(src: Image.Image) -> Image.Image:
    alpha = src.split()[-1]
    mask = alpha.point(lambda a: 255 if a > 24 else 0)
    solid = Image.new("RGBA", src.size, (18, 24, 38, 255))
    solid.putalpha(mask)
    ring = mask.filter(ImageFilter.MaxFilter(5))
    outline_mask = ImageChops.subtract(ring, mask)
    outline = Image.new("RGBA", src.size, (255, 209, 102, 210))
    outline.putalpha(outline_mask)
    out = Image.new("RGBA", src.size, (0, 0, 0, 0))
    out.alpha_composite(solid)
    out.alpha_composite(outline)
    return out


def write_import(path: Path) -> None:
    rel = path.as_posix()
    digest = hashlib.md5(str(path.relative_to(ROOT)).encode()).hexdigest()
    uid = "uid://r" + digest[:12]
    dest = f"res://.godot/imported/{path.name}-{digest[:16]}.ctex"
    text = f"""[remap]

importer="texture"
type="CompressedTexture2D"
uid="{uid}"
path="{dest}"
metadata={{
"vram_texture": false
}}

[deps]

source_file="res://{path.relative_to(ROOT).as_posix()}"
dest_files=["{dest}"]

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""
    path.with_suffix(path.suffix + ".import").write_text(text, encoding="utf-8")


def cleanup_ingame_pngs() -> list[Path]:
    """源图不在时，直接清项目里已导入的脏白底。"""
    written: list[Path] = []
    heads = [
        "ossuary_head.png",
        "ossuary_head_l2.png",
        "ossuary_head_l3.png",
        "arcanist_head.png",
        "arcanist_head_l2.png",
        "arcanist_head_l3.png",
        "wyrm_head.png",
        "wyrm_head_l2.png",
        "wyrm_head_l3.png",
        "lich_head.png",
        "lich_head_l2.png",
        "lich_head_l3.png",
    ]
    for name in heads:
        path = TOWERS / name
        if not path.exists():
            continue
        im = knockout(Image.open(path))
        im = crop_pad(im)
        save(path, im)
        written.append(path)
    for _src, dst_name in FX:
        path = VFX / dst_name
        if not path.exists():
            continue
        im = knockout(Image.open(path))
        im = crop_pad(im, pad_ratio=0.04)
        save(path, im)
        written.append(path)
    return written


def rebuild_composites() -> list[Path]:
    written: list[Path] = []
    for tid in ("ossuary", "arcanist", "wyrm", "lich"):
        composite_full(tid)
        written.append(TOWERS / f"{tid}.png")
        src = Image.open(TOWERS / f"{tid}.png").convert("RGBA")
        sil = to_silhouette(src)
        save(TOWERS / f"{tid}_silhouette.png", sil)
        written.append(TOWERS / f"{tid}_silhouette.png")
        l2 = TOWERS / f"{tid}_head_l2.png"
        head = TOWERS / f"{tid}_head.png"
        if head.exists():
            Image.open(head).save(l2)
            written.append(l2)
    return written


def main() -> None:
    written: list[Path] = []
    has_src = any((SRC / name).exists() for name in HEADS)
    if has_src:
        for name in HEADS:
            im = process_named(name, TOWERS / name)
            if im:
                written.append(TOWERS / name)
        for src_name, dst_name in FX:
            im = process_named(src_name, VFX / dst_name)
            if im:
                written.append(VFX / dst_name)
        make_relic_frames()
        written.extend(
            [
                FRAMES / "relic_card_9slice.png",
                FRAMES / "relic_card_selected_9slice.png",
                FRAMES / "relic_panel_9slice.png",
                FRAMES / "button_relic_9slice.png",
                FRAMES / "button_relic_hover_9slice.png",
            ]
        )
    else:
        print("source dumps missing; cleaning in-game PNGs")
        written.extend(cleanup_ingame_pngs())
    written.extend(rebuild_composites())
    # 不要手写 .import：错误 hash 会让 Godot 加载失败，战场上只剩底座。


if __name__ == "__main__":
    main()
