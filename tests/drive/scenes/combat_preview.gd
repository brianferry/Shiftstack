extends Node
## Test-only scene for tools/drive.sh (tests/drive/combat_panel.json): the
## real game, mid-fight, put in the states the combat panel must make clear.
## A Knight with Rage and Fortify; drive.json sets `step` to move between
## them and takes a screenshot of each. Not part of the game.

const MAIN := preload("res://game/main.tscn")
const KIND := StackBoard.Kind

## 1: buffs and a feed. 2: a heavy wind-up. 3: the counter window.
## 4: a Break. Set by the scenario; each change sets that state up once.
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
	_game.start_run()
	var h: Hero = _game.hero
	h.add_exp(Hero._total_for(5))
	h.skills[&"rage"] = true
	h.skills[&"fortify"] = true


func _process(_delta: float) -> void:
	if step == _done:
		return
	_done = step
	var battle: Battle = _game.battle
	var e := battle.enemy
	if e == null:
		return
	battle.party[0].auto_t = 1000.0
	match step:
		1:
			e.max_hp = 2000  # Tough enough to stay through every shot.
			e.hp = 2000
			e.every = 100.0
			e.clock = 10.0
			battle.feed(_tiles(KIND.HEART, 3), 1)
			battle.feed(_tiles(KIND.DEFENSE, 3), 1)
			battle.feed(_tiles(KIND.SPECIAL, 3), 1)
			battle.feed(_tiles(KIND.STAR, 3), 1)
			for i in 3:
				battle.feed(_tiles(KIND.ATTACK, 3 + i), 1 + i)
			e.poison = 4.0
		2:
			e.attacks = e.garbage_every - 1
			e.clock = e.every - 2.2
			e.break_pts = 6
		3:
			e.clock = e.every - 0.8
		4:
			e.stagger = 0.0
			e.break_pts = e.break_max - 1
			battle.on_clear(5, 2)


func _tiles(kind: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	return out
