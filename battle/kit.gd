class_name Kit
extends RefCounted
## What each class's tiles do: on a clear, on each orb of its Defense and
## Special tiles, a swing, a hit taken, the Mecha's cannon. The party trees'
## skills are in DualKit and Cannon. Each rule
## changes the member's or the foe's buffs and returns effects for Battle to
## carry out and show. Pure: no scene, so every rule has a unit test
## (tests/unit/test_kit.gd). Chance rules take Battle's seeded Dice.
##
## Effects: {say: text} pops a word over the member; {burst: amount, kind}
## hits the foe at once; {hit: amount, kind} is a spell or Bash hit (Battle
## adds the foe's weakness); {break_fill: points} fills its Break gauge;
## {stall: s} stops the foe's attack
## clock; {poison: s} poisons it; {charge: amount} charges the cannon.
##
## The Mecha's cannon is in cannon(): Battle fires it when a chain's orbs
## have all landed, and by itself when the Charge is full.

const POISON_TIME: float = 6.0  ## Toxin stacks (Crossfire's) last as long as poison can.
const POISON_MAX: float = 6.0  ## Seconds of poison a foe can hold.
const POISON_TICK: float = 0.5  ## Seconds between poison ticks.
const FROST_MAX: float = 3.0  ## Seconds a foe's clock can be stalled at once.
## The class guards (Defense tiles). Shield and Bubble soak HP: each orb adds
## this share of max HP × chain, up to the cap's share.
const SHIELD_PER_ORB: float = 0.01
const SHIELD_CAP: float = 0.4
const BUBBLE_PER_ORB: float = 0.04
const BUBBLE_CAP: float = 0.3
const WARD_TIME: float = 10.0
const EVADE_PER_ORB: int = 10  ## Percent to dodge the next hit, per orb × chain.
const EVADE_CAP: int = 50
const EVADE_TIME: float = 8.0
const STALL_PER_ORB: float = 0.5  ## Potion: seconds the foe's clock stops.
const PLATES_TIME: float = 5.0
## The signatures (Special tiles), on MAG (Bash: ATK) × chain.
const BASH_MULT: float = 2.5
const BASH_STALL: float = 0.25  ## Seconds a Bash orb stuns the foe's clock.
const SMITE_MULT: float = 3.0
const POISON_HIT_MULT: float = 2.0
const POISON_PER_ORB: float = 1.0  ## Seconds of poison.
const FREEZE_MULT: float = 1.5
const FREEZE_STALL: float = 0.25
const CHARGE_MULT: float = 3.0  ## A charge orb stores this much of an attack orb's.


## A clear by member `m`: `kinds` is {tile kind: tiles of it}. A Knight's
## Bash match knocks the foe off balance; a Mecha's guard match adds a plate.
static func on_clear(m: PartyMember, kinds: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var big := Skills.BIG_CLEAR
	var role := m.hero.role
	if role == Classes.KNIGHT and kinds.get(StackBoard.Kind.SPECIAL, 0) >= big:
		out.append({"break_fill": 1})
	if role == Classes.MECHA and kinds.get(StackBoard.Kind.DEFENSE, 0) >= big:
		_stack(out, m.buffs, &"plating", "PLATING", PLATES_TIME, 1, Skills.MAX_STACKS)
	return out


## One orb of member `m`'s Defense or Special tile at chain step `chain`, cast
## `mult` times: the class's guard or signature.
static func on_orb(m: PartyMember, kind: int, chain: int) -> Array[Dictionary]:
	if kind == StackBoard.Kind.DEFENSE:
		return _guard_orb(m, chain)
	if kind == StackBoard.Kind.SPECIAL:
		return _signature_orb(m, chain)
	var out: Array[Dictionary] = []
	return out


## A Defense orb: the class's guard.
static func _guard_orb(m: PartyMember, chain: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match m.hero.role:
		Classes.KNIGHT:
			out.append_array(_ward(m, SHIELD_PER_ORB, SHIELD_CAP, chain, "SHIELD"))
		Classes.HEALER:
			out.append_array(_ward(m, BUBBLE_PER_ORB, BUBBLE_CAP, chain, "BUBBLE"))
		Classes.ROGUE:
			var cap := maxi(EVADE_CAP, m.buffs.stacks(&"dodge"))  # Never lowers a sure dodge.
			var n := m.buffs.add(&"dodge", cap, EVADE_TIME, EVADE_PER_ORB * chain)
			out.append({"say": "EVADE %d%%" % n})
		Classes.MAGE:
			out.append({"stall": STALL_PER_ORB})
	return out


## A Special orb: the class's signature.
static func _signature_orb(m: PartyMember, chain: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h := m.hero
	var kind := StackBoard.Kind.SPECIAL
	var spell := h.mag * chain
	match h.role:
		Classes.KNIGHT:
			out.append({"hit": roundi(h.atk * chain * BASH_MULT), "kind": kind})
			out.append({"stall": BASH_STALL})
		Classes.HEALER:
			out.append({"hit": roundi(spell * SMITE_MULT), "kind": kind})
		Classes.ROGUE:
			out.append({"hit": roundi(spell * POISON_HIT_MULT), "kind": kind})
			out.append({"poison": POISON_PER_ORB})
		Classes.MAGE:
			out.append({"hit": roundi(spell * FREEZE_MULT), "kind": kind})
			out.append({"stall": FREEZE_STALL})
		Classes.MECHA:
			out.append({"charge": roundi(m.charge_per_orb(chain) * CHARGE_MULT)})
	return out


## Adds `orbs` orbs' worth of Shield or Bubble (a share of max HP each) to
## member `m`, up to its cap.
static func _ward(
	m: PartyMember, per_orb: float, cap_share: float, orbs: int, word: String
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cap := roundi(m.hero.max_hp * cap_share)
	var add := maxi(1, roundi(m.hero.max_hp * per_orb * orbs))
	var now := m.buffs.add(&"ward", cap, WARD_TIME, add)
	out.append({"say": "%s %d" % [word, now]})
	return out


## Whether member `m` dodges the hit now landing (Evade). The dodge chance is
## spent either way.
static func dodges(m: PartyMember, dice: Dice) -> bool:
	var pct := m.buffs.stacks(&"dodge")
	if pct <= 0:
		return false
	m.buffs.remove(&"dodge")
	return _roll(dice, pct / 100.0)


## Spends member `m`'s Taunt, if it has one: whether it did. A spent Taunt
## takes the foe's next hit off the partner.
static func spend_taunt(m: PartyMember) -> bool:
	if not m.buffs.has(&"taunt"):
		return false
	m.buffs.remove(&"taunt")
	return true


## Whether a clear by member `m` fires its cannon once its orbs land: any
## chain step does.
static func fires_cannon(m: PartyMember, chain: int) -> bool:
	return m.uses_cannon() and chain >= 2


## Member `m` fires its cannon from chain step `chain`: all its Charge ×
## the chain's multiplier. Empties the Charge. Nothing under
## PartyMember.charge_to_fire (half a full Charge).
static func cannon(m: PartyMember, chain: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if m.charge <= 0 or m.charge < m.charge_to_fire():
		return out
	var shot := roundi(m.charge * Classes.cannon_mult(chain))
	m.charge = 0
	out.append({"burst": shot, "kind": StackBoard.Kind.ATTACK})
	out.append({"say": "CANNON!"})
	return out


## Member `m` swings: returns its damage. A Mage's is a bolt of MAG.
static func swing(m: PartyMember) -> int:
	return roundi(float(m.strike_stat()))


## How much of a hit of `amount` gets past member `m`'s Plating and its
## Shield or Bubble. Plates cut every hit while they last; the Shield or
## Bubble soaks HP and is used up.
static func absorb(m: PartyMember, amount: int) -> int:
	var plates := m.buffs.stacks(&"plating")
	var left := roundi(amount * (1.0 - Skills.PLATING_PER_STACK * plates))
	left -= m.buffs.consume(&"ward", left)
	return maxi(0, left)


## One poison tick from a caster with `mag`, at `stacks` Toxin stacks.
static func poison_tick(mag: int, stacks: int) -> int:
	return maxi(1, floori(mag / 4.0)) * maxi(1, stacks)


static func _stack(
	out: Array[Dictionary],
	b: Buffs,
	id: StringName,
	word: String,
	secs: float = Skills.BUFF_TIME,
	n: int = 1,
	cap: int = Skills.MAX_STACKS
) -> void:
	var now := b.add(id, cap, secs, n)
	out.append({"say": "%s ×%d" % [word, now]})


## True with chance `p` (0..1), from `dice`; with no dice (a test that doesn't
## care), never.
static func _roll(dice: Dice, p: float) -> bool:
	return dice != null and dice.roll() < p
