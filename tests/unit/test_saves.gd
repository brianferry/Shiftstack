extends GutTest
## The save files (Saves): best progress, and the run (a pair), with old and
## damaged files ignored.

const PATH := "user://test_saves_run.save"
const BEST := "user://test_saves_best.save"


func after_each() -> void:
	for p in [PATH, BEST]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func write(data: Variant) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_var(data)


func pair() -> Array[Hero]:
	return [Hero.new(), Hero.new()]


func test_a_run_keeps_both_heroes_in_order() -> void:
	var a := Hero.create(Classes.HEALER)
	var b := Hero.create(Classes.ROGUE)
	b.skills[&"haste"] = true
	b.skills[&"vanish"] = true
	Saves.save_run(PATH, 2, 50, [a, b])
	var run := Saves.load_run(PATH)
	assert_eq([run["stage"], run["score"]], [2, 50])
	assert_eq([run["heroes"][0].role, run["heroes"][1].role], [Classes.HEALER, Classes.ROGUE])
	assert_true(run["heroes"][1].has_skill(&"vanish"), "party skills are kept")
	assert_false(run["heroes"][1].has_skill(&"haste"), "an old one-hero skill is refunded")
	assert_eq(run["heroes"][1].skill_points, 1)


# A save at a stage clear offers the skill tree on Continue; one at a stage's
# start, or an older save without the flag, goes straight in.
func test_the_tree_flag_round_trips_and_defaults_to_off() -> void:
	Saves.save_run(PATH, 2, 0, pair(), true)
	assert_true(Saves.load_run(PATH)["tree"])
	Saves.save_run(PATH, 2, 0, pair())
	assert_false(Saves.load_run(PATH)["tree"])
	var h := Hero.new().to_dict()
	write({"version": 3, "mode": "dual", "stage": 2, "score": 0, "heroes": [h, h]})
	assert_false(Saves.load_run(PATH)["tree"], "missing: off")
	write({"version": 3, "mode": "dual", "stage": 2, "score": 0, "heroes": [h, h], "tree": "yes"})
	assert_false(Saves.load_run(PATH)["tree"], "damaged: off")


func test_a_run_can_be_saved_anywhere_on_the_road() -> void:
	for n in range(1, Campaign.stage_count() + 1):
		Saves.save_run(PATH, n, 0, pair())
		assert_eq(Saves.load_run(PATH).get("stage"), n, "stage %d" % n)
	Saves.save_run(PATH, Campaign.stage_count() + 1, 0, pair())
	assert_true(Saves.load_run(PATH).is_empty(), "past the last stage")


# D-026: the one-hero mode is gone; its saves (v3 "normal", or v2) are not
# read, and the menu offers no Continue for them.
func test_an_old_normal_run_is_not_read() -> void:
	var one := [Hero.new().to_dict()]
	write({"version": 3, "mode": "normal", "stage": 2, "score": 9, "heroes": one})
	assert_true(Saves.load_run(PATH).is_empty(), "v3 normal")
	write({"version": 2, "mode": "normal", "stage": 2, "score": 9, "heroes": one})
	assert_true(Saves.load_run(PATH).is_empty(), "v2")


func test_damaged_runs_are_ignored() -> void:
	var two := [Hero.new().to_dict(), Hero.new().to_dict()]
	for data: Variant in [
		"junk",
		{"version": "3", "mode": "dual", "stage": 1, "score": 0, "heroes": two},
		{"version": 3, "mode": "dual", "stage": 99, "score": 0, "heroes": two},
		{"version": 3, "mode": "dual", "stage": 0, "score": 0, "heroes": two},
		{"version": 3, "mode": "dual", "stage": 1, "score": "0", "heroes": two},
		{"version": 3, "mode": "dual", "stage": 1, "score": 0, "heroes": two.slice(0, 1)},
		{"version": 3, "mode": "dual", "stage": 1, "score": 0, "heroes": ["x", "y"]},
		{"version": 3, "stage": 1, "score": 0, "heroes": two},
		{"version": 1, "mode": "dual", "stage": 1, "score": 0, "heroes": two},
	]:
		write(data)
		assert_true(Saves.load_run(PATH).is_empty(), str(data))


func test_clear_run_removes_the_file() -> void:
	Saves.save_run(PATH, 1, 0, pair())
	Saves.clear_run(PATH)
	assert_false(FileAccess.file_exists(PATH))


func test_best_progress_round_trips_and_defaults() -> void:
	assert_eq(Saves.load_best(BEST), {"stage": 0, "score": 0})
	Saves.save_best(BEST, {"stage": 2, "score": 300})
	assert_eq(Saves.load_best(BEST), {"stage": 2, "score": 300})
