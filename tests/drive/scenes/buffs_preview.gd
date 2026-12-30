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
	battle.start_stage(4, knight, mage)
	battle.foe_index = Campaign.STAGES[3]["foes"].size() - 1  # The area's boss.
	battle._spawn_enemy()
	for i in 120:  # Fade in.
		battle.step(1.0 / 60.0)
	battle.active = false
	battle.party[0].buffs.add(&"shield_wall", 1, 10.0, 1)
	battle.party[0].buffs.add(&"ward", 40, 10.0, 24)
	battle.party[0].buffs.step(2.0)
	battle.party[1].buffs.add(&"inspire", 3, 5.0, 2)
	battle.enemy.buffs.add(&"chill", 3, 5.0, 2)
	battle.enemy.buffs.add(&"toxin", 3, 6.0, 3)
	battle.enemy.poison = 4.0
	battle._say("SHIELD WALL", 0)
