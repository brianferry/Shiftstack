# Credits

Every third-party file in this project is CC0 1.0 (public domain), except the
font, which is under the SIL Open Font License. CC0 doesn't require credit, but
it's given here anyway. Each pack's own license file is kept
next to its files under `assets/`.

Game code, tile symbols, the battle strip's scenery and all names are original
to this project.

## Engine and tools

| What | Author | Source | License |
|---|---|---|---|
| Godot Engine 4.7 | Godot contributors | https://godotengine.org | MIT |
| GUT 9.7.1 (test framework, `addons/gut/`) | Butch Wesley and contributors | https://github.com/bitwes/Gut | MIT (`addons/gut/LICENSE.md`) |

## Sprites: original

Made for this game. License: CC0 1.0. See
`assets/sprites/original/License.txt`.

| File | Used for |
|---|---|
| `web_icon_144.png`, `web_icon_180.png`, `web_icon_512.png` | The web app's icons, drawn by `tools/build_icons.py` |
| `clay/blocks.png` | The board's tiles and garbage slabs, in clay (and the class select's tile key). Rendered in Blender from the sibling `Games/texture-work` folder (`clay_blocks.blend`, `scripts/render_blocks.py --install`; license copy in `clay/`) |
| `clay/cast/*.png` | The five heroes and 28 foes in clay, posed, facing each way. Loosely inspired by the sprites they replaced (Tiny Dungeon by Kenney, CC0). Modelled and rendered in Blender (`clay_cast.blend`, `scripts/render_cast.py`, `install_game_art.py`) |
| `clay/areas/*.png` | The eight areas' skies, hills and ground, in clay (`clay_areas.blend`, `scripts/render_areas.py`) |
| `clay/board.png`, `desk.png` | The tray and frame the tiles sit in, and the table behind everything (`clay_board.blend`, `scripts/render_board.py`) |
| `clay/balls.png` | What cleared tiles are rolled into (`scripts/render_balls.py`) |
| `clay/board_lit.png` | The board being played: its frame in yellow clay (`scripts/render_board.py`) |
| `clay/ui/*.png` | The interface: plaques, cards, buttons, bars, pips, the cursor's ring and the title (`scripts/render_ui.py`, `render_title.py`; the title's letters are cut from Fredoka) |
| `clay/icons/*.png` | The skill and buff icons (`scripts/render_icons.py`) |

## Sound effects

**Interface Sounds by Kenney.** Source: https://kenney.nl/assets/interface-sounds
(OpenGameArt mirror: https://opengameart.org/content/interface-sounds).
License: CC0 1.0. See `assets/audio/sfx/kenney_interface_sounds/License.txt`.

| File | Used for |
|---|---|
| `click_002.ogg` | Swap |
| `glass_002.ogg` | Tiles clear |
| `glass_004.ogg` | Frost spell lands |
| `confirmation_002.ogg` | Heal lands |
| `maximize_006.ogg` | Heavy hit countered |
| `error_008.ogg` | Garbage incoming, invalid rebind |
| `tick_002.ogg` | Menu move |
| `select_002.ogg` | Menu select |
| `back_001.ogg` | Menu back |

**RPG Audio by Kenney.** Source: https://kenney.nl/assets/rpg-audio
(OpenGameArt mirror: https://opengameart.org/content/50-rpg-sound-effects).
License: CC0 1.0. See `assets/audio/sfx/kenney_rpg_audio/License.txt`.

| File | Original name | Used for |
|---|---|---|
| `knife_slice.ogg` | knifeSlice.ogg | Sword strike lands |
| `chop.ogg` | chop.ogg | Thorn spell lands |
| `handle_coins.ogg` | handleCoins.ogg | EXP lands |
| `metal_pot_1.ogg` | metalPot1.ogg | Hero hurt; BREAK (pitched down) |
| `drop_leather.ogg` | dropLeather.ogg | Garbage lands |

## Music

**Music Jingles by Kenney.** Source: https://kenney.nl/assets/music-jingles
(OpenGameArt mirror: https://opengameart.org/content/85-short-music-jingles).
License: CC0 1.0. See `assets/audio/music/kenney_music_jingles/License.txt`.

| File | Original track | Used for |
|---|---|---|
| `jingle_8bit_11.ogg` | 8-bit set, no. 11 | Stage start |
| `jingle_8bit_00.ogg` | 8-bit set, no. 00 | Stage clear |
| `jingle_8bit_13.ogg` | 8-bit set, no. 13 | Stage failed |
| `jingle_8bit_05.ogg` | 8-bit set, no. 05 | Level up |
| `jingle_8bit_03.ogg` | 8-bit set, no. 03 | Enemy defeated |

**5 Action Chiptunes (Retro Game Music Pack) by Juhani Junkala (SubspaceAudio).**
Source: https://opengameart.org/content/5-chiptunes-action. License: CC0 1.0.
See `assets/audio/music/juhani_junkala/License.txt` (the pack's INFO.txt).
Converted from WAV to Ogg Vorbis, then re-encoded to mono 32 kHz (quality 1) to keep the web download small.

| File | Original track | Used for |
|---|---|---|
| `title.ogg` | Title Screen | Menu |
| `level_1.ogg` | Level 1 | Meadow and Sunken Vault |
| `level_2.ogg` | Level 2 | Caverns |
| `level_3.ogg` | Level 3 | Ember Peak |
| `ending.ogg` | Ending | Victory |

## Font

**Fredoka** by the Fredoka Project Authors. Source:
https://github.com/google/fonts/tree/main/ofl/fredoka. License: SIL Open Font
License 1.1, see `assets/fonts/OFL.txt`.

| File | Used as |
|---|---|
| `assets/fonts/Fredoka.ttf` | Every word in the game, through `fredoka.tres` (weight 600) |
