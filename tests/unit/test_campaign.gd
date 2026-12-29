# gdlint: disable=max-public-methods
extends GutTest
## Campaign data: stages, areas, enemies, bosses and scaling, for Normal's
## campaign and Dual Mode's longer one. Written against the data's shape
## rather than fixed counts, so the campaigns can grow.

const MIN_FOES: int = 4
const MAX_FOES: int = 7
const MODES: Array[bool] = [false, true]


## The areas a mode visits, in order.
func areas_of(dual: bool) -> Array[int]:
	var out: Array[int] = []
	for s: Dictionary in Campaign.stages(dual):
		if s["area"] not in out:
			out.append(s["area"])
	return out


func test_every_area_has_stages_in_order() -> void:
	for dual in MODES:
		var last_area := 0
		for n in range(1, Campaign.stage_count(dual) + 1):
			var area: int = Campaign.stages(dual)[n - 1]["area"]
			assert_between(area, last_area, last_area + 1, "stage %d keeps areas in order" % n)
			last_area = area
	assert_eq(areas_of(true).size(), Campaign.AREAS.size(), "Dual visits every area")
	for a in areas_of(false):
		assert_gt(Campaign.stages_in_area(a), 0, "area %d has a stage" % a)


func test_every_foe_exists_and_stages_have_a_handful() -> void:
	for dual in MODES:
		for n in range(1, Campaign.stage_count(dual) + 1):
			var foes: Array = Campaign.stages(dual)[n - 1]["foes"]
			assert_between(foes.size(), MIN_FOES, MAX_FOES, "stage %d foe count" % n)
			for kind: String in foes:
				assert_has(Campaign.ENEMIES, kind, "stage %d" % n)
				assert_has(Battle.SPRITES, Campaign.ENEMIES[kind]["sprite"], kind)


func test_each_area_ends_with_a_boss_and_bosses_only_come_last() -> void:
	for dual in MODES:
		var list := Campaign.stages(dual)
		for n in range(1, list.size() + 1):
			var s: Dictionary = list[n - 1]
			var foes: Array = s["foes"]
			var bosses := foes.filter(func(k: String) -> bool: return k in Campaign.BOSS_KINDS)
			var last_in_area := (
				Campaign.stage_in_area(n, dual) == Campaign.stages_in_area(s["area"], dual)
			)
			assert_eq(Campaign.is_boss_stage(n, dual), last_in_area, "stage %d" % n)
			assert_eq(bosses.size(), 1 if last_in_area else 0, "stage %d boss count" % n)
			assert_eq(foes.has("final"), n == list.size(), "only the last stage has the final")
			if last_in_area:
				for key in ["boss", "boss_sprite", "weak"]:
					assert_true(s.has(key), "stage %d has %s" % [n, key])
				assert_has(Battle.SPRITES, s["boss_sprite"])


func test_every_boss_has_its_own_name() -> void:
	var names: Array[String] = []
	for s: Dictionary in Campaign.DUAL_STAGES + Campaign.STAGES:
		if s.has("boss") and s["boss"] not in names:
			names.append(s["boss"])
	assert_eq(names.size(), Campaign.AREAS.size(), "one boss name an area")


func test_dual_starts_like_normal_and_goes_further() -> void:
	assert_gt(Campaign.stage_count(true), Campaign.stage_count())
	for n in range(1, Campaign.stage_count()):
		assert_eq(Campaign.stage_info(n, true), Campaign.stage_info(n), "stage %d" % n)
	var last := Campaign.stage_info(Campaign.stage_count(), true)
	var normal := Campaign.stage_info(Campaign.stage_count())
	assert_eq(last["foes"][-1], "boss", "Ember Peak's boss is not the end in Dual")
	assert_eq(normal["foes"][-1], "final")
	last["foes"] = last["foes"].slice(0, -1)
	normal["foes"] = normal["foes"].slice(0, -1)
	assert_eq(last, normal, "otherwise Ember Peak is Normal's")


func test_stage_info_merges_area_and_names_the_stage() -> void:
	var info := Campaign.stage_info(2)
	var area: Dictionary = Campaign.AREAS[Campaign.STAGES[1]["area"]]
	assert_string_starts_with(info["name"], area["name"])
	assert_eq(info["area_name"], area["name"])
	assert_eq(info["sky"], area["sky"])
	assert_eq(info["foes"], Campaign.STAGES[1]["foes"])
	for key in ["music", "sky", "hill", "ground", "level"]:
		assert_true(info.has(key), key)


func test_an_area_of_two_stages_numbers_them() -> void:
	var first := Campaign.stage_info(Campaign.stage_count() + 1, true)
	var second := Campaign.stage_info(Campaign.stage_count() + 2, true)
	assert_eq(first["area_name"], second["area_name"])
	assert_eq(first["name"], first["area_name"] + " I")
	assert_eq(second["name"], second["area_name"] + " II")


func test_scaling_and_board_level_never_go_down() -> void:
	for dual in MODES:
		for n in range(2, Campaign.stage_count(dual) + 1):
			assert_gt(Campaign.hp_scale(n), Campaign.hp_scale(n - 1))
			assert_gt(Campaign.dmg_scale(n), Campaign.dmg_scale(n - 1))
			assert_gt(Campaign.exp_scale(n), Campaign.exp_scale(n - 1))
			var list := Campaign.stages(dual)
			assert_gte(list[n - 1]["level"], list[n - 2]["level"])
	assert_eq(Campaign.hp_scale(1), 1.0)


func test_every_area_track_exists() -> void:
	for area: Dictionary in Campaign.AREAS:
		assert_has(Sound.MUSIC, area["music"], area["name"])


func test_dual_has_one_mid_boss_halfway_and_normal_none() -> void:
	var at := Campaign.midboss_stage(true)
	assert_eq(at, Campaign.stage_count(true) / 2, "halfway (D-025)")
	assert_eq(Campaign.stage_info(at, true)["name"], "Frostfell II")
	assert_true(Campaign.is_boss_stage(at, true), "drawn and fought as a boss")
	assert_eq(Campaign.midboss_stage(false), 0, "Normal has none")
	var kinds := []
	for s: Dictionary in Campaign.stages(true):
		kinds.append_array(s["foes"])
	assert_eq(kinds.count("midboss"), 1, "only one")
	assert_true("midboss" in Campaign.BOSS_KINDS)
	var hp := func(kind: String) -> int: return Campaign.ENEMIES[kind]["hp"]
	assert_between(hp.call("midboss"), hp.call("boss"), hp.call("final"), "between the two")
