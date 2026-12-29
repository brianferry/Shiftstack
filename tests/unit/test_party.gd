# gdlint: disable=max-public-methods
extends GutTest
## Battle with a party (Dual Mode) and the game-speed setting: the dual
## layout, the foe's aim by aggro (and where each source of aggro goes),
## per-member threat lines and counters, garbage routing, foe scaling, and
## which clocks the speed changes.

const KIND := StackBoard.Kind

var battle: Battle
var knight: Hero
var mage: Hero


func before_each() -> void:
	battle = Battle.new()
	add_child_autofree(battle)
	battle.set_process(false)
	knight = Hero.at_level(6, Classes.KNIGHT)
	mage = Hero.at_level(6, Classes.MAGE)
	battle.start_stage(3, knight, mage)
	battle.active = true


## Walks the boss in, then stops every clock so a test controls each hit.
func enter_fight() -> void:
	step(Battle.WALK_TIME + 0.05)
	assert_eq(battle.phase, Battle.Phase.FIGHT)
	for m in battle.party:
		m.auto_t = 1000.0
	battle.enemy.every = 10.0
	battle.enemy.clock = 0.0


func step(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		battle.step(1.0 / 60.0)


## Lets the boss land its next attack.
func next_attack() -> void:
	battle.enemy.clock = battle.enemy.every - 0.001
	battle.step(1.0 / 60.0)


func tiles(kind: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	return out


# --- Party data ---------------------------------------------------------------


func test_a_dual_party_stands_either_side_of_the_foe() -> void:
	assert_eq(battle.party.size(), 2)
	assert_eq(battle.hero, knight, "hero is the first member")
	assert_eq([battle.party[0].x, battle.party[1].x], Battle.DUAL_X)
	assert_eq([battle.party[0].facing, battle.party[1].facing], [1.0, -1.0], "both face the foe")
	assert_eq([battle.party[0].label, battle.party[1].label], ["KNIGHT", "MAGE"])
	assert_eq(battle.enemy.x, Battle.DUAL_FOE_X, "it fades in where it stands")
	assert_eq(battle.foe_count(), Campaign.STAGES[2]["foes"].size(), "the stage's own foes")


func test_foe_mult_scales_the_stages_foes() -> void:
	var hp0 := battle.enemy.max_hp
	var dmg0 := battle.enemy.dmg
	var every0 := battle.enemy.every
	battle.foe_mult = {"hp": 2.0, "dmg": 1.5, "every": 0.5}
	battle.start_stage(3, knight, mage)
	assert_almost_eq(battle.enemy.max_hp, hp0 * 2, 1)
	assert_almost_eq(battle.enemy.dmg, roundi(dmg0 * 1.5), 1)
	assert_almost_eq(battle.enemy.every, every0 * 0.5, 0.001)


# --- Aggro, aim and garbage ---------------------------------------------------


# D-016: the foe hits whoever has the most aggro, not each member in turn.
func test_the_foe_keeps_hitting_its_target_until_aggro_moves() -> void:
	enter_fight()
	battle.enemy.garbage_every = 100  # Plain hits only.
	var m0 := mage.hp
	next_attack()
	next_attack()
	assert_eq(mage.hp, m0, "both hits on the Knight, who holds it on a tie")
	battle.aggro.points[1] = 50.0
	battle.step(1.0 / 60.0)  # Before the wind-up, the foe turns.
	var k0 := knight.hp
	next_attack()
	assert_lt(mage.hp, m0, "then the Mage, who has more aggro")
	assert_eq(knight.hp, k0)


func test_heavy_hits_and_their_garbage_go_to_the_target() -> void:
	enter_fight()
	battle.enemy.garbage_every = 2
	battle.aggro.points[1] = 50.0
	battle.enemy.target = 1
	watch_signals(battle)
	for i in 4:  # Two heavy hits.
		knight.hp = knight.max_hp
		mage.hp = mage.max_hp
		next_attack()
	var slots := []
	for params: Array in get_signal_parameters_all(battle, "garbage_attack"):
		slots.append(params[1])
	assert_eq(slots, [1, 1], "no turns: the Mage holds the foe")


func test_a_member_who_pulls_aggro_becomes_the_target() -> void:
	enter_fight()
	battle.feed(tiles(KIND.ATTACK, 3), 1, 1)  # The Mage strikes.
	step(1.0)
	assert_gt(battle.aggro.points[1], 0.0, "damage built the Mage's aggro")
	assert_eq(battle.enemy.target, 1, "the foe turned to the Mage")


func test_the_target_locks_once_the_hit_winds_up() -> void:
	enter_fight()
	battle.enemy.garbage_every = 100  # Plain hits only.
	battle.enemy.clock = battle.enemy.every - Battle.COUNTER_WINDOW + 0.1
	battle.aggro.points[1] = 50.0
	battle.step(1.0 / 60.0)
	assert_eq(battle.enemy.target, 0, "the wind-up keeps its aim: the threat line stays true")
	next_attack()
	assert_eq(battle.enemy.target, 1, "the next one turns")


# Phase 2 review F3: a heavy hit (and its garbage) could change boards a
# second before it landed.
func test_a_heavy_hits_aim_locks_from_the_last_hit() -> void:
	enter_fight()
	battle.enemy.garbage_every = 2
	battle.enemy.attacks = 1  # The next hit is heavy.
	battle.enemy.clock = 0.0
	battle.aggro.points[1] = 50.0
	battle.step(1.0 / 60.0)
	assert_eq(battle.enemy.target, 0, "decided when the last hit landed")
	next_attack()
	assert_eq(battle.enemy.target, 1, "the next hit turns")


# Phase 2 review F5: a close race flipped the target on nearly every orb.
func test_taking_the_foe_needs_a_clear_lead() -> void:
	enter_fight()
	battle.enemy.garbage_every = 100
	battle.aggro.points = [100.0, 110.0] as Array[float]
	battle.step(1.0 / 60.0)
	assert_eq(battle.enemy.target, 0, "10% more isn't enough")
	battle.aggro.points[1] = 111.0
	battle.step(1.0 / 60.0)
	assert_eq(battle.enemy.target, 1, "more than 10% takes it")


func test_only_the_target_is_due_even_for_a_heavy_hit() -> void:
	enter_fight()
	battle.enemy.garbage_every = 2
	battle.enemy.attacks = 1  # The next hit, at the Knight, is heavy.
	assert_eq(battle.attacks_until(0), 1)
	assert_eq(battle.attacks_until(1), FoeAim.NOT_DUE)
	assert_true(battle.threat(0)["heavy"])
	assert_false(battle.threat(1)["heavy"], "no HEAVY on a line the foe isn't after")


## GUT has no "all parameters" helper; collect them by emission index.
func get_signal_parameters_all(obj: Object, sig: String) -> Array:
	var out := []
	for i in get_signal_emit_count(obj, sig):
		out.append(get_signal_parameters(obj, sig, i))
	return out


func test_garbage_carries_the_targets_slot() -> void:
	enter_fight()
	watch_signals(battle)
	battle.enemy.attacks = battle.enemy.garbage_every - 1  # Next hit is heavy.
	battle.enemy.target = 1
	next_attack()
	assert_signal_emitted_with_parameters(battle, "garbage_attack", [battle.enemy.garbage_w, 1])


func test_either_member_falling_defeats_the_party() -> void:
	enter_fight()
	watch_signals(battle)
	battle.enemy.target = 1
	mage.hp = 1
	next_attack()
	assert_signal_emitted(battle, "hero_defeated")
	assert_gt(knight.hp, 0, "the Knight was fine")


# --- Threat lines and counters ------------------------------------------------


func test_threat_lines_show_each_members_turn() -> void:
	enter_fight()
	battle.enemy.clock = 5.0  # Halfway to the next hit, which is the Knight's.
	var a := battle.threat(0)
	var b := battle.threat(1)
	assert_true(a["targeted"])
	assert_false(b["targeted"])
	assert_almost_eq(a["frac"], 0.5, 0.001, "halfway to its hit")
	assert_almost_eq(b["frac"], 0.0, 0.001, "the foe isn't after the Mage")
	assert_eq(ThreatLine.label_for(a), "NEXT")
	assert_eq(ThreatLine.label_for(b), "")
	battle.enemy.clock = 0.0
	assert_almost_eq(battle.threat(0)["frac"], 0.0, 0.001, "empty right after a hit")


func test_single_hero_threat_is_the_attack_clock() -> void:
	var solo := Battle.new()
	add_child_autofree(solo)
	solo.set_process(false)
	solo.start_stage(1, Hero.new())
	solo.active = true
	for i in roundi((Battle.WALK_TIME + 0.05) * 60.0):
		solo.step(1.0 / 60.0)
	solo.enemy.clock = solo.enemy.every * 0.4
	var t := solo.threat()
	assert_almost_eq(t["frac"], 0.4, 0.001)
	assert_eq(t["heavy"], solo.enemy.next_is_heavy())
	assert_eq(ThreatLine.label_for(t), "" if not t["heavy"] else "! HEAVY", "no NEXT alone")


func test_a_taunt_makes_the_partner_due_next() -> void:
	enter_fight()
	battle.party[1].buffs.add(&"taunt", 1, Skills.LONG_TIME)
	assert_eq(battle.attacks_until(1), 1, "the taunter takes the next hit")
	assert_eq(battle.attacks_until(0), 2, "the target the one after")


func test_only_the_targeted_board_can_counter() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	watch_signals(battle)
	battle.enemy.attacks = battle.enemy.garbage_every - 1  # Heavy, at the Knight.
	battle.enemy.clock = battle.enemy.every - 0.5
	assert_true(battle.threat(0)["counterable"])
	assert_false(battle.threat(1)["counterable"])
	battle.on_clear(4, 1, 1)  # The Mage's board clears a 4-combo.
	assert_signal_not_emitted(battle, "countered")
	battle.on_clear(4, 1, 0)  # The Knight's board does.
	assert_signal_emitted(battle, "countered")
	assert_eq(battle.enemy.target, 0, "with no more aggro elsewhere, the Knight keeps it")


func test_both_boards_fill_the_shared_break_gauge() -> void:
	enter_fight()
	battle.on_clear(3, 2, 0)
	var after_knight := battle.enemy.break_pts
	battle.on_clear(3, 2, 1)
	assert_gt(after_knight, 0)
	assert_eq(battle.enemy.break_pts, after_knight * 2)


# --- Per-member effects -------------------------------------------------------


func test_orbs_act_for_the_member_whose_board_cleared() -> void:
	enter_fight()
	knight.hp = 10
	mage.hp = 10
	battle.feed(tiles(KIND.HEART, 2), 1, 1)
	step(0.7)
	assert_eq(knight.hp, 10, "the Knight's HP is untouched")
	assert_gt(mage.hp, 10, "hearts from the right board heal the Mage")
	var hp0 := battle.enemy.hp
	battle.enemy.weak = KIND.STAR  # No weakness bonus here.
	battle.feed(tiles(KIND.SPECIAL, 1), 1, 1)
	step(0.7)
	assert_eq(hp0 - battle.enemy.hp, roundi(mage.mag * Kit.FREEZE_MULT), "the Mage's own Freeze")


# --- Speed --------------------------------------------------------------------


func test_speed_runs_the_foes_clock_and_orbs_faster() -> void:
	enter_fight()
	battle.speed = 1.25
	battle.enemy.clock = 0.0
	step(1.0)
	assert_almost_eq(battle.enemy.clock, 1.25, 0.02, "the attack clock")
	var hp0 := battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 1), 1)
	step(Battle.ORB_FLIGHT / 1.25 + 0.03)
	assert_lt(battle.enemy.hp, hp0, "the orb landed sooner")


func test_speed_leaves_the_heroes_own_swings_alone() -> void:
	enter_fight()
	battle.speed = 1.25
	battle.party[0].auto_t = 1.0
	step(0.9)
	assert_almost_eq(battle.party[0].auto_t, 0.1, 0.02, "the swing timer runs on wall time")


# --- Dual skills -----------------------------------------------------------------


func test_taunt_takes_the_hit_and_its_garbage_off_the_partner() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	knight.skills[&"taunt"] = true
	battle.feed(tiles(KIND.DEFENSE, 3), 1, 0)
	assert_true(battle.party[0].buffs.has(&"taunt"), "a shield match taunted")
	battle.party[0].buffs.remove(&"ward")  # Let the hit land in full.
	watch_signals(battle)
	battle.enemy.attacks = battle.enemy.garbage_every - 1  # Next hit is heavy...
	battle.enemy.target = 1  # ...and at the Mage.
	var mage_hp := mage.hp
	next_attack()
	assert_eq(mage.hp, mage_hp, "the Mage was spared")
	assert_lt(knight.hp, knight.max_hp, "the Knight took it")
	assert_signal_emitted_with_parameters(battle, "garbage_attack", [battle.enemy.garbage_w, 0])
	assert_false(battle.party[0].buffs.has(&"taunt"), "and was spent")


# Phase 3 review F2: Taunt redirected the hit only as it landed, so the
# threat lines, the counter and the target names all pointed at the partner.
func test_a_taunt_shows_on_the_threat_lines_and_its_counter() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	battle.enemy.attacks = 2  # The next hit is heavy...
	battle.enemy.target = 1  # ...and aimed at the Mage.
	battle.party[0].buffs.add(&"taunt", 1, Skills.LONG_TIME)
	battle.enemy.clock = battle.enemy.every - 0.2
	assert_eq(battle.aimed_at(), 0, "the Knight takes it")
	var k := battle.threat(0)
	var m := battle.threat(1)
	assert_true(k["targeted"] and k["heavy"] and k["counterable"], str(k))
	assert_false(m["targeted"] or m["counterable"], str(m))
	battle.on_clear(4, 1, 0)  # The Knight counters the hit it drew.
	assert_false(battle.party[0].buffs.has(&"taunt"), "the counter spent the Taunt")
	assert_eq(battle.aimed_at(), battle.enemy.target, "no Taunt left to redirect")


func test_taunt_on_the_knights_own_turn_waits() -> void:
	enter_fight()
	battle.party[0].buffs.add(&"taunt", 1, Skills.LONG_TIME)
	battle.enemy.target = 0
	next_attack()
	assert_true(battle.party[0].buffs.has(&"taunt"), "kept for a hit aimed at the partner")


# Re-review R1 F1: a Taunt held on the Knight's own turn waits, so the Mage's
# line must not show a hit coming (or its HEAVY).
func test_a_taunt_held_by_the_target_leaves_the_partner_not_due() -> void:
	for every in [2, 3]:
		enter_fight()
		knight.max_hp = 100000
		knight.hp = 100000
		mage.max_hp = 100000
		mage.hp = 100000
		battle.enemy.hp = 1000000
		battle.enemy.garbage_every = every
		battle.enemy.attacks = 0
		battle.enemy.target = 0
		battle.party[0].buffs.add(&"taunt", 1, Skills.LONG_TIME)
		assert_eq(battle.attacks_until(1), FoeAim.NOT_DUE)
		assert_false(battle.threat(1)["heavy"], "every %d" % every)
		var before := mage.hp
		for i in 4:
			next_attack()
			for m: PartyMember in battle.party:
				m.buffs.remove(&"ward")
		assert_eq(mage.hp, before, "every %d: the Mage was never hit" % every)


## Steps until every orb in flight has landed.
func land_orbs() -> void:
	for i in 600:
		if battle.orbs_in_flight() == 0:
			return
		battle.step(1.0 / 60.0)


## The foe's clock after `secs` of fighting from empty, with no stall.
func clock_after(secs: float) -> float:
	battle.enemy.frost = 0.0
	battle.enemy.stagger = 0.0
	battle.enemy.clock = 0.0
	step(secs)
	return battle.enemy.clock


func test_frostbind_slows_the_foes_clock_and_its_countdown_says_so() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	mage.skills[&"frostbind"] = true
	var plain := clock_after(0.5)
	var plain_in: float = battle.threat(battle.aimed_at())["in"]
	battle.feed(tiles(KIND.SPECIAL, 3), 1, 1)
	assert_eq(battle.enemy.buffs.stacks(&"frostbind"), 1)
	land_orbs()  # The freeze orbs land (and stall it).
	var slowed := clock_after(0.5)
	var rate := 1.0 - Skills.FROSTBIND_SLOW
	assert_almost_eq(slowed, plain * rate, 0.001)
	battle.enemy.clock = plain
	var slowed_in: float = battle.threat(battle.aimed_at())["in"]
	# Slowed while Frostbind lasts, then at full speed (review F2).
	var wait := plain_in * battle.speed
	var left := battle.enemy.buffs.left(&"frostbind")
	var want := left + (wait - left * battle.speed * rate) / battle.speed
	assert_gt(slowed_in, plain_in, "the countdown stretches")
	assert_almost_eq(slowed_in, want, 0.01, "but only while Frostbind lasts")


func test_triage_hearts_heal_the_partner_lower_on_hp() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"triage"] = true
	battle.start_stage(3, healer, knight)
	enter_fight()
	healer.hp = healer.max_hp - 5
	knight.hp = roundi(knight.max_hp * 0.5)
	var before := knight.hp
	battle.feed(tiles(KIND.HEART, 1), 1, 0)
	step(0.7)
	assert_eq(healer.hp, healer.max_hp - 5, "not the Healer, who has more")
	var plain := roundi(Battle.HEAL_PER_TILE * Classes.HEALER_HEAL_MULT)
	assert_eq(knight.hp - before, plain, "the Knight, not low yet: no bonus")


# Phase 2 review F6: each source of aggro goes to the member who made it.
func test_a_heal_on_the_partner_builds_the_healers_aggro() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"triage"] = true
	battle.start_stage(3, healer, knight)
	enter_fight()
	healer.hp = healer.max_hp - 1  # Not full, so the heart heals and doesn't smite.
	knight.hp = 10
	battle.feed(tiles(KIND.HEART, 1), 1, 0)
	step(0.7)
	var healed := knight.hp - 10
	assert_gt(healed, 0)
	assert_almost_eq(battle.aggro.points[0], healed * Aggro.PER_HEAL, 0.001, "the Healer's")
	assert_eq(battle.aggro.points[1], 0.0, "none for the one healed")


func test_a_knights_shield_orbs_build_tank_aggro() -> void:
	enter_fight()
	battle.feed(tiles(KIND.DEFENSE, 2), 1, 0)
	battle.feed(tiles(KIND.DEFENSE, 2), 1, 1)
	step(0.7)
	assert_eq(battle.aggro.points[0], 2 * Aggro.PER_GUARD)
	assert_eq(battle.aggro.points[1], 0.0, "a Mage's Potion isn't a tank's guard")


func test_poison_ticks_build_the_poisoners_aggro() -> void:
	var rogue := Hero.at_level(6, Classes.ROGUE)
	battle.start_stage(3, knight, rogue)
	enter_fight()
	battle.feed(tiles(KIND.SPECIAL, 1), 1, 1)
	step(0.7)
	assert_gt(battle.enemy.poison, 0.0)
	var after_orb := battle.aggro.points[1]
	step(3.0)
	assert_gt(battle.aggro.points[1], after_orb, "the ticks build the Rogue's aggro")
	assert_eq(battle.aggro.points[0], 0.0)


# Phase 2 re-review F2: swings, smites, bursts and crits, each to its maker.
func test_a_swing_builds_the_swingers_aggro() -> void:
	enter_fight()
	battle.party[1].auto_t = 0.01
	step(0.1)
	assert_gt(battle.aggro.points[1], 0.0, "the Mage's swing")
	assert_eq(battle.aggro.points[0], 0.0)


func test_a_smite_builds_the_healers_aggro() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	battle.start_stage(3, knight, healer)
	enter_fight()
	healer.hp = healer.max_hp  # At full HP a heart smites.
	battle.feed(tiles(KIND.HEART, 1), 1, 1)
	step(0.7)
	assert_gt(battle.aggro.points[1], 0.0, "the Healer's smite")
	assert_eq(battle.aggro.points[0], 0.0)


func test_a_burst_builds_its_makers_aggro() -> void:
	enter_fight()
	battle._apply_effects([{"burst": 20, "kind": KIND.SPECIAL}] as Array[Dictionary], 1)
	assert_eq(battle.aggro.points[1], 20.0, "the Mage's burst")
	assert_eq(battle.aggro.points[0], 0.0)


func test_a_crit_builds_the_strikers_aggro() -> void:
	enter_fight()
	var dice := FixedDice.new()
	dice.value = 0.0  # Every roll crits.
	battle.dice = dice
	knight.skills[&"cleave"] = true
	battle.party[0].buffs.add(&"rage", 1, Skills.LONG_TIME)
	battle.feed(tiles(KIND.ATTACK, 1), 1, 0)
	step(0.7)
	assert_gt(battle.aggro.points[0], 0.0, "the Knight's crit")
	assert_eq(battle.aggro.points[1], 0.0)


func test_a_hit_sent_back_builds_the_hurt_heros_aggro() -> void:
	enter_fight()
	battle.enemy.garbage_every = 100
	knight.skills[&"fortify"] = true
	battle.party[0].buffs.add(&"fortify", Skills.FORTIFY_CAP, Skills.LONG_TIME)
	next_attack()
	assert_gt(battle.aggro.points[0], 0.0, "Fortify's sendback")


func test_each_foe_starts_with_no_aggro() -> void:
	enter_fight()
	battle.aggro.points = [40.0, 80.0] as Array[float]
	battle.enemy.hp = 1
	battle.on_clear(3, 1, 0)
	battle.feed(tiles(KIND.ATTACK, 1), 1, 0)
	step(Battle.WALK_TIME + 2.0)
	assert_eq(battle.foe_index, 1, "the next foe")
	assert_eq(battle.aggro.points[1], 0.0, "starts over")


func test_alone_aggro_is_never_used() -> void:
	var solo := Battle.new()
	add_child_autofree(solo)
	solo.set_process(false)
	solo.start_stage(1, Hero.at_level(6, Classes.KNIGHT))
	solo.active = true
	for i in 600:
		solo.step(1.0 / 60.0)
	solo.feed(tiles(KIND.ATTACK, 2), 1, 0)
	for i in 60:
		solo.step(1.0 / 60.0)
	assert_eq(solo.aggro.points, [0.0] as Array[float])
	assert_eq(solo.enemy.target, 0)


func test_the_panel_names_each_heros_aggro() -> void:
	enter_fight()
	battle.aggro.points = [63.6, 0.0] as Array[float]
	assert_eq(PartyPanel.aggro_text(battle, 0), "AGGRO 64")
	assert_eq(PartyPanel.aggro_text(battle, 1), "AGGRO 0")


# Phase 3 review F5: a heal from the Healer didn't count for the Knight's
# Tower, and a heart at full HP did.
func test_tower_counts_every_heal_that_restores_hp_even_the_healers() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"triage"] = true
	knight.skills[&"fortify"] = true
	knight.skills[&"tower"] = true
	battle.start_stage(3, knight, healer)
	enter_fight()
	var k := battle.party[0]
	k.buffs.add(&"fortify", Skills.FORTIFY_CAP, 2.0, 2)
	knight.hp = knight.max_hp - 50
	battle.feed(tiles(KIND.HEART, 1), 1, 1)  # The Healer's heart; Triage sends it on.
	step(0.7)
	assert_lt(knight.hp, knight.max_hp)
	assert_gt(k.buffs.left(&"fortify"), 2.0, "Tower restarted Fortify")
	knight.hp = knight.max_hp
	k.buffs.add(&"fortify", Skills.FORTIFY_CAP, 2.0, 0)
	var left := k.buffs.left(&"fortify")
	battle.feed(tiles(KIND.HEART, 1), 1, 0)  # The Knight's own heart, at full HP.
	step(0.7)
	assert_lt(k.buffs.left(&"fortify"), left, "a heal of 0 HP restarts nothing")


# --- Dual skills in a fight (the rules are in test_dual_kit.gd) -------------


func test_intervene_soaks_a_hit_on_the_partner_with_the_knights_shield() -> void:
	enter_fight()
	knight.skills[&"intervene"] = true
	battle.party[0].buffs.add(&"ward", 1000, Kit.WARD_TIME, 1000)
	battle.enemy.target = 1
	var before := mage.hp
	next_attack()
	assert_eq(mage.hp, before, "the Knight's Shield took it")
	assert_lt(battle.party[0].buffs.stacks(&"ward"), 1000)


func test_a_knights_bash_match_raises_a_shield_wall_that_cuts_hits_on_both() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000  # The Bashes must not end the fight.
	battle.enemy.hp = 100000
	knight.skills[&"shield_wall"] = true
	battle.enemy.garbage_every = 1000  # Plain hits only, to compare.
	battle.feed(tiles(KIND.SPECIAL, 3), 1, 0)
	for m in battle.party:
		assert_true(m.buffs.has(&"shield_wall"), m.hero.role)
	land_orbs()  # The Bash orbs land (and stun it).
	battle.enemy.frost = 0.0
	battle.enemy.stagger = 0.0
	for m in battle.party:
		m.buffs.remove(&"shield_wall")
	battle.enemy.target = 1
	var hp := mage.hp
	next_attack()
	var plain := hp - mage.hp
	for m in battle.party:
		m.buffs.add(&"shield_wall", 1, 5.0)
	battle.enemy.target = 1
	hp = mage.hp
	next_attack()
	assert_eq(hp - mage.hp, maxi(1, roundi(plain * Skills.SHIELD_WALL_MULT)), "the Mage too")


func test_stalwart_halves_the_garbage_of_a_heavy_hit_on_the_knight() -> void:
	enter_fight()
	knight.skills[&"stalwart"] = true
	watch_signals(battle)
	var w := battle.enemy.garbage_w
	battle.enemy.attacks = battle.enemy.garbage_every - 1  # Next hit is heavy...
	battle.enemy.target = 0  # ...and at the Knight.
	next_attack()
	assert_signal_emitted_with_parameters(battle, "garbage_attack", [ceili(w * 0.5), 0])
	battle.enemy.attacks = battle.enemy.garbage_every - 1
	battle.enemy.target = 1
	next_attack()
	assert_eq(get_signal_parameters(battle, "garbage_attack"), [w, 1], "the Mage's: whole")


func test_renew_heals_both_heroes_over_time_as_the_healers_aggro() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"renew"] = true
	battle.start_stage(3, knight, healer)
	enter_fight()
	knight.hp = 10
	healer.hp = 10
	battle.feed(tiles(KIND.HEART, 3), 1, 1)
	step(0.7)  # The hearts land.
	var k0 := knight.hp
	var h0 := healer.hp
	step(1.0)
	assert_gt(knight.hp, k0, "the Knight renewed")
	assert_gt(healer.hp, h0, "and the Healer")
	assert_eq(battle.aggro.points[0], 0.0, "all of it the Healer's aggro")


func test_sanctuary_bubbles_the_partner_when_the_healers_orbs_land() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"sanctuary"] = true
	battle.start_stage(3, knight, healer)
	enter_fight()
	battle.feed(tiles(KIND.DEFENSE, 1), 1, 1)
	step(0.7)
	assert_true(battle.party[0].buffs.has(&"ward"), "the Knight got a Bubble")


func test_glacier_cancels_the_heavy_hit_and_its_garbage() -> void:
	enter_fight()
	mage.skills[&"glacier"] = true
	battle.enemy.garbage_every = 3
	battle.enemy.attacks = 2
	battle.enemy.target = 0
	battle.enemy.clock = battle.enemy.every - 1.0
	watch_signals(battle)
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 1)
	assert_eq(battle.enemy.attacks, 3)
	assert_false(battle.threat(0)["heavy"], "the line shows a plain hit next")
	step(1.2)  # Past when the heavy hit was due.
	assert_signal_not_emitted(battle, "garbage_attack")


# Phase 3 review F4: the window is in wall seconds, as the panel counts.
func test_glacier_works_in_the_last_seconds_the_panel_shows() -> void:
	enter_fight()
	mage.skills[&"glacier"] = true
	battle.speed = Campaign.GAME_SPEED
	battle.enemy.garbage_every = 3
	battle.enemy.attacks = 2
	battle.enemy.clock = battle.enemy.every - 2.2 * battle.speed
	assert_almost_eq(battle.threat(battle.aimed_at())["in"], 2.2, 0.01)
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 1)
	assert_eq(battle.enemy.attacks, 3, "cancelled at 2.2 s on the panel")


# Phase 3 review F5: Glacier spends a heavy hit as a counter does.
func test_glacier_spends_the_taunt_that_drew_the_hit_and_skips_a_staggered_foe() -> void:
	enter_fight()
	mage.skills[&"glacier"] = true
	battle.enemy.garbage_every = 3
	battle.enemy.attacks = 2
	battle.enemy.target = 1
	battle.party[0].buffs.add(&"taunt", 1, Skills.LONG_TIME)
	battle.enemy.clock = battle.enemy.every - 1.0
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 1)
	assert_eq(battle.enemy.attacks, 3)
	assert_false(battle.party[0].buffs.has(&"taunt"), "the Taunt went with the hit")
	battle.enemy.attacks = 5
	battle.enemy.stagger = 3.0
	battle.enemy.clock = battle.enemy.every - 1.0
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 1)
	assert_eq(battle.enemy.attacks, 5, "a staggered foe has no hit to cancel")


# Phase 3 review F1: Sanctuary only ever adds to a ward.
func test_sanctuary_never_shrinks_a_knights_bigger_shield() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"sanctuary"] = true
	battle.start_stage(3, knight, healer)
	enter_fight()
	var full := roundi(knight.max_hp * Kit.SHIELD_CAP)
	battle.party[0].buffs.add(&"ward", full, Kit.WARD_TIME, full)
	battle.feed(tiles(KIND.DEFENSE, 1), 1, 1)
	step(0.7)
	assert_eq(battle.party[0].buffs.stacks(&"ward"), full)


# Phase 3 review F3: a heart smites only when its heal has nowhere to go.
func test_a_triage_heart_heals_the_partner_instead_of_smiting() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"triage"] = true
	battle.start_stage(3, healer, knight)
	enter_fight()
	knight.hp = knight.max_hp / 2
	var foe_hp := battle.enemy.hp
	battle.feed(tiles(KIND.HEART, 1), 1, 0)
	step(0.7)
	assert_gt(knight.hp, knight.max_hp / 2, "healed")
	assert_eq(battle.enemy.hp, foe_hp, "no smite")
	knight.hp = knight.max_hp
	battle.feed(tiles(KIND.HEART, 1), 1, 0)
	step(0.7)
	assert_lt(battle.enemy.hp, foe_hp, "both full: it smites")


func test_damage_builds_aggro_by_class_alone() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	battle._apply_effects([{"burst": 20, "kind": KIND.SPECIAL}], 0)
	battle._apply_effects([{"burst": 20, "kind": KIND.SPECIAL}], 1)
	assert_almost_eq(battle.aggro.points[0], 20 * Aggro.TANK_MULT, 0.001)
	assert_almost_eq(battle.aggro.points[1], 20.0, 0.001)


func test_a_meteor_falls_on_a_chain_of_three_with_bolts() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	mage.skills[&"meteor"] = true
	var foe_hp := battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 3), 2, 1)
	assert_eq(battle.enemy.hp, foe_hp, "a ×2 chain: no Meteor")
	battle.feed(tiles(KIND.ATTACK, 3), 3, 1)
	assert_eq(foe_hp - battle.enemy.hp, mage.mag * Skills.METEOR_MULT, "at once, before its orbs")


func test_inspire_and_expose_raise_the_partners_strikes() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	battle.enemy.target = 0
	var foe_hp := battle.enemy.hp
	battle._strike(100, Color.WHITE, 1)
	assert_eq(foe_hp - battle.enemy.hp, 100, "plain")
	battle.party[1].buffs.add(&"inspire", Skills.MAX_STACKS, 5.0, 1)
	knight.skills[&"expose"] = true  # Any member's; a Rogue's in play.
	battle.enemy.poison = 2.0
	foe_hp = battle.enemy.hp
	battle._strike(100, Color.WHITE, 1)
	var want := roundi(100 * (1.0 + Skills.INSPIRE_PER_STACK) * Skills.EXPOSE_MULT)
	assert_eq(foe_hp - battle.enemy.hp, want)


func test_backstab_crits_while_the_partner_is_targeted() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	mage.skills[&"backstab"] = true
	var dice := FixedDice.new()
	battle.dice = dice
	battle.enemy.target = 1
	var foe_hp := battle.enemy.hp
	battle._strike(100, Color.WHITE, 1)
	assert_eq(foe_hp - battle.enemy.hp, 100, "the Mage is the target: no Backstab")
	battle.enemy.target = 0
	foe_hp = battle.enemy.hp
	battle._strike(100, Color.WHITE, 1)
	assert_eq(foe_hp - battle.enemy.hp, roundi(100 * Skills.CRIT_MULT))


func test_ignite_powers_the_mages_spells_on_a_stalled_foe() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	mage.skills[&"ignite"] = true
	var foe_hp := battle.enemy.hp
	battle._apply_effects([{"hit": 100, "kind": KIND.SPECIAL}], 1)
	var plain := foe_hp - battle.enemy.hp
	battle.enemy.frost = 1.0  # The Knight's Bash, a Potion or a Freeze stalled it.
	foe_hp = battle.enemy.hp
	battle._apply_effects([{"hit": 100, "kind": KIND.SPECIAL}], 1)
	assert_eq(foe_hp - battle.enemy.hp, roundi(plain * Skills.IGNITE_MULT))


# --- Synergies in a fight (the rules are in test_synergy.gd) ----------------


func test_both_heroes_matching_hearts_heal_both_and_log_it() -> void:
	enter_fight()
	knight.hp = 10
	mage.hp = 10
	battle.feed(tiles(KIND.HEART, 3), 1, 0)
	var k := knight.hp
	var m := mage.hp
	battle.feed(tiles(KIND.HEART, 3), 1, 1)  # Within the window.
	assert_eq(knight.hp - k, roundi(knight.max_hp * Synergy.HEAL_SHARE), "at once, not by orb")
	assert_eq(mage.hp - m, roundi(mage.max_hp * Synergy.HEAL_SHARE))
	assert_string_contains(battle.events.entries()[0]["text"], "MEND")


func test_iron_frost_stalls_the_foe_when_the_knight_is_targeted() -> void:
	enter_fight()
	battle.enemy.target = 0
	battle.feed(tiles(KIND.ATTACK, 3), 1, 0)
	battle.feed(tiles(KIND.ATTACK, 3), 1, 1)
	assert_almost_eq(battle.enemy.frost, Synergy.IRON_FROST_STALL, 0.001)
	var texts := battle.events.entries().map(func(e: Dictionary) -> String: return e["text"])
	assert_has(texts, "IRON FROST!")
	assert_true(battle.party[0].buffs.has(&"surge") and battle.party[1].buffs.has(&"surge"))


func test_resonance_waits_out_the_window_in_wall_time() -> void:
	enter_fight()
	battle.feed(tiles(KIND.STAR, 3), 1, 0)
	step(Synergy.WINDOW + 0.2)
	battle.feed(tiles(KIND.STAR, 3), 1, 1)
	assert_false(battle.party[1].buffs.has(&"insight"), "too late")


func test_insight_raises_the_exp_from_star_orbs() -> void:
	enter_fight()
	var before := mage.xp
	battle.feed(tiles(KIND.STAR, 1), 1, 1)
	step(0.7)
	var plain := mage.xp - before
	battle.party[1].buffs.add(&"insight", 1, 5.0)
	before = mage.xp
	battle.feed(tiles(KIND.STAR, 1), 1, 1)
	step(0.7)
	var raw := Battle.EXP_PER_TILE * Campaign.exp_scale(3)
	assert_eq(plain, roundi(raw))
	assert_eq(mage.xp - before, roundi(raw * Synergy.INSIGHT_MULT), "rounded once")


func test_holy_bulwark_softens_the_hit_on_its_target() -> void:
	enter_fight()
	battle.enemy.target = 1
	var hp := mage.hp
	next_attack()
	var plain := hp - mage.hp
	battle.party[1].buffs.add(&"holy", 1, 5.0)
	hp = mage.hp
	next_attack()
	assert_eq(hp - mage.hp, maxi(1, roundi(plain * Synergy.HOLY_MULT)))


func test_a_lone_hero_never_resonates() -> void:
	battle.start_stage(3, knight)
	enter_fight()
	battle.feed(tiles(KIND.ATTACK, 3), 1, 0)
	battle.feed(tiles(KIND.ATTACK, 3), 1, 0)
	assert_false(battle.party[0].buffs.has(&"surge"))


# Phase 4 review F2: an Opening crit isn't spent on a foe that can't be hit.
func test_opening_crits_are_not_spent_on_a_dying_foe() -> void:
	enter_fight()
	battle.party[1].buffs.add(&"opening", 3, 10.0, 3)
	battle.enemy.hp = 1
	battle.feed(tiles(KIND.ATTACK, 3), 1, 1)
	step(1.0)
	assert_eq(battle.phase, Battle.Phase.DYING)
	assert_eq(battle.party[1].buffs.stacks(&"opening"), 2, "only the killing strike used one")


# Phase 4 review F3: a retry forgets the last try's clears.
func test_a_new_stage_forgets_the_clears_of_the_last() -> void:
	enter_fight()
	battle.feed(tiles(KIND.ATTACK, 3), 1, 0)
	battle.start_stage(3, knight, mage)
	enter_fight()
	battle.feed(tiles(KIND.ATTACK, 3), 1, 1)
	assert_false(battle.party[1].buffs.has(&"surge"))


func test_a_lone_hero_never_touches_the_synergy_clock() -> void:
	battle.start_stage(3, knight)
	enter_fight()
	battle.synergy._last[1][KIND.ATTACK] = battle.synergy.clock  # As if a partner had.
	battle.feed(tiles(KIND.ATTACK, 3), 1, 0)
	assert_false(battle.party[0].buffs.has(&"surge"))


# Phase 4 review F7: one clear of two kinds logs one line and one combo.
func test_a_two_kind_resonance_fires_the_combo_once() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	battle.start_stage(3, knight, healer)
	enter_fight()
	var both := tiles(KIND.HEART, 3) + tiles(KIND.DEFENSE, 3)
	battle.feed(both, 1, 0)
	battle.feed(both, 1, 1)
	var texts := battle.events.entries().map(func(e: Dictionary) -> String: return e["text"])
	assert_eq(texts.count("HOLY BULWARK!"), 1)
	var matched := texts.filter(func(t: String) -> bool: return t.contains("both matched"))
	assert_eq(matched, ["MEND + GUARD! both matched"], "one line for both kinds")


func test_surge_raises_a_swing() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	battle.party[0].auto_t = 0.0
	var hp := battle.enemy.hp
	battle.step(1.0 / 60.0)
	var plain := hp - battle.enemy.hp
	battle.party[0].buffs.add(&"surge", 1, 5.0)
	battle.party[0].auto_t = 0.0
	hp = battle.enemy.hp
	battle.step(1.0 / 60.0)
	assert_eq(hp - battle.enemy.hp, roundi(plain * Synergy.SURGE_MULT))


# Audit review F1: Glacier needs Frostbind, whose stack from the same clear
# must not shrink the window the panel showed.
func test_glacier_with_frostbind_works_in_the_window_the_panel_shows() -> void:
	enter_fight()
	mage.skills[&"frostbind"] = true
	mage.skills[&"glacier"] = true
	battle.speed = Campaign.GAME_SPEED
	battle.enemy.garbage_every = 3
	battle.enemy.attacks = 2
	battle.enemy.clock = battle.enemy.every - 2.2 * battle.speed
	var shown: float = battle.threat(battle.aimed_at())["in"]
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 1)
	assert_eq(battle.enemy.attacks, 3, "cancelled at %.1f s on the panel" % shown)


# Audit review F2: Frostbind wears off, so the countdown slows only while it lasts.
func test_the_countdown_under_frostbind_matches_when_the_hit_lands() -> void:
	enter_fight()
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000
	battle.speed = Campaign.GAME_SPEED
	battle.enemy.every = 6.0
	battle.enemy.clock = 0.0
	battle.enemy.buffs.add(&"frostbind", 3, 1.0, 3)  # 1 s of Frostbind ×3 left.
	var said: float = battle.threat(battle.aimed_at())["in"]
	var t := 0.0
	var attacks := battle.enemy.attacks
	while battle.enemy.attacks == attacks and t < 20.0:
		battle.step(1.0 / 60.0)
		t += 1.0 / 60.0
	assert_almost_eq(t, said, 0.1)


# Audit review F4 (rounds 0 and 1): a hero's buff rows keep clear of the foe
# and its card, wrapping to more lines on a narrow (portrait) strip.
func test_buff_rows_keep_clear_of_the_foe_and_its_card() -> void:
	for w: float in [Battle.WIDTH, 720.0]:
		battle.set_width(w)
		for boss: bool in [false, true]:
			battle.enemy.boss = boss
			var e := battle.enemy
			var half := 8.0 * (Battle.BOSS_SCALE if boss else Battle.SPRITE_SCALE)
			var card_right := e.x + half + BattleView.CARD_GAP + BattleView.card_width()
			var right := BattleView.row_span(battle, battle.party[1])
			var left := BattleView.row_span(battle, battle.party[0])
			var at := "width %d, boss %s" % [w, boss]
			assert_gt(right.x, card_right, "the right hero's rows start after the card, " + at)
			assert_lte(right.y, w, at)
			assert_lt(left.y, e.x - half, "the left hero's end before the foe, " + at)
			assert_gt(right.y - right.x, 80.0, "room for a label, " + at)


func test_a_buff_row_wraps_to_fit_its_room() -> void:
	var widths: Array[float] = [80.0, 60.0, 50.0]
	assert_eq(BattleView.wrap_row(widths, 10.0, 1000.0), [[0, 1, 2]] as Array[Array])
	assert_eq(BattleView.wrap_row(widths, 10.0, 150.0), [[0, 1], [2]] as Array[Array])
	assert_eq(BattleView.wrap_row(widths, 10.0, 70.0), [[0], [1], [2]] as Array[Array], "1 a line")


func test_a_lone_heros_buff_row_has_the_whole_strip() -> void:
	battle.start_stage(3, knight)
	var span := BattleView.row_span(battle, battle.party[0])
	assert_eq(span.x, -INF)
	assert_eq(span.y, INF)
