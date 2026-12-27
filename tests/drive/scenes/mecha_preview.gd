extends Node
## Test-only scene for tools/drive.sh (tests/drive/mecha.json): the real game
## as the Mecha, mid-fight. Step 1 charges the cannon and stacks Plating and
## Lock; step 2 fires it with a chain. Not part of the game.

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
	_game.start_run(Classes.MECHA)
	var h: Hero = _game.hero
	h.add_exp(Hero._total_for(5))
	h.skills[&"bulwark"] = true
	h.skills[&"lock_on"] = true


func _process(_delta: float) -> void:
	if step == _done:
		return
	_done = step
	var battle: Battle = _game.battle
	var e := battle.enemy
	if e == null:
		return
	match step:
		1:
			e.max_hp = 2000  # Tough enough to stay through every shot.
			e.hp = 2000
			e.every = 100.0
			e.clock = 10.0
			battle.feed(_tiles(KIND.ATTACK, 3), 1)
			battle.feed(_tiles(KIND.HEART, 3), 1)
			battle.feed(_tiles(KIND.SPECIAL, 3), 1)
		2:
			battle.feed(_tiles(KIND.DEFENSE, 3), 2)


func _tiles(kind: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	return out
