# gdlint: disable=max-public-methods
extends GutTest
## Battle rules: orbs, each tile kind's effect, enemies, garbage attacks,
## leveling, stage flow and the flash limit.

const KIND := StackBoard.Kind

var battle: Battle


func before_each() -> void:
	battle = Battle.new()
	add_child_autofree(battle)
	battle.set_process(false)
	battle.start_stage(1, Hero.new())
	battle.active = true


## Walks the first enemy in, then freezes its attack clock and the hero's
## auto-attack so a test controls every hit. Its weakness is set to Star
## (nothing hits it), so plain damage is plain; weakness tests set their own.
func enter_fight() -> void:
	step(Battle.WALK_TIME + 0.05)
	assert_eq(battle.phase, Battle.Phase.FIGHT)
	battle.party[0].auto_t = 1000.0
	battle.enemy.every = 1000.0
	battle.enemy.clock = 0.0
	battle.enemy.weak = KIND.STAR


func step(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		battle.step(1.0 / 60.0)


func tiles(kind: int, n: int, delay: float = 0.0) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": delay})
	return out


# --- Orbs and tile effects --------------------------------------------------


func test_sword_orbs_hit_for_atk_each_once_they_land() -> void:
	enter_fight()
	var hp0 := battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 3), 1)
	step(0.3)
	assert_eq(battle.enemy.hp, hp0, "nothing until the orbs arrive")
	step(0.4)
	assert_eq(hp0 - battle.enemy.hp, battle.hero.atk * 3)


func test_orb_waits_for_its_pop_delay() -> void:
	enter_fight()
	var hp0 := battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 1, 0.5), 1)
	step(0.9)
	assert_eq(battle.enemy.hp, hp0, "delay 0.5 + flight 0.55 not yet elapsed")
	step(0.2)
	assert_lt(battle.enemy.hp, hp0)


func test_chain_multiplies_effects() -> void:
	enter_fight()
	var hp0 := battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 1), 2)
	step(0.7)
	assert_eq(hp0 - battle.enemy.hp, battle.hero.atk * 2)


func test_hearts_heal_and_cap_at_max() -> void:
	enter_fight()
	battle.hero.hp = 50
	battle.feed(tiles(KIND.HEART, 3), 1)
	step(0.7)
	assert_eq(battle.hero.hp, 50 + Battle.HEAL_PER_TILE * 3)
	battle.feed(tiles(KIND.HEART, 30), 1)
	step(0.7)
	assert_eq(battle.hero.hp, battle.hero.max_hp)


func test_stars_give_exp_and_can_level_up() -> void:
	enter_fight()
	watch_signals(battle)
	battle.feed(tiles(KIND.STAR, 5), 1)
	step(0.7)
	assert_eq(battle.hero.xp, Battle.EXP_PER_TILE * 5)
	assert_eq(battle.hero.lv, 2)
	assert_signal_emitted_with_parameters(battle, "leveled_up", [2, 0, 0])


func test_a_level_up_says_whose_it_is() -> void:
	battle.start_stage(1, Hero.new(), Hero.new())
	enter_fight()
	watch_signals(battle)
	battle.feed(tiles(KIND.STAR, 5), 1, 1)
	step(0.7)
	assert_eq(battle.party[1].hero.lv, 2, "the right-hand hero levels up")
	assert_eq(battle.party[0].hero.lv, 1)
	assert_signal_emitted_with_parameters(battle, "leveled_up", [2, 0, 1])


func test_a_mages_potion_stops_the_attack_clock() -> void:
	battle.start_stage(1, Hero.create(Classes.MAGE))
	enter_fight()
	battle.enemy.every = 5.0
	battle.feed(tiles(KIND.DEFENSE, 2), 1)
	step(0.6)
	assert_between(battle.enemy.frost, 0.85, 1.0)
	var clock0 := battle.enemy.clock
	step(0.5)
	assert_almost_eq(battle.enemy.clock, clock0, 0.001)


func test_the_weakness_doubles_its_tiles_damage() -> void:
	enter_fight()
	battle.enemy.weak = KIND.ATTACK
	var hp0 := battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 1), 1)
	step(0.57)
	assert_eq(hp0 - battle.enemy.hp, battle.hero.atk * Battle.WEAKNESS_MULT)
	battle.enemy.weak = KIND.SPECIAL
	hp0 = battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 1), 1)
	step(0.57)
	assert_eq(hp0 - battle.enemy.hp, battle.hero.atk, "attacks aren't this foe's weakness")


func test_a_rogues_poison_ticks_over_time() -> void:
	battle.start_stage(1, Hero.create(Classes.ROGUE))
	enter_fight()
	battle.feed(tiles(KIND.SPECIAL, 1), 1)
	step(0.57)
	assert_gt(battle.enemy.poison, 0.0)
	var hp0 := battle.enemy.hp
	step(1.0)
	assert_lt(battle.enemy.hp, hp0, "poison ticks")


func test_orb_landed_signal_per_orb() -> void:
	enter_fight()
	watch_signals(battle)
	battle.feed(tiles(KIND.HEART, 2), 1)
	step(0.7)
	assert_signal_emit_count(battle, "orb_landed", 2)


# --- Enemies ----------------------------------------------------------------


func test_hero_auto_attacks() -> void:
	enter_fight()
	battle.party[0].auto_t = 0.01
	var hp0 := battle.enemy.hp
	step(0.05)
	assert_eq(hp0 - battle.enemy.hp, battle.hero.atk)


func test_every_third_slime_attack_is_heavy_and_sends_garbage() -> void:
	enter_fight()
	watch_signals(battle)
	battle.enemy.every = 0.2
	var hp0 := battle.hero.hp
	step(0.65)
	assert_eq(battle.enemy.attacks, 3)
	assert_signal_emit_count(battle, "garbage_attack", 1)
	assert_signal_emitted_with_parameters(battle, "garbage_attack", [3, 0])
	var d := battle.enemy.dmg
	assert_eq(hp0 - battle.hero.hp, d + d + d + floori(d * Battle.HEAVY_EXTRA), "heavy hits harder")


func test_damage_mult_softens_hits() -> void:
	enter_fight()
	battle.damage_mult = 0.5
	battle.enemy.every = 0.1
	var hp0 := battle.hero.hp
	step(0.12)
	assert_eq(hp0 - battle.hero.hp, 2)


func test_hero_ko_stops_the_battle() -> void:
	enter_fight()
	watch_signals(battle)
	battle.hero.hp = 1
	battle.enemy.every = 0.1
	step(0.2)
	assert_signal_emitted(battle, "hero_defeated")
	assert_false(battle.active)


func test_killing_an_enemy_gives_exp_and_brings_the_next() -> void:
	enter_fight()
	watch_signals(battle)
	battle._hit_enemy(9999, Color.WHITE)
	assert_signal_emitted_with_parameters(battle, "enemy_defeated", [0])
	assert_eq(battle.hero.xp, Campaign.ENEMIES["slime"]["exp"])
	step(Battle.DYING_TIME + 0.05)
	assert_eq(battle.foe_index, 1)
	assert_eq(battle.enemy.kind, "bat")
	assert_eq(battle.phase, Battle.Phase.WALK)


func test_beating_every_foe_clears_the_stage() -> void:
	watch_signals(battle)
	var kills := 0
	for i in 3000:
		if battle.phase == Battle.Phase.FIGHT:
			battle._hit_enemy(9999, Color.WHITE)
			kills += 1
		battle.step(1.0 / 60.0)
		if battle.phase == Battle.Phase.DONE:
			break
	assert_eq(kills, Campaign.STAGES[0]["foes"].size())
	assert_signal_emitted(battle, "stage_cleared")
	assert_null(battle.enemy)


func test_enemies_scale_per_stage_and_bosses_come_from_the_stage() -> void:
	battle.start_stage(3, Hero.new())
	var first: String = Campaign.STAGES[2]["foes"][0]
	assert_eq(battle.enemy.kind, first)
	assert_eq(battle.enemy.max_hp, roundi(Campaign.ENEMIES[first]["hp"] * Campaign.hp_scale(3)))
	assert_eq(battle.enemy.dmg, roundi(Campaign.ENEMIES[first]["dmg"] * Campaign.dmg_scale(3)))
	battle.start_stage(2, Hero.new())
	battle.foe_index = battle.foe_count() - 1
	battle._spawn_enemy()
	assert_eq(battle.enemy.name, Campaign.STAGES[1]["boss"])
	assert_eq(battle.enemy.sprite, Campaign.STAGES[1]["boss_sprite"])
	assert_eq(battle.enemy.weak, Campaign.STAGES[1]["weak"])


func test_tinted_enemies_and_bosses_carry_their_tint() -> void:
	for n in range(1, Campaign.stage_count() + 1):
		var s: Dictionary = Campaign.STAGES[n - 1]
		for i in s["foes"].size():
			battle.start_stage(n, Hero.new())
			battle.foe_index = i
			battle._spawn_enemy()
			var kind: String = s["foes"][i]
			var want: Color = Campaign.ENEMIES[kind].get("tint", Color.WHITE)
			if kind in Campaign.BOSS_KINDS:
				want = s.get("boss_tint", Color.WHITE)
			assert_eq(battle.enemy.tint, want, "stage %d %s" % [n, kind])


func test_every_enemy_and_boss_has_a_sprite() -> void:
	for kind: String in Campaign.ENEMIES:
		assert_has(Battle.SPRITES, Campaign.ENEMIES[kind]["sprite"], kind)
	for s: Dictionary in Campaign.STAGES:
		if s.has("boss_sprite"):
			assert_has(Battle.SPRITES, s["boss_sprite"])


# --- Flash limit ------------------------------------------------------------


# Hits are spaced just wider than HIT_FLASH so that without the cooldown each
# one would be its own flash (review F4: hits every 2 frames hid that).
func test_steady_hits_flash_at_most_three_times_a_second() -> void:
	enter_fight()
	battle.enemy.hp = 100000
	battle.enemy.max_hp = 100000
	var flashes := 0
	var was_lit := false
	for f in 120:
		if f % 15 == 0:
			battle._hit_enemy(1, Color.WHITE)
		battle.step(1.0 / 60.0)
		var lit := battle.enemy.flash > 0.0
		if lit and not was_lit:
			flashes += 1
		was_lit = lit
	assert_lte(flashes, 6, "2 s of hits every 0.25 s: no more than 3 flashes per second")


# Review F6: reduce flashing still blinked the enemy and the hero.
func test_reduce_flashing_turns_hit_flashes_off() -> void:
	battle.reduce_flashing = true
	enter_fight()
	battle.enemy.hp = 100000
	battle._hit_enemy(1, Color.WHITE)
	battle._hurt_hero(1)
	assert_eq(battle.enemy.flash, 0.0, "enemy doesn't flash")
	assert_eq(battle.party[0].flash, 0.0, "hero doesn't flash")


# Review P1: orbs in flight when the last foe fell were dropped.
func test_orbs_in_flight_when_the_last_foe_dies_still_land() -> void:
	watch_signals(battle)
	battle.foe_index = battle.foe_count() - 1
	battle._spawn_enemy()
	enter_fight()
	battle._hit_enemy(99999, Color.WHITE)
	var xp := battle.hero.xp
	var lv := battle.hero.lv
	battle.feed(tiles(KIND.STAR, 2, 0.6), 1)
	step(Battle.DYING_TIME + 0.1)
	assert_signal_emit_count(battle, "stage_cleared", 0, "waits for orbs in flight")
	step(1.0)
	assert_eq(battle.orbs_in_flight(), 0)
	assert_true(battle.hero.xp > xp or battle.hero.lv > lv, "the stars paid out")
	assert_signal_emit_count(battle, "stage_cleared", 1)
	step(1.0)
	assert_signal_emit_count(battle, "stage_cleared", 1, "only once")


# --- Break, stagger and counter -------------------------------------------------


func test_chains_fill_the_break_gauge_and_a_full_gauge_staggers() -> void:
	enter_fight()
	watch_signals(battle)
	var e := battle.enemy
	assert_gt(e.break_max, 0)
	battle.on_clear(3, 1)
	assert_eq(e.break_pts, 0, "a plain 3-match does not fill it")
	battle.on_clear(3, 2)
	assert_eq(e.break_pts, 2)
	while e.stagger <= 0.0:
		battle.on_clear(3, 3)
	assert_signal_emitted(battle, "broke")
	assert_eq(e.break_pts, 0, "the gauge empties on a break")
	assert_almost_eq(e.stagger, Battle.STAGGER_TIME, 0.001)


func test_a_staggered_foe_does_not_attack_and_takes_more_damage() -> void:
	enter_fight()
	var e := battle.enemy
	e.every = 1.0
	e.clock = 0.9
	e.break_pts = e.break_max - 1
	battle.on_clear(3, 2)
	assert_eq(e.clock, 0.0, "the attack is knocked back to the start")
	var hp0 := battle.hero.hp
	step(Battle.STAGGER_TIME - 0.1)
	assert_eq(battle.hero.hp, hp0, "no attacks while staggered")
	var foe_hp := e.hp
	battle._hit_enemy(10, Color.WHITE)
	assert_eq(foe_hp - e.hp, roundi(10 * Battle.STAGGER_MULT))
	step(0.2 + Battle.HITSTOP_BIG)  # The Break's hit-stop held the stagger clock too.
	battle._hit_enemy(10, Color.WHITE)
	assert_eq(foe_hp - e.hp, roundi(10 * Battle.STAGGER_MULT) + 10, "normal damage after")


func test_a_chain_during_a_heavy_windup_counters_it() -> void:
	enter_fight()
	watch_signals(battle)
	var e := battle.enemy
	e.every = 4.0
	e.attacks = e.garbage_every - 1  # The next attack is heavy.
	e.clock = e.every - battle.counter_window() + 0.1
	assert_true(battle.threat()["counterable"])
	var hp0 := battle.hero.hp
	battle.on_clear(3, 2)
	assert_signal_emitted(battle, "countered")
	assert_false(e.next_is_heavy(), "the heavy hit was used up")
	step(battle.counter_window() + 0.3)  # Past the moment the hit would have landed.
	assert_eq(battle.hero.hp, hp0, "no damage")
	assert_signal_not_emitted(battle, "garbage_attack")


func test_no_counter_outside_the_window_or_for_a_plain_match() -> void:
	enter_fight()
	watch_signals(battle)
	var e := battle.enemy
	e.every = 4.0
	e.attacks = e.garbage_every - 1
	e.clock = 0.5
	battle.on_clear(4, 1)
	assert_signal_not_emitted(battle, "countered", "too early")
	e.clock = e.every - 0.3
	battle.on_clear(3, 1)
	assert_signal_not_emitted(battle, "countered", "a plain match is not enough")
	e.attacks = 0  # A normal attack can't be countered either.
	battle.on_clear(3, 2)
	assert_signal_not_emitted(battle, "countered", "only heavy hits")


func test_threat_reports_the_attack_clock() -> void:
	assert_false(battle.threat()["active"], "nothing to fear before the fight")
	enter_fight()
	var e := battle.enemy
	e.every = 4.0
	e.clock = 1.0
	var t := battle.threat()
	assert_true(t["active"])
	assert_almost_eq(t["frac"], 0.25, 0.001)
	assert_eq(t["heavy"], e.next_is_heavy())
	e.stagger = 1.0
	assert_true(battle.threat()["staggered"])


# Shake and knockback are only drawn: the same fight plays out the same way
# with reduce_motion on or off. (Hit-stop holds the battle in both.)
func test_impact_effects_do_not_change_the_fight() -> void:
	var results: Array = []
	for calm in [false, true]:
		seed(7)
		battle.start_stage(1, Hero.new())
		battle.active = true
		battle.reduce_motion = calm
		step(Battle.WALK_TIME + 0.05)
		for i in 6:
			battle.on_clear(3, 3)
			battle.feed(tiles(KIND.ATTACK, 3), 3)
			step(0.5)
		results.append([battle.hero.hp, battle.enemy.hp if battle.enemy else -1, battle.foe_index])
	assert_eq(results[0], results[1])


func test_big_moments_shake_the_strip_unless_motion_is_reduced() -> void:
	enter_fight()
	battle.on_clear(3, 3)
	assert_gt(battle.shake_amount(), 0.0, "a x3 chain shakes")
	battle.reduce_motion = true
	battle.on_clear(3, 3)
	step(1.0)
	battle.on_clear(3, 3)
	assert_eq(battle.shake_amount(), 0.0)


# Review F2: a stage that ends mid-shake must not leave the strip shaking.
func test_shake_and_hitstop_settle_after_the_battle_stops() -> void:
	enter_fight()
	battle.on_clear(3, 3)
	assert_gt(battle.shake_amount(), 0.0)
	battle.active = false
	for i in 120:
		battle._process(1.0 / 60.0)
	assert_eq(battle.shake_amount(), 0.0)
	assert_eq(battle._hitstop, 0.0)


# Review F3: hit-stop holds what moves on a hit, not just the idle bob.
func test_hitstop_holds_orbs_numbers_and_knockback() -> void:
	enter_fight()
	battle.feed(tiles(KIND.HEART, 1), 1)
	step(0.1)
	var e := battle.enemy
	e.break_pts = e.break_max - 1
	battle.on_clear(4, 1)
	var orb_t: float = battle._orbs[0]["t"]
	var knock := e.knock
	step(Battle.HITSTOP_BIG - 0.02)
	assert_eq(battle._orbs[0]["t"], orb_t, "the orb waits")
	assert_eq(e.knock, knock, "the foe holds its knocked-back pose")
	step(0.2)
	assert_gt(battle._orbs[0]["t"] if not battle._orbs.is_empty() else 1.0, orb_t, "then it goes")


# Review F4: the gauge refills only after a full stagger ends.
func test_no_gauge_gain_during_a_full_stagger() -> void:
	enter_fight()
	watch_signals(battle)
	var e := battle.enemy
	e.break_pts = e.break_max - 1
	battle.on_clear(3, 2)
	step(Battle.STAGGER_TIME - 0.3)
	battle.on_clear(3, 3)
	assert_eq(e.break_pts, 0)
	assert_signal_emit_count(battle, "broke", 1)
	assert_lt(e.stagger, 0.5, "the stagger was not extended")
	step(0.5 + Battle.HITSTOP_BIG + Battle.HITSTOP_SMALL)  # Hit-stops hold the clock.
	battle.on_clear(3, 2)
	assert_eq(e.break_pts, 2, "it fills again afterwards")


# Review F5: one clear that counters and breaks shows both words readably.
func test_counter_and_break_shouts_do_not_overlap() -> void:
	enter_fight()
	var e := battle.enemy
	e.every = 4.0
	e.attacks = e.garbage_every - 1
	e.clock = e.every - 0.3
	e.break_pts = e.break_max - 1
	battle.on_clear(3, 2)
	var shouts := battle.floats.items.filter(
		func(f: Dictionary) -> bool: return f["text"] in ["COUNTER!", "BREAK!"]
	)
	assert_eq(shouts.size(), 2)
	assert_gt(absf(shouts[0]["pos"].y - shouts[1]["pos"].y), 28.0, "stacked, not overlapping")


# Review F6: a counter's short stun is not a BREAK.
func test_threat_tells_a_counter_stun_from_a_break() -> void:
	enter_fight()
	var e := battle.enemy
	e.every = 4.0
	e.attacks = e.garbage_every - 1
	e.clock = e.every - 0.3
	battle.on_clear(3, 2)
	var t := battle.threat()
	assert_true(t["staggered"])
	assert_false(t["broken"])
	assert_eq(ThreatLine.label_for(t), "STAGGER")
	e.break_pts = e.break_max - 1
	battle.on_clear(3, 2)
	assert_true(battle.threat()["broken"])
	assert_eq(ThreatLine.label_for(battle.threat()), "BREAK")


func test_clears_outside_a_fight_do_nothing() -> void:
	watch_signals(battle)
	assert_eq(battle.phase, Battle.Phase.WALK)
	battle.on_clear(3, 3)
	assert_eq(battle.enemy.break_pts, 0, "not while it walks in")
	enter_fight()
	battle._hit_enemy(99999, Color.WHITE)
	assert_eq(battle.phase, Battle.Phase.DYING)
	battle.on_clear(3, 3)
	battle.foe_index = battle.foe_count() - 1
	battle.phase = Battle.Phase.DONE
	battle.on_clear(3, 3)
	assert_signal_not_emitted(battle, "broke")
	assert_eq(battle.shake_amount(), 0.0, "no shake once the foe is down (DYING, DONE)")


func test_bosses_take_more_to_break() -> void:
	for kind: String in Campaign.BOSS_KINDS:
		assert_gt(Campaign.ENEMIES[kind].get("break", 0), Enemy.BREAK_DEFAULT, kind)


# --- The combat panel's data ------------------------------------------------


func test_threat_gives_wall_seconds_to_the_hit() -> void:
	enter_fight()
	battle.speed = Campaign.GAME_SPEED
	battle.enemy.every = 4.0
	battle.enemy.clock = 1.5
	assert_almost_eq(battle.threat()["in"], 2.5 / Campaign.GAME_SPEED, 0.001)


func test_a_clear_is_logged_and_credited_as_its_orbs_land() -> void:
	enter_fight()
	var atk := battle.hero.atk  # The stars may level the hero up after.
	battle.feed(tiles(KIND.ATTACK, 3) + tiles(KIND.STAR, 3), 2)
	var e: Dictionary = battle.events.entries()[0]
	assert_eq(e["kinds"], {KIND.ATTACK: 3, KIND.STAR: 3})
	assert_eq(e["chain"], 2)
	assert_eq(e["dmg"], 0, "nothing until the orbs land")
	step(0.7)
	assert_eq(e["dmg"], atk * 2 * 3)
	assert_gt(e["exp"], 0)


func test_counters_breaks_and_heavy_hits_are_logged() -> void:
	enter_fight()
	var e := battle.enemy
	e.attacks = e.garbage_every - 1
	e.clock = e.every - 0.1
	battle.on_clear(4, 1)  # In the window: a counter.
	assert_string_contains(battle.events.entries()[0]["text"], "COUNTER")
	e.break_pts = e.break_max - 1
	battle.on_clear(4, 2)
	assert_string_contains(battle.events.entries()[0]["text"], "BREAK")
	e.stagger = 0.0
	e.broken = false
	e.attacks = e.garbage_every - 1
	e.every = 0.5
	e.clock = 0.49
	step(0.3)  # Past the Break's hit-stop.
	assert_string_contains(battle.events.entries()[0]["text"], "HEAVY")


func test_a_new_stage_starts_with_an_empty_log() -> void:
	battle.events.add("old")
	battle.start_stage(2, Hero.new())
	assert_true(battle.events.entries().is_empty())


# Review 1b F2: a clear whose orbs landed and did nothing read "..." (still
# flying) for good.
func test_a_clear_that_does_nothing_says_so_once_its_orbs_land() -> void:
	enter_fight()
	battle.feed(tiles(KIND.HEART, 3), 1)  # Full HP: no heal.
	assert_eq(CombatFeed.describe(battle.events.entries()[0]), "...")
	step(0.8)
	assert_eq(CombatFeed.describe(battle.events.entries()[0]), "no effect")


# Review 1b F5: a killing blow credited its whole damage, not the HP left.
func test_a_killing_blow_credits_only_the_hp_it_took() -> void:
	enter_fight()
	battle.enemy.hp = 3
	battle.feed(tiles(KIND.ATTACK, 3), 3)
	step(0.8)
	assert_eq(battle.events.entries()[0]["dmg"], 3)


# Review 1b F4 + R2: one clear setting off several skills piled words up
# over the side panel. Words from the same moment share one line over the
# member, and a later line replaces it.
func test_skill_words_share_one_line_and_stay_in_the_strip() -> void:
	enter_fight()
	battle._apply_effects([{"say": "A"}, {"say": "B"}], 0, 0)
	battle._apply_effects([{"say": "C"}], 0, 0)  # Same frame, e.g. Reflect then feed.
	var says := battle.floats.items.filter(func(f: Dictionary) -> bool: return f["key"] == "say0")
	assert_eq(says.size(), 1)
	assert_eq(says[0]["text"], "A · B · C")
	step(0.5)
	battle._apply_effects([{"say": "D"}], 0, 0)  # Later: replaces the old line.
	says = battle.floats.items.filter(func(f: Dictionary) -> bool: return f["key"] == "say0")
	assert_eq(says.size(), 1)
	assert_eq(says[0]["text"], "D")


# Review 1b R1/R2: floats rose out of the strip, over the combat panel and
# the Help panel. Every kind of float, over its whole life, stays inside.
func test_no_float_ever_rises_out_of_the_strip() -> void:
	enter_fight()
	crits_always()
	battle.enemy.hp = 99999
	battle.enemy.max_hp = 3000
	battle._strike(800, Color.RED, 0)
	battle._hit_enemy(900, Color.GREEN)
	battle._shout("BREAK!", Color.WHITE)
	battle._shout("COUNTER!", Color.WHITE)
	battle._say("TAUNT · RAGE ×3", 0)
	battle._gain_exp(battle.party[0].hero.exp_to_next(), 0)
	var font := ThemeDB.fallback_font
	for f: Dictionary in battle.floats.items:
		for t: float in [f["t"], 0.5, 0.01]:
			var g := f.duplicate()
			g["t"] = t
			var size: int = maxi(Floats.MIN_SIZE, g["size"])
			var top := BattleView.float_pos(g).y - font.get_ascent(size)
			assert_gte(top, 0.0, "%s at t %.2f" % [g["text"], t])


## The Knight crits every strike: Cleave, Rage up, dice that always win.
func crits_always() -> void:
	var m := battle.party[0]
	m.hero.skills[&"rage"] = true
	m.hero.skills[&"cleave"] = true
	m.buffs.add(&"rage", Skills.RAGE_CAP, 10.0, 3)
	var d := FixedDice.new()
	d.value = 0.0
	battle.dice = d


# Review 1b F7 + R3: a Fury (now crit) strike's number sat on top of the
# other damage number. Their drawn boxes don't touch.
func test_crit_numbers_float_apart_from_other_damage() -> void:
	enter_fight()
	battle.enemy.hp = 99999
	crits_always()
	battle._strike(300, Color.RED, 0)
	battle._hit_enemy(40, Color.GREEN)
	var boxes := {}
	var font := ThemeDB.fallback_font
	for f: Dictionary in battle.floats.items:
		var size: int = maxi(Floats.MIN_SIZE, f["size"])
		var w := font.get_string_size(f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		var p := BattleView.float_pos(f)
		boxes[f["key"]] = Rect2(p.x - w / 2, p.y - size, w, size)
	assert_true(boxes.has("crit") and boxes.has("dmg"), str(boxes.keys()))
	if boxes.has("crit") and boxes.has("dmg"):
		assert_false(boxes["crit"].intersects(boxes["dmg"]), str(boxes))


func test_a_crit_says_so_and_doubles_the_hit() -> void:
	enter_fight()
	battle.enemy.hp = 99999
	crits_always()
	battle._strike(10, Color.RED, 0)
	var texts := battle.floats.items.map(func(f: Dictionary) -> String: return f["text"])
	var raged := roundi(10 * Kit.rage_mult(battle.party[0]))
	assert_has(texts, "%d CRIT" % roundi(raged * Skills.CRIT_MULT))


## The drawn box of float `f` (its full text, centred, ascent-high).
func float_box(f: Dictionary) -> Rect2:
	var font := ThemeDB.fallback_font
	var size: int = maxi(Floats.MIN_SIZE, f["size"])
	var w := font.get_string_size(f["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := BattleView.float_pos(f)
	return Rect2(p.x - w / 2, p.y - font.get_ascent(size), w, font.get_height(size))


func assert_floats_apart(label: String) -> void:
	var fs := battle.floats.items
	for i in fs.size():
		for j in range(i + 1, fs.size()):
			var a := float_box(fs[i])
			var b := float_box(fs[j])
			assert_false(a.intersects(b), "%s: %s over %s" % [label, fs[i]["text"], fs[j]["text"]])


# Review 1b round 2 F1: LV UP and the skill words pinned to the same spot.
func test_a_level_up_joins_the_skill_word_line() -> void:
	enter_fight()
	battle.party[0].hero.skills[&"rage"] = true
	battle.enemy.hp = 1
	var h := battle.party[0].hero
	h.add_exp(h.exp_to_next() - 1)
	battle.feed(tiles(KIND.ATTACK, 3), 1)
	step(0.2)
	battle._gain_exp(5, 0)
	assert_floats_apart("level up after a Rage clear")
	var says := battle.floats.items.filter(func(f: Dictionary) -> bool: return f["key"] == "say0")
	assert_eq(says.size(), 1)


# Review 1b round 2 F3: the joining window slid, so quick clears grew one
# line without end, cut off at the 200-px draw box.
func test_skill_words_join_only_within_the_first_words_moment() -> void:
	enter_fight()
	for i in 4:
		battle._say("WORD%d" % (i + 1), 0)
		step(0.25)
	var says := battle.floats.items.filter(func(f: Dictionary) -> bool: return f["key"] == "say0")
	assert_eq(says.size(), 1)
	assert_eq(says[0]["text"].count("WORD"), 2, "a new line starts every 0.3 s: " + says[0]["text"])


# Review 1b round 2 F4: the Fury (now crit) number's spot was the WEAK! tag's.
func test_crit_numbers_clear_the_weak_tag() -> void:
	enter_fight()
	battle.enemy.hp = 99999
	battle.enemy.weak = KIND.ATTACK
	crits_always()
	battle.feed(tiles(KIND.ATTACK, 3) + tiles(KIND.SPECIAL, 3), 1)
	for i in 50:
		battle.step(1.0 / 60.0)
		assert_floats_apart("frame %d" % i)


# Review 1b round 2 F2: in the dual party, LV UP sat on the member's name.
func test_a_members_name_gives_way_to_its_skill_line() -> void:
	var m := battle.party[0]
	m.label = "KNIGHT"
	assert_true(BattleView.shows_label(battle, 0))
	battle._say("LV UP!", 0)
	assert_false(BattleView.shows_label(battle, 0), "the line takes the name's place")
	step(1.1)
	assert_true(BattleView.shows_label(battle, 0))


# --- Mecha ----------------------------------------------------------------


func start_mecha() -> PartyMember:
	battle.start_stage(1, Hero.create(Classes.MECHA))
	enter_fight()
	battle.enemy.hp = 99999
	battle.enemy.max_hp = 99999
	return battle.party[0]


func test_mecha_sword_orbs_strike_and_charge() -> void:
	var m := start_mecha()
	battle.feed(tiles(KIND.ATTACK, 3), 1)
	step(0.8)
	var dmg := 3 * m.hero.atk
	assert_eq(battle.enemy.hp, 99999 - dmg, "they strike as usual")
	var orbs := 3 * m.charge_per_orb(1)
	assert_between(m.charge, orbs, orbs + 5, "plus a little on its own")
	var said := CombatFeed.describe(battle.events.entries()[0])
	assert_eq(said, "%d dmg · +%d charge" % [dmg, orbs])


func test_mecha_fires_once_a_chains_orbs_have_landed() -> void:
	var m := start_mecha()
	m.add_charge(10)
	battle.feed(tiles(KIND.ATTACK, 3), 2)  # This chain's swords charge it first.
	step(0.8)
	var charge := mini(10 + 3 * m.charge_per_orb(2), m.charge_cap())
	var shot := roundi(charge * Classes.cannon_mult(2))
	var strikes := 3 * m.hero.atk * 2
	assert_eq(battle.enemy.hp, 99999 - strikes - shot)
	assert_lte(m.charge, 2, "emptied (then a little on its own)")
	var e: Dictionary = battle.events.entries()[0]
	assert_eq(e["dmg"], strikes + shot, "credited to the chain")
	assert_has(e["words"], "CANNON!")


func test_mecha_never_swings() -> void:
	var m := start_mecha()
	m.auto_t = 0.0
	step(5.0)
	assert_eq(battle.enemy.hp, 99999)
	assert_eq(m.swings, 0)


func test_reactor_lets_frost_orbs_charge_too() -> void:
	var m := start_mecha()
	m.hero.skills[&"reactor"] = true
	battle.feed(tiles(KIND.DEFENSE, 3), 1)
	step(0.8)
	assert_between(m.charge, 3 * m.charge_per_orb(1), 3 * m.charge_per_orb(1) + 5)


func cannon_shots() -> int:
	var shots := 0
	for e: Dictionary in battle.events.entries():
		if "CANNON!" in e["words"]:
			shots += 1
	return shots


# Review mecha F1: the fill check ran at the clear, so two quick sword
# matches both fired. Now a full Charge fires by itself, once.
func test_a_full_charge_fires_by_itself_once() -> void:
	var m := start_mecha()
	m.add_charge(m.charge_cap() - m.charge_per_orb(1))
	battle.feed(tiles(KIND.ATTACK, 3), 1)
	step(0.2)
	battle.feed(tiles(KIND.ATTACK, 3), 1)
	step(1.0)
	var fired := battle.events.entries().filter(
		func(e: Dictionary) -> bool: return e["text"] == "FULL CHARGE"
	)
	assert_eq(fired.size(), 1)
	assert_has(fired[0]["words"], "CANNON!")
	assert_gt(m.charge, 0, "the second match's swords wait for the next shot")


# Review mecha F1: a Charge filled by Reactor frost didn't fire.
func test_a_charge_filled_by_reactor_frost_fires() -> void:
	var m := start_mecha()
	m.hero.skills[&"reactor"] = true
	battle.feed(tiles(KIND.ATTACK, 3) + tiles(KIND.DEFENSE, 3), 1)
	m.add_charge(m.charge_cap() - 6 * m.charge_per_orb(1))  # Their orbs fill it.
	step(1.0)
	assert_eq(cannon_shots(), 1)
	assert_lt(m.charge, m.charge_cap() / 4)


# Review mecha F2: a foe falling mid-shot drops the shot and keeps the Charge.
func test_a_shot_waiting_on_a_fallen_foe_keeps_the_charge() -> void:
	var m := start_mecha()
	m.add_charge(20)
	battle.enemy.hp = 1
	battle.feed(tiles(KIND.ATTACK, 3), 2)
	step(1.0)
	assert_eq(cannon_shots(), 0)
	assert_gt(m.charge, 0)


# Review mecha F3: swords banked Charge on a foe that couldn't be hit, while
# Reactor frost didn't. Neither charges then.
func test_no_charge_from_orbs_that_hit_nothing() -> void:
	var m := start_mecha()
	m.hero.skills[&"reactor"] = true
	battle.enemy.hp = 0
	battle.phase = Battle.Phase.DYING
	battle._phase_t = -5.0
	battle.feed(tiles(KIND.ATTACK, 3) + tiles(KIND.DEFENSE, 3), 1)
	step(1.0)
	assert_eq(m.charge, 0)


func test_plating_cuts_a_real_hit() -> void:
	var m := start_mecha()
	m.hero.skills[&"plating"] = true
	m.buffs.add(&"plating", 3, 5.0, 2)
	var hp := m.hero.hp
	battle._hurt_hero(100, 0)
	assert_eq(hp - m.hero.hp, roundi(100 * (1.0 - 2 * Skills.PLATING_PER_STACK)))


# Review mecha round 1 F1/F2: with the board's staggered landings, an early
# orb of a chain filled the Charge and it fired at ×1.5, leaving the chain's
# own shot nearly empty. The chain fires it all.
func test_a_chain_in_flight_keeps_the_charge_for_its_own_shot() -> void:
	var m := start_mecha()
	m.add_charge(m.charge_cap() - m.charge_per_orb(2))  # The first orb fills it.
	var staggered := []
	for i in 6:
		var kind := KIND.ATTACK if i < 3 else KIND.HEART
		staggered.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.1 * i})
	battle.feed(staggered, 2)
	step(2.0)
	var full := battle.events.entries().filter(
		func(e: Dictionary) -> bool: return e["text"] == "FULL CHARGE"
	)
	assert_eq(full.size(), 0, "the chain's shot, not a FULL CHARGE one")
	assert_eq(cannon_shots(), 1)


# Drive look: each Shield orb said its running total, so the line read
# "SHIELD 12 · SHIELD 24 · SHIELD 36". The newest count replaces the older.
func test_a_newer_count_of_a_word_replaces_the_older_one() -> void:
	assert_eq(Floats.join_words("SHIELD 12", "SHIELD 24"), "SHIELD 24")
	assert_eq(Floats.join_words("RAGE ×1 · SHIELD 12", "SHIELD 24"), "RAGE ×1 · SHIELD 24")
	assert_eq(Floats.join_words("RAGE ×1", "TAUNT"), "RAGE ×1 · TAUNT")
	assert_eq(Floats.join_words("RAGE ×1 · TAUNT", "RAGE ×2 · ZEAL"), "RAGE ×2 · TAUNT · ZEAL")
	enter_fight()
	battle._say("SHIELD 12", 0)
	battle._say("SHIELD 24", 0)
	var says := battle.floats.items.filter(func(f: Dictionary) -> bool: return f["key"] == "say0")
	assert_eq(says[0]["text"], "SHIELD 24")


func test_a_raging_strike_hits_harder_without_saying_crit() -> void:
	enter_fight()
	battle.enemy.hp = 99999
	battle.party[0].hero.skills[&"rage"] = true
	battle.party[0].buffs.add(&"rage", Skills.RAGE_CAP, 10.0, 2)
	var hp0 := battle.enemy.hp
	battle._strike(10, Color.RED, 0)
	assert_eq(hp0 - battle.enemy.hp, roundi(10 * (1.0 + 2 * Skills.RAGE_DAMAGE_PER_STACK)))
	var texts := battle.floats.items.map(func(f: Dictionary) -> String: return f["text"])
	assert_false(str(texts).contains("CRIT"), str(texts))


# Phase 3 review F6: a heavy hit whose Fortify reflection killed the foe
# still dropped its garbage.
func test_a_foe_killed_by_its_own_reflected_hit_drops_no_garbage() -> void:
	battle.start_stage(1, Hero.create(Classes.KNIGHT))
	enter_fight()
	var m := battle.party[0]
	m.hero.skills[&"fortify"] = true
	m.buffs.add(&"fortify", Skills.FORTIFY_CAP, 10.0, 5)
	battle.enemy.hp = 1
	battle.enemy.garbage_every = 1  # Every hit is heavy.
	watch_signals(battle)
	battle.enemy.every = 1.0
	battle.enemy.clock = 0.999
	battle.step(1.0 / 60.0)
	assert_signal_emitted(battle, "enemy_defeated")
	assert_signal_not_emitted(battle, "garbage_attack")
