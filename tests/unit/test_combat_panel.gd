extends GutTest
## The panel's words (CombatPanel's static text helpers, which PartyPanel
## draws with): what a buff does right now, the Mecha's Charge, the foe's
## next attack.


func member(role: StringName) -> PartyMember:
	return PartyMember.new(Hero.create(role))


func test_buff_rows_say_what_the_buff_does_now() -> void:
	var m := member(Classes.KNIGHT)
	assert_eq(CombatPanel.buff_text(&"ward", 12, m), "SHIELD 12  ·  soaks 12 HP")
	var h := member(Classes.HEALER)
	assert_eq(CombatPanel.buff_text(&"ward", 9, h), "BUBBLE 9  ·  soaks 9 HP", "the class's word")
	assert_eq(CombatPanel.buff_text(&"dodge", 30, m), "EVADE 30%  ·  may dodge the next hit")
	assert_eq(CombatPanel.buff_text(&"renew", 2, h), "RENEW ×2  ·  heals 2% HP/s", "DualKit's")


func test_attack_line_counts_down_in_wall_seconds() -> void:
	var e := Enemy.new()
	var t := {
		"staggered": false,
		"broken": false,
		"frozen": false,
		"counterable": false,
		"heavy": false,
		"in": 1.84,
	}
	assert_eq(CombatPanel.attack_text(t, e, 1.25), "Attack in 1.8 s")
	t["staggered"] = true
	t["broken"] = true
	e.stagger = 2.5
	assert_eq(CombatPanel.attack_text(t, e, 1.25), "BREAK 2.0 s  ·  ×1.5 damage")


func test_outside_the_fight_the_line_says_why_there_is_no_countdown() -> void:
	var e := Enemy.new()
	e.hp = 10
	var t := {"active": false}
	assert_eq(CombatPanel.attack_text(t, e, 1.25), "Coming closer")
	e.hp = 0
	assert_eq(CombatPanel.attack_text(t, e, 1.25), "Defeated")


func test_the_mechas_charge_says_how_to_fire_it() -> void:
	var m := PartyMember.new(Hero.create(Classes.MECHA))
	m.add_charge(10)
	var half := ceili(m.charge_cap() / 2.0)
	assert_eq(
		CombatPanel.charge_text(m, true),
		"CHARGE 10 / %d  ·  fires at %d" % [m.charge_cap(), half],
		"under half: when a chain will fire it"
	)
	m.charge = half
	assert_eq(
		CombatPanel.charge_text(m, true),
		"CHARGE %d / %d  ·  chain to fire" % [half, m.charge_cap()]
	)
	assert_eq(CombatPanel.buff_text(&"plating", 1, m), "PLATING ×1  ·  hits -15%")


# Review mecha round 1 F3: "firing" showed while no foe was in reach.
func test_a_full_charge_says_when_it_will_fire() -> void:
	var m := PartyMember.new(Hero.create(Classes.MECHA))
	m.add_charge(9999)
	assert_eq(CombatPanel.charge_text(m, true), "CHARGE FULL  ·  firing")
	assert_eq(CombatPanel.charge_text(m, false), "CHARGE FULL  ·  holding", "no promise")


# Review F3: Cover (now Taunt) had no words in the panel and none over the
# Knight in the strip, and the party panel's two buff rows could hide it.
func test_every_member_buff_has_words_in_the_panel_and_the_strip() -> void:
	for id: StringName in [&"ward", &"dodge", &"taunt", &"plating"]:  # Those Kit adds by name.
		assert_true(PartyMember.BUFF_WORDS.has(id), "%s in the panel and the strip" % id)
	var m := member(Classes.KNIGHT)
	assert_eq(CombatPanel.buff_text(&"taunt", 1, m), "TAUNT  ·  the next hit comes to you")


func test_the_party_panel_names_every_buff_even_past_its_rows() -> void:
	var m := member(Classes.KNIGHT)
	m.buffs.add(&"surge", 1, 5.0, 1)
	m.buffs.add(&"shield_wall", 1, 4.0, 1)
	m.buffs.add(&"taunt", 1, 3.0, 1)
	var lines := PartyPanel.buff_lines(m)
	assert_eq(lines.size(), PartyPanel.MEMBER_BUFF_ROWS)
	assert_string_contains(lines[0]["text"], "SURGE")
	assert_string_contains(lines[1]["text"], "SHIELD WALL")
	assert_string_contains(lines[1]["text"], "TAUNT", "the last row lists the rest")
	assert_eq(lines[1]["left"], 3.0, "its timer is the soonest to run out")


# Phase 3 review F1: past the rows, a ward was named with the raw "%s %d".
func test_a_ward_past_the_party_rows_is_named_in_words() -> void:
	var m := PartyMember.new(Hero.at_level(6, Classes.KNIGHT))
	m.buffs.add(&"taunt", 1, 10.0, 1)
	m.buffs.add(&"shield_wall", 1, 10.0, 1)
	m.buffs.add(&"ward", 40, 10.0, 12)
	var lines := PartyPanel.buff_lines(m)
	assert_string_contains(lines[-1]["text"], "SHIELD 12")
	assert_false(lines[-1]["text"].contains("%"), lines[-1]["text"])
