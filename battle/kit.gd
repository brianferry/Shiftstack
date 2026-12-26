class_name Kit
extends RefCounted
## What each class's skills do when something happens: a clear, a counter, a
## swing, a hit taken. Each rule changes the member's or the foe's buffs and
## returns effects for Battle to carry out and show. Pure: no scene, so every
## skill has a unit test (tests/unit/test_kit.gd).
##
## Effects: {say: text} pops a word over the member; {burst: amount, kind}
## hits the foe at once; {break_fill: points} fills its Break gauge; {cast:
## kind, mult} multiplies this clear's orbs of that kind; {strike: amount} is
## a sword hit (Fury applies).
##
## The Mecha's cannon is in cannon(): Battle fires it when a chain's orbs
## have all landed, and by itself when the Charge is full.

const POISON_TIME: float = 6.0  ## Toxin stacks last as long as poison can.


## A clear by member `m`: `kinds` is {tile kind: tiles of it}, `chain` the
## chain step (1 for a plain clear). `foe` may be null (nothing to fight).
static func on_clear(
	m: PartyMember, kinds: Dictionary, chain: int, foe: Enemy
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var swords: int = kinds.get(StackBoard.Kind.SWORD, 0)
	var hearts: int = kinds.get(StackBoard.Kind.HEART, 0)
	var frost: int = kinds.get(StackBoard.Kind.FROST, 0)
	var thorns: int = kinds.get(StackBoard.Kind.LEAF, 0)
	var big := Skills.BIG_CLEAR
	var chained := chain >= 2
	var b := m.buffs
	# Knight
	if m.has(&"fury") and swords >= big:
		var n := Skills.ONSLAUGHT_STACKS if m.has(&"onslaught") and chained else 1
		_stack(out, b, &"fury", "FURY", fury_time(m), n)
	if m.has(&"shield_up") and hearts >= big:
		b.add(&"guard", Skills.GUARD_STACKS, Skills.GUARD_TIME, Skills.GUARD_STACKS)
		out.append({"say": "GUARD"})
	# Mage
	if foe != null and m.has(&"shatter") and chained:
		if foe.buffs.stacks(&"chill") >= Skills.MAX_STACKS:
			foe.buffs.remove(&"chill")
			out.append({"burst": m.hero.mag * Skills.SHATTER_MULT, "kind": StackBoard.Kind.FROST})
			out.append({"say": "SHATTER!"})
	if foe != null and m.has(&"chill") and frost >= big:
		var n := foe.buffs.add(&"chill", Skills.MAX_STACKS, Skills.BUFF_TIME)
		out.append({"say": "CHILL ×%d" % n})
	if m.has(&"echo") and chained:
		_stack(out, b, &"echo", "ECHO")
	if m.has(&"overload") and b.stacks(&"echo") >= Skills.MAX_STACKS:
		var cast := false
		for kind: int in [StackBoard.Kind.FROST, StackBoard.Kind.LEAF]:
			if kinds.get(kind, 0) >= big:
				out.append({"cast": kind, "mult": Skills.OVERLOAD_MULT})
				cast = true
		if cast:
			out.append({"say": "OVERLOAD!"})
	# Healer
	if foe != null and m.has(&"judgment") and chained:
		if b.stacks(&"radiance") >= Skills.MAX_STACKS:
			b.remove(&"radiance")
			out.append({"burst": m.hero.mag * Skills.JUDGMENT_MULT, "kind": StackBoard.Kind.HEART})
			out.append({"break_fill": Skills.JUDGMENT_BREAK})
			out.append({"say": "JUDGMENT!"})
	if m.has(&"radiance") and hearts >= big:
		_stack(out, b, &"radiance", "RADIANCE")
	if m.has(&"aegis") and hearts >= big:
		var cap := roundi(m.hero.max_hp * Skills.AEGIS_CAP)
		b.add(&"aegis", cap, Skills.AEGIS_TIME, roundi(m.hero.max_hp * Skills.AEGIS_SHARE))
		out.append({"say": "AEGIS"})
	if m.has(&"renewal") and chained:
		_stack(out, b, &"regen", "REGEN")
	# Rogue
	if m.has(&"haste") and swords >= big:
		_stack(out, b, &"haste", "HASTE")
	if foe != null and m.has(&"rupture") and chain >= Skills.RUPTURE_CHAIN and foe.poison > 0.0:
		out.append({"burst": rupture_damage(m, foe), "kind": StackBoard.Kind.LEAF})
		out.append({"say": "RUPTURE!"})
		foe.poison = 0.0
		foe.buffs.remove(&"toxin")
	elif foe != null and m.has(&"toxin") and thorns > 0:
		var add := Skills.TOXIN_BIG if thorns >= Skills.TOXIN_BONUS_CLEAR else 1
		var n := foe.buffs.add(&"toxin", Skills.MAX_STACKS, POISON_TIME, add)
		out.append({"say": "TOXIN ×%d" % n})
	# Mecha
	if m.has(&"plating") and hearts >= big:
		_stack(out, b, &"plating", "PLATING")
	if m.has(&"lock_on") and thorns >= big:
		_stack(out, b, &"lock", "LOCK")
	# Team (Dual Mode)
	if m.has(&"cover") and hearts >= big:
		b.add(&"cover", 1, Skills.BUFF_TIME)
		out.append({"say": "COVER"})
	return out


## Whether member `m`'s Cover takes a heavy hit's garbage off its partner,
## spending it.
static func cover_partner(m: PartyMember) -> bool:
	if not m.buffs.has(&"cover"):
		return false
	m.buffs.remove(&"cover")
	return true


## How much longer member `m`'s frost stalls the foe: with Frostbind, more
## while the foe's next hit is aimed at the partner.
static func frost_mult(m: PartyMember, partner_next: bool) -> float:
	return Skills.FROSTBIND_MULT if m.has(&"frostbind") and partner_next else 1.0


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
	out.append({"burst": shot, "kind": StackBoard.Kind.SWORD})
	out.append({"say": "CANNON!"})
	if m.has(&"barrage") and chain >= Skills.BARRAGE_CHAIN:
		out.append({"burst": roundi(shot * Skills.BARRAGE_MULT), "kind": StackBoard.Kind.SWORD})
		out.append({"say": "BARRAGE!"})
	return out


## Member `m` countered a heavy hit.
static func on_counter(m: PartyMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if m.has(&"riposte"):
		out.append({"say": "RIPOSTE!"})
		out.append({"strike": m.hero.atk * Skills.RIPOSTE_MULT})
		_stack(out, m.buffs, &"fury", "FURY", fury_time(m))
	return out


## How long member `m`'s Fury stacks last: longer with Onslaught.
static func fury_time(m: PartyMember) -> float:
	return Skills.ONSLAUGHT_TIME if m.has(&"onslaught") else Skills.BUFF_TIME


## Damage of member `m`'s own attack on `foe`, counting it as a swing (for
## Ambush's every-3rd). A Mage's is a bolt of MAG; Fury doubles and more.
static func swing_damage(m: PartyMember, foe: Enemy) -> int:
	m.swings += 1
	var bolt: bool = Classes.info(m.hero.role)["bolt"]
	var dmg := float(m.hero.mag if bolt else m.hero.atk) * m.strike_mult()
	if m.has(&"ambush") and foe != null:
		var opening := foe.stagger > 0.0 or foe.frost > 0.0
		var rhythm := (
			m.buffs.stacks(&"haste") >= Skills.MAX_STACKS and m.swings % Skills.AMBUSH_EVERY == 0
		)
		if opening or rhythm:
			dmg *= Skills.AMBUSH_MULT
	return roundi(dmg)


## How much of a hit of `amount` gets past member `m`'s Plating, Guard and
## Aegis. Plates cut every hit while they last; Guard halves one hit per
## stack and Aegis soaks HP, both used up.
static func absorb(m: PartyMember, amount: int) -> int:
	var plates := m.buffs.stacks(&"plating")
	var left := roundi(amount * (1.0 - Skills.PLATING_PER_STACK * plates))
	if m.buffs.consume(&"guard") > 0:
		left = roundi(left * Skills.GUARD_MULT)
	left -= m.buffs.consume(&"aegis", left)
	return maxi(0, left)


## One poison tick from a caster with `mag`, at `stacks` Toxin stacks.
static func poison_tick(mag: int, stacks: int) -> int:
	return maxi(1, floori(mag / 4.0)) * maxi(1, stacks)


## Every poison tick still to come on `foe`, at once, ×1.5.
static func rupture_damage(m: PartyMember, foe: Enemy) -> int:
	var ticks := ceili(foe.poison / Battle.POISON_TICK)
	var tick := poison_tick(m.hero.mag, foe.buffs.stacks(&"toxin"))
	return maxi(1, roundi(ticks * tick * Skills.RUPTURE_MULT))


static func _stack(
	out: Array[Dictionary],
	b: Buffs,
	id: StringName,
	word: String,
	secs: float = Skills.BUFF_TIME,
	n: int = 1
) -> void:
	var now := b.add(id, Skills.MAX_STACKS, secs, n)
	out.append({"say": "%s ×%d" % [word, now]})
