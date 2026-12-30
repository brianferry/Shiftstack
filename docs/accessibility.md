# Accessibility

This file checks Shiftstack against the **Game Accessibility Guidelines,
basic tier** (https://gameaccessibilityguidelines.com/basic/), plus the WCAG
criteria for contrast and flashing. Items marked *(tested)* have automated
checks in `tests/accessibility/test_a11y.gd` or the unit, integration and e2e
suites.

## Status

| Guideline | Status | How |
|---|---|---|
| Allow controls to be remapped | Done *(tested)* | Options → each gameplay action, including Retry and Switch board. Picking a key another action uses moves it over; if it was that action's only key, the two trade. Esc stays reserved for menus. All prompts on screen show the current keys. Remaps save to `user://settings.cfg`, and a damaged file falls back to the defaults. |
| Ensure controls are as simple as possible, or provide a simpler alternative | Done *(tested)* | Raise can be "Press to toggle" instead of hold. Everything else is single key presses. |
| Ensure all key actions can be carried out by digital controls | Done | The game is keyboard-only. |
| Include an option to adjust game speed / difficulty | Done *(tested)* | Easy mode: the stack rises 1.5× slower and enemy hits do 60% damage. The board and battle run at 125% (`Campaign.GAME_SPEED`), never the cursor, menus, text or skill timers: a "5 s" buff lasts 5 real seconds. |
| Ensure no essential information is conveyed by colour alone | Done *(tested)* | Every tile kind has its own symbol, and each class's five differ by shape (the Knight's sword, heart, shield, diamond and star; the other classes swap in their own weapon and guard, tested in `test_a11y`). The new yellow tile's glyph keeps the 3:1 symbol contrast every tile is tested for. The heavy-attack bar is red and also shows "!". The weakness is a symbol, not a color. Each skill's state is spelled out ("Learned", "Available", "Needs a skill point", "Locked: Learn X first"), and the selected skill is marked "»". The threat line names its states in words ("! HEAVY", "COUNTER", "BREAK"), and the Break gauge is a row of ticks you can count. With two boards (every run since D-026), the board you control is framed and named in the party panel ("ACTIVE"; the other hero's block says how to switch), the threat line over the board about to be hit says "NEXT", the foe's line in the panel names its target ("HEAVY in 1.8 s · on MAGE") as does the foe's card in the strip ("next: KNIGHT"), each hero has its class name over its HP bar, and each line of the clears feed is tagged "L" or "R" for its board. In pair select a picked card says "PICKED: left board", with a line below that says why it can't be picked again. Skill buffs are words with a count ("RENEW ×3", "SHIELD 12", "EVADE 30%") above a timer bar, and the foe's stacks are written on its card ("poison ×3  chill ×2"). The party panel between the boards repeats all of this in words: each buff with what it does now and its seconds left, the foe's next attack ("Attack in 1.8 s", "HEAVY in 1.8 s · sends garbage", "COUNTER NOW", "STAGGERED", "FROZEN"), the Break gauge as a count and countable ticks, and a feed of what each clear did, with tile icons that carry their symbols. Nothing in it pulses. The Mecha's Charge is a ring in the strip and a row in words in the panel ("CHARGE 120 / 378 · chain to fire"). Locked classes are black silhouettes, but their card also says "LOCKED" and the line below spells out how to unlock them ("Beat the mid-boss (stage 6)."), and the banner of the clear that opens one says "Unlocked: Rogue!". Pair select keys the focused class's five tiles, each glyph beside its words ("Potion: stalls foe"), and the menu hint names tiles by shape as well as color. |
| Use an easily readable default font size | Done *(tested)* | All labels and drawn text are at least 14 px at 960×720. |
| Provide high contrast between text and background | Done *(tested)* | Text is at least 4.5:1 (WCAG 1.4.3). Battle text has a black outline. Tile symbols are at least 3:1 against their tile (WCAG 1.4.11). |
| Avoid flickering images and repetitive patterns | Done *(tested)* | Match and garbage flashes pulse at 2.5 Hz and the danger border at 1.75 Hz. Enemy hit flashes are spaced at least 0.34 s apart (under 3 per second). The threat line's counter outline pulses at 2 Hz. All stay under the 3 Hz limit (WCAG 2.3.1). "Reduce flashing" turns the board pulses steady and switches hit flashes off; damage numbers still show each hit. |
| Avoid (or provide an option to disable) VR simulation sickness triggers / motion | Done *(tested)* | "Reduce motion" stops the enemy wind-up shake, the hero bob, enemy hovering, the battle strip's shake on big hits and enemy knockback. The board itself never shakes. Hit-stop holds the battle strip still (not moving) for at most 0.12 s. |
| Provide separate volume controls or mutes | Done *(tested)* | Music and Effects volumes, each with its own audio bus. 0% mutes. |
| Ensure sound / music choices are distinct | Partly | Each orb kind has its own landing sound. Audio is never the only cue. |
| Save settings | Done *(tested)* | Every change saves immediately. |
| Make interactive elements large enough / well spaced | Done *(tested)* | Menu buttons are 48 px tall. Class cards are 172×352 px, and class select has a 140×54 px Back button for touch. Touch Raise and Menu buttons are 80 px, skill cells at least 44 px, and option rows 46 px on touch. Dragging a tile works by direction, so small tiles on a phone still swap; a tap on a tile, then on the one beside it, swaps too. A drag swaps only once the finger is 30% of a cell past the column, so a shaky tap never swaps. On a portrait phone the tiles are 68 px (52 px in Dual), menu rows 64 px and the Menu and Raise buttons 96 px. |
| Provide subtitles for all important speech | Not applicable | The game has no speech. |
| Ensure that all settings are saved / remembered | Done *(tested)* | See "Save settings". |
| Allow interfaces to be navigated without a mouse | Done *(tested)* | Every menu row, every class card and every skill in the skill tree is reachable with the cursor keys (or the D-pad). Each menu row's tip shows on keyboard focus as well as on hover or tap. Swap (Space) selects, learns, or (on the skill tree's Continue row) starts the next stage. Esc goes back; in a stage it opens the pause menu (Resume, Retry stage, Quit to menu), and Retry and Quit each ask again before acting, so no single press drops a stage. |
| Support more than one input device | Done *(tested)* | Keyboard, controller and touch each work alone, on every screen. Switch board is Tab, LB, or a tap on the other board. Controller buttons can be rebound in Options, like keys. Prompts name the device last used: "Space", "A" or "Tap". |
| Give a clear indication of interactive elements | Done | The selected menu row shows "»" and turns yellow. The board cursor is a white frame. |
| Document accessibility features | Done | This file, plus the Options screen. |

## Color-blind check

`test_report_colors_that_converge_under_color_blindness` simulates
protanopia, deuteranopia and tritanopia (Machado et al. 2009) on the tile
palette. It reports any two kinds that look alike without their symbols. With
the current palette, no pair converges. The test also fails if two kinds ever
become indistinguishable.

## Not covered yet, worth considering

- UI scale option. Godot's `content_scale_factor` could drive it.
- Controller support and remapping.
- A screen-reader or text-to-speech path for menus.
- Hold-to-repeat cursor timing options.

## Checking

```
tools/test.sh res://tests/accessibility
```
