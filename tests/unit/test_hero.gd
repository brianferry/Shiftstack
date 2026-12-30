# gdlint: disable=max-public-methods
extends GutTest
## Hero stats: EXP curve, leveling, healing, damage and copying.


func test_starts_at_level_one_with_base_stats() -> void:
	var h := Hero.new()
	assert_eq([h.lv, h.xp, h.hp, h.max_hp, h.atk, h.mag], [1, 0, 100, 100, 4, 4])


func test_exp_curve_is_8_20_36_56() -> void:
	var h := Hero.new()
	var totals := []
	for lv in [1, 2, 3, 4]:
		h.lv = lv
		totals.append(h.exp_to_next())
	assert_eq(totals, [8, 20, 36, 56])
	h.lv = 3
	assert_eq(h.exp_prev(), 20)


func test_level_up_raises_stats_and_heals_part_of_max_hp() -> void:
	var h := Hero.new()
	h.hp = 50
	assert_eq(h.add_exp(10), 1)
	assert_eq([h.lv, h.max_hp, h.atk, h.mag], [2, 120, 6, 6])
	assert_eq(h.hp, 50 + roundi(120 * Hero.LV_UP_HEAL))


func test_big_exp_gain_can_level_twice() -> void:
	var h := Hero.new()
	assert_eq(h.add_exp(30), 2)
	assert_eq(h.lv, 3)


func test_heal_caps_at_max_and_reports_amount() -> void:
	var h := Hero.new()
	h.hp = 95
	assert_eq(h.heal(20), 5)
	assert_eq(h.hp, 100)


func test_take_damage_floors_at_zero_and_reports_ko() -> void:
	var h := Hero.new()
	assert_false(h.take_damage(30))
	assert_true(h.take_damage(500))
	assert_eq(h.hp, 0)


func test_copy_is_independent() -> void:
	var h := Hero.new()
	h.add_exp(10)
	var c := h.copy()
	c.hp = 1
	c.atk = 99
	assert_eq([c.lv, c.xp, c.max_hp], [h.lv, h.xp, h.max_hp])
	assert_ne(h.hp, 1)
	assert_ne(h.atk, 99)


func test_a_skill_point_every_fifth_level() -> void:
	var h := Hero.new()
	var points_at: Array[int] = []
	while h.lv < 16:
		var before := h.skill_points
		h.add_exp(1)
		if h.skill_points > before:
			points_at.append(h.lv)
	assert_eq(points_at, [5, 10, 15] as Array[int])


func test_several_levels_at_once_give_every_point() -> void:
	var h := Hero.new()
	assert_eq(h.add_exp(Hero._total_for(10)), 10, "EXP total for reaching LV 11")
	assert_eq(h.lv, 11)
	assert_eq(h.skill_points, 2)


func test_copy_and_dict_keep_skills_and_points() -> void:
	var h := Hero.new()
	h.add_exp(500)
	h.skill_points = 2
	h.skills[&"taunt"] = true
	h.hp = 0
	var c := h.copy()
	assert_eq(c.to_dict(), h.to_dict())
	assert_eq(c.hp, 0, "copy keeps HP exactly")
	c.skills[&"intervene"] = true
	assert_false(h.has_skill(&"intervene"), "copies don't share skills")
	h.hp = 40
	assert_eq(Hero.from_dict(h.to_dict()).to_dict(), h.to_dict())


func test_a_damaged_dict_gives_a_valid_hero() -> void:
	var h := Hero.from_dict(
		{"lv": "ten", "hp": 500, "max_hp": 120, "atk": -3, "skills": ["taunt", "fly", 7]}
	)
	assert_eq(h.lv, 1)
	assert_eq(h.max_hp, 120)
	assert_eq(h.hp, 120, "HP clamped to max")
	assert_eq(h.atk, Hero.START_ATK)
	assert_eq(h.skills.keys(), [&"taunt"])
	assert_eq(Hero.from_dict({}).to_dict(), Hero.new().to_dict())
