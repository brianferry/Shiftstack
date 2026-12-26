extends GutTest
## Balance of the dual-board test mode (slow). A bot that plays one board at
## a time, switching like a person would, fights Campaign.DUO. Targets:
##   - the Normal bot wins nearly every seed, in about a minute and a half
##   - it is a real fight: a member dips low in at least half the seeds
##   - ignoring one board loses most seeds, so both plates matter

const MAIN := preload("res://game/main.tscn")
const DUO_BOT := preload("res://tests/helpers/duo_bot.gd")
const DT: float = 1.0 / 60.0
const FIGHT_TIME_LIMIT: float = 300.0
const SEEDS: Array[int] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
## 9 at 100% speed; at the 125% base it wins 8 (all losses are top-outs) and
## single changes to Campaign.DUO moved it within noise. Milestone 2 replaces
## this fight with the dual campaign, tuned on its own.
const MIN_WINS: int = 8
const MEDIAN_SECONDS_MIN: float = 75.0
const MEDIAN_SECONDS_MAX: float = 110.0
## A member's lowest HP fraction is at most this in at least half the seeds.
const LOW_HP: float = 0.6
## The bot that never switches must lose at least this many seeds.
const MIN_ONE_BOARD_LOSSES: int = 6

var game: Node2D
var duo: DuoGame
var bot: Node
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = "user://test_settings_duo_slow.cfg"
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_duo_slow.save"
	game.run_path = "user://test_run_duo_slow.save"
	game.profile_path = "user://test_profile_duo_slow.save"
	add_child_autofree(game)
	game.set_process(false)
	game.board.set_process(false)
	game.battle.set_process(false)
	game.start_duo()
	duo = game.duo
	duo.set_process(false)
	duo.battle.set_process(false)
	for b in duo.boards:
		b.set_process(false)
	bot = DUO_BOT.new()
	add_child_autofree(bot)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	game.show_menu()  # Frees the dual mode (its boards reset on exit).
	game.board.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [
		"user://test_settings_duo_slow.cfg",
		"user://test_quest_duo_slow.save",
		"user://test_run_duo_slow.save",
	]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Plays one fight to its end. Returns [won, seconds, lowest HP fraction,
## switches, how it ended: "won", "topped" or "fell"].
func play(run_seed: int, switching: bool) -> Array:
	seed(run_seed)
	duo.start()
	bot.setup(duo, 1)
	bot.switching = switching
	var t := 0.0
	var low := 1.0
	while t < FIGHT_TIME_LIMIT and duo.state == DuoGame.State.PLAY:
		t += DT
		bot.step(DT)
		for b in duo.boards:
			if b.active:
				b.step(DT)
		if duo.battle.active:
			duo.battle.step(DT)
		duo._process(DT)
		for h in duo.heroes:
			low = minf(low, float(h.hp) / h.max_hp)
	var how := "won"
	if duo.state != DuoGame.State.VICTORY:
		how = "topped" if duo.get_node("HUD/Banner").text.contains("topped") else "fell"
	return [duo.state == DuoGame.State.VICTORY, t, low, bot.switches, how]


func test_normal_bot_beats_the_duo_boss_in_about_ninety_seconds() -> void:
	var wins := 0
	var times: Array[float] = []
	var low_seeds := 0
	var rows: Array[String] = ["seed  result  seconds  lowHP  switches"]
	for s in SEEDS:
		var r := play(s, true)
		wins += 1 if r[0] else 0
		times.append(r[1])
		low_seeds += 1 if r[2] <= LOW_HP else 0
		rows.append("%4d  %6s  %7.0f  %5.2f  %8d" % [s, r[4], r[1], r[2], r[3]])
	times.sort()
	var median := (times[4] + times[5]) / 2.0
	rows.append(
		"wins %d/%d, median %.0f s, low HP in %d seeds" % [wins, SEEDS.size(), median, low_seeds]
	)
	gut.p("\n".join(rows))
	assert_gte(wins, MIN_WINS, "beatable")
	assert_between(median, MEDIAN_SECONDS_MIN, MEDIAN_SECONDS_MAX, "about a minute and a half")
	assert_gte(low_seeds * 2, SEEDS.size(), "a member dips to %.0f%% HP" % (LOW_HP * 100))


func test_ignoring_one_board_loses() -> void:
	var losses := 0
	for s in SEEDS:
		var r := play(s, false)
		losses += 0 if r[0] else 1
	gut.p("never switching: lost %d/%d" % [losses, SEEDS.size()])
	assert_gte(losses, MIN_ONE_BOARD_LOSSES, "both plates matter")
