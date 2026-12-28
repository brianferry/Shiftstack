extends GutTest
## Balance of the Dual Mode campaign (slow). A bot that plays one board at a
## time, switching like a person would (tests/helpers/duo_bot.gd), plays all
## four stages as three pairs of classes, retrying a failed stage like the
## Normal sim, and spends skill points as they come (the trees Dual offers).
## The game's partner AI plays the board the bot isn't on.
## Targets:
##   - it wins nearly every run, and each pair most of its seeds
##   - a run takes 3 to 4.3 minutes: somewhat longer than Normal's (the same
##     bot plays Normal in about 2 to 4), since a person works one board at a
##     time. A person plays about half the bot's pace.
##   - it is a real fight: a hero dips low in at least half the runs
##   - the partner AI alone, with the player idle, loses stage 1 in most
##     seeds, so the player matters

const MAIN := preload("res://game/main.tscn")
const DUO_BOT := preload("res://tests/helpers/duo_bot.gd")
const DT: float = 1.0 / 60.0
const STAGE_TIME_LIMIT: float = 300.0
const MAX_TRIES: int = 3
const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
const PAIRS: Array = [
	[Classes.KNIGHT, Classes.MAGE],
	[Classes.HEALER, Classes.ROGUE],
	[Classes.KNIGHT, Classes.HEALER],
]
const MIN_WINS: int = 27  ## Of PAIRS.size() * SEEDS.size().
const MIN_PAIR_WINS: int = 8
## Tuned at Campaign.DUAL hp 1.9, dmg 1.5: median 208 s, low HP in 16 of 30.
const MEDIAN_SECONDS_MIN: float = 180.0
const MEDIAN_SECONDS_MAX: float = 260.0
## A hero's lowest HP fraction is at most this in at least half the runs.
const LOW_HP: float = 0.5
## With the player idle, the partner alone must lose stage 1 in at least this
## many seeds.
const MIN_PARTNER_ALONE_LOSSES: int = 6

var game: Node2D
var bot: Node
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = "user://test_settings_dual_slow.cfg"
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_dual_slow.save"
	game.run_path = "user://test_run_dual_slow_normal.save"
	game.dual_run_path = "user://test_run_dual_slow.save"
	game.profile_path = "user://test_profile_dual_slow.save"
	add_child_autofree(game)
	game.set_process(false)
	for b: StackBoard in game.boards:
		b.set_process(false)
	game.battle.set_process(false)
	bot = DUO_BOT.new()
	add_child_autofree(bot)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	for b: StackBoard in game.boards:
		b.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [
		"user://test_settings_dual_slow.cfg",
		"user://test_quest_dual_slow.save",
		"user://test_run_dual_slow_normal.save",
		"user://test_run_dual_slow.save",
	]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Plays the current stage until it ends. Returns [screen, seconds, lowest HP
## fraction, how it ended: "won", "topped" or "fell"].
func play_stage(switching: bool, playing: bool = true) -> Array:
	bot.setup(game, 1)
	bot.switching = switching
	bot.playing = playing
	var t := 0.0
	var low := 1.0
	while t < STAGE_TIME_LIMIT and game.screen == game.Screen.PLAY:
		t += DT
		bot.step(DT)
		for b: StackBoard in game.boards:
			if b.active:
				b.step(DT)
		if game.battle.active:
			game.battle.step(DT)
		game._process(DT)
		for h: Hero in game.heroes:
			low = minf(low, float(h.hp) / h.max_hp)
	var how := "won"
	if game.screen == game.Screen.FAILED:
		var text: String = (game.get_node("HUD/Banner") as Label).text
		how = "topped" if text.contains("topped") else "fell"
	elif game.screen == game.Screen.PLAY:
		how = "timeout"
	return [game.screen, t, low, how]


## Spends each hero's points on the first skill it can learn (first tiers,
## then second tiers, in the trees Dual offers), tree by tree as the game
## opens them.
func spend_points() -> void:
	game._lock = 0.0
	game._banner_action()
	while game.screen == game.Screen.SKILLS:
		var h: Hero = game.skill_tree.hero
		while h.skill_points > 0:
			var picked := false
			for t in range(1, Skills.TIERS + 1):
				for b in Skills.branches(h.role, true):
					if not picked and Skills.learn(h, Skills.at(h.role, b, t)):
						picked = true
			if not picked:
				break
		game.skill_tree.close()


## Plays a whole Dual run. Returns [won, seconds, lowest HP fraction, line].
func play_run(pair: Array, run_seed: int) -> Array:
	seed(run_seed)
	game.start_run(pair[0], pair[1])
	var seconds := 0.0
	var low := 1.0
	var tries := 0
	var log := PackedStringArray()
	while true:
		var r := play_stage(true)
		seconds += r[1]
		low = minf(low, r[2])
		tries += 1
		if r[0] == game.Screen.VICTORY:
			break
		if r[0] == game.Screen.STAGE_CLEAR:
			log.append("%d" % tries)
			tries = 0
			spend_points()
			continue
		log.append("x(%s)" % r[3])
		if tries >= MAX_TRIES or r[3] == "timeout":
			break
		game.retry_stage()
	var won: bool = game.screen == game.Screen.VICTORY
	if won:
		log.append("%d" % tries)
	var lvs := "/".join(game.heroes.map(func(h: Hero) -> String: return str(h.lv)))
	var line := (
		"%4d  %6s  %5.0f  %5.2f  LV %s  tries %s"
		% [run_seed, "won" if won else "lost", seconds, low, lvs, " ".join(log)]
	)
	return [won, seconds, low, line]


func test_the_bot_wins_dual_runs_in_about_five_minutes() -> void:
	var wins := 0
	var times: Array[float] = []
	var low_runs := 0
	var rows: Array[String] = []
	var pair_wins: Array[int] = []
	for pair: Array in PAIRS:
		rows.append("%s + %s" % [pair[0], pair[1]])
		rows.append("seed  result  secs  lowHP  levels  tries per stage")
		var won_here := 0
		for s in SEEDS:
			var r := play_run(pair, s)
			won_here += 1 if r[0] else 0
			times.append(r[1])
			low_runs += 1 if r[2] <= LOW_HP else 0
			rows.append(r[3])
		pair_wins.append(won_here)
		wins += won_here
	times.sort()
	var n := times.size()
	var median := (times[n / 2 - 1] + times[n / 2]) / 2.0
	rows.append(
		(
			"wins %d/%d %s, median %.0f s, low HP in %d runs"
			% [wins, n, str(pair_wins), median, low_runs]
		)
	)
	gut.p("\n".join(rows))
	assert_gte(wins, MIN_WINS, "nearly every run is won")
	for i in PAIRS.size():
		assert_gte(pair_wins[i], MIN_PAIR_WINS, "%s wins most seeds" % str(PAIRS[i]))
	assert_between(median, MEDIAN_SECONDS_MIN, MEDIAN_SECONDS_MAX, "a bit longer than Normal")
	assert_gte(low_runs * 2, n, "a hero dips to %.0f%% HP" % (LOW_HP * 100))


func test_the_partner_alone_loses() -> void:
	var losses := 0
	for s in SEEDS:
		seed(s)
		game.start_run(Classes.KNIGHT, Classes.MAGE)
		var r := play_stage(false, false)
		losses += 0 if r[0] == game.Screen.STAGE_CLEAR else 1
	gut.p("partner alone: lost stage 1 in %d/%d seeds" % [losses, SEEDS.size()])
	assert_gte(losses, MIN_PARTNER_ALONE_LOSSES, "the player matters")
