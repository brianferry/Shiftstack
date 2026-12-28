class_name Kit
extends RefCounted
## What each class's tiles and skills do: on a clear, on each orb of its
## Defense and Special tiles, on a counter, a swing, a hit taken. Each rule
## changes the member's or the foe's buffs and returns effects for Battle to
## carry out and show. Pure: no scene, so every rule has a unit test
## (tests/unit/test_kit.gd). Chance rules take Battle's seeded Dice.
##
## Effects: {say: text} pops a word over the member; {burst: amount, kind}
## hits the foe at once; {hit: amount, kind} is a spell or Bash hit (Battle
## adds the foe's weakness); {break_fill: points} fills its Break gauge;
## {cast: kind, mult} multiplies this clear's orbs of that kind; {strike:
## amount} is an attack hit (crits apply); {stall: s} stops the foe's attack
## clock; {poison: s} poisons it; {charge: amount} charges the cannon.
##
## The Mecha's cannon is in cannon(): Battle fires it when a chain's orbs
## have all landed, and by itself when the Charge is full.

const POISON_TIME: float = 6.0  ## Toxin stacks last as long as poison can.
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


## A clear by member `m`: `kinds` is {tile kind: tiles of it}, `chain` the
## chain step (1 for a plain clear). `foe` may be null (nothing to fight).
static func on_clear(
	m: PartyMember, kinds: Dictionary, chain: int, foe: Enemy, dice: Dice = null
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var attacks: int = kinds.get(StackBoard.Kind.ATTACK, 0)
	var guards: int = kinds.get(StackBoard.Kind.DEFENSE, 0)
	var specials: int = kinds.get(StackBoard.Kind.SPECIAL, 0)
	_knight_clear(out, m, attacks, guards, specials)
	_mage_clear(out, m, specials, chain >= 2, foe)
	_healer_clear(out, m, attacks, dice)
	_rogue_clear(out, m, attacks, specials, chain, foe)
	_mecha_clear(out, m, guards, specials)
	return out


static func _knight_clear(
	out: Array[Dictionary], m: PartyMember, attacks: int, guards: int, specials: int
) -> void:
	var big := Skills.BIG_CLEAR
	var b := m.buffs
	if m.hero.role == Classes.KNIGHT and specials >= big:
		out.append({"break_fill": 1})  # Bash: each match knocks the foe off balance.
	if m.has(&"rage") and attacks >= big:
		_stack(out, b, &"rage", "RAGE", Skills.LONG_TIME)
	if m.has(&"fortify") and guards >= big:
		_stack(out, b, &"fortify", "FORTIFY", Skills.LONG_TIME)
	if m.has(&"taunt") and guards >= big:
		b.add(&"taunt", 1, Skills.LONG_TIME)
		out.append({"say": "TAUNT"})


static func _mage_clear(
	out: Array[Dictionary], m: PartyMember, specials: int, chained: bool, foe: Enemy
) -> void:
	var big := Skills.BIG_CLEAR
	var b := m.buffs
	if foe != null and m.has(&"shatter") and chained:
		if foe.buffs.stacks(&"chill") >= Skills.MAX_STACKS:
			foe.buffs.remove(&"chill")
			out.append({"burst": m.hero.mag * Skills.SHATTER_MULT, "kind": StackBoard.Kind.SPECIAL})
			out.append({"say": "SHATTER!"})
	if foe != null and m.has(&"chill") and specials >= big:
		var n := foe.buffs.add(&"chill", Skills.MAX_STACKS, Skills.BUFF_TIME)
		out.append({"say": "CHILL ×%d" % n})
	if m.has(&"echo") and chained:
		_stack(out, b, &"echo", "ECHO")
	# Overload reads the Echo this same clear may have just added.
	if m.has(&"overload") and b.stacks(&"echo") >= Skills.MAX_STACKS and specials >= big:
		out.append({"cast": StackBoard.Kind.SPECIAL, "mult": Skills.OVERLOAD_MULT})
		out.append({"say": "OVERLOAD!"})


static func _healer_clear(out: Array[Dictionary], m: PartyMember, attacks: int, dice: Dice) -> void:
	var big := Skills.BIG_CLEAR
	if m.has(&"zeal") and attacks >= big:
		m.buffs.add(&"zeal", 1, Skills.LONG_TIME)
		out.append({"say": "ZEAL"})
	if m.has(&"volley") and attacks >= big and _roll(dice, Skills.VOLLEY_CHANCE):
		var n := (
			Skills.VOLLEY_MIN
			if dice == null
			else dice.between(Skills.VOLLEY_MIN, Skills.VOLLEY_MAX)
		)
		out.append({"cast": StackBoard.Kind.ATTACK, "mult": n})
		out.append({"say": "VOLLEY ×%d" % n})


static func _rogue_clear(
	out: Array[Dictionary], m: PartyMember, attacks: int, specials: int, chain: int, foe: Enemy
) -> void:
	if m.has(&"haste") and attacks >= Skills.BIG_CLEAR:
		_stack(out, m.buffs, &"haste", "HASTE")
	if foe == null:
		return
	if m.has(&"rupture") and chain >= Skills.RUPTURE_CHAIN and foe.poison > 0.0:
		out.append({"burst": rupture_damage(m, foe), "kind": StackBoard.Kind.SPECIAL})
		out.append({"say": "RUPTURE!"})
		foe.poison = 0.0
		foe.buffs.remove(&"toxin")
	elif m.has(&"toxin") and specials > 0:
		var add := Skills.TOXIN_BIG if specials >= Skills.TOXIN_BONUS_CLEAR else 1
		var n := foe.buffs.add(&"toxin", Skills.MAX_STACKS, POISON_TIME, add)
		out.append({"say": "TOXIN ×%d" % n})


## Plating is the Mecha's guard: a plate a match.
static func _mecha_clear(
	out: Array[Dictionary], m: PartyMember, guards: int, specials: int
) -> void:
	var big := Skills.BIG_CLEAR
	var b := m.buffs
	if m.hero.role == Classes.MECHA and guards >= big:
		var bulwark := m.has(&"bulwark")
		var cap := Skills.BULWARK_CAP if bulwark else Skills.MAX_STACKS
		_stack(
			out, b, &"plating", "PLATING", Skills.BULWARK_TIME if bulwark else PLATES_TIME, 1, cap
		)
	if m.has(&"lock_on") and specials >= big:
		_stack(out, b, &"lock", "LOCK")


## One orb of member `m`'s Defense or Special tile at chain step `chain`, cast
## `mult` times: the class's guard or signature. `partner_next` is true when
## the foe's next hit is aimed at the partner (Frostbind).
static func on_orb(
	m: PartyMember, kind: int, chain: int, mult: int = 1, partner_next: bool = false
) -> Array[Dictionary]:
	var stall := Skills.FROSTBIND_MULT if m.has(&"frostbind") and partner_next else 1.0
	if kind == StackBoard.Kind.DEFENSE:
		return _guard_orb(m, chain, mult, stall)
	if kind == StackBoard.Kind.SPECIAL:
		return _signature_orb(m, chain, mult, stall)
	var out: Array[Dictionary] = []
	return out


## A Defense orb: the class's guard. `stall` scales the Mage's Potion.
static func _guard_orb(m: PartyMember, chain: int, mult: int, stall: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match m.hero.role:
		Classes.KNIGHT:
			out.append_array(_ward(m, SHIELD_PER_ORB, SHIELD_CAP, chain * mult, "SHIELD"))
		Classes.HEALER:
			out.append_array(_ward(m, BUBBLE_PER_ORB, BUBBLE_CAP, chain * mult, "BUBBLE"))
		Classes.ROGUE:
			var n := m.buffs.add(&"dodge", EVADE_CAP, EVADE_TIME, EVADE_PER_ORB * chain * mult)
			out.append({"say": "EVADE %d%%" % n})
		Classes.MAGE:
			out.append({"stall": STALL_PER_ORB * mult * stall})
		Classes.MECHA:
			if m.has(&"reactor"):
				out.append({"charge": m.charge_per_orb(chain) * mult})
	return out


## A Special orb: the class's signature. `stall` scales the Mage's Freeze.
static func _signature_orb(
	m: PartyMember, chain: int, mult: int, stall: float
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var h := m.hero
	var kind := StackBoard.Kind.SPECIAL
	var spell := h.mag * chain * mult
	match h.role:
		Classes.KNIGHT:
			out.append({"hit": roundi(h.atk * chain * mult * BASH_MULT), "kind": kind})
			out.append({"stall": BASH_STALL * mult})
		Classes.HEALER:
			out.append({"hit": roundi(spell * SMITE_MULT), "kind": kind})
		Classes.ROGUE:
			out.append({"hit": roundi(spell * POISON_HIT_MULT), "kind": kind})
			out.append({"poison": POISON_PER_ORB * mult})
		Classes.MAGE:
			out.append({"hit": roundi(spell * FREEZE_MULT), "kind": kind})
			out.append({"stall": FREEZE_STALL * mult * stall})
		Classes.MECHA:
			out.append({"charge": roundi(m.charge_per_orb(chain) * mult * CHARGE_MULT)})
	return out


## Adds `orbs` orbs' worth of Shield or Bubble (a share of max HP each) to
## member `m`, up to its cap. With Overflow, what spills over hits the foe.
static func _ward(
	m: PartyMember, per_orb: float, cap_share: float, orbs: int, word: String
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var cap := roundi(m.hero.max_hp * cap_share)
	var add := maxi(1, roundi(m.hero.max_hp * per_orb * orbs))
	var before := m.buffs.stacks(&"ward")
	var now := m.buffs.add(&"ward", cap, WARD_TIME, add)
	var spill := add - (now - before)
	if spill > 0 and m.has(&"overflow"):
		out.append({"burst": roundi(spill * Skills.OVERFLOW_MULT), "kind": StackBoard.Kind.DEFENSE})
		out.append({"say": "OVERFLOW"})
	else:
		out.append({"say": "%s %d" % [word, now]})
	return out


## Whether an attack orb of member `m` strikes once more (Zeal).
static func zeal_procs(m: PartyMember, dice: Dice) -> bool:
	return m.buffs.has(&"zeal") and _roll(dice, Skills.ZEAL_CHANCE)


## Rage's multiplier on member `m`'s strikes and swings (1 with no Rage).
static func rage_mult(m: PartyMember) -> float:
	return 1.0 + Skills.RAGE_DAMAGE_PER_STACK * m.buffs.stacks(&"rage")


## The multiplier on one of member `m`'s strikes or swings: ×2 on a crit
## (Cleave: 50% while Rage is up), else 1.
static func crit_mult(m: PartyMember, dice: Dice) -> float:
	if not m.has(&"cleave") or not m.buffs.has(&"rage"):
		return 1.0
	return Skills.CRIT_MULT if _roll(dice, Skills.CLEAVE_CHANCE) else 1.0


## Whether member `m` dodges the hit now landing (Evade). The dodge chance is
## spent either way.
static func dodges(m: PartyMember, dice: Dice) -> bool:
	var pct := m.buffs.stacks(&"dodge")
	if pct <= 0:
		return false
	m.buffs.remove(&"dodge")
	return _roll(dice, pct / 100.0)


## How much of a hit of `amount` on member `m` goes back to the foe: Fortify
## (10% a stack) and, with a Bubble up, Reflect (half).
static func reflected(m: PartyMember, amount: int) -> int:
	var share := Skills.FORTIFY_PER_STACK * m.buffs.stacks(&"fortify")
	if m.has(&"reflect") and m.buffs.has(&"ward"):
		share += Skills.REFLECT_SHARE
	return roundi(amount * share)


## Member `m` healed: with Tower, Fortify's timer starts again.
static func on_heal(m: PartyMember) -> void:
	if m.has(&"tower") and m.buffs.has(&"fortify"):
		m.buffs.add(&"fortify", Skills.FORTIFY_CAP, Skills.LONG_TIME, 0)


## Spends member `m`'s Taunt, if it has one: whether it did. A spent Taunt
## takes the foe's next hit off the partner.
static func spend_taunt(m: PartyMember) -> bool:
	if not m.buffs.has(&"taunt"):
		return false
	m.buffs.remove(&"taunt")
	return true


## What member `m`'s heal of `amount` also gives the partner (Kinship).
static func kinship_heal(m: PartyMember, amount: int) -> int:
	return roundi(amount * Skills.KINSHIP_SHARE) if m.has(&"kinship") else 0


## Whether a clear of chain step `chain` by member `m` breaks a garbage slab
## on the partner's board (Sweep).
static func sweeps(m: PartyMember, chain: int) -> bool:
	return m.has(&"sweep") and chain >= 2


## Whether a clear by member `m` fires its cannon once its orbs land: any
## chain step does.
static func fires_cannon(m: PartyMember, chain: int) -> bool:
	return m.uses_cannon() and chain >= 2


## Member `m` fires its cannon from chain step `chain`: all its Charge ×
## the chain's multiplier, more with Lock stacks (spent), and with Barrage a
## half-size second shot on a long chain. Empties the Charge.
static func cannon(m: PartyMember, chain: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if m.charge <= 0:
		return out
	var lock := 1.0 + Skills.LOCK_PER_STACK * m.buffs.stacks(&"lock")
	var shot := roundi(m.charge * Classes.cannon_mult(chain) * lock)
	m.charge = 0
	m.buffs.remove(&"lock")
	out.append({"burst": shot, "kind": StackBoard.Kind.ATTACK})
	out.append({"say": "CANNON!"})
	if m.has(&"barrage") and chain >= Skills.BARRAGE_CHAIN:
		out.append({"burst": roundi(shot * Skills.BARRAGE_MULT), "kind": StackBoard.Kind.ATTACK})
		out.append({"say": "BARRAGE!"})
	return out


## Member `m` swings at `foe`: counts the swing (for Ambush's every-3rd) and
## returns its damage. A Mage's is a bolt of MAG. Cleave's crits (dice) apply.
static func swing(m: PartyMember, foe: Enemy, dice: Dice = null) -> int:
	m.swings += 1
	var dmg := float(m.strike_stat()) * rage_mult(m) * crit_mult(m, dice)
	if m.has(&"ambush") and foe != null:
		var opening := foe.stagger > 0.0 or foe.frost > 0.0
		var rhythm := (
			m.buffs.stacks(&"haste") >= Skills.MAX_STACKS and m.swings % Skills.AMBUSH_EVERY == 0
		)
		if opening or rhythm:
			dmg *= Skills.AMBUSH_MULT
	return roundi(dmg)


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


## Every poison tick still to come on `foe`, at once, ×1.5.
static func rupture_damage(m: PartyMember, foe: Enemy) -> int:
	var ticks := ceili(foe.poison / POISON_TICK)
	var tick := poison_tick(m.hero.mag, foe.buffs.stacks(&"toxin"))
	return maxi(1, roundi(ticks * tick * Skills.RUPTURE_MULT))


static func _stack(
	out: Array[Dictionary],
	b: Buffs,
	id: StringName,
	word: String,
	secs: float = Skills.BUFF_TIME,
	n: int = 1,
	cap: int = -1
) -> void:
	var now := b.add(id, cap if cap > 0 else Skills.cap(id), secs, n)
	out.append({"say": "%s ×%d" % [word, now]})


## True with chance `p` (0..1), from `dice`; with no dice (a test that doesn't
## care), never.
static func _roll(dice: Dice, p: float) -> bool:
	return dice != null and dice.roll() < p
