extends GutTest
## Class data: every class is complete, the Knight keeps the tuned hero's
## numbers, and the others differ the way their roles say.


func test_every_class_is_complete() -> void:
	for role in Classes.ROSTER:
		var d := Classes.info(role)
		for key in ["name", "role", "text", "sprite", "tint", "weapon", "swing", "dual_trees"]:
			assert_true(d.has(key), "%s has %s" % [role, key])
		assert_eq(d["dual_trees"].size(), 2, "%s has two trees" % role)
		assert_true(Battle.SPRITES.has(d["sprite"]), "%s sprite" % role)
		if d["weapon"] != "":
			assert_true(Battle.SPRITES.has(d["weapon"]), "%s weapon" % role)
	assert_eq(Classes.ROSTER.size(), 5)
	assert_true(Classes.ROSTER.all(Classes.is_playable), "every class has content")
	for role in Classes.ROSTER:
		assert_has(Classes.DUAL_ROLE, role, "%s has a party role (D-026)" % role)
		assert_eq(Classes.info(role)["dual_trees"].size(), 2, "%s has two trees" % role)


func test_the_knight_is_the_tuned_hero() -> void:
	var k := Hero.create(Classes.KNIGHT)
	var old := Hero.new()
	assert_eq([k.max_hp, k.atk, k.mag], [old.max_hp, old.atk, old.mag])
	k.add_exp(1000)
	old.add_exp(1000)
	assert_eq([k.lv, k.max_hp, k.atk, k.mag], [old.lv, old.max_hp, old.atk, old.mag])


func test_classes_differ_by_role() -> void:
	var knight := Classes.stats(Classes.KNIGHT, 10)
	var mage := Classes.stats(Classes.MAGE, 10)
	var healer := Classes.stats(Classes.HEALER, 10)
	var rogue := Classes.stats(Classes.ROGUE, 10)
	assert_gt(mage["mag"], knight["mag"])
	assert_lt(mage["atk"], knight["atk"])
	assert_lt(mage["hp"], knight["hp"])
	assert_gt(healer["mag"], knight["mag"])
	assert_lt(healer["atk"], knight["atk"])
	assert_lt(Classes.info(Classes.ROGUE)["swing"], Classes.info(Classes.KNIGHT)["swing"])
	assert_eq(rogue["atk"], knight["atk"])
	assert_true(Classes.info(Classes.MAGE)["bolt"], "the Mage's swing is a bolt")


func test_level_ups_follow_the_class_table() -> void:
	for role in Classes.PLAYABLE:
		var h := Hero.at_level(9, role)
		var s := Classes.stats(role, 9)
		assert_eq([h.lv, h.max_hp, h.atk, h.mag], [9, s["hp"], s["atk"], s["mag"]], role)
		assert_eq(h.hp, h.max_hp)
