#!/usr/bin/env python3
"""Draws the Dual skill icons that have no Tiny Dungeon tile: 16x16 items in
the pack's palette, each with its 1 px dark outline, into
assets/sprites/original/skills/. Original art for Shiftstack, CC0 (see that
folder's License.txt). Run from the project root: python3 tools/build_skill_icons.py
"""

import math
import os

from PIL import Image

OUT = "assets/sprites/original/skills"
SIZE = 16
OUTLINE = (0x3F, 0x26, 0x31)
# Tiny Dungeon's colors, by letter.
PAL = {
    "w": (0xFF, 0xFF, 0xFF),
    "i": (0xE4, 0xED, 0xF9),
    "l": (0xC0, 0xCB, 0xDC),
    "m": (0x8B, 0x9B, 0xB4),
    "d": (0x52, 0x60, 0x7C),
    "n": (0x26, 0x2B, 0x44),
    "t": (0xEA, 0xA5, 0x6C),
    "b": (0xBD, 0x6C, 0x4A),
    "r": (0x76, 0x3B, 0x36),
    "R": (0xE8, 0x45, 0x37),
    "P": (0xFF, 0x70, 0x6D),
    "B": (0x00, 0x99, 0xDB),
    "C": (0x75, 0xE3, 0xFF),
    "G": (0x25, 0x95, 0x6A),
    "g": (0x43, 0xE1, 0xB3),
    "V": (0xD1, 0x76, 0xD0),
}


def blank():
    return [["." for _ in range(SIZE)] for _ in range(SIZE)]


def ascii_art(rows, left=0, top=0, grid=None):
    g = grid or blank()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                g[top + y][left + x] = ch
    return g


def disc(g, cx, cy, r, color, shade=None, light=None):
    """A filled circle; `shade` on its lower right, `light` on its upper left."""
    for y in range(SIZE):
        for x in range(SIZE):
            dx, dy = x + 0.5 - cx, y + 0.5 - cy
            if dx * dx + dy * dy <= r * r:
                c = color
                if shade and dx + dy > r * 0.75:
                    c = shade
                if light and dx + dy < -r * 0.9:
                    c = light
                g[y][x] = c
    return g


def intervene():  # A shield with a cross: guard the partner.
    return ascii_art(
        [
            "dddddddddd",
            "dlllCCmmmd",
            "dlllCCmmmd",
            "dlllCCmmmd",
            "dCCCCCCCCd",
            "dlllCCmmmd",
            "dlllCCmmmd",
            "dlllCCmmmd",
            ".dllCCmmd.",
            "..dlCCmd..",
            "...dCCd...",
            "....dd....",
        ],
        3,
        2,
    )


def shield_wall():  # Two shields side by side, overlapping: a wall over you both.
    g = ascii_art(
        [
            "dddddd",
            "dllmmd",
            "dllmmd",
            "dlBBmd",
            "dlBBmd",
            "dllmmd",
            ".dlmd.",
            "..dd..",
        ],
        1,
        4,
    )
    return ascii_art(
        [
            "dddddddd",
            "dlllmmmd",
            "dlllmmmd",
            "dllBBmmd",
            "dllBBmmd",
            "dlllmmmd",
            "dlllmmmd",
            ".dllmmd.",
            "..dlmd..",
            "...dd...",
        ],
        7,
        2,
        g,
    )


def stalwart():  # An anchor: it holds, whatever lands on it.
    return ascii_art(
        [
            "....mmm....",
            "...m...m...",
            "....mmm....",
            ".....l.....",
            "..lllllll..",
            ".....l.....",
            ".....l.....",
            ".....l.....",
            ".l...l...l.",
            ".ll..l..ll.",
            "..ll.l.ll..",
            "...lllll...",
            "....mmm....",
        ],
        2,
        1,
    )


def triage():  # A medical kit.
    return ascii_art(
        [
            "....mmmm....",
            "...m....m...",
            "wwwwwwwwwwww",
            "wwwwwRRwwwwl",
            "wwwwwRRwwwwl",
            "wwwRRRRRRwwl",
            "wwwRRRRRRwwl",
            "wwwwwRRwwwwl",
            "wwwwwRRwwwwl",
            "llllllllllll",
        ],
        2,
        3,
    )


def inspire():  # A crown.
    return ascii_art(
        [
            "t...t..t...t",
            "tt..tttt..tt",
            "ttt.tttt.ttt",
            "tttttttttttt",
            "ttRttBBttRtt",
            "tttttttttttt",
            "bbbbbbbbbbbb",
        ],
        2,
        4,
    )


def sanctuary():  # A bubble with a heart inside.
    g = disc(blank(), 8, 8, 6.4, "C", shade="B", light="w")
    return ascii_art(
        [
            ".P.P.",
            "PPPPP",
            ".PPP.",
            "..P..",
        ],
        6,
        6,
        g,
    )


def glacier():  # Ice shards on snow.
    g = blank()
    for cx, top in ((4, 6), (8, 1), (12, 5)):
        for y in range(top, 14):
            if y - top < 2:  # The point.
                g[y][cx] = "i" if y == top else "C"
                continue
            if y - top < 4:
                g[y][cx] = "i"
                g[y][cx + 1] = "C"
                continue
            g[y][cx - 1] = "i"
            g[y][cx] = "C"
            g[y][cx + 1] = "B"
    for x in range(2, 15):
        g[14][x] = "i"
    return g


def meteor():  # A burning rock falling from the upper right, in a wide trail of fire.
    g = blank()
    for y in range(SIZE):
        for x in range(SIZE):
            # Distance from the trail's axis (the diagonal toward the rock) and along it.
            across = abs((x - 5.5) + (y - 10.5)) / math.sqrt(2)
            along = ((x - 5.5) - (y - 10.5)) / math.sqrt(2)
            width = 1.2 + along * 0.28
            if 0 < along < 12 and across < width:
                g[y][x] = "t" if across < width * 0.4 else ("P" if across < width * 0.75 else "R")
    disc(g, 5.5, 10.5, 4.0, "b", shade="r", light="t")
    for x, y in ((4, 9), (6, 11), (7, 9)):  # Craters.
        g[y][x] = "r"
    return g


def ignite():  # A flame.
    return ascii_art(
        [
            "....R.......",
            "....RR......",
            "...RRR....R.",
            "...RRRR...R.",
            "..RRPRR..RR.",
            ".RRRPPRRRRR.",
            ".RRPPPRRRRR.",
            "RRRPPtPPRRRR",
            "RRPPttPPPRRR",
            "RRPPtttPPRRR",
            "RRPttwttPPRR",
            ".RPttwwttPR.",
            "..PPttttPP..",
            "...PPPPPP...",
        ],
        2,
        1,
    )


def vanish():  # A puff of smoke.
    g = blank()
    for cx, cy, r in ((5.5, 10.5, 3.4), (10.5, 10, 3.8), (8, 6, 3.4)):
        disc(g, cx, cy, r, "l", shade="m", light="i")
    for x, y in ((2, 3), (13, 3), (12, 2)):  # Wisps drifting off.
        g[y][x] = "l"
    return g


def backstab():  # A dagger, point down, and a drop of blood.
    g = blank()
    for k in range(7):  # The blade, from the tip at the top right.
        x, y = 13 - k, 1 + k
        g[y][x] = "l"
        g[y][x - 1] = "w"
        if y + 1 < SIZE:
            g[y + 1][x] = "m"
    for k in range(-2, 3):  # The guard, across the blade.
        g[8 + k][6 + k] = "t"
    for k in range(1, 5):  # The grip, then the pommel.
        g[8 + k][6 - k] = "b"
    g[13][1] = "t"
    for x, y in ((12, 10), (11, 11), (12, 11), (11, 12), (12, 12)):
        g[y][x] = "R"
    return g


def expose():  # A target.
    g = blank()
    bands = ((1.6, "R"), (3.0, "w"), (4.4, "R"), (5.8, "w"), (6.9, "R"))
    for y in range(SIZE):
        for x in range(SIZE):
            d = math.hypot(x + 0.5 - 8, y + 0.5 - 8)
            for edge, c in bands:
                if d < edge:
                    g[y][x] = c
                    break
    return g


def cripple():  # A ball and chain.
    g = disc(blank(), 10.5, 10.5, 4.2, "d", shade="n", light="m")
    for k in range(5):  # The chain, link by link, to the shackle.
        x, y = 4 + k, 4 + k
        g[y][x] = "l" if k % 2 == 0 else "m"
        g[y][x + 1] = "m" if k % 2 == 0 else "d"
    for x, y in ((1, 1), (2, 1), (3, 1), (1, 2), (3, 2), (1, 3), (2, 3), (3, 3)):
        g[y][x] = "m"  # The shackle, a ring.
    return g


# The Dual trees' third tier (D-025).
def bastion():  # A keep: battlements and a gate, holding the line.
    return ascii_art(
        [
            "ll.ll.ll.ll.",
            "lm.lm.lm.lm.",
            "lmmlmmlmmlmm",
            "lllllllllllm",
            "lmmlllllmmlm",
            "lllllllllllm",
            "llllnnnnlllm",
            "lllnddddnllm",
            "lllnddddnllm",
            "lllnddddnllm",
            "lllnddddnllm",
            "mmmnddddnmmm",
        ],
        2,
        2,
    )


def breakwater():  # A wave breaking into foam against a shield's edge.
    return ascii_art(
        [
            "......dddd....",
            ".....dllmmd...",
            "..ww.dllmmd...",
            ".wCCwdllmmd...",
            "wCBBCwlllmd...",
            "CB..BCwllmd...",
            "B....BCwlmd...",
            ".....BBCwd....",
            "....BBBBCw....",
            "..BBBBBBBCw...",
            ".BBBBBBBBBCCw.",
            "BBBBBBBBBBBBBC",
        ],
        1,
        2,
    )


def lifeline():  # A heart with a pulse line across it.
    return ascii_art(
        [
            "..RRR...RRR...",
            ".RPPRR.RPPRR..",
            "RPPRRRRRRRRRR.",
            "RPRRRRRRRRRRR.",
            "RRRRRRwRRRRRR.",
            "wwwwRwRwRwwwww",
            "RRRRwRRRwRRRR.",
            ".RRRRRRRRRRR..",
            "..RRRRRRRRR...",
            "...RRRRRRR....",
            "....RRRRR.....",
            ".....RRR......",
            "......R.......",
        ],
        1,
        2,
    )


def benediction():  # A halo over rays of light.
    g = ascii_art(
        [
            "...tttttt...",
            ".tt......tt.",
            "t..........t",
            ".tt......tt.",
            "...tttttt...",
        ],
        2,
        1,
    )
    return ascii_art(
        [
            "......w......",
            "..w...w...w..",
            "...w..w..w...",
            "....w.i.w....",
            ".....iii.....",
            "wwwiiiwiiiwww",
            ".....iii.....",
            "....w.i.w....",
            "...w..w..w...",
        ],
        1,
        6,
        g,
    )


def deep_freeze():  # A snowflake.
    return ascii_art(
        [
            "......C......",
            "...C.CwC.C...",
            "....CCwCC....",
            ".C...CwC...C.",
            "CwC...w...CwC",
            ".CwC..B..CwC.",
            "..CwwwBwwwC..",
            ".CwC..B..CwC.",
            "CwC...w...CwC",
            ".C...CwC...C.",
            "....CCwCC....",
            "...C.CwC.C...",
            "......C......",
        ],
        1,
        1,
    )


def cataclysm():  # A mountain bursting with fire.
    return ascii_art(
        [
            "..P...R...P...",
            "...R.PRP.R....",
            "....RPtPR.....",
            ".....RtR......",
            ".....bRb......",
            "....bbRbb.....",
            "...bbbRRbb....",
            "...bbRbbbbb...",
            "..bbbbbbrbb...",
            ".bbbrbbbbbrb..",
            ".brbbbbrbbbbb.",
            "rrbbbrrbbbrrbb",
        ],
        1,
        2,
    )


def assassinate():  # A skull.
    return ascii_art(
        [
            "...iiiiii...",
            "..iiiiiiii..",
            ".iiiiiiiiil.",
            ".iiiiiiiiil.",
            ".innniinnnl.",
            ".innniinnnl.",
            ".iinniinnil.",
            "..iiiniiil..",
            "...iinnil...",
            "...ililil...",
            "...l.l.l....",
        ],
        2,
        2,
    )


def contagion():  # A drop of poison, and the drops it spreads to.
    return ascii_art(
        [
            "....G.........",
            "....G......G..",
            "...GgG.....G..",
            "...GgG....GgG.",
            "..GggGG...GgG.",
            "..GgwgG....G..",
            ".GgwggGG......",
            ".GggggGG..G...",
            ".GgggGGG..G...",
            ".GGgGGGG.GgG..",
            "..GGGGG..GgG..",
            "...GGG....G...",
        ],
        1,
        2,
    )


def shell_shock():  # A shell bursting into a star of Break.
    return ascii_art(
        [
            "..........R...",
            "......R..RtR..",
            ".......RPtwtP.",
            "........RtwtR.",
            ".....mmm.RtR..",
            "....mlllm..R..",
            "...mlllmd.....",
            "..mlllmd......",
            ".mlllmd.......",
            ".mllmd........",
            ".bmmd.........",
            "bbbd..........",
            ".bb...........",
        ],
        1,
        1,
    )


def bombard():  # A cannon on its wheel.
    return ascii_art(
        [
            "...........PR.",
            "..........RtP.",
            "........dd.R..",
            "......ddmmd...",
            "....ddmmlmd...",
            "..ddmmllmd....",
            ".dmmllmmd.....",
            ".dmlmmdd......",
            "..dmdbbbb.....",
            "...dbrttrb....",
            "...brtbbtrb...",
            "...brbrrbrb...",
            "...brtbbtrb...",
            "....brttrb....",
        ],
        1,
        1,
    )


def payload():  # A bomb with a lit fuse.
    return ascii_art(
        [
            "..........RPR.",
            "...........t..",
            "..........b...",
            ".........b....",
            "......ddmd....",
            "....nnddmdnn..",
            "...nnnnnnndnn.",
            "..nnmlnnnnnnn.",
            "..nmlnnnnnnnn.",
            "..nnnnnnnnnnn.",
            "..nnnnnnnnnnn.",
            "...nnnnnnnnn..",
            "....nnnnnnn...",
            "......nnn.....",
        ],
        1,
        1,
    )


def relay():  # A mast sending its signal both ways.
    return ascii_art(
        [
            ".C..........C.",
            "C..C......C..C",
            "C.C..CRRC..C.C",
            "C.C..RtPR..C.C",
            "C..C..RR..C..C",
            ".C....md....C.",
            "......md......",
            ".....mmdd.....",
            ".....m..d.....",
            "....mm..dd....",
            "....m....d....",
            "...mm....dd...",
            "...mmmmmmdd...",
        ],
        1,
        2,
    )


def sync_fire():  # Two bolts striking side by side.
    return ascii_art(
        [
            "....tt.....tt.",
            "...tt.....tt..",
            "..tt.....tt...",
            ".ttttt..ttttt.",
            "...tt.....tt..",
            "..tt.....tt...",
            ".tt.....tt....",
            "tt.....tt.....",
        ],
        1,
        4,
    )


def overdrive():  # A gear with a bolt through it.
    return ascii_art(
        [
            ".....mm.......",
            "..m..mm..m....",
            ".mmmmllmmmm...",
            "..mllllllm....",
            "..mll..tt.m...",
            "mmml..tt..lmm.",
            "mmml.tttt.lmm.",
            "..mll..tt.m...",
            "..mll.tt.lm...",
            ".mmmmllmmmm...",
            "..m..mm..m....",
            ".....mm.......",
        ],
        1,
        2,
    )


ICONS = {
    "intervene": intervene,
    "shield_wall": shield_wall,
    "stalwart": stalwart,
    "triage": triage,
    "inspire": inspire,
    "sanctuary": sanctuary,
    "glacier": glacier,
    "ignite": ignite,
    "meteor": meteor,
    "vanish": vanish,
    "backstab": backstab,
    "expose": expose,
    "cripple": cripple,
    "bastion": bastion,
    "breakwater": breakwater,
    "lifeline": lifeline,
    "benediction": benediction,
    "deep_freeze": deep_freeze,
    "cataclysm": cataclysm,
    "assassinate": assassinate,
    "contagion": contagion,
    "shell_shock": shell_shock,
    "bombard": bombard,
    "payload": payload,
    "relay": relay,
    "sync_fire": sync_fire,
    "overdrive": overdrive,
}


def render(g):
    img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    for y in range(SIZE):
        for x in range(SIZE):
            if g[y][x] != ".":
                img.putpixel((x, y), PAL[g[y][x]] + (255,))
    for y in range(SIZE):  # The outline: every empty pixel touching the art.
        for x in range(SIZE):
            if g[y][x] != ".":
                continue
            near = [
                g[y + dy][x + dx]
                for dy in (-1, 0, 1)
                for dx in (-1, 0, 1)
                if 0 <= y + dy < SIZE and 0 <= x + dx < SIZE
            ]
            if any(c != "." for c in near):
                img.putpixel((x, y), OUTLINE + (255,))
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, draw in ICONS.items():
        render(draw()).save(os.path.join(OUT, name + ".png"))


if __name__ == "__main__":
    main()
