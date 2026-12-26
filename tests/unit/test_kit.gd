# gdlint: disable=max-public-methods
extends GutTest
## Each skill's rule on its own (Kit): what sets it off (any match of its
## tile), how it stacks, and its cap. Battle's side is in test_skills.gd.

const KIND := StackBoard.Kind


func member(role: StringName, skills: Array = []) -> PartyMember:
	var h := Hero.create(role)
	for id: StringName in skills:
		h.skills[id] = true
	return PartyMember.new(h)


func foe() -> Battle.Enemy:
	var e := Battle.Enemy.new()
	e.hp = 1000
	e.max_hp = 1000
	return e


func says(effects: Array[Dictionary]) -> Array:
	return (
		effects
		. filter(func(fx: Dictionary) -> bool: return fx.has("say"))
		. map(func(fx: Dictionary) -> String: return fx["say"])
	)


# --- Knight -----------------------------------------------------------------


func test_fury_stacks_on_any_sword_match() -> void:
	var m := member(Classes.KNIGHT, [&"fury"])
	Kit.on_clear(m, {KIND.HEART: 3, KIND.STAR: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"fury"), 0, "no swords, no stack")
	var fx := Kit.on_clear(m, {KIND.SWORD: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"fury"), 1, "a plain 3-match counts")
	assert_eq(says(fx), ["FURY ×1"])
	Kit.on_clear(m, {KIND.SWORD: 5}, 1, foe())
	assert_eq(m.buffs.stacks(&"fury"), 2, "a bigger match is still one stack")


func test_fury_stacks_to_three_for_four_times_damage() -> void:
	var m := member(Classes.KNIGHT, [&"fury"])
	var mults: Array[float] = []
	for i in 4:
		Kit.on_clear(m, {KIND.SWORD: 5}, 1, foe())
		mults.append(m.strike_mult())
	assert_eq(mults, [2.0, 3.0, 4.0, 4.0] as Array[float], "×2, ×3, ×4, then capped")


func test_fury_resets_its_timer_then_drops_all_at_once() -> void:
	var m := member(Classes.KNIGHT, [&"fury"])
	Kit.on_clear(m, {KIND.SWORD: 3}, 1, foe())
	m.buffs.step(4.0)
	Kit.on_clear(m, {KIND.SWORD: 3}, 1, foe())  # Resets to 5 s.
	m.buffs.step(4.0)
	assert_eq(m.buffs.stacks(&"fury"), 2, "still up: the timer was reset")
	m.buffs.step(1.01)
	assert_eq(m.buffs.stacks(&"fury"), 0, "every stack goes when it runs out")
	assert_eq(m.strike_mult(), 1.0)


func test_without_fury_sword_matches_do_nothing() -> void:
	var m := member(Classes.KNIGHT)
	assert_true(Kit.on_clear(m, {KIND.SWORD: 6}, 3, foe()).is_empty())


func test_onslaught_chained_swords_add_two_and_fury_lasts_longer() -> void:
	var m := member(Classes.KNIGHT, [&"fury", &"onslaught"])
	var fx := Kit.on_clear(m, {KIND.SWORD: 3}, 2, foe())
	assert_eq(m.buffs.stacks(&"fury"), 2, "a chain step with swords: two stacks")
	assert_eq(says(fx), ["FURY ×2"])
	Kit.on_clear(m, {KIND.HEART: 3}, 3, foe())
	assert_eq(m.buffs.stacks(&"fury"), 2, "no swords, no stack")
	m.buffs.clear()
	Kit.on_clear(m, {KIND.SWORD: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"fury"), 1, "not a chain: one stack")
	m.buffs.step(Skills.BUFF_TIME + 0.5)
	assert_eq(m.buffs.stacks(&"fury"), 1, "past 5 s, still up")
	m.buffs.step(Skills.ONSLAUGHT_TIME - Skills.BUFF_TIME)
	assert_eq(m.buffs.stacks(&"fury"), 0, "gone after 8 s")


func test_shield_up_gives_two_guards_that_halve_hits() -> void:
	var m := member(Classes.KNIGHT, [&"shield_up"])
	Kit.on_clear(m, {KIND.SWORD: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"guard"), 0)
	Kit.on_clear(m, {KIND.HEART: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"guard"), 2, "a plain heart match")
	assert_eq(Kit.absorb(m, 20), 10)
	assert_eq(Kit.absorb(m, 20), 10)
	assert_eq(Kit.absorb(m, 20), 20, "used up")


func test_riposte_strikes_and_adds_fury() -> void:
	var m := member(Classes.KNIGHT, [&"riposte"])
	var fx := Kit.on_counter(m)
	var strikes := fx.filter(func(e: Dictionary) -> bool: return e.has("strike"))
	assert_eq(strikes[0]["strike"], m.hero.atk * Skills.RIPOSTE_MULT)
	assert_eq(m.buffs.stacks(&"fury"), 1)
	assert_true(Kit.on_counter(member(Classes.KNIGHT)).is_empty(), "nothing without it")


# --- Mage -------------------------------------------------------------------


func test_chill_stacks_on_the_foe_from_frost_matches() -> void:
	var m := member(Classes.MAGE, [&"chill"])
	var e := foe()
	Kit.on_clear(m, {KIND.SWORD: 3}, 1, e)
	assert_eq(e.buffs.stacks(&"chill"), 0)
	Kit.on_clear(m, {KIND.FROST: 3}, 1, e)
	assert_eq(e.buffs.stacks(&"chill"), 1, "a plain 3-match counts")
	for i in 3:
		Kit.on_clear(m, {KIND.FROST: 3}, 1, e)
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


func test_overload_needs_three_echo_and_a_spell_match() -> void:
	var m := member(Classes.MAGE, [&"echo", &"overload"])
	m.buffs.add(&"echo", 3, 5.0, 2)
	var fx := Kit.on_clear(m, {KIND.LEAF: 4}, 1, foe())
	assert_false(fx.any(func(e: Dictionary) -> bool: return e.has("cast")), "two Echo")
	m.buffs.add(&"echo", 3, 5.0)
	fx = Kit.on_clear(m, {KIND.SWORD: 3}, 1, foe())
	assert_false(fx.any(func(e: Dictionary) -> bool: return e.has("cast")), "not a spell")
	fx = Kit.on_clear(m, {KIND.FROST: 3}, 1, foe())
	var casts := fx.filter(func(e: Dictionary) -> bool: return e.has("cast"))
	assert_eq(casts, [{"cast": KIND.FROST, "mult": Skills.OVERLOAD_MULT}])


# --- Healer -----------------------------------------------------------------


func test_radiance_stacks_from_heart_matches() -> void:
	var m := member(Classes.HEALER, [&"radiance"])
	Kit.on_clear(m, {KIND.FROST: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"radiance"), 0)
	Kit.on_clear(m, {KIND.HEART: 3}, 1, foe())
	assert_eq(m.buffs.stacks(&"radiance"), 1)


func test_judgment_spends_three_radiance_on_a_chain() -> void:
	var m := member(Classes.HEALER, [&"radiance", &"judgment"])
	m.buffs.add(&"radiance", 3, 5.0, 3)
	var fx := Kit.on_clear(m, {KIND.STAR: 3}, 2, foe())
	assert_true(fx.has({"burst": m.hero.mag * Skills.JUDGMENT_MULT, "kind": KIND.HEART}))
	assert_true(fx.has({"break_fill": Skills.JUDGMENT_BREAK}))
	assert_eq(m.buffs.stacks(&"radiance"), 0)


func test_aegis_shield_adds_up_to_its_cap() -> void:
	var m := member(Classes.HEALER, [&"aegis"])
	var share := roundi(m.hero.max_hp * Skills.AEGIS_SHARE)
	Kit.on_clear(m, {KIND.HEART: 4}, 1, foe())
	assert_eq(m.buffs.stacks(&"aegis"), share)
	for i in 3:
		Kit.on_clear(m, {KIND.HEART: 4}, 1, foe())
	assert_eq(m.buffs.stacks(&"aegis"), roundi(m.hero.max_hp * Skills.AEGIS_CAP), "capped")
	assert_eq(Kit.absorb(m, 5), 0, "a small hit is soaked")


func test_renewal_stacks_regen_on_chain_steps() -> void:
	var m := member(Classes.HEALER, [&"aegis", &"renewal"])
	Kit.on_clear(m, {KIND.SWORD: 3}, 2, foe())
	Kit.on_clear(m, {KIND.SWORD: 3}, 3, foe())
	assert_eq(m.buffs.stacks(&"regen"), 2)


# --- Rogue ------------------------------------------------------------------


func test_haste_speeds_up_swings() -> void:
	var m := member(Classes.ROGUE, [&"haste"])
	var base := m.swing_time()
	Kit.on_clear(m, {KIND.HEART: 3}, 1, foe())
	assert_eq(m.swing_time(), base, "no swords, no Haste")
	for i in 3:
		Kit.on_clear(m, {KIND.SWORD: 3}, 1, foe())
	assert_almost_eq(m.swing_time(), base / 2.5, 0.001, "three stacks: 150% faster")


func test_ambush_doubles_swings_on_an_opening() -> void:
	var m := member(Classes.ROGUE, [&"haste", &"ambush"])
	var e := foe()
	assert_eq(Kit.swing_damage(m, e), m.hero.atk)
	e.frost = 1.0
	assert_eq(Kit.swing_damage(m, e), m.hero.atk * 2, "frozen")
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
	Kit.on_clear(m, {KIND.LEAF: 3}, 1, e)
	assert_eq(e.buffs.stacks(&"toxin"), 1)
	Kit.on_clear(m, {KIND.LEAF: 4}, 1, e)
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


func test_no_foe_still_stacks_self_buffs() -> void:
	var m := member(Classes.KNIGHT, [&"fury"])
	Kit.on_clear(m, {KIND.SWORD: 4}, 1, null)
	assert_eq(m.buffs.stacks(&"fury"), 1, "Fury builds while walking between foes")


# Review 1b F8: a frost and thorn clear at 3 Echo said OVERLOAD twice.
func test_overload_says_its_word_once_per_clear() -> void:
	var m := member(Classes.MAGE, [&"echo", &"overload"])
	m.buffs.add(&"echo", 3, 5.0, 3)
	var fx := Kit.on_clear(m, {KIND.FROST: 3, KIND.LEAF: 3}, 1, foe())
	assert_eq(says(fx).count("OVERLOAD!"), 1)
	assert_eq(fx.filter(func(e: Dictionary) -> bool: return e.has("cast")).size(), 2)


# Review 1b F9: Riposte's Fury stack lasts Onslaught's 8 s too.
func test_riposte_fury_uses_onslaughts_time() -> void:
	var m := member(Classes.KNIGHT, [&"fury", &"onslaught", &"riposte"])
	Kit.on_counter(m)
	m.buffs.step(Skills.BUFF_TIME + 0.5)
	assert_eq(m.buffs.stacks(&"fury"), 1, "still up past 5 s")


# --- Mecha ----------------------------------------------------------------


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


func test_plating_cuts_every_hit_while_it_lasts() -> void:
	var m := mecha([&"plating"])
	var fx := Kit.on_clear(m, {KIND.HEART: 3}, 1, foe())
	assert_has(says(fx), "PLATING ×1")
	Kit.on_clear(m, {KIND.HEART: 3}, 1, foe())
	assert_eq(Kit.absorb(m, 100), roundi(100 * (1.0 - 2 * Skills.PLATING_PER_STACK)))
	assert_eq(Kit.absorb(m, 100), roundi(100 * (1.0 - 2 * Skills.PLATING_PER_STACK)), "not used up")


func test_lock_on_raises_the_next_shot_and_is_spent() -> void:
	var m := mecha([&"lock_on"])
	Kit.on_clear(m, {KIND.LEAF: 3}, 1, foe())
	Kit.on_clear(m, {KIND.LEAF: 3}, 1, foe())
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
