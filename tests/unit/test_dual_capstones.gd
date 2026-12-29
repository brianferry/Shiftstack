extends GutTest
## The Dual trees' third tier (D-025) in Battle: each skill wired to the fight
## it changes. Their rules alone are in test_dual_kit.gd.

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


## Walks the foe in, then stops every clock so a test controls each hit.
func enter_fight() -> void:
	step(Battle.WALK_TIME + 0.05)
	assert_eq(battle.phase, Battle.Phase.FIGHT)
	for m in battle.party:
		m.auto_t = 1000.0
	battle.enemy.every = 10.0
	battle.enemy.clock = 0.0
	battle.enemy.max_hp = 100000
	battle.enemy.hp = 100000


func step(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		battle.step(1.0 / 60.0)


## Lets the foe land its next attack, on `slot`; `heavy` for a heavy one.
func next_attack(slot: int, heavy: bool = false) -> void:
	var e := battle.enemy
	e.target = slot
	battle.aggro.points[slot] = 1.0e6
	e.attacks = e.garbage_every - 1 if heavy else 0
	e.clock = e.every - 0.001
	battle.step(1.0 / 60.0)


func tiles(kind: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	return out


func test_bastion_shields_more_while_the_foe_is_after_the_knight() -> void:
	knight.skills[&"bastion"] = true
	enter_fight()
	var plain := maxi(1, roundi(knight.max_hp * Kit.SHIELD_PER_ORB))
	var extra := maxi(1, roundi(knight.max_hp * Kit.SHIELD_PER_ORB * 0.5))
	var wards: Array[int] = []
	for slot in [1, 0]:  # After the Mage, then after the Knight.
		battle.party[0].buffs.clear()
		battle.aggro.points = [0.0, 0.0] as Array[float]
		battle.aggro.points[slot] = 1.0e6
		battle.enemy.target = slot
		battle.feed(tiles(KIND.DEFENSE, 3), 1, 0)
		step(0.7)  # The orbs land.
		wards.append(battle.party[0].buffs.stacks(&"ward"))
	assert_eq(wards, [3 * plain, 3 * (plain + extra)] as Array[int])


func test_breakwater_turns_a_heavy_hit_under_shield_wall_into_break() -> void:
	knight.skills[&"breakwater"] = true
	enter_fight()
	next_attack(0, true)
	assert_eq(battle.enemy.break_pts, 0, "no Shield Wall up")
	battle.party[0].buffs.add(&"shield_wall", 1, 5.0)
	next_attack(0)
	assert_eq(battle.enemy.break_pts, 0, "a plain hit")
	next_attack(0, true)
	assert_eq(battle.enemy.break_pts, Skills.BREAKWATER_BREAK)


func test_lifeline_saves_one_fall_a_stage() -> void:
	var healer := Hero.at_level(6, Classes.HEALER)
	healer.skills[&"lifeline"] = true
	battle.start_stage(3, knight, healer)
	enter_fight()
	watch_signals(battle)
	knight.hp = 1
	next_attack(0)
	assert_signal_not_emitted(battle, "hero_defeated")
	assert_eq(knight.hp, 1 + roundi(knight.max_hp * Skills.LIFELINE_HEAL), "1 HP, then healed")
	assert_true(battle.events.entries()[0]["text"].contains("LIFELINE"), "the feed says so")
	knight.hp = 1
	next_attack(0)
	assert_signal_emitted(battle, "hero_defeated", "once a stage")


func test_deep_freeze_freezes_the_foe_solid() -> void:
	mage.skills[&"frostbind"] = true
	mage.skills[&"deep_freeze"] = true
	enter_fight()
	battle.enemy.buffs.add(&"frostbind", Skills.MAX_STACKS, 5.0, 2)
	battle.feed(tiles(KIND.SPECIAL, 3), 2, 1)
	assert_gte(battle.enemy.frost, Skills.DEEP_FREEZE_STALL, "stalled at once")
	assert_eq(battle.enemy.buffs.stacks(&"frostbind"), 0, "the slow is spent")


func test_cataclysm_calls_a_meteor_on_a_chain_of_two() -> void:
	mage.skills[&"meteor"] = true
	mage.skills[&"cataclysm"] = true
	enter_fight()
	var foe_hp := battle.enemy.hp
	battle.feed(tiles(KIND.ATTACK, 3), 2, 1)
	assert_eq(foe_hp - battle.enemy.hp, mage.mag * Skills.METEOR_MULT)


func test_assassinate_doubles_the_rogues_strikes_on_a_low_foe() -> void:
	var rogue := Hero.at_level(6, Classes.ROGUE)
	rogue.skills[&"assassinate"] = true
	battle.start_stage(3, knight, rogue)
	enter_fight()
	battle.enemy.hp = 30000
	var before := battle.enemy.hp
	battle._strike(100, Color.WHITE, 1)
	assert_eq(before - battle.enemy.hp, 100, "over a quarter of its HP")
	battle.enemy.hp = 20000
	before = battle.enemy.hp
	battle._strike(100, Color.WHITE, 1)
	assert_eq(before - battle.enemy.hp, 200, "under it: double")


func test_contagion_passes_a_fallen_foes_poison_to_the_next() -> void:
	var rogue := Hero.at_level(6, Classes.ROGUE)
	rogue.skills[&"contagion"] = true
	battle.start_stage(3, knight, rogue)
	enter_fight()
	battle.enemy.poison = 3.0
	battle.enemy.poison_slot = 1
	battle._hit_enemy(battle.enemy.hp, Color.WHITE)
	for i in 600:
		if battle.foe_index > 0:
			break
		battle.step(1.0 / 60.0)
	assert_eq(battle.foe_index, 1, "the next foe")
	assert_gt(battle.enemy.poison, 0.0, "comes in poisoned")
	assert_eq(battle.enemy.poison_slot, 1, "with the Rogue's poison")
