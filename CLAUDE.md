# Shiftstack

A small Godot 4.7 puzzle adventure. A panel-swap board (match 3+, chains,
rising stack, garbage) feeds a hero who fights through a short campaign in a
battle strip at the bottom: 4 stages, one per area, each ending in a boss,
about 5 minutes in all. Each cleared tile flies to the hero as an orb:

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

Enemy heavy attacks hit harder and drop garbage on the board. Chains and 4+
combos (plain 3-matches only through the Knight's Bash) fill the foe's Break
gauge. A full gauge
staggers the foe: no attacks and ×1.5 damage for 3 s. The same clears during a
heavy attack's wind-up counter it. A threat line over the well shows the next
hit, so the player can keep their eyes on the board. If the stack tops out or
the hero falls, the stage fails, and R retries it. Back (Esc, pad B or Start,
the touch Menu button) never leaves a stage at once: it opens the pause
menu (`ui/pause_menu.gd`: Resume, Retry stage, Quit to menu); Retry and Quit ask
again, then puts the heroes and score back to the stage's start.

The player picks a class first (`battle/classes.gd`): Knight (physical),
Mage (magic bolt swing), Healer (stronger heals; a heart at full HP smites),
Rogue (fast swing) or Mecha (charge cannon). Each has its own stats from the Knight's table. Only
the Knight is open at first; the others unlock through `game/profile.gd`
(`Profile`, saved apart from the run): the Mage on a Normal win, the Healer
on playing Dual or two Normal wins, the Rogue on beating Dual's mid-boss
(`Profile.dual_midboss`, D-025; an older Dual win counts too) or Normal wins
with the Knight, Mage and Healer. The Mecha unlocks with all of them and
plays Normal Mode only (`Classes.NORMAL_ONLY`): it makes no swings of its
own. Its attack orbs strike and also store Charge (`PartyMember.charge`,
capped), which builds slowly by itself too. A chain fires it as a cannon
shot once the chain's orbs land, ×2.5 to ×4 by chain step
(`Classes.CANNON_MULT`, `Kit.cannon`); a full Charge fires by itself at ×1.5. Class select (`ui/class_select.tscn`) shows
locked classes as black silhouettes with their unlock rule in text.

The main menu has **Normal Mode** and a second row shown as **? Mode
(locked)** until the first Normal win; focus, hover or a tap shows the rule
in a tip bar at the bottom. Unlocked, it is **Dual Mode**: two boards at
once, each feeding its own hero, on a longer road (`Campaign.DUAL_STAGES`,
D-024): Normal's four areas, with a plain boss at Ember Peak, then four of
its own (Frostfell, Gloomwood, Storm Spire, Starfall Rift), each a stage
ending in an elite and one ending in its boss, 12 stages in all. Halfway,
Frostfell's boss, the Frost Colossus, is the mid-boss (`"midboss"`,
`Campaign.midboss_stage`), and beating it unlocks the Rogue. Campaign's
stage functions take the mode (`Campaign.stages(dual)`, `stage_info(n,
dual)`; Battle asks for Dual's with two heroes); foes keep scaling by stage
number. The new foes reuse Tiny Dungeon sprites, tinted,
and three originals drawn by `tools/build_foe_sprites.py`. Pair select
(`ClassSelect.open(profile, 2)`) picks the left board's class, then a
different one for the right; the Mecha's card says "Normal Mode only". The
boards sit either side of a shared party panel (`ui/party_panel.gd`), the
heroes at either end of the strip with the foe between them. The foe hits
whoever has the most aggro (`battle/aggro.gd`: damage dealt, half of
healing, a Tank's at double and also from each Shield orb; it starts over
with each foe, and taking the foe needs over 10% more than its target,
`Aggro.STEAL_MARGIN`), and its heavy hits drop garbage on that hero's
board. A plain hit's aim locks once it winds up, a heavy hit's when the hit
before it lands, so the threat line stays true (`battle/foe_aim.gd`); the
party panel shows each hero's AGGRO.
Either stack topping out or either hero falling fails the stage. Switch board is
Tab, LB or a tap on the other board; the focused board is framed and named
ACTIVE in the panel. A partner AI (`board/partner_ai.gd`, seeded by the
stage) plays the board the player isn't on, and takes over whichever one
the player leaves. Foes and rising are scaled by `Campaign.DUAL` (foe HP
×2.6, damage ×1.7), tuned by `tests/slow/test_dual_slow.gd`: a median run of
about 8.4 min for the bot (a person takes about twice as long), and in Knight pairs the foe on the Knight most of the fight. A Dual win counts in `Profile.dual_wins`.

In Dual each class has two Dual trees in place of its Normal ones
(`Skills.DUAL_TREES`, branches 2 and 3, named by `Classes.info(role)
["dual_trees"]`; D-015), built on its party role (`Classes.DUAL_ROLE`).
Their rules are in `battle/dual_kit.gd` (DualKit), a no-op for a party of one:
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

The audit in D-023 keeps each skill to one job: one aggro skill (Taunt), and
only the Rogue rewards not being the foe's target.

A save's skills from the other mode's trees, or removed ones, give their
point back (`Hero.from_dict(d, dual)`).

Synergies need no points (`battle/synergy.gd`, D-017, D-021): when both
heroes match the same kind within 5 s (wall time), it resonates for both:
Attack SURGE (+25% damage, 5 s), Heart MEND (5% of max HP), Defense GUARD
(a small ward), Special BREAKER (2 Break points), Star INSIGHT (+50% star
EXP, 5 s); that pair of clears is used up. Each class pair's combo fires on
top: Knight + Healer Holy Bulwark, Knight + Mage Iron Frost, Knight + Rogue
Opening, Healer + Mage Clarity, Healer + Rogue Second Wind, Mage + Rogue
Crossfire (`Synergy.COMBOS`). Pair select names the pair's combo and each
card's Dual role and trees; the party panel names the combo over the feed
(landscape; portrait has no feed, only the shouts in the strip). A pair's
combo fires once a clear, and a ward on a class without one reads WARD.
The icons Tiny Dungeon has no tile
for are drawn by `tools/build_skill_icons.py` (`Skills.icon_path`). After a
stage each hero with a point gets their tree in turn, left board first.

The board and battle run at `Campaign.GAME_SPEED` (125%), but not the
cursor, menus, text, buff timers or the hero's own swing.

Every 5 hero levels gives a skill point (once every skill is learned, spare
points wait and the tree no longer opens: `Skills.has_choice`), spent after the stage on the
class's 2 trees × 2 tiers (`battle/skills.gd`; `Skills.TIERS`; a Dual
tree is 3 deep, `Skills.DUAL_TIERS`, so `Skills.tiers(role, dual)`). The skills
are combo-driven: any match of a skill's tile (`Skills.BIG_CLEAR`, 3), or a
chain, adds timed stacks (`battle/buffs.gd`, 5 s, up to 3 unless the skill
has a `"cap"`), as with the Knight's Rage: up to 5, each +50% to strikes and
swings and 10% faster swings. Knight: Rage, Cleave (crits) / Fortify (hits
sent back), Tower. Healer: Zeal, Volley / Overflow, Reflect. A save naming a
removed skill refunds its point (`Hero.from_dict`). Break and Counter still
need a chain or a 4+ clear. Their rules are pure, in `battle/kit.gd`;
`battle/member.gd` holds a party member's buffs, and `battle/battle_view.gd`
draws the strip.

The combat panel (`ui/combat_panel.gd`, right of the board) spells the fight
out: the hero's HP and EXP, each buff with what it does now and its timer
(or, with none up, how to set off the learned skills), the foe's HP, its next
attack in words ("HEAVY in 1.8 s", "COUNTER NOW"), the Break gauge and its
status, and a feed of the last clears with what each did
(`battle/combat_feed.gd`, filled by Battle as orbs land).

Each mode has its own run save (`game/saves.gd`, v3: mode, stage, score and
the heroes; a v2 Normal save still loads), written at each stage start, at
each stage clear and whenever a skill is learned, so the menu can offer
Continue Normal and Continue Dual side by side (`ui/main_menu.gd`).
A save at a stage clear (or in the skill tree after it) offers the tree
first on Continue; a save at a stage's start goes straight in, so a point
left unspent there waits for the next stage clear.

It plays with a keyboard, a controller (D-pad or left stick, A swap, X or RB
raise, LB switch board, B or Start back, Y retry) or touch (tap to aim, drag a tile sideways to
swap, on-screen Raise and Menu buttons). Prompts name the device last used.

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
             hud_view.gd (HudView: the HUD text drawn around the board,
             and the prompt texts for the device in use),
             profile.gd (Profile: unlocks; pure, saved to profile.save),
             saves.gd (Saves: best progress and a run save per mode; pure)
board/       board.gd: StackBoard, every puzzle rule
             board_view.gd (BoardView: draws the board; reads only)
             threat_line.gd (ThreatLine: the next hit over the well)
             tile_art.gd (TileArt: tile faces, glyphs, garbage slabs)
             partner_ai.gd (PartnerAI: plays Dual's other board)
battle/      battle.gd (Battle: enemies, orbs, skill effects, drawing; a
             party of one hero, or two in the dual mode, by slot)
             hero.gd (Hero: class, stats, skill points, save data; pure)
             enemy.gd (Enemy: a foe's state, made from Campaign data)
             classes.gd (Classes: the roster's data, glyphs, tile words),
             dice.gd (Dice: seeded chance, faked in tests), member.gd
             (PartyMember), buffs.gd (Buffs: timed stacks; pure)
             kit.gd (Kit: what each skill does on a clear; pure)
             battle_view.gd (BattleView: draws the strip)
             floats.gd (Floats: the strip's floating numbers and words)
             aggro.gd (Aggro: who the foe wants to hit in Dual; pure)
             dual_kit.gd (DualKit: the Dual trees' rules; pure)
             synergy.gd (Synergy: Dual's resonances and pair combos; pure)
             foe_aim.gd (FoeAim: whom the next hits go to; the threat line)
             combat_feed.gd (CombatFeed: the last events; pure)
             campaign.gd (Campaign: enemies, areas, stages, scaling; data)
             skills.gd (Skills: the skill trees' rules; pure)
ui/          options_menu.tscn/.gd, skill_tree.tscn/.gd, class_select.tscn/.gd,
             combat_panel.gd (CombatPanel: the live fight beside the board),
             party_panel.gd (PartyPanel: the same for Dual's two heroes),
             main_menu.gd (MainMenu: the menu rows, their texts and tips),
             pause_menu.gd (PauseMenu: Resume, Retry, Quit to menu),
             portrait_rects.gd (PortraitRects: a menu's portrait rects),
             touch_button.gd (TouchButton: the on-screen Raise and Menu),
             pad_repeat.gd (stick and
             held-direction repeat), theme.tres (project theme; built by
             tools/build_theme.gd)
autoload/    settings.gd (Settings), sound.gd (Sound)
assets/      CC0 sprites and audio, each pack with its License.txt
addons/gut/  GUT 9.7.1 (vendored; don't edit)
tests/       unit/ integration/ accessibility/ e2e/ slow/ drive/ helpers/
             golden/ (the state-hash trace tools/golden.sh compares)
tools/       test.sh, drive.sh, export_web.sh, serve_web.py, embed_test.html,
             quality.sh and quality/ (the quality report and its ratchet),
             golden.sh (the behavior oracle for refactors),
             build_icons.py (the web app icons), build_foe_sprites.py
             (Dual's original foes), build_skill_icons.py
             (the Dual skill icons),
             build_theme.gd, install_godot.sh, import_check.sh and smoke.sh (CI)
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
| `tools/test.sh --slow` | balance sim: the autoplay bot plays the whole campaign as the Knight (40 seeds), as every class (10 seeds each), and the Dual campaign as three pairs (10 seeds each, with the share of the fight the foe spends on the Knight). Its tables print only in GUT's own log |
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
  `Settings.save_path`, `game.save_path`, `game.run_path`,
  `game.dual_run_path` and `game.profile_path` at `user://test_*`. Set the game's paths before `add_child`, because `_ready`
  reads them.
- **Campaign length:** edit `Campaign.STAGES` (Dual's road:
  `Campaign.DUAL_STAGES`, tuned by `test_dual_slow.gd`). Tests check the data's shape,
  not fixed counts. Retune with `--slow`, whose targets are constants at the
  top of `tests/slow/test_balance_slow.gd`.
- **Accessibility must not regress:**
  - flashing at 3 Hz or less
  - no information by color alone
  - text at least 14 px and at least 4.5:1 contrast
  - everything remappable and keyboard-operable, and also usable with a
    controller alone and with touch alone
  - touch targets at least 44 px at the base 960×720 size
  - only characters in Godot's bundled font, since the web build has no
    system fonts to fall back on

  See `docs/accessibility.md`.
- **Assets:** CC0 only. Each pack's license file goes beside its files, with
  a `CREDITS.md` row for each file used. Commit only files the game uses.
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
