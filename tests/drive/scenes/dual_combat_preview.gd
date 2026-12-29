extends Node
## Test-only scene for tools/drive.sh (tests/drive/dual_synergy.json and
## dual_threat.json): the real game in Dual Mode with a Knight (Taunt) and a
## Healer at level 6. Step 1: both match hearts within 5 s, so MEND and the
## pair's combo, Holy Bulwark, fire. Step 2: the Healer pulls the foe's
## aggro. Step 3: the Knight's shield match taunts it back. Step 4
## (dual_skills.json): the Knight's bash match raises a Shield Wall over both,
## and the foe is slowed by Frostbind ×2. Steps 5 and 6: the Knight's Dual
## tree, then (a new Mage + Knight run) the Mage's. Not part of the game.

const MAIN := preload("res://game/main.tscn")
const KIND := StackBoard.Kind

## Set by the scenario; each change sets that state up once.
var step: int = 0
## Set by the scenario to lay the game out in portrait.
var portrait: bool = false:
	set(value):
		portrait = value
		if _game != null:
			_game.force_portrait = value

var _game: Node2D
var _done: int = 0


func _ready() -> void:
	_game = MAIN.instantiate()
	_game.save_path = "user://drive_combat_quest.save"
	_game.run_path = "user://drive_combat_run.save"
	_game.dual_run_path = "user://drive_combat_run_dual.save"
	_game.profile_path = "user://drive_combat_profile.save"
	add_child(_game)
	_game.start_run(Classes.KNIGHT, Classes.HEALER)
	for h: Hero in _game.heroes:
		h.add_exp(Hero._total_for(6))
	_game.heroes[0].skills[&"taunt"] = true


func _process(_delta: float) -> void:
	var battle: Battle = _game.battle
	if battle.enemy != null and battle.enemy.max_hp < 5000:
		battle.enemy.max_hp = 5000  # The partner AI must not end the fight first.
		battle.enemy.hp = 5000
	if step == _done:
		return
	if battle.enemy == null or battle.phase != Battle.Phase.FIGHT:
		return  # Wait for the foe to walk in.
	_done = step
	battle.enemy.every = 100.0  # Hold its hits off: the screenshots show the rest.
	battle.enemy.clock = 90.0
	match step:
		1:
			_game.heroes[1].hp = _game.heroes[1].max_hp - 40  # Hearts heal, not smite.
			battle.feed(_tiles(KIND.HEART, 3), 1, 0)
			battle.feed(_tiles(KIND.HEART, 3), 1, 1)
		2:
			battle.aggro.points = [30.0, 180.0] as Array[float]
			battle.enemy.target = battle.aggro.top(battle.enemy.target)
		3:
			battle.feed(_tiles(KIND.DEFENSE, 3), 1, 0)
			battle.enemy.target = battle.aggro.top(battle.enemy.target)
		4:
			_game.heroes[0].skills[&"shield_wall"] = true
			battle.feed(_tiles(KIND.SPECIAL, 3), 1, 0)
			battle.enemy.buffs.add(&"frostbind", Skills.MAX_STACKS, Skills.BUFF_TIME, 2)
			battle.party[1].buffs.add(&"ward", 100, Kit.WARD_TIME, 18)  # A wide buff row...
			battle.party[1].buffs.add(&"renew", 3, Skills.BUFF_TIME, 3)  # ...that wraps.
		5:
			_game.heroes[0].skill_points = 1
			_game.open_skill_tree(0)
		6:
			_game.skill_tree.close()
			_game.start_run(Classes.MAGE, Classes.KNIGHT)
			_game.heroes[0].add_exp(Hero._total_for(6))
			_game.heroes[0].skills[&"frostbind"] = true
			_game.heroes[0].skill_points = 1
			_game.open_skill_tree(0)


func _tiles(kind: int, n: int) -> Array:
	var out := []
	for i in n:
		out.append({"color": kind, "pos": Vector2(480, 300), "delay": 0.0})
	return out
