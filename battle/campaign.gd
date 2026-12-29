class_name Campaign
extends RefCounted
## Campaign data: the enemy kinds, the four areas and the stages, plus
## how enemies scale from stage to stage. Plain data and pure functions, so
## Battle and the tests read the same source.

## Per-stage growth of enemy HP, damage and EXP (stage 1 is ×1).
const HP_GROWTH: float = 0.7
const DMG_GROWTH: float = 0.47
const EXP_GROWTH: float = 0.4
## How fast the board and battle run (the board's rise, swaps, falls and
## clears; orbs and the foes' clocks). 125% was chosen in playtests; the
## heroes' swings, buffs, the cursor and menus stay at real time.
const GAME_SPEED: float = 1.25
## Enemy pressure on top of each kind's numbers: damage per hit, and the
## seconds between attacks (below 1 attacks more often). Harder comes from
## pressure, not more foe HP, so fights don't get longer.
const DMG_MULT: float = 1.0
const ATTACK_TIME_MULT: float = 0.94

## Enemy kinds. weak: the tile kind that does extra spell damage.
## garbage_every: every Nth attack is heavy and also sends a slab of garbage_w.
## exp: EXP for defeating it at stage 1. tint: optional sprite tint.
## "boss", "midboss" and "final" take their name, sprite and weakness from the
## stage. Dual Mode's mid-boss (D-025) is between a boss and the final boss.
## break: optional Break gauge size (Enemy.BREAK_DEFAULT when absent).
const ENEMIES: Dictionary = {
	"slime":
	{
		"name": "Slime",
		"hp": 40,
		"dmg": 4,
		"every": 4.0,
		"exp": 4,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 3,
		"garbage_w": 3,
		"sprite": "slime"
	},
	"bat":
	{
		"name": "Bat",
		"hp": 30,
		"dmg": 3,
		"every": 2.8,
		"exp": 4,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 4,
		"garbage_w": 3,
		"sprite": "bat",
		"hover": 50.0
	},
	"rat":
	{
		"name": "Rat",
		"hp": 34,
		"dmg": 3,
		"every": 2.4,
		"exp": 4,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 5,
		"garbage_w": 3,
		"sprite": "rat"
	},
	"spider":
	{
		"name": "Spider",
		"hp": 48,
		"dmg": 5,
		"every": 3.2,
		"exp": 5,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "spider"
	},
	"cyclops":
	{
		"name": "Cyclops",
		"hp": 80,
		"dmg": 7,
		"every": 5.0,
		"exp": 8,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 2,
		"garbage_w": 4,
		"sprite": "cyclops"
	},
	"armadillo":
	{
		"name": "Stonehide",
		"hp": 90,
		"dmg": 6,
		"every": 4.6,
		"exp": 7,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "armadillo"
	},
	"mimic":
	{
		"name": "Mimic",
		"hp": 70,
		"dmg": 8,
		"every": 4.0,
		"exp": 8,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 2,
		"garbage_w": 5,
		"sprite": "mimic"
	},
	"ember_imp":
	{
		"name": "Ember Imp",
		"hp": 55,
		"dmg": 6,
		"every": 3.6,
		"exp": 6,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "boss_demon"
	},
	"cinder_bat":
	{
		"name": "Cinder Bat",
		"hp": 40,
		"dmg": 5,
		"every": 2.6,
		"exp": 5,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 4,
		"garbage_w": 4,
		"sprite": "bat",
		"hover": 50.0,
		"tint": Color("#ff9a7a")
	},
	"fire_mage":
	{
		"name": "Fire Mage",
		"hp": 60,
		"dmg": 9,
		"every": 3.8,
		"exp": 8,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "fire_mage",
		"tint": Color("#ffc29a")
	},
	"frost_slime":
	{
		"name": "Frost Slime",
		"hp": 48,
		"dmg": 5,
		"every": 3.8,
		"exp": 5,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "slime",
		"tint": Color("#a8dcff")
	},
	"ice_bat":
	{
		"name": "Ice Bat",
		"hp": 34,
		"dmg": 4,
		"every": 2.6,
		"exp": 5,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 4,
		"garbage_w": 3,
		"sprite": "bat",
		"hover": 50.0,
		"tint": Color("#b8e6ff")
	},
	"rime_golem":
	{
		"name": "Rime Golem",
		"hp": 95,
		"dmg": 8,
		"every": 5.0,
		"exp": 9,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 2,
		"garbage_w": 4,
		"sprite": "golem",
		"tint": Color("#cfe8ff")
	},
	"sporecap":
	{
		"name": "Sporecap",
		"hp": 50,
		"dmg": 5,
		"every": 3.4,
		"exp": 6,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "sporecap"
	},
	"thorn_spider":
	{
		"name": "Thorn Spider",
		"hp": 52,
		"dmg": 6,
		"every": 3.2,
		"exp": 6,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "spider",
		"tint": Color("#b4f0a0")
	},
	"shade_rat":
	{
		"name": "Shade Rat",
		"hp": 38,
		"dmg": 4,
		"every": 2.2,
		"exp": 5,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 5,
		"garbage_w": 3,
		"sprite": "rat",
		"tint": Color("#c9a8ff")
	},
	"storm_wisp":
	{
		"name": "Storm Wisp",
		"hp": 38,
		"dmg": 6,
		"every": 2.4,
		"exp": 6,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 4,
		"garbage_w": 4,
		"sprite": "wisp",
		"hover": 40.0
	},
	"iron_golem":
	{
		"name": "Iron Golem",
		"hp": 105,
		"dmg": 9,
		"every": 5.2,
		"exp": 10,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 2,
		"garbage_w": 5,
		"sprite": "golem",
		"tint": Color("#e0b890")
	},
	"void_wisp":
	{
		"name": "Void Wisp",
		"hp": 42,
		"dmg": 7,
		"every": 2.6,
		"exp": 7,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "wisp",
		"hover": 40.0,
		"tint": Color("#d9a8ff")
	},
	"rift_mimic":
	{
		"name": "Rift Mimic",
		"hp": 80,
		"dmg": 9,
		"every": 4.0,
		"exp": 9,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 2,
		"garbage_w": 5,
		"sprite": "mimic",
		"tint": Color("#e0b0ff")
	},
	"boss":
	{
		"name": "Boss",
		"hp": 180,
		"break": 12,
		"dmg": 9,
		"every": 4.5,
		"exp": 20,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 2,
		"garbage_w": 6,
		"sprite": "boss_demon"
	},
	"midboss":
	{
		"name": "Mid-boss",
		"hp": 220,
		"break": 12,
		"dmg": 10,
		"every": 4.4,
		"exp": 30,
		"weak": StackBoard.Kind.ATTACK,
		"garbage_every": 2,
		"garbage_w": 6,
		"sprite": "golem"
	},
	"final":
	{
		"name": "Final boss",
		"hp": 260,
		"break": 12,
		"dmg": 10,
		"every": 4.2,
		"exp": 40,
		"weak": StackBoard.Kind.SPECIAL,
		"garbage_every": 2,
		"garbage_w": 6,
		"sprite": "boss_mage"
	},
}

## Kinds drawn large.
const BOSS_KINDS: Array[String] = ["boss", "midboss", "final"]

const AREAS: Array[Dictionary] = [
	{
		"name": "Meadow",
		"music": &"stage_1",
		"sky": Color("#2b3d5c"),
		"hill": Color("#2f5a46"),
		"ground": Color("#3d6b3a")
	},
	{
		"name": "Caverns",
		"music": &"stage_2",
		"sky": Color("#1d1a2a"),
		"hill": Color("#3a3350"),
		"ground": Color("#4b4458")
	},
	{
		"name": "Sunken Vault",
		"music": &"stage_1",
		"sky": Color("#16303a"),
		"hill": Color("#2a4a52"),
		"ground": Color("#3b5550")
	},
	{
		"name": "Ember Peak",
		"music": &"stage_3",
		"sky": Color("#3a1e1e"),
		"hill": Color("#5a2b22"),
		"ground": Color("#5e3b2a")
	},
	# Dual Mode only (DUAL_STAGES): the road on past Ember Peak.
	{
		"name": "Frostfell",
		"music": &"stage_2",
		"sky": Color("#1a2c44"),
		"hill": Color("#3a5576"),
		"ground": Color("#4a6079")
	},
	{
		"name": "Gloomwood",
		"music": &"stage_1",
		"sky": Color("#141f1a"),
		"hill": Color("#24382a"),
		"ground": Color("#33452c")
	},
	{
		"name": "Storm Spire",
		"music": &"stage_2",
		"sky": Color("#222a3f"),
		"hill": Color("#3d4766"),
		"ground": Color("#4d5266")
	},
	{
		"name": "Starfall Rift",
		"music": &"stage_3",
		"sky": Color("#1a1030"),
		"hill": Color("#3a2558"),
		"ground": Color("#43305a")
	},
]

## Stages in order. area: index into AREAS. level: the board's starting rise
## level. The last foe of an area's final stage is its boss. This is the short
## (about 5 minute) campaign: one stage per area. Add more stages per area to
## lengthen it; names number themselves ("Meadow II") once an area has several.
const STAGES: Array[Dictionary] = [
	{
		"area": 0,
		"level": 1,
		"foes": ["slime", "bat", "rat", "slime", "boss"],
		"boss": "Bramble Fiend",
		"boss_sprite": "boss_demon",
		"weak": StackBoard.Kind.SPECIAL,
	},
	{
		"area": 1,
		"level": 2,
		"foes": ["bat", "spider", "rat", "cyclops", "boss"],
		"boss": "Hollow Wraith",
		"boss_sprite": "boss_ghost",
		"weak": StackBoard.Kind.ATTACK,
	},
	{
		"area": 2,
		"level": 3,
		"foes": ["spider", "armadillo", "rat", "mimic", "boss"],
		"boss": "Vault Mimic King",
		"boss_sprite": "mimic",
		"boss_tint": Color("#ffe08a"),
		"weak": StackBoard.Kind.SPECIAL,
	},
	{
		"area": 3,
		"level": 4,
		"foes": ["ember_imp", "cinder_bat", "fire_mage", "cyclops", "final"],
		"boss": "Ember Warlock",
		"boss_sprite": "boss_mage",
		"weak": StackBoard.Kind.SPECIAL,
	},
]

## Dual Mode's campaign: Normal's first three stages, Ember Peak with a
## plain boss, then four areas of its own (D-024), each a stage that ends with
## an elite and one that ends with the area's boss. Halfway, Frostfell's boss
## is the mid-boss (D-025), whose defeat unlocks the Rogue. Foes keep scaling
## by stage number (hp_scale and the rest), as in Normal.
const DUAL_STAGES: Array[Dictionary] = [
	STAGES[0],
	STAGES[1],
	STAGES[2],
	{
		"area": 3,
		"level": 4,
		"foes": ["ember_imp", "cinder_bat", "fire_mage", "cyclops", "boss"],
		"boss": "Ember Warlock",
		"boss_sprite": "boss_mage",
		"weak": StackBoard.Kind.SPECIAL,
	},
	{
		"area": 4,
		"level": 4,
		"foes": ["frost_slime", "ice_bat", "rat", "frost_slime", "rime_golem"],
	},
	{
		"area": 4,
		"level": 5,
		"foes": ["ice_bat", "rime_golem", "frost_slime", "armadillo", "midboss"],
		"boss": "Frost Colossus",
		"boss_sprite": "golem",
		"boss_tint": Color("#a8d8ff"),
		"weak": StackBoard.Kind.ATTACK,
	},
	{
		"area": 5,
		"level": 5,
		"foes": ["sporecap", "shade_rat", "thorn_spider", "sporecap", "cyclops"],
	},
	{
		"area": 5,
		"level": 6,
		"foes": ["thorn_spider", "sporecap", "shade_rat", "thorn_spider", "boss"],
		"boss": "Rotcap Elder",
		"boss_sprite": "sporecap",
		"boss_tint": Color("#b8d890"),
		"weak": StackBoard.Kind.SPECIAL,
	},
	{
		"area": 6,
		"level": 6,
		"foes": ["storm_wisp", "shade_rat", "iron_golem", "storm_wisp", "iron_golem"],
	},
	{
		"area": 6,
		"level": 7,
		"foes": ["iron_golem", "storm_wisp", "spider", "storm_wisp", "boss"],
		"boss": "Tempest Sage",
		"boss_sprite": "boss_mage",
		"boss_tint": Color("#9ad0ff"),
		"weak": StackBoard.Kind.ATTACK,
	},
	{
		"area": 7,
		"level": 7,
		"foes": ["void_wisp", "shade_rat", "rift_mimic", "void_wisp", "rift_mimic"],
	},
	{
		"area": 7,
		"level": 8,
		"foes": ["rift_mimic", "void_wisp", "iron_golem", "void_wisp", "final"],
		"boss": "Rift Sovereign",
		"boss_sprite": "boss_ghost",
		"boss_tint": Color("#c8a0ff"),
		"weak": StackBoard.Kind.SPECIAL,
	},
]

## Dual Mode: two heroes on two boards at once.
## Foes are scaled by hp and dmg, with `every` times the seconds between attacks; both
## stacks rise rise_mult times slower (seconds per row), since the player
## works one board at a time while the other keeps rising. Two heroes deal
## about twice the damage, so foes need the extra HP; tuned by
## tests/slow/test_dual_slow.gd.
const DUAL: Dictionary = {
	"hp": 2.6,
	"dmg": 1.7,
	"every": 1.0,
	"rise_mult": 1.5,
}


## The stages of a mode: Normal's, or Dual Mode's longer road.
static func stages(dual: bool = false) -> Array[Dictionary]:
	return DUAL_STAGES if dual else STAGES


static func stage_count(dual: bool = false) -> int:
	return stages(dual).size()


## Everything about stage n (1-based) of a mode: the stage entry merged with
## its area, plus "name" (e.g. "Meadow II") and "area_name".
static func stage_info(n: int, dual: bool = false) -> Dictionary:
	var list := stages(dual)
	var at := clampi(n, 1, list.size())
	var s: Dictionary = list[at - 1]
	var area: Dictionary = AREAS[s["area"]]
	var info := area.duplicate()
	info.merge(s, true)
	info["area_name"] = area["name"]
	info["name"] = area["name"]
	if stages_in_area(s["area"], dual) > 1:
		var place := stage_in_area(at, dual) - 1
		info["name"] = "%s %s" % [area["name"], ["I", "II", "III", "IV", "V"][place]]
	return info


static func stages_in_area(area: int, dual: bool = false) -> int:
	return stages(dual).filter(func(st: Dictionary) -> bool: return st["area"] == area).size()


## The stage's place within its area, from 1.
static func stage_in_area(n: int, dual: bool = false) -> int:
	var list := stages(dual)
	var area: int = list[n - 1]["area"]
	var k := 0
	for i in n:
		if list[i]["area"] == area:
			k += 1
	return k


static func is_boss_stage(n: int, dual: bool = false) -> bool:
	var foes: Array = stages(dual)[n - 1]["foes"]
	return foes[-1] in BOSS_KINDS


## The stage that ends with the mid-boss in a mode, or 0 if it has none.
static func midboss_stage(dual: bool = false) -> int:
	var list := stages(dual)
	for i in list.size():
		if list[i]["foes"][-1] == "midboss":
			return i + 1
	return 0


static func hp_scale(n: int) -> float:
	return 1.0 + HP_GROWTH * (n - 1)


static func dmg_scale(n: int) -> float:
	return 1.0 + DMG_GROWTH * (n - 1)


static func exp_scale(n: int) -> float:
	return 1.0 + EXP_GROWTH * (n - 1)
