extends Node
## Test-only scene for tools/drive.sh (tests/drive/clay_road.json): the last foe
## of each stage in turn (every boss, in every area), with the hero pairs
## changing, so screenshots show all the clay scenery. Not part of the game.

const MAIN := preload("res://game/main.tscn")

## The stage to show, set by the scenario.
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
	var roster := Classes.ROSTER
	_game.start_run(roster[step % roster.size()], roster[(step + 1) % roster.size()])
	_game.stage = step
	_game._start_stage()
	var battle: Battle = _game.battle
	battle.foe_index = battle.foe_count() - 1
	battle._spawn_enemy()
	battle.phase = Battle.Phase.FIGHT
	battle.enemy.x = battle.enemy_home_x
	battle.enemy.target = step % 2
	battle.enemy.clock = battle.enemy.every - 0.5 if step % 3 == 0 else 0.0
