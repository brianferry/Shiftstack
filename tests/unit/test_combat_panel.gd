extends GutTest
## The combat panel's words (CombatPanel's static text helpers): what a buff
## does right now, the foe's next attack and its status.


func member(role: StringName) -> PartyMember:
	return PartyMember.new(Hero.create(role))


func test_buff_rows_say_what_the_buff_does_now() -> void:
	var m := member(Classes.KNIGHT)
	m.hero.skills[&"fury"] = true
	m.buffs.add(&"fury", 3, 5.0, 2)
	assert_eq(CombatPanel.buff_text(&"fury", 2, m), "FURY ×2  ·  strikes ×3")
	assert_eq(CombatPanel.buff_text(&"guard", 2, m), "GUARD 2  ·  halves the next hit")
	assert_eq(CombatPanel.buff_text(&"haste", 3, m), "HASTE ×3  ·  swings +150%")
	assert_string_contains(CombatPanel.buff_text(&"regen", 1, m), "HP a second")


func test_attack_line_counts_down_in_wall_seconds() -> void:
	var e := Battle.Enemy.new()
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
	var e := Battle.Enemy.new()
	e.hp = 10
	var t := {"active": false}
	assert_eq(CombatPanel.attack_text(t, e, 1.25), "Coming closer")
	e.hp = 0
	assert_eq(CombatPanel.attack_text(t, e, 1.25), "Defeated")


func test_status_names_poison_and_chill() -> void:
	var e := Battle.Enemy.new()
	assert_eq(CombatPanel.status_text(e, 1.0), "")
	e.poison = 3.6
	e.buffs.add(&"toxin", 3, 6.0, 2)
	e.buffs.add(&"chill", 3, 5.0, 1)
	assert_eq(CombatPanel.status_text(e, 1.0), "Poison ×2  4 s   Chill ×1  spells +25%")


# Review 1b F6: poison time was shown in game seconds, not real ones.
func test_poison_shows_real_seconds_at_the_game_speed() -> void:
	var e := Battle.Enemy.new()
	e.poison = 5.0
	assert_eq(CombatPanel.status_text(e, 1.25), "Poison ×1  4 s")


func test_the_mechas_charge_says_how_to_fire_it() -> void:
	var m := PartyMember.new(Hero.create(Classes.MECHA))
	m.add_charge(10)
	assert_eq(CombatPanel.charge_text(m, true), "CHARGE 10 / %d  ·  chain to fire" % m.charge_cap())
	m.add_charge(9999)
	m.buffs.add(&"lock", 3, 5.0, 2)
	assert_eq(CombatPanel.buff_text(&"lock", 2, m), "LOCK ×2  ·  cannon ×2.0")
	assert_eq(CombatPanel.buff_text(&"plating", 1, m), "PLATING ×1  ·  hits -15%")


# Review mecha round 1 F3: "firing" showed while no foe was in reach.
func test_a_full_charge_says_when_it_will_fire() -> void:
	var m := PartyMember.new(Hero.create(Classes.MECHA))
	m.add_charge(9999)
	assert_eq(CombatPanel.charge_text(m, true), "CHARGE FULL  ·  firing")
	assert_eq(CombatPanel.charge_text(m, false), "CHARGE FULL  ·  holding", "no promise")
