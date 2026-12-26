extends Node2D
## Test-only scene for tools/drive.sh (tests/drive/buffs.json): a frozen
## battle strip with skill buffs on two party members and stacks on the foe,
## so their words and timer bars can be looked at. Not part of the game.


func _ready() -> void:
	var battle := Battle.new()
	battle.position = Vector2(0, 265)
	add_child(battle)
	var knight := Hero.at_level(6, Classes.KNIGHT)
	var mage := Hero.at_level(6, Classes.MAGE)
	var members: Array[Dictionary] = [
		{"hero": knight, "x": 180.0, "facing": 1.0, "label": "KNIGHT"},
		{"hero": mage, "x": 780.0, "facing": -1.0, "label": "MAGE"},
	]
	battle.start_fight(3, Campaign.DUO["foe"], members, Campaign.DUO_FOE_X)
	for i in 120:  # Walk in.
		battle.step(1.0 / 60.0)
	battle.active = false
	battle.party[0].buffs.add(&"fury", 3, 5.0, 3)
	battle.party[0].buffs.add(&"guard", 2, 10.0, 2)
	battle.party[0].buffs.step(2.0)
	battle.party[1].buffs.add(&"echo", 3, 5.0, 2)
	battle.enemy.buffs.add(&"chill", 3, 5.0, 2)
	battle.enemy.buffs.add(&"toxin", 3, 6.0, 3)
	battle.enemy.poison = 4.0
	battle._say("FURY ×3", 0)
