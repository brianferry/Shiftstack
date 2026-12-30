extends GutTest
## Unlock rules (D-026: by the stage cleared), the old-profile migration, and
## the profile file.

const PATH := "user://test_profile_unit.save"

var p: Profile


func before_each() -> void:
	p = Profile.new()


func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_a_new_player_has_the_knight_and_the_healer() -> void:
	assert_true(p.unlocked(Classes.KNIGHT))
	assert_true(p.unlocked(Classes.HEALER))
	for role: StringName in [Classes.MAGE, Classes.ROGUE, Classes.MECHA]:
		assert_false(p.unlocked(role), role)


func test_the_ladder_follows_the_road() -> void:
	var opened := {}
	for n in range(1, Campaign.stage_count() + 1):
		var before := p.copy()
		p.record_clear(n)
		for name in p.newly_unlocked(before):
			opened[name] = n
	assert_eq(opened, {"Mage": 4, "Rogue": Campaign.midboss_stage(), "Mecha": 12})
	assert_eq(Campaign.stage_info(4)["area_name"], "Ember Peak", "the Mage: its boss")


func test_a_clear_never_lowers_the_best_and_the_last_is_a_win() -> void:
	p.record_clear(6)
	p.record_clear(2)
	assert_eq(p.best_stage, 6)
	assert_eq(p.wins, 0)
	p.record_clear(Campaign.stage_count())
	assert_eq(p.wins, 1)
	assert_true(p.unlocked(Classes.MECHA))
	assert_true(p.playable(Classes.MECHA))


func test_unlock_texts_name_the_stage() -> void:
	assert_eq(Profile.unlock_text(Classes.KNIGHT), "")
	assert_eq(Profile.unlock_text(Classes.HEALER), "")
	assert_eq(Profile.unlock_text(Classes.MAGE), "Beat Ember Peak's boss (stage 4).")
	assert_eq(Profile.unlock_text(Classes.ROGUE), "Beat the mid-boss (stage 6).")
	assert_eq(Profile.unlock_text(Classes.MECHA), "Win a run (clear all 12 stages).")


func test_an_old_profile_keeps_what_it_had_open() -> void:
	var cases := [
		[{}, [Classes.KNIGHT, Classes.HEALER]],
		[{"normal_wins": 1, "wins_by_class": {"knight": 1}}, [Classes.MAGE]],
		[{"normal_wins": 1, "dual_midboss": true}, Classes.ROSTER],
		[{"normal_wins": 1, "dual_wins": 1}, Classes.ROSTER],
		[
			{"normal_wins": 3, "wins_by_class": {"knight": 1, "mage": 1, "healer": 1}},
			Classes.ROSTER
		],
	]
	for c: Array in cases:
		var q := Profile.from_dict(c[0])
		for role: StringName in c[1]:
			assert_true(q.unlocked(role), "%s from %s" % [role, c[0]])
	var two_classes := {"normal_wins": 2, "wins_by_class": {"knight": 1, "mage": 1}}
	assert_false(Profile.from_dict(two_classes).unlocked(Classes.ROGUE), "not yet the three")


func test_an_old_profile_keeps_its_dual_wins() -> void:
	assert_eq(Profile.from_dict({"normal_wins": 3, "dual_wins": 2}).wins, 2, "Dual runs were runs")
	assert_eq(Profile.from_dict({"dual_wins": 2, "wins": 5}).wins, 5, "a new profile's own count")


func test_a_damaged_old_field_still_reads_the_rest() -> void:
	for bad: Variant in ["yes", 1, [true]]:
		var q := Profile.from_dict({"dual_midboss": bad, "normal_wins": 1})
		assert_true(q.unlocked(Classes.MAGE), "the Normal win still counts past %s" % [bad])
		assert_false(q.unlocked(Classes.ROGUE), "and %s is not the mid-boss" % [bad])


func test_save_and_load() -> void:
	p.record_clear(7)
	p.wins = 2
	p.save_to(PATH)
	var q := Profile.load_from(PATH)
	assert_eq(q.to_dict(), p.to_dict())
	assert_eq(q.to_dict(), {"best_stage": 7, "wins": 2})


func test_a_damaged_file_counts_as_nothing() -> void:
	var damaged := {
		"best_stage": "lots",
		"wins": -3,
		"normal_wins": "x",
		"wins_by_class": {"wizard": 3, "mage": "x"},
		"dual_wins": "2",
	}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_var(damaged)
	f = null
	var q := Profile.load_from(PATH)
	assert_eq(q.to_dict(), Profile.new().to_dict())
	assert_eq(Profile.load_from("user://no_such_profile.save").best_stage, 0)
	assert_eq(Profile.from_dict({"best_stage": 99}).best_stage, Campaign.stage_count())


func test_every_locked_class_says_how_to_unlock() -> void:
	for role in Classes.ROSTER:
		if not p.unlocked(role):
			assert_gt(Profile.unlock_text(role).length(), 5, role)
