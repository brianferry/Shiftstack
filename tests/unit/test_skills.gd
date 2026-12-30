# gdlint: disable=max-public-methods
extends GutTest
## The skill trees' rules, and each class's tiles and traits acting in a real
## battle. The tiles' rules are in test_kit.gd, the trees' skills in
## test_dual_kit.gd and test_mecha_dual.gd; these check that Battle carries
## them out.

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


func test_each_class_has_two_trees_of_three_tiers() -> void:
	assert_eq(Skills.TIERS, 3, "three deep (D-025)")
	assert_eq(Skills.TREES, [0, 1] as Array[int])
	for role: StringName in Classes.ROSTER:
		assert_true(Classes.DUAL_ROLE.has(role), "%s has a party role" % role)
		for b in Skills.TREES:
			assert_ne(Skills.branch_name(role, b), "")
			for t in range(1, Skills.TIERS + 1):
				assert_ne(Skills.at(role, b, t), &"", "%s tree %d tier %d" % [role, b, t])
			assert_eq(Skills.at(role, b, Skills.TIERS + 1), &"", "no deeper")
	assert_eq(Skills.SKILLS.size(), Classes.ROSTER.size() * Skills.TREES.size() * Skills.TIERS)
	assert_eq(Skills.branch_name(Classes.KNIGHT, 0), "Bulwark")
	assert_false(Skills.belongs(Classes.KNIGHT, &"renew"), "another class's skill")
	var lv := Hero.LEVELS_PER_POINT * Skills.TIERS * Skills.TREES.size()
	assert_lt(lv, 34, "all six learned before a run's end (heroes reach LV 34 or more)")


# D-026: the one-hero trees (Zeal and the rest) are gone with Normal Mode.
func test_old_team_skills_and_old_normal_skills_refund_their_points() -> void:
	var old := {"role": "healer", "skill_points": 0, "skills": ["kinship", "zeal", "renew"]}
	var h := Hero.from_dict(old)
	assert_eq(h.skills.keys(), [&"renew"], "Kinship and Zeal are gone")
	assert_eq(h.skill_points, 2)
	var other := Hero.from_dict({"role": "knight", "skills": ["renew"]})
	assert_eq(other.skill_points, 0, "another class's skill is dropped, not refunded")


func test_a_save_with_the_old_autopilot_gets_its_point_back() -> void:
	var d := {"role": "mage", "skill_points": 0, "skills": ["frostbind", "autopilot"]}
	var h := Hero.from_dict(d)
	assert_true(h.has_skill(&"frostbind"))
	assert_false(h.has_skill(&"autopilot"), "the partner AI does its job now")
	assert_eq(h.skill_points, 1, "refunded")


# D-023: Provoke, Retaliate and Focus left the Dual trees.
func test_a_save_with_a_skill_the_audit_removed_gets_its_point_back() -> void:
	for id in ["provoke", "retaliate", "focus"]:
		var role := "mage" if id == "focus" else "knight"
		var h := Hero.from_dict({"role": role, "skill_points": 0, "skills": [id]})
		assert_false(h.has_skill(StringName(id)), id)
		assert_eq(h.skill_points, 1, "%s refunded" % id)


func test_every_skill_has_an_icon_and_text() -> void:
	for id: StringName in Skills.SKILLS:
		var s: Dictionary = Skills.SKILLS[id]
		assert_true(ResourceLoader.exists(Skills.icon_path(id)), "%s icon" % id)
		assert_gt(String(s["text"]).length(), 10)


func test_learning_spends_a_point() -> void:
	hero.skill_points = 2
	assert_true(Skills.learn(hero, &"taunt"))
	assert_true(hero.has_skill(&"taunt"))
	assert_eq(hero.skill_points, 1)


func test_refusals_change_nothing() -> void:
	assert_false(Skills.learn(hero, &"taunt"), "no points")
	assert_eq(Skills.locked_reason(hero, &"taunt"), "No skill points")
	hero.skill_points = 3
	assert_false(Skills.learn(hero, &"intervene"), "tier 2 needs tier 1")
	assert_eq(Skills.locked_reason(hero, &"intervene"), "Learn Taunt first")
	Skills.learn(hero, &"taunt")
	assert_false(Skills.learn(hero, &"taunt"), "already learned")
	assert_eq(Skills.locked_reason(hero, &"taunt"), "Already learned")
	assert_false(Skills.learn(hero, &"frostbind"), "another class's skill")
	assert_eq(Skills.locked_reason(hero, &"frostbind"), "Another class's skill")
	assert_false(Skills.learn(hero, &"nope"))
	assert_eq(hero.skill_points, 2)
	assert_eq(hero.skills.keys(), [&"taunt"])


func test_a_branch_is_learned_in_order() -> void:
	hero.skill_points = Skills.TIERS
	for t in range(1, Skills.TIERS + 1):
		var id := Skills.at(Classes.KNIGHT, 1, t)
		assert_true(Skills.learn(hero, id), id)
	assert_eq(hero.skill_points, 0)


func test_a_save_keeps_only_its_classs_skills() -> void:
	var h := Hero.from_dict({"role": "mage", "skills": ["frostbind", "taunt", "keen_edge"]})
	assert_eq(h.role, Classes.MAGE)
	assert_true(h.has_skill(&"frostbind"))
	assert_false(h.has_skill(&"taunt"), "a Knight skill is dropped")
	assert_false(h.has_skill(&"keen_edge"), "an old skill is dropped")


func test_a_skill_the_game_no_longer_has_gives_its_point_back() -> void:
	var d := {"role": "knight", "skill_points": 0, "skills": ["fury", "riposte", "taunt"]}
	var h := Hero.from_dict(d)
	assert_true(h.has_skill(&"taunt"))
	assert_eq(h.skill_points, 2, "Fury and Riposte are refunded")
	var other := Hero.from_dict({"role": "knight", "skills": ["frostbind"]})
	assert_eq(other.skill_points, 0, "another class's skill is not a refund")


## Dice that always (or never) succeed, for chance rules in a real battle.
func fix_dice(win: bool) -> void:
	var d := FixedDice.new()
	d.value = 0.0 if win else 0.999
	battle.dice = d


# --- Every class's tiles ------------------------------------------------------


func test_a_knights_shield_soaks_a_hit() -> void:
	enter_fight()
	land(KIND.DEFENSE, 3)
	var ward := battle.party[0].buffs.stacks(&"ward")
	assert_eq(ward, roundi(hero.max_hp * Kit.SHIELD_PER_ORB) * 3)
	battle._hurt_hero(ward + 5)
	assert_eq(hero.hp, hero.max_hp - 5, "the shield took the rest")


func test_a_knights_bash_hits_and_fills_break() -> void:
	enter_fight()
	battle.enemy.weak = KIND.STAR
	var before := battle.enemy.break_pts
	assert_eq(damage_from(KIND.SPECIAL, 3), roundi(hero.atk * Kit.BASH_MULT) * 3)
	assert_eq(battle.enemy.break_pts, before + 1, "one point a match")


func test_the_foes_weakness_doubles_attack_and_special_orbs() -> void:
	enter_fight()
	battle.enemy.weak = KIND.STAR
	var plain := damage_from(KIND.ATTACK)
	battle.enemy.weak = KIND.ATTACK
	assert_eq(damage_from(KIND.ATTACK), plain * Battle.WEAKNESS_MULT)
	battle.enemy.weak = KIND.SPECIAL
	assert_eq(damage_from(KIND.SPECIAL), roundi(hero.atk * Kit.BASH_MULT) * Battle.WEAKNESS_MULT)


func test_a_rogues_evade_can_dodge_a_whole_hit() -> void:
	start_as(Classes.ROGUE)
	enter_fight()
	land(KIND.DEFENSE, 3)
	fix_dice(true)
	battle._hurt_hero(30)
	assert_eq(hero.hp, hero.max_hp, "dodged")
	assert_string_contains(battle.events.entries()[0]["text"], "EVADED")
	land(KIND.DEFENSE, 3)
	fix_dice(false)
	battle._hurt_hero(30)
	assert_eq(hero.hp, hero.max_hp - 30, "a missed dodge")


func test_a_mages_potion_and_freeze_stall_the_foe() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	land(KIND.DEFENSE, 3)
	assert_almost_eq(battle.enemy.frost, Kit.STALL_PER_ORB * 3, 0.05)
	battle.enemy.frost = 0.0
	battle.enemy.weak = KIND.STAR
	assert_eq(damage_from(KIND.SPECIAL), roundi(hero.mag * Kit.FREEZE_MULT))
	assert_gt(battle.enemy.frost, 0.0, "Freeze stalls too")


func test_a_mechas_charge_tiles_store_charge_and_strike_nothing() -> void:
	start_as(Classes.MECHA)
	enter_fight()
	var m: PartyMember = battle.party[0]
	assert_eq(damage_from(KIND.SPECIAL), 0)
	var entry: Dictionary = battle.events.entries()[0]
	assert_eq(
		entry["charge"], roundi(m.charge_per_orb(1) * Kit.CHARGE_MULT), "the orb's own charge"
	)


func test_a_rogues_poison_tile_poisons() -> void:
	start_as(Classes.ROGUE)
	enter_fight()
	land(KIND.SPECIAL, 3)
	assert_gt(battle.enemy.poison, 0.0)


func test_a_healers_smite_is_holy_damage() -> void:
	start_as(Classes.HEALER)
	enter_fight()
	battle.enemy.weak = KIND.STAR
	assert_eq(damage_from(KIND.SPECIAL, 2), roundi(hero.mag * 2 * Kit.SMITE_MULT))


# --- Class traits -----------------------------------------------------------


func test_mage_swing_is_a_bolt_of_mag() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	var before := battle.enemy.hp
	battle.party[0].auto_t = 0.01
	battle.step(1.0 / 60.0)
	assert_eq(before - battle.enemy.hp, hero.mag)


func test_a_mages_attack_orbs_are_bolts_of_mag() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	battle.enemy.weak = KIND.STAR
	assert_eq(damage_from(KIND.ATTACK), hero.mag)


# Crossfire's chill (Synergy) raises spells.
func test_chill_raises_spells() -> void:
	start_as(Classes.MAGE)
	enter_fight()
	battle.enemy.weak = KIND.STAR  # No weakness bonus in the way.
	var base := damage_from(KIND.SPECIAL)
	battle.enemy.buffs.add(&"chill", Skills.MAX_STACKS, Skills.BUFF_TIME)
	battle.enemy.frost = 0.0
	assert_eq(damage_from(KIND.SPECIAL), roundi(base * (1.0 + Skills.CHILL_PER_STACK)))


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


func test_rogue_swings_at_its_classs_rate() -> void:
	start_as(Classes.ROGUE)
	assert_eq(battle.party[0].swing_time(), Classes.info(Classes.ROGUE)["swing"])
	assert_lt(battle.party[0].swing_time(), Classes.info(Classes.KNIGHT)["swing"], "faster")


# Crossfire's toxin (Synergy) raises poison ticks.
func test_toxin_stacks_raise_poison_ticks() -> void:
	start_as(Classes.ROGUE)
	enter_fight()
	land(KIND.SPECIAL, 3)
	battle.enemy.buffs.add(&"toxin", Skills.MAX_STACKS, Kit.POISON_TIME, 2)
	var before := battle.enemy.hp
	battle.enemy.poison_tick = 0.0001
	battle.step(1.0 / 60.0)
	assert_eq(before - battle.enemy.hp, Kit.poison_tick(hero.mag, 2))


func test_buffs_show_as_words() -> void:
	start_as(Classes.MECHA)
	enter_fight()
	land(KIND.DEFENSE, 3)
	var says := battle.floats.items.filter(func(f: Dictionary) -> bool: return f["key"] == "say0")
	assert_eq(says.size(), 1)
	assert_eq(says[0]["text"], "PLATING ×1")
	for id: StringName in [&"ward", &"dodge", &"plating", &"taunt"]:
		assert_true(PartyMember.BUFF_WORDS.has(id), "%s in the status line and the panel" % id)


# Review F5: buff timers are wall time; at the real game speed a 5 s buff
# still lasts 5 s, and hit-stop doesn't stretch it.
func test_buffs_last_real_seconds_at_the_game_speed() -> void:
	start_as(Classes.ROGUE)
	battle.speed = Campaign.GAME_SPEED
	var m: PartyMember = battle.party[0]
	m.buffs.add(&"surge", Skills.MAX_STACKS, Skills.BUFF_TIME)
	for i in 10:
		battle._hitstop = 0.1
		battle.step(0.1)  # 1 s, all of it in hit-stop.
	for i in roundi(3.9 * 60):
		battle.step(1.0 / 60.0)
	assert_true(m.buffs.has(&"surge"), "4.9 s in")
	for i in 12:
		battle.step(1.0 / 60.0)
	assert_false(m.buffs.has(&"surge"), "gone at 5.1 s")


# Review F5: Kinship shipped with Toxin's picture.
func test_every_skill_icon_is_a_different_picture() -> void:
	var seen := {}
	for id: StringName in Skills.SKILLS:
		var sum := FileAccess.get_md5(Skills.icon_path(id))
		assert_false(seen.has(sum), "%s looks like %s" % [id, seen.get(sum, "")])
		seen[sum] = id


func test_a_choice_needs_a_point_and_a_skill_left_to_learn() -> void:
	var h := Hero.create(Classes.KNIGHT)
	assert_false(Skills.has_choice(h), "no point")
	h.skill_points = 1
	assert_true(Skills.has_choice(h), "a point and a skill")
	h.skill_points = 9
	for t in range(1, Skills.TIERS + 1):
		for b in Skills.TREES:
			assert_true(Skills.learn(h, Skills.at(h.role, b, t)))
	assert_gt(h.skill_points, 0)
	assert_false(Skills.has_choice(h), "every skill learned: nothing to choose")
