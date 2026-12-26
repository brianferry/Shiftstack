# gdlint: disable=max-public-methods
extends GutTest
## The skill trees' rules, and each class's skills and traits acting in a real
## battle. The rules each skill follows (triggers, stacks, timers) are in
## test_kit.gd; these check that Battle carries them out.

const KIND := StackBoard.Kind

var battle: Battle
var hero: Hero


func before_each() -> void:
	start_as(Classes.KNIGHT)


func start_as(role: StringName) -> void:
	hero = Hero.create(role)
	if battle != null:
		battle.free()
	battle = Battle.new()
	add_child(battle)
	battle.set_process(false)
	battle.start_stage(1, hero)
	battle.active = true


func after_each() -> void:
	battle.free()
	battle = null


## Learns skills directly, bypassing points and order, for effect tests.
func give(ids: Array) -> void:
	for id: StringName in ids:
		hero.skills[id] = true


func enter_fight() -> void:
	for i in roundi((Battle.WALK_TIME + 0.05) * 60.0):
		battle.step(1.0 / 60.0)
	assert_eq(battle.phase, Battle.Phase.FIGHT)
	battle.party[0].auto_t = 1000.0
	battle.enemy.every = 1000.0
	battle.enemy.clock = 0.0
	battle.enemy.hp = 100000
	battle.enemy.max_hp = 100000


## Clears `n` tiles of `kind` at `chain`, and lets the orbs land.
func land(kind: int, n: int = 1, chain: int = 1) -> void:
	var tiles := []
	for i in n:
		tiles.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	battle.feed(tiles, chain)
	settle()


func settle() -> void:
	for i in roundi((Battle.ORB_FLIGHT + 0.05) * 60.0):
		battle.step(1.0 / 60.0)


func damage_from(kind: int, n: int = 1, chain: int = 1) -> int:
	var before := battle.enemy.hp
	land(kind, n, chain)
	return before - battle.enemy.hp


# --- Tree rules -------------------------------------------------------------


func test_each_class_has_two_branches_of_two_tiers() -> void:
	for role in Classes.PLAYABLE:
		var branches := Skills.branches(role)
		assert_eq(branches.size(), 2, "%s branches" % role)
		for b in branches:
			assert_ne(Skills.branch_name(role, b), "")
			for t in range(1, Skills.TIERS + 1):
				assert_ne(Skills.at(role, b, t), &"", "%s branch %d tier %d" % [role, b, t])
	assert_eq(Skills.TIERS, 2, "two deep")
	var dual_classes := Classes.PLAYABLE.filter(
		func(r: StringName) -> bool: return r not in Classes.NORMAL_ONLY
	)
	var team := dual_classes.size() + 1  # A tier 1 each, and the shared Autopilot.
	assert_eq(Skills.SKILLS.size(), Classes.PLAYABLE.size() * 2 * Skills.TIERS + team)


func test_dual_adds_a_team_tree_for_every_dual_class() -> void:
	for role in Classes.PLAYABLE:
		var branches := Skills.branches(role, true)
		if role in Classes.NORMAL_ONLY:
			assert_eq(branches.size(), 2, "%s plays Normal only: no Team tree" % role)
			continue
		assert_eq(branches, [0, 1, Skills.TEAM] as Array[int], role)
		assert_eq(Skills.branch_name(role, Skills.TEAM), "Team")
		assert_ne(Skills.at(role, Skills.TEAM, 1), &"", "%s has its own team skill" % role)
		assert_eq(Skills.at(role, Skills.TEAM, 2), &"autopilot")
		assert_true(Skills.belongs(role, &"autopilot"))
	assert_false(Skills.belongs(Classes.MECHA, &"autopilot"))
	assert_false(Skills.belongs(Classes.KNIGHT, &"kinship"), "another class's team skill")


func test_autopilot_needs_the_classs_own_team_skill_first() -> void:
	var h := Hero.create(Classes.MAGE)
	h.skill_points = 2
	assert_eq(Skills.locked_reason(h, &"autopilot"), "Learn Frostbind first")
	assert_true(Skills.learn(h, &"frostbind"))
	assert_true(Skills.learn(h, &"autopilot"))


func test_every_skill_has_an_icon_and_text() -> void:
	for id: StringName in Skills.SKILLS:
		var s: Dictionary = Skills.SKILLS[id]
		assert_true(
			ResourceLoader.exists(
				"res://assets/sprites/kenney_tiny_dungeon/skills/%s.png" % s["icon"]
			),
			"%s icon" % id
		)
		assert_gt(String(s["text"]).length(), 10)


func test_learning_spends_a_point() -> void:
	hero.skill_points = 2
	assert_true(Skills.learn(hero, &"fury"))
	assert_true(hero.has_skill(&"fury"))
	assert_eq(hero.skill_points, 1)


func test_refusals_change_nothing() -> void:
	assert_false(Skills.learn(hero, &"fury"), "no points")
	assert_eq(Skills.locked_reason(hero, &"fury"), "No skill points")
	hero.skill_points = 3
	assert_false(Skills.learn(hero, &"onslaught"), "tier 2 needs tier 1")
	assert_eq(Skills.locked_reason(hero, &"onslaught"), "Learn Fury first")
	Skills.learn(hero, &"fury")
	assert_false(Skills.learn(hero, &"fury"), "already learned")
	assert_eq(Skills.locked_reason(hero, &"fury"), "Already learned")
	assert_false(Skills.learn(hero, &"chill"), "another class's skill")
	assert_eq(Skills.locked_reason(hero, &"chill"), "Another class's skill")
	assert_false(Skills.learn(hero, &"nope"))
	assert_eq(hero.skill_points, 2)
	assert_eq(hero.skills.keys(), [&"fury"])


func test_a_branch_is_learned_in_order() -> void:
	hero.skill_points = Skills.TIERS
	for t in range(1, Skills.TIERS + 1):
		var id := Skills.at(Classes.KNIGHT, 1, t)
		assert_true(Skills.learn(hero, id), id)
	assert_eq(hero.skill_points, 0)


func test_a_save_keeps_only_its_classs_skills() -> void:
	var h := Hero.from_dict({"role": "mage", "skills": ["chill", "fury", "keen_edge"]})
	assert_eq(h.role, Classes.MAGE)
	assert_true(h.has_skill(&"chill"))
	assert_false(h.has_skill(&"fury"), "a Knight skill is dropped")
	assert_false(h.has_skill(&"keen_edge"), "an old skill is dropped")


# --- Knight -----------------------------------------------------------------


func test_fury_doubles_then_quadruples_strikes() -> void:
	enter_fight()
	var base := damage_from(KIND.SWORD)
	give([&"fury"])
	var four := damage_from(KIND.SWORD, 4)  # One stack: this clear's orbs are ×2.
	assert_eq(four, base * 4 * 2, "the 4-sword clear itself hits ×2")
	land(KIND.SWORD, 4)
	land(KIND.SWORD, 4)
	assert_eq(battle.party[0].buffs.stacks(&"fury"), 3)
	assert_eq(damage_from(KIND.SWORD), base * 4, "×4 at three stacks")


func test_fury_strikes_show_their_multiplier_where_they_land() -> void:
	enter_fight()
	give([&"fury"])
	land(KIND.SWORD, 3)  # One stack: this clear's orbs are ×2.
	var texts: Array = battle._floats.map(func(f: Dictionary) -> String: return f["text"])
	assert_true(texts.any(func(t: String) -> bool: return t.ends_with(" (×2)")), str(texts))
	assert_string_contains(CombatFeed.describe(battle.events.entries()[0]), "FURY ×1")


func test_fury_drops_after_five_seconds() -> void:
	enter_fight()
	give([&"fury"])
	land(KIND.SWORD, 4)
	for i in roundi(Skills.BUFF_TIME * 60.0):
		battle.step(1.0 / 60.0)
	assert_eq(battle.party[0].buffs.stacks(&"fury"), 0, "gone after 5 s")


func test_fury_raises_the_swing() -> void:
	enter_fight()
	give([&"fury"])
	land(KIND.SWORD, 4)
	var before := battle.enemy.hp
	battle.party[0].auto_t = 0.01
	battle.step(1.0 / 60.0)
	assert_eq(before - battle.enemy.hp, hero.atk * 2)


func test_shield_up_halves_two_hits() -> void:
	enter_fight()
	give([&"shield_up"])
	land(KIND.HEART, 4)
	hero.hp = hero.max_hp
	battle._hurt_hero(20)
	assert_eq(hero.hp, hero.max_hp - 10, "first hit halved")
	battle._hurt_hero(20)
	assert_eq(hero.hp, hero.max_hp - 20, "second hit halved")
	battle._hurt_hero(20)
	assert_eq(hero.hp, hero.max_hp - 40, "third hit in full")


func test_riposte_strikes_back_on_a_counter() -> void:
	enter_fight()
	give([&"riposte"])
	var e := battle.enemy
	e.every = 10.0
	e.attacks = e.garbage_every - 1  # The next hit is heavy.
	e.clock = e.every - 0.5  # In the counter window.
	var before := e.hp
	battle.on_clear(4, 1)
	var expect := roundi(hero.atk * Skills.RIPOSTE_MULT * 2 * Battle.STAGGER_MULT)
	assert_eq(before - e.hp, expect, "5× ATK, with its Fury ×2, on the stunned foe")
	assert_eq(battle.party[0].buffs.stacks(&"fury"), 1)


# --- Mage -------------------------------------------------------------------


func test_mage_swing_is_a_bolt_of_mag() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	var before := battle.enemy.hp
	battle.party[0].auto_t = 0.01
	battle.step(1.0 / 60.0)
	assert_eq(before - battle.enemy.hp, hero.mag)


func test_chill_and_echo_raise_spells() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	battle.enemy.weak = KIND.STAR  # No weakness bonus in the way.
	var base := damage_from(KIND.LEAF)
	give([&"chill", &"echo"])
	land(KIND.FROST, 4)  # One Chill stack.
	land(KIND.HEART, 3, 2)  # A chain step: one Echo stack.
	battle.enemy.frost = 0.0
	assert_eq(damage_from(KIND.LEAF), roundi(base * 1.25 * 1.5))


func test_overload_casts_twice() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	battle.enemy.weak = KIND.STAR
	give([&"echo", &"overload"])
	battle.party[0].buffs.add(&"echo", 3, 5.0, 3)
	var per_tile := roundi(hero.mag * 2.5)  # Echo ×3 is +150%.
	assert_eq(damage_from(KIND.LEAF, 4), per_tile * 2 * 4)
	assert_gt(battle.enemy.poison, 4.0 * Battle.POISON_PER_TILE, "and poisons twice")


func test_shatter_bursts_a_fully_chilled_foe() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	give([&"shatter"])
	battle.enemy.buffs.add(&"chill", 3, 5.0, 3)
	var before := battle.enemy.hp
	battle.feed([{"color": KIND.STAR, "pos": Vector2(480, 300), "delay": 0.0}], 2)
	assert_eq(before - battle.enemy.hp, hero.mag * Skills.SHATTER_MULT, "at once, not on landing")
	assert_eq(battle.enemy.buffs.stacks(&"chill"), 0)
	settle()


# --- Healer -----------------------------------------------------------------


func test_healer_hearts_heal_more_and_smite_at_full_hp() -> void:
	start_as(Classes.HEALER)
	enter_fight()
	hero.hp = hero.max_hp - 50
	var before := battle.enemy.hp
	land(KIND.HEART)
	assert_eq(hero.hp, hero.max_hp - 50 + roundi(Battle.HEAL_PER_TILE * 1.5))
	assert_eq(battle.enemy.hp, before, "no smite while hurt")
	hero.hp = hero.max_hp
	assert_eq(damage_from(KIND.HEART), hero.mag, "smites at full HP")


func test_a_knights_hearts_never_smite() -> void:
	enter_fight()
	assert_eq(damage_from(KIND.HEART), 0)


func test_radiance_smites_while_hurt() -> void:
	start_as(Classes.HEALER)
	enter_fight()
	give([&"radiance"])
	land(KIND.HEART, 4)
	hero.hp = 10
	assert_eq(damage_from(KIND.HEART), hero.mag * 2, "one stack: +100%")


func test_judgment_fills_the_break_gauge() -> void:
	start_as(Classes.HEALER)
	enter_fight()
	give([&"judgment"])
	battle.party[0].buffs.add(&"radiance", 3, 5.0, 3)
	var before := battle.enemy.hp
	battle.feed([{"color": KIND.STAR, "pos": Vector2(480, 300), "delay": 0.0}], 2)
	assert_eq(before - battle.enemy.hp, hero.mag * Skills.JUDGMENT_MULT)
	assert_eq(battle.enemy.break_pts, Skills.JUDGMENT_BREAK)
	settle()


func test_aegis_soaks_damage() -> void:
	start_as(Classes.HEALER)
	enter_fight()
	give([&"aegis"])
	land(KIND.HEART, 4)
	hero.hp = hero.max_hp
	var shield := roundi(hero.max_hp * Skills.AEGIS_SHARE)
	battle._hurt_hero(shield + 5)
	assert_eq(hero.hp, hero.max_hp - 5, "the shield took the rest")


func test_renewal_heals_over_time() -> void:
	start_as(Classes.HEALER)
	enter_fight()
	give([&"renewal"])
	land(KIND.HEART, 3, 2)
	hero.hp = 10
	for i in 60:
		battle.step(1.0 / 60.0)
	var expect := hero.max_hp * Skills.REGEN_SHARE
	assert_almost_eq(float(hero.hp - 10), expect, 1.0, "about 2% max HP in a second")


# --- Rogue ------------------------------------------------------------------


func test_rogue_swings_faster_and_haste_faster_still() -> void:
	start_as(Classes.ROGUE)
	assert_eq(battle.party[0].swing_time(), Classes.info(Classes.ROGUE)["swing"])
	enter_fight()
	give([&"haste"])
	land(KIND.SWORD, 4)
	assert_almost_eq(battle.party[0].swing_time(), 1.8 / 1.5, 0.001)


func test_toxin_stacks_raise_poison_ticks() -> void:
	start_as(Classes.ROGUE)
	enter_fight()
	give([&"toxin"])
	land(KIND.LEAF, 4)
	assert_eq(battle.enemy.buffs.stacks(&"toxin"), 2, "a 4+ thorn clear adds two")
	var before := battle.enemy.hp
	battle.enemy.poison_tick = 0.0001
	battle.step(1.0 / 60.0)
	assert_eq(before - battle.enemy.hp, Kit.poison_tick(hero.mag, 2))


func test_rupture_bursts_the_poison() -> void:
	start_as(Classes.ROGUE)
	enter_fight()
	give([&"rupture"])
	land(KIND.LEAF, 3)
	assert_gt(battle.enemy.poison, 0.0)
	var expect := Kit.rupture_damage(battle.party[0], battle.enemy)
	var before := battle.enemy.hp
	battle.feed([{"color": KIND.STAR, "pos": Vector2(480, 300), "delay": 0.0}], 3)
	assert_eq(before - battle.enemy.hp, expect)
	assert_eq(battle.enemy.poison, 0.0, "the poison is spent")
	settle()


func test_buffs_show_as_words() -> void:
	enter_fight()
	give([&"fury"])
	land(KIND.SWORD, 4)
	var says := battle._floats.filter(func(f: Dictionary) -> bool: return f["key"] == "say0")
	assert_eq(says.size(), 1)
	assert_eq(says[0]["text"], "FURY ×1")
	assert_true(BattleView.BUFF_WORDS.has(&"fury"), "and in the status line")


# Review F5: buff timers are wall time; at the real game speed a 5 s Fury
# still lasts 5 s, and hit-stop doesn't stretch it.
func test_fury_lasts_five_real_seconds_at_the_game_speed() -> void:
	start_as(Classes.KNIGHT)
	battle.speed = Campaign.GAME_SPEED
	var m: PartyMember = battle.party[0]
	m.buffs.add(&"fury", Skills.MAX_STACKS, Skills.BUFF_TIME)
	for i in 10:
		battle._hitstop = 0.1
		battle.step(0.1)  # 1 s, all of it in hit-stop.
	for i in roundi(3.9 * 60):
		battle.step(1.0 / 60.0)
	assert_true(m.buffs.has(&"fury"), "4.9 s in")
	for i in 12:
		battle.step(1.0 / 60.0)
	assert_false(m.buffs.has(&"fury"), "gone at 5.1 s")


# Review F5: Kinship shipped with Toxin's picture.
func test_every_skill_icon_is_a_different_picture() -> void:
	var seen := {}
	for id: StringName in Skills.SKILLS:
		var path := (
			"res://assets/sprites/kenney_tiny_dungeon/skills/%s.png" % Skills.SKILLS[id]["icon"]
		)
		var sum := FileAccess.get_md5(path)
		assert_false(seen.has(sum), "%s looks like %s" % [id, seen.get(sum, "")])
		seen[sum] = id
