#!/usr/bin/env python3
"""Draws the web app's icons (Add to Home Screen) from the game's own tile art:
four tiles, sword, heart, diamond and star, on the game's background. Original
art, CC0 like the rest of assets/sprites/original. Run after changing the
look:  python3 tools/build_icons.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets" / "sprites" / "original"
SIZES = [144, 180, 512]
BG = (20, 22, 28)
TILES = [  # (tile color, glyph)
    ((229, 72, 77), "sword"),
    ((242, 131, 182), "heart"),
    ((242, 201, 76), "diamond"),
    ((164, 111, 240), "star"),
]


def darker(c, f=0.4):
    return tuple(int(v * f) for v in c)


def glyph(d, kind, cx, cy, s, col):
    def p(x, y):
        return (cx + x * s, cy + y * s)

    if kind == "sword":
        d.polygon([p(-2.5, 4), p(-2.5, -8), p(0, -12), p(2.5, -8), p(2.5, 4)], fill=col)
        d.rectangle([p(-8, 4), p(8, 7.5)], fill=col)
        d.rectangle([p(-2, 7), p(2, 13)], fill=col)
    elif kind == "heart":
        for x in (-5, 5):
            d.ellipse([p(x - 5.6, -3 - 5.6), p(x + 5.6, -3 + 5.6)], fill=col)
        d.polygon([p(-10.4, -1), p(10.4, -1), p(0, 10.5)], fill=col)
    elif kind == "diamond":
        d.polygon([p(0, -12), p(10, -2), p(0, 12), p(-10, -2)], fill=col)
    else:
        pts = []
        for i in range(10):
            r = 12 if i % 2 == 0 else 5
            a = -math.pi / 2 + i * math.pi / 5
            pts.append(p(math.cos(a) * r, math.sin(a) * r))
        d.polygon(pts, fill=col)


def icon(size):
    big = size * 4  # Drawn large, then scaled down smoothly.
    img = Image.new("RGBA", (big, big), BG + (255,))
    d = ImageDraw.Draw(img)
    pad = big * 0.1
    gap = big * 0.04
    cell = (big - 2 * pad - gap) / 2
    for i, (col, kind) in enumerate(TILES):
        x0 = pad + (i % 2) * (cell + gap)
        y0 = pad + (i // 2) * (cell + gap)
        d.rounded_rectangle([x0, y0, x0 + cell, y0 + cell], radius=cell * 0.12, fill=col)
        d.rectangle([x0 + cell * 0.08, y0 + cell * 0.04, x0 + cell * 0.92, y0 + cell * 0.1],
                    fill=tuple(min(255, int(v * 1.25)) for v in col))
        glyph(d, kind, x0 + cell / 2, y0 + cell / 2, cell / 30, darker(col))
    return img.resize((size, size), Image.LANCZOS)


def main():
    for s in SIZES:
        path = OUT / f"web_icon_{s}.png"
        icon(s).save(path)
        print(path.relative_to(OUT.parent.parent.parent))


if __name__ == "__main__":
    main()
