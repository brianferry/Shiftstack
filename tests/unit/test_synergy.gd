# gdlint: disable=max-public-methods
extends GutTest
## Synergy: the 5 s window, used-up clears, each kind's resonance and each
## class pair's combo. Pure; Battle's wiring is in test_party.gd.

const KIND := StackBoard.Kind


func member(role: StringName) -> PartyMember:
	return PartyMember.new(Hero.create(role))


func pair(a: StringName, b: StringName) -> Array[PartyMember]:
	return [member(a), member(b)] as Array[PartyMember]


func foe() -> Enemy:
	var e := Enemy.new()
	e.hp = 1000
	e.max_hp = 1000
	return e


func with_key(effects: Array[Dictionary], key: String) -> Array[Dictionary]:
	return effects.filter(func(fx: Dictionary) -> bool: return fx.has(key))


func shouts(effects: Array[Dictionary]) -> Array:
	return with_key(effects, "shout").map(func(fx: Dictionary) -> String: return fx["shout"])


# --- The window ----------------------------------------------------------------


func test_the_same_kind_from_both_within_the_window_resonates_once() -> void:
	var s := Synergy.new()
	assert_eq(s.on_clear(0, {KIND.HEART: 3}), [] as Array[int], "one hero alone")
	s.step(Synergy.WINDOW - 0.1)
	assert_eq(s.on_clear(1, {KIND.HEART: 3, KIND.STAR: 3}), [KIND.HEART] as Array[int])
	assert_eq(s.on_clear(0, {KIND.HEART: 3}), [] as Array[int], "that pair is used up")
	assert_eq(s.on_clear(0, {KIND.STAR: 4}), [KIND.STAR] as Array[int], "the star still waits")


func test_a_clear_older_than_the_window_does_not_resonate() -> void:
	var s := Synergy.new()
	s.on_clear(0, {KIND.ATTACK: 3})
	s.step(Synergy.WINDOW + 0.1)
	assert_eq(s.on_clear(1, {KIND.ATTACK: 3}), [] as Array[int])
	s.step(1.0)
	assert_eq(s.on_clear(0, {KIND.ATTACK: 3}), [KIND.ATTACK] as Array[int], "the newer one does")


func test_the_same_hero_twice_never_resonates() -> void:
	var s := Synergy.new()
	s.on_clear(0, {KIND.ATTACK: 3})
	assert_eq(s.on_clear(0, {KIND.ATTACK: 3}), [] as Array[int])
	s.reset()
	assert_eq(s.on_clear(1, {KIND.ATTACK: 3}), [] as Array[int], "reset forgets")


# --- Resonance -------------------------------------------------------------------


func test_attack_resonance_surges_both_heroes_damage() -> void:
	var p := pair(Classes.HEALER, Classes.ROGUE)
	Synergy.resonate(p, KIND.ATTACK, foe(), 0)
	for m in p:
		assert_eq(Synergy.damage_mult(m, false), Synergy.SURGE_MULT)
		assert_almost_eq(DualKit.damage_mult(p, 0, null, false), Synergy.SURGE_MULT, 0.001)


func test_heart_resonance_heals_both() -> void:
	var p := pair(Classes.KNIGHT, Classes.MAGE)
	var heals := with_key(Synergy.resonate(p, KIND.HEART, foe(), 0), "heal")
	assert_eq(heals.size(), 2)
	assert_eq(heals[1]["heal"], roundi(p[1].hero.max_hp * Synergy.HEAL_SHARE))


func test_defense_resonance_wards_both_and_never_lowers_a_ward() -> void:
	var p := pair(Classes.MAGE, Classes.ROGUE)
	var full := 999
	p[1].buffs.add(&"ward", full, Kit.WARD_TIME, full)
	Synergy.resonate(p, KIND.DEFENSE, foe(), 0)
	assert_eq(p[0].buffs.stacks(&"ward"), roundi(p[0].hero.max_hp * Synergy.WARD_SHARE))
	assert_eq(p[1].buffs.stacks(&"ward"), full, "over the cap already: kept, not grown")


func test_special_resonance_fills_the_break_gauge_and_star_raises_exp() -> void:
	var p := pair(Classes.MAGE, Classes.ROGUE)
	var fills := with_key(Synergy.resonate(p, KIND.SPECIAL, foe(), 0), "break_fill")
	assert_eq(fills.size(), 1, "once, not per hero")
	assert_eq(fills[0]["break_fill"], Synergy.BREAK_CHUNK)
	Synergy.resonate(p, KIND.STAR, foe(), 0)
	assert_eq(Synergy.exp_mult(p[1]), Synergy.INSIGHT_MULT)


# --- Combos ------------------------------------------------------------------------


func test_every_pair_of_classes_has_one_combo() -> void:
	var names := {}
	for a in Classes.ROSTER:
		for b in Classes.ROSTER:
			var c := Synergy.combo(a, b)
			if a == b:
				assert_true(c.is_empty())
				continue
			assert_false(c.is_empty(), "%s + %s" % [a, b])
			assert_eq(c, Synergy.combo(b, a), "either order")
			names[c["name"]] = true
	assert_eq(names.size(), 10, "five classes: ten pairs (D-026)")


func test_holy_bulwark_shields_the_knight_and_softens_hits_on_both() -> void:
	var p := pair(Classes.HEALER, Classes.KNIGHT)
	var out := Synergy.resonate(p, KIND.HEART, foe(), 0)
	assert_eq(shouts(out), ["HOLY BULWARK!"])
	assert_eq(p[1].buffs.stacks(&"ward"), roundi(p[1].hero.max_hp * Synergy.HOLY_WARD))
	for i in 2:
		assert_almost_eq(DualKit.hit_mult(p, null, i), Synergy.HOLY_MULT, 0.001)
	assert_eq(shouts(Synergy.resonate(p, KIND.STAR, foe(), 0)), [], "not on stars")


func test_iron_frost_stalls_only_while_the_knight_is_targeted() -> void:
	var p := pair(Classes.MAGE, Classes.KNIGHT)
	assert_eq(
		with_key(Synergy.resonate(p, KIND.ATTACK, foe(), 0), "stall"), [] as Array[Dictionary]
	)
	var out := Synergy.resonate(p, KIND.ATTACK, foe(), 1)
	assert_eq(with_key(out, "stall")[0]["stall"], Synergy.IRON_FROST_STALL)
	assert_eq(shouts(out), ["IRON FROST!"])
	assert_eq(shouts(Synergy.resonate(p, KIND.ATTACK, null, 1)), [], "no foe, no stall")


func test_opening_gives_the_rogue_three_sure_crits() -> void:
	var p := pair(Classes.KNIGHT, Classes.ROGUE)
	Synergy.resonate(p, KIND.ATTACK, foe(), 0)
	var rogue := p[1]
	for i in Synergy.OPENING_CRITS:
		assert_true(DualKit.backstabs(rogue, false, null), "crit %d" % i)
	assert_false(DualKit.backstabs(rogue, false, null), "spent")
	var q := pair(Classes.KNIGHT, Classes.ROGUE)
	Synergy.resonate(q, KIND.ATTACK, foe(), 1)
	assert_false(q[1].buffs.has(&"opening"), "not while the Rogue is targeted")


func test_clarity_powers_the_mages_spells() -> void:
	var p := pair(Classes.MAGE, Classes.HEALER)
	assert_eq(shouts(Synergy.resonate(p, KIND.HEART, foe(), 0)), ["CLARITY!"])
	assert_almost_eq(Synergy.damage_mult(p[0], true), Synergy.CLARITY_MULT, 0.001)
	assert_eq(Synergy.damage_mult(p[0], false), 1.0, "spells only")


func test_second_wind_makes_the_rogues_next_dodge_certain() -> void:
	var p := pair(Classes.HEALER, Classes.ROGUE)
	Synergy.resonate(p, KIND.HEART, foe(), 0)
	var dice := FixedDice.new()
	dice.value = 0.999
	assert_true(Kit.dodges(p[1], dice), "even on the worst roll")


func test_crossfire_chills_and_poisons_the_foe() -> void:
	var p := pair(Classes.ROGUE, Classes.MAGE)
	var e := foe()
	var out := Synergy.resonate(p, KIND.SPECIAL, e, 0)
	assert_eq(shouts(out), ["CROSSFIRE!"])
	assert_eq(e.buffs.stacks(&"chill"), 1)
	assert_eq(e.buffs.stacks(&"toxin"), 1)
	var poison := with_key(out, "poison")
	assert_eq(poison[0]["slot"], 0, "the Rogue's poison")


func test_iron_wall_plates_both_heroes() -> void:
	var p := pair(Classes.KNIGHT, Classes.MECHA)
	var out := Synergy.resonate(p, KIND.DEFENSE, foe(), 0)
	assert_eq(shouts(out), ["IRON WALL!"])
	for m in p:
		assert_eq(m.buffs.stacks(&"plating"), 1, m.hero.role)
	p[0].buffs.remove(&"ward")  # GUARD's ward, apart from the plate.
	assert_eq(Kit.absorb(p[0], 100), roundi(100 * (1.0 - Skills.PLATING_PER_STACK)), "hits cut")
	p[1].buffs.add(&"plating", 3, 5.0, 1)  # The Mecha's own plates: two now.
	Synergy.resonate(p, KIND.DEFENSE, foe(), 0)
	assert_eq(p[1].buffs.stacks(&"plating"), 2, "a plate for one with none; more never stacks")


func test_repair_cycle_fills_a_quarter_of_the_charge() -> void:
	var p := pair(Classes.MECHA, Classes.HEALER)
	var out := Synergy.resonate(p, KIND.HEART, foe(), 0)
	assert_eq(shouts(out), ["REPAIR CYCLE!"])
	var gain := with_key(out, "charge")[0]
	assert_eq([gain["slot"], gain["charge"]], [0, roundi(p[0].charge_cap() * Synergy.REPAIR_SHARE)])
	assert_eq(shouts(Synergy.resonate(p, KIND.HEART, null, 0)), [], "no foe, no charge")


func test_arc_charge_arms_the_next_shot() -> void:
	var p := pair(Classes.MAGE, Classes.MECHA)
	assert_eq(shouts(Synergy.resonate(p, KIND.SPECIAL, foe(), 0)), ["ARC CHARGE!"])
	assert_true(p[1].buffs.has(&"arc"), "on the Mecha")


func test_shrapnel_poisons_the_foe_with_the_rogue_s_poison() -> void:
	var p := pair(Classes.MECHA, Classes.ROGUE)
	var out := Synergy.resonate(p, KIND.ATTACK, foe(), 0)
	assert_eq(shouts(out), ["SHRAPNEL!"])
	var poison := with_key(out, "poison")[0]
	assert_eq([poison["slot"], poison["poison"]], [1, Synergy.SHRAPNEL_POISON])


func test_the_new_buffs_have_words_for_the_panels() -> void:
	for id: StringName in [&"surge", &"insight", &"holy", &"opening", &"clarity"]:
		assert_true(PartyMember.BUFF_WORDS.has(id), id)
		assert_ne(DualKit.buff_now(id, 1), "", id)


# Phase 4 review F1: an Evade orb must not lower Second Wind's sure dodge.
func test_second_wind_survives_a_later_evade_orb() -> void:
	var p := pair(Classes.HEALER, Classes.ROGUE)
	Synergy.resonate(p, KIND.HEART, null, 0)
	Kit.on_orb(p[1], KIND.DEFENSE, 1)
	assert_eq(p[1].buffs.stacks(&"dodge"), Synergy.SECOND_WIND_EVADE)


# Phase 4 review F7: one clear fires a pair's combo once, and Holy Bulwark's
# Shield goes up to the Knight's own cap.
func test_a_combo_fires_once_and_holy_uses_the_shield_cap() -> void:
	var p := pair(Classes.HEALER, Classes.KNIGHT)
	var first := Synergy.resonate(p, KIND.HEART, foe(), 0)
	var second := Synergy.resonate(p, KIND.DEFENSE, foe(), 0, false)
	assert_eq(shouts(first), ["HOLY BULWARK!"])
	assert_eq(shouts(second), [], "not again")
	var k := p[1]
	k.buffs.clear()
	var thirty := roundi(k.hero.max_hp * Synergy.WARD_CAP)
	k.buffs.add(&"ward", 999, Kit.WARD_TIME, thirty)
	Synergy.resonate(p, KIND.HEART, foe(), 0)
	assert_gt(k.buffs.stacks(&"ward"), thirty, "past 30%: the Shield's 40% cap")
	assert_lte(k.buffs.stacks(&"ward"), roundi(k.hero.max_hp * Kit.SHIELD_CAP))


func test_a_clear_gives_one_feed_line_then_each_resonance_and_one_combo() -> void:
	var s := Synergy.new()
	var p := pair(Classes.HEALER, Classes.KNIGHT)
	var kinds := {KIND.HEART: 3, KIND.DEFENSE: 3}
	assert_eq(s.clear(0, kinds, p, foe(), 0), [] as Array[Dictionary], "alone so far")
	var out := s.clear(1, kinds, p, foe(), 0)
	assert_eq(out[0], {"feed": "MEND + GUARD! both matched"})
	assert_eq(shouts(out), ["HOLY BULWARK!"], "once")
	assert_eq(with_key(out, "heal").size(), 2, "MEND on both")
