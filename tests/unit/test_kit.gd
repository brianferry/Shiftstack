# gdlint: disable=max-public-methods
extends GutTest
## Each class's tile effects and each skill's rule on its own (Kit): what
## sets it off (any match of its tile), how it stacks, and its cap. Chance
## rules get fixed dice. Battle's side is in test_skills.gd.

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
	var bound := member(Classes.MAGE, [&"frostbind"])
	var fx := Kit.on_orb(bound, KIND.DEFENSE, 1, 1, true)
	assert_eq(fx[0]["stall"], Kit.STALL_PER_ORB * Skills.FROSTBIND_MULT, "Frostbind, partner next")


func test_mecha_plates_come_from_plate_matches() -> void:
	var m := member(Classes.MECHA)
	assert_has(says(Kit.on_clear(m, {KIND.DEFENSE: 3}, 1, foe())), "PLATING ×1")
	Kit.on_clear(m, {KIND.DEFENSE: 3}, 1, foe())
	assert_eq(Kit.absorb(m, 100), roundi(100 * (1.0 - 2 * Skills.PLATING_PER_STACK)))
	assert_eq(Kit.absorb(m, 100), roundi(100 * (1.0 - 2 * Skills.PLATING_PER_STACK)), "not used up")
	for i in 5:
		Kit.on_clear(m, {KIND.DEFENSE: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"plating"), Skills.MAX_STACKS)
	var b := member(Classes.MECHA, [&"bulwark"])
	for i in 6:
		Kit.on_clear(b, {KIND.DEFENSE: 3}, 1, foe())
	assert_eq(b.buffs.stacks(&"plating"), Skills.BULWARK_CAP, "Bulwark: more plates")
	assert_almost_eq(b.buffs.left(&"plating"), Skills.BULWARK_TIME, 0.01, "and longer")


func test_each_classs_special_tile_is_its_signature() -> void:
	var k := member(Classes.KNIGHT)
	assert_eq(orb(k, KIND.SPECIAL, 2)[0]["hit"], roundi(k.hero.atk * 2 * Kit.BASH_MULT), "Bash")
	assert_eq(orb(k, KIND.SPECIAL, 1)[1]["stall"], Kit.BASH_STALL, "and stuns")
	assert_has(Kit.on_clear(k, {KIND.SPECIAL: 3}, 1, foe()), {"break_fill": 1}, "Bash knocks")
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


func test_casts_multiply_an_orbs_effect() -> void:
	var g := member(Classes.MAGE)
	var fx := Kit.on_orb(g, KIND.SPECIAL, 1, 2)
	assert_eq(fx[0]["hit"], roundi(g.hero.mag * 2 * Kit.FREEZE_MULT))
	assert_eq(fx[1]["stall"], Kit.FREEZE_STALL * 2)


func test_only_its_own_tiles_do_something_in_on_orb() -> void:
	for role: StringName in Classes.ROSTER:
		for kind: int in [KIND.ATTACK, KIND.HEART, KIND.STAR]:
			assert_eq(orb(member(role), kind), [] as Array[Dictionary], "%s %d" % [role, kind])


# --- Knight -----------------------------------------------------------------


func test_rage_stacks_to_five_on_attack_matches_and_speeds_swings() -> void:
	var m := member(Classes.KNIGHT, [&"rage"])
	var base := m.swing_time()
	Kit.on_clear(m, {KIND.HEART: 3}, 1, foe())
	assert_false(m.buffs.has(&"rage"), "no attacks, no Rage")
	for i in 7:
		Kit.on_clear(m, {KIND.ATTACK: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"rage"), Skills.RAGE_CAP)
	assert_almost_eq(m.swing_time(), base / (1.0 + Skills.RAGE_PER_STACK * 5), 0.001)
	m.buffs.step(Skills.LONG_TIME - 0.5)
	assert_true(m.buffs.has(&"rage"), "lasts 10 s")


func test_rage_makes_strikes_and_swings_harder_per_stack() -> void:
	var m := member(Classes.KNIGHT, [&"rage"])
	assert_eq(Kit.rage_mult(m), 1.0)
	m.buffs.add(&"rage", Skills.RAGE_CAP, 10.0, 2)
	assert_almost_eq(Kit.rage_mult(m), 1.0 + 2 * Skills.RAGE_DAMAGE_PER_STACK, 0.001)
	var foe := Enemy.new()
	assert_eq(Kit.swing_damage(m, foe), roundi(m.hero.atk * Kit.rage_mult(m)))


func test_cleave_crits_only_while_enraged() -> void:
	var m := member(Classes.KNIGHT, [&"rage", &"cleave"])
	assert_eq(Kit.crit_mult(m, sure(true)), 1.0, "no Rage, no crit")
	m.buffs.add(&"rage", Skills.RAGE_CAP, 10.0, 2)
	assert_eq(Kit.crit_mult(m, sure(true)), Skills.CRIT_MULT)
	assert_eq(Kit.crit_mult(m, sure(false)), 1.0)
	var no_cleave := member(Classes.KNIGHT, [&"rage"])
	no_cleave.buffs.add(&"rage", Skills.RAGE_CAP, 10.0, 5)
	assert_eq(Kit.crit_mult(no_cleave, sure(true)), 1.0, "Cleave is what crits")
	var r := FixedDice.new()
	r.value = Skills.CLEAVE_CHANCE - 0.01
	m.buffs.add(&"rage", Skills.RAGE_CAP, 10.0, -1)
	assert_eq(Kit.crit_mult(m, r), Skills.CRIT_MULT, "one stack is enough: the notes' flat 50%")
	r.value = Skills.CLEAVE_CHANCE + 0.01
	assert_eq(Kit.crit_mult(m, r), 1.0)


func test_fortify_sends_back_part_of_each_hit() -> void:
	var m := member(Classes.KNIGHT, [&"fortify"])
	assert_eq(Kit.reflected(m, 100), 0)
	for i in 7:
		Kit.on_clear(m, {KIND.DEFENSE: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"fortify"), Skills.FORTIFY_CAP)
	assert_eq(Kit.reflected(m, 100), roundi(100 * Skills.FORTIFY_PER_STACK * 5))


func test_tower_restarts_fortify_on_a_heal() -> void:
	var m := member(Classes.KNIGHT, [&"fortify", &"tower"])
	Kit.on_clear(m, {KIND.DEFENSE: 3}, 1, foe())
	m.buffs.step(8.0)
	Kit.on_heal(m)
	assert_almost_eq(m.buffs.left(&"fortify"), Skills.LONG_TIME, 0.01)
	assert_eq(m.buffs.stacks(&"fortify"), 1, "the timer, not the stacks")
	var plain := member(Classes.KNIGHT, [&"fortify"])
	Kit.on_clear(plain, {KIND.DEFENSE: 3}, 1, foe())
	plain.buffs.step(8.0)
	Kit.on_heal(plain)
	assert_almost_eq(plain.buffs.left(&"fortify"), 2.0, 0.01, "no Tower, no refresh")


func test_taunt_is_set_by_a_shield_match_and_spent_once() -> void:
	var m := member(Classes.KNIGHT, [&"taunt"])
	assert_false(Kit.taunts(m))
	assert_has(says(Kit.on_clear(m, {KIND.DEFENSE: 3}, 1, foe())), "TAUNT")
	assert_true(Kit.taunts(m))
	assert_false(Kit.taunts(m), "spent")


func test_no_foe_still_stacks_self_buffs() -> void:
	var m := member(Classes.KNIGHT, [&"rage"])
	Kit.on_clear(m, {KIND.ATTACK: 4}, 1, null)
	assert_eq(m.buffs.stacks(&"rage"), 1, "Rage builds while walking between foes")


# --- Healer -----------------------------------------------------------------


func test_zeal_gives_attack_orbs_a_chance_to_strike_again() -> void:
	var m := member(Classes.HEALER, [&"zeal"])
	assert_false(Kit.zeal_procs(m, sure(true)), "no Zeal yet")
	assert_has(says(Kit.on_clear(m, {KIND.ATTACK: 3}, 1, foe())), "ZEAL")
	assert_true(Kit.zeal_procs(m, sure(true)))
	assert_false(Kit.zeal_procs(m, sure(false)))
	m.buffs.step(Skills.LONG_TIME + 0.1)
	assert_false(Kit.zeal_procs(m, sure(true)), "gone after 10 s")


func test_volley_may_cast_attacks_three_to_five_times() -> void:
	var m := member(Classes.HEALER, [&"zeal", &"volley"])
	var fx := Kit.on_clear(m, {KIND.ATTACK: 3}, 1, foe(), sure(true))
	var cast: Dictionary = with_key(fx, "cast")[0]
	assert_eq(cast["cast"], KIND.ATTACK)
	assert_between(cast["mult"], Skills.VOLLEY_MIN, Skills.VOLLEY_MAX)
	fx = Kit.on_clear(m, {KIND.ATTACK: 3}, 1, foe(), sure(false))
	assert_true(with_key(fx, "cast").is_empty(), "a failed roll: no volley")
	fx = Kit.on_clear(m, {KIND.HEART: 3}, 1, foe(), sure(true))
	assert_true(with_key(fx, "cast").is_empty(), "attacks only")


func test_overflow_deals_bubble_past_full() -> void:
	var m := member(Classes.HEALER, [&"overflow"])
	var cap := roundi(m.hero.max_hp * Kit.BUBBLE_CAP)
	m.buffs.add(&"ward", cap, 10.0, cap - 1)
	var fx := orb(m, KIND.DEFENSE, 3)
	var add := roundi(m.hero.max_hp * Kit.BUBBLE_PER_ORB * 3)
	assert_eq(with_key(fx, "burst")[0]["burst"], add - 1, "all but the 1 HP that fit")
	assert_has(says(fx), "OVERFLOW")
	var plain := member(Classes.HEALER)
	plain.buffs.add(&"ward", cap, 10.0, cap)
	assert_true(with_key(orb(plain, KIND.DEFENSE), "burst").is_empty(), "no Overflow")


func test_reflect_sends_back_half_while_a_bubble_is_up() -> void:
	var m := member(Classes.HEALER, [&"overflow", &"reflect"])
	assert_eq(Kit.reflected(m, 40), 0, "no Bubble")
	orb(m, KIND.DEFENSE)
	assert_eq(Kit.reflected(m, 40), roundi(40 * Skills.REFLECT_SHARE))


# --- Mage -------------------------------------------------------------------


func test_chill_stacks_on_the_foe_from_freeze_matches() -> void:
	var m := member(Classes.MAGE, [&"chill"])
	var e := foe()
	Kit.on_clear(m, {KIND.ATTACK: 3}, 1, e)
	assert_eq(e.buffs.stacks(&"chill"), 0)
	Kit.on_clear(m, {KIND.SPECIAL: 3}, 1, e)
	assert_eq(e.buffs.stacks(&"chill"), 1, "a plain 3-match counts")
	for i in 3:
		Kit.on_clear(m, {KIND.SPECIAL: 3}, 1, e)
	assert_eq(e.buffs.stacks(&"chill"), 3, "capped at three")
	assert_almost_eq(m.spell_mult(e.buffs), 1.75, 0.001)


func test_shatter_needs_three_chill_and_a_chain() -> void:
	var m := member(Classes.MAGE, [&"chill", &"shatter"])
	var e := foe()
	e.buffs.add(&"chill", 3, 5.0, 2)
	assert_true(Kit.on_clear(m, {KIND.STAR: 3}, 2, e).is_empty(), "two stacks: nothing")
	e.buffs.add(&"chill", 3, 5.0)
	assert_true(Kit.on_clear(m, {KIND.STAR: 3}, 1, e).is_empty(), "not a chain")
	var fx := Kit.on_clear(m, {KIND.STAR: 3}, 2, e)
	assert_eq(fx[0]["burst"], m.hero.mag * Skills.SHATTER_MULT)
	assert_eq(e.buffs.stacks(&"chill"), 0, "the chill is spent")


func test_echo_stacks_on_chain_steps() -> void:
	var m := member(Classes.MAGE, [&"echo"])
	Kit.on_clear(m, {KIND.HEART: 6}, 1, foe())
	assert_eq(m.buffs.stacks(&"echo"), 0, "a big clear isn't a chain")
	for chain in [2, 3, 4, 5]:
		Kit.on_clear(m, {KIND.HEART: 3}, chain, foe())
	assert_eq(m.buffs.stacks(&"echo"), 3)
	assert_almost_eq(m.spell_mult(null), 2.5, 0.001)


func test_overload_needs_three_echo_and_a_freeze_match() -> void:
	var m := member(Classes.MAGE, [&"echo", &"overload"])
	m.buffs.add(&"echo", 3, 5.0, 2)
	var fx := Kit.on_clear(m, {KIND.SPECIAL: 4}, 1, foe())
	assert_false(fx.any(func(e: Dictionary) -> bool: return e.has("cast")), "two Echo")
	m.buffs.add(&"echo", 3, 5.0)
	fx = Kit.on_clear(m, {KIND.DEFENSE: 3}, 1, foe())
	assert_false(fx.any(func(e: Dictionary) -> bool: return e.has("cast")), "not a freeze")
	fx = Kit.on_clear(m, {KIND.SPECIAL: 3}, 1, foe())
	var casts := fx.filter(func(e: Dictionary) -> bool: return e.has("cast"))
	assert_eq(casts, [{"cast": KIND.SPECIAL, "mult": Skills.OVERLOAD_MULT}])
	assert_eq(says(fx).count("OVERLOAD!"), 1)


# --- Rogue ------------------------------------------------------------------


func test_haste_speeds_up_swings() -> void:
	var m := member(Classes.ROGUE, [&"haste"])
	var base := m.swing_time()
	Kit.on_clear(m, {KIND.HEART: 3}, 1, foe())
	assert_eq(m.swing_time(), base, "no swords, no Haste")
	for i in 3:
		Kit.on_clear(m, {KIND.ATTACK: 3}, 1, foe())
	assert_almost_eq(m.swing_time(), base / 2.5, 0.001, "three stacks: 150% faster")


func test_ambush_doubles_swings_on_an_opening() -> void:
	var m := member(Classes.ROGUE, [&"haste", &"ambush"])
	var e := foe()
	assert_eq(Kit.swing_damage(m, e), m.hero.atk)
	e.frost = 1.0
	assert_eq(Kit.swing_damage(m, e), m.hero.atk * 2, "stalled")
	e.frost = 0.0
	e.stagger = 1.0
	assert_eq(Kit.swing_damage(m, e), m.hero.atk * 2, "staggered")


func test_ambush_every_third_swing_at_three_haste() -> void:
	var m := member(Classes.ROGUE, [&"haste", &"ambush"])
	m.buffs.add(&"haste", 3, 5.0, 3)
	var e := foe()
	var hits: Array[int] = []
	for i in 6:
		hits.append(Kit.swing_damage(m, e))
	var a := m.hero.atk
	assert_eq(hits, [a, a, a * 2, a, a, a * 2] as Array[int])


func test_toxin_stacks_poison() -> void:
	var m := member(Classes.ROGUE, [&"toxin"])
	var e := foe()
	Kit.on_clear(m, {KIND.SPECIAL: 3}, 1, e)
	assert_eq(e.buffs.stacks(&"toxin"), 1)
	Kit.on_clear(m, {KIND.SPECIAL: 4}, 1, e)
	assert_eq(e.buffs.stacks(&"toxin"), 3, "a big clear adds two")
	assert_eq(Kit.poison_tick(m.hero.mag, 3), maxi(1, floori(m.hero.mag / 4.0)) * 3)


func test_rupture_bursts_the_remaining_poison() -> void:
	var m := member(Classes.ROGUE, [&"toxin", &"rupture"])
	var e := foe()
	e.poison = 2.0
	e.buffs.add(&"toxin", 3, 6.0, 2)
	assert_true(says(Kit.on_clear(m, {KIND.STAR: 3}, 2, e)).is_empty(), "a chain of 2 isn't enough")
	var ticks := ceili(2.0 / Battle.POISON_TICK)
	var expect := roundi(ticks * Kit.poison_tick(m.hero.mag, 2) * Skills.RUPTURE_MULT)
	var fx := Kit.on_clear(m, {KIND.STAR: 3}, 3, e)
	assert_eq(fx[0]["burst"], expect)
	assert_eq(e.poison, 0.0)
	assert_eq(e.buffs.stacks(&"toxin"), 0)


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
	m.add_charge(40)
	var fx := Kit.cannon(m, 2)
	assert_eq(fx[0]["burst"], roundi(40 * Classes.cannon_mult(2)))
	assert_has(says(fx), "CANNON!")
	assert_eq(m.charge, 0, "emptied")
	assert_eq(Kit.cannon(m, 3), [] as Array[Dictionary], "nothing to fire")
	assert_eq(Classes.cannon_mult(99), Classes.CANNON_MULT[-1], "long chains use the last")


func test_lock_on_raises_the_next_shot_and_is_spent() -> void:
	var m := mecha([&"lock_on"])
	Kit.on_clear(m, {KIND.SPECIAL: 3}, 1, foe())
	Kit.on_clear(m, {KIND.SPECIAL: 3}, 1, foe())
	m.add_charge(40)
	var fx := Kit.cannon(m, 2)
	var lock := 1.0 + 2 * Skills.LOCK_PER_STACK
	assert_eq(fx[0]["burst"], roundi(40 * Classes.cannon_mult(2) * lock))
	assert_eq(m.buffs.stacks(&"lock"), 0, "spent")


func test_barrage_fires_a_half_second_shot_on_a_long_chain() -> void:
	var m := mecha([&"lock_on", &"barrage"])
	m.add_charge(40)
	var short := Kit.cannon(m, 2)
	assert_eq(short.filter(func(e: Dictionary) -> bool: return e.has("burst")).size(), 1)
	m.add_charge(40)
	var fx := Kit.cannon(m, Skills.BARRAGE_CHAIN)
	var bursts := fx.filter(func(e: Dictionary) -> bool: return e.has("burst"))
	assert_eq(bursts.size(), 2)
	assert_eq(bursts[1]["burst"], roundi(bursts[0]["burst"] * Skills.BARRAGE_MULT))
	assert_has(says(fx), "BARRAGE!")
