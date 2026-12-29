extends Node
## Test-only scene for tools/drive.sh (tests/drive/dual_road.json): the real
## game in Dual Mode, a Knight and a Mage at level 12, sent to Dual's own
## areas. Setting `stage` starts that stage and brings in foe number `foe`
## (set first; -1, the default, is the last: the elite or boss), holding its
## hits off so the screenshots show the area and the foe. Not part of the game.

const MAIN := preload("res://game/main.tscn")

## Set by the scenario: the foe to show, then the stage, which shows it.
var foe: int = -1
var stage: int = 0:
	set(value):
		stage = value
		_show()
## Set by the scenario to lay the game out in portrait.
var portrait: bool = false:
	set(value):
		portrait = value
		if _game != null:
			_game.force_portrait = value

var _game: Node2D


func _ready() -> void:
	_game = MAIN.instantiate()
	_game.save_path = "user://drive_road_quest.save"
	_game.run_path = "user://drive_road_run.save"
	_game.dual_run_path = "user://drive_road_run_dual.save"
	_game.profile_path = "user://drive_road_profile.save"
	add_child(_game)
	_game.start_run(Classes.KNIGHT, Classes.MAGE)
	for h: Hero in _game.heroes:
		h.add_exp(Hero._total_for(12))
		h.skill_points = 0


func _process(_delta: float) -> void:
	var e: Enemy = _game.battle.enemy
	if e != null:
		e.clock = 0.0  # Hold its hits off: the screenshots show the rest.
		e.hp = e.max_hp


func _show() -> void:
	if _game == null or stage < 1:
		return
	_game.stage = stage
	_game._start_stage()
	var battle: Battle = _game.battle
	battle.foe_index = foe if foe >= 0 else battle.foe_count() - 1
	battle._spawn_enemy()
