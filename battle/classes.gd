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
## Class select's order. Every class has content.
const ROSTER: Array[StringName] = [KNIGHT, MAGE, HEALER, ROGUE, MECHA]
const PLAYABLE: Array[StringName] = [KNIGHT, MAGE, HEALER, ROGUE, MECHA]
## Each Dual class's party role (D-015): the Tank holds the foe (Aggro), the
## Healer keeps the party up, the DPS deal damage and control or weaken it.
const DUAL_ROLE: Dictionary = {
	KNIGHT: "Tank",
	HEALER: "Healer",
	MAGE: "DPS · control",
	ROGUE: "DPS · debuffs",
	MECHA: "DPS · break",  ## D-026: Break and the partner's tempo.
}

## id -> {glyphs (each tile kind's TileArt symbol, in StackBoard.Kind order),
## words (each kind's effect in a word), legend (in a few), name, role (one
## line for class select), text, sprite (Battle.SPRITES key, or "" for none
## yet), tint, weapon (sprite key drawn in hand, or ""), hp/atk/mag
## (multipliers on Hero's base stats and per-level gains), swing (seconds
## between the hero's own attacks; 0 for none), bolt (that attack uses MAG),
## trees (the names of its two skill branches), dual_trees (the names of its
## two Dual Mode branches), cannon (sword orbs
## also charge a cannon; optional)}
const DATA: Dictionary = {
	KNIGHT:
	{
		"glyphs": [&"sword", &"heart", &"shield", &"diamond", &"star"],
		"words": ["Strike", "Heal", "Shield", "Bash", "EXP"],
		"legend": ["Strike (ATK)", "Heal", "Shield: soaks hits", "Bash: hits, stuns", "EXP"],
		"name": "Knight",
		"role": "Tank",
		"text": "Tanky all-rounder. Shields soak hits; Bash hits hard, stuns and fills Break.",
		"sprite": "hero",
		"tint": Color.WHITE,
		"weapon": "sword",
		"hp": 1.0,
		"atk": 1.0,
		"mag": 1.0,
		"swing": 2.5,
		"bolt": false,
		"trees": ["Attack", "Defense"],
		"dual_trees": ["Bulwark", "Vanguard"],
	},
	MAGE:
	{
		"glyphs": [&"wand", &"heart", &"potion", &"diamond", &"star"],
		"words": ["Bolt", "Heal", "Potion", "Freeze", "EXP"],
		"legend": ["Bolt (MAG)", "Heal", "Potion: stalls foe", "Freeze: spell, stall", "EXP"],
		"name": "Mage",
		"role": "Magic attack",
		"text": "Glass cannon. Potions stall the foe; Freeze spells hit hard.",
		"sprite": "fire_mage",
		"tint": Color("#a8c8ff"),
		"weapon": "",
		"hp": 0.85,
		"atk": 0.7,
		"mag": 1.4,
		"swing": 2.5,
		"bolt": true,
		"trees": ["Frost", "Storm"],
		"dual_trees": ["Ice", "Arcane"],
	},
	HEALER:
	{
		"glyphs": [&"staff", &"heart", &"cross", &"diamond", &"star"],
		"words": ["Strike", "Heal", "Bubble", "Smite", "EXP"],
		"legend": ["Strike (ATK)", "Heal (+50%)", "Bubble: soaks hits", "Smite: holy spell", "EXP"],
		"name": "Healer",
		"role": "Support",
		"text": "Hearts heal 50% more. Bubbles soak hits; Smite is holy damage.",
		"sprite": "healer",
		"tint": Color.WHITE,
		"weapon": "",
		"hp": 1.0,
		"atk": 0.6,
		"mag": 1.3,
		"swing": 2.5,
		"bolt": false,
		"trees": ["Light", "Grace"],
		"dual_trees": ["Mending", "Blessing"],
	},
	ROGUE:
	{
		"glyphs": [&"dagger", &"heart", &"shuriken", &"diamond", &"star"],
		"words": ["Strike", "Heal", "Evade", "Poison", "EXP"],
		"legend": ["Strike (ATK)", "Heal", "Evade: dodge chance", "Poison: spell, ticks", "EXP"],
		"name": "Rogue",
		"role": "Speed and poison",
		"text": "Fast and slippery. Evade dodges hits; Poison keeps ticking.",
		"sprite": "rogue",
		"tint": Color.WHITE,
		"weapon": "dagger",
		"hp": 0.9,
		"atk": 1.0,
		"mag": 0.9,
		"swing": 1.8,
		"bolt": false,
		"trees": ["Shadow", "Venom"],
		"dual_trees": ["Stealth", "Affliction"],
	},
	MECHA:
	{
		"glyphs": [&"shell", &"heart", &"plate", &"diamond", &"star"],
		"words": ["Strike", "Heal", "Plating", "Charge", "EXP"],
		"legend": ["Strike, charges", "Heal", "Plating: cuts hits", "Charge: the cannon", "EXP"],
		"name": "Mecha",
		"role": "Charge cannon",
		"text":
		"Its cannon charges from attacks and Charge tiles. A chain fires it at half Charge.",
		"sprite": "mecha",
		"tint": Color.WHITE,
		"weapon": "",
		"hp": 1.2,
		"atk": 1.3,
		"mag": 0.8,
		"swing": 0.0,
		"bolt": false,
		"trees": ["Systems", "Arsenal"],
		"dual_trees": ["Siege", "Uplink"],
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
## Mecha: a chain fires the cannon only with at least this share of a full
## Charge (D-026, so no shot is a scrap); below it, the Charge keeps building.
const CANNON_MIN_SHARE: float = 0.5
## Mecha: the cannon's multiplier on Charge by chain step (a full Charge
## fires by itself at step 1); longer chains use the last.
const CANNON_MULT: Array[float] = [0.0, 1.5, 2.5, 3.0, 3.5, 4.0]


static func info(role: StringName) -> Dictionary:
	return DATA.get(role, DATA[KNIGHT])


## Each tile kind's symbol for `role` (TileArt names, StackBoard.Kind order).
static func glyphs(role: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	out.assign(info(role)["glyphs"])
	return out


## Tile `kind`'s effect for `role` in a word ("Shield"), or in a few for the
## legend ("Shield: soaks hits").
static func tile_word(role: StringName, kind: int, long: bool = false) -> String:
	return info(role)["legend" if long else "words"][kind]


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
