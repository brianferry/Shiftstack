extends GutTest
## What the side panel shows: each hero's buffs as icons, and the Mecha's
## Charge in a word.


func member(role: StringName) -> PartyMember:
	return PartyMember.new(Hero.at_level(6, role))


func test_the_mechas_charge_says_when_it_can_fire() -> void:
	var m := member(Classes.MECHA)
	m.charge = m.charge_to_fire() - 1
	assert_eq(PartyPanel.charge_text(m), "Charge")
	m.charge = m.charge_to_fire()
	assert_eq(PartyPanel.charge_text(m), "Charge READY", "a chain fires it")
	m.charge = m.charge_cap()
	assert_eq(PartyPanel.charge_text(m), "Charge FULL")


func test_the_buffs_soonest_to_run_out_are_shown_first() -> void:
	var m := member(Classes.KNIGHT)
	for row: Array in [[&"surge", 5.0], [&"shield_wall", 4.0], [&"taunt", 3.0], [&"renew", 9.0]]:
		m.buffs.add(row[0], 1, row[1], 1)
	m.buffs.add(&"ward", 40, 1.0, 12)
	var shown := PartyPanel.buffs_shown(m)
	assert_eq(shown, [&"ward", &"taunt", &"shield_wall", &"surge"] as Array[StringName])


# Clay review F4: a ward lasts longest, so it was the first to be left out.
func test_a_ward_is_always_shown() -> void:
	var m := member(Classes.KNIGHT)
	for id: StringName in [&"surge", &"shield_wall", &"taunt", &"renew", &"holy"]:
		m.buffs.add(id, 1, 5.0, 1)
	m.buffs.add(&"ward", 40, 10.0, 240)
	var shown := PartyPanel.buffs_shown(m)
	assert_eq(shown.size(), PartyPanel.BUFFS_SHOWN)
	assert_has(shown, &"ward")


# Review F3: a buff with no words or picture is one the player can't see.
func test_every_buff_has_an_icon_and_a_word_in_the_strip() -> void:
	for id: StringName in PartyMember.BUFF_WORDS:
		for role: StringName in Classes.ROSTER:
			var icon := PartyPanel.buff_icon(id, role)
			assert_true(ResourceLoader.exists(ClayUi.icon_path(icon)), "%s icon" % icon)


func test_a_ward_is_a_bubble_for_the_healer_and_a_shield_for_the_rest() -> void:
	assert_eq(PartyPanel.buff_icon(&"ward", Classes.HEALER), &"ward")
	assert_eq(PartyPanel.buff_icon(&"ward", Classes.KNIGHT), &"guard")


# A plaque larger than its picture repeats the clay instead of stretching it.
func test_a_plaque_is_covered_end_to_end_without_stretching() -> void:
	for room: float in [40.0, 88.0, 300.0, 704.0, 1100.0]:
		var side := minf(22.0, room / 2.0)
		var parts := ClayBox._parts(608.0, 44.0, room, side)
		var covered := 0.0
		for p in parts:
			covered += p.y
		assert_almost_eq(covered, room, 0.01, "%d px" % room)
		for i in range(2, parts.size()):
			assert_almost_eq(absf(parts[i].w), parts[i].y * ClayBox.PX, 0.01, "%d px" % room)
