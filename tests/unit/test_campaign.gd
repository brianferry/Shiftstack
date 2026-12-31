# gdlint: disable=max-public-methods
extends GutTest
## Campaign data: stages, areas, enemies, bosses and scaling, for the one
## road (D-026). Written against the data's shape rather than fixed counts,
## so the campaign can grow.

const MIN_FOES: int = 4
const MAX_FOES: int = 7


## The areas the road visits, in order.
func areas_of() -> Array[int]:
	var out: Array[int] = []
	for s: Dictionary in Campaign.stages():
		if s["area"] not in out:
			out.append(s["area"])
	return out


func test_every_area_has_stages_in_order() -> void:
	var last_area := 0
	for n in range(1, Campaign.stage_count() + 1):
		var area: int = Campaign.stages()[n - 1]["area"]
		assert_between(area, last_area, last_area + 1, "stage %d keeps areas in order" % n)
		last_area = area
	assert_eq(areas_of().size(), Campaign.AREAS.size(), "the road visits every area")
	for a in areas_of():
		assert_gt(Campaign.stages_in_area(a), 0, "area %d has a stage" % a)


func test_every_foe_exists_and_stages_have_a_handful() -> void:
	for n in range(1, Campaign.stage_count() + 1):
		var foes: Array = Campaign.stages()[n - 1]["foes"]
		assert_between(foes.size(), MIN_FOES, MAX_FOES, "stage %d foe count" % n)
		for kind: String in foes:
			assert_has(Campaign.ENEMIES, kind, "stage %d" % n)
			assert_true(
				ResourceLoader.exists(ClayCast.path(Campaign.ENEMIES[kind]["sprite"])), kind
			)


func test_each_area_ends_with_a_boss_and_bosses_only_come_last() -> void:
	var list := Campaign.stages()
	for n in range(1, list.size() + 1):
		var s: Dictionary = list[n - 1]
		var foes: Array = s["foes"]
		var bosses := foes.filter(func(k: String) -> bool: return k in Campaign.BOSS_KINDS)
		var last_in_area := Campaign.stage_in_area(n) == Campaign.stages_in_area(s["area"])
		assert_eq(Campaign.is_boss_stage(n), last_in_area, "stage %d" % n)
		assert_eq(bosses.size(), 1 if last_in_area else 0, "stage %d boss count" % n)
		assert_eq(foes.has("final"), n == list.size(), "only the last stage has the final")
		if last_in_area:
			for key in ["boss", "boss_sprite", "weak"]:
				assert_true(s.has(key), "stage %d has %s" % [n, key])
			assert_true(ResourceLoader.exists(ClayCast.path(s["boss_sprite"])), s["boss"])


func test_every_boss_has_its_own_name() -> void:
	var names: Array[String] = []
	for s: Dictionary in Campaign.STAGES:
		if s.has("boss") and s["boss"] not in names:
			names.append(s["boss"])
	assert_eq(names.size(), Campaign.AREAS.size(), "one boss name an area")


func test_ember_peak_ends_with_a_plain_boss() -> void:
	var at := 0
	for n in range(1, Campaign.stage_count() + 1):
		if Campaign.stage_info(n)["area_name"] == "Ember Peak":
			at = n
	assert_gt(at, 0, "Ember Peak is on the road")
	assert_eq(Campaign.stage_info(at)["foes"][-1], "boss", "not the end of the road")
	assert_lt(at, Campaign.stage_count())


func test_stage_info_merges_area_and_names_the_stage() -> void:
	var info := Campaign.stage_info(2)
	var area: Dictionary = Campaign.AREAS[Campaign.STAGES[1]["area"]]
	assert_string_starts_with(info["name"], area["name"])
	assert_eq(info["area_name"], area["name"])
	assert_eq(info["scenery"], area["scenery"])
	assert_eq(info["foes"], Campaign.STAGES[1]["foes"])
	for key in ["music", "scenery", "level"]:
		assert_true(info.has(key), key)


func test_an_area_of_two_stages_numbers_them() -> void:
	var n := Campaign.midboss_stage()  # Frostfell II, after Frostfell I.
	var first := Campaign.stage_info(n - 1)
	var second := Campaign.stage_info(n)
	assert_eq(first["area_name"], second["area_name"])
	assert_eq(first["name"], first["area_name"] + " I")
	assert_eq(second["name"], second["area_name"] + " II")


func test_scaling_and_board_level_never_go_down() -> void:
	var list := Campaign.stages()
	for n in range(2, Campaign.stage_count() + 1):
		assert_gt(Campaign.hp_scale(n), Campaign.hp_scale(n - 1))
		assert_gt(Campaign.dmg_scale(n), Campaign.dmg_scale(n - 1))
		assert_gt(Campaign.exp_scale(n), Campaign.exp_scale(n - 1))
		assert_gte(list[n - 1]["level"], list[n - 2]["level"])
	assert_eq(Campaign.hp_scale(1), 1.0)


func test_every_area_track_exists() -> void:
	for area: Dictionary in Campaign.AREAS:
		assert_has(Sound.MUSIC, area["music"], area["name"])


func test_one_mid_boss_halfway() -> void:
	var at := Campaign.midboss_stage()
	assert_eq(at, Campaign.stage_count() / 2, "halfway (D-025)")
	assert_eq(Campaign.stage_info(at)["name"], "Frostfell II")
	assert_true(Campaign.is_boss_stage(at), "drawn and fought as a boss")
	var kinds := []
	for s: Dictionary in Campaign.stages():
		kinds.append_array(s["foes"])
	assert_eq(kinds.count("midboss"), 1, "only one")
	assert_true("midboss" in Campaign.BOSS_KINDS)
	var hp := func(kind: String) -> int: return Campaign.ENEMIES[kind]["hp"]
	assert_between(hp.call("midboss"), hp.call("boss"), hp.call("final"), "between the two")
