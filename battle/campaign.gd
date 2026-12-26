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
## "boss" and "final" take their name, sprite and weakness from the stage.
## break: optional Break gauge size (Battle.BREAK_DEFAULT when absent).
const ENEMIES: Dictionary = {
	"slime":
	{
		"name": "Slime",
		"hp": 40,
		"dmg": 4,
		"every": 4.0,
		"exp": 4,
		"weak": StackBoard.Kind.LEAF,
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
		"weak": StackBoard.Kind.FROST,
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
		"weak": StackBoard.Kind.LEAF,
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
		"weak": StackBoard.Kind.FROST,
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
		"weak": StackBoard.Kind.FROST,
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
		"weak": StackBoard.Kind.LEAF,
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
		"weak": StackBoard.Kind.LEAF,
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
		"weak": StackBoard.Kind.FROST,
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
		"weak": StackBoard.Kind.FROST,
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
		"weak": StackBoard.Kind.FROST,
		"garbage_every": 3,
		"garbage_w": 4,
		"sprite": "fire_mage",
		"tint": Color("#ffc29a")
	},
	"boss":
	{
		"name": "Boss",
		"hp": 180,
		"break": 12,
		"dmg": 9,
		"every": 4.5,
		"exp": 20,
		"weak": StackBoard.Kind.LEAF,
		"garbage_every": 2,
		"garbage_w": 6,
		"sprite": "boss_demon"
	},
	"final":
	{
		"name": "Final boss",
		"hp": 260,
		"break": 12,
		"dmg": 10,
		"every": 4.2,
		"exp": 40,
		"weak": StackBoard.Kind.FROST,
		"garbage_every": 2,
		"garbage_w": 6,
		"sprite": "boss_mage"
	},
}

## Kinds drawn large.
const BOSS_KINDS: Array[String] = ["boss", "final"]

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
		"weak": StackBoard.Kind.FROST,
	},
	{
		"area": 1,
		"level": 2,
		"foes": ["bat", "spider", "rat", "cyclops", "boss"],
		"boss": "Hollow Wraith",
		"boss_sprite": "boss_ghost",
		"weak": StackBoard.Kind.LEAF,
	},
	{
		"area": 2,
		"level": 3,
		"foes": ["spider", "armadillo", "rat", "mimic", "boss"],
		"boss": "Vault Mimic King",
		"boss_sprite": "mimic",
		"boss_tint": Color("#ffe08a"),
		"weak": StackBoard.Kind.FROST,
	},
	{
		"area": 3,
		"level": 4,
		"foes": ["ember_imp", "cinder_bat", "fire_mage", "cyclops", "final"],
		"boss": "Ember Warlock",
		"boss_sprite": "boss_mage",
		"weak": StackBoard.Kind.FROST,
	},
]

## The dual-board test mode (DuoGame): one boss against a party of two, each
## fed by its own board. Numbers are final (not scaled by stage). stage sets
## the scenery; level and rise_mult (seconds per row, times) set both boards'
## rise: two stacks at once double the work, so both rise slower than in the
## campaign, at the same speed whether controlled or not. garbage_every must be odd: the boss
## hits the two members in turn, so an even count would send every heavy hit
## (and its garbage) to the same board.
const DUO: Dictionary = {
	"stage": 3,
	"level": 1,
	"rise_mult": 1.5,
	"party_lv": 6,
	"foe":
	{
		"name": "Twinfang Warden",
		"boss": true,
		"hp": 2400,
		"break": 16,
		"dmg": 8,
		"every": 2.8,
		"exp": 0,
		"weak": StackBoard.Kind.LEAF,
		"garbage_every": 7,
		"garbage_w": 3,
		"sprite": "boss_demon",
		"tint": Color("#b9a8ff"),
	},
}
## The dual mode's party, left board first: a class each, at DUO.party_lv.
## x and facing place them in the battle strip.
const DUO_PARTY: Array[Dictionary] = [
	{"role": Classes.KNIGHT, "label": "KNIGHT", "x": 180.0, "facing": 1.0},
	{"role": Classes.MAGE, "label": "MAGE", "x": 780.0, "facing": -1.0},
]
## Where the dual mode's boss stands: between the two members.
const DUO_FOE_X: float = 480.0


static func stage_count() -> int:
	return STAGES.size()


## Everything about stage n (1-based): the stage entry merged with its area,
## plus "name" (e.g. "Meadow II") and "area_name".
static func stage_info(n: int) -> Dictionary:
	var s: Dictionary = STAGES[clampi(n, 1, STAGES.size()) - 1]
	var area: Dictionary = AREAS[s["area"]]
	var info := area.duplicate()
	info.merge(s, true)
	info["area_name"] = area["name"]
	info["name"] = area["name"]
	if stages_in_area(s["area"]) > 1:
		info["name"] = "%s %s" % [area["name"], ["I", "II", "III", "IV", "V"][stage_in_area(n) - 1]]
	return info


static func stages_in_area(area: int) -> int:
	return STAGES.filter(func(st: Dictionary) -> bool: return st["area"] == area).size()


## The stage's place within its area, from 1.
static func stage_in_area(n: int) -> int:
	var area: int = STAGES[n - 1]["area"]
	var k := 0
	for i in n:
		if STAGES[i]["area"] == area:
			k += 1
	return k


static func is_boss_stage(n: int) -> bool:
	var foes: Array = STAGES[n - 1]["foes"]
	return foes[-1] in BOSS_KINDS


static func hp_scale(n: int) -> float:
	return 1.0 + HP_GROWTH * (n - 1)


static func dmg_scale(n: int) -> float:
	return 1.0 + DMG_GROWTH * (n - 1)


## A party member for the dual mode: a hero of the member's class at
## DUO.party_lv, at full HP, with no skills.
static func duo_hero(member: Dictionary) -> Hero:
	var h := Hero.at_level(DUO["party_lv"], member["role"])
	h.skill_points = 0
	return h


static func exp_scale(n: int) -> float:
	return 1.0 + EXP_GROWTH * (n - 1)
