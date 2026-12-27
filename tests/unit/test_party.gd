# gdlint: disable=max-public-methods
extends GutTest
## Battle with a party (Dual Mode) and the game-speed setting: the dual
## layout, turn-taking attacks (heavy hits too), per-member threat lines and
## counters, garbage routing, foe scaling, and which clocks the speed changes.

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


# --- Turns and garbage --------------------------------------------------------


func test_attacks_alternate_between_members() -> void:
	enter_fight()
	var k0 := knight.hp
	var m0 := mage.hp
	next_attack()
	assert_lt(knight.hp, k0, "first hit: the Knight")
	assert_eq(mage.hp, m0)
	next_attack()
	assert_lt(mage.hp, m0, "second hit: the Mage")


func test_heavy_hits_reach_both_boards() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	watch_signals(battle)
	var slots := {}
	for i in battle.enemy.garbage_every * 2:  # Two heavy hits.
		knight.hp = knight.max_hp  # Keep everyone standing.
		mage.hp = mage.max_hp
		next_attack()
	for params: Array in get_signal_parameters_all(battle, "garbage_attack"):
		slots[params[1]] = true
	assert_eq(slots.keys().size(), 2, "garbage went to both members' boards")


# With an even garbage_every, plain turns would aim every heavy hit at the
# same member, so heavy hits take turns as well.
func test_heavy_hits_alternate_boards_with_an_even_count() -> void:
	enter_fight()
	battle.enemy.garbage_every = 2
	watch_signals(battle)
	for i in 6:  # Three heavy hits.
		knight.hp = knight.max_hp
		mage.hp = mage.max_hp
		next_attack()
	var slots := []
	for params: Array in get_signal_parameters_all(battle, "garbage_attack"):
		slots.append(params[1])
	assert_eq(slots, [1, 0, 1], "heavy hits take turns")


func test_the_threat_line_knows_a_heavy_hit_keeps_the_turn() -> void:
	enter_fight()
	battle.enemy.garbage_every = 2
	battle.enemy.attacks = 1  # The next hit, at the Knight, is heavy.
	assert_eq(battle.attacks_until(0), 1)
	assert_eq(battle.attacks_until(1), 3, "after the heavy hit the Knight is hit again")
	next_attack()
	assert_eq(battle.enemy.target, 0, "the turn came back to the Knight")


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
	assert_almost_eq(a["frac"], 0.75, 0.001, "half a turn left of two")
	assert_almost_eq(b["frac"], 0.25, 0.001, "a turn and a half left of two")
	assert_eq(ThreatLine.label_for(a), "NEXT")
	assert_eq(ThreatLine.label_for(b), "")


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


func test_heavy_flag_follows_whose_turn_it_is() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	battle.enemy.attacks = battle.enemy.garbage_every - 2  # The hit after next is heavy.
	assert_false(battle.threat(0)["heavy"], "the Knight's coming hit is plain")
	assert_true(battle.threat(1)["heavy"], "the Mage's hit after it is heavy")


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
	assert_eq(battle.enemy.target, 1, "the spent hit passes the turn on")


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


# --- Team skills (Dual Mode) ----------------------------------------------------


func test_taunt_takes_the_hit_and_its_garbage_off_the_partner() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	knight.skills[&"taunt"] = true
	battle.party[0].hero = knight
	Kit.on_clear(battle.party[0], {KIND.DEFENSE: 3}, 1, battle.enemy)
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


# Re-review R1 F1: a Taunt held on the Knight's own turn waits, then draws
# the next hit too, so the Mage's line must not show that one (or its HEAVY).
func test_a_taunt_held_on_the_knights_turn_counts_in_the_lookahead() -> void:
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
		var predicted := battle.attacks_until(1)
		var heavy_for_mage: bool = battle.threat(1)["heavy"]
		var order: Array[int] = []
		var heavies: Array[bool] = []
		for i in 4:
			var before := mage.hp
			heavies.append(battle.enemy.next_is_heavy())
			next_attack()
			order.append(1 if mage.hp < before else 0)
			for m: PartyMember in battle.party:
				m.buffs.remove(&"ward")
		var first := order.find(1)
		assert_eq(predicted, first + 1, "every %d: hits %s" % [every, order])
		assert_eq(heavy_for_mage, heavies[first], "every %d: HEAVY on the Mage's line" % every)


func test_frostbind_stalls_longer_while_the_partner_is_next() -> void:
	enter_fight()
	mage.skills[&"frostbind"] = true
	battle.enemy.target = 0  # The Knight is next: the Mage's partner.
	battle.feed(tiles(KIND.DEFENSE, 1), 1, 1)
	step(0.7)
	var bound := battle.enemy.frost
	battle.enemy.frost = 0.0
	battle.enemy.target = 1  # Now the Mage is next.
	battle.feed(tiles(KIND.DEFENSE, 1), 1, 1)
	step(0.7)
	assert_gt(bound, battle.enemy.frost + 0.05, "a longer stall while the partner is next")


func test_kinship_hearts_heal_the_partner_for_half() -> void:
	enter_fight()
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"kinship"] = true
	battle.start_stage(3, healer, knight)
	enter_fight()
	healer.hp = 10
	knight.hp = 10
	battle.feed(tiles(KIND.HEART, 2), 1, 0)
	step(0.7)
	var healed := healer.hp - 10
	assert_gt(healed, 0)
	assert_eq(knight.hp - 10, roundi(healed * Skills.KINSHIP_SHARE / 2.0) * 2, "half, per orb")


func test_sweep_signals_the_partners_board_on_a_chain() -> void:
	enter_fight()
	knight.skills[&"sweep"] = true  # Any member with it; the Rogue's in play.
	watch_signals(battle)
	battle.on_clear(3, 1, 0)
	assert_signal_not_emitted(battle, "swept", "a plain clear doesn't sweep")
	battle.on_clear(3, 2, 0)
	assert_signal_emitted_with_parameters(battle, "swept", [1])


# Phase 3 review F5: a Kinship heal from the Healer didn't count for the
# Knight's Tower, and a heart at full HP did.
func test_tower_counts_every_heal_that_restores_hp_even_kinships() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"kinship"] = true
	knight.skills[&"fortify"] = true
	knight.skills[&"tower"] = true
	battle.start_stage(3, knight, healer)
	enter_fight()
	var k := battle.party[0]
	k.buffs.add(&"fortify", Skills.FORTIFY_CAP, 2.0, 2)
	knight.hp = knight.max_hp - 50
	battle.feed(tiles(KIND.HEART, 1), 1, 1)  # The Healer's heart; Kinship shares it.
	step(0.7)
	assert_lt(knight.hp, knight.max_hp)
	assert_gt(k.buffs.left(&"fortify"), 2.0, "Tower restarted Fortify")
	knight.hp = knight.max_hp
	k.buffs.add(&"fortify", Skills.FORTIFY_CAP, 2.0, 0)
	var left := k.buffs.left(&"fortify")
	battle.feed(tiles(KIND.HEART, 1), 1, 0)  # The Knight's own heart, at full HP.
	step(0.7)
	assert_lt(k.buffs.left(&"fortify"), left, "a heal of 0 HP restarts nothing")
