class_name Classes
extends RefCounted
## The playable classes: names, looks, stats and skill trees. Plain data and
## pure functions, read by Hero, Battle, the skill tree and class select.
## The Knight's numbers are the hero the campaign was tuned with; the other
## classes scale them. Profile decides which classes are unlocked.

const KNIGHT := &"knight"
const MAGE := &"mage"
const HEALER := &"healer"
const ROGUE := &"rogue"
const MECHA := &"mecha"
## Class select's order. Every class has content; the Mecha plays Normal
## Mode only (NORMAL_ONLY).
const ROSTER: Array[StringName] = [KNIGHT, MAGE, HEALER, ROGUE, MECHA]
const PLAYABLE: Array[StringName] = [KNIGHT, MAGE, HEALER, ROGUE, MECHA]
const NORMAL_ONLY: Array[StringName] = [MECHA]

## id -> {name, role (one line for class select), text, sprite (Battle.SPRITES
## key, or "" for none yet), tint, weapon (sprite key drawn in hand, or ""),
## hp/atk/mag (multipliers on Hero's base stats and per-level gains), swing
## (seconds between the hero's own attacks; 0 for none), bolt (that attack
## uses MAG), trees (the names of its two skill branches), cannon (sword orbs
## also charge a cannon; optional)}
const DATA: Dictionary = {
	KNIGHT:
	{
		"name": "Knight",
		"role": "Physical attack",
		"text": "Strong swings. Big sword clears build Fury.",
		"sprite": "hero",
		"tint": Color.WHITE,
		"weapon": "sword",
		"hp": 1.0,
		"atk": 1.0,
		"mag": 1.0,
		"swing": 2.5,
		"bolt": false,
		"trees": ["Attack", "Defense"],
	},
	MAGE:
	{
		"name": "Mage",
		"role": "Magic attack",
		"text": "Frost and thorn spells hit hard. Swings are magic bolts.",
		"sprite": "fire_mage",
		"tint": Color("#a8c8ff"),
		"weapon": "",
		"hp": 0.85,
		"atk": 0.7,
		"mag": 1.4,
		"swing": 2.5,
		"bolt": true,
		"trees": ["Frost", "Storm"],
	},
	HEALER:
	{
		"name": "Healer",
		"role": "Support",
		"text": "Hearts heal 50% more. At full HP they smite the foe instead.",
		"sprite": "healer",
		"tint": Color.WHITE,
		"weapon": "",
		"hp": 1.0,
		"atk": 0.6,
		"mag": 1.3,
		"swing": 2.5,
		"bolt": false,
		"trees": ["Light", "Grace"],
	},
	ROGUE:
	{
		"name": "Rogue",
		"role": "Speed and poison",
		"text": "Quick dagger swings. Thorn poison is the Rogue's friend.",
		"sprite": "rogue",
		"tint": Color.WHITE,
		"weapon": "dagger",
		"hp": 0.9,
		"atk": 1.0,
		"mag": 0.9,
		"swing": 1.8,
		"bolt": false,
		"trees": ["Shadow", "Venom"],
	},
	MECHA:
	{
		"name": "Mecha",
		"role": "Charge cannon",
		"text": "Its cannon charges from swords and over time. A chain fires it early, harder.",
		"sprite": "mecha",
		"tint": Color.WHITE,
		"weapon": "",
		"hp": 1.2,
		"atk": 1.3,
		"mag": 0.8,
		"swing": 0.0,
		"bolt": false,
		"trees": ["Systems", "Arsenal"],
		"cannon": true,
	},
}
## Healer: heart orbs heal this much more, and smite at full HP.
const HEALER_HEAL_MULT: float = 1.5
## Mecha: a sword orb strikes and also stores this many times its strike.
const CHARGE_GAIN: float = 3.5
## Mecha: Charge also builds by itself, this many times ATK a second.
const IDLE_CHARGE: float = 0.5
## Mecha: Charge holds at most this many times ATK; full, the cannon fires.
const CHARGE_CAP: float = 21.0
## Mecha: the cannon's multiplier on Charge by chain step (a full Charge
## fires by itself at step 1); longer chains use the last.
const CANNON_MULT: Array[float] = [0.0, 1.5, 2.5, 3.0, 3.5, 4.0]


static func info(role: StringName) -> Dictionary:
	return DATA.get(role, DATA[KNIGHT])


static func display_name(role: StringName) -> String:
	return info(role)["name"]


static func is_playable(role: StringName) -> bool:
	return role in PLAYABLE


## The cannon's multiplier on Charge for a shot at chain step `chain`.
static func cannon_mult(chain: int) -> float:
	return CANNON_MULT[clampi(chain, 0, CANNON_MULT.size() - 1)]


## Max HP, ATK and MAG of `role` at `level`: Hero's base plus its per-level
## gains, scaled by the class's multipliers. {hp, atk, mag}
static func stats(role: StringName, level: int) -> Dictionary:
	var d := info(role)
	var lv := maxi(1, level) - 1
	return {
		"hp": maxi(1, roundi((Hero.START_HP + Hero.LV_UP_HP * lv) * float(d["hp"]))),
		"atk": maxi(1, roundi((Hero.START_ATK + Hero.LV_UP_ATK * lv) * float(d["atk"]))),
		"mag": maxi(1, roundi((Hero.START_MAG + Hero.LV_UP_MAG * lv) * float(d["mag"]))),
	}
