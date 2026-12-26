extends GutTest
## The combat panel's feed (CombatFeed): events newest first, kept to SIZE,
## and the words that say what a clear did.

const KIND := StackBoard.Kind


func test_a_clear_waits_for_its_orbs_then_says_what_they_did() -> void:
	var feed := CombatFeed.new()
	var id := feed.add("", {KIND.SWORD: 3}, 1, 3)
	var e: Dictionary = feed.entries()[0]
	assert_eq(CombatFeed.describe(e), "...", "orbs still flying")
	feed.credit(id, "dmg", 12)
	feed.credit(id, "dmg", 12)
	feed.tag(id, "FURY ×2")
	assert_eq(CombatFeed.describe(e), "FURY ×2 · 24 dmg")


func test_chains_heals_and_exp_are_named() -> void:
	var feed := CombatFeed.new()
	var id := feed.add("", {KIND.HEART: 3, KIND.STAR: 3}, 2)
	feed.credit(id, "heal", 9)
	feed.credit(id, "exp", 4)
	assert_eq(CombatFeed.describe(feed.entries()[0]), "+9 HP · +4 EXP · Chain ×2")


func test_newest_first_and_only_the_last_few_kept() -> void:
	var feed := CombatFeed.new()
	var first := feed.add("first")
	for i in CombatFeed.SIZE:
		feed.add("event %d" % i)
	assert_eq(feed.entries().size(), CombatFeed.SIZE)
	assert_eq(feed.entries()[0]["text"], "event %d" % (CombatFeed.SIZE - 1))
	feed.credit(first, "dmg", 5)  # Dropped: ignored, no error.
	feed.tag(first, "LOST")
	assert_false(feed.entries().any(func(e: Dictionary) -> bool: return e["id"] == first))


func test_a_named_event_shows_only_its_text_until_credited() -> void:
	var feed := CombatFeed.new()
	var id := feed.add("COUNTER!")
	assert_eq(CombatFeed.describe(feed.entries()[0]), "", "no '...' for a named event")
	feed.tag(id, "RIPOSTE!")
	feed.credit(id, "dmg", 40)
	assert_eq(CombatFeed.describe(feed.entries()[0]), "RIPOSTE! · 40 dmg")


func test_zero_credits_are_ignored_and_clear_empties() -> void:
	var feed := CombatFeed.new()
	var id := feed.add("", {KIND.FROST: 3}, 1, 3)
	feed.credit(id, "dmg", 0)
	assert_eq(CombatFeed.describe(feed.entries()[0]), "...")
	for i in 3:
		feed.land(id)
	assert_eq(CombatFeed.describe(feed.entries()[0]), "no effect", "all landed, nothing done")
	feed.clear()
	assert_true(feed.entries().is_empty())


# Review 1b F3: long rows were cut from the end, losing the skill words.
func test_skill_words_come_first_so_a_cut_row_keeps_them() -> void:
	var feed := CombatFeed.new()
	var id := feed.add("", {KIND.SWORD: 3}, 2)
	feed.credit(id, "dmg", 36)
	feed.tag(id, "FURY ×3")
	assert_eq(CombatFeed.describe(feed.entries()[0]), "FURY ×3 · 36 dmg · Chain ×2")
