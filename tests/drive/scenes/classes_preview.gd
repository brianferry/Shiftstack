extends Node
## Test-only scene for tools/drive.sh (tests/drive/classes_tiles.json): the
## real game started as each class in turn, so a screenshot shows that
## class's five tile symbols and its legend. Not part of the game.

const MAIN := preload("res://game/main.tscn")

## 1..5: start a run as Classes.ROSTER[step - 1]. Set by the scenario.
var step: int = 0

var _game: Node2D
var _done: int = 0


func _ready() -> void:
	_game = MAIN.instantiate()
	_game.save_path = "user://drive_preview_quest.save"
	_game.run_path = "user://drive_preview_run.save"
	_game.dual_run_path = "user://drive_preview_run_dual.save"
	_game.profile_path = "user://drive_preview_profile.save"
	add_child(_game)


func _process(_delta: float) -> void:
	if step == _done or step < 1:
		return
	_done = step
	_game.start_run(Classes.ROSTER[step - 1])
