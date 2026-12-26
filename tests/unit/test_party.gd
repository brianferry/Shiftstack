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
	battle.feed(tiles(KIND.FROST, 1), 1, 1)
	step(0.7)
	assert_eq(hp0 - battle.enemy.hp, mage.mag, "spells use the Mage's MAG")


# --- Speed --------------------------------------------------------------------


func test_speed_runs_the_foes_clock_and_orbs_faster() -> void:
	enter_fight()
	battle.speed = 1.25
	battle.enemy.clock = 0.0
	step(1.0)
	assert_almost_eq(battle.enemy.clock, 1.25, 0.02, "the attack clock")
	var hp0 := battle.enemy.hp
	battle.feed(tiles(KIND.SWORD, 1), 1)
	step(Battle.ORB_FLIGHT / 1.25 + 0.03)
	assert_lt(battle.enemy.hp, hp0, "the orb landed sooner")


func test_speed_leaves_the_heroes_own_swings_alone() -> void:
	enter_fight()
	battle.speed = 1.25
	battle.party[0].auto_t = 1.0
	step(0.9)
	assert_almost_eq(battle.party[0].auto_t, 0.1, 0.02, "the swing timer runs on wall time")


# --- Team skills (Dual Mode) ----------------------------------------------------


func test_cover_takes_a_heavy_hits_garbage_off_the_partner() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	knight.skills[&"cover"] = true
	battle.party[0].hero = knight
	var hearts := {KIND.HEART: 3}
	Kit.on_clear(battle.party[0], hearts, 1, battle.enemy)
	assert_true(battle.party[0].buffs.has(&"cover"), "a heart match raised Cover")
	watch_signals(battle)
	battle.enemy.attacks = battle.enemy.garbage_every - 1  # Next hit is heavy...
	battle.enemy.target = 1  # ...and at the Mage.
	next_attack()
	assert_signal_not_emitted(battle, "garbage_attack", "Cover blocked the slab")
	assert_false(battle.party[0].buffs.has(&"cover"), "and was spent")
	assert_string_contains(battle.events.entries()[0]["text"], "COVER")


func test_cover_doesnt_block_garbage_aimed_at_the_knight_himself() -> void:
	enter_fight()
	battle.enemy.garbage_every = 3
	battle.party[0].buffs.add(&"cover", 1, Skills.BUFF_TIME)
	watch_signals(battle)
	battle.enemy.attacks = battle.enemy.garbage_every - 1
	battle.enemy.target = 0
	next_attack()
	assert_signal_emitted(battle, "garbage_attack")


func test_frostbind_stalls_longer_while_the_partner_is_next() -> void:
	enter_fight()
	mage.skills[&"frostbind"] = true
	battle.enemy.target = 0  # The Knight is next: the Mage's partner.
	battle.feed(tiles(KIND.FROST, 1), 1, 1)
	step(0.7)
	var bound := battle.enemy.frost
	battle.enemy.frost = 0.0
	battle.enemy.target = 1  # Now the Mage is next.
	battle.feed(tiles(KIND.FROST, 1), 1, 1)
	step(0.7)
	assert_gt(bound, battle.enemy.frost + 0.05, "a longer stall while the partner is next")
	assert_eq(Kit.frost_mult(battle.party[1], true), Skills.FROSTBIND_MULT)
	assert_eq(Kit.frost_mult(battle.party[1], false), 1.0)
	assert_eq(Kit.frost_mult(battle.party[0], true), 1.0, "only with Frostbind")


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
