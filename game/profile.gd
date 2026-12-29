class_name Profile
extends RefCounted
## The player's lasting progress: wins in each mode and with each class, and
## what those unlock (classes and the dual mode). Pure rules plus a save
## file; the game records results and asks what is open.
##
## Unlocks: the Knight from the start; the Mage by beating Normal; the Healer
## by playing Dual or beating Normal twice; the Rogue by beating Dual Mode's
## mid-boss (D-025; a Dual win from before it counts too), or Normal with the
## Knight, Mage and Healer; the Mecha once all four are open.
## Dual mode opens with the first Normal win.

var normal_wins: int = 0
## Classes id -> Normal wins with it.
var wins_by_class: Dictionary = {}
var dual_played: bool = false
var dual_wins: int = 0
## Dual Mode's mid-boss beaten (Campaign.midboss_stage).
var dual_midboss: bool = false


func dual_unlocked() -> bool:
	return normal_wins >= 1


func unlocked(role: StringName) -> bool:
	match role:
		Classes.KNIGHT:
			return true
		Classes.MAGE:
			return normal_wins >= 1
		Classes.HEALER:
			return dual_played or normal_wins >= 2
		Classes.ROGUE:
			var past_midboss := dual_midboss or dual_wins >= 1
			return past_midboss or _won_with([Classes.KNIGHT, Classes.MAGE, Classes.HEALER])
		Classes.MECHA:
			var others := Classes.ROSTER.filter(func(r: StringName) -> bool: return r != role)
			return others.all(func(r: StringName) -> bool: return unlocked(r))
	return false


## True if Normal has been won with every class in `roles`.
func _won_with(roles: Array[StringName]) -> bool:
	return roles.all(func(r: StringName) -> bool: return wins_by_class.get(r, 0) >= 1)


## Unlocked and with content to play.
func playable(role: StringName) -> bool:
	return unlocked(role) and Classes.is_playable(role)


## How to unlock `role`, for its locked card.
static func unlock_text(role: StringName) -> String:
	match role:
		Classes.MAGE:
			return "Beat Normal Mode once."
		Classes.HEALER:
			return "Play Dual Mode, or beat Normal Mode twice."
		Classes.ROGUE:
			return "Beat Dual Mode's mid-boss, or beat Normal Mode as the Knight, Mage and Healer."
		Classes.MECHA:
			return "Unlock every other class."
	return ""


static func dual_unlock_text() -> String:
	return "Beat Normal Mode once to unlock this mode."


## What a run's win opened: class names, and "Dual Mode", in that order.
func newly_unlocked(before: Profile) -> PackedStringArray:
	var out: PackedStringArray = []
	for r in Classes.ROSTER:
		if unlocked(r) and not before.unlocked(r):
			out.append(Classes.display_name(r))
	if dual_unlocked() and not before.dual_unlocked():
		out.append("Dual Mode")
	return out


## A Normal win with `role`.
func record_normal_win(role: StringName) -> void:
	normal_wins += 1
	wins_by_class[role] = wins_by_class.get(role, 0) + 1


func copy() -> Profile:
	return from_dict(to_dict())


func to_dict() -> Dictionary:
	var by_class := {}
	for r: StringName in wins_by_class:
		by_class[String(r)] = wins_by_class[r]
	return {
		"normal_wins": normal_wins,
		"wins_by_class": by_class,
		"dual_played": dual_played,
		"dual_wins": dual_wins,
		"dual_midboss": dual_midboss,
	}


## Rebuilds from to_dict() data; anything missing or damaged counts as none.
static func from_dict(d: Dictionary) -> Profile:
	var p := Profile.new()
	if typeof(d.get("normal_wins")) == TYPE_INT:
		p.normal_wins = maxi(0, d["normal_wins"])
	if typeof(d.get("dual_wins")) == TYPE_INT:
		p.dual_wins = maxi(0, d["dual_wins"])
	if typeof(d.get("dual_midboss")) == TYPE_BOOL:
		p.dual_midboss = d["dual_midboss"]
	if typeof(d.get("dual_played")) == TYPE_BOOL:
		p.dual_played = d["dual_played"]
	var by_class: Variant = d.get("wins_by_class", {})
	if by_class is Dictionary:
		for r: Variant in by_class:
			var n: Variant = by_class[r]
			var is_name := typeof(r) in [TYPE_STRING, TYPE_STRING_NAME]
			if is_name and Classes.is_playable(StringName(r)) and typeof(n) == TYPE_INT:
				p.wins_by_class[StringName(r)] = maxi(0, n)
	return p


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
