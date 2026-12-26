class_name Skills
extends RefCounted
## The skill trees: each class has two branches of two tiers, built around
## combos (big clears of one kind, chains, counters). A skill costs one point
## and needs the tier above it in the same branch. The hero earns a point
## every Hero.LEVELS_PER_POINT levels and spends it after a stage. Pure rules;
## the effects are in Kit (on clears) and Battle (over time). Most skills
## trigger on any match of their tile (BIG_CLEAR), so the player can aim for
## them; Break and Counter still need a chain or a 4+ clear.

const TIERS: int = 2
## A skill's trigger: at least this many tiles of one kind in one clear, so
## any match of that tile.
const BIG_CLEAR: int = 3

## Effect sizes, used by Kit and Battle and quoted in the descriptions.
## Stacking buffs last BUFF_TIME seconds (wall time) from their latest stack.
const BUFF_TIME: float = 5.0
const MAX_STACKS: int = 3
const FURY_PER_STACK: float = 1.0  ## Strikes ×(1 + stacks).
const ONSLAUGHT_TIME: float = 8.0  ## Fury's timer with Onslaught.
const ONSLAUGHT_STACKS: int = 2  ## Fury stacks from a chained sword clear.
const GUARD_STACKS: int = 2
const GUARD_TIME: float = 10.0
const GUARD_MULT: float = 0.5
const RIPOSTE_MULT: int = 5
const CHILL_PER_STACK: float = 0.25
const SHATTER_MULT: int = 8
const ECHO_PER_STACK: float = 0.5
const OVERLOAD_MULT: int = 2
const RADIANCE_PER_STACK: float = 1.0
const JUDGMENT_MULT: int = 6
const JUDGMENT_BREAK: int = 4
const AEGIS_SHARE: float = 0.2
const AEGIS_CAP: float = 0.4
const AEGIS_TIME: float = 8.0
const REGEN_SHARE: float = 0.02  ## Of max HP per second, per stack.
const HASTE_PER_STACK: float = 0.5
const AMBUSH_MULT: int = 2
const AMBUSH_EVERY: int = 3
const TOXIN_BIG: int = 2  ## Toxin stacks from a clear of TOXIN_BONUS_CLEAR+ thorns.
const TOXIN_BONUS_CLEAR: int = 4
const RUPTURE_CHAIN: int = 3
const RUPTURE_MULT: float = 1.5
const PLATING_PER_STACK: float = 0.15  ## Hits cut by this much per plate.
const LOCK_PER_STACK: float = 0.5  ## The cannon ×(1 + this × Lock stacks).
const BARRAGE_CHAIN: int = 3
const BARRAGE_MULT: float = 0.5  ## The second shot, of the first.

## id -> {name, class (Classes id), branch (0 or 1: the class's trees),
## tier (1-2), text, icon, hint (how to set it off, for the combat panel)}
const SKILLS: Dictionary = {
	&"fury":
	{
		"name": "Fury",
		"class": Classes.KNIGHT,
		"branch": 0,
		"tier": 1,
		"text": "Each sword match adds a Fury stack (up to 3) for 5 s: strikes ×2, ×3, ×4.",
		"icon": "fury",
		"hint": "Fury: match swords",
	},
	&"onslaught":
	{
		"name": "Onslaught",
		"class": Classes.KNIGHT,
		"branch": 0,
		"tier": 2,
		"text": "Fury lasts 8 s, and a sword match in a chain adds 2 stacks.",
		"icon": "onslaught",
		"hint": "Onslaught: chain swords for 2 stacks",
	},
	&"shield_up":
	{
		"name": "Shield Up",
		"class": Classes.KNIGHT,
		"branch": 1,
		"tier": 1,
		"text": "A heart match raises a guard that halves the next 2 hits.",
		"icon": "shield_up",
		"hint": "Shield Up: match hearts",
	},
	&"riposte":
	{
		"name": "Riposte",
		"class": Classes.KNIGHT,
		"branch": 1,
		"tier": 2,
		"text": "A counter strikes back for 5× ATK and adds a Fury stack.",
		"icon": "riposte",
		"hint": "Riposte: counter a heavy hit",
	},
	&"chill":
	{
		"name": "Chill",
		"class": Classes.MAGE,
		"branch": 0,
		"tier": 1,
		"text": "A frost match chills the foe (up to 3 stacks, 5 s): spells +25% per stack.",
		"icon": "chill",
		"hint": "Chill: match frost",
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
		"text": "At 3 Echo stacks, frost and thorn matches cast twice.",
		"icon": "overload",
		"hint": "Overload: spells at 3 Echo",
	},
	&"radiance":
	{
		"name": "Radiance",
		"class": Classes.HEALER,
		"branch": 0,
		"tier": 1,
		"text": "A heart match adds Radiance (up to 3, 5 s): hearts also smite, +100% a stack.",
		"icon": "radiance",
		"hint": "Radiance: match hearts",
	},
	&"judgment":
	{
		"name": "Judgment",
		"class": Classes.HEALER,
		"branch": 0,
		"tier": 2,
		"text": "A chain at 3 Radiance spends it: 6× MAG and 4 points of the foe's Break gauge.",
		"icon": "judgment",
		"hint": "Judgment: chain at 3 Radiance",
	},
	&"aegis":
	{
		"name": "Aegis",
		"class": Classes.HEALER,
		"branch": 1,
		"tier": 1,
		"text": "A heart match gives a shield of 20% max HP for 8 s (up to 40%).",
		"icon": "aegis",
		"hint": "Aegis: match hearts",
	},
	&"renewal":
	{
		"name": "Renewal",
		"class": Classes.HEALER,
		"branch": 1,
		"tier": 2,
		"text": "Each chain step adds Regen (up to 3, 5 s): heal 2% max HP a second per stack.",
		"icon": "renewal",
		"hint": "Renewal: make chains",
	},
	&"haste":
	{
		"name": "Haste",
		"class": Classes.ROGUE,
		"branch": 0,
		"tier": 1,
		"text": "A sword match adds Haste (up to 3, 5 s): swings 50% faster per stack.",
		"icon": "haste",
		"hint": "Haste: match swords",
	},
	&"ambush":
	{
		"name": "Ambush",
		"class": Classes.ROGUE,
		"branch": 0,
		"tier": 2,
		"text": "Swings on a staggered or frozen foe deal double. At 3 Haste, every 3rd does too.",
		"icon": "ambush",
		"hint": "Ambush: hit a stunned foe",
	},
	&"toxin":
	{
		"name": "Toxin",
		"class": Classes.ROGUE,
		"branch": 1,
		"tier": 1,
		"text": "Thorn clears stack poison up to 3 times (a 4+ clear adds 2). Ticks × stacks.",
		"icon": "toxin",
		"hint": "Toxin: match thorns",
	},
	&"rupture":
	{
		"name": "Rupture",
		"class": Classes.ROGUE,
		"branch": 1,
		"tier": 2,
		"text": "A chain of 3+ bursts the poison: all its damage at once, ×1.5.",
		"icon": "rupture",
		"hint": "Rupture: chain ×3 on poison",
	},
	&"plating":
	{
		"name": "Plating",
		"class": Classes.MECHA,
		"branch": 0,
		"tier": 1,
		"text": "Each heart match adds a plate (up to 3) for 5 s: each cuts hits by 15%.",
		"icon": "plating",
		"hint": "Plating: match hearts",
	},
	&"reactor":
	{
		"name": "Reactor",
		"class": Classes.MECHA,
		"branch": 0,
		"tier": 2,
		"text": "Frost orbs charge the cannon too, as much as sword orbs.",
		"icon": "reactor",
		"hint": "Reactor: match frost to charge",
	},
	&"lock_on":
	{
		"name": "Lock-on",
		"class": Classes.MECHA,
		"branch": 1,
		"tier": 1,
		"text": "Each thorn match adds a Lock (up to 3) for 5 s: the cannon ×1.5, ×2, ×2.5.",
		"icon": "lock_on",
		"hint": "Lock-on: match thorns",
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
}


## The branches `role` has: its two trees. (The dual mode's teamwork tree is
## added in a later step.)
static func branches(_role: StringName, _dual: bool = false) -> Array[int]:
	return [0, 1]


## The name of `role`'s branch `b`, e.g. "Attack".
static func branch_name(role: StringName, b: int) -> String:
	return Classes.info(role)["trees"][b]


## `role`'s skill at a branch and tier, or &"" if there is none.
static func at(role: StringName, branch: int, tier: int) -> StringName:
	for id: StringName in SKILLS:
		var s: Dictionary = SKILLS[id]
		if s["class"] == role and s["branch"] == branch and s["tier"] == tier:
			return id
	return &""


## The skill that must be learned before `id`, or &"" for a first tier.
static func prerequisite(id: StringName) -> StringName:
	var s: Dictionary = SKILLS[id]
	return at(s["class"], s["branch"], s["tier"] - 1) if s["tier"] > 1 else &""


## True if `id` is a skill that a hero of class `role` can have.
static func belongs(role: StringName, id: Variant) -> bool:
	if typeof(id) not in [TYPE_STRING, TYPE_STRING_NAME]:
		return false
	var sid := StringName(id)
	return SKILLS.has(sid) and SKILLS[sid]["class"] == role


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
	var pre := prerequisite(id)
	if pre != &"" and not hero.has_skill(pre):
		return "Learn %s first" % SKILLS[pre]["name"]
	if hero.skill_points <= 0:
		return "No skill points"
	return ""


## Spends a point on `id`. Returns false (and changes nothing) if it can't.
static func learn(hero: Hero, id: StringName) -> bool:
	if not can_learn(hero, id):
		return false
	hero.skill_points -= 1
	hero.skills[id] = true
	return true
