class_name DualKit
extends RefCounted
## The Dual trees' rules (D-015): what each class's party-role skills do. The
## Knight tanks (Taunt, Intervene, Bastion; Shield Wall, Stalwart, Breakwater),
## the Healer sustains and buffs (Renew, Triage, Lifeline; Inspire, Sanctuary,
## Benediction), the Mage controls and bursts (Frostbind, Glacier, Deep Freeze;
## Ignite, Meteor, Cataclysm) and the Rogue weakens the foe (Vanish, Backstab,
## Assassinate; Expose, Cripple, Contagion) and the Mecha speeds its partner
## (Overdrive; its cannon's skills are in Cannon). D-020, D-023, D-025, D-026.
## Like Kit:
## pure, it changes buffs, the
## foe and Aggro and returns effects or numbers for Battle. With a party of
## one (the menu's backdrop, and tests) every rule is a no-op (1.0, the slot
## itself, no effects). Tests: tests/unit/test_dual_kit.gd.

## The Dual buffs in words: id -> [words, percent, true if per stack].
const BUFF_NOW: Dictionary = {
	&"shield_wall": ["hits -%d%%", (1.0 - Skills.SHIELD_WALL_MULT) * 100, false],
	&"renew": ["heals %d%% HP/s", Skills.RENEW_PER_STACK * 100, true],
	&"inspire": ["damage +%d%%", Skills.INSPIRE_PER_STACK * 100, true],
	&"surge": ["damage +%d%%", (Synergy.SURGE_MULT - 1.0) * 100, false],
	&"insight": ["EXP +%d%%", (Synergy.INSIGHT_MULT - 1.0) * 100, false],
	&"holy": ["hits -%d%%", (1.0 - Synergy.HOLY_MULT) * 100, false],
	&"opening": ["next strikes crit", 0.0, false],
	&"clarity": ["spells +%d%%", (Synergy.CLARITY_MULT - 1.0) * 100, false],
	&"overdrive": ["swings +%d%%", Skills.OVERDRIVE_PER_STACK * 100, true],
	&"arc": ["next cannon ×2", 0.0, false],
}


## A clear by the member in `slot`: `kinds` is {tile kind: tiles of it}. Sets
## off Taunt, Shield Wall, Renew, Inspire (Benediction's longer), Frostbind,
## Glacier, Deep Freeze, Meteor (Cataclysm's at ×2) and Vanish. `foe` may be null;
## `speed` is the game speed its clock runs at. Glacier's {spend_heavy} is
## carried out by Battle, as a counter is.
static func on_clear(
	party: Array[PartyMember],
	slot: int,
	kinds: Dictionary,
	chain: int,
	foe: Enemy,
	aggro: Aggro,
	speed: float = 1.0
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if party.size() < 2:
		return out
	var m := party[slot]
	var partner := party[1 - slot]
	var big := Skills.BIG_CLEAR
	var attacks: int = kinds.get(StackBoard.Kind.ATTACK, 0)
	var hearts: int = kinds.get(StackBoard.Kind.HEART, 0)
	var guards: int = kinds.get(StackBoard.Kind.DEFENSE, 0)
	var specials: int = kinds.get(StackBoard.Kind.SPECIAL, 0)
	if m.has(&"taunt") and guards >= big:
		m.buffs.add(&"taunt", 1, Skills.LONG_TIME)
		var lead := aggro.points[1 - slot] * (1.0 + Skills.TAUNT_LEAD)
		aggro.points[slot] = maxf(aggro.points[slot], lead)
		out.append({"say": "TAUNT"})
	if m.has(&"shield_wall") and specials >= big:
		for p in party:
			p.buffs.add(&"shield_wall", 1, Skills.BUFF_TIME)
		out.append({"say": "SHIELD WALL"})
	if m.has(&"renew") and hearts >= big:
		m.buffs.add(&"renew", Skills.MAX_STACKS, Skills.BUFF_TIME)
		var n := partner.buffs.add(&"renew", Skills.MAX_STACKS, Skills.BUFF_TIME)
		out.append({"say": "RENEW ×%d" % n})
	if m.has(&"inspire") and specials >= big:
		var blessed := m.has(&"benediction")
		var cap := Skills.BENEDICTION_CAP if blessed else Skills.MAX_STACKS
		var n := partner.buffs.add(
			&"inspire", cap, Skills.LONG_TIME if blessed else Skills.BUFF_TIME
		)
		out.append({"say": "INSPIRE ×%d" % n})
	if m.has(&"vanish") and guards >= big:
		aggro.points[slot] *= 0.5
		out.append({"say": "VANISH"})
	if m.has(&"overdrive") and specials >= big:
		var n := partner.buffs.add(&"overdrive", Skills.MAX_STACKS, Skills.BUFF_TIME)
		out.append({"say": "OVERDRIVE ×%d" % n})
	if foe != null:
		_mage_clear(out, m, attacks >= big, specials >= big, chain, foe, speed)
	return out


## The Mage's part of a clear by member `m`: Frostbind, Glacier, Deep Freeze
## and Meteor (at a ×2 chain with Cataclysm).
## `bolts` and `freezes` are true for a match of each.
static func _mage_clear(
	out: Array[Dictionary],
	m: PartyMember,
	bolts: bool,
	freezes: bool,
	chain: int,
	foe: Enemy,
	speed: float
) -> void:
	# Glacier first: the window the panel showed is the one before this
	# clear's own Frostbind stack.
	if m.has(&"glacier") and chain >= 2 and freezes and glacier_can_cancel(foe, speed):
		out.append({"spend_heavy": true, "say": "GLACIER!"})
	if m.has(&"frostbind") and freezes:
		var slowed := foe.buffs.add(&"frostbind", Skills.MAX_STACKS, Skills.BUFF_TIME)
		out.append({"say": "FROSTBIND ×%d" % slowed})
		if m.has(&"deep_freeze") and chain >= 2 and slowed >= Skills.MAX_STACKS:
			foe.buffs.remove(&"frostbind")  # Spent: the slow becomes a freeze.
			out.append({"stall": Skills.DEEP_FREEZE_STALL, "say": "DEEP FREEZE!"})
	var need := Skills.CATACLYSM_CHAIN if m.has(&"cataclysm") else Skills.METEOR_CHAIN
	if m.has(&"meteor") and chain >= need and bolts:
		out.append({"burst": m.hero.mag * Skills.METEOR_MULT, "kind": StackBoard.Kind.ATTACK})
		out.append({"say": "METEOR!"})


## How fast `foe`'s attack clock runs: slower by each Frostbind stack.
static func clock_rate(foe: Enemy) -> float:
	if foe == null:
		return 1.0
	return 1.0 - Skills.FROSTBIND_SLOW * foe.buffs.stacks(&"frostbind")


## The wall seconds `foe`'s clock takes to run `units` further at game
## `speed`: slowed while its Frostbind lasts, at full speed after.
static func wall_secs(foe: Enemy, units: float, speed: float) -> float:
	var rate := clock_rate(foe)
	if rate >= 1.0:
		return units / speed
	var left := foe.buffs.left(&"frostbind")
	var slowed := left * speed * rate  # Clock units run while it lasts.
	if units <= slowed:
		return units / (speed * rate)
	return left + (units - slowed) / speed


## The width of a heavy hit's garbage (`width`) on the board of the member in
## `slot`: Stalwart halves it, rounded up.
static func garbage_width(party: Array[PartyMember], slot: int, width: int) -> int:
	if party.size() < 2 or not party[slot].has(&"stalwart"):
		return width
	return ceili(width * Skills.STALWART_SHARE)


## Whether `foe`'s coming hit is a heavy one, not stalled by a stagger, in
## its last GLACIER_WINDOW seconds of wall time (as the panels count them:
## the foe's clock runs at `speed`, Frostbind included).
static func glacier_can_cancel(foe: Enemy, speed: float) -> bool:
	return (
		foe != null
		and foe.next_is_heavy()
		and foe.stagger <= 0.0
		and wall_secs(foe, foe.every - foe.clock, speed) <= Skills.GLACIER_WINDOW
	)


## The multiplier on damage from the member in `slot` (a strike, swing or,
## with `spell`, a spell): Inspire, Ignite on a stalled or staggered foe,
## Assassinate on a foe under ASSASSINATE_SHARE of its HP, Expose on a
## poisoned foe, and the synergies' Surge and Clarity.
static func damage_mult(party: Array[PartyMember], slot: int, foe: Enemy, spell: bool) -> float:
	if party.size() < 2:
		return 1.0
	var m := party[slot]
	var mult := 1.0 + Skills.INSPIRE_PER_STACK * m.buffs.stacks(&"inspire")
	mult *= Synergy.damage_mult(m, spell)
	if spell and m.has(&"ignite") and foe != null and (foe.frost > 0.0 or foe.stagger > 0.0):
		mult *= Skills.IGNITE_MULT
	if not spell and m.has(&"assassinate") and foe != null and _low(foe):
		mult *= Skills.ASSASSINATE_MULT
	if foe != null and foe.poison > 0.0 and _anyone_has(party, &"expose"):
		mult *= Skills.EXPOSE_MULT
	return mult


## Whether a strike by member `m` that didn't crit by itself crits anyway:
## by an Opening (the synergy; one is spent), or by Backstab (while the foe is
## after the partner). Rolls `dice` only when Backstab applies.
static func backstabs(m: PartyMember, partner_next: bool, dice: Dice) -> bool:
	if Synergy.spend_opening(m):
		return true
	return (
		m.has(&"backstab")
		and partner_next
		and dice != null
		and dice.roll() < Skills.BACKSTAB_CHANCE
	)


## The multiplier on the foe's hits on the member in `slot`: a Shield Wall,
## Cripple on a poisoned foe, and the synergy Holy Bulwark.
static func hit_mult(party: Array[PartyMember], foe: Enemy, slot: int = 0) -> float:
	if party.size() < 2:
		return 1.0
	var mult := Synergy.hit_mult(party[slot])
	if party[slot].buffs.has(&"shield_wall"):
		mult *= Skills.SHIELD_WALL_MULT
	if foe != null and foe.poison > 0.0 and _anyone_has(party, &"cripple"):
		mult *= Skills.CRIPPLE_MULT
	return mult


## A hit of `amount` is landing on the member in `slot`: with Intervene, the
## partner's Shield soaks it first. Returns what is left of it.
static func intervene(party: Array[PartyMember], slot: int, amount: int) -> int:
	if party.size() < 2 or not party[1 - slot].has(&"intervene"):
		return amount
	return amount - party[1 - slot].buffs.consume(&"ward", amount)


## Whom the heart orbs of the member in `slot` heal: with Triage, whichever
## living member has the smaller share of HP; else themselves.
static func heal_target(party: Array[PartyMember], slot: int) -> int:
	if party.size() < 2 or not party[slot].has(&"triage"):
		return slot
	var other := party[1 - slot].hero
	var me := party[slot].hero
	if other.hp > 0 and float(other.hp) / other.max_hp < float(me.hp) / me.max_hp:
		return 1 - slot
	return slot


## The multiplier on a heal by member `m` of a hero `to`: Triage's, under
## Hero.LOW_HP_SHARE.
static func heal_mult(m: PartyMember, to: Hero) -> float:
	return Skills.TRIAGE_MULT if m.has(&"triage") and to.is_low() else 1.0


## A Defense orb of the member in `slot`, `orbs` orbs' worth: with Sanctuary,
## the Healer's Bubble goes on the partner too. Returns the partner's words.
static func on_guard_orb(party: Array[PartyMember], slot: int, orbs: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if party.size() < 2 or not party[slot].has(&"sanctuary"):
		return out
	var p := party[1 - slot]
	# Only ever adds: a Knight's Shield may already be over the Bubble's cap.
	var cap := maxi(roundi(p.hero.max_hp * Kit.BUBBLE_CAP), p.buffs.stacks(&"ward"))
	var add := maxi(1, roundi(p.hero.max_hp * Kit.BUBBLE_PER_ORB * orbs))
	var now := p.buffs.add(&"ward", cap, Kit.WARD_TIME, add)
	out.append({"say": "SANCTUARY %d" % now})
	return out


## A Shield orb of the member in `slot`, `orbs` orbs' worth: with Bastion,
## while the foe's next hit is aimed at them (`aimed`), the Shield gets
## BASTION_MULT's extra share on top, up to the Shield's cap. Before Kit's own
## Shield, so its number counts both.
static func bastion(party: Array[PartyMember], slot: int, aimed: int, orbs: int) -> void:
	if party.size() < 2 or aimed != slot or not party[slot].has(&"bastion"):
		return
	var m := party[slot]
	var cap := maxi(roundi(m.hero.max_hp * Kit.SHIELD_CAP), m.buffs.stacks(&"ward"))
	var extra := m.hero.max_hp * Kit.SHIELD_PER_ORB * orbs * (Skills.BASTION_MULT - 1.0)
	m.buffs.add(&"ward", cap, Kit.WARD_TIME, maxi(1, roundi(extra)))


## A hit on the member in `slot` (`heavy` if a heavy one): with Breakwater,
## while their Shield Wall is up, BREAKWATER_BREAK Break for the foe.
static func breakwater(party: Array[PartyMember], slot: int, heavy: bool) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var m := party[slot]
	if party.size() > 1 and heavy and m.has(&"breakwater") and m.buffs.has(&"shield_wall"):
		out.append({"break_fill": Skills.BREAKWATER_BREAK, "say": "BREAKWATER"})
	return out


## The damage a hit of `dealt` may do to the member in `slot`: with a
## Lifeline in the party not yet spent this stage, a hit that would fell them
## leaves them at 1 HP (spending it). Battle heals them after.
static func lifeline(party: Array[PartyMember], slot: int, dealt: int) -> int:
	var by := slot_with(party, &"lifeline")
	var h := party[slot].hero
	if party.size() < 2 or by < 0 or party[by].lifeline_spent or dealt < h.hp:
		return dealt
	party[by].lifeline_spent = true
	return h.hp - 1


## A new foe `next` after `fallen` in the same stage: with Contagion, the
## poison on `fallen` passes on to it. True if it did.
static func contagion(party: Array[PartyMember], fallen: Enemy, next: Enemy) -> bool:
	if party.size() < 2 or fallen == null or fallen.poison <= 0.0:
		return false
	if not _anyone_has(party, &"contagion"):
		return false
	next.poison = fallen.poison
	next.poison_tick = Kit.POISON_TICK
	next.poison_slot = fallen.poison_slot
	return true


## Member `m`'s Renew over `secs`: the HP it heals now (whole points; the
## rest carries over).
static func renew_tick(m: PartyMember, secs: float) -> int:
	var n := m.buffs.stacks(&"renew")
	if n <= 0:
		m.renew_acc = 0.0
		return 0
	m.renew_acc += m.hero.max_hp * Skills.RENEW_PER_STACK * n * secs
	var whole := floori(m.renew_acc)
	m.renew_acc -= whole
	return whole


## What the Dual buff `id` at `n` stacks does now, in words for the panels,
## or "" for another buff.
static func buff_now(id: StringName, n: int) -> String:
	if not BUFF_NOW.has(id):
		return ""
	var row: Array = BUFF_NOW[id]
	var words: String = row[0]
	if not words.contains("%d"):
		return words
	var pct: float = row[1] * (n if row[2] else 1)
	return words % roundi(pct)


## The slot of the member who has skill `id`, or -1.
static func slot_with(party: Array[PartyMember], id: StringName) -> int:
	for i in party.size():
		if party[i].has(id):
			return i
	return -1


## True if `foe` is under ASSASSINATE_SHARE of its HP.
static func _low(foe: Enemy) -> bool:
	return foe.hp < foe.max_hp * Skills.ASSASSINATE_SHARE


static func _anyone_has(party: Array[PartyMember], id: StringName) -> bool:
	return slot_with(party, id) >= 0
