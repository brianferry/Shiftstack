extends GutTest
## Unlock rules, each path on its own, and the profile file.

const PATH := "user://test_profile_unit.save"

var p: Profile


func before_each() -> void:
	p = Profile.new()


func after_each() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


func test_a_new_player_has_only_the_knight() -> void:
	assert_true(p.unlocked(Classes.KNIGHT))
	for role: StringName in [Classes.MAGE, Classes.HEALER, Classes.ROGUE, Classes.MECHA]:
		assert_false(p.unlocked(role), role)
	assert_false(p.dual_unlocked())


func test_one_normal_win_opens_the_mage_and_dual_mode() -> void:
	p.record_normal_win(Classes.KNIGHT)
	assert_true(p.unlocked(Classes.MAGE))
	assert_true(p.dual_unlocked())
	assert_false(p.unlocked(Classes.HEALER))


func test_healer_by_playing_dual() -> void:
	p.dual_played = true
	assert_true(p.unlocked(Classes.HEALER), "playing is enough; no win needed")


func test_healer_by_two_normal_wins() -> void:
	p.record_normal_win(Classes.KNIGHT)
	p.record_normal_win(Classes.KNIGHT)
	assert_true(p.unlocked(Classes.HEALER))


func test_rogue_by_beating_dual_modes_mid_boss() -> void:
	p.dual_played = true
	assert_false(p.unlocked(Classes.ROGUE), "playing Dual isn't enough")
	p.dual_midboss = true
	assert_true(p.unlocked(Classes.ROGUE), "the mid-boss is (D-025)")
	assert_string_contains(Profile.unlock_text(Classes.ROGUE), "mid-boss")
	var q := Profile.from_dict(p.to_dict())
	assert_true(q.dual_midboss, "saved")
	assert_true(q.unlocked(Classes.ROGUE))


func test_a_dual_win_from_before_the_mid_boss_still_counts() -> void:
	p.dual_wins = 1
	assert_true(p.unlocked(Classes.ROGUE))


func test_rogue_by_beating_normal_with_three_classes() -> void:
	p.record_normal_win(Classes.KNIGHT)
	p.record_normal_win(Classes.MAGE)
	assert_false(p.unlocked(Classes.ROGUE), "two of the three")
	p.record_normal_win(Classes.KNIGHT)
	assert_false(p.unlocked(Classes.ROGUE), "three wins, but not the three classes")
	p.record_normal_win(Classes.HEALER)
	assert_true(p.unlocked(Classes.ROGUE))


func test_mecha_once_every_other_class_is_open() -> void:
	p.dual_played = true
	p.record_normal_win(Classes.KNIGHT)
	assert_false(p.unlocked(Classes.MECHA), "Rogue still locked")
	p.dual_wins = 1
	assert_true(p.unlocked(Classes.MECHA))
	assert_true(p.playable(Classes.MECHA))


func test_newly_unlocked_lists_what_a_win_opened() -> void:
	var before := p.copy()
	p.record_normal_win(Classes.KNIGHT)
	assert_eq(p.newly_unlocked(before), PackedStringArray(["Mage", "Dual Mode"]))
	before = p.copy()
	p.record_normal_win(Classes.MAGE)
	assert_eq(p.newly_unlocked(before), PackedStringArray(["Healer"]))


func test_save_and_load() -> void:
	p.record_normal_win(Classes.MAGE)
	p.dual_played = true
	p.dual_wins = 2
	p.save_to(PATH)
	var q := Profile.load_from(PATH)
	assert_eq(q.to_dict(), p.to_dict())
	assert_eq(q.wins_by_class.get(Classes.MAGE, 0), 1)


func test_a_damaged_file_counts_as_nothing() -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_var(
		{"normal_wins": "lots", "wins_by_class": {"wizard": 3, "mage": "x"}, "dual_played": 1}
	)
	f = null
	var q := Profile.load_from(PATH)
	assert_eq(q.to_dict(), Profile.new().to_dict())
	assert_eq(Profile.load_from("user://no_such_profile.save").normal_wins, 0)


func test_every_locked_class_says_how_to_unlock() -> void:
	for role in Classes.ROSTER:
		if role != Classes.KNIGHT:
			assert_gt(Profile.unlock_text(role).length(), 5, role)
	assert_string_contains(Profile.dual_unlock_text(), "Normal Mode")
