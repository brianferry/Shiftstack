# Shiftstack

A small Godot 4.7 puzzle adventure. Two panel-swap boards (match 3+,
chains, rising stacks, garbage) each feed a hero; the pair fights through a
campaign in a battle strip at the bottom: 12 stages over eight areas, about
8 to 9 minutes for the bot (a person takes about twice as long). The player
plays one board at a time; a partner AI plays the other. Each cleared tile
flies to its board's hero as an orb:

| Tile | Effect |
|---|---|
| Attack (red) | Strike (the Mage's is a MAG bolt) |
| Heart (pink) | Heal |
| Defense (blue) | The class's guard: Knight Shield and Healer Bubble soak HP, Rogue Evade (dodge chance), Mage Potion (stalls the foe), Mecha Plating (cuts hits) |
| Special (yellow) | The class's signature: Knight Bash (hits, stuns, fills Break), Healer Smite, Rogue Poison, Mage Freeze (hits and stalls), Mecha Charge |
| Star (purple) | EXP |

Each class draws the five in its own symbols and words (`Classes.glyphs`,
`Classes.tile_word`; `TileArt.draw_glyph`), pushed down to its board by game.
The rules are `Kit.on_orb` (`battle/kit.gd`); chance (crits, dodges, procs)
rolls on Battle's seeded `Dice` (`battle/dice.gd`).

There is one mode (D-026: the one-hero Normal Mode is gone; the code and
some names still say "Dual", e.g. `Campaign.DUAL`, `DualKit`). The main
menu is Continue (with a saved run), New Run and Options; focus, hover or a
tap shows each row's tip in a bar at the bottom. New Run opens pair select
(`ClassSelect.open(profile, 2)`): the left board's class, then a different
one for the right. Each card names the class's party role and trees, and
the second pick names the pair's combo.

Enemy heavy attacks hit harder and drop garbage on the board of the hero
they hit. Chains and 4+ combos (plain 3-matches only through the Knight's
Bash) fill the foe's Break gauge. A full gauge staggers the foe: no attacks
and ×1.5 damage for 3 s. The same clears during a heavy attack's wind-up
counter it, if that hit is aimed at this board's hero. A threat line over
each well shows the next hit, so the player can keep their eyes on the
board. If either stack tops out or either hero falls, the stage fails, and
R retries it. Back (Esc, pad B or Start, the touch Menu button) never leaves
a stage at once: it opens the pause menu (`ui/pause_menu.gd`: Resume, Retry
stage, Quit to menu); Retry and Quit ask again, then put the heroes and
score back to the stage's start.

The classes (`battle/classes.gd`): Knight (physical), Mage (magic bolt
swing), Healer (stronger heals; a heart at full HP smites), Rogue (fast
swing) and Mecha (charge cannon). Each has its own stats from the Knight's
table. The Mecha makes no swings of its own: its attack orbs strike and
also store Charge (`PartyMember.charge`, capped), which builds slowly by
itself too. A chain fires it as a cannon shot once the chain's orbs land,
×2.5 to ×4 by chain step (`Classes.CANNON_MULT`, `Kit.cannon`), but only with
at least half a full Charge (`Classes.CANNON_MIN_SHARE`,
`PartyMember.charge_to_fire`; below it the Charge keeps building); a full
Charge fires by itself at ×1.5. The party panel shows its Charge as a bar and
in a word ("Charge READY" once a chain can fire it, "Charge FULL").

Unlocks (`game/profile.gd`, `Profile`, saved apart from the run; D-026) go
by the furthest stage cleared (`Profile.best_stage`, `UNLOCK_STAGE`): the
Knight and the Healer from the start, the Mage by beating Ember Peak's boss
(stage 4), the Rogue by beating the mid-boss (stage 6), the Mecha by winning
a run (stage 12). The clear that opens a class says "Unlocked: X!" on its
banner. An old profile (Normal and Dual wins, the mid-boss) keeps every
class it had open (`Profile._old_best_stage`). Class select shows locked
classes as black silhouettes with their unlock rule in text.

The road (`Campaign.STAGES`, D-024): Meadow, Caverns, Haunted Crypt and
Ember Peak (whose boss is a plain one), then Frostfell, Gloomwood, Storm
Spire and Starfall Rift, each a stage ending in an elite and one ending in
its boss, 12 stages in all. Halfway, Frostfell's boss, the Frost Colossus,
is the mid-boss (`"midboss"`, `Campaign.midboss_stage`). Foes keep scaling
by stage number.

Everything but the menus, text and numbers is clay, modelled in Blender in
the sibling `Games/texture-work` and copied in by its
`scripts/install_game_art.py` (D-027, D-028). Each character has one sheet of
poses, facing right and left under the same light; a foe faces the hero it is
after. Its name is the `sprite` in `Campaign`, `Classes` or a stage's
`boss_sprite`. How the board's clay gives (landings, swaps, tiles rolled into
balls) is drawing only: no rule reads `Tile.look`, `squash` or `press`.

The boards sit either side of a shared party panel (`ui/party_panel.gd`),
the heroes at either end of the strip with the foe between them. The foe
hits whoever has the most aggro (`battle/aggro.gd`: damage dealt, half of
healing, a Tank's at double and also from each Shield orb; it starts over
with each foe, and taking the foe needs over 10% more than its target,
`Aggro.STEAL_MARGIN`), and its heavy hits drop garbage on that hero's
board. A plain hit's aim locks once it winds up, a heavy hit's when the hit
before it lands, so the threat line stays true (`battle/foe_aim.gd`).
Switch board is Tab, LB or a tap on the other board; the focused board is
framed and its cursor is the bright one.
A partner AI (`board/partner_ai.gd`, seeded by the stage) plays the board
the player isn't on, and takes over whichever one the player leaves. Foes
and rising are scaled by `Campaign.DUAL` (foe HP ×2.6, damage ×1.7), tuned
by `tests/slow/test_dual_slow.gd`: a median run of about 8 min for the bot,
and in Knight pairs the foe on the Knight most of the fight. A win counts in
`Profile.wins`.

Each class has two party trees (`Skills.TREES`, branches 0 and 1, named by
`Classes.info(role)["dual_trees"]`; D-015), built on its party role
(`Classes.DUAL_ROLE`), each three deep (`Skills.TIERS`). Their rules are in
`battle/dual_kit.gd`
(DualKit) and, for the Mecha's cannon, `battle/cannon.gd` (Cannon); both are
no-ops beyond Kit for a party of one:
- Knight, Tank: Bulwark (Taunt: a shield match leaps 20% past the
  partner's aggro and draws the next hit and its garbage → Intervene: the
  Shield soaks the partner's hits too), Vanguard (Shield Wall: a bash match
  makes the foe's hits on both 30% weaker for 5 s → Stalwart: heavy hits on
  the Knight drop half their garbage).
  Third tiers (D-025): Bastion (Shield orbs +50% while the foe is after the
  Knight), Breakwater (a heavy hit under Shield Wall adds 3 Break).
- Healer: Mending (Renew: heart matches heal both over time → Triage:
  hearts heal the lower hero, ×1.5 when low), Blessing (Inspire: smite
  matches add partner damage → Sanctuary: Bubbles cover the partner).
  Third tiers: Lifeline (once a stage, a fall is held at 1 HP, then 30%
  healed), Benediction (Inspire to 5 stacks, 10 s).
- Mage, DPS control: Ice (Frostbind: freeze matches slow the foe's attack
  clock 15% a stack, `DualKit.clock_rate`, which the countdowns divide by →
  Glacier: a freeze chain cancels a heavy hit in its last 2.4 s), Arcane
  (Ignite: spells ×1.5 on a stalled or staggered foe → Meteor: a ×3 chain
  with bolts, 5× MAG). Third tiers: Deep Freeze (a freeze chain that
  brings Frostbind to 3 stacks freezes the foe 2 s, spending them), Cataclysm (Meteor
  at a ×2 chain).
- Rogue, DPS debuffs: Stealth (Vanish: an evade match halves aggro →
  Backstab: 50% crits while the partner is next), Affliction (Expose: a
  poisoned foe takes 20% more from both → Cripple: its hits 25% weaker).
  Third tiers: Assassinate (double on a foe under 25% HP), Contagion (a
  foe that falls poisoned passes it on).
- Mecha, DPS break (D-026): Siege (Shell Shock: each cannon shot adds Break
  equal to its chain step → Bombard: shots ×1.5 on a staggered foe →
  Payload: the full-Charge shot also stalls the foe 1.5 s), Uplink (Relay:
  each shot gives the partner a swing at once → Sync Fire: the partner's ×3
  chain fires the cannon too, `Cannon.gun` → Overdrive: charge matches
  speed the partner's swings 15% a stack, up to 3).

The audit in D-023 keeps each skill to one job: one aggro skill (Taunt), and
only the Rogue rewards not being the foe's target.

A save's skills from the old Normal trees, or removed ones, give their
point back (`Hero.from_dict`).

Synergies need no points (`battle/synergy.gd`, D-017, D-021): when both
heroes match the same kind within 5 s (wall time), it resonates for both:
Attack SURGE (+25% damage, 5 s), Heart MEND (5% of max HP), Defense GUARD
(a small ward), Special BREAKER (2 Break points), Star INSIGHT (+50% star
EXP, 5 s); that pair of clears is used up. Each class pair's combo fires on
top (`Synergy.COMBOS`, ten pairs): Knight + Healer Holy Bulwark, Knight +
Mage Iron Frost, Knight + Rogue Opening, Healer + Mage Clarity, Healer +
Rogue Second Wind, Mage + Rogue Crossfire, and the Mecha's (D-026): Knight
Iron Wall, Healer Repair Cycle, Mage Arc Charge, Rogue Shrapnel. The class
select names a pair's combo, and a shout along the strip's ground names it as
it fires, once a clear. A ward on a class without one reads WARD. After a stage
each hero with a point gets their tree in turn, left board first.

The board and battle run at `Campaign.GAME_SPEED` (125%), but not the
cursor, menus, text, buff timers or the hero's own swing.

Every 5 hero levels gives a skill point (once every skill is learned, spare
points wait and the tree no longer opens: `Skills.has_choice`), spent after
the stage. The skills are combo-driven: any match of a skill's tile
(`Skills.BIG_CLEAR`, 3), or a chain, adds timed stacks (`battle/buffs.gd`,
5 s, up to 3 unless the skill says otherwise). Break and Counter still need
a chain or a 4+ clear. The tiles' rules are pure, in `battle/kit.gd`;
`battle/member.gd` holds a party member's buffs, and `battle/battle_view.gd`
draws the strip.

The party panel (`ui/party_panel.gd`, between the boards) has a clay plaque
per hero (HP, the Mecha's Charge, and up to four buffs as icons with their
stacks and time left, the soonest to run out first, a ward always among
them, and "+n" for the rest) and one for the foe (HP
and the Break gauge). The foe's next hit is on the board it is aimed at, in
words (`board/threat_line.gd`). The clears feed, combo name, skill reminders,
score, aggro numbers, weaknesses and key hints are not shown in play, by the
user's wish (D-029, D-030). `battle/combat_feed.gd` still records what each
clear did, for the tests.

The interface is clay too (D-030): plaques and buttons are `ClayBox`
styleboxes (`ui/clay_box.gd`), and `ClayUi` (`ui/clay_ui.gd`) draws the bars,
pips, ring and icons and holds the colors words are written in. The pictures
are rendered in the sibling `Games/texture-work` folder. Words are set in
Fredoka, flat and solid, never modelled in clay (except the title).

The run save (`game/saves.gd`, v3: mode, stage, score and the two heroes;
`user://run_dual.save`, Dual's old file, so a waiting Dual run continues; a
one-hero save is not read) is written at each stage start, at each stage
clear and whenever a skill is learned, so the menu can offer Continue. A
save at a stage clear (or in the skill tree after it) offers the tree first
on Continue; a save at a stage's start goes straight in, so a point left
unspent there waits for the next stage clear. Best progress (`quest.save`)
records every run.

It plays with a keyboard, a controller (D-pad or left stick, A swap, X or RB
raise, LB switch board, B or Start back, Y retry) or touch (tap to aim, drag
a tile sideways to swap, tap the other board to play it, on-screen Raise and
Menu buttons). Prompts name the device last used.

On a window taller than wide (a phone held upright) the game lays itself out
in portrait, 720×1280 (`game/layout.gd`: every position and scale for both
shapes; `game.force_portrait` forces it in tests). Each menu's
`set_portrait` moves its own nodes (`ui/portrait_rects.gd`). On touch a tile
can be dragged, or tapped and then the tile beside it tapped
(`StackBoard.tap`). The web build blocks browser gestures, goes fullscreen
on a phone's first tap, asks before the page is left mid-stage and installs
as a web app.

It exports to the web for embedding in an iframe (`docs/web.md`), and
`main` deploys to https://brianferry.github.io/Shiftstack/ on every push.

Hands-on project: Claude writes and edits the code. Use the `godot` skill for
engine knowledge and its `gd` tool for checks.

## Layout

```
game/        main.tscn, game.gd (screens, wiring), scoring.gd (pure),
             layout.gd (Layout: landscape and portrait positions; data),
             desk.gd (Desk: the clay table behind everything),
             hud_view.gd (HudView: the HUD text drawn around the board,
             and the prompt texts for the device in use),
             profile.gd (Profile: unlocks by the stage cleared; pure, saved
             to profile.save),
             saves.gd (Saves: best progress and the run save; pure)
board/       board.gd: StackBoard, every puzzle rule
             board_view.gd (BoardView: draws the board; reads only)
             threat_line.gd (ThreatLine: the next hit over the well)
             tile_art.gd (TileArt: clay tiles and garbage slabs, drawn from
             a sheet rendered in Blender, D-027; the tray, balls and flat
             glyphs)
             partner_ai.gd (PartnerAI: plays the board the player isn't on)
battle/      battle.gd (Battle: enemies, orbs, skill effects, drawing; a
             party of two heroes by slot, or one, as the menu's backdrop
             and in tests)
             hero.gd (Hero: class, stats, skill points, save data; pure)
             enemy.gd (Enemy: a foe's state, made from Campaign data)
             classes.gd (Classes: the roster's data, glyphs, tile words),
             dice.gd (Dice: seeded chance, faked in tests), member.gd
             (PartyMember), buffs.gd (Buffs: timed stacks; pure)
             kit.gd (Kit: what each class's tiles do; pure)
             battle_view.gd (BattleView: draws the strip)
             clay_cast.gd (ClayCast: which pose a hero or foe strikes)
             clay_scene.gd (ClayScene: one stage's clay pictures, scrolled)
             floats.gd (Floats: the strip's floating numbers and words)
             aggro.gd (Aggro: who the foe wants to hit in Dual; pure)
             dual_kit.gd (DualKit: the party trees' rules; pure)
             cannon.gd (Cannon: the Mecha's cannon in a party; pure)
             synergy.gd (Synergy: Dual's resonances and pair combos; pure)
             foe_aim.gd (FoeAim: whom the next hits go to; the threat line)
             combat_feed.gd (CombatFeed: the last events; pure)
             campaign.gd (Campaign: enemies, areas, stages, scaling; data)
             skills.gd (Skills: the skill trees' rules; pure)
ui/          options_menu.tscn/.gd, skill_tree.tscn/.gd, class_select.tscn/.gd,
             clay_box.gd (ClayBox: a clay plaque or button as a StyleBox),
             clay_ui.gd (ClayUi: clay bars, pips, ring, icons, text colors),
             party_panel.gd (PartyPanel: the live fight between the boards),
             main_menu.gd (MainMenu: the menu rows, their texts and tips),
             pause_menu.gd (PauseMenu: Resume, Retry, Quit to menu),
             portrait_rects.gd (PortraitRects: a menu's portrait rects),
             touch_button.gd (TouchButton: the on-screen Raise and Menu),
             pad_repeat.gd (stick and
             held-direction repeat), theme.tres (project theme; built by
             tools/build_theme.gd)
autoload/    settings.gd (Settings), sound.gd (Sound)
assets/      CC0 sprites and audio, and the font (OFL), each with its license
addons/gut/  GUT 9.7.1 (vendored; don't edit)
tests/       unit/ integration/ accessibility/ e2e/ slow/ drive/ helpers/
             golden/ (the state-hash trace tools/golden.sh compares)
tools/       test.sh, drive.sh, export_web.sh, serve_web.py, embed_test.html,
             quality.sh and quality/ (the quality report and its ratchet),
             golden.sh (the behavior oracle for refactors),
             build_icons.py (the web app icons), build_theme.gd, install_godot.sh, import_check.sh and smoke.sh (CI)
docs/        best-practices.md, accessibility.md, workcycle.md, web.md, ci.md,
             decisions.md (the decision log: what was decided, when, why)
export_presets.cfg  the Web preset (no threads; tests, GUT, tools, docs excluded)
.claude/     agents/: game-reviewer, quality-auditor, perf-auditor,
             refactor-reviewer; skills/: cycle, quality
.github/     workflows/ci.yml: lint, tests and web build on every push; main
             deploys to GitHub Pages (docs/ci.md)
```

## Commands

| Command | What it runs |
|---|---|
| `tools/test.sh` | unit, integration, accessibility and e2e (about 10 s) |
| `tools/test.sh --fast` | unit and accessibility (what the pre-commit hook runs) |
| `tools/test.sh --slow` | balance sim: the duo bot plays the whole road as four pairs, the Mecha's included (10 seeds each, with the share of the fight the foe spends on the Knight), and the partner AI alone; plus the frame-cost guard. Its tables print only in GUT's own log |
| `tools/test.sh --all` | everything |
| `tools/drive.sh [name]` | visual scenarios; screenshots go to `tests/drive/out/` |
| `tools/quality.sh [--bench]` | the quality report, `build/quality/report.md`: lint, complexity, Godot's analyzer, dead code, purity, duplication, sizes (about 2 min) |
| `tools/quality.sh --check` | fails if any gated count grows past `tools/quality/baseline.json` (CI); `--write-baseline` lowers it after a cleanup |
| `tools/golden.sh [ref]` | the working tree must play exactly like `ref` (default `main`): seeded sims, a state-hash trace, every drive passing and the stable drives' screenshots, both trees side by side (about 10 min) |
| `tools/export_web.sh` | web export to `build/web/`, gzip copies and a size table |
| `tools/install_godot.sh <dir>` | CI: downloads and checks Godot and the web templates |
| `tools/import_check.sh` | CI: imports a fresh checkout and fails on any import or script error |
| `tools/smoke.sh` | CI: runs the main scene headless and fails on errors, leaks or a crash |
| `python3 tools/serve_web.py` | serves the build on 127.0.0.1:8060, with `/embed_test.html` for iframe testing |
| `…GodotStable.app --headless --path . -s tools/build_theme.gd` | rebuilds `ui/theme.tres` after a theme color change |
| `~/.claude/skills/godot/scripts/gd check .` | parse and load check |
| `~/.claude/skills/godot/scripts/gd smoke .` | runs the scene headless |
| `gdlint board battle game ui autoload tests` | lint |
| `gdformat board battle game ui autoload tests` | format |
| `~/Applications/Godot/GodotStable.app --path .` | play the game |

## Conventions

These are summarized here; the full standard and its sources are in
`docs/best-practices.md`.

- **Style:** the GDScript style guide for order and naming, static typing
  everywhere, `##` doc comments, and lines of 100 characters or fewer.
- **Call down, signal up.** `game.gd` owns `Board` and `Battle` and pushes
  settings into them. Board and battle never read `Settings` or know about
  each other.
- **Autoloads:** no new ones without a truly global need.
- **Rules stay testable:** use `step(delta)` methods and pure classes, with
  no rules in `_draw()`.
- **Tests never write the player's real `user://` files.** Point
  `Settings.save_path`, `game.save_path`, `game.run_path` and
  `game.profile_path` at `user://test_*`. Set the game's paths before
  `add_child`, because `_ready` reads them.
- **Campaign length:** edit `Campaign.STAGES`. Tests check the data's shape,
  not fixed counts. Retune with `--slow`, whose targets are constants at the
  top of `tests/slow/test_dual_slow.gd`.
- **Accessibility must not regress:**
  - flashing at 3 Hz or less
  - no information by color alone
  - text at least 14 px and at least 4.5:1 contrast
  - everything remappable and keyboard-operable, and also usable with a
    controller alone and with touch alone
  - touch targets at least 44 px at the base 960×720 size
  - only characters in Fredoka (`assets/fonts/`), since the web build has no
    system fonts to fall back on

  See `docs/accessibility.md`.
- **Assets:** CC0 only, except the font (Fredoka, SIL OFL 1.1, D-030). Each
  pack's license file goes beside its files, with a `CREDITS.md` row for each
  file used. Commit only files the game uses.
- **Decisions:** record each design or process decision the user makes in
  `docs/decisions.md` (dated, with the why and what was rejected). Read it
  before reopening a settled question.
- **Originality:** genre mechanics are fine. Don't copy existing games'
  names, characters, art or music.

## Definition of done

1. `tools/test.sh` is green, plus `--slow` if balance or rules changed. CI runs
   both, the lint and the web export on every push (`docs/ci.md`).
2. `gd check`, `gd smoke` and `gdlint` are clean.
3. For visual changes, `tools/drive.sh` screenshots have been looked at.
4. `CREDITS.md` and the license files are updated for any new asset.
5. The change went through `/cycle`: adversarial review, then fixes for
   confirmed findings only. A refactor or optimization goes through
   `/quality` instead, which must also pass `tools/golden.sh`. See
   `docs/workcycle.md`.
6. The user approves any commit. Work on a branch.
