# gdlint: disable=max-public-methods
extends GutTest
## Each class's tile effects on their own (Kit): its guard, its signature,
## the Mecha's Charge and cannon. Chance rules get fixed dice. The party
## trees' rules are in test_dual_kit.gd; Battle's side in test_skills.gd.

const KIND := StackBoard.Kind


func member(role: StringName, skills: Array = []) -> PartyMember:
	var h := Hero.create(role)
	for id: StringName in skills:
		h.skills[id] = true
	return PartyMember.new(h)


func foe() -> Enemy:
	var e := Enemy.new()
	e.hp = 1000
	e.max_hp = 1000
	return e


## Dice whose rolls always succeed (0.0) or always fail (just under 1).
func sure(win: bool) -> Dice:
	var d := FixedDice.new()
	d.value = 0.0 if win else 0.999
	return d


func orb(m: PartyMember, kind: int, chain: int = 1) -> Array[Dictionary]:
	return Kit.on_orb(m, kind, chain)


func with_key(effects: Array[Dictionary], key: String) -> Array:
	return effects.filter(func(fx: Dictionary) -> bool: return fx.has(key))


func says(effects: Array[Dictionary]) -> Array:
	return (
		effects
		. filter(func(fx: Dictionary) -> bool: return fx.has("say"))
		. map(func(fx: Dictionary) -> String: return fx["say"])
	)


# --- Base effects: each class's guard (Defense) and signature (Special) ----


func test_the_knights_shield_soaks_hits_up_to_its_cap() -> void:
	var m := member(Classes.KNIGHT)
	var per := roundi(m.hero.max_hp * Kit.SHIELD_PER_ORB)
	assert_has(says(orb(m, KIND.DEFENSE)), "SHIELD %d" % per)
	assert_eq(m.buffs.stacks(&"ward"), per)
	for i in 20:
		orb(m, KIND.DEFENSE, 3)
	var cap := roundi(m.hero.max_hp * Kit.SHIELD_CAP)
	assert_eq(m.buffs.stacks(&"ward"), cap, "capped")
	assert_eq(Kit.absorb(m, cap + 7), 7, "it soaks the hit")
	assert_false(m.buffs.has(&"ward"), "and is used up")


func test_the_healers_bubble_is_a_smaller_shield() -> void:
	var m := member(Classes.HEALER)
	assert_has(
		says(orb(m, KIND.DEFENSE, 2)), "BUBBLE %d" % roundi(m.hero.max_hp * Kit.BUBBLE_PER_ORB * 2)
	)
	for i in 20:
		orb(m, KIND.DEFENSE, 3)
	assert_eq(m.buffs.stacks(&"ward"), roundi(m.hero.max_hp * Kit.BUBBLE_CAP))


func test_the_rogues_evade_may_dodge_the_next_hit_and_is_spent() -> void:
	var m := member(Classes.ROGUE)
	assert_has(says(orb(m, KIND.DEFENSE)), "EVADE %d%%" % Kit.EVADE_PER_ORB)
	for i in 10:
		orb(m, KIND.DEFENSE, 2)
	assert_eq(m.buffs.stacks(&"dodge"), Kit.EVADE_CAP, "capped")
	assert_true(Kit.dodges(m, sure(true)))
	assert_false(m.buffs.has(&"dodge"), "spent by the dodge")
	orb(m, KIND.DEFENSE)
	assert_false(Kit.dodges(m, sure(false)), "a miss")
	assert_false(m.buffs.has(&"dodge"), "spent by the hit too")
	assert_false(Kit.dodges(m, sure(true)), "nothing left to dodge with")


func test_the_mages_potion_stalls_the_foe() -> void:
	var m := member(Classes.MAGE)
	assert_eq(with_key(orb(m, KIND.DEFENSE), "stall")[0]["stall"], Kit.STALL_PER_ORB)


func test_mecha_plates_come_from_plate_matches() -> void:
	var m := member(Classes.MECHA)
	assert_has(says(Kit.on_clear(m, {KIND.DEFENSE: 3})), "PLATING ×1")
	Kit.on_clear(m, {KIND.DEFENSE: 3})
	assert_eq(Kit.absorb(m, 100), roundi(100 * (1.0 - 2 * Skills.PLATING_PER_STACK)))
	assert_eq(Kit.absorb(m, 100), roundi(100 * (1.0 - 2 * Skills.PLATING_PER_STACK)), "not used up")
	for i in 5:
		Kit.on_clear(m, {KIND.DEFENSE: 3})
	assert_eq(m.buffs.stacks(&"plating"), Skills.MAX_STACKS)
	assert_almost_eq(m.buffs.left(&"plating"), Kit.PLATES_TIME, 0.01)


func test_each_classs_special_tile_is_its_signature() -> void:
	var k := member(Classes.KNIGHT)
	assert_eq(orb(k, KIND.SPECIAL, 2)[0]["hit"], roundi(k.hero.atk * 2 * Kit.BASH_MULT), "Bash")
	assert_eq(orb(k, KIND.SPECIAL, 1)[1]["stall"], Kit.BASH_STALL, "and stuns")
	assert_has(Kit.on_clear(k, {KIND.SPECIAL: 3}), {"break_fill": 1}, "Bash knocks")
	var h := member(Classes.HEALER)
	assert_eq(orb(h, KIND.SPECIAL)[0]["hit"], roundi(h.hero.mag * Kit.SMITE_MULT), "Smite")
	var r := member(Classes.ROGUE)
	var fx := orb(r, KIND.SPECIAL)
	assert_eq(fx[0]["hit"], roundi(r.hero.mag * Kit.POISON_HIT_MULT), "Poison hits")
	assert_eq(with_key(fx, "poison")[0]["poison"], Kit.POISON_PER_ORB, "and poisons")
	var g := member(Classes.MAGE)
	fx = orb(g, KIND.SPECIAL)
	assert_eq(fx[0]["hit"], roundi(g.hero.mag * Kit.FREEZE_MULT), "Freeze hits hard")
	assert_eq(with_key(fx, "stall")[0]["stall"], Kit.FREEZE_STALL, "and stalls")
	var c := member(Classes.MECHA)
	assert_eq(orb(c, KIND.SPECIAL)[0]["charge"], roundi(c.charge_per_orb(1) * Kit.CHARGE_MULT))


func test_only_its_own_tiles_do_something_in_on_orb() -> void:
	for role: StringName in Classes.ROSTER:
		for kind: int in [KIND.ATTACK, KIND.HEART, KIND.STAR]:
			assert_eq(orb(member(role), kind), [] as Array[Dictionary], "%s %d" % [role, kind])


# --- Mecha ------------------------------------------------------------------


func mecha(skills: Array = []) -> PartyMember:
	return member(Classes.MECHA, skills)


func test_mecha_charge_caps_and_resets_each_stage() -> void:
	var m := mecha()
	var cap := m.charge_cap()
	assert_eq(cap, roundi(m.hero.atk * Classes.CHARGE_CAP))
	assert_eq(m.add_charge(cap - 5), cap - 5)
	assert_eq(m.add_charge(20), 5, "only up to the cap")
	assert_eq(m.charge, cap)
	m.reset_for_stage()
	assert_eq(m.charge, 0)


func test_mecha_makes_no_swings_of_its_own() -> void:
	assert_eq(mecha().swing_time(), 0.0)
	assert_true(mecha().uses_cannon())
	assert_false(member(Classes.KNIGHT).uses_cannon())


func test_any_chain_fires_the_cannon() -> void:
	assert_true(Kit.fires_cannon(mecha(), 2))
	assert_false(Kit.fires_cannon(mecha(), 1), "a plain match only charges it")
	assert_false(Kit.fires_cannon(member(Classes.KNIGHT), 3), "no cannon")


func test_charge_builds_by_itself_over_time() -> void:
	var m := mecha()
	m.idle_charge(2.0)
	assert_eq(m.charge, floori(m.hero.atk * Classes.IDLE_CHARGE * 2.0))
	m.idle_charge(1000.0)
	assert_eq(m.charge, m.charge_cap(), "up to the cap")


func test_the_cannon_fires_all_charge_times_the_chain() -> void:
	var m := mecha()
	var half := m.charge_to_fire()
	m.add_charge(half)
	var fx := Kit.cannon(m, 2)
	assert_eq(fx[0]["burst"], roundi(half * Classes.cannon_mult(2)))
	assert_has(says(fx), "CANNON!")
	assert_eq(m.charge, 0, "emptied")
	assert_eq(Kit.cannon(m, 3), [] as Array[Dictionary], "nothing to fire")
	m.add_charge(half - 1)
	assert_eq(Kit.cannon(m, 3), [] as Array[Dictionary], "under half a Charge: none (D-026)")
	assert_eq(m.charge, half - 1, "and it keeps building")
	assert_eq(Classes.cannon_mult(99), Classes.CANNON_MULT[-1], "long chains use the last")
