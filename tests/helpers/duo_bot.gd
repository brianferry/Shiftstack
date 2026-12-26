extends Node
## Test-only player for the dual-board mode: one autoplay bot per board, but
## only the focused board's bot plays, so it models one person with one pair
## of hands. It switches boards when the other stack gets clearly taller,
## sooner if that stack is near the top, and never twice within a short dwell.
## With `switching` off it stays on the first board (the "ignore one plate"
## baseline).

const BOT := preload("res://tests/helpers/autoplay_bot.gd")
## Seconds on a board before switching for a taller stack elsewhere.
const MIN_DWELL: float = 2.5
## Seconds before an emergency switch to a stack near the top.
const PANIC_DWELL: float = 0.8
const TALLER_BY: int = 2
const PANIC_HEIGHT: int = StackBoard.ROWS - 3

var duo: DuoGame
var switching: bool = true
var switches: int = 0
var bots: Array[Node] = []

var _dwell: float = 0.0


## Plays `d`'s boards at the autoplay bot's `difficulty`.
func setup(d: DuoGame, difficulty: int) -> void:
	duo = d
	for b in bots:
		b.queue_free()
	bots.clear()
	for board in duo.boards:
		var bot := BOT.new()
		bot.board = board
		bot.difficulty = difficulty
		bot.set_process(false)
		add_child(bot)
		bots.append(bot)
	_dwell = 0.0
	switches = 0


func step(delta: float) -> void:
	_dwell += delta
	if switching and _should_switch():
		duo.set_focus(1 - duo.focused)
		bots[duo.focused].reset()
		_dwell = 0.0
		switches += 1
	for i in bots.size():
		bots[i].enabled = i == duo.focused
		bots[i]._process(delta)


func height(i: int) -> int:
	var heights: Array[int] = bots[i]._column_heights(duo.boards[i].snapshot())
	return heights.max()


func _should_switch() -> bool:
	var me := height(duo.focused)
	var other := height(1 - duo.focused)
	if other >= PANIC_HEIGHT and other > me and _dwell >= PANIC_DWELL:
		return true
	return other - me >= TALLER_BY and _dwell >= MIN_DWELL
