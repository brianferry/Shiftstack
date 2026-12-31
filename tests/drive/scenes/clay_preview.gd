extends Node
## Test-only scene for tools/drive.sh (tests/drive/clay_blocks.json): the real
## game with garbage of several widths on the left board, then a match under
## it, so a screenshot shows the clay slabs and the flash. Not part of the game.

const MAIN := preload("res://game/main.tscn")

## 1: garbage drops. 2: three tiles under the lowest slab match. 3: a tile falls
## on the first column while two others swap. Set by the scenario; each change
## sets that state up once.
var step: int = 0

var _game: Node2D
var _done: int = 0


func _ready() -> void:
	_game = MAIN.instantiate()
	_game.save_path = "user://drive_preview_quest.save"
	_game.run_path = "user://drive_preview_run.save"
	_game.profile_path = "user://drive_preview_profile.save"
	add_child(_game)
	_game.start_run()


func _process(_delta: float) -> void:
	if step == _done:
		return
	_done = step
	var board: StackBoard = _game.boards[0]
	board.rise_paused = true
	if step == 1:
		var widths: Array[int] = [6, 5, 4, 3]
		board.receive_garbage(widths)
	elif step == 2:
		var y: int = board.garbages[0].y + 1
		for x in StackBoard.COLS:
			if board.grid[y][x] != null:  # The column holding the slab up.
				for i in 3:
					board.grid[y + i][x].color = StackBoard.Kind.STAR
				return
	elif step == 3:
		var t := StackBoard.Tile.new(StackBoard.Kind.STAR)
		t.state = StackBoard.State.FALL
		board.grid[0][0] = t
		board.cursor = Vector2i(3, StackBoard.ROWS - 1)
		board.try_swap()
