class_name Enemy
extends RefCounted
## One foe in the battle strip: its stats from Campaign data (scaled), its
## attack clock, status effects, Break gauge and drawing state. Battle runs it.

const BREAK_DEFAULT: int = 6

var kind: String
var name: String
var sprite: String  ## Its art's name (ClayCast).
var hover: float = 0.0
var hp: int
var max_hp: int
var dmg: int
var every: float
var weak: int
var garbage_every: int
var garbage_w: int
var exp_reward: int
var clock: float = 0.0
var attacks: int = 0
var frost: float = 0.0
var poison: float = 0.0
var poison_tick: float = 0.0
var break_pts: int = 0
var break_max: int = BREAK_DEFAULT
var stagger: float = 0.0
var broken: bool = false  ## The stagger is a full Break, not a counter's stun.
var knock: float = 0.0
var flash: float = 0.0
var struck: float = 0.0  ## Seconds left of showing the attack that just landed.
var x: float = 0.0  ## Set by Battle where it enters.
var boss: bool = false  ## Drawn large, with a big impact when it falls.
var target: int = 0  ## The party slot the next attack hits.
var poison_slot: int = 0  ## Whose MAG the poison ticks with.
var buffs := Buffs.new()  ## Chill and Toxin stacks on it.


## True when the coming attack is a heavy one that sends garbage.
func next_is_heavy() -> bool:
	return (attacks + 1) % garbage_every == 0


## A foe from enemy data (shaped like Campaign.ENEMIES), with its HP, damage
## and EXP scaled.
static func from_data(
	kind_id: String, d: Dictionary, hp_mult: float, dmg_mult: float, exp_mult: float
) -> Enemy:
	var e := Enemy.new()
	e.kind = kind_id
	e.name = d["name"]
	e.weak = d["weak"]
	e.sprite = d["sprite"]
	e.hover = d.get("hover", 0.0)
	e.max_hp = roundi(d["hp"] * hp_mult)
	e.hp = e.max_hp
	e.dmg = roundi(d["dmg"] * dmg_mult)
	e.every = d["every"] * Campaign.ATTACK_TIME_MULT
	e.garbage_every = d["garbage_every"]
	e.garbage_w = d["garbage_w"]
	e.exp_reward = roundi(d["exp"] * exp_mult)
	e.break_max = d.get("break", BREAK_DEFAULT)
	return e
