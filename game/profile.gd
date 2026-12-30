class_name Profile
extends RefCounted
## The player's lasting progress: the furthest stage cleared and the wins,
## and the classes those unlock (D-026). Pure rules plus a save file; the
## game records each clear and asks what is open.
##
## Unlocks, by the stage cleared (UNLOCK_STAGE): the Knight and the Healer
## from the start; the Mage by beating Ember Peak's boss (stage 4); the Rogue
## by beating the mid-boss (Campaign.midboss_stage); the Mecha by winning a
## run (the last stage). A profile from before D-026 keeps every class it had
## open (from_dict reads its old fields into best_stage).

## Class -> the stage whose clear opens it (0: open from the start). The
## Rogue's and the Mecha's follow the road (unlock_stage).
const UNLOCK_STAGE: Dictionary = {
	Classes.KNIGHT: 0,
	Classes.HEALER: 0,
	Classes.MAGE: 4,
	Classes.ROGUE: -1,  ## The mid-boss's stage.
	Classes.MECHA: -2,  ## The last stage.
}

## The furthest stage cleared, in any run.
var best_stage: int = 0
## Runs won.
var wins: int = 0


## The stage whose clear opens `role`, or 0 if it is open from the start.
static func unlock_stage(role: StringName) -> int:
	match UNLOCK_STAGE.get(role, 0):
		-1:
			return Campaign.midboss_stage()
		-2:
			return Campaign.stage_count()
	return UNLOCK_STAGE.get(role, 0)


func unlocked(role: StringName) -> bool:
	return Classes.is_playable(role) and best_stage >= unlock_stage(role)


## Unlocked and with content to play.
func playable(role: StringName) -> bool:
	return unlocked(role)


## How to unlock `role`, for its locked card.
static func unlock_text(role: StringName) -> String:
	var at := unlock_stage(role)
	if at <= 0:
		return ""
	if at == Campaign.stage_count():
		return "Win a run (clear all %d stages)." % at
	if at == Campaign.midboss_stage():
		return "Beat the mid-boss (stage %d)." % at
	var info := Campaign.stage_info(at)
	return "Beat %s's boss (stage %d)." % [info["area_name"], at]


## What a clear opened: class names, in roster order.
func newly_unlocked(before: Profile) -> PackedStringArray:
	var out: PackedStringArray = []
	for r in Classes.ROSTER:
		if unlocked(r) and not before.unlocked(r):
			out.append(Classes.display_name(r))
	return out


## Stage `n` cleared; the last stage is also a win.
func record_clear(n: int) -> void:
	best_stage = maxi(best_stage, n)
	if n >= Campaign.stage_count():
		wins += 1


func copy() -> Profile:
	return from_dict(to_dict())


func to_dict() -> Dictionary:
	return {"best_stage": best_stage, "wins": wins}


## Rebuilds from to_dict() data; anything missing or damaged counts as none.
## A profile from before D-026 (Normal wins, Dual wins, the mid-boss) keeps
## every class it had open, and its Dual wins (the runs of today's game;
## Normal's are not) become `wins`.
static func from_dict(d: Dictionary) -> Profile:
	var p := Profile.new()
	if typeof(d.get("best_stage")) == TYPE_INT:
		p.best_stage = clampi(d["best_stage"], 0, Campaign.stage_count())
	if typeof(d.get("wins")) == TYPE_INT:
		p.wins = maxi(0, d["wins"])
	elif typeof(d.get("dual_wins")) == TYPE_INT:
		p.wins = maxi(0, d["dual_wins"])
	p.best_stage = maxi(p.best_stage, _old_best_stage(d))
	return p


## The best_stage that keeps an old (pre-D-026) profile's classes open. Its
## Rogue (a Dual win, the mid-boss, or Normal wins as the Knight, Mage and
## Healer) always came with every other class, the Mecha included: the whole
## road. A Normal win alone opened the Mage: stage 4.
static func _old_best_stage(d: Dictionary) -> int:
	var raw: Variant = d.get("wins_by_class")
	var by_class: Dictionary = raw if raw is Dictionary else {}
	var won_with := func(role: String) -> bool:
		return typeof(by_class.get(role)) == TYPE_INT and by_class[role] > 0
	var dual_won: bool = typeof(d.get("dual_wins")) == TYPE_INT and d["dual_wins"] > 0
	var midboss: bool = typeof(d.get("dual_midboss")) == TYPE_BOOL and d["dual_midboss"]
	if dual_won or midboss or ["knight", "mage", "healer"].all(won_with):
		return Campaign.stage_count()
	if typeof(d.get("normal_wins")) == TYPE_INT and d["normal_wins"] > 0:
		return unlock_stage(Classes.MAGE)
	return 0


static func load_from(path: String) -> Profile:
	if not FileAccess.file_exists(path):
		return Profile.new()
	var f := FileAccess.open(path, FileAccess.READ)
	var data: Variant = f.get_var() if f != null else null
	return from_dict(data) if data is Dictionary else Profile.new()


func save_to(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_var(to_dict())
