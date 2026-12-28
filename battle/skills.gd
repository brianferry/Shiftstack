class_name Skills
extends RefCounted
## The skill trees: each class has two branches of two tiers, built around
## combos (big clears of one kind, chains, counters). A skill costs one point
## and needs the tier above it in the same branch. The hero earns a point
## every Hero.LEVELS_PER_POINT levels and spends it after a stage. Pure rules;
## the effects are in Kit (on clears) and Battle (over time). Most skills
## trigger on any match of their tile (BIG_CLEAR), so the player can aim for
## them; Break and Counter still need a chain or a 4+ clear.

const NO_POINTS: String = "No skill points"  ## locked_reason when only a point is missing.
const TIERS: int = 2
## A skill's trigger: at least this many tiles of one kind in one clear, so
## any match of that tile.
const BIG_CLEAR: int = 3

## Effect sizes, used by Kit and Battle and quoted in the descriptions.
## Stacking buffs last BUFF_TIME seconds (wall time) from their latest stack,
## up to a skill's "cap" (MAX_STACKS when it has none).
const BUFF_TIME: float = 5.0
const MAX_STACKS: int = 3
const LONG_TIME: float = 10.0  ## Rage, Fortify, Zeal and Taunt.
const RAGE_CAP: int = 5
const RAGE_PER_STACK: float = 0.1  ## Swings this much faster a stack.
const RAGE_DAMAGE_PER_STACK: float = 0.5  ## Strikes and swings this much harder a stack.
const CLEAVE_CHANCE: float = 0.5  ## Crit chance while Rage is up.
const CRIT_MULT: float = 2.0
const FORTIFY_CAP: int = 5
const FORTIFY_PER_STACK: float = 0.1  ## Of each hit taken, sent back.
const ZEAL_CHANCE: float = 0.25
const VOLLEY_CHANCE: float = 0.5
const VOLLEY_MIN: int = 3
const VOLLEY_MAX: int = 5
const OVERFLOW_MULT: float = 1.0  ## Bubble past full, as damage.
const REFLECT_SHARE: float = 0.5
const CHILL_PER_STACK: float = 0.25
const SHATTER_MULT: int = 8
const ECHO_PER_STACK: float = 0.5
const OVERLOAD_MULT: int = 2
const HASTE_PER_STACK: float = 0.5
const AMBUSH_MULT: int = 2
const AMBUSH_EVERY: int = 3
const TOXIN_BIG: int = 2  ## Toxin stacks from a clear of TOXIN_BONUS_CLEAR+ poison.
const TOXIN_BONUS_CLEAR: int = 4
const RUPTURE_CHAIN: int = 3
const RUPTURE_MULT: float = 1.5
const PLATING_PER_STACK: float = 0.15  ## Hits cut by this much per plate.
const BULWARK_CAP: int = 5
const BULWARK_TIME: float = 8.0
const LOCK_PER_STACK: float = 0.5  ## The cannon ×(1 + this × Lock stacks).
const BARRAGE_CHAIN: int = 3
const BARRAGE_MULT: float = 0.5  ## The second shot, of the first.
## The Team tree (Dual Mode only): branch TEAM, tier 1 a class's own, tier 2
## Autopilot for any class ("class": ANY_CLASS).
const TEAM: int = 2
const ANY_CLASS: StringName = &""
const FROSTBIND_MULT: float = 1.5  ## Stalls last this much longer, the partner next.
const KINSHIP_SHARE: float = 0.5  ## Of a heart's heal, also given to the partner.
const AUTOPILOT_EVERY: float = 1.5  ## Seconds between the idle board's own swaps.

## id -> {name, class (Classes id, or ANY_CLASS), branch (0 or 1: the class's
## trees; TEAM: the Dual Mode tree), tier (1-2), cap (most stacks; optional),
## text, icon, hint (how to set it off, for the combat panel)}
const SKILLS: Dictionary = {
	&"rage":
	{
		"name": "Rage",
		"class": Classes.KNIGHT,
		"branch": 0,
		"tier": 1,
		"cap": RAGE_CAP,
		"text":
		(
			"Each attack match adds Rage (up to 5, 10 s): a stack makes strikes and swings"
			+ " 50% harder and swings 10% faster."
		),
		"icon": "rage",
		"hint": "Rage: match attacks",
	},
	&"cleave":
	{
		"name": "Cleave",
		"class": Classes.KNIGHT,
		"branch": 0,
		"tier": 2,
		"text": "While Rage is up, strikes and swings have a 50% chance to crit (×2).",
		"icon": "cleave",
		"hint": "Cleave: crits while enraged",
	},
	&"fortify":
	{
		"name": "Fortify",
		"class": Classes.KNIGHT,
		"branch": 1,
		"tier": 1,
		"cap": FORTIFY_CAP,
		"text":
		(
			"Each shield match adds Fortify (up to 5, 10 s): each stack sends 10% of"
			+ " every hit taken back to the foe."
		),
		"icon": "fortify",
		"hint": "Fortify: match shields",
	},
	&"tower":
	{
		"name": "Tower",
		"class": Classes.KNIGHT,
		"branch": 1,
		"tier": 2,
		"text": "While Fortified, every heal restarts Fortify's timer.",
		"icon": "tower",
		"hint": "Tower: heal while Fortified",
	},
	&"chill":
	{
		"name": "Chill",
		"class": Classes.MAGE,
		"branch": 0,
		"tier": 1,
		"text": "A freeze match chills the foe (up to 3 stacks, 5 s): spells +25% per stack.",
		"icon": "chill",
		"hint": "Chill: match freeze",
	},
	&"shatter":
	{
		"name": "Shatter",
		"class": Classes.MAGE,
		"branch": 0,
		"tier": 2,
		"text": "A chain on a foe chilled 3 times shatters it for 8× MAG.",
		"icon": "shatter",
		"hint": "Shatter: chain at 3 Chill",
	},
	&"echo":
	{
		"name": "Echo",
		"class": Classes.MAGE,
		"branch": 1,
		"tier": 1,
		"text": "Each chain step adds an Echo stack (up to 3, 5 s): spells +50% per stack.",
		"icon": "echo",
		"hint": "Echo: make chains",
	},
	&"overload":
	{
		"name": "Overload",
		"class": Classes.MAGE,
		"branch": 1,
		"tier": 2,
		"text": "At 3 Echo stacks, freeze matches cast twice.",
		"icon": "overload",
		"hint": "Overload: freeze at 3 Echo",
	},
	&"zeal":
	{
		"name": "Zeal",
		"class": Classes.HEALER,
		"branch": 0,
		"tier": 1,
		"text":
		"An attack match gives Zeal for 10 s: each attack orb has a 25% chance to strike again.",
		"icon": "zeal",
		"hint": "Zeal: match attacks",
	},
	&"volley":
	{
		"name": "Volley",
		"class": Classes.HEALER,
		"branch": 0,
		"tier": 2,
		"text": "An attack match has a 50% chance to strike 3 to 5 times an orb instead of once.",
		"icon": "volley",
		"hint": "Volley: match attacks",
	},
	&"overflow":
	{
		"name": "Overflow",
		"class": Classes.HEALER,
		"branch": 1,
		"tier": 1,
		"text": "With your Bubble full, more Bubble is dealt to the foe as damage.",
		"icon": "overflow",
		"hint": "Overflow: match crosses at a full Bubble",
	},
	&"reflect":
	{
		"name": "Reflect",
		"class": Classes.HEALER,
		"branch": 1,
		"tier": 2,
		"text": "While your Bubble is up, half of each hit taken goes back to the foe.",
		"icon": "reflect",
		"hint": "Reflect: keep a Bubble up",
	},
	&"haste":
	{
		"name": "Haste",
		"class": Classes.ROGUE,
		"branch": 0,
		"tier": 1,
		"text": "An attack match adds Haste (up to 3, 5 s): swings 50% faster per stack.",
		"icon": "haste",
		"hint": "Haste: match attacks",
	},
	&"ambush":
	{
		"name": "Ambush",
		"class": Classes.ROGUE,
		"branch": 0,
		"tier": 2,
		"text": "Swings on a staggered or stalled foe deal double. At 3 Haste, every 3rd does too.",
		"icon": "ambush",
		"hint": "Ambush: swing at a stalled foe",
	},
	&"toxin":
	{
		"name": "Toxin",
		"class": Classes.ROGUE,
		"branch": 1,
		"tier": 1,
		"text": "Poison clears stack poison up to 3 times (a 4+ clear adds 2). Ticks × stacks.",
		"icon": "toxin",
		"hint": "Toxin: match poison",
	},
	&"rupture":
	{
		"name": "Rupture",
		"class": Classes.ROGUE,
		"branch": 1,
		"tier": 2,
		"text": "A chain of 3+ bursts the poison: all its damage at once, ×1.5.",
		"icon": "rupture",
		"hint": "Rupture: chain ×3 on a poisoned foe",
	},
	&"bulwark":
	{
		"name": "Bulwark",
		"class": Classes.MECHA,
		"branch": 0,
		"tier": 1,
		"text": "Plating lasts 8 s and stacks up to 5 plates.",
		"icon": "bulwark",
		"hint": "Bulwark: match plates",
	},
	&"reactor":
	{
		"name": "Reactor",
		"class": Classes.MECHA,
		"branch": 0,
		"tier": 2,
		"text": "Plate orbs charge the cannon too, as much as attack orbs.",
		"icon": "reactor",
		"hint": "Reactor: match plates to charge",
	},
	&"lock_on":
	{
		"name": "Lock-on",
		"class": Classes.MECHA,
		"branch": 1,
		"tier": 1,
		"text": "Each charge match adds a Lock (up to 3) for 5 s: the cannon ×1.5, ×2, ×2.5.",
		"icon": "lock_on",
		"hint": "Lock-on: match charge",
	},
	&"barrage":
	{
		"name": "Barrage",
		"class": Classes.MECHA,
		"branch": 1,
		"tier": 2,
		"text": "A chain of ×3 or more fires the cannon twice; the second shot is half.",
		"icon": "barrage",
		"hint": "Barrage: chain ×3",
	},
	&"taunt":
	{
		"name": "Taunt",
		"class": Classes.KNIGHT,
		"branch": TEAM,
		"tier": 1,
		"text":
		"A shield match taunts the foe: its next hit (and garbage) comes to you, not your partner.",
		"icon": "taunt",
		"hint": "Taunt: match shields",
	},
	&"frostbind":
	{
		"name": "Frostbind",
		"class": Classes.MAGE,
		"branch": TEAM,
		"tier": 1,
		"text": "Your stalls last 50% longer while the foe's next hit is aimed at your partner.",
		"icon": "frostbind",
		"hint": "Frostbind: potions while your partner is next",
	},
	&"kinship":
	{
		"name": "Kinship",
		"class": Classes.HEALER,
		"branch": TEAM,
		"tier": 1,
		"text": "Heart orbs also heal your partner, for half as much.",
		"icon": "kinship",
		"hint": "Kinship: match hearts",
	},
	&"sweep":
	{
		"name": "Sweep",
		"class": Classes.ROGUE,
		"branch": TEAM,
		"tier": 1,
		"text": "Each chain breaks the lowest garbage slab on your partner's board.",
		"icon": "sweep",
		"hint": "Sweep: chain to clear your partner's garbage",
	},
	&"autopilot":
	{
		"name": "Autopilot",
		"class": ANY_CLASS,
		"branch": TEAM,
		"tier": 2,
		"text":
		"While you play the other board, this one makes a match every 1.5 s. It never raises.",
		"icon": "autopilot",
		"hint": "Autopilot: plays this board while you're away",
	},
}


## The branches `role` has: its two trees, plus Team in Dual Mode (for the
## classes Dual Mode allows).
static func branches(role: StringName, dual: bool = false) -> Array[int]:
	if dual and has_team(role):
		return [0, 1, TEAM]
	return [0, 1]


## True if `role` has a Team tree (every class that can play Dual Mode).
static func has_team(role: StringName) -> bool:
	return at(role, TEAM, 1) != &""


## The name of `role`'s branch `b`, e.g. "Attack", or "Team".
static func branch_name(role: StringName, b: int) -> String:
	return "Team" if b == TEAM else Classes.info(role)["trees"][b]


## `role`'s skill at a branch and tier, or &"" if there is none. A shared
## skill (ANY_CLASS) counts only where the class has the tier before it.
static func at(role: StringName, branch: int, tier: int) -> StringName:
	for id: StringName in SKILLS:
		var s: Dictionary = SKILLS[id]
		if s["class"] == role and s["branch"] == branch and s["tier"] == tier:
			return id
	for id: StringName in SKILLS:
		var s: Dictionary = SKILLS[id]
		if s["class"] == ANY_CLASS and s["branch"] == branch and s["tier"] == tier:
			return id if at(role, branch, tier - 1) != &"" else &""
	return &""


## The skill a hero of class `role` must learn before `id`, or &"" for a
## first tier.
static func prerequisite(id: StringName, role: StringName = ANY_CLASS) -> StringName:
	var s: Dictionary = SKILLS[id]
	var who: StringName = s["class"] if s["class"] != ANY_CLASS else role
	return at(who, s["branch"], s["tier"] - 1) if s["tier"] > 1 else &""


## True if `id` is a skill that a hero of class `role` can have.
static func belongs(role: StringName, id: Variant) -> bool:
	if typeof(id) not in [TYPE_STRING, TYPE_STRING_NAME]:
		return false
	var sid := StringName(id)
	if not SKILLS.has(sid):
		return false
	var s: Dictionary = SKILLS[sid]
	return at(role, s["branch"], s["tier"]) == sid


## The most stacks skill `id`'s buff holds.
static func cap(id: StringName) -> int:
	var skill: Dictionary = SKILLS.get(id, {})
	return skill.get("cap", MAX_STACKS)


static func can_learn(hero: Hero, id: StringName) -> bool:
	return locked_reason(hero, id).is_empty()


## Why `id` can't be learned right now, or "" if it can.
static func locked_reason(hero: Hero, id: StringName) -> String:
	if not SKILLS.has(id):
		return "Unknown skill"
	if not belongs(hero.role, id):
		return "Another class's skill"
	if hero.has_skill(id):
		return "Already learned"
	var pre := prerequisite(id, hero.role)
	if pre != &"" and not hero.has_skill(pre):
		return "Learn %s first" % SKILLS[pre]["name"]
	if hero.skill_points <= 0:
		return NO_POINTS
	return ""


## Spends a point on `id`. Returns false (and changes nothing) if it can't.
static func learn(hero: Hero, id: StringName) -> bool:
	if not can_learn(hero, id):
		return false
	hero.skill_points -= 1
	hero.skills[id] = true
	return true
