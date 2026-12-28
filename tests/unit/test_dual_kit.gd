# gdlint: disable=max-public-methods
extends GutTest
## DualKit: the Dual trees' rules, pure, one skill at a time, and that every
## rule is a no-op for a party of one (Normal Mode).

const KIND := StackBoard.Kind


func member(role: StringName, skills: Array = []) -> PartyMember:
	var h := Hero.create(role)
	for id: StringName in skills:
		h.skills[id] = true
	return PartyMember.new(h)


func pair(a: PartyMember, b: PartyMember) -> Array[PartyMember]:
	return [a, b] as Array[PartyMember]


func foe(heavy_in: float = 10.0) -> Enemy:
	var e := Enemy.new()
	e.hp = 1000
	e.max_hp = 1000
	e.every = 10.0
	e.garbage_every = 3
	e.attacks = 2  # The next hit is heavy.
	e.clock = e.every - heavy_in
	return e


func aggro(a: float, b: float) -> Aggro:
	var g := Aggro.new()
	g.points = [a, b] as Array[float]
	return g


func says(effects: Array[Dictionary]) -> Array:
	return (
		effects
		. filter(func(fx: Dictionary) -> bool: return fx.has("say"))
		. map(func(fx: Dictionary) -> String: return fx["say"])
	)


## Dice whose rolls always succeed (0.0) or always fail (just under 1).
func sure(win: bool) -> Dice:
	var d := FixedDice.new()
	d.value = 0.0 if win else 0.999
	return d


# --- Knight: Bulwark (Taunt, Intervene), Vanguard (Provoke, Retaliate) ------


func test_taunt_leaps_past_the_partners_aggro_and_draws_the_next_hit() -> void:
	var k := member(Classes.KNIGHT, [&"taunt"])
	var party := pair(k, member(Classes.MAGE))
	var g := aggro(10.0, 100.0)
	assert_eq(says(DualKit.on_clear(party, 0, {KIND.DEFENSE: 2}, 1, foe(), g)), [], "a pair")
	var out := DualKit.on_clear(party, 0, {KIND.DEFENSE: 3}, 1, foe(), g)
	assert_has(says(out), "TAUNT")
	assert_almost_eq(g.points[0], 100.0 * (1.0 + Skills.TAUNT_LEAD), 0.001)
	assert_eq(g.top(1), 0, "past the steal margin: the foe turns")
	assert_true(Kit.spend_taunt(k), "and the next hit is drawn")
	g.points = [500.0, 100.0] as Array[float]
	DualKit.on_clear(party, 0, {KIND.DEFENSE: 3}, 1, foe(), g)
	assert_eq(g.points[0], 500.0, "never lowers a lead")


func test_intervene_soaks_the_partners_hit_with_the_knights_shield() -> void:
	var k := member(Classes.KNIGHT, [&"intervene"])
	var party := pair(k, member(Classes.MAGE))
	k.buffs.add(&"ward", 100, Kit.WARD_TIME, 15)
	assert_eq(DualKit.intervene(party, 1, 40), 25, "15 soaked")
	assert_eq(k.buffs.stacks(&"ward"), 0)
	assert_eq(DualKit.intervene(party, 0, 40), 40, "not for the Knight's own hits")
	k.hero.skills.erase(&"intervene")
	k.buffs.add(&"ward", 100, Kit.WARD_TIME, 15)
	assert_eq(DualKit.intervene(party, 1, 40), 40, "without it, no")


func test_provoke_stacks_on_attack_matches_builds_aggro_and_softens_hits() -> void:
	var k := member(Classes.KNIGHT, [&"provoke"])
	var party := pair(k, member(Classes.HEALER))
	for i in Skills.PROVOKE_CAP + 1:
		DualKit.on_clear(party, 0, {KIND.ATTACK: 3}, 1, null, aggro(0, 0))
	assert_eq(k.buffs.stacks(&"provoke"), Skills.PROVOKE_CAP, "capped")
	var n := Skills.PROVOKE_CAP
	assert_almost_eq(DualKit.aggro_mult(k), 1.0 + Skills.PROVOKE_AGGRO * n, 0.001)
	assert_almost_eq(DualKit.hit_mult(party, null), 1.0 - Skills.PROVOKE_SOFTEN * n, 0.001)


func test_retaliate_sends_back_a_share_of_each_hit() -> void:
	assert_eq(DualKit.retaliated(member(Classes.KNIGHT, [&"retaliate"]), 50), 10)
	assert_eq(DualKit.retaliated(member(Classes.KNIGHT), 50), 0)


# --- Healer: Mending (Renew, Triage), Blessing (Inspire, Sanctuary) ---------


func test_renew_heals_both_over_time() -> void:
	var h := member(Classes.HEALER, [&"renew"])
	var k := member(Classes.KNIGHT)
	var party := pair(h, k)
	assert_has(says(DualKit.on_clear(party, 0, {KIND.HEART: 3}, 1, null, aggro(0, 0))), "RENEW ×1")
	assert_eq(h.buffs.stacks(&"renew"), 1)
	assert_eq(k.buffs.stacks(&"renew"), 1, "the partner too")
	var total := 0
	for i in 60:
		total += DualKit.renew_tick(k, 1.0 / 60.0)
	assert_eq(total, floori(k.hero.max_hp * Skills.RENEW_PER_STACK), "1% of max HP a second")
	k.buffs.clear()
	assert_eq(DualKit.renew_tick(k, 1.0), 0, "none without stacks")


func test_triage_heals_whoever_is_lower_and_more_when_low() -> void:
	var h := member(Classes.HEALER, [&"triage"])
	var k := member(Classes.KNIGHT)
	var party := pair(h, k)
	k.hero.hp = k.hero.max_hp / 2
	assert_eq(DualKit.heal_target(party, 0), 1)
	h.hero.hp = 1
	assert_eq(DualKit.heal_target(party, 0), 0, "the Healer is lower now")
	assert_eq(DualKit.heal_mult(h, h.hero), Skills.TRIAGE_MULT, "and low")
	assert_eq(DualKit.heal_mult(h, k.hero), 1.0)
	h.hero.hp = h.hero.max_hp
	k.hero.hp = 0
	assert_eq(DualKit.heal_target(party, 0), 0, "never a fallen partner")
	h.hero.skills.erase(&"triage")
	k.hero.hp = 1
	assert_eq(DualKit.heal_target(party, 0), 0, "without it, always yourself")


func test_inspire_raises_the_partners_damage() -> void:
	var h := member(Classes.HEALER, [&"inspire"])
	var r := member(Classes.ROGUE)
	var party := pair(h, r)
	DualKit.on_clear(party, 0, {KIND.SPECIAL: 3}, 1, null, aggro(0, 0))
	DualKit.on_clear(party, 0, {KIND.SPECIAL: 4}, 1, null, aggro(0, 0))
	assert_eq(r.buffs.stacks(&"inspire"), 2)
	assert_eq(h.buffs.stacks(&"inspire"), 0, "not the Healer")
	var want := 1.0 + Skills.INSPIRE_PER_STACK * 2
	assert_almost_eq(DualKit.damage_mult(party, 1, null, false, false), want, 0.001)


func test_sanctuary_gives_the_partner_a_bubble_too() -> void:
	var h := member(Classes.HEALER, [&"sanctuary"])
	var k := member(Classes.KNIGHT)
	var out := DualKit.on_guard_orb(pair(h, k), 0, 1)
	var want := roundi(k.hero.max_hp * Kit.BUBBLE_PER_ORB)
	assert_eq(k.buffs.stacks(&"ward"), want)
	assert_eq(says(out), ["SANCTUARY %d" % want])
	assert_eq(DualKit.on_guard_orb(pair(k, h), 0, 1), [] as Array[Dictionary], "the Healer's")


# --- Mage: Ice (Frostbind, Glacier), Arcane (Focus, Ignite) -----------------


func test_glacier_cancels_a_heavy_hit_in_its_last_seconds() -> void:
	var m := member(Classes.MAGE, [&"glacier"])
	var party := pair(m, member(Classes.KNIGHT))
	var spec := {KIND.SPECIAL: 3}
	var early := foe(Skills.GLACIER_WINDOW + 1.0)
	assert_eq(says(DualKit.on_clear(party, 0, spec, 2, early, aggro(0, 0))), [], "too early")
	var e := foe(1.0)
	assert_eq(says(DualKit.on_clear(party, 0, spec, 1, e, aggro(0, 0))), [], "a chain only")
	var out := DualKit.on_clear(party, 0, spec, 2, e, aggro(0, 0))
	assert_has(says(out), "GLACIER!")
	assert_true(out.any(func(fx: Dictionary) -> bool: return fx.has("spend_heavy")), "for Battle")
	assert_eq(e.attacks, 2, "Battle spends it, as a counter")
	var plain := foe(1.0)
	plain.attacks = 0
	assert_eq(says(DualKit.on_clear(party, 0, spec, 2, plain, aggro(0, 0))), [], "heavy only")
	var dazed := foe(1.0)
	dazed.stagger = 2.0
	assert_false(DualKit.glacier_can_cancel(dazed, 1.0), "nothing coming while staggered")
	var fast := foe(2.2 * Campaign.GAME_SPEED)  # 2.2 s of wall time at game speed.
	assert_true(DualKit.glacier_can_cancel(fast, Campaign.GAME_SPEED))
	assert_false(DualKit.glacier_can_cancel(fast, 1.0))


func test_focus_halves_the_aggro_from_damage() -> void:
	assert_almost_eq(DualKit.aggro_mult(member(Classes.MAGE, [&"focus"])), Skills.FOCUS_MULT, 0.001)
	assert_eq(DualKit.aggro_mult(member(Classes.MAGE)), 1.0)


func test_ignite_powers_spells_while_the_partner_is_next() -> void:
	var party := pair(member(Classes.MAGE, [&"ignite"]), member(Classes.KNIGHT))
	assert_eq(DualKit.damage_mult(party, 0, null, true, true), Skills.IGNITE_MULT)
	assert_eq(DualKit.damage_mult(party, 0, null, false, true), 1.0, "only then")
	assert_eq(DualKit.damage_mult(party, 0, null, true, false), 1.0, "spells only")


# --- Rogue: Stealth (Vanish, Backstab), Affliction (Expose, Cripple) --------


func test_vanish_halves_the_rogues_aggro() -> void:
	var party := pair(member(Classes.ROGUE, [&"vanish"]), member(Classes.KNIGHT))
	var g := aggro(80.0, 30.0)
	assert_has(says(DualKit.on_clear(party, 0, {KIND.DEFENSE: 3}, 1, null, g)), "VANISH")
	assert_eq(g.points, [40.0, 30.0] as Array[float])


func test_backstab_crits_while_the_partner_is_next() -> void:
	var r := member(Classes.ROGUE, [&"backstab"])
	assert_true(DualKit.backstabs(r, true, sure(true)))
	assert_false(DualKit.backstabs(r, true, sure(false)), "a 50% roll")
	assert_false(DualKit.backstabs(r, false, sure(true)), "not while the Rogue is next")
	assert_false(DualKit.backstabs(member(Classes.ROGUE), true, sure(true)))


func test_expose_and_cripple_work_while_the_foe_is_poisoned() -> void:
	var r := member(Classes.ROGUE, [&"expose", &"cripple"])
	var k := member(Classes.KNIGHT)
	var party := pair(r, k)
	var e := foe()
	assert_eq(DualKit.damage_mult(party, 1, e, false, false), 1.0, "no poison yet")
	assert_eq(DualKit.hit_mult(party, e), 1.0)
	e.poison = 2.0
	assert_eq(DualKit.damage_mult(party, 1, e, false, false), Skills.EXPOSE_MULT, "the Knight's")
	assert_eq(DualKit.damage_mult(party, 0, e, false, true), Skills.EXPOSE_MULT, "the Rogue's")
	assert_eq(DualKit.hit_mult(party, e), Skills.CRIPPLE_MULT)


# --- Alone and in words ------------------------------------------------------


func test_every_rule_is_a_no_op_for_a_party_of_one() -> void:
	var all: Array = []
	for id: StringName in Skills.SKILLS:
		if Skills.is_dual(id):
			all.append(id)
	var k := member(Classes.KNIGHT, all)
	k.buffs.add(&"inspire", 3, 5.0, 3)
	k.buffs.add(&"provoke", 3, 5.0, 3)
	var alone: Array[PartyMember] = [k]
	var e := foe(1.0)
	e.poison = 2.0
	var kinds := {KIND.DEFENSE: 3, KIND.ATTACK: 3, KIND.HEART: 3, KIND.SPECIAL: 3}
	assert_eq(DualKit.on_clear(alone, 0, kinds, 2, e, aggro(0, 0)), [] as Array[Dictionary])
	assert_eq(DualKit.damage_mult(alone, 0, e, true, true), 1.0)
	assert_eq(DualKit.hit_mult(alone, e), 1.0)
	assert_eq(DualKit.intervene(alone, 0, 10), 10)
	assert_eq(DualKit.heal_target(alone, 0), 0)
	assert_eq(DualKit.on_guard_orb(alone, 0, 1), [] as Array[Dictionary])


# Phase 3 review F2: a Sanctuary ward on a class with no ward of its own.
func test_a_ward_on_a_mage_or_rogue_reads_ward() -> void:
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.MAGE), "WARD 12")
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.ROGUE), "WARD 12")
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.KNIGHT), "SHIELD 12")
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.HEALER), "BUBBLE 12")


func test_dual_buffs_have_words_for_the_panels() -> void:
	for id: StringName in [&"provoke", &"renew", &"inspire"]:
		assert_true(PartyMember.BUFF_WORDS.has(id), id)
		assert_ne(DualKit.buff_now(id, 2), "", id)
	assert_eq(DualKit.buff_now(&"renew", 2), "heals 2% HP/s")
	assert_eq(DualKit.buff_now(&"rage", 2), "", "not a Dual buff")


# Phase 4 review F5: a ward on a class with none of its own is a plain WARD.
func test_a_ward_from_guard_or_sanctuary_reads_ward() -> void:
	assert_eq(PartyMember.buff_label(&"ward", 4, Classes.ROGUE), "WARD 4")
	assert_eq(PartyMember.buff_label(&"ward", 4, Classes.MAGE), "WARD 4")
