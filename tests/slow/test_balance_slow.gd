# gdlint: disable=max-public-methods
extends GutTest
## Balance checks (slow: simulates minutes of play). Run with tools/test.sh --slow.
## The autoplay bot plays the board while the battle runs. Targets:
##   - an idle board (auto-attack only) fails stage 1
##   - the Normal bot clears stage 1 within three attempts
##   - the Knight finishes the campaign with the pressure of the targets below
##   - every other class finishes about as often and as fast as the Knight
## If a tuning change breaks these, retune or update the targets on purpose.
## The game runs at Campaign.GAME_SPEED; the bot's reactions keep a person's pace.

const MAIN := preload("res://game/main.tscn")
const BOT := preload("res://tests/helpers/autoplay_bot.gd")
const DT: float = 1.0 / 60.0
const STAGE_TIME_LIMIT: float = 300.0
## Campaign targets for the Normal bot, which plays faster than most people:
## a human run should land near five minutes.
const MAX_TRIES: int = 3
## The bot clears some seeds fast: at 125% the baseline runs took 122–246 s,
## and with skills on any match a run that kept the old Fury up took 98 s.
const RUN_MIN_SECONDS: float = 90.0
const RUN_MAX_SECONDS: float = 300.0
const MIN_FINAL_LEVEL: int = 10
const FIRST_POINT_BY_STAGE: int = 2
## Skills learned before the final stage, so each run gets two picks.
const MIN_SKILLS_BEFORE_FINAL: int = 2
## Share of seeds that must get them: some seeds end stage 3 right at LV 10.
const PICKS_SEED_SHARE: float = 0.9
## Forty seeds: 3 or 15 were too few (one retry swung a 3-seed run by 40%,
## and 15 seeds tuned on read 15% while 20 others read 31%). The first 20 were
## used to tune; the last 20 only to check. Set SHIFTSTACK_SEEDS="1,2,3" to run
## other seeds (e.g. when tuning).
const CAMPAIGN_SEEDS: Array[int] = [
	3003,
	4004,
	5005,
	11,
	22,
	33,
	44,
	55,
	66,
	77,
	88,
	99,
	123,
	456,
	789,
	1001,
	2002,
	6006,
	7007,
	8008,
	1,
	2,
	3,
	4,
	5,
	6,
	7,
	8,
	9,
	10,
	12,
	13,
	14,
	15,
	16,
	17,
	18,
	19,
	20,
	21,
]
## Pressure targets for the Knight on CAMPAIGN_SEEDS: the combat-pop tuning
## measured at 125% speed (commit fbf07c2 with SHIFTSTACK_SPEED=1.25), the
## difficulty that became the base. Damage taken over the campaign is in
## max-HP units; kill time is the mean seconds to beat a foe, per stage.
const TARGET_DAMAGE: float = 1.64
const TARGET_KILL_TIME: Array[float] = [7.05, 5.7, 6.05, 6.1]
const TARGET_KILL_TIME_ALL: float = 6.24
const TARGET_LOW_HP: float = 0.67
const DAMAGE_TOLERANCE: float = 0.08  ## As a share of the target.
const KILL_TIME_TOLERANCE: float = 0.06  ## Over the whole campaign.
## One stage alone is noisier: two 20-seed sets of the same code differed by
## up to 20% on one stage, so 40 seeds still leave about ±10%.
const STAGE_KILL_TIME_TOLERANCE: float = 0.12
const LOW_HP_TOLERANCE: float = 0.04
## The other classes against the Knight, on CLASS_SEEDS: their share of won
## runs within this of his, and their median run length within this share.
const CLASS_SEEDS: Array[int] = [3003, 4004, 5005, 11, 22, 33, 44, 55, 66, 77]
const CLASS_WIN_TOLERANCE: float = 0.15
const CLASS_TIME_TOLERANCE: float = 0.2

var game: Node2D
var last_stage_time: float = 0.0
var bot: Node
## [seed, stage, damage, low HP, mean kill time] per stage, and total damage per seed.
var campaign_stats: Array = []
var campaign_damage: Array[float] = []
var seeds_with_picks: int = 0
## Per-stage pressure, summed over attempts: damage taken as a share of max HP,
## the lowest HP fraction seen, and seconds from each foe's first step into
## the fight to its defeat.
var stage_damage: float = 0.0
var stage_low_hp: float = 1.0
var stage_kills: Array[float] = []
var _t: float = 0.0
var _fight_start: float = -1.0
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = "user://test_settings_slow.cfg"
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_slow.save"
	game.run_path = "user://test_run_slow.save"
	game.dual_run_path = "user://test_run_dual_slow.save"
	game.profile_path = "user://test_profile_slow.save"
	add_child_autofree(game)
	game.board.set_process(false)
	game.battle.set_process(false)
	game.set_process(false)
	bot = BOT.new()
	bot.board = game.board
	bot.set_process(false)
	add_child_autofree(bot)
	game.battle.hero_hurt.connect(_on_hero_hurt)
	game.battle.enemy_defeated.connect(_on_enemy_defeated)


func _on_hero_hurt(amount: int) -> void:
	stage_damage += float(amount) / game.hero.max_hp


func _on_enemy_defeated(_index: int) -> void:
	if _fight_start >= 0.0:
		stage_kills.append(_t - _fight_start)
	_fight_start = -1.0


func reset_stage_stats() -> void:
	stage_damage = 0.0
	stage_low_hp = 1.0
	stage_kills.clear()


func mean_kill_time() -> float:
	var sum := 0.0
	for k in stage_kills:
		sum += k
	return sum / maxi(1, stage_kills.size())


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	game.board.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [
		"user://test_settings_slow.cfg", "user://test_quest_slow.save", "user://test_run_slow.save"
	]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Plays the current stage until it ends. Returns the screen it ended on;
## the simulated seconds are kept in last_stage_time.
func play_stage() -> int:
	var t := 0.0
	while t < STAGE_TIME_LIMIT and game.screen == game.Screen.PLAY:
		t += DT
		bot._process(DT)
		if game.board.active:
			game.board.step(DT)
		if game.battle.active:
			game.battle.step(DT)
		_t += DT
		if game.battle.phase == Battle.Phase.FIGHT and _fight_start < 0.0:
			_fight_start = _t
		if game.battle.phase != Battle.Phase.FIGHT and game.battle.phase != Battle.Phase.DYING:
			_fight_start = -1.0 if game.battle.phase != Battle.Phase.WALK else _fight_start
		stage_low_hp = minf(stage_low_hp, float(game.hero.hp) / game.hero.max_hp)
	_fight_start = -1.0
	last_stage_time = t
	gut.p(
		(
			"  stage %d ended on screen %d after %.0fs, LV %d, HP %d/%d"
			% [game.stage, game.screen, t, game.hero.lv, game.hero.hp, game.hero.max_hp]
		)
	)
	return game.screen


## Plays a stage, retrying up to `tries` times. Returns [screen, attempts, seconds].
func play_with_retries(tries: int) -> Array:
	bot.reset()
	var result := play_stage()
	var attempts := 1
	var seconds := last_stage_time
	while result == game.Screen.FAILED and attempts < tries:
		game.retry_stage()
		bot.reset()
		result = play_stage()
		attempts += 1
		seconds += last_stage_time
	return [result, attempts, seconds]


## Spends every waiting point on the first skill that can be learned: both
## first tiers, then the second tiers. Then closes the tree.
func spend_points() -> void:
	var role: StringName = game.hero.role
	while game.hero.skill_points > 0:
		var picked := false
		for t in range(1, Skills.TIERS + 1):
			for b in Skills.branches(role):
				if not picked and Skills.learn(game.hero, Skills.at(role, b, t)):
					picked = true
		if not picked:
			break
	game.skill_tree.close()


func test_idle_board_fails_stage_one() -> void:
	seed(1001)
	bot.enabled = false
	game.start_run()
	assert_eq(play_stage(), game.Screen.FAILED)


func test_normal_bot_clears_stage_one() -> void:
	seed(2002)
	bot.enabled = true
	bot.difficulty = 1
	game.start_run()
	bot.reset()
	var result := play_stage()
	var attempts := 1
	while result == game.Screen.FAILED and attempts < 3:
		game.retry_stage()
		bot.reset()
		result = play_stage()
		attempts += 1
	assert_eq(result, game.Screen.STAGE_CLEAR, "cleared within %d attempts" % attempts)


func test_normal_bot_finishes_the_campaign_in_about_five_minutes() -> void:
	var seeds := campaign_seeds()
	for run_seed in seeds:
		play_campaign(run_seed)
	var share := float(seeds_with_picks) / seeds.size()
	assert_gte(
		share, PICKS_SEED_SHARE, "%d seeds got two picks before the final" % seeds_with_picks
	)
	check_pressure()


func campaign_seeds() -> Array[int]:
	var raw := OS.get_environment("SHIFTSTACK_SEEDS")
	var seeds: Array[int] = []
	for part in raw.split(",", false):
		seeds.append(part.to_int())
	return seeds if not seeds.is_empty() else CAMPAIGN_SEEDS


## Knight pressure near the targets: damage taken, kill time per stage and
## overall (no sponges), and the lowest HP reached. The targets are for
## CAMPAIGN_SEEDS; with SHIFTSTACK_SEEDS set it only prints.
func check_pressure() -> void:
	var judge := OS.get_environment("SHIFTSTACK_SEEDS").is_empty()
	var damage := 0.0
	for d in campaign_damage:
		damage += d
	damage /= campaign_damage.size()
	var ratio := damage / TARGET_DAMAGE
	gut.p("damage taken %.3f max HP: x%.2f of the target" % [damage, ratio])
	if judge:
		assert_almost_eq(ratio, 1.0, DAMAGE_TOLERANCE, "damage taken")

	var all_kill := 0.0
	for n in range(1, Campaign.stage_count() + 1):
		var kill := 0.0
		var rows := campaign_stats.filter(func(r: Array) -> bool: return r[1] == n)
		for r: Array in rows:
			kill += r[4]
		kill /= rows.size()
		all_kill += kill
		var k_ratio := kill / TARGET_KILL_TIME[n - 1]
		gut.p("stage %d kill time %.2f s: x%.2f" % [n, kill, k_ratio])
		if judge:
			assert_almost_eq(k_ratio, 1.0, STAGE_KILL_TIME_TOLERANCE, "stage %d kill time" % n)
	all_kill /= Campaign.stage_count()
	gut.p("kill time %.2f s: x%.2f" % [all_kill, all_kill / TARGET_KILL_TIME_ALL])
	if judge:
		assert_almost_eq(all_kill / TARGET_KILL_TIME_ALL, 1.0, KILL_TIME_TOLERANCE, "no sponges")

	var low := 0.0
	for run_seed in campaign_seeds():
		var lows: Array = campaign_stats.filter(func(r: Array) -> bool: return r[0] == run_seed)
		low += lows.map(func(r: Array) -> float: return r[3]).min()
	low /= campaign_seeds().size()
	gut.p("lowest HP %.3f (target %.3f)" % [low, TARGET_LOW_HP])
	if judge:
		assert_almost_eq(low, TARGET_LOW_HP, LOW_HP_TOLERANCE, "the hero dips as low")
	else:
		gut.p("SHIFTSTACK_SEEDS is set: printed, not checked")


## The middle value (the mean of the two middle ones for an even count).
static func median_of(values: Array[float]) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	var mid := sorted.size() / 2
	if sorted.size() % 2 == 1:
		return sorted[mid]
	return (sorted[mid - 1] + sorted[mid]) / 2.0


func test_every_class_finishes_about_like_the_knight() -> void:
	var knight: Array = []
	var rows: Array[String] = ["class   won  median s  LV"]
	for role in Classes.PLAYABLE:
		var won := 0
		var times: Array[float] = []
		var levels := 0
		for run_seed in CLASS_SEEDS:
			var r := play_campaign(run_seed, role, false)
			won += 1 if r[0] else 0
			times.append(r[1])
			levels += game.hero.lv
		var median := median_of(times)
		var share := float(won) / CLASS_SEEDS.size()
		rows.append(
			"%-6s  %3d  %8.0f  %4.1f" % [role, won, median, float(levels) / CLASS_SEEDS.size()]
		)
		if role == Classes.KNIGHT:
			knight = [share, median]
			continue
		assert_almost_eq(share, knight[0], CLASS_WIN_TOLERANCE + 0.001, "%s wins" % role)
		assert_almost_eq(median / knight[1], 1.0, CLASS_TIME_TOLERANCE, "%s run length" % role)
	gut.p("\n".join(rows))


## Plays a whole campaign as `role`. With `check`, asserts the Knight's
## per-seed targets and records the pressure stats. Returns [won, seconds].
func play_campaign(run_seed: int, role: StringName = Classes.KNIGHT, check := true) -> Array:
	seed(run_seed)
	bot.enabled = true
	bot.difficulty = 1
	game.start_run(role)
	var total := 0.0
	var first_point_stage := 0
	var skills_before_final := 0
	var rows: Array[String] = [
		"seed %d %s" % [run_seed, role],
		"stage  result  tries  seconds  LV  points  skills  dmg  lowHP  ttk"
	]
	var damage := 0.0
	for n in range(1, Campaign.stage_count() + 1):
		reset_stage_stats()
		var r := play_with_retries(MAX_TRIES)
		total += r[2]
		damage += stage_damage
		if check:
			campaign_stats.append([run_seed, n, stage_damage, stage_low_hp, mean_kill_time()])
		if (
			first_point_stage == 0
			and (game.hero.skill_points > 0 or not game.hero.skills.is_empty())
		):
			first_point_stage = n
		(
			rows
			. append(
				(
					"%5d  %6d  %5d  %7.0f  %2d  %6d  %6d  %4.2f  %5.2f  %4.1f"
					% [
						n,
						r[0],
						r[1],
						r[2],
						game.hero.lv,
						game.hero.skill_points,
						game.hero.skills.size(),
						stage_damage,
						stage_low_hp,
						mean_kill_time(),
					]
				)
			)
		)
		if check:
			assert_ne(
				r[0],
				game.Screen.FAILED,
				"seed %d stage %d within %d tries" % [run_seed, n, MAX_TRIES]
			)
		if r[0] != game.Screen.STAGE_CLEAR:
			break
		game.stage += 1
		game._advance()
		if game.screen == game.Screen.SKILLS:
			spend_points()
		if game.stage == Campaign.stage_count():
			skills_before_final = game.hero.skills.size()
	gut.p("\n".join(rows))
	gut.p(
		(
			"  total %.0f s (%.1f min), LV %d, damage taken %.2f max HP"
			% [total, total / 60.0, game.hero.lv, damage]
		)
	)
	var won: bool = game.screen == game.Screen.VICTORY
	if not check:
		return [won, total]
	campaign_damage.append(damage)
	assert_eq(game.screen, game.Screen.VICTORY, "seed %d" % run_seed)
	assert_between(total, RUN_MIN_SECONDS, RUN_MAX_SECONDS, "seed %d run length" % run_seed)
	assert_gte(game.hero.lv, MIN_FINAL_LEVEL, "seed %d: two skill points by the end" % run_seed)
	assert_between(first_point_stage, 1, FIRST_POINT_BY_STAGE, "seed %d first point" % run_seed)
	if skills_before_final >= MIN_SKILLS_BEFORE_FINAL:
		seeds_with_picks += 1
	return [won, total]
