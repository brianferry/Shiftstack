# Decision log

What was decided about Shiftstack, when, and why. It is newest first.
Before reopening a question, check whether it is settled here. Add an entry
whenever the user makes a design or process call (in chat, or through a
question Claude asks), or when Claude makes a call the user should know
about. To change a decision, add a new entry, then set the old one's Status
to "superseded by D-x". Don't rewrite it.

Each entry has:
- **Decision:** what was chosen.
- **Why:** the reason given, or the trade-off that settled it.
- **Rejected:** the alternatives that were weighed.
- **Status:** active, open (decided for now but worth revisiting), or
  superseded.

The entries up to D-013 were backfilled on 2026-12-28 from commits and the
conversations behind them. Each one names its source.

---

## D-030 · 2026-12-31 · The interface is clay, its words are Fredoka
- **Decision:** the user found the text, bars and yellow highlight "out of
  place / sterile" beside the clay, and the skill icons unconverted. Shown the
  same screen in clay, paint and crayon, they chose: "I like the clay one, but
  I feel like the font needs some work for readability."
- **Claude's calls:**
  - Only the title is modelled in clay. Every other word is in Fredoka, a
    rounded font picked from seven at real size: flat, cream, with a shadow on
    plaques or a dark outline over pictures. Contrast is tested against nearly
    the lightest clay behind it.
  - Fredoka is under the SIL Open Font License, not CC0: an exception to the
    asset rule. It may be shipped in a game; its license is beside it.
  - As in the mock-up the user chose, play no longer shows the clears feed,
    the combo's name, the score or the skill reminders. The score is still on
    the stage-end banner and main menu. Buffs are icons with a count and a
    timer; their names show in the strip as they are won.
  - The strip lost its second attack clock and Break gauge: the boards and the
    panel have them.
  - The board being played has a yellow clay frame instead of a drawn outline.
  - Shouts ("BREAK!") run along the ground, clear of the damage numbers.
  - Key hints stay on the main menu, class select, skill tree and options.
  - Four buffs show at most, with "+n" for the rest; a ward is always one of
    them. STOP and the coming hit's word share the line over a board.
  - The clay adds about 7 MB to a first web visit (19 MB in all).
  - The art this replaced is deleted, with the scripts that drew it: the
    Kenney UI pack, the last Tiny Dungeon icons, and the old foes, Mecha and
    skill icons. Git has them before this branch.
- **Rejected:** painted and crayon interfaces; words modelled in clay.
- **Source:** this branch, merged at the user's request. **Status:** active.

## D-029 · 2026-12-31 · Less text in play
- **Decision:** after playing the clay version the user asked for "much less
  text on the screen", naming: the control labels in play and in the pause
  menu, the aggro number, the "Active" flag, what the foe is weak to and what
  it is doing. All are gone, from the panel and the strip's card.
- **Claude's calls:** the foe's next hit still shows on the board it is aimed
  at (ThreatLine), which now also says FROZEN, since the panel no longer does.
  Retry and Quit still say what they cost. The controls are listed in Options.
- **Source:** this branch. **Status:** done; D-030 is how it looks.

## D-028 · 2026-12-31 · The rest of the game is clay, and it moves like clay
- **Decision:** the user asked for "the characters / monsters in clay, and the
  board itself and the background", everything except "the menu UI and the
  text and the damage numbers". Through AskUserQuestion they chose:
  - **"Roll into a ball"** for cleared tiles: the last 0.1 s before a tile
    pops it is pinched into the ball that flies to the hero.
  - **"Loosely inspired"** characters, with their own shapes.
  - **"Stop-motion poses"**, six a second.
  - **"Leave sounds alone".**
- After seeing the art, the user asked for like colors to match, visible
  depth, and then for foes to face "whoever they're up against" at a steadier
  angle. So all figures share one set of clay colors, and each is rendered
  facing both ways under the same light rather than mirrored.
- **Claude's calls:**
  - Recolored foes and bosses have their own art, not tints, which look muddy
    on clay.
  - A landing flattens a tile 14% for 0.16 s and the one below less; a slab
    18%. A swap stretches a tile and changes its fingerprints.
  - All of that is drawing. The golden trace must match the game without it.
  - Sky and hills are drawn about 15% dimmer, so foes of the same color stand
    out.
  - Pictures load a stage at a time, compressed, about 5 MB in all.
  - The wind-up pose is a new cue for a coming hit, besides the threat line.
- **Rejected:** mirroring one picture (the light would flip), and melting or
  squishing tiles away (the user found those "silly / heavy handed").
- **Source:** this branch, merged at the user's request. **Status:** active.

## D-027 · 2026-12-31 · The board's blocks are clay
- **Decision:** the user asked to try "the blocks in the game" in the
  smoothed clay style from `Games/texture-work`, "with some very bright
  colorful colors". Tiles and garbage slabs are now drawn from one sheet
  rendered in Blender (`assets/sprites/original/clay/blocks.png`,
  `TileArt.draw_tile`, `draw_slab`), and `StackBoard.PALETTE` is brighter to
  match. Then, so the blocks look "less flat", the user asked for a darker
  outline with the face recessed inside it and the symbol raised level with
  the outline: each tile is a rolled rim, a sunken face and a raised symbol,
  and garbage has a rim and raised strips. An experiment on the
  `clay-blocks` branch.
- **Claude's calls:**
  - Symbols are at least 3:1 against their face, tested on the rendered
    sheet itself.
  - Three copies of each tile, so fingerprints don't visibly repeat.
  - A match flashes at most 60% white (was 80%), so its symbol shows through.
  - Orbs, the party panel's small icons and the menus' art keep the flat
    symbols: at that size clay would only blur them.
- **Rejected:** a clay shader over flat tiles (no real shape or shadow), and
  symbols drawn by the game over blank clay (they look stuck on).
- **Source:** this branch, merged at the user's request. **Status:** active.

## D-026 · 2026-12-29 · One mode: Dual is the game
- **Decision:** the user asked to "remove the normal mode and make the dual
  mode the only mode in the game, rework the unlocks around just dual mode".
  Through AskUserQuestion they chose:
  - **"Full Dual kit" for the Mecha.** It plays pairs now, as "DPS · break",
    with two trees of three (`Classes.DUAL_ROLE`, `dual_trees`): Siege
    (**Shell Shock**: each cannon shot adds Break equal to its chain step →
    **Bombard**: shots ×1.5 on a staggered foe → **Payload**: the full-Charge
    shot also stalls the foe 1.5 s) and Uplink (**Relay**: each shot gives
    the partner a swing at once → **Sync Fire**: the partner's ×3 chain also
    fires the cannon → **Overdrive**: charge matches speed the partner's
    swings 15% a stack, up to 3, 5 s). The rules are in `battle/cannon.gd`
    (`Cannon.shot`, `Cannon.gun`) and `DualKit` (Overdrive). It has a combo
    with each class (`Synergy.COMBOS`): Knight **Iron Wall** (shields and
    plates: a plate each), Healer **Repair Cycle** (hearts: a quarter of the
    Charge), Mage **Arc Charge** (freeze and charge: the next shot ×2), Rogue
    **Shrapnel** (attacks: the Rogue's poison, 2 s). Its six icons are
    original (`tools/build_skill_icons.py`). Its Charge now shows in the
    party panel, in place of one buff row, as it did in the one-hero panel.
  - **"Knight + Healer start" for the unlocks.** They follow the road
    (`Profile.UNLOCK_STAGE`, by the furthest stage cleared, `best_stage`):
    the Knight and the Healer from the start, the Mage by beating Ember
    Peak's boss (stage 4), the Rogue by beating the mid-boss (stage 6), the
    Mecha by winning a run (stage 12). Each clear that opens a class says
    "Unlocked: X!" on its banner. An old profile keeps every class it had
    open (`Profile._old_best_stage`), and its Dual wins become `wins`
    (Normal's wins were not runs of this game, so they only open classes).
  - **"Delete it all" for the cleanup,** in two commits: this one makes the
    game one mode; the next deletes what only Normal used (its trees and
    their rules, the one-hero panel and layout), gated by `tools/golden.sh`.

  What changed with it:
  - The menu is Continue (with a saved run), New Run and Options. New Run
    opens pair select. The "? Mode" row and its lock are gone.
  - One road, `Campaign.STAGES` (12 stages; Ember Peak's boss is a plain
    one), and one run save at Dual's old path (`user://run_dual.save`), so a
    waiting Dual run still continues. A Normal save is not read. Best
    progress now records every run.
  - The touch help names the Raise mode ("Hold Raise to lift"), which only
    the one-hero help did before.
  - **A shot needs half a Charge** (the user's call after review: "Canon
    shots need 50% charge"). Charge builds by itself, so a chain, or with
    Sync Fire every long chain of the partner's, fired scrap shots that
    still spent the Arc Charge and gave Shell Shock's full Break and a
    Relay swing. Now a chain fires the cannon only at half a full Charge
    or more (`Classes.CANNON_MIN_SHARE` 0.5); below it nothing fires and
    the Charge keeps building. The panel says when it will ("fires at
    189"). Rejected: a 25% floor (recommended), and keeping every shot.
  - The one-hero play screen's tile legend (each glyph and what it does) is
    gone with Normal, so pair select shows the focused class's five tiles as
    glyph and words under its detail line (`ClassSelect.key_words`). The
    menu hint names the tiles by shape as well as color ("red weapons
    strike, pink hearts heal").
  - `tests/slow/test_balance_slow.gd` (Normal's sim) went in this commit, not
    the next: it can't play a mode that is gone. `test_dual_slow` plays a
    fourth pair, Mecha + Healer, and the golden trace plays three pairs that
    cover every class.
- **Why:** Dual is the game the user is building; Normal had become the
  tutorial for it. The Mecha was the only class without pairs (D-018). The
  sim held without a retune: all 40 runs won, median 475 s, a hero under
  half HP in 25, the right-hand Knight targeted 74%, the partner alone loses
  stage 1 in 10 of 10 seeds. The Mecha + Healer pair is the fastest (median
  405 s with the half-Charge rule, against about 500 s for the others):
  left as it is, since every target holds and the Mecha is the last unlock.
- **Rejected:**
  - For the Mecha: "Keep its own trees" (its Normal trees, Bulwark/Reactor
    and Lock-on/Barrage, with a third tier each, plus the combos), and
    "Remove the Mecha".
  - For the unlocks: "Knight + Mage start" (the Healer at stage 4), and "All
    four core open" (only the Mecha locked, by a win).
  - For the cleanup: "Remove from the game only" (the Normal code left in
    place, unused).
- **Open:** the in-play help (2 lines under the party panel) names switch,
  pause, swap and raise, but not the move keys; with the real key names a
  move line is wider than the 320 px column. Moving a cursor is shown on
  the menu and in Options.
- **Cleanup (2026-12-30, the plan's second commit):** the Normal code is
  deleted: its 20 skills and their Kit rules, the one-hero panel's drawing
  and nodes, its layout rects, the 20 Kenney icons only it used, its tests.
  The party trees are now branches 0 and 1 (`Skills.TREES`, `TIERS`).
  `tools/golden.sh 747bcb9` showed the sims identical; the one screenshot
  that differed came from its own scene's edit (the scene showed Rage and
  Echo), and that scene on the old code draws the same pixels. One edge
  case moves: an old save holding another class's Normal skill now gets
  its point back, where it was dropped before.
- **Status:** active. Supersedes D-002, D-004, D-006 and D-018, and the
  Normal route of D-025's Rogue.

## D-025 · 2026-12-29 · Dual's mid-boss unlocks the Rogue; a third tier for the Dual trees
- **Decision:** after D-024, the user asked for three things:
  - **A mid-boss that unlocks the Rogue.** Through AskUserQuestion they
    chose "Frost Colossus, stage 6": Frostfell's boss, halfway along the
    road, is now the mid-boss (`"midboss"` in `Campaign.ENEMIES`: 220 HP
    against a boss's 180 and the final boss's 260; `Campaign.midboss_stage`).
    The HUD names it "(mid-boss)", and its stage clear says "MID-BOSS
    DEFEATED!". Beating it sets `Profile.dual_midboss`, which unlocks the
    Rogue (and so, with the rest, the Mecha). A Dual win from before still
    counts, and the Normal route (wins as the Knight, Mage and Healer) stays.
  - **A tier 3 for the skills.** Through AskUserQuestion they chose "Dual
    trees only": each Dual tree is now three deep (`Skills.DUAL_TIERS`;
    Normal stays at `Skills.TIERS`, 2). Each new skill builds on its tree's
    one job (D-023):
    - Knight, Bulwark: **Bastion**, Shield orbs give 50% more while the foe's
      next hit is the Knight's.
    - Knight, Vanguard: **Breakwater**, a heavy hit on the Knight under
      Shield Wall adds 3 to the foe's Break.
    - Healer, Mending: **Lifeline**, once a stage a hit that would fell either
      hero leaves them at 1 HP, then heals 30%.
    - Healer, Blessing: **Benediction**, Inspire stacks to 5 and lasts 10 s.
    - Mage, Ice: **Deep Freeze**, a freeze chain that brings Frostbind to 3
      stacks (its own stack counts) freezes the foe solid for 2 s and spends
      them.
    - Mage, Arcane: **Cataclysm**, Meteor needs only a ×2 chain.
    - Rogue, Stealth: **Assassinate**, strikes and swings deal double to a
      foe under 25% HP.
    - Rogue, Affliction: **Contagion**, a foe that falls poisoned passes its
      poison to the next.

    Their icons are original, drawn by `tools/build_skill_icons.py`.
  - **"Let's fix this":** a long boss name ("Frost Colossus", "Vault Mimic
    King") was cut short in the landscape party panel beside two "Weak to"
    icons. The name now shrinks from 18 px to 15 px, then drops its "FOE"
    label, before it is cut (`PartyPanel.foe_line`).
- **Why:** with 12 stages, the Rogue's unlock (a Dual win) had moved to the
  end of a 15 to 20 minute road; halfway brings it back to about where it
  was. The Dual heroes reach LV 34 or more, so six skills a hero (LV 30) all
  get learned, and Dual's own areas bring new skills again. The sim held
  without a retune: all 30 runs won, median 500 s (504 before), a hero under
  half HP in 20, the right-hand Knight targeted 74%.
- **Rejected:**
  - For the mid-boss: Ember Warlock at stage 4 (only a third of the way in),
    and a 13th stage with a new boss of its own.
  - A third tier for the Normal trees too: Normal heroes rarely reach LV 25,
    so it would mostly go unseen, for about twice the work.
- **Status:** active, but the Rogue's unlock is now by the stage cleared
  (D-026: the mid-boss's stage, for every profile), and `dual_midboss` is
  read only to migrate an old profile. Settles D-024's open notes.

## D-024 · 2026-12-28 · Dual Mode's own road: four more areas
- **Decision:** the user asked for about 10 more minutes of Dual Mode play.
  Through AskUserQuestion they chose:
  - **"New Dual-only areas":** Dual plays Normal's four areas (Ember Peak
    now ends with a plain boss), then four of its own: Frostfell, Gloomwood,
    Storm Spire and Starfall Rift. Each has a stage ending in an elite and one
    ending in its boss, so the road has 12 stages (`Campaign.DUAL_STAGES`).
    The last ends with the final boss, the Rift Sovereign. Normal Mode keeps
    its 4 stages (D-002).
  - **"Tints + originals" for the art:** 10 new foes reuse Tiny Dungeon
    sprites, tinted, plus three original sprites (golem, sporecap, wisp)
    drawn by `tools/build_foe_sprites.py`. Nothing was downloaded.

  Foes keep scaling by stage number, as in Normal. Steps that rose half as
  fast (4.5 to 8) gave stages of about 30 s and +240 s in all. Once every
  skill is learned, spare points wait and the tree no longer opens after each
  stage (`Skills.has_choice`).
- **Why:** the project measures a person at about half the bot's pace, so
  10 minutes for a person is about 300 s of bot time. The sim's median went
  from 197 s (4 stages) to 504 s (12 stages): +307 s. All 30 runs won
  (10 a pair). A hero dipped under half HP in 22, and the foe aimed at the
  right-hand Knight 75% of the fight. Most retries were top-outs in the later
  stages, which rise faster (board levels 4 to 8). The partner alone lost
  stage 1 in 10 of 10 seeds. No `Campaign.DUAL` retune was needed.
- **Rejected:**
  - More stages in each of the four areas (Meadow I to IV): less new to see.
  - Longer stages (3x the foes): each stage drags, and a loss costs more.
  - Downloading more Kenney CC0 sprites.
- **Open for the user:** the Rogue's Dual-win unlock, and with it the
  Mecha's, now needs all 12 stages. Both heroes learn all 4 Dual skills by
  about LV 20, halfway along, so Dual's own areas bring no new skills.
- **Status:** active. Updates D-006 (Dual played the same four stages). Its
  open notes are settled by D-025.

## D-023 · 2026-12-28 · Dual skill audit: one job a skill
- **Decision:** the user asked for an audit after noticing that Taunt and
  Provoke felt the same. Through AskUserQuestion they chose:
  - **Knight, "Party damage cut":** Bulwark stays Taunt → Intervene.
    Vanguard becomes Shield Wall (a bash match: the foe's hits on both 30%
    weaker for 5 s) → Stalwart (heavy hits on the Knight drop half their
    garbage). Provoke and Retaliate are gone.
  - **Mage, "Control → burst":** Frostbind slows the foe's attack clock
    (freeze matches, 15% a stack, up to 3); Glacier stays. Arcane becomes
    Ignite (spells ×1.5 on a stalled or staggered foe) → Meteor (a ×3 chain
    with bolts: 5× MAG). Focus is gone.
  - Healer and Rogue are unchanged: each skill was already on-role.

  A save holding a removed skill gets its point back.
- **Why:** Provoke repeated Taunt's job (pull the foe), on a Knight who already
  builds aggro ×2. Retaliate copied Fortify and Reflect (hits sent back),
  personal damage rather than a tank's job. The Mage's Arcane tree (Focus:
  half aggro → Ignite while the partner is next) had the same shape as the
  Rogue's Stealth tree, and Frostbind's "while the partner is next" was an
  arbitrary condition, nearly always true beside a Knight. Now one skill is
  about aggro (Taunt), and only the Rogue rewards not being the target.
- **Rejected:**
  - For the Knight: "Parry + garbage" (Riposte: a longer counter window
    that gives a Shield), and a minimal fix that kept both trees.
  - For the Mage: a light touch (Frostbind with no condition, Focus as a
    spell buff), and leaving the Mage as it was.
- **Status:** active. Supersedes part of D-020 (Provoke, Retaliate, Focus,
  and the old Frostbind and Ignite).

## D-022 · 2026-12-28 · Dual retuned for the partner AI, aggro, trees and synergies
- **Decision:** `Campaign.DUAL` foe HP ×1.9 → ×2.6 and damage ×1.5 → ×1.7
  (`every` and `rise_mult` unchanged). Measured by `test_dual_slow`
  (Knight + Mage, Healer + Rogue, Healer + Knight, 10 seeds each):
  - 30 of 30 wins, median 197 s, a hero under 50% HP in 18 of 30 runs.
  - With the Knight on the right, the foe aims at the Knight 71% of the
    fight (median; runs 61-78%). The left hero gets a head start (the foe
    and the bot both start there): a left Knight reads 81%, but a left hero
    with no Tank rules already reads 64%, so the gate (`MIN_TANK_SHARE` 0.65)
    measures the right-hand Knight only: 71% with the Tank rules, 59% with
    them switched off (`Aggro.TANKS` empty), which fails it.
  - The partner AI alone (player idle) loses stage 1 in 10 of 10 seeds.

  The aggro (D-019), skill (D-020) and synergy (D-021) numbers stay at their
  first values: the sims show no need to change them.
- **Why:** with the partner AI playing the other board, runs had dropped to a
  median of about 150 s, under the 180-260 s target, and fewer runs got
  dangerous.
- **Rejected:** a lower `rise_mult` (the boards weren't the problem: few
  runs topped out); halving the Healer's smite aggro (the Knight already
  holds the foe 71% of the time from the right).
- **Status:** active.

## D-021 · 2026-12-28 · The synergy numbers and names
- **Decision:** D-017's resonances, named by kind:
  - SURGE (Attack): +25% damage on both for 5 s.
  - MEND (Heart): both heal 5% of max HP at once.
  - GUARD (Defense): a 5% ward on both, up to 30%, never lowering one.
  - BREAKER (Special): 2 Break points.
  - INSIGHT (Star): +50% EXP from star orbs for 5 s.

  The window is wall time, and each resonance uses up the two clears. The
  combos:
  - Holy Bulwark (shields or hearts): a 10% Shield on the Knight, and both
    take 20% less for 5 s.
  - Iron Frost and Opening (attacks, while the foe's next hit is on the
    Knight): a 1 s stall; the Rogue's next 3 strikes crit.
  - Clarity (hearts): the Mage's spells +50% for 5 s.
  - Second Wind (hearts): the Rogue's next dodge is certain.
  - Crossfire (attacks or specials): Chill, Toxin and 1 s of poison on the
    foe.

  Pair select shows each card's Dual role and trees and the combo with the
  first pick; the party panel shows "COMBO: <name>".
- **Why:** each resonance boosts what its tile already does, so it reads at
  a glance. The Knight's combos reward the Tank holding the foe (D-016). The
  numbers were first guesses; D-022 kept them.
- **Rejected:** a resonance by chain step; combos that need a learned skill.
- **Status:** active.

## D-020 · 2026-12-28 · The Dual skill set
- **Decision:** D-015's trees, 16 skills, 2 trees × 2 tiers a class (the table
  is in CLAUDE.md). Taunt now also lifts the Knight's aggro 20% past the
  partner's, so the foe stays after the hit it drew. Kinship's partner heal
  became Renew (both) and Triage (the lower one). Sweep and
  `StackBoard.break_garbage` are gone. A save's skill from the other
  mode's trees is refunded. The 12 icons Tiny Dungeon has no tile for are
  original art in its palette (`tools/build_skill_icons.py`). The two freed
  tiles went to Renew (the red potion) and Retaliate (the axe). With
  Triage, a Healer's heart smites only when its heal has nowhere to go
  (both heroes full), so one orb never both heals and hits. Glacier spends
  the heavy hit as a counter does, Taunt included, in wall seconds.
- **Why:** each tree gives a role one job. Tanks hold and soak, Healers
  sustain and buff, DPS hit hard or weaken while the Tank is targeted (Ignite,
  Backstab), which rewards letting the Tank hold aggro. Sweep cleaned the
  partner's board, which the partner AI now plays (D-014). New icons were
  drawn instead of downloading the whole pack, since a download needs the
  user's OK.
- **Rejected:** keeping Kinship as a third tree; a Taunt that only moved
  one hit (the foe turned back at once under the aggro rule, D-019).
- **Status:** active; the numbers were first guesses, kept by D-022. Partly
  superseded by D-023 (Provoke, Retaliate, Focus, Frostbind, Ignite).

## D-019 · 2026-12-28 · The threat meter is called "Aggro"
- **Decision:** D-016's meter is named Aggro in the code (`Aggro`) and on
  screen ("AGGRO 64"). First numbers:
  - 1 per point of damage dealt, 0.5 per point healed.
  - The Tank (Knight) builds ×2, plus 10 per Shield orb.
  - Taking the foe needs over 10% more aggro than its target
    (`STEAL_MARGIN`, as MMOs pull at 110%), so a close race can't flip it
    back and forth.
  - A plain hit's aim locks for the last `COUNTER_WINDOW` (1.2 s); a heavy
    hit's when the hit before it lands, so its garbage's board knows a turn
    ahead.

  Taunt keeps drawing the next hit as before; its rework (a jump to the top
  of aggro) came with the Dual trees (D-020).
- **Why:** the game already calls the next-hit warning over each board the
  "threat line" (`Battle.threat`, `ThreatLine`). Two different "threats"
  would confuse players and code.
- **Rejected:** "Threat" (the clash above); "Hate".
- **Status:** active; the numbers were first guesses, kept by D-022.

## D-018 · 2026-12-28 · Mecha stays out of Dual Mode
- **Decision:** the Mecha stays Normal-only (`Classes.NORMAL_ONLY`) for the
  Dual rework. It gets no Dual role or trees.
- **Why:** its kit, charge and cannon with no swings of its own, doesn't map
  onto tank, healer or DPS without a redesign. Four classes already give six
  pairs.
- **Rejected:** making it a fifth Dual class, as a DPS.
- **Status:** superseded by D-026 (the Mecha plays pairs, "DPS · break").

## D-017 · 2026-12-28 · Dual synergies are always on, by tile kind and class pair
- **Decision:** when the two heroes clear the same kind of tile within 5 s,
  a Resonance fires for that kind, for every pair. Each of the 6 class pairs
  also has one named combo on top (Knight + Healer: Holy Bulwark). No points
  are needed.
- **Why:** the user wants "classic" pair combos, like the Knight + Healer,
  that reward the two boards working together.
- **Rejected:** synergies as learned talents; both free and learned.
- **Status:** active.

## D-016 · 2026-12-28 · The foe targets by threat (aggro)
- **Decision:** each Dual hero builds threat from damage, healing and their
  role's moves, and the foe hits whoever has the most. Tanks build more and
  taunt to take it back. The panel shows threat in words.
- **Why:** the strict turn order left the tank no job. Threat makes "the
  tank holds the foe, and DPS don't pull it" a real thing to play.
- **Rejected:** keeping the alternating turns, with Taunt only.
- **Status:** active.

## D-015 · 2026-12-28 · Dual has its own talent trees, built on the holy trinity
- **Decision:** in Dual, each class's two Normal trees are replaced by two
  Dual-only trees for its role:
  - Knight: Tank (protect the party, taunt, be the shield).
  - Healer: Healer (buff and sustain the party).
  - Mage: DPS, control (stalls, freezes, cancelling heavies).
  - Rogue: DPS, debuff (poison, exposure, weakening hits).

  The Team column goes away. Normal Mode is unchanged. Taunt and Frostbind
  are kept and reworked, Kinship's idea moves into Renew and Triage, and
  Sweep is dropped.
- **Why:** the user wants Dual's talents to be their own thing. Dual runs
  already have their own save, so the two sets never clash. The role mapping
  was Claude's call.
- **Rejected:** keeping the Normal trees and adding a bigger role tree.
- **Status:** active.

## D-014 · 2026-12-28 · An AI plays the board you're not on
- **Decision:** in Dual, a partner AI (`PartnerAI`, the balance bot moved
  into the game, seeded) plays whichever board the player isn't on. The
  player can still switch to take over either board. The Autopilot skill is
  removed.
- **Why:** juggling two rising boards alone was the main pain of Dual. A
  partner turns it into co-op.
- **Rejected:** fixed boards (always the left one); a weak AI that talents
  improve.
- **Status:** active.

## D-013 · 2026-12-28 · Keep a decision log
- **Decision:** decisions go here, in `docs/decisions.md`, dated, with the
  why and what was rejected. CLAUDE.md points here, and the /cycle and
  /quality reports log any decision made.
- **Why:** the user wants one central place to see when and why something
  was decided, for the long run. Conversations get summarized away, and
  commit messages say what changed, not why.
- **Rejected:** keeping decisions in Claude's memory (private to one
  machine); a shared online doc (away from the code).
- **Status:** active.

## D-012 · 2026-12-27 · Split game.gd by its text builders only
- **Decision:** game.gd's banner, prompt, best-progress and menu-row text
  moved to `HudView` and `MainMenu.row_texts`. The menu's state stayed in
  Game.
- **Why:** this was enough to get it well under the 1000-line cap without
  repointing about 30 test references.
- **Rejected:** moving the menu's state to MainMenu too.
- **Source:** ee81493. **Status:** active.

## D-011 · 2026-12-27 · Quality passes must replay bit for bit, gated in CI
- **Decision:**
  - The code-quality pipeline (`tools/quality.sh`, the agents and
    `/quality`) runs only after the class rework landed.
  - A refactor must replay bit-identically: `tools/golden.sh` checks the
    seeded sims, the state hashes and the stable screenshots.
  - CI fails when a gated count grows past `tools/quality/baseline.json`,
    the ratchet.
- **Why:** refactors should never move balance. A ratchet stops quality
  from slipping, without demanding zero at once.
- **Rejected:** running it before phase 3; "same results" without hashes;
  reporting only, with no CI gate.
- **Source:** ed66a60. **Status:** active.

## D-010 · 2026-12-27 · Rage makes strikes and swings hit harder
- **Decision:** each Rage stack makes strikes and swings 50% harder, as well
  as 10% faster.
- **Why:** the user picked "Rage hits harder" from the options offered.
- **Source:** c200c1a. **Status:** active.

## D-009 · 2026-12-27 · Each class has its own guard and signature
- **Decision:** the Defense and Special tiles do each class's own thing:
  - Knight: Shield, Bash
  - Healer: Bubble, Smite
  - Rogue: Evade, Poison
  - Mage: Potion, Freeze
  - Mecha: Plating, Charge

  Each class draws them in its own glyphs. Chance rolls on a seeded `Dice`.
- **Why:** it gives the classes their own identity and keeps the sims
  repeatable.
- **Source:** c200c1a. **Status:** active.

## D-008 · 2026-12-27 · Portrait layout for phones
- **Decision:** a window taller than wide gets a 720×1280 layout
  (`game/layout.gd`). Touch can tap two tiles to swap them. The web build
  adds a gesture guard, fullscreen and a PWA install.
- **Why:** the web build is played on phones held upright.
- **Source:** f8ca009. **Status:** active.

## D-007 · 2026-12-27 · Back never leaves a stage at once
- **Decision:** Back opens a pause menu (Resume, Retry stage, Quit to menu).
  Retry and Quit ask again.
- **Why:** a stray Esc or B press was throwing runs away.
- **Source:** 5716f10. **Status:** active.

## D-006 · 2026-12-26 · Dual Mode: two boards, two heroes, one foe
- **Decision:** a second mode, unlocked by the first Normal win and shown
  as "? Mode (locked)" until then. It plays the same four stages on two
  boards, each feeding its own hero, with foes scaled by `Campaign.DUAL`.
- **Source:** 39a2926. **Status:** superseded by D-026 (Dual is the only
  mode; reworked by D-014 to D-017, its road made longer by D-024).

## D-005 · 2026-12-26 · The board and battle run at 125%
- **Decision:** `Campaign.GAME_SPEED` 1.25 speeds up the board and battle.
  The cursor, menus, text, buff timers and the hero's own swing are not
  sped up.
- **Why:** not recorded. Keeping inputs and reading at normal speed keeps
  them accessible.
- **Source:** 8fecb81. **Status:** active.

## D-004 · 2026-12-26 · Classes unlock through play; the Mecha is Normal-only
- **Decision:**
  - The Knight is open from the start.
  - The Mage opens on a Normal win.
  - The Healer opens on playing Dual, or on two Normal wins.
  - The Rogue opens on a Dual win, or on Normal wins with the Knight, Mage
    and Healer.
  - The Mecha opens with all of them, and plays Normal only.
  - The unlocks are saved apart from runs (`Profile`).
- **Source:** 8fecb81. **Status:** superseded by D-026 (unlocks by the stage
  cleared; the Mecha plays pairs).

## D-003 · 2026-12-26 · Skills trigger on any match of their tile
- **Decision:** most skills fire on any match of their tile
  (`Skills.BIG_CLEAR` 3) or on a chain, adding timed stacks. Break and
  Counter still need a chain or a clear of 4 or more.
- **Why:** the player can aim for a skill, rather than wait for rare big
  clears.
- **Source:** 8fecb81. **Status:** active.

## D-002 · 2026-12-26 · Four stages of about five minutes
- **Decision:** the campaign is 4 stages, one area each, each ending in a
  boss, about 5 minutes in all. Retune with the `--slow` balance sim.
- **Why:** it's a quick game.
- **Source:** 8fecb81. **Status:** superseded by D-026 (one 12-stage road,
  D-024's).

## D-001 · 2026-12-26 · How work is done here
- **Decision:**
  - Claude writes the code (hands-on).
  - Every change goes through `/cycle` or `/quality`, on a branch.
  - The user approves each commit.
  - Merges go to `main` locally. Push only when asked, since `main`
    deploys to Pages.
  - Assets are CC0 only. Genre mechanics are fine; copying another game's
    names, characters, art or music is not.
  - Accessibility must not regress (`docs/accessibility.md`).
- **Source:** CLAUDE.md, 8fecb81. **Status:** active.
