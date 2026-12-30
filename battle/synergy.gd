class_name Synergy
extends RefCounted
## Dual Mode's synergies (D-017): when both heroes match the same kind of
## tile within WINDOW seconds, they resonate, by kind, and the pair's own
## combo may fire on top (one per class pair, COMBOS). Each pair of clears
## is used up by the resonance it makes. Pure: it changes buffs on the party
## and the foe, and returns effects for Battle to carry out, each with the
## "slot" it is for: {say}, {heal}, {break_fill}, {stall}, {poison},
## {shout: a combo's name}. Never used with a party of one.
## Tests: tests/unit/test_synergy.gd.

const WINDOW: float = 5.0  ## Seconds between the two heroes' clears.
const BUFF_TIME: float = 5.0
const SURGE_MULT: float = 1.25  ## Attack: both deal this much more damage.
const HEAL_SHARE: float = 0.05  ## Heart: both heal this share of max HP.
const WARD_SHARE: float = 0.05  ## Defense: a ward of this share of max HP.
const WARD_CAP: float = 0.3  ## ...up to this share, never lowering one.
const BREAK_CHUNK: int = 2  ## Special: Break points.
const INSIGHT_MULT: float = 1.5  ## Star: EXP from star orbs.
## The combos' numbers.
const HOLY_WARD: float = 0.1  ## Holy Bulwark: a Knight's Shield, of max HP.
const HOLY_MULT: float = 0.8  ## ...and the foe's hits on both.
const IRON_FROST_STALL: float = 1.0
const OPENING_CRITS: int = 3
const CLARITY_MULT: float = 1.5  ## The Mage's spells.
const SECOND_WIND_EVADE: int = 100
const CROSSFIRE_POISON: float = 1.0
## The Mecha's combos (D-026).
const IRON_WALL_TIME: float = 5.0  ## A plate each (Skills.PLATING_PER_STACK off hits).
const REPAIR_SHARE: float = 0.25  ## Of the Mecha's Charge cap.
const ARC_MULT: float = 2.0  ## The next cannon shot.
const SHRAPNEL_POISON: float = 2.0  ## Seconds of the Rogue's poison.

const KIND := StackBoard.Kind
## Each resonance's name, by tile kind.
const RESONANCE: Dictionary = {
	KIND.ATTACK: "SURGE",
	KIND.HEART: "MEND",
	KIND.DEFENSE: "GUARD",
	KIND.SPECIAL: "BREAKER",
	KIND.STAR: "INSIGHT",
}
## One combo per class pair: its name, the kinds that set it off, what else
## it needs (optional: a foe, or the foe's next hit on the Knight), and what
## it does (pair select shows it).
const COMBOS: Dictionary = {
	"healer+knight":
	{
		"name": "Holy Bulwark",
		"kinds": [KIND.DEFENSE, KIND.HEART],
		"text": "Shields or hearts together: the Knight gets a Shield, and both take 20% less",
	},
	"knight+mage":
	{
		"name": "Iron Frost",
		"kinds": [KIND.ATTACK],
		"needs": "knight_targeted",
		"text": "Attacks together while the foe is on the Knight: it stalls 1 s",
	},
	"knight+rogue":
	{
		"name": "Opening",
		"kinds": [KIND.ATTACK],
		"needs": "knight_targeted",
		"text": "Attacks together while the foe is on the Knight: the Rogue's next 3 strikes crit",
	},
	"healer+mage":
	{
		"name": "Clarity",
		"kinds": [KIND.HEART],
		"text": "Hearts together: the Mage's spells hit 50% harder for 5 s",
	},
	"healer+rogue":
	{
		"name": "Second Wind",
		"kinds": [KIND.HEART],
		"text": "Hearts together: the Rogue dodges the next hit for sure",
	},
	"knight+mecha":
	{
		"name": "Iron Wall",
		"kinds": [KIND.DEFENSE],
		"text": "Shields or plates together: both get a plate, hits 15% weaker for 5 s",
	},
	"healer+mecha":
	{
		"name": "Repair Cycle",
		"kinds": [KIND.HEART],
		"needs": "foe",
		"text": "Hearts together: the Mecha's Charge fills by a quarter",
	},
	"mage+mecha":
	{
		"name": "Arc Charge",
		"kinds": [KIND.SPECIAL],
		"text": "Freeze and charge together: the Mecha's next cannon shot is doubled",
	},
	"mecha+rogue":
	{
		"name": "Shrapnel",
		"kinds": [KIND.ATTACK],
		"needs": "foe",
		"text": "Attacks together: the foe is poisoned for 2 s",
	},
	"mage+rogue":
	{
		"name": "Crossfire",
		"kinds": [KIND.ATTACK, KIND.SPECIAL],
		"needs": "foe",
		"text": "Attacks or specials together: the foe gets Chill and poison",
	},
}

var clock: float = 0.0
var _last: Array[Dictionary] = [{}, {}]  ## Per slot: {kind: clock at its clear}.


## Forgets every clear (a new stage).
func reset() -> void:
	clock = 0.0
	_last = [{}, {}]


func step(delta: float) -> void:
	clock += delta


## A clear by the member in `slot` of `kinds` ({tile kind: tiles}). Returns
## the kinds that resonate: the partner cleared them within WINDOW. Those
## clears are used up; the others are remembered.
func on_clear(slot: int, kinds: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var other := _last[1 - slot]
	for kind: int in kinds:
		if other.has(kind) and clock - float(other[kind]) <= WINDOW:
			other.erase(kind)
			_last[slot].erase(kind)
			out.append(kind)
		else:
			_last[slot][kind] = clock
	return out


## A clear by the member in `slot` of `kinds`, in `party`, against `foe` (or
## null), the foe's next hit aimed at `aimed`: every resonance it makes and
## the pair's combo, once. The first effect, if any, is {feed: the line for
## the combat feed}; then each resonance's effects in turn.
func clear(
	slot: int, kinds: Dictionary, party: Array[PartyMember], foe: Enemy, aimed: int
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var resonant := on_clear(slot, kinds)
	if resonant.is_empty():
		return out
	var names := resonant.map(func(k: int) -> String: return RESONANCE[k])
	out.append({"feed": "%s! both matched" % " + ".join(names)})
	var fired := false  # A pair's combo fires once a clear.
	for kind in resonant:
		var effects := resonate(party, kind, foe, aimed, not fired)
		fired = fired or effects.any(func(fx: Dictionary) -> bool: return fx.has("shout"))
		out.append_array(effects)
	return out


## The combo of a pair of classes, or {} for none (the same class twice).
static func combo(a: StringName, b: StringName) -> Dictionary:
	var names := [String(a), String(b)]
	names.sort()
	return COMBOS.get("+".join(names), {})


## The resonance of tile `kind` for `party` (two members) against `foe` (may
## be null); `aimed` is whom the foe's next hit is for. Sets the buffs and
## returns the effects for Battle, the combo's included unless `with_combo`
## is false (it fired already for this clear).
static func resonate(
	party: Array[PartyMember], kind: int, foe: Enemy, aimed: int, with_combo: bool = true
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in party.size():
		var m := party[i]
		match kind:
			KIND.ATTACK:
				m.buffs.add(&"surge", 1, BUFF_TIME)
			KIND.HEART:
				out.append({"slot": i, "heal": maxi(1, roundi(m.hero.max_hp * HEAL_SHARE))})
			KIND.DEFENSE:
				ward(m, WARD_SHARE)
			KIND.STAR:
				m.buffs.add(&"insight", 1, BUFF_TIME)
		out.append({"slot": i, "say": RESONANCE[kind]})
	if kind == KIND.SPECIAL:
		out.append({"slot": 0, "break_fill": BREAK_CHUNK})
	if with_combo:
		out.append_array(_combo(party, kind, foe, aimed))
	return out


## Adds a ward of `share` of member `m`'s max HP, up to `cap_share` (or what
## it has, if more): it never lowers a ward.
static func ward(m: PartyMember, share: float, cap_share: float = WARD_CAP) -> int:
	var cap := maxi(roundi(m.hero.max_hp * cap_share), m.buffs.stacks(&"ward"))
	return m.buffs.add(&"ward", cap, Kit.WARD_TIME, maxi(1, roundi(m.hero.max_hp * share)))


static func _combo(
	party: Array[PartyMember], kind: int, foe: Enemy, aimed: int
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c := combo(party[0].hero.role, party[1].hero.role)
	if c.is_empty() or kind not in c["kinds"]:
		return out
	var needs: String = c.get("needs", "")
	if needs != "" and foe == null:
		return out
	if needs == "knight_targeted" and aimed != _slot_of(party, Classes.KNIGHT):
		return out
	out.append_array(_combo_effects(party, c["name"], foe))
	out.append({"slot": 0, "shout": String(c["name"]).to_upper() + "!"})
	return out


## What combo `name` does, once it is set off.
static func _combo_effects(
	party: Array[PartyMember], name: String, foe: Enemy
) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var rogue := _slot_of(party, Classes.ROGUE)
	var mage := _slot_of(party, Classes.MAGE)
	var mecha := _slot_of(party, Classes.MECHA)
	match name:
		"Holy Bulwark":
			ward(party[_slot_of(party, Classes.KNIGHT)], HOLY_WARD, Kit.SHIELD_CAP)
			for m in party:
				m.buffs.add(&"holy", 1, BUFF_TIME)
		"Iron Frost":
			out.append({"slot": mage, "stall": IRON_FROST_STALL})
		"Opening":
			party[rogue].buffs.add(&"opening", OPENING_CRITS, BUFF_TIME * 2, OPENING_CRITS)
		"Clarity":
			party[mage].buffs.add(&"clarity", 1, BUFF_TIME)
		"Second Wind":
			party[rogue].buffs.add(&"dodge", SECOND_WIND_EVADE, Kit.EVADE_TIME, SECOND_WIND_EVADE)
		"Crossfire":
			foe.buffs.add(&"chill", Skills.MAX_STACKS, Skills.BUFF_TIME)
			foe.buffs.add(&"toxin", Skills.MAX_STACKS, Kit.POISON_TIME)
			out.append({"slot": rogue, "poison": CROSSFIRE_POISON})
		"Iron Wall":
			for m in party:
				m.buffs.add(&"plating", maxi(1, m.buffs.stacks(&"plating")), IRON_WALL_TIME)
		"Repair Cycle":
			var gain := roundi(party[mecha].charge_cap() * REPAIR_SHARE)
			out.append({"slot": mecha, "charge": gain})
		"Arc Charge":
			party[mecha].buffs.add(&"arc", 1, BUFF_TIME * 2)
		"Shrapnel":
			out.append({"slot": rogue, "poison": SHRAPNEL_POISON})
	return out


static func _slot_of(party: Array[PartyMember], role: StringName) -> int:
	for i in party.size():
		if party[i].hero.role == role:
			return i
	return 0


## The multiplier on member `m`'s damage (`spell`: a spell's) from Surge and
## Clarity.
static func damage_mult(m: PartyMember, spell: bool) -> float:
	var mult := SURGE_MULT if m.buffs.has(&"surge") else 1.0
	if spell and m.buffs.has(&"clarity"):
		mult *= CLARITY_MULT
	return mult


## The multiplier on the foe's hits on member `m` (Holy Bulwark).
static func hit_mult(m: PartyMember) -> float:
	return HOLY_MULT if m.buffs.has(&"holy") else 1.0


## The multiplier on member `m`'s EXP from star orbs (Insight).
static func exp_mult(m: PartyMember) -> float:
	return INSIGHT_MULT if m.buffs.has(&"insight") else 1.0


## Spends one of member `m`'s Opening crits, if it has one: whether it did.
static func spend_opening(m: PartyMember) -> bool:
	return m.buffs.consume(&"opening") > 0
