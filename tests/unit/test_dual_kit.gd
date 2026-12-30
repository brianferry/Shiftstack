# gdlint: disable=max-public-methods
extends GutTest
## DualKit: the Dual trees' rules, pure, one skill at a time, and that every
## rule is a no-op for a party of one (the menu's backdrop, and tests).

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


# --- Knight: Bulwark (Taunt, Intervene), Vanguard (Shield Wall, Stalwart) ------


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


func test_shield_wall_covers_both_heroes_on_a_bash_match_without_stacking() -> void:
	var k := member(Classes.KNIGHT, [&"shield_wall"])
	var h := member(Classes.HEALER)
	var party := pair(k, h)
	assert_eq(says(DualKit.on_clear(party, 0, {KIND.ATTACK: 3}, 1, null, aggro(0, 0))), [])
	assert_eq(
		says(DualKit.on_clear(party, 0, {KIND.SPECIAL: 3}, 1, null, aggro(0, 0))), ["SHIELD WALL"]
	)
	DualKit.on_clear(party, 0, {KIND.SPECIAL: 3}, 1, null, aggro(0, 0))
	for m in party:
		assert_eq(m.buffs.stacks(&"shield_wall"), 1, "refreshes, doesn't stack")
	assert_almost_eq(DualKit.hit_mult(party, null, 0), Skills.SHIELD_WALL_MULT, 0.001)
	assert_almost_eq(DualKit.hit_mult(party, null, 1), Skills.SHIELD_WALL_MULT, 0.001)
	assert_eq(says(DualKit.on_clear(party, 1, {KIND.SPECIAL: 3}, 1, null, aggro(0, 0))), [], "his")


func test_stalwart_halves_the_garbage_of_heavy_hits_on_the_knight() -> void:
	var party := pair(member(Classes.KNIGHT, [&"stalwart"]), member(Classes.MAGE))
	assert_eq(DualKit.garbage_width(party, 0, 4), 2)
	assert_eq(DualKit.garbage_width(party, 0, 5), 3, "rounded up")
	assert_eq(DualKit.garbage_width(party, 1, 5), 5, "not on the partner's board")
	var plain := pair(member(Classes.KNIGHT), member(Classes.MAGE))
	assert_eq(DualKit.garbage_width(plain, 0, 5), 5)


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
	assert_almost_eq(DualKit.damage_mult(party, 1, null, false), want, 0.001)


func test_sanctuary_gives_the_partner_a_bubble_too() -> void:
	var h := member(Classes.HEALER, [&"sanctuary"])
	var k := member(Classes.KNIGHT)
	var out := DualKit.on_guard_orb(pair(h, k), 0, 1)
	var want := roundi(k.hero.max_hp * Kit.BUBBLE_PER_ORB)
	assert_eq(k.buffs.stacks(&"ward"), want)
	assert_eq(says(out), ["SANCTUARY %d" % want])
	assert_eq(DualKit.on_guard_orb(pair(k, h), 0, 1), [] as Array[Dictionary], "the Healer's")


# --- Mage: Ice (Frostbind, Glacier), Arcane (Ignite, Meteor) -----------------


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


func test_frostbind_slows_the_foes_clock_a_stack_at_a_time() -> void:
	var party := pair(member(Classes.MAGE, [&"frostbind"]), member(Classes.KNIGHT))
	var e := foe()
	assert_eq(DualKit.clock_rate(e), 1.0)
	assert_eq(says(DualKit.on_clear(party, 0, {KIND.DEFENSE: 3}, 1, e, aggro(0, 0))), [], "freeze")
	for i in Skills.MAX_STACKS + 1:
		DualKit.on_clear(party, 0, {KIND.SPECIAL: 3}, 1, e, aggro(0, 0))
	assert_eq(e.buffs.stacks(&"frostbind"), Skills.MAX_STACKS, "capped")
	var slow := 1.0 - Skills.FROSTBIND_SLOW * Skills.MAX_STACKS
	assert_almost_eq(DualKit.clock_rate(e), slow, 0.001)
	assert_eq(DualKit.clock_rate(null), 1.0)


# Glacier's window is wall time, so a slowed clock stretches it too.
func test_glacier_counts_a_slowed_clock_in_wall_time() -> void:
	var m := member(Classes.MAGE, [&"frostbind", &"glacier"])
	var party := pair(m, member(Classes.KNIGHT))
	var e := foe(Skills.GLACIER_WINDOW * 0.9)  # In the window at full speed.
	e.buffs.add(&"frostbind", 3, 5.0, 2)  # Slowed: the same clock is now further off.
	var out := DualKit.on_clear(party, 0, {KIND.SPECIAL: 3}, 2, e, aggro(0, 0))
	assert_does_not_have(says(out), "GLACIER!", "out of the window at 70% speed")


func test_ignite_powers_spells_on_a_stalled_or_staggered_foe() -> void:
	var party := pair(member(Classes.MAGE, [&"ignite"]), member(Classes.KNIGHT))
	var e := foe()
	assert_eq(DualKit.damage_mult(party, 0, e, true), 1.0, "not on a foe that's free")
	e.frost = 1.0
	assert_eq(DualKit.damage_mult(party, 0, e, true), Skills.IGNITE_MULT, "stalled")
	assert_eq(DualKit.damage_mult(party, 0, e, false), 1.0, "spells only")
	e.frost = 0.0
	e.stagger = 1.0
	assert_eq(DualKit.damage_mult(party, 0, e, true), Skills.IGNITE_MULT, "staggered")
	assert_eq(DualKit.damage_mult(party, 0, null, true), 1.0)


func test_meteor_needs_a_chain_of_three_with_a_bolt_match() -> void:
	var m := member(Classes.MAGE, [&"meteor"])
	var party := pair(m, member(Classes.KNIGHT))
	var e := foe()
	var bolts := {KIND.ATTACK: 3}
	assert_eq(says(DualKit.on_clear(party, 0, bolts, 2, e, aggro(0, 0))), [], "×3 chain")
	assert_eq(says(DualKit.on_clear(party, 0, {KIND.HEART: 3}, 3, e, aggro(0, 0))), [], "bolts")
	assert_eq(says(DualKit.on_clear(party, 0, bolts, 3, null, aggro(0, 0))), [], "a foe")
	var out := DualKit.on_clear(party, 0, bolts, 3, e, aggro(0, 0))
	assert_has(says(out), "METEOR!")
	var bursts := out.filter(func(fx: Dictionary) -> bool: return fx.has("burst"))
	assert_eq(bursts.size(), 1)
	assert_eq(bursts[0]["burst"], m.hero.mag * Skills.METEOR_MULT)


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
	assert_eq(DualKit.damage_mult(party, 1, e, false), 1.0, "no poison yet")
	assert_eq(DualKit.hit_mult(party, e), 1.0)
	e.poison = 2.0
	assert_eq(DualKit.damage_mult(party, 1, e, false), Skills.EXPOSE_MULT, "the Knight's")
	assert_eq(DualKit.damage_mult(party, 0, e, true), Skills.EXPOSE_MULT, "the Rogue's")
	assert_eq(DualKit.hit_mult(party, e), Skills.CRIPPLE_MULT)


# --- Alone and in words ------------------------------------------------------


func test_every_rule_is_a_no_op_for_a_party_of_one() -> void:
	var all: Array = []
	for id: StringName in Skills.SKILLS:
		all.append(id)
	var k := member(Classes.KNIGHT, all)
	k.buffs.add(&"inspire", 3, 5.0, 3)
	k.buffs.add(&"shield_wall", 1, 5.0)
	var alone: Array[PartyMember] = [k]
	var e := foe(1.0)
	e.poison = 2.0
	var kinds := {KIND.DEFENSE: 3, KIND.ATTACK: 3, KIND.HEART: 3, KIND.SPECIAL: 3}
	assert_eq(DualKit.on_clear(alone, 0, kinds, 2, e, aggro(0, 0)), [] as Array[Dictionary])
	e.frost = 1.0
	assert_eq(DualKit.damage_mult(alone, 0, e, true), 1.0)
	assert_eq(DualKit.hit_mult(alone, e), 1.0)
	assert_eq(DualKit.clock_rate(e), 1.0, "no Frostbind on the foe")
	assert_eq(DualKit.garbage_width(alone, 0, 5), 5)
	assert_eq(DualKit.intervene(alone, 0, 10), 10)
	assert_eq(DualKit.heal_target(alone, 0), 0)
	assert_eq(DualKit.on_guard_orb(alone, 0, 1), [] as Array[Dictionary])
	DualKit.bastion(alone, 0, 0, 4)
	assert_eq(k.buffs.stacks(&"ward"), 0, "no Bastion")
	assert_eq(DualKit.breakwater(alone, 0, true), [] as Array[Dictionary])
	assert_eq(DualKit.lifeline(alone, 0, k.hero.hp), k.hero.hp, "no Lifeline")
	assert_false(DualKit.contagion(alone, e, foe()), "no Contagion")
	e.hp = 1
	assert_eq(DualKit.damage_mult(alone, 0, e, false), 1.0, "no Assassinate")


# Phase 3 review F2: a Sanctuary ward on a class with no ward of its own.
func test_a_ward_on_a_mage_or_rogue_reads_ward() -> void:
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.MAGE), "WARD 12")
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.ROGUE), "WARD 12")
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.KNIGHT), "SHIELD 12")
	assert_eq(PartyMember.buff_label(&"ward", 12, Classes.HEALER), "BUBBLE 12")


func test_dual_buffs_have_words_for_the_panels() -> void:
	for id: StringName in [&"shield_wall", &"renew", &"inspire"]:
		assert_true(PartyMember.BUFF_WORDS.has(id), id)
		assert_ne(DualKit.buff_now(id, 2), "", id)
	assert_eq(DualKit.buff_now(&"renew", 2), "heals 2% HP/s")
	assert_eq(DualKit.buff_now(&"shield_wall", 1), "hits -30%")
	assert_eq(DualKit.buff_now(&"nope", 2), "", "not a party tree's buff")


# Phase 4 review F5: a ward on a class with none of its own is a plain WARD.
func test_a_ward_from_guard_or_sanctuary_reads_ward() -> void:
	assert_eq(PartyMember.buff_label(&"ward", 4, Classes.ROGUE), "WARD 4")
	assert_eq(PartyMember.buff_label(&"ward", 4, Classes.MAGE), "WARD 4")


func test_a_slowed_foe_says_so_in_words() -> void:
	var e := foe()
	assert_eq(BattleView.foe_status(e), "")
	e.buffs.add(&"frostbind", 3, 5.0, 2)
	assert_eq(BattleView.foe_status(e), "slowed ×2", "on the strip's foe card")


func test_wall_secs_slow_only_while_frostbind_lasts() -> void:
	var e := foe()
	assert_eq(DualKit.wall_secs(e, 5.0, 1.25), 4.0, "no slow")
	e.buffs.add(&"frostbind", 3, 2.0, 2)  # Rate 0.7 for 2 s: 1.75 units at speed 1.25.
	assert_almost_eq(DualKit.wall_secs(e, 1.4, 1.25), 1.4 / (1.25 * 0.7), 0.001, "inside it")
	assert_almost_eq(DualKit.wall_secs(e, 3.0, 1.25), 2.0 + (3.0 - 1.75) / 1.25, 0.001, "after it")


# --- The third tiers (D-025) ---------------------------------------------------


func test_bastion_adds_shield_only_while_the_foe_is_after_the_knight() -> void:
	var k := member(Classes.KNIGHT, [&"bastion"])
	var party := pair(k, member(Classes.MAGE))
	DualKit.bastion(party, 0, 1, 4)
	assert_eq(k.buffs.stacks(&"ward"), 0, "the foe is after the partner")
	DualKit.bastion(party, 0, 0, 4)
	var half := roundi(k.hero.max_hp * Kit.SHIELD_PER_ORB * 4 * (Skills.BASTION_MULT - 1.0))
	assert_eq(k.buffs.stacks(&"ward"), maxi(1, half))
	for i in 200:
		DualKit.bastion(party, 0, 0, 4)
	assert_eq(k.buffs.stacks(&"ward"), roundi(k.hero.max_hp * Kit.SHIELD_CAP), "the Shield's cap")


func test_breakwater_breaks_on_a_heavy_hit_under_shield_wall() -> void:
	var k := member(Classes.KNIGHT, [&"breakwater"])
	var party := pair(k, member(Classes.MAGE))
	var none: Array[Dictionary] = []
	assert_eq(DualKit.breakwater(party, 0, true), none, "no Shield Wall up")
	for m in party:
		m.buffs.add(&"shield_wall", 1, 5.0)
	assert_eq(DualKit.breakwater(party, 0, false), none, "a plain hit")
	var want: Array[Dictionary] = [{"break_fill": Skills.BREAKWATER_BREAK, "say": "BREAKWATER"}]
	assert_eq(DualKit.breakwater(party, 0, true), want)
	assert_eq(DualKit.breakwater(party, 1, true), none, "only on the Knight")


func test_lifeline_saves_one_fall_a_stage_for_either_hero() -> void:
	var h := member(Classes.HEALER, [&"lifeline"])
	var k := member(Classes.KNIGHT)
	var party := pair(h, k)
	k.hero.hp = 10
	assert_eq(DualKit.lifeline(party, 1, 9), 9, "not a fall")
	assert_eq(DualKit.lifeline(party, 1, 50), 9, "a fall: left at 1 HP")
	assert_eq(DualKit.lifeline(party, 0, h.hero.hp), h.hero.hp, "spent for the stage")
	h.reset_for_stage()
	assert_eq(DualKit.lifeline(party, 0, h.hero.hp + 5), h.hero.hp - 1, "the Healer's own too")


func test_benediction_lets_inspire_stack_to_five_for_longer() -> void:
	var h := member(Classes.HEALER, [&"inspire", &"benediction"])
	var k := member(Classes.KNIGHT)
	var party := pair(h, k)
	for i in Skills.BENEDICTION_CAP + 1:
		DualKit.on_clear(party, 0, {KIND.SPECIAL: 3}, 1, foe(), aggro(0, 0))
	assert_eq(k.buffs.stacks(&"inspire"), Skills.BENEDICTION_CAP)
	assert_almost_eq(k.buffs.left(&"inspire"), Skills.LONG_TIME, 0.001)
	var want := 1.0 + Skills.INSPIRE_PER_STACK * Skills.BENEDICTION_CAP
	assert_almost_eq(DualKit.damage_mult(party, 1, null, false), want, 0.001)


func test_deep_freeze_spends_three_frostbind_stacks_on_a_freeze() -> void:
	var m := member(Classes.MAGE, [&"frostbind", &"deep_freeze"])
	var party := pair(member(Classes.KNIGHT), m)
	var e := foe()
	var g := aggro(0, 0)
	DualKit.on_clear(party, 1, {KIND.SPECIAL: 3}, 2, e, g)
	var out := DualKit.on_clear(party, 1, {KIND.SPECIAL: 3}, 1, e, g)
	assert_eq(e.buffs.stacks(&"frostbind"), 2)
	assert_false("DEEP FREEZE!" in says(out), "at 2 stacks, and not a chain")
	out = DualKit.on_clear(party, 1, {KIND.SPECIAL: 3}, 1, e, g)
	assert_eq(e.buffs.stacks(&"frostbind"), Skills.MAX_STACKS)
	assert_false("DEEP FREEZE!" in says(out), "needs a chain")
	e.buffs.remove(&"frostbind")
	e.buffs.add(&"frostbind", Skills.MAX_STACKS, 5.0, 2)
	out = DualKit.on_clear(party, 1, {KIND.SPECIAL: 3}, 2, e, g)
	assert_true("DEEP FREEZE!" in says(out), "a chain whose own stack makes 3, as its text says")
	assert_true(Skills.SKILLS[&"deep_freeze"]["text"].contains("brings the foe to 3"))
	var stalls := out.filter(func(fx: Dictionary) -> bool: return fx.has("stall"))
	assert_eq(stalls.map(func(fx: Dictionary) -> float: return fx["stall"]), [2.0])
	assert_eq(e.buffs.stacks(&"frostbind"), 0, "spent")


func test_cataclysm_brings_meteor_down_to_a_chain_of_two() -> void:
	var m := member(Classes.MAGE, [&"meteor"])
	var party := pair(member(Classes.KNIGHT), m)
	var bursts := func(chain: int) -> int:
		var out := DualKit.on_clear(party, 1, {KIND.ATTACK: 3}, chain, foe(), aggro(0, 0))
		return out.filter(func(fx: Dictionary) -> bool: return fx.has("burst")).size()
	assert_eq(bursts.call(2), 0, "Meteor alone: ×3")
	m.hero.skills[&"cataclysm"] = true
	assert_eq([bursts.call(1), bursts.call(2)], [0, 1], "with Cataclysm: ×2")


func test_assassinate_doubles_strikes_and_swings_on_a_foe_under_a_quarter() -> void:
	var r := member(Classes.ROGUE, [&"assassinate"])
	var party := pair(member(Classes.KNIGHT), r)
	var e := foe()
	e.hp = 250
	assert_eq(DualKit.damage_mult(party, 1, e, false), 1.0, "a quarter: not under")
	e.hp = 249
	assert_eq(DualKit.damage_mult(party, 1, e, false), Skills.ASSASSINATE_MULT)
	assert_eq(DualKit.damage_mult(party, 1, e, true), 1.0, "not spells")
	assert_eq(DualKit.damage_mult(party, 0, e, false), 1.0, "only the Rogue's")


func test_contagion_passes_a_fallen_foes_poison_on() -> void:
	var party := pair(member(Classes.KNIGHT), member(Classes.ROGUE, [&"contagion"]))
	var fallen := foe()
	var next := foe()
	assert_false(DualKit.contagion(party, fallen, next), "not poisoned")
	fallen.poison = 3.0
	fallen.poison_slot = 1
	assert_true(DualKit.contagion(party, fallen, next))
	assert_eq([next.poison, next.poison_slot], [3.0, 1])
	assert_eq(next.poison_tick, Kit.POISON_TICK)
	var without := pair(member(Classes.KNIGHT), member(Classes.ROGUE))
	assert_false(DualKit.contagion(without, fallen, foe()), "needs the skill")
