class_name Skills
extends RefCounted
## The skill trees: each class has two branches of two tiers (three in its
## Dual trees, D-025), built around
## combos (big clears of one kind, chains, counters). A skill costs one point
## and needs the tier above it in the same branch. The hero earns a point
## every Hero.LEVELS_PER_POINT levels and spends it after a stage. Pure rules;
## the effects are in Kit (on clears) and Battle (over time). Most skills
## trigger on any match of their tile (BIG_CLEAR), so the player can aim for
## them; Break and Counter still need a chain or a 4+ clear.

const NO_POINTS: String = "No skill points"  ## locked_reason when only a point is missing.
const TIERS: int = 2  ## A Normal tree's depth.
const DUAL_TIERS: int = 3  ## A Dual tree's depth (D-025).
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
## Dual Mode's trees (D-015): branches DUAL_TREES, named by the class's
## "dual_trees", built on its party role (Classes.DUAL_ROLE). Their rules are
## in DualKit.
const DUAL_TREES: Array[int] = [2, 3]
const FROSTBIND_SLOW: float = 0.15  ## The foe's attack clock this much slower, a stack.
const TAUNT_LEAD: float = 0.2  ## Taunt: aggro this far over the partner's.
const SHIELD_WALL_MULT: float = 0.7  ## The foe's hits on either hero, Shield Wall up.
const STALWART_SHARE: float = 0.5  ## Of a heavy hit's garbage, on the Knight's board.
const RENEW_PER_STACK: float = 0.01  ## Of max HP healed a second, a stack.
const TRIAGE_MULT: float = 1.5  ## On a hero under Hero.LOW_HP_SHARE.
const INSPIRE_PER_STACK: float = 0.2  ## The partner's damage, a stack.
const GLACIER_WINDOW: float = 2.4  ## Seconds before a heavy hit that it can be cancelled.
const IGNITE_MULT: float = 1.5  ## Spells on a stalled or staggered foe.
const METEOR_CHAIN: int = 3
const METEOR_MULT: int = 5  ## A Meteor's damage, × MAG.
const BACKSTAB_CHANCE: float = 0.5
const EXPOSE_MULT: float = 1.2  ## Damage to a poisoned foe, from anyone.
const CRIPPLE_MULT: float = 0.75  ## A poisoned foe's hits.
## The Dual trees' third tier (D-025).
const BASTION_MULT: float = 1.5  ## Shield orbs, while the foe's next hit is yours.
const BREAKWATER_BREAK: int = 3  ## Break from a heavy hit taken under Shield Wall.
const LIFELINE_HEAL: float = 0.3  ## Of max HP, healed after the hit it saves.
const BENEDICTION_CAP: int = 5  ## Inspire's stacks, lasting LONG_TIME.
const DEEP_FREEZE_STALL: float = 2.0  ## Seconds frozen solid (Kit.FROST_MAX caps it).
const CATACLYSM_CHAIN: int = 2  ## Meteor's chain, with Cataclysm.
const ASSASSINATE_SHARE: float = 0.25  ## The foe's HP share it works under.
const ASSASSINATE_MULT: float = 2.0
## The Mecha's Dual trees (D-026): Siege (Break) and Uplink (the partner's tempo).
const BOMBARD_MULT: float = 1.5  ## Cannon shots on a staggered foe.
const PAYLOAD_STALL: float = 1.5  ## Seconds, from the full-Charge shot.
const SYNC_FIRE_CHAIN: int = 3  ## The partner's chain that fires the cannon.
const OVERDRIVE_PER_STACK: float = 0.15  ## The partner's swings this much faster, a stack.

## Where a skill's icon is: a Tiny Dungeon tile, or with "art": "original"
## one drawn for the game (tools/build_skill_icons.py).
const ICON_DIRS: Dictionary = {
	"": "res://assets/sprites/kenney_tiny_dungeon/skills/%s.png",
	"original": "res://assets/sprites/original/skills/%s.png",
}

## id -> {name, class (Classes id), branch (0 or 1: the class's Normal trees;
## DUAL_TREES: its Dual ones), tier (1-2, a Dual tree's 1-3), cap (most stacks; optional), text,
## icon, art (where the icon is; optional), hint (how to set it off, for the
## combat panel)}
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
		"branch": 2,
		"tier": 1,
		"text":
		(
			"A shield match taunts the foe: your aggro leaps 20% past your partner's, and its"
			+ " next hit (and garbage) comes to you."
		),
		"icon": "taunt",
		"hint": "Taunt: match shields",
	},
	&"intervene":
	{
		"name": "Intervene",
		"class": Classes.KNIGHT,
		"branch": 2,
		"tier": 2,
		"text": "Your Shield also soaks the hits your partner takes.",
		"icon": "intervene",
		"art": "original",
		"hint": "Intervene: keep a Shield up",
	},
	&"shield_wall":
	{
		"name": "Shield Wall",
		"class": Classes.KNIGHT,
		"branch": 3,
		"tier": 1,
		"text": "A bash match shields you both for 5 s: the foe's hits are 30% weaker.",
		"icon": "shield_wall",
		"art": "original",
		"hint": "Shield Wall: match bashes",
	},
	&"stalwart":
	{
		"name": "Stalwart",
		"class": Classes.KNIGHT,
		"branch": 3,
		"tier": 2,
		"text": "Heavy hits that land on you drop half their garbage (rounded up).",
		"icon": "stalwart",
		"art": "original",
		"hint": "Stalwart: take the heavy hits",
	},
	&"renew":
	{
		"name": "Renew",
		"class": Classes.HEALER,
		"branch": 2,
		"tier": 1,
		"text":
		(
			"Each heart match adds Renew to you and your partner (up to 3, 5 s): a stack heals"
			+ " 1% of max HP a second."
		),
		"icon": "renew",
		"hint": "Renew: match hearts",
	},
	&"triage":
	{
		"name": "Triage",
		"class": Classes.HEALER,
		"branch": 2,
		"tier": 2,
		"text": "Hearts heal whichever of you is lower on HP (by share), 50% more under 30%.",
		"icon": "triage",
		"art": "original",
		"hint": "Triage: hearts go where they're needed",
	},
	&"inspire":
	{
		"name": "Inspire",
		"class": Classes.HEALER,
		"branch": 3,
		"tier": 1,
		"text":
		(
			"Each smite match inspires your partner (up to 3, 5 s): a stack makes their"
			+ " damage 20% higher."
		),
		"icon": "inspire",
		"art": "original",
		"hint": "Inspire: match smites",
	},
	&"sanctuary":
	{
		"name": "Sanctuary",
		"class": Classes.HEALER,
		"branch": 3,
		"tier": 2,
		"text": "Your Bubble orbs give your partner a Bubble too.",
		"icon": "sanctuary",
		"art": "original",
		"hint": "Sanctuary: match bubbles",
	},
	&"frostbind":
	{
		"name": "Frostbind",
		"class": Classes.MAGE,
		"branch": 2,
		"tier": 1,
		"cap": MAX_STACKS,
		"text": "Each freeze match slows the foe's attacks 15% (up to 3 stacks, 5 s).",
		"icon": "frostbind",
		"hint": "Frostbind: match freeze",
	},
	&"glacier":
	{
		"name": "Glacier",
		"class": Classes.MAGE,
		"branch": 2,
		"tier": 2,
		"text":
		(
			"A chain with a freeze match while a heavy hit winds up (its last 2.4 s) cancels"
			+ " it: no hit, no garbage."
		),
		"icon": "glacier",
		"art": "original",
		"hint": "Glacier: chain freeze before a HEAVY",
	},
	&"ignite":
	{
		"name": "Ignite",
		"class": Classes.MAGE,
		"branch": 3,
		"tier": 1,
		"text": "Your spells hit 50% harder on a stalled or staggered foe.",
		"icon": "ignite",
		"art": "original",
		"hint": "Ignite: cast on a stalled foe",
	},
	&"meteor":
	{
		"name": "Meteor",
		"class": Classes.MAGE,
		"branch": 3,
		"tier": 2,
		"text": "A chain of ×3 or more with a bolt match calls down a Meteor: 5× MAG.",
		"icon": "meteor",
		"art": "original",
		"hint": "Meteor: chain ×3 with bolts",
	},
	&"vanish":
	{
		"name": "Vanish",
		"class": Classes.ROGUE,
		"branch": 2,
		"tier": 1,
		"text": "An evade match halves your aggro.",
		"icon": "vanish",
		"art": "original",
		"hint": "Vanish: match evades",
	},
	&"backstab":
	{
		"name": "Backstab",
		"class": Classes.ROGUE,
		"branch": 2,
		"tier": 2,
		"text":
		"While the foe's next hit is aimed at your partner, strikes have a 50% crit chance.",
		"icon": "backstab",
		"art": "original",
		"hint": "Backstab: strike while your partner is next",
	},
	&"expose":
	{
		"name": "Expose",
		"class": Classes.ROGUE,
		"branch": 3,
		"tier": 1,
		"text": "A poisoned foe takes 20% more damage from both of you.",
		"icon": "expose",
		"art": "original",
		"hint": "Expose: keep the foe poisoned",
	},
	&"cripple":
	{
		"name": "Cripple",
		"class": Classes.ROGUE,
		"branch": 3,
		"tier": 2,
		"text": "A poisoned foe's hits are 25% weaker.",
		"icon": "cripple",
		"art": "original",
		"hint": "Cripple: keep the foe poisoned",
	},
	&"bastion":
	{
		"name": "Bastion",
		"class": Classes.KNIGHT,
		"branch": 2,
		"tier": 3,
		"text": "While the foe's next hit is aimed at you, your Shield orbs give 50% more Shield.",
		"icon": "bastion",
		"art": "original",
		"hint": "Bastion: shield while the foe is after you",
	},
	&"breakwater":
	{
		"name": "Breakwater",
		"class": Classes.KNIGHT,
		"branch": 3,
		"tier": 3,
		"text": "A heavy hit on you while Shield Wall is up adds 3 to the foe's Break.",
		"icon": "breakwater",
		"art": "original",
		"hint": "Breakwater: take a HEAVY under Shield Wall",
	},
	&"lifeline":
	{
		"name": "Lifeline",
		"class": Classes.HEALER,
		"branch": 2,
		"tier": 3,
		"text":
		(
			"Once a stage, a hit that would fell either of you leaves them at 1 HP, then"
			+ " heals 30% of their max HP."
		),
		"icon": "lifeline",
		"art": "original",
		"hint": "Lifeline: saves a fall once a stage",
	},
	&"benediction":
	{
		"name": "Benediction",
		"class": Classes.HEALER,
		"branch": 3,
		"tier": 3,
		"text": "Inspire stacks up to 5 (+100% damage) and lasts 10 s.",
		"icon": "benediction",
		"art": "original",
		"hint": "Benediction: match smites",
	},
	&"deep_freeze":
	{
		"name": "Deep Freeze",
		"class": Classes.MAGE,
		"branch": 2,
		"tier": 3,
		"text":
		(
			"A freeze chain that brings the foe to 3 Frostbind stacks freezes it solid for 2 s,"
			+ " spending them."
		),
		"icon": "deep_freeze",
		"art": "original",
		"hint": "Deep Freeze: chain freeze at 2+ Frostbind",
	},
	&"cataclysm":
	{
		"name": "Cataclysm",
		"class": Classes.MAGE,
		"branch": 3,
		"tier": 3,
		"text": "Meteor needs only a ×2 chain with a bolt match.",
		"icon": "cataclysm",
		"art": "original",
		"hint": "Cataclysm: chain ×2 with bolts",
	},
	&"assassinate":
	{
		"name": "Assassinate",
		"class": Classes.ROGUE,
		"branch": 2,
		"tier": 3,
		"text": "Your strikes and swings deal double to a foe under 25% HP.",
		"icon": "assassinate",
		"art": "original",
		"hint": "Assassinate: finish a foe under 25%",
	},
	&"contagion":
	{
		"name": "Contagion",
		"class": Classes.ROGUE,
		"branch": 3,
		"tier": 3,
		"text": "A foe that falls poisoned passes its poison on to the next foe.",
		"icon": "contagion",
		"art": "original",
		"hint": "Contagion: finish a poisoned foe",
	},
	&"shell_shock":
	{
		"name": "Shell Shock",
		"class": Classes.MECHA,
		"branch": 2,
		"tier": 1,
		"text": "Each cannon shot adds Break equal to its chain step (a full-Charge shot: 1).",
		"icon": "shell_shock",
		"art": "original",
		"hint": "Shell Shock: fire the cannon",
	},
	&"bombard":
	{
		"name": "Bombard",
		"class": Classes.MECHA,
		"branch": 2,
		"tier": 2,
		"text": "Cannon shots hit 50% harder on a staggered foe.",
		"icon": "bombard",
		"art": "original",
		"hint": "Bombard: fire while it's staggered",
	},
	&"payload":
	{
		"name": "Payload",
		"class": Classes.MECHA,
		"branch": 2,
		"tier": 3,
		"text": "The shot a full Charge fires by itself also stalls the foe for 1.5 s.",
		"icon": "payload",
		"art": "original",
		"hint": "Payload: let the Charge fill",
	},
	&"relay":
	{
		"name": "Relay",
		"class": Classes.MECHA,
		"branch": 3,
		"tier": 1,
		"text": "Each cannon shot gives your partner a swing at once.",
		"icon": "relay",
		"art": "original",
		"hint": "Relay: fire the cannon",
	},
	&"sync_fire":
	{
		"name": "Sync Fire",
		"class": Classes.MECHA,
		"branch": 3,
		"tier": 2,
		"text": "Your partner's chains of ×3 or more fire your cannon too.",
		"icon": "sync_fire",
		"art": "original",
		"hint": "Sync Fire: your partner chains ×3",
	},
	&"overdrive":
	{
		"name": "Overdrive",
		"class": Classes.MECHA,
		"branch": 3,
		"tier": 3,
		"text": "Each charge match speeds your partner's swings 15% (up to 3 stacks, 5 s).",
		"icon": "overdrive",
		"art": "original",
		"hint": "Overdrive: match charge",
	},
}


## The branches `role` has: its two Normal trees, or in Dual Mode its two
## Dual trees (a class that plays Normal only keeps its Normal ones).
static func branches(role: StringName, dual: bool = false) -> Array[int]:
	if dual and has_dual(role):
		return DUAL_TREES.duplicate()
	return [0, 1]


## How deep `role`'s trees go: a Dual tree's DUAL_TIERS, a Normal one's TIERS.
static func tiers(role: StringName, dual: bool = false) -> int:
	return DUAL_TIERS if dual and has_dual(role) else TIERS


## True if `role` has Dual trees (every class that can play Dual Mode).
static func has_dual(role: StringName) -> bool:
	return at(role, DUAL_TREES[0], 1) != &""


## The name of `role`'s branch `b`, e.g. "Attack", or a Dual tree's.
static func branch_name(role: StringName, b: int) -> String:
	var info := Classes.info(role)
	return info["dual_trees"][b - DUAL_TREES[0]] if b in DUAL_TREES else info["trees"][b]


## The path of skill `id`'s icon.
static func icon_path(id: StringName) -> String:
	var s: Dictionary = SKILLS[id]
	return ICON_DIRS[s.get("art", "")] % s["icon"]


## True if skill `id` is one of the Dual trees'.
static func is_dual(id: StringName) -> bool:
	return SKILLS.has(id) and SKILLS[id]["branch"] in DUAL_TREES


## `role`'s skill at a branch and tier, or &"" if there is none.
static func at(role: StringName, branch: int, tier: int) -> StringName:
	for id: StringName in SKILLS:
		var s: Dictionary = SKILLS[id]
		if s["class"] == role and s["branch"] == branch and s["tier"] == tier:
			return id
	return &""


## The skill a hero must learn before `id`, or &"" for a first tier.
static func prerequisite(id: StringName) -> StringName:
	var s: Dictionary = SKILLS[id]
	return at(s["class"], s["branch"], s["tier"] - 1) if s["tier"] > 1 else &""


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
	var pre := prerequisite(id)
	if pre != &"" and not hero.has_skill(pre):
		return "Learn %s first" % SKILLS[pre]["name"]
	if hero.skill_points <= 0:
		return NO_POINTS
	return ""


## True if the hero has a point and a skill to spend it on, in the trees of
## the mode (Dual's or Normal's). Once every skill is learned, spare points
## wait unused, and the tree no longer opens after each stage.
static func has_choice(hero: Hero, dual: bool = false) -> bool:
	for b in branches(hero.role, dual):
		for t in range(1, tiers(hero.role, dual) + 1):
			if can_learn(hero, at(hero.role, b, t)):
				return true
	return false


## Spends a point on `id`. Returns false (and changes nothing) if it can't.
static func learn(hero: Hero, id: StringName) -> bool:
	if not can_learn(hero, id):
		return false
	hero.skill_points -= 1
	hero.skills[id] = true
	return true
