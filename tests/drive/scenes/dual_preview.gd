extends Node
## Test-only scene for tools/drive.sh (tests/drive/dual_tree.json): the real
## game in Dual Mode with a Healer and a Rogue at level 6. Step 1 fills the
## party panel (buffs, Cover-style team state, a tagged feed); step 2 opens
## the left hero's skill tree with its Team column. Not part of the game.

const MAIN := preload("res://game/main.tscn")
const KIND := StackBoard.Kind

## Set by the scenario; each change sets that state up once.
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
	_game.start_run(Classes.HEALER, Classes.ROGUE)
	for h: Hero in _game.heroes:
		h.add_exp(Hero._total_for(6))
	_game.heroes[0].skills[&"radiance"] = true
	_game.heroes[1].skills[&"haste"] = true
	_game.heroes[1].skills[&"sweep"] = true


func _process(_delta: float) -> void:
	if step == _done:
		return
	_done = step
	var battle: Battle = _game.battle
	match step:
		1:
			if battle.enemy == null:
				return
			battle.enemy.every = 100.0
			battle.enemy.clock = 98.0
			battle.feed(_tiles(KIND.HEART, 3), 1, 0)
			battle.feed(_tiles(KIND.SWORD, 4), 2, 1)
			battle.feed(_tiles(KIND.FROST, 3), 1, 0)
		2:
			_game.heroes[0].skill_points = 1
			_game.open_skill_tree(0)


func _tiles(kind: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	return out
