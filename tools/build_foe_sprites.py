#!/usr/bin/env python3
"""Draws the Dual-only foes that have no Tiny Dungeon sprite: 16x16 creatures
in the pack's palette and outline, into assets/sprites/original/foes/.
Original art for Shiftstack, CC0 (see that folder's License.txt). The game
tints some of them per foe (Campaign.ENEMIES "tint"), so they are drawn in
light, mostly neutral colors. Run from the project root:
python3 tools/build_foe_sprites.py
"""

import os
import sys

sys.dont_write_bytecode = True  # No __pycache__ in tools/ from the import below.
from build_skill_icons import ascii_art, render  # noqa: E402

OUT = "assets/sprites/original/foes"


def golem():  # A squat stone body, a heavy brow and one glowing seam.
    return ascii_art(
        [
            "....dddddd....",
            "...dllllllmd..",
            "...dlnCnCnmd..",
            "...dllllllmd..",
            ".dddmmmmmmmddd",
            "dllldllCllldlld",
            "dllldlllCmldllm",
            "dllmdlllllmdlmd",
            ".dmmdmmmmmmdmd.",
            "....dlllmmd....",
            "...dllmddlmd...",
            "...dlmd.dlmd...",
            "..dmmmd.dmmmd..",
        ],
        0,
        2,
    )


def sporecap():  # A walking mushroom with spotted cap and a grumpy face.
    return ascii_art(
        [
            ".....RRRRRR.....",
            "...RRwRRRRwRR...",
            "..RRRRRRwRRRRR..",
            ".RwRRRRRRRRRwRR.",
            ".RRRRRwRRRRRRRR.",
            "..rrrrrrrrrrrr..",
            "....tttttttt....",
            "....tntttnttb...",
            "....ttttttttb...",
            "....ttnnnnttb...",
            "....ttttttbbb...",
            "...tbt....tbt...",
        ],
        0,
        2,
    )


def wisp():  # A floating flame with two eyes and a curling tail.
    return ascii_art(
        [
            "......C.....",
            ".....CC.....",
            "....CwC..C..",
            "...CwwCCCC..",
            "..CwwwwwwCC.",
            ".CwwwwwwwwC.",
            ".CwnwwwnwwC.",
            ".CwnwwwnwwC.",
            ".CwwwwwwwwC.",
            "..CwwwwwwC..",
            "...CCwwCC...",
            "....CCwC....",
            ".....CC.....",
            "......C.....",
        ],
        2,
        1,
    )


SPRITES = {
    "golem": golem,
    "sporecap": sporecap,
    "wisp": wisp,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, draw in SPRITES.items():
        render(draw()).save(os.path.join(OUT, name + ".png"))


if __name__ == "__main__":
    main()
