#!/usr/bin/env python3
"""Generate Style B chamfered UI chrome (transparent PNG, 9-slice friendly)."""

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "assets" / "ui" / "frames"
OUT.mkdir(parents=True, exist_ok=True)

CYAN = (0, 229, 255, 255)
CYAN_DIM = (0, 229, 255, 90)
ORANGE = (255, 122, 24, 255)
TEAL = (13, 148, 136, 255)
TEAL_HI = (94, 234, 212, 255)
NAVY = (18, 26, 40, 235)
NAVY_SOLID = (14, 20, 34, 245)
CARD = (22, 34, 56, 240)
RED = (239, 68, 68, 255)
GOLD = (255, 209, 102, 255)


def chamfer_pts(x0, y0, x1, y1, c):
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


def glow_layer(size, pts, color, blur):
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon(pts, fill=color)
    return img.filter(ImageFilter.GaussianBlur(blur))


def panel(size, fill, border, chamfer, pad=8, glow=True, glow_color=None):
    w, h = size
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    x0, y0, x1, y1 = pad, pad, w - pad - 1, h - pad - 1
    pts = chamfer_pts(x0, y0, x1, y1, chamfer)
    if glow:
        gc = glow_color or (border[0], border[1], border[2], 70)
        glow_img = glow_layer((w, h), chamfer_pts(x0 - 1, y0 - 1, x1 + 1, y1 + 1, chamfer + 1), gc, 3.5)
        img = Image.alpha_composite(img, glow_img)
    d = ImageDraw.Draw(img)
    d.polygon(pts, fill=fill)
    d.line(pts + [pts[0]], fill=border, width=2)
    # inner top highlight (machined metal)
    hx0, hy0 = x0 + chamfer + 2, y0 + 3
    hx1 = x1 - chamfer - 2
    d.line([(hx0, hy0), (hx1, hy0)], fill=(255, 255, 255, 28), width=1)
    return img


def save(name, img):
    path = OUT / name
    img.save(path)
    print(path, img.size)


def icon_hull(sz=64):
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = sz // 2
    r = 18
    pts = chamfer_pts(c - r, c - r, c + r, c + r, 6)
    d.polygon(pts, fill=(40, 12, 16, 255), outline=RED)
    d.polygon(
        [(c, c - 8), (c + 7, c + 2), (c + 4, c + 8), (c - 4, c + 8), (c - 7, c + 2)],
        fill=RED,
    )
    return img


def icon_energy(sz=64):
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = sz // 2
    d.regular_polygon((c, c, 18), 6, fill=(8, 40, 48, 255), outline=CYAN)
    d.polygon([(c + 2, c - 10), (c - 6, c + 1), (c, c + 1), (c - 2, c + 10), (c + 6, c - 1), (c, c - 1)], fill=CYAN)
    return img


def icon_alloy(sz=64):
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(16, 28), (32, 18), (48, 28), (48, 40), (32, 50), (16, 40)], fill=(90, 64, 16, 255), outline=GOLD)
    d.line([(16, 28), (32, 38), (48, 28)], fill=GOLD, width=1)
    d.line([(32, 38), (32, 50)], fill=GOLD, width=1)
    return img


def icon_wave(sz=64):
    img = Image.new("RGBA", (sz, sz), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for i, y in enumerate((22, 32, 42)):
        a = 180 if i == 1 else 110
        d.polygon([(14, y), (28, y - 7), (28, y - 1), (50, y - 1), (50, y + 1), (28, y + 1), (28, y + 7)], fill=(*ORANGE[:3], a))
    return img


def main():
    save("panel_9slice.png", panel((96, 96), NAVY, CYAN, 14))
    save("modal_9slice.png", panel((128, 128), NAVY_SOLID, CYAN, 16, pad=10))
    save("hud_chip_9slice.png", panel((80, 80), CARD, CYAN_DIM, 10, pad=6, glow=False))
    save("button_primary_9slice.png", panel((96, 64), (12, 110, 100, 245), TEAL_HI, 12, pad=6))
    save("button_primary_hover_9slice.png", panel((96, 64), (20, 140, 124, 255), (153, 246, 228, 255), 12, pad=6))
    save("button_secondary_9slice.png", panel((96, 64), (28, 48, 78, 245), CYAN_DIM, 12, pad=6, glow=False))
    save("button_secondary_hover_9slice.png", panel((96, 64), (40, 70, 110, 255), CYAN, 12, pad=6))
    track = panel((96, 32), (10, 16, 28, 255), (0, 229, 255, 60), 8, pad=4, glow=False)
    save("bar_track_9slice.png", track)
    fill_o = panel((96, 32), (255, 122, 24, 230), ORANGE, 8, pad=4, glow=False)
    save("bar_fill_orange_9slice.png", fill_o)
    fill_c = panel((96, 32), (0, 180, 200, 230), CYAN, 8, pad=4, glow=False)
    save("bar_fill_green_9slice.png", fill_c)
    save("icon_hull.png", icon_hull())
    save("icon_energy.png", icon_energy())
    save("icon_alloy.png", icon_alloy())
    save("icon_wave.png", icon_wave())


if __name__ == "__main__":
    main()
