extends GutTest
## Performance guard (slow). The bot plays the left board of a busy stage, the
## partner AI the right, while the game's per-frame work (both boards, the
## battle, the HUD and the partner) is timed directly, so the numbers are
## CPU cost, not headless frame pacing. Budgets are loose regression limits,
## far under a 16.7 ms frame, set from the first measurement (median about
## 0.15 ms, worst about 0.7 ms on the dev machine). Rendering was measured
## separately under Xvfb with software GL: about 5 ms a frame and 140 draw
## calls (see docs/web.md).

const MAIN := preload("res://game/main.tscn")
const BOT := preload("res://tests/helpers/autoplay_bot.gd")
const DT: float = 1.0 / 60.0
const FRAMES: int = 1200
const MEDIAN_BUDGET_MS: float = 1.0
const WORST_BUDGET_MS: float = 6.0

var game: Node2D
var bot: Node
var _real_settings_path: String


func before_each() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = "user://test_settings_perf.cfg"
	Settings.reset_to_defaults()
	game = MAIN.instantiate()
	game.save_path = "user://test_quest_perf.save"
	game.run_path = "user://test_run_perf.save"
	game.profile_path = "user://test_profile_perf.save"
	add_child_autofree(game)
	for b: StackBoard in game.boards:
		b.set_process(false)
	game.battle.set_process(false)
	game.set_process(false)
	bot = BOT.new()
	bot.board = game.board
	bot.enabled = true
	bot.difficulty = 1
	bot.set_process(false)
	add_child_autofree(bot)


func after_each() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile_path))
	Sound.stop_all()
	for b: StackBoard in game.boards:
		b.reset(1)
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [
		"user://test_settings_perf.cfg", "user://test_quest_perf.save", "user://test_run_perf.save"
	]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func test_game_frame_cost_stays_small_on_a_busy_board() -> void:
	if not OS.get_environment("CI").is_empty():
		pending("Wall-clock budgets are noise on shared CI runners; run --slow locally.")
		return
	game.start_run()
	var costs: Array[float] = []
	for i in FRAMES:
		bot._process(DT)
		var t0 := Time.get_ticks_usec()
		for b: StackBoard in game.boards:
			b._process(DT)
		game.battle._process(DT)
		game._process(DT)
		costs.append((Time.get_ticks_usec() - t0) / 1000.0)
		if game.screen == game.Screen.FAILED:
			game.retry_stage()
		elif game.screen != game.Screen.PLAY:
			game.start_run()
	costs.sort()
	var median := costs[costs.size() / 2]
	var worst := costs[-1]
	gut.p(
		(
			"game frame cost: median %.3f ms, p99 %.3f ms, worst %.3f ms"
			% [median, costs[int(costs.size() * 0.99)], worst]
		)
	)
	assert_lt(median, MEDIAN_BUDGET_MS, "median game work per frame")
	assert_lt(worst, WORST_BUDGET_MS, "worst game work per frame")
