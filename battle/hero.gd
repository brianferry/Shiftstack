class_name Hero
extends RefCounted
## A hero: class, stats, leveling and learned skills. Plain data plus rules,
## so it can be copied for a stage-start snapshot, saved, and tested without a
## scene. The base stats below are the Knight's; other classes scale them
## (Classes.stats).

const START_HP: int = 100
const START_ATK: int = 4
const START_MAG: int = 4
const LV_UP_HP: int = 20
const LV_UP_ATK: int = 2
const LV_UP_MAG: int = 2
const LV_UP_HEAL: float = 0.25  ## Fraction of max HP restored on level up.
## EXP to go from level L to L+1 is EXP_BASE + EXP_STEP * (L - 1).
const EXP_BASE: int = 8
const EXP_STEP: int = 4
const LEVELS_PER_POINT: int = 5  ## A skill point at every 5th level.
const LOW_HP_SHARE: float = 0.3  ## At or under this share of max HP, HP shows as low.

## The class (Classes id). Set it through create() so the stats match.
var role: StringName = Classes.KNIGHT
var lv: int = 1
var xp: int = 0
var hp: int = START_HP
var max_hp: int = START_HP
var atk: int = START_ATK
var mag: int = START_MAG
var skill_points: int = 0
## Learned skills: id (StringName) -> true. See Skills.
var skills: Dictionary = {}


## Total EXP needed to reach the next level: 8, 20, 36, 56, ...
func exp_to_next() -> int:
	return _total_for(lv)


## Total EXP at which the current level was reached.
func exp_prev() -> int:
	return _total_for(lv - 1)


## Adds EXP and applies any level ups. Returns how many levels were gained.
func add_exp(amount: int) -> int:
	xp += amount
	var gained := 0
	while xp >= exp_to_next():
		var before := Classes.stats(role, lv)
		lv += 1
		var after := Classes.stats(role, lv)
		max_hp += after["hp"] - before["hp"]
		atk += after["atk"] - before["atk"]
		mag += after["mag"] - before["mag"]
		heal(roundi(max_hp * LV_UP_HEAL))
		if lv % LEVELS_PER_POINT == 0:
			skill_points += 1
		gained += 1
	return gained


## Whether HP is low enough to show as low (red bars and text).
func is_low() -> bool:
	return hp <= max_hp * LOW_HP_SHARE


## Restores up to `amount` HP. Returns how much was actually restored.
func heal(amount: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + amount)
	return hp - before


## Removes HP, never below 0. Returns true if this knocked the hero out.
func take_damage(amount: int) -> bool:
	hp = maxi(0, hp - amount)
	return hp == 0


func has_skill(id: StringName) -> bool:
	return skills.has(id)


func copy() -> Hero:
	var h := from_dict(to_dict())
	h.hp = hp  # Exact, even at 0; from_dict clamps for damaged saves.
	return h


## Plain data for the run save.
func to_dict() -> Dictionary:
	var learned: Array[String] = []
	for id: StringName in skills:
		learned.append(String(id))
	return {
		"role": String(role),
		"lv": lv,
		"xp": xp,
		"hp": hp,
		"max_hp": max_hp,
		"atk": atk,
		"mag": mag,
		"skill_points": skill_points,
		"skills": learned,
	}


## Rebuilds a hero from to_dict() data. Fields that are missing or of the wrong
## type keep their defaults, an unknown class becomes the Knight, and skills
## that are unknown or another class's are dropped, so a damaged save gives a
## valid hero rather than an error. A skill the game no longer has (a class
## rework), or with `dual` true or false one of the other mode's trees, gives
## its point back; with `dual` null (a copy) both modes' skills are kept.
static func from_dict(d: Dictionary, dual: Variant = null) -> Hero:
	var h := Hero.new()
	var r: Variant = d.get("role", "")
	if typeof(r) in [TYPE_STRING, TYPE_STRING_NAME] and Classes.is_playable(StringName(r)):
		h.role = StringName(r)
	for key in ["lv", "xp", "hp", "max_hp", "atk", "mag", "skill_points"]:
		if typeof(d.get(key)) == TYPE_INT and int(d[key]) >= 0:
			h.set(key, d[key])
	h.lv = maxi(1, h.lv)
	h.max_hp = maxi(1, h.max_hp)
	h.hp = clampi(h.hp, 1, h.max_hp)
	var learned: Variant = d.get("skills", [])
	if learned is Array:
		for id: Variant in learned:
			if typeof(id) not in [TYPE_STRING, TYPE_STRING_NAME]:
				continue
			var wrong_mode: bool = dual is bool and Skills.is_dual(StringName(id)) != dual
			if Skills.belongs(h.role, id) and not wrong_mode:
				h.skills[StringName(id)] = true
			elif not Skills.SKILLS.has(id) or (wrong_mode and Skills.belongs(h.role, id)):
				h.skill_points += 1  # A removed or other-mode skill: its point comes back.
	return h


## A fresh level 1 hero of class `of_role`, at full HP.
static func create(of_role: StringName = Classes.KNIGHT) -> Hero:
	var h := Hero.new()
	h.role = of_role if Classes.is_playable(of_role) else Classes.KNIGHT
	var s := Classes.stats(h.role, 1)
	h.max_hp = s["hp"]
	h.hp = h.max_hp
	h.atk = s["atk"]
	h.mag = s["mag"]
	return h


## A fresh hero of class `of_role` raised to `level`, with that level's stats,
## at full HP.
static func at_level(level: int, of_role: StringName = Classes.KNIGHT) -> Hero:
	var h := create(of_role)
	h.add_exp(_total_for(level - 1))
	h.hp = h.max_hp
	return h


static func _total_for(level: int) -> int:
	return EXP_BASE * level + floori(EXP_STEP * level * (level - 1) / 2.0)
