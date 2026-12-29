class_name FoeAim
extends RefCounted
## Where the foe's next hits go, read from a Battle: whom it aims at, how many
## hits until a member's, and each board's threat line. In a party the foe
## keeps hitting its target (the most aggro, Aggro) until that changes; a
## Taunt draws the next hit. Pure reads: Battle answers its threat,
## attacks_until and aimed_at from here.

## attacks_until for a party member the foe isn't after: not soon.
const NOT_DUE: int = 99


## The foe's next hit on the member in `slot`, for that board's threat line:
## active (a foe is fighting), frac (0..1 toward the hit), heavy, counterable
## (in the window now), staggered (stunned by a Break or a counter), broken (a
## Break), frozen, targeted (this member is hit next), party (its size) and
## in (wall-time seconds to that hit, not counting stagger or frost).
## For the next hit (and alone), frac is simply the attack clock's fill. A
## line due second (its partner's Taunt takes the next hit) fills to half,
## then empties when that hit lands, as every line does at a hit.
static func threat(b: Battle, slot: int) -> Dictionary:
	var t := {
		"active": false,
		"frac": 0.0,
		"heavy": false,
		"counterable": false,
		"staggered": false,
		"broken": false,
		"frozen": false,
		"targeted": false,
		"party": b.party.size(),
		"in": 0.0,
	}
	if b.enemy == null or b.phase != Battle.Phase.FIGHT:
		return t
	var e := b.enemy
	var k := attacks_until(b, slot)
	var wait := (e.every - e.clock) + (k - 1) * e.every
	t["active"] = true
	# Toward this member's hit: from empty right after a hit to full at it.
	t["frac"] = 0.0 if k == NOT_DUE else clampf(1.0 - wait / (k * e.every), 0.0, 1.0)
	t["in"] = DualKit.wall_secs(e, wait, b.speed)
	t["heavy"] = k != NOT_DUE and (e.attacks + k) % e.garbage_every == 0
	t["targeted"] = k == 1
	t["staggered"] = e.stagger > 0.0
	t["broken"] = e.broken
	t["frozen"] = e.frost > 0.0
	t["counterable"] = (
		k == 1 and t["heavy"] and not t["staggered"] and e.every - e.clock <= b.counter_window(slot)
	)
	return t


## How many attacks until the one that hits the member in `slot` (1: the
## next). In a party the other member is not due (NOT_DUE); a Taunt takes the
## next hit, and the target the one after.
static func attacks_until(b: Battle, slot: int) -> int:
	if b.party.size() == 1:
		return 1
	var first := aimed_at(b)
	if slot == first:
		return 1
	return 2 if slot == b.enemy.target else NOT_DUE


## The slot the foe's next hit lands on: its target, unless the partner has
## a Taunt up, which takes that hit (and its garbage) instead.
static func aimed_at(b: Battle) -> int:
	var e := b.enemy
	if e == null:
		return 0
	if b.party.size() > 1 and b.party[1 - e.target].buffs.has(&"taunt"):
		return 1 - e.target
	return e.target
