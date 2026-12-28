# gdlint: disable=max-public-methods
extends GutTest
## Microbenchmarks for tools/quality.sh (not part of the test suites). The
## autoplay bot plays a busy stage on fixed seeds while each part of a frame
## is timed apart: the board's, the battle's and the game's logic, and the
## board's and the strip's drawing. Prints one line per part:
##   BENCH <part> median_us <n> p99_us <n>
## Wall-clock numbers: compare runs on the same machine only.

const MAIN := preload("res://game/main.tscn")
const BOT := preload("res://tests/helpers/autoplay_bot.gd")
const DT: float = 1.0 / 60.0
const FRAMES: int = 1500
const DRAW_FRAMES: int = 300


## A board that times its own drawing.
class TimedBoard:
	extends StackBoard
	var costs: Array[float] = []

	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		super._draw()
		costs.append(float(Time.get_ticks_usec() - t0))


## A battle that times its own drawing.
class TimedBattle:
	extends Battle
	var costs: Array[float] = []

	func _draw() -> void:
		var t0 := Time.get_ticks_usec()
		super._draw()
		costs.append(float(Time.get_ticks_usec() - t0))


var _real_settings_path: String


func before_all() -> void:
	_real_settings_path = Settings.save_path
	Settings.save_path = "user://test_settings_bench.cfg"
	Settings.reset_to_defaults()


func after_all() -> void:
	Sound.stop_all()
	Settings.reset_to_defaults()
	Settings.save_path = _real_settings_path
	for p in [
		"user://test_settings_bench.cfg",
		"user://test_quest_bench.save",
		"user://test_run_bench.save",
		"user://test_run_dual_bench.save",
		"user://test_profile_bench.save",
	]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func report(part: String, costs: Array[float]) -> void:
	costs.sort()
	var median := costs[costs.size() / 2]
	var p99 := costs[int(costs.size() * 0.99)]
	gut.p("BENCH %s median_us %.1f p99_us %.1f" % [part, median, p99])


func test_logic_per_frame() -> void:
	seed(20261227)
	var game: Node2D = MAIN.instantiate()
	game.save_path = "user://test_quest_bench.save"
	game.run_path = "user://test_run_bench.save"
	game.dual_run_path = "user://test_run_dual_bench.save"
	game.profile_path = "user://test_profile_bench.save"
	add_child_autofree(game)
	for n: Node in [game.board, game.battle, game]:
		n.set_process(false)
	var bot: Node = BOT.new()
	bot.board = game.board
	bot.enabled = true
	bot.difficulty = 1
	bot.set_process(false)
	add_child_autofree(bot)
	game.start_run()
	var parts := {"board": [] as Array[float], "battle": [] as Array[float]}
	parts["game"] = [] as Array[float]
	for i in FRAMES:
		bot._process(DT)
		var t0 := Time.get_ticks_usec()
		game.board._process(DT)
		var t1 := Time.get_ticks_usec()
		game.battle._process(DT)
		var t2 := Time.get_ticks_usec()
		game._process(DT)
		var t3 := Time.get_ticks_usec()
		parts["board"].append(float(t1 - t0))
		parts["battle"].append(float(t2 - t1))
		parts["game"].append(float(t3 - t2))
		if game.screen == game.Screen.FAILED:
			game.retry_stage()
		elif game.screen != game.Screen.PLAY:
			game.start_run()
	for k: String in parts:
		report("logic_" + k, parts[k])
	game.board.reset(1)
	pass_test("timed")


func test_drawing() -> void:
	seed(20261227)
	var board := TimedBoard.new()
	add_child_autofree(board)
	board.set_process(false)
	board.reset(7)
	board.active = true
	var battle := TimedBattle.new()
	add_child_autofree(battle)
	battle.set_process(false)
	battle.start_stage(2, Hero.create(Classes.KNIGHT))
	battle.active = true
	for i in DRAW_FRAMES:
		board.step(DT)
		battle.step(DT)
		if i % 20 == 0:
			battle.feed([{"color": i % 5, "pos": Vector2(480, 300), "delay": 0.0}], 1)
		board.queue_redraw()
		battle.queue_redraw()
		await get_tree().process_frame
	assert_gt(board.costs.size(), 0, "the board drew")
	if not board.costs.is_empty():
		report("draw_board", board.costs)
	if not battle.costs.is_empty():
		report("draw_battle", battle.costs)
	board.reset(1)
