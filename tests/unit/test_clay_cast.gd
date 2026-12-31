extends GutTest
## The clay heroes and foes (ClayCast): every one has art, poses follow what is
## happening to them, and foes face the hero they are after.

const POSE := ClayCast.Pose

var foe: Enemy


func before_each() -> void:
	foe = Enemy.from_data("slime", Campaign.ENEMIES["slime"], 1.0, 1.0, 1.0)
	foe.clock = 1.0


func pose(windup: bool = false, still: bool = false, time: float = 0.0) -> int:
	return ClayCast.foe_pose(foe, windup, time, still)


## Every character the game can show: the classes, the foes and the bosses.
func everyone() -> Array[String]:
	var out: Array[String] = ClayCast.HEROES.duplicate()
	for kind: String in Campaign.ENEMIES:
		if kind not in Campaign.BOSS_KINDS:
			out.append(Campaign.ENEMIES[kind]["sprite"])
	for s: Dictionary in Campaign.STAGES:
		if s.has("boss_sprite"):
			out.append(s["boss_sprite"])
	return out


func test_everyone_has_every_pose_facing_both_ways() -> void:
	for id in everyone():
		var tex := ClayCast.sheet(id)
		var img := tex.get_image()
		img.convert(Image.FORMAT_RGBA8)
		var last: int = POSE.FALLEN if id in ClayCast.HEROES else POSE.HURT
		for p in last + 1:
			for left: bool in [false, true]:
				var r := Rect2i(ClayCast.region(tex, p, left))
				var used := img.get_region(r).get_used_rect()
				assert_gt(used.get_area(), r.get_area() / 12.0, "%s pose %d" % [id, p])


func test_no_two_characters_share_art() -> void:
	var seen := {}
	for id in everyone():
		assert_false(seen.has(id), id)
		seen[id] = true


func test_a_hero_swings_flinches_and_falls() -> void:
	assert_eq(ClayCast.hero_pose(10, 0.0, 0.0, 0.0, false), POSE.REST)
	assert_eq(ClayCast.hero_pose(10, 0.0, 1.0, 0.0, false), POSE.WINDUP)
	assert_eq(ClayCast.hero_pose(10, 0.0, 0.5, 0.0, false), POSE.STRIKE)
	assert_eq(ClayCast.hero_pose(10, 0.1, 0.0, 0.0, false), POSE.HURT)
	assert_eq(ClayCast.hero_pose(0, 0.1, 0.5, 0.0, false), POSE.FALLEN)


func test_a_foe_winds_up_strikes_and_flinches() -> void:
	assert_eq(pose(), POSE.REST)
	assert_eq(pose(true), POSE.WINDUP)
	foe.flash = 0.1
	assert_eq(pose(true), POSE.WINDUP, "a hit doesn't hide the coming attack")
	assert_eq(pose(), POSE.HURT)
	foe.struck = 0.1
	assert_eq(pose(), POSE.STRIKE)
	foe.stagger = 1.0
	assert_eq(pose(), POSE.HURT, "a counter spends the attack, but it never lands")
	foe.stagger = 0.0
	foe.frost = 1.0
	assert_eq(pose(true, false, 0.4), POSE.REST, "frozen")


func _fight() -> Battle:
	var battle := Battle.new()
	add_child_autofree(battle)
	battle.start_stage(1, Hero.at_level(6, Classes.KNIGHT), Hero.at_level(6, Classes.MAGE))
	while battle.phase != Battle.Phase.FIGHT:
		battle.step(1.0 / 60.0)
	battle.enemy.max_hp = 99999
	battle.enemy.hp = 99999
	battle.enemy.attacks = battle.enemy.garbage_every - 1
	return battle


# Clay review F2: the pose went by a low clock, which a Break, a counter and
# Glacier set too, so the foe struck at nobody.
func test_a_foe_strikes_only_when_its_attack_lands() -> void:
	for how: String in ["break", "spent", "lands"]:
		var battle := _fight()
		var e := battle.enemy
		match how:
			"break":
				battle._fill_break(99)
			"spent":
				battle._spend_heavy(e)
			"lands":
				battle._foe_attack()
		var strikes := 0
		var attacks := e.attacks
		for i in 600:
			if ClayCast.foe_pose(e, false, 0.0, false) == POSE.STRIKE:
				strikes += 1
			battle.step(1.0 / 60.0)
			if e.attacks != attacks:
				break
		if how == "lands":
			assert_gt(strikes, 0, how)
		else:
			assert_eq(strikes, 0, how)


func test_idle_poses_step_and_reduce_motion_holds_them() -> void:
	var seen := {}
	for i in 60:
		seen[pose(false, false, i / 30.0)] = true
		assert_eq(pose(false, true, i / 30.0), POSE.REST)
	assert_eq(seen.keys().size(), 3)


func test_a_foe_faces_the_hero_it_is_after() -> void:
	var battle := Battle.new()
	add_child_autofree(battle)
	battle.start_stage(1, Hero.new(), Hero.new())
	battle.enemy.target = 0
	assert_true(BattleView.faces_left(battle))
	battle.enemy.target = 1
	assert_false(BattleView.faces_left(battle))
