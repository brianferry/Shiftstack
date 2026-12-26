# gdlint: disable=max-public-methods
extends GutTest
## Campaign data: stages, areas, enemies, bosses and scaling. Written against
## the data's shape rather than fixed counts, so the campaign can grow.

const MIN_FOES: int = 4
const MAX_FOES: int = 7


func test_every_area_has_stages_in_order() -> void:
	assert_gte(Campaign.stage_count(), Campaign.AREAS.size())
	var last_area := 0
	for n in range(1, Campaign.stage_count() + 1):
		var area: int = Campaign.STAGES[n - 1]["area"]
		assert_between(area, last_area, last_area + 1, "stage %d keeps areas in order" % n)
		last_area = area
	for a in Campaign.AREAS.size():
		assert_gt(Campaign.stages_in_area(a), 0, "area %d has a stage" % a)


func test_every_foe_exists_and_stages_have_a_handful() -> void:
	for n in range(1, Campaign.stage_count() + 1):
		var foes: Array = Campaign.STAGES[n - 1]["foes"]
		assert_between(foes.size(), MIN_FOES, MAX_FOES, "stage %d foe count" % n)
		for kind: String in foes:
			assert_has(Campaign.ENEMIES, kind, "stage %d" % n)


func test_each_area_ends_with_a_boss_and_bosses_only_come_last() -> void:
	for n in range(1, Campaign.stage_count() + 1):
		var s: Dictionary = Campaign.STAGES[n - 1]
		var foes: Array = s["foes"]
		var bosses := foes.filter(func(k: String) -> bool: return k in Campaign.BOSS_KINDS)
		var last_in_area := Campaign.stage_in_area(n) == Campaign.stages_in_area(s["area"])
		assert_eq(Campaign.is_boss_stage(n), last_in_area, "stage %d" % n)
		assert_eq(bosses.size(), 1 if last_in_area else 0, "stage %d boss count" % n)
		if last_in_area:
			for key in ["boss", "boss_sprite", "weak"]:
				assert_true(s.has(key), "stage %d has %s" % [n, key])
	assert_eq(Campaign.STAGES[-1]["foes"][-1], "final", "the last stage ends with the final boss")


func test_stage_info_merges_area_and_names_the_stage() -> void:
	var info := Campaign.stage_info(2)
	var area: Dictionary = Campaign.AREAS[Campaign.STAGES[1]["area"]]
	assert_string_starts_with(info["name"], area["name"])
	assert_eq(info["area_name"], area["name"])
	assert_eq(info["sky"], area["sky"])
	assert_eq(info["foes"], Campaign.STAGES[1]["foes"])
	for key in ["music", "sky", "hill", "ground", "level"]:
		assert_true(info.has(key), key)


func test_scaling_and_board_level_never_go_down() -> void:
	for n in range(2, Campaign.stage_count() + 1):
		assert_gt(Campaign.hp_scale(n), Campaign.hp_scale(n - 1))
		assert_gt(Campaign.dmg_scale(n), Campaign.dmg_scale(n - 1))
		assert_gt(Campaign.exp_scale(n), Campaign.exp_scale(n - 1))
		assert_gte(Campaign.STAGES[n - 1]["level"], Campaign.STAGES[n - 2]["level"])
	assert_eq(Campaign.hp_scale(1), 1.0)


func test_every_area_track_exists() -> void:
	for area: Dictionary in Campaign.AREAS:
		assert_has(Sound.MUSIC, area["music"], area["name"])
