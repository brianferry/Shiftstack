# Credits

Every third-party file in this project is CC0 1.0 (public domain). Credit isn't
required, but it's given here anyway. Each pack's own license file is kept
next to its files under `assets/`.

Game code, tile symbols, the battle strip's scenery and all names are original
to this project.

## Engine and tools

| What | Author | Source | License |
|---|---|---|---|
| Godot Engine 4.7 | Godot contributors | https://godotengine.org | MIT |
| GUT 9.7.1 (test framework, `addons/gut/`) | Butch Wesley and contributors | https://github.com/bitwes/Gut | MIT (`addons/gut/LICENSE.md`) |

## Sprites: Tiny Dungeon by Kenney

Source: https://kenney.nl/assets/tiny-dungeon (downloaded from the
OpenGameArt mirror, https://opengameart.org/content/tiny-dungeon).
License: CC0 1.0. See `assets/sprites/kenney_tiny_dungeon/License.txt`.

| File | Original tile | Used as |
|---|---|---|
| `hero_knight.png` | tile_0097 | The hero |
| `sword.png` | tile_0104 | The hero's sword |
| `slime.png` | tile_0108 | Slime; tinted as Dual's Frost Slime |
| `bat.png` | tile_0120 | Bat; tinted as the Cinder Bat and Dual's Ice Bat |
| `cyclops.png` | tile_0109 | Cyclops |
| `boss_demon.png` | tile_0110 | Meadow boss, Bramble Fiend; also the Ember Imp |
| `boss_ghost.png` | tile_0121 | Caverns boss, Hollow Wraith; tinted as Dual's final boss, Rift Sovereign |
| `boss_mage.png` | tile_0111 | Ember Peak's boss, Ember Warlock (Normal's final boss); tinted blue as Dual's Tempest Sage |
| `rat.png` | tile_0123 | Rat; tinted as Dual's Shade Rat |
| `spider.png` | tile_0122 | Spider; tinted as Dual's Thorn Spider |
| `armadillo.png` | tile_0124 | Stonehide |
| `mimic.png` | tile_0092 | Mimic; tinted gold as the Vault Mimic King, violet as Dual's Rift Mimic |
| `fire_mage.png` | tile_0084 | Fire Mage (tinted); tinted blue as the Mage class |
| `healer.png` | tile_0099 | The Healer class |
| `rogue.png` | tile_0112 | The Rogue class |
| `dagger.png` | tile_0103 | The Rogue's dagger; also the Haste icon |

Skill tree icons, in `skills/`:

| File | Original tile | Skill |
|---|---|---|
| `rage.png` | tile_0107 | Rage (Knight) |
| `cleave.png` | tile_0118 | Cleave (Knight) |
| `fortify.png` | tile_0102 | Fortify (Knight) |
| `tower.png` | tile_0106 | Tower (Knight) |
| `chill.png` | tile_0130 | Chill (Mage) |
| `shatter.png` | tile_0128 | Shatter (Mage) |
| `echo.png` | tile_0129 | Echo (Mage) |
| `overload.png` | tile_0131 | Overload (Mage) |
| `zeal.png` | tile_0113 | Zeal (Healer) |
| `volley.png` | tile_0117 | Volley (Healer) |
| `overflow.png` | tile_0101 | Overflow (Healer) |
| `reflect.png` | tile_0115 | Reflect (Healer) |
| `haste.png` | tile_0103 | Haste (Rogue) |
| `ambush.png` | tile_0105 | Ambush (Rogue) |
| `toxin.png` | tile_0114 | Toxin (Rogue) |
| `rupture.png` | tile_0126 | Rupture (Rogue) |
| `bulwark.png` | tile_0074 | Bulwark (Mecha) |
| `reactor.png` | tile_0056 | Reactor (Mecha) |
| `lock_on.png` | tile_0060 | Lock-on (Mecha) |
| `barrage.png` | tile_0062 | Barrage (Mecha) |
| `taunt.png` | tile_0066 | Taunt (Knight, Dual) |
| `frostbind.png` | tile_0116 | Frostbind (Mage, Dual) |
| `renew.png` | tile_0127 | Renew (Healer, Dual) |

## Sprites: original

Made for this game, in Tiny Dungeon's palette. License: CC0 1.0. See
`assets/sprites/original/License.txt`.

| File | Used for |
|---|---|
| `mecha.png` | The Mecha class |
| `web_icon_144.png`, `web_icon_180.png`, `web_icon_512.png` | The web app's icons, drawn by `tools/build_icons.py` |
| `skills/intervene.png`, `shield_wall.png`, `stalwart.png`, `triage.png`, `inspire.png`, `sanctuary.png`, `glacier.png`, `ignite.png`, `meteor.png`, `vanish.png`, `backstab.png`, `expose.png`, `cripple.png`, and the third tier's `bastion.png`, `breakwater.png`, `lifeline.png`, `benediction.png`, `deep_freeze.png`, `cataclysm.png`, `assassinate.png`, `contagion.png`, and the Mecha's `shell_shock.png`, `bombard.png`, `payload.png`, `relay.png`, `sync_fire.png`, `overdrive.png` | The Dual skills' icons, drawn by `tools/build_skill_icons.py` (license copy in `skills/`) |
| `foes/golem.png`, `sporecap.png`, `wisp.png` | Dual Mode's Rime and Iron Golems, Frost Colossus (the mid-boss), Sporecap, Rotcap Elder, Storm and Void Wisps, drawn by `tools/build_foe_sprites.py` (license copy in `foes/`) |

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

## Interface art

**UI Pack 2.0 by Kenney.** Source: https://kenney.nl/assets/ui-pack (downloaded
from the OpenGameArt mirror, https://opengameart.org/content/ui-pack).
License: CC0 1.0. See `assets/ui/kenney_ui_pack/License.txt`. Tinted in
`ui/theme.tres` (built by `tools/build_theme.gd`).

| File | Original file | Used as |
|---|---|---|
| `grey_button_rectangle_depth_flat.png` | PNG/Grey/Default/button_rectangle_depth_flat.png | Buttons (tinted dark) |
| `grey_button_rectangle_flat.png` | PNG/Grey/Default/button_rectangle_flat.png | Pressed buttons, side-panel cards, banner (tinted) |
| `yellow_button_rectangle_depth_flat.png` | PNG/Yellow/Default/button_rectangle_depth_flat.png | Selected menu item |
| `yellow_button_rectangle_flat.png` | PNG/Yellow/Default/button_rectangle_flat.png | Selected menu item, pressed |
| `grey_button_round_depth_flat.png` | PNG/Grey/Default/button_round_depth_flat.png | On-screen touch buttons |
| `grey_button_round_flat.png` | PNG/Grey/Default/button_round_flat.png | On-screen touch buttons, pressed |
