class_name PartyMember
extends RefCounted
## One member of the battle party: a hero, where it stands and how it is
## drawn, its own swing timer and hit animation, and its active buffs (Rage,
## Shield and so on). The numbers its buffs and class give are here; what sets
## them off is in Kit.

const HERO_X: float = 230.0

## A buff's name and count as the strip and the panels show it, by id: a
## ward is the class's own word (SHIELD or BUBBLE) and its HP.
const BUFF_WORDS: Dictionary = {
	&"ward": "%s %d",
	&"dodge": "EVADE %d%%",
	&"plating": "PLATING ×%d",
	&"rage": "RAGE ×%d",
	&"fortify": "FORTIFY ×%d",
	&"zeal": "ZEAL",
	&"taunt": "TAUNT",
	&"echo": "ECHO ×%d",
	&"haste": "HASTE ×%d",
	&"lock": "LOCK ×%d",
	&"shield_wall": "SHIELD WALL",
	&"renew": "RENEW ×%d",
	&"inspire": "INSPIRE ×%d",
	&"surge": "SURGE",
	&"insight": "INSIGHT",
	&"holy": "HOLY BULWARK",
	&"opening": "OPENING ×%d",
	&"clarity": "CLARITY",
	&"overdrive": "OVERDRIVE ×%d",
	&"arc": "ARC CHARGE",
}

var hero: Hero
var x: float = HERO_X
var facing: float = 1.0  ## 1 faces right (toward a foe there), -1 left.
var sprite: String = "hero"
var tint: Color = Color.WHITE
var weapon: String = "sword"  ## Sprite drawn in hand, or "" for none.
var label: String = ""  ## Name over the HP bar; empty for a lone hero.
var auto_t: float = 2.5
var flash: float = 0.0
var lunge: float = 0.0
var buffs := Buffs.new()
var swings: int = 0  ## Swings this stage, for Ambush's every-3rd.
var charge: int = 0  ## The Mecha's stored cannon damage.
var charge_acc: float = 0.0  ## Idle Charge not yet a whole point.
var renew_acc: float = 0.0  ## Renew's healing not yet a whole point.
var lifeline_spent: bool = false  ## Lifeline used this stage.


## A member that looks like its hero's class.
func _init(h: Hero) -> void:
	hero = h
	var d := Classes.info(h.role)
	sprite = d["sprite"]
	tint = d["tint"]
	weapon = d["weapon"]


func has(id: StringName) -> bool:
	return hero.has_skill(id)


## Whether this member's attack orbs also charge a cannon (the Mecha).
func uses_cannon() -> bool:
	return Classes.info(hero.role).get("cannon", false)


func charge_cap() -> int:
	return roundi(hero.atk * Classes.CHARGE_CAP)


## The least Charge a chain fires: Classes.CANNON_MIN_SHARE of a full one.
func charge_to_fire() -> int:
	return ceili(charge_cap() * Classes.CANNON_MIN_SHARE)


## The Charge one attack orb stores at chain step `chain`.
func charge_per_orb(chain: int) -> int:
	return roundi(hero.atk * chain * Classes.CHARGE_GAIN)


## Stores up to `amount` Charge, to the cap. Returns how much was stored.
func add_charge(amount: int) -> int:
	var added := clampi(amount, 0, charge_cap() - charge)
	charge += added
	return added


## Builds the Mecha's Charge by itself over `secs` of fight.
func idle_charge(secs: float) -> void:
	charge_acc += hero.atk * Classes.IDLE_CHARGE * secs
	var whole := floori(charge_acc)
	charge_acc -= whole
	add_charge(whole)


## Seconds between this member's own attacks (its class's, sped up by Haste,
## Rage and a Mecha partner's Overdrive), or 0 if it makes none.
func swing_time() -> float:
	var base: float = Classes.info(hero.role)["swing"]
	var haste := 1.0 + Skills.HASTE_PER_STACK * buffs.stacks(&"haste")
	haste *= 1.0 + Skills.OVERDRIVE_PER_STACK * buffs.stacks(&"overdrive")
	return base / (haste * (1.0 + Skills.RAGE_PER_STACK * buffs.stacks(&"rage")))


## Buff `id` at `n` stacks in words, for a member of class `role`: "RAGE ×3",
## "SHIELD 12", "EVADE 30%", "ZEAL". An id with no words reads "ID n".
static func buff_label(id: StringName, n: int, role: StringName) -> String:
	var head: String = BUFF_WORDS.get(id, String(id).to_upper() + " %d")
	if id == &"ward":  # A class with no ward of its own (Sanctuary, GUARD): WARD.
		var own := role in [Classes.KNIGHT, Classes.HEALER]
		var word := Classes.tile_word(role, StackBoard.Kind.DEFENSE) if own else "Ward"
		return head % [word.to_upper(), n]
	return head % n if head.contains("%d") else head


## The stat this member's strikes and swings hit with: MAG for a class that
## casts bolts (the Mage), else ATK.
func strike_stat() -> int:
	return hero.mag if Classes.info(hero.role)["bolt"] else hero.atk


## Multiplier on spells against `foe_buffs` (the foe's), from Echo and Chill.
func spell_mult(foe_buffs: Buffs) -> float:
	var chill := foe_buffs.stacks(&"chill") if foe_buffs != null else 0
	return (
		(1.0 + Skills.ECHO_PER_STACK * buffs.stacks(&"echo"))
		* (1.0 + Skills.CHILL_PER_STACK * chill)
	)


## Clears buffs and counters for a new stage.
func reset_for_stage() -> void:
	flash = 0.0
	lunge = 0.0
	swings = 0
	charge = 0
	charge_acc = 0.0
	renew_acc = 0.0
	lifeline_spent = false
	buffs.clear()
