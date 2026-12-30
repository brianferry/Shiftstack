# gdlint: disable=max-public-methods
extends GutTest
## The Mecha's Dual kit (D-026): Siege (Shell Shock, Bombard, Payload) and
## Uplink (Relay, Sync Fire, Overdrive), as pure rules in Cannon and DualKit, wired
## into Battle's cannon. Its combos are in test_synergy.gd.

const KIND := StackBoard.Kind

var battle: Battle
var mecha: Hero
var knight: Hero


func member(role: StringName) -> PartyMember:
	return PartyMember.new(Hero.at_level(6, role))


## A Mecha (slot 0) with a full Charge, and a Knight.
func pair() -> Array[PartyMember]:
	var p: Array[PartyMember] = [member(Classes.MECHA), member(Classes.KNIGHT)]
	p[0].charge = p[0].charge_cap()
	return p


func foe() -> Enemy:
	var e := Enemy.new()
	e.hp = 100000
	e.max_hp = 100000
	return e


func with_key(effects: Array[Dictionary], key: String) -> Array[Dictionary]:
	return effects.filter(func(fx: Dictionary) -> bool: return fx.has(key))


func shot(effects: Array[Dictionary]) -> int:
	return with_key(effects, "burst")[0]["burst"]


# --- The rules -----------------------------------------------------------------


func test_with_no_skills_the_shot_is_kit_s() -> void:
	var p := pair()
	var plain := Kit.cannon(member(Classes.MECHA), 3)  # Empty: no Charge.
	assert_eq(plain, [] as Array[Dictionary])
	var expected := pair()
	assert_eq(Cannon.shot(p, 0, 3, foe()), Kit.cannon(expected[0], 3))
	assert_eq(p[0].charge, 0, "the Charge is spent")
	assert_eq(Cannon.shot(p, 0, 3, foe()), [] as Array[Dictionary], "nothing left to fire")


func test_shell_shock_breaks_by_the_chain_step() -> void:
	var p := pair()
	p[0].hero.skills[&"shell_shock"] = true
	assert_eq(with_key(Cannon.shot(p, 0, 3, foe()), "break_fill")[0]["break_fill"], 3)
	p[0].charge = p[0].charge_cap()
	var full := Cannon.shot(p, 0, 1, foe(), true)
	assert_eq(with_key(full, "break_fill")[0]["break_fill"], 1, "a full-Charge shot: 1")


func test_bombard_hits_harder_on_a_staggered_foe_only() -> void:
	var p := pair()
	p[0].hero.skills[&"bombard"] = true
	var base := shot(Cannon.shot(p, 0, 2, foe()))
	p[0].charge = p[0].charge_cap()
	var e := foe()
	e.stagger = 1.0
	assert_eq(shot(Cannon.shot(p, 0, 2, e)), roundi(base * Skills.BOMBARD_MULT))


func test_payload_stalls_only_from_the_full_charge_shot() -> void:
	var p := pair()
	p[0].hero.skills[&"payload"] = true
	assert_eq(with_key(Cannon.shot(p, 0, 3, foe()), "stall"), [] as Array[Dictionary])
	p[0].charge = p[0].charge_cap()
	var full := Cannon.shot(p, 0, 1, foe(), true)
	assert_eq(with_key(full, "stall")[0]["stall"], Skills.PAYLOAD_STALL)


func test_relay_names_the_partner() -> void:
	var p := pair()
	p[0].hero.skills[&"relay"] = true
	assert_eq(with_key(Cannon.shot(p, 0, 2, foe()), "relay")[0]["relay"], 1)


func test_arc_charge_doubles_one_shot() -> void:
	var p := pair()
	var base := shot(Cannon.shot(p, 0, 2, foe()))
	p[0].charge = p[0].charge_cap()
	p[0].buffs.add(&"arc", 1, 10.0)
	assert_eq(shot(Cannon.shot(p, 0, 2, foe())), roundi(base * Synergy.ARC_MULT))
	assert_false(p[0].buffs.has(&"arc"), "spent")
	p[0].buffs.add(&"arc", 1, 10.0)
	p[0].charge = p[0].charge_cap() / 2 - 1
	assert_eq(Cannon.shot(p, 0, 2, foe()), [] as Array[Dictionary], "under half: no shot")
	assert_true(p[0].buffs.has(&"arc"), "and the Arc Charge waits for one")


func test_a_party_of_one_gets_kit_s_shot_alone() -> void:
	var solo: Array[PartyMember] = [member(Classes.MECHA)]
	for id: StringName in [&"shell_shock", &"payload", &"relay"]:
		solo[0].hero.skills[id] = true
	solo[0].charge = solo[0].charge_cap()
	var out := Cannon.shot(solo, 0, 3, foe(), true)
	assert_eq(out.size(), 2, "the shot and its word")


func test_sync_fire_lets_the_partner_s_long_chain_fire_the_cannon() -> void:
	var p := pair()
	assert_eq(Cannon.gun(p, 0, 2), 0, "its own chain")
	assert_eq(Cannon.gun(p, 0, 1), -1, "no chain")
	assert_eq(Cannon.gun(p, 1, 3), -1, "the partner's, without Sync Fire")
	p[0].hero.skills[&"sync_fire"] = true
	assert_eq(Cannon.gun(p, 1, Skills.SYNC_FIRE_CHAIN), 0)
	assert_eq(Cannon.gun(p, 1, Skills.SYNC_FIRE_CHAIN - 1), -1, "too short")


func test_overdrive_speeds_the_partner_s_swings() -> void:
	var p := pair()
	p[0].hero.skills[&"overdrive"] = true
	var before := p[1].swing_time()
	var aggro := Aggro.new()
	var out := DualKit.on_clear(p, 0, {KIND.SPECIAL: 3}, 1, foe(), aggro)
	assert_eq(out[-1]["say"], "OVERDRIVE ×1")
	assert_almost_eq(p[1].swing_time(), before / (1.0 + Skills.OVERDRIVE_PER_STACK), 0.0001)
	for i in 5:
		DualKit.on_clear(p, 0, {KIND.SPECIAL: 3}, 1, foe(), aggro)
	assert_eq(p[1].buffs.stacks(&"overdrive"), Skills.MAX_STACKS, "up to 3")
	assert_false(p[0].buffs.has(&"overdrive"), "the partner's, not its own")


func test_the_new_buffs_have_words_for_the_panels() -> void:
	for id: StringName in [&"overdrive", &"arc"]:
		assert_true(PartyMember.BUFF_WORDS.has(id), id)
		assert_ne(DualKit.buff_now(id, 1), "", id)


# --- In Battle -----------------------------------------------------------------


func start() -> void:
	battle = Battle.new()
	add_child_autofree(battle)
	battle.set_process(false)
	battle.start_stage(3, mecha, knight)
	battle.active = true
	for i in roundi((Battle.WALK_TIME + 0.05) * 60.0):
		battle.step(1.0 / 60.0)
	assert_eq(battle.phase, Battle.Phase.FIGHT)
	for m in battle.party:
		m.auto_t = 1000.0
	battle.enemy.every = 100.0
	battle.enemy.clock = 0.0
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000


func before_each() -> void:
	mecha = Hero.at_level(6, Classes.MECHA)
	knight = Hero.at_level(6, Classes.KNIGHT)


func tiles(kind: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	return out


func land_orbs() -> void:
	for i in 60:
		battle.step(1.0 / 60.0)


func test_shell_shock_fills_break_when_the_shot_lands() -> void:
	mecha.skills[&"shell_shock"] = true
	start()
	battle.party[0].charge = battle.party[0].charge_cap() / 2
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 0)
	land_orbs()
	assert_lt(battle.party[0].charge, 10, "it fired (what is left built up since)")
	assert_gte(battle.enemy.break_pts, 2, "Break from the chain step")


func test_sync_fire_fires_on_the_partner_s_chain() -> void:
	mecha.skills[&"sync_fire"] = true
	start()
	battle.party[0].charge = battle.party[0].charge_cap() / 2
	var hp := battle.enemy.hp
	battle.feed(tiles(KIND.HEART, 3), Skills.SYNC_FIRE_CHAIN, 1)  # The Knight's chain.
	land_orbs()
	assert_lt(battle.party[0].charge, 10, "the Mecha's cannon fired")
	assert_lt(battle.enemy.hp, hp)


func test_relay_swings_the_partner_at_once() -> void:
	mecha.skills[&"relay"] = true
	start()
	battle.party[0].charge = battle.party[0].charge_cap() / 2
	var hp := battle.enemy.hp
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 0)
	land_orbs()
	var after_shot := battle.enemy.hp
	assert_lt(after_shot, hp)
	assert_gt(battle.party[1].auto_t, 0.0, "the Knight swung and waits again")
	var knight_m := battle.party[1]
	assert_lte(knight_m.auto_t, knight_m.swing_time(), "a fresh clock, not the one the test set")


# Review F3 (the user's rule, D-026): a shot needs half a Charge. Below it, a
# chain (the Mecha's or, with Sync Fire, its partner's) fires nothing: the
# Arc Charge waits, and no Shell Shock Break or Relay swing comes of it.
func test_under_half_a_charge_nothing_fires() -> void:
	for skill: StringName in [&"sync_fire", &"relay", &"shell_shock"]:
		mecha.skills[skill] = true
	start()
	var m := battle.party[0]
	m.charge = m.charge_cap() / 2 - 20
	m.buffs.add(&"arc", 1, 10.0)
	var hp := battle.enemy.hp
	battle.feed(tiles(KIND.HEART, 3), Skills.SYNC_FIRE_CHAIN, 1)  # The Knight's chain.
	battle.feed(tiles(KIND.HEART, 3), 2, 0)  # And the Mecha's own (hearts: no Charge).
	land_orbs()
	assert_gt(m.charge, m.charge_cap() / 2 - 20, "kept, and still building")
	assert_eq(battle.enemy.hp, hp, "no shot")
	assert_eq(battle.enemy.break_pts, 0, "no Shell Shock")
	assert_true(m.buffs.has(&"arc"), "the Arc Charge waits")
	assert_gt(battle.party[1].auto_t, 990.0, "no Relay swing (its clock only ran down)")


func test_payload_stalls_from_a_full_charge() -> void:
	mecha.skills[&"payload"] = true
	start()
	battle.party[0].charge = battle.party[0].charge_cap()
	battle.step(1.0 / 60.0)
	assert_eq(battle.party[0].charge, 0, "the full Charge fired by itself")
	assert_gt(battle.enemy.frost, 0.0, "and stalled the foe")
