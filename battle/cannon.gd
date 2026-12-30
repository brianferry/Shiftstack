class_name Cannon
extends RefCounted
## The Mecha's cannon in a party (D-026): whose cannon a clear fires, and
## what a shot does with the Siege and Uplink skills (Shell Shock, Bombard,
## Payload; Relay, Sync Fire) and an Arc Charge. Pure, like Kit: it returns
## effect dicts for Battle, and a party of one gets Kit.cannon's shot alone.


## The cannon of the member in `slot` fires from chain step `chain` (`full`:
## the shot a full Charge fires by itself): Kit.cannon's shot, ×BOMBARD_MULT
## on a staggered foe with Bombard and ×Synergy.ARC_MULT with an Arc Charge
## (spent), then Shell Shock's Break, Payload's stall and Relay's swing. Empty
## with no Charge. A party of one gets Kit.cannon's alone.
static func shot(
	party: Array[PartyMember], slot: int, chain: int, foe: Enemy, full: bool = false
) -> Array[Dictionary]:
	var m := party[slot]
	var out := Kit.cannon(m, chain)
	if out.is_empty() or party.size() < 2:
		return out
	var mult := 1.0
	if m.has(&"bombard") and foe != null and foe.stagger > 0.0:
		mult *= Skills.BOMBARD_MULT
	if m.buffs.consume(&"arc") > 0:  # Spent only on a shot that fires.
		mult *= Synergy.ARC_MULT
	for fx in out:
		if fx.has("burst"):
			fx["burst"] = roundi(fx["burst"] * mult)
	if m.has(&"shell_shock"):
		out.append({"break_fill": chain, "say": "SHELL SHOCK"})
	if m.has(&"payload") and full:
		out.append({"stall": Skills.PAYLOAD_STALL, "say": "PAYLOAD"})
	if m.has(&"relay"):
		out.append({"relay": 1 - slot, "say": "RELAY"})
	return out


## Whose cannon a clear at chain step `chain` by the member in `slot` fires
## once its orbs land: their own (Kit.fires_cannon), or with Sync Fire a
## Mecha partner's on a chain of SYNC_FIRE_CHAIN or more; -1 for none.
static func gun(party: Array[PartyMember], slot: int, chain: int) -> int:
	if Kit.fires_cannon(party[slot], chain):
		return slot
	var partner := party[1 - slot] if party.size() > 1 else null
	if partner != null and partner.has(&"sync_fire") and chain >= Skills.SYNC_FIRE_CHAIN:
		return 1 - slot
	return -1
