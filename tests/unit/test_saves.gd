extends GutTest
## The save files (Saves): best progress, and a run per mode, with old and
## damaged files ignored.

const PATH := "user://test_saves_run.save"
const BEST := "user://test_saves_best.save"


func after_each() -> void:
	for p in [PATH, BEST]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func write(data: Variant) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_var(data)


func test_a_normal_run_round_trips() -> void:
	var h := Hero.create(Classes.MAGE)
	h.skills[&"chill"] = true
	Saves.save_run(PATH, Saves.NORMAL, 3, 1200, [h])
	var run := Saves.load_run(PATH, Saves.NORMAL)
	assert_eq([run["stage"], run["score"]], [3, 1200])
	assert_eq(run["heroes"].size(), 1)
	assert_eq(run["heroes"][0].role, Classes.MAGE)
	assert_true(run["heroes"][0].has_skill(&"chill"))


# A save at a stage clear offers the skill tree on Continue; one at a stage's
# start, or an older save without the flag, goes straight in.
func test_the_tree_flag_round_trips_and_defaults_to_off() -> void:
	Saves.save_run(PATH, Saves.NORMAL, 2, 0, [Hero.new()], true)
	assert_true(Saves.load_run(PATH, Saves.NORMAL)["tree"])
	Saves.save_run(PATH, Saves.NORMAL, 2, 0, [Hero.new()])
	assert_false(Saves.load_run(PATH, Saves.NORMAL)["tree"])
	var h := Hero.new().to_dict()
	write({"version": 3, "mode": "normal", "stage": 2, "score": 0, "heroes": [h]})
	assert_false(Saves.load_run(PATH, Saves.NORMAL)["tree"], "missing: off")
	write({"version": 3, "mode": "normal", "stage": 2, "score": 0, "heroes": [h], "tree": "yes"})
	assert_false(Saves.load_run(PATH, Saves.NORMAL)["tree"], "damaged: off")


func test_a_dual_run_keeps_both_heroes_in_order() -> void:
	var a := Hero.create(Classes.HEALER)
	var b := Hero.create(Classes.ROGUE)
	b.skills[&"haste"] = true
	b.skills[&"vanish"] = true
	Saves.save_run(PATH, Saves.DUAL, 2, 50, [a, b])
	var run := Saves.load_run(PATH, Saves.DUAL)
	assert_eq([run["heroes"][0].role, run["heroes"][1].role], [Classes.HEALER, Classes.ROGUE])
	assert_true(run["heroes"][1].has_skill(&"vanish"), "Dual skills are kept")
	assert_false(run["heroes"][1].has_skill(&"haste"), "Normal's are refunded")
	assert_eq(run["heroes"][1].skill_points, 1)


func test_a_dual_run_can_be_saved_anywhere_on_its_longer_road() -> void:
	var pair: Array[Hero] = [Hero.new(), Hero.new()]
	for n in range(1, Campaign.stage_count(true) + 1):
		Saves.save_run(PATH, Saves.DUAL, n, 0, pair)
		assert_eq(Saves.load_run(PATH, Saves.DUAL).get("stage"), n, "Dual stage %d" % n)
	Saves.save_run(PATH, Saves.DUAL, Campaign.stage_count(true) + 1, 0, pair)
	assert_true(Saves.load_run(PATH, Saves.DUAL).is_empty(), "past Dual's last stage")
	Saves.save_run(PATH, Saves.NORMAL, Campaign.stage_count() + 1, 0, [Hero.new()])
	assert_true(Saves.load_run(PATH, Saves.NORMAL).is_empty(), "past Normal's last stage")


func test_a_run_of_the_other_mode_is_not_read() -> void:
	Saves.save_run(PATH, Saves.DUAL, 2, 0, [Hero.new(), Hero.new()])
	assert_true(Saves.load_run(PATH, Saves.NORMAL).is_empty())


func test_an_old_version_2_normal_save_still_loads() -> void:
	write(
		{"version": 2, "mode": "normal", "stage": 2, "score": 9, "heroes": [Hero.new().to_dict()]}
	)
	assert_eq(Saves.load_run(PATH, Saves.NORMAL)["stage"], 2)
	assert_true(Saves.load_run(PATH, Saves.DUAL).is_empty(), "never as a Dual run")


func test_damaged_runs_are_ignored() -> void:
	var one := [Hero.new().to_dict()]
	for data: Variant in [
		"junk",
		{"version": "3", "mode": "normal", "stage": 1, "score": 0, "heroes": one},
		{"version": 3, "mode": "normal", "stage": 99, "score": 0, "heroes": one},
		{"version": 3, "mode": "normal", "stage": 1, "score": "0", "heroes": one},
		{"version": 3, "mode": "dual", "stage": 1, "score": 0, "heroes": one},
		{"version": 3, "mode": "normal", "stage": 1, "score": 0, "heroes": ["x"]},
		{"version": 1, "mode": "normal", "stage": 1, "score": 0, "heroes": one},
	]:
		write(data)
		var mode := (
			Saves.DUAL if data is Dictionary and data.get("mode") == "dual" else Saves.NORMAL
		)
		assert_true(Saves.load_run(PATH, mode).is_empty(), str(data))


func test_clear_run_removes_the_file() -> void:
	Saves.save_run(PATH, Saves.NORMAL, 1, 0, [Hero.new()])
	Saves.clear_run(PATH)
	assert_false(FileAccess.file_exists(PATH))


func test_best_progress_round_trips_and_defaults() -> void:
	assert_eq(Saves.load_best(BEST), {"stage": 0, "score": 0})
	Saves.save_best(BEST, {"stage": 2, "score": 300})
	assert_eq(Saves.load_best(BEST), {"stage": 2, "score": 300})
