class_name Battle
extends Node2D
## The strip under the board: the hero walks through a stage and fights one
## enemy at a time. The hero swings on a slow timer by itself; tiles cleared on
## the board fly down as orbs and add strikes, spells, healing and EXP when
## they land. Enemy attacks hurt the hero, and heavy ones send garbage.
##
## The party is usually the one hero. Dual Mode fights with two members, one
## per board, either side of the foe: `slot` says whose board a clear came
## from, and the foe attacks the members in turn. Each member's class and skills act
## through Kit; buffs run on wall time. Drawing is in BattleView.

## A heavy hit sends garbage to the board of the member it hit (`slot`).
signal garbage_attack(width: int, slot: int)
signal hero_defeated
signal hero_hurt(amount: int)
signal stage_cleared
## points: skill points this level-up earned (it may span several levels).
signal leveled_up(lv: int, points: int)
signal enemy_defeated(index: int)
## Emitted once per orb as it reaches the hero, with its tile kind.
signal orb_landed(kind: int)
## A chain or combo landed during a heavy hit's wind-up and stopped it.
signal countered
## A foe's Break gauge filled: it is staggered.
signal broke
## A Sweep (Team skill) breaks the lowest garbage slab on the board of the
## member in `slot`.
signal swept(slot: int)

enum Phase { WALK, FIGHT, DYING, DONE }

const WIDTH: float = 960.0
const HEIGHT: float = 190.0
const GROUND_Y: float = 150.0
const HERO_X: float = PartyMember.HERO_X
const ENEMY_X: float = 700.0
const ENEMY_ENTER_X: float = 1060.0
## Dual Mode's layout: the members either side, facing the foe in the middle.
const DUAL_X: Array[float] = [180.0, 780.0]
const DUAL_FOE_X: float = 480.0
const SPRITE_SCALE: float = 5.0
const SWORD_SCALE: float = 4.0
const BOSS_SCALE: float = 8.0

const HEAL_PER_TILE: int = 5
const EXP_PER_TILE: int = 2
const WEAKNESS_MULT: int = 2
## A heavy (garbage) hit does this much more than a normal one; countering it
## is worth it.
const HEAVY_EXTRA: float = 0.65
const WINDUP_TIME: float = 0.6
const WALK_TIME: float = 1.4
const DYING_TIME: float = 0.7
const ORB_FLIGHT: float = 0.55
const HIT_FLASH: float = 0.2
## Minimum time between hit flashes, so a burst of orbs can't strobe faster
## than 3 flashes a second.
const FLASH_COOLDOWN: float = 0.34
const LUNGE_TIME: float = 0.22
## Break and counter: a full gauge staggers the foe (no attacks, more damage
## taken). A heavy hit's wind-up is a window where a chain or combo stops it.
const STAGGER_TIME: float = 3.0
const STAGGER_MULT: float = 1.5
const COUNTER_WINDOW: float = 1.2
const COUNTER_STAGGER: float = 1.0
## Impact: hit-stop holds the whole battle (animation, orbs and every clock)
## for a beat while the board plays on; then the strip shakes and the foe is
## knocked back. Shake and knockback are only drawn; reduce motion turns them off.
const HITSTOP_SMALL: float = 0.07
const HITSTOP_BIG: float = 0.12
const SHAKE_SMALL: float = 5.0
const SHAKE_BIG: float = 10.0
const SHAKE_DECAY: float = 40.0  ## Pixels per second.
const KNOCKBACK: float = 26.0
## How far a foe leans toward the member its wind-up is aimed at.
const LEAN: float = 12.0

const SPRITES: Dictionary = {
	"hero": preload("res://assets/sprites/kenney_tiny_dungeon/hero_knight.png"),
	"sword": preload("res://assets/sprites/kenney_tiny_dungeon/sword.png"),
	"dagger": preload("res://assets/sprites/kenney_tiny_dungeon/dagger.png"),
	"healer": preload("res://assets/sprites/kenney_tiny_dungeon/healer.png"),
	"rogue": preload("res://assets/sprites/kenney_tiny_dungeon/rogue.png"),
	"mecha": preload("res://assets/sprites/original/mecha.png"),
	"slime": preload("res://assets/sprites/kenney_tiny_dungeon/slime.png"),
	"bat": preload("res://assets/sprites/kenney_tiny_dungeon/bat.png"),
	"cyclops": preload("res://assets/sprites/kenney_tiny_dungeon/cyclops.png"),
	"boss_demon": preload("res://assets/sprites/kenney_tiny_dungeon/boss_demon.png"),
	"boss_ghost": preload("res://assets/sprites/kenney_tiny_dungeon/boss_ghost.png"),
	"boss_mage": preload("res://assets/sprites/kenney_tiny_dungeon/boss_mage.png"),
	"rat": preload("res://assets/sprites/kenney_tiny_dungeon/rat.png"),
	"spider": preload("res://assets/sprites/kenney_tiny_dungeon/spider.png"),
	"armadillo": preload("res://assets/sprites/kenney_tiny_dungeon/armadillo.png"),
	"mimic": preload("res://assets/sprites/kenney_tiny_dungeon/mimic.png"),
	"fire_mage": preload("res://assets/sprites/kenney_tiny_dungeon/fire_mage.png"),
}

const HP_GOOD := Color("#5cd67a")
const HP_LOW := Color("#ff5b5b")
const FLOAT_SIZE: int = 20
## How far a float rises as it fades (BattleView keeps it in the strip).
const FLOAT_RISE: float = 24.0
## Crit numbers float this far from the other damage numbers: lower
## left, clear of them and of the WEAK! tag.
const CRIT_FLOAT_SHIFT := Vector2(-140, 60)
const FLOAT_MIN_SIZE: int = 16

## Slot 0 is the campaign's hero; the dual mode adds slot 1.
var party: Array[PartyMember] = [PartyMember.new(Hero.new())]
## The first member's hero (the only one outside the dual mode).
var hero: Hero:
	get:
		return party[0].hero
	set(value):
		party[0].hero = value
var enemy: Enemy = null
var stage: int = 1
var stage_name: String = Campaign.stage_info(1)["name"]  ## The stage's name, set as it begins.
var foe_index: int = 0
var phase: Phase = Phase.DONE
var active: bool = false
## Accessibility and difficulty settings, pushed down by the game.
var reduce_flashing: bool = false
var reduce_motion: bool = false
var damage_mult: float = 1.0  ## Scales damage the hero takes.
## Game speed (Campaign.GAME_SPEED): orbs, the foe's clocks, walking and dying
## run this many times faster. The heroes' swings, buffs and text don't.
var speed: float = 1.0
## The last few events (clears and what they did, counters, Breaks), for the
## combat panel. Cleared at each stage start.
var events := CombatFeed.new()
## Chance rules (crits, dodges, procs), seeded per stage by start_stage.
var dice := Dice.new()
## Where the foe stands and walks in from. In Dual Mode it stands in the
## middle and fades in where it stands.
var enemy_home_x: float = ENEMY_X
var enemy_enter_x: float = ENEMY_ENTER_X
## The strip's width: WIDTH beside a landscape board, less on a portrait
## phone (set by the game with set_width). Every x in the strip scales with it.
var width: float = WIDTH
## Scales the stage's foes: {hp, dmg, every}. Dual Mode's are
## Campaign.DUAL's, pushed down by the game.
var foe_mult: Dictionary = {"hp": 1.0, "dmg": 1.0, "every": 1.0}

# BattleView, Battle's drawing half, reads these underscored fields.
var _phase_t: float = 0.0
var _walk: float = 0.0
var _enemy_flash_ready: float = 0.0
## True after the last foe falls, until the orbs still in flight have landed.
var _clearing: bool = false
var _hitstop: float = 0.0
var _shake: float = 0.0
var _time: float = 0.0
## Cannon shots waiting on their clear's orbs: feed entry id -> {left (orbs
## still flying), slot, chain}.
var _volleys: Dictionary = {}
## Orbs in flight: {kind, chain, slot, p0, p1, p2, delay, t}
var _orbs: Array[Dictionary] = []
## Floating text: {text, pos, t, color, key, n}
var _floats: Array[Dictionary] = []
## Short-lived bursts: {pos, t, color, r}
var _fx: Array[Dictionary] = []


func _process(delta: float) -> void:
	if _hitstop <= 0.0:
		_time += delta  # Hit-stop holds every animation in its pose.
	if active:
		step(delta)
	else:
		_settle_impact(delta)  # A stage that ends mid-shake still settles.
	queue_redraw()


# --- Public ----------------------------------------------------------------


## Starts stage n (1-based) with the given hero, and in Dual Mode its
## `partner` on the right. Heroes are used live; each looks like its class.
func start_stage(n: int, new_hero: Hero, partner: Hero = null, seed_value: int = 0) -> void:
	dice.rng.seed = seed_value
	party = [PartyMember.new(new_hero)]
	party[0].x = _sx(HERO_X)
	enemy_home_x = _sx(ENEMY_X)
	enemy_enter_x = _sx(ENEMY_ENTER_X)
	if partner != null:
		party.append(PartyMember.new(partner))
		for i in party.size():
			party[i].x = _sx(DUAL_X[i])
			party[i].facing = 1.0 if i == 0 else -1.0
			party[i].label = Classes.display_name(party[i].hero.role).to_upper()
		enemy_home_x = _sx(DUAL_FOE_X)
		enemy_enter_x = _sx(DUAL_FOE_X)
	_begin(n)


## Sets the strip's width, moving everyone in it along (the phone turned).
func set_width(w: float) -> void:
	var r := w / width
	for m in party:
		m.x *= r
	enemy_home_x *= r
	enemy_enter_x *= r
	if enemy != null:
		enemy.x *= r
	width = w
	queue_redraw()


## An x laid out for the WIDTH strip, at the current width.
func _sx(x: float) -> float:
	return x * width / WIDTH


func _begin(n: int) -> void:
	stage = n
	stage_name = Campaign.stage_info(n)["name"]
	foe_index = 0
	_orbs.clear()
	_floats.clear()
	_fx.clear()
	events.clear()
	_volleys.clear()
	for i in party.size():
		var m := party[i]
		m.reset_for_stage()
		# Members swing out of step, so their hits don't land together.
		m.auto_t = m.swing_time() * (1.0 + 0.5 * i)
	_enemy_flash_ready = 0.0
	_hitstop = 0.0
	_shake = 0.0
	_clearing = false
	_spawn_enemy()


## Puts the strip in an idle state with no enemy, for the menu backdrop.
func show_idle(n: int = 1) -> void:
	start_stage(n, Hero.new())
	enemy = null
	phase = Phase.DONE
	active = false


## Sends cleared tiles to the member in `slot`. tiles: [{color, pos (global),
## delay}]. The member's skills react to the clear at once (Kit.on_clear);
## the orbs land later. Ignored once the last foe is gone.
func feed(tiles: Array, chain: int, slot: int = 0) -> void:
	if phase == Phase.DONE:
		return
	var kinds := {}
	for t: Dictionary in tiles:
		kinds[t["color"]] = kinds.get(t["color"], 0) + 1
	var foe := enemy if _enemy_targetable() else null
	var id := events.add("", kinds, chain, tiles.size(), slot)
	var casts := _apply_effects(Kit.on_clear(party[slot], kinds, chain, foe, dice), slot, id)
	if Kit.fires_cannon(party[slot], chain):
		_volleys[id] = {"left": tiles.size(), "slot": slot, "chain": chain}
	var target := _hero_center(slot)
	for t: Dictionary in tiles:
		var p0: Vector2 = t["pos"] - global_position
		var p1 := Vector2(lerpf(p0.x, target.x, 0.3) + randf_range(-80, 80), p0.y + 40.0)
		(
			_orbs
			. append(
				{
					"kind": t["color"],
					"chain": chain,
					"slot": slot,
					"mult": casts.get(t["color"], 1),
					"entry": id,
					"p0": p0,
					"p1": p1,
					"p2": target,
					"delay": float(t.get("delay", 0.0)),
					"t": 0.0,
				}
			)
		)


## A clear on the board of the member in `slot`, as it happens (its orbs land
## later). Chains and 4+ combos fill the foe's Break gauge, and stop a heavy
## hit in its wind-up if that hit is aimed at this member.
func on_clear(size: int, chain: int, slot: int = 0) -> void:
	# Sweep acts on the partner's board, not the foe: it works between foes too.
	if phase != Phase.DONE and party.size() > 1 and Kit.sweeps(party[slot], chain):
		swept.emit(1 - slot)
	if phase != Phase.FIGHT:
		return
	if chain >= 3:
		_impact(HITSTOP_SMALL, SHAKE_SMALL)
	var pts := Scoring.break_points(size, chain)
	if pts <= 0:
		return
	var e := enemy
	if threat(slot)["counterable"]:
		if slot != e.target:
			Kit.spend_taunt(party[slot])  # Countered the hit it taunted: the Taunt is spent.
		e.clock = 0.0
		e.attacks += 1  # The heavy hit is spent.
		_advance_target(e)
		e.stagger = maxf(e.stagger, COUNTER_STAGGER)
		e.knock = KNOCKBACK
		_impact(HITSTOP_SMALL, SHAKE_SMALL)
		_shout("COUNTER!", Color("#ffe066"))
		countered.emit()
		events.add("COUNTER!", {}, 1, 0, slot)
	_fill_break(pts)


## Adds points to the foe's Break gauge; a full gauge staggers it.
func _fill_break(pts: int) -> void:
	var e := enemy
	if e == null or e.broken or phase != Phase.FIGHT:
		return  # A Break that is running refills only after it.
	e.break_pts += pts
	if e.break_pts >= e.break_max:
		e.break_pts = 0
		e.broken = true
		e.stagger = STAGGER_TIME
		e.clock = 0.0
		e.knock = KNOCKBACK
		_impact(HITSTOP_BIG, SHAKE_BIG)
		_shout("BREAK!", Color("#9fd8ff"))
		events.add("BREAK! Foe staggered")
		broke.emit()


## Seconds before a heavy hit lands in which a chain or combo from the member
## in `slot` counters it.
func counter_window(_slot: int = 0) -> float:
	return COUNTER_WINDOW


## The foe's next hit on the member in `slot`, for that board's threat line:
## active (a foe is fighting), frac (0..1 toward the hit), heavy, counterable
## (in the window now), staggered (stunned by a Break or a counter), broken (a
## Break), frozen, targeted (this member is hit next), party (its size) and
## in (wall-time seconds to that hit, not counting stagger or frost).
## With a party of one, frac is simply the attack clock's fill.
func threat(slot: int = 0) -> Dictionary:
	var t := {
		"active": false,
		"frac": 0.0,
		"heavy": false,
		"counterable": false,
		"staggered": false,
		"broken": false,
		"frozen": false,
		"targeted": false,
		"party": party.size(),
		"in": 0.0,
	}
	if enemy == null or phase != Phase.FIGHT:
		return t
	var e := enemy
	var n := party.size()
	var k := attacks_until(slot)
	var wait := (e.every - e.clock) + (k - 1) * e.every
	t["active"] = true
	t["frac"] = clampf(1.0 - wait / (n * e.every), 0.0, 1.0)
	t["in"] = wait / speed
	t["heavy"] = (e.attacks + k) % e.garbage_every == 0
	t["targeted"] = k == 1
	t["staggered"] = e.stagger > 0.0
	t["broken"] = e.broken
	t["frozen"] = e.frost > 0.0
	t["counterable"] = (
		k == 1 and t["heavy"] and not t["staggered"] and e.every - e.clock <= counter_window(slot)
	)
	return t


## How many attacks until the one that hits the member in `slot` (1: the
## next). In a party, heavy hits take turns too (see _advance_target), and a
## Taunt takes the first hit aimed at the partner, as _update_fight does: one
## held on the taunter's own turn waits for the partner's.
func attacks_until(slot: int) -> int:
	var e := enemy
	var n := party.size()
	var target := e.target
	var taunt: Array[bool] = []
	for m: PartyMember in party:
		taunt.append(m.buffs.has(&"taunt"))
	for k in range(1, 2 * n + 2):
		var hit := target
		if n > 1 and taunt[1 - target]:
			hit = 1 - target
			taunt[hit] = false
		target = (target + 1) % n
		if _skips_after(e, e.attacks + k):
			target = (target + 1) % n
		if hit == slot:
			return k
	return 2 * n + 1


## The slot the foe's next hit lands on: its target, unless the partner has
## a Taunt up, which takes that hit (and its garbage) instead.
func aimed_at() -> int:
	var e := enemy
	if e == null:
		return 0
	if party.size() > 1 and party[1 - e.target].buffs.has(&"taunt"):
		return 1 - e.target
	return e.target


## How far the strip is shaking right now, in pixels (0 with reduce motion).
func shake_amount() -> float:
	return _shake


func orbs_in_flight() -> int:
	return _orbs.size()


func stage_info() -> Dictionary:
	return Campaign.stage_info(stage)


func foe_count() -> int:
	return (Campaign.STAGES[stage - 1]["foes"] as Array).size()


## Advances the battle by delta seconds. Called from _process, or by tests.
## The fight runs at `speed`; the heroes' swings, flashes and text don't.
func step(delta: float) -> void:
	_step_buffs(delta)  # Wall time, hit-stop included: "5 s" is 5 s.
	if _hitstop > 0.0:
		_settle_impact(delta)
		return  # Hit-stop: the whole strip holds for a beat (the board plays on).
	var sim := delta * speed
	_settle_impact(delta)
	_update_orbs(sim)
	for i in party.size():
		var m := party[i]
		m.flash = maxf(0.0, m.flash - delta)
		m.lunge = maxf(0.0, m.lunge - delta)
	_enemy_flash_ready = maxf(0.0, _enemy_flash_ready - delta)
	for f in _floats:
		f["t"] -= delta
	_floats = _floats.filter(func(f: Dictionary) -> bool: return f["t"] > 0.0)
	for f in _fx:
		f["t"] -= delta
	_fx = _fx.filter(func(f: Dictionary) -> bool: return f["t"] > 0.0)
	if enemy != null:
		enemy.flash = maxf(0.0, enemy.flash - delta)
		enemy.knock = maxf(0.0, enemy.knock - KNOCKBACK * 4.0 * delta)

	match phase:
		Phase.WALK:
			_phase_t += sim
			_walk += sim * 120.0
			enemy.x = lerpf(enemy_enter_x, enemy_home_x, clampf(_phase_t / WALK_TIME, 0.0, 1.0))
			if _phase_t >= WALK_TIME:
				phase = Phase.FIGHT
		Phase.FIGHT:
			_update_fight(sim, delta)
		Phase.DYING:
			_phase_t += sim
			if _phase_t >= DYING_TIME:
				foe_index += 1
				if foe_index >= foe_count():
					enemy = null
					phase = Phase.DONE
					_clearing = true
					_finish_clear()
				else:
					_spawn_enemy()
		Phase.DONE:
			_finish_clear()


# --- Simulation ------------------------------------------------------------


## Ends the stage once the last foe is gone and every orb has landed.
func _finish_clear() -> void:
	if _clearing and _orbs.is_empty():
		_clearing = false
		active = false
		stage_cleared.emit()


func _spawn_enemy() -> void:
	var info := Campaign.stage_info(stage)
	var kind: String = info["foes"][foe_index]
	var e := Enemy.from_data(
		kind,
		Campaign.ENEMIES[kind],
		Campaign.hp_scale(stage) * foe_mult["hp"],
		Campaign.dmg_scale(stage) * Campaign.DMG_MULT * foe_mult["dmg"],
		Campaign.exp_scale(stage)
	)
	e.every *= foe_mult["every"]
	e.x = enemy_enter_x
	e.boss = kind in Campaign.BOSS_KINDS
	if e.boss:
		e.name = info["boss"]
		e.weak = info["weak"]
		e.sprite = info["boss_sprite"]
		e.tint = info.get("boss_tint", Color.WHITE)
	enemy = e
	phase = Phase.WALK
	_phase_t = 0.0


## `delta` is fight time (sped up); `real` is wall time, for the swings.
func _update_fight(delta: float, real: float) -> void:
	if not _swing_party(real) or not _tick_poison(delta):
		return
	_tick_foe_clock(delta)
	if enemy.clock >= enemy.every:
		_foe_attack()


## Each member's own attack (or the Mecha's charge), as its timer comes up.
## False once the foe is down.
func _swing_party(real: float) -> bool:
	for i in party.size():
		var m := party[i]
		if m.uses_cannon():  # The Mecha makes no swings: its cannon charges.
			_charge_cannon(i, real)
		else:
			m.auto_t -= real
			if m.auto_t <= 0.0:
				m.auto_t += m.swing_time()
				m.lunge = LUNGE_TIME
				_hit_enemy(Kit.swing(m, enemy, dice), Color.WHITE)
		if phase != Phase.FIGHT:
			return false
	return true


## The foe's poison runs down and ticks. False once the foe is down.
func _tick_poison(delta: float) -> bool:
	var e := enemy
	if e.poison <= 0.0:
		return true
	e.poison -= delta
	e.poison_tick -= delta
	if e.poison_tick <= 0.0:
		e.poison_tick += Kit.POISON_TICK
		var caster := party[mini(e.poison_slot, party.size() - 1)].hero
		_hit_enemy(Kit.poison_tick(caster.mag, e.buffs.stacks(&"toxin")), Color("#9be36b"), false)
		if phase != Phase.FIGHT:
			return false
	if e.poison <= 0.0:
		e.buffs.remove(&"toxin")  # Toxin stacks end with the poison.
	return true


## A stagger, then a stall, hold the foe's attack clock; else it runs.
func _tick_foe_clock(delta: float) -> void:
	var e := enemy
	if e.stagger > 0.0:
		e.stagger = maxf(0.0, e.stagger - delta)
		e.broken = e.broken and e.stagger > 0.0
	elif e.frost > 0.0:
		e.frost -= delta
	else:
		e.clock += delta


## The foe's attack lands: on its target, or on a partner whose Taunt draws it.
func _foe_attack() -> void:
	var e := enemy
	e.clock = 0.0
	var heavy := e.next_is_heavy()
	var slot := aimed_at()
	var taunted := slot != e.target
	e.attacks += 1
	_advance_target(e)
	if taunted:
		Kit.spend_taunt(party[slot])
		_say("TAUNT!", slot)  # The hit (and its garbage) comes here instead.
		events.add("TAUNT! the hit came here", {}, 1, 0, slot)
	_hurt_hero(e.dmg + (floori(e.dmg * HEAVY_EXTRA) if heavy else 0), slot)
	if heavy and phase == Phase.FIGHT:  # Not if the hit's reflection killed the foe.
		events.add("HEAVY hit: garbage dropped", {}, 1, 0, slot)
		garbage_attack.emit(e.garbage_w, slot)


## Passes the foe's turn to the next member after attack number e.attacks.
## Heavy hits take turns as well: with an even garbage_every, plain turns
## would send every heavy hit (and its garbage) to the same board, so the
## turn after a heavy hit skips once.
func _advance_target(e: Enemy) -> void:
	var n := party.size()
	e.target = (e.target + 1) % n
	if _skips_after(e, e.attacks):
		e.target = (e.target + 1) % n


## True if attack number `nth` (from 1) is a heavy hit after which the turn
## skips a member (a party of two, even garbage_every).
func _skips_after(e: Enemy, nth: int) -> bool:
	return party.size() == 2 and e.garbage_every % 2 == 0 and nth % e.garbage_every == 0


func _update_orbs(delta: float) -> void:
	var landed: Array[Dictionary] = []
	for o in _orbs:
		if o["delay"] > 0.0:
			o["delay"] -= delta
			continue
		o["t"] += delta / ORB_FLIGHT
		if o["t"] >= 1.0:
			landed.append(o)
	for o in landed:
		_orbs.erase(o)
		_apply_orb(o["kind"], o["chain"], o.get("slot", 0), o.get("mult", 1), o.get("entry", 0))
		events.land(o.get("entry", 0))
		_land_volley(o.get("entry", 0))
		orb_landed.emit(o["kind"])


## One cleared tile's worth of effect, for the member in `slot`. `mult` > 1
## casts it that many times (Overload, Volley). What it did is credited to
## its clear's event `entry`. Attack, Heart and Star work alike for every
## class; Defense and Special are the class's own (Kit.on_orb).
func _apply_orb(kind: int, chain: int, slot: int = 0, mult: int = 1, entry: int = 0) -> void:
	var col: Color = StackBoard.PALETTE[kind]
	var m := party[slot]
	match kind:
		StackBoard.Kind.ATTACK:
			m.lunge = LUNGE_TIME
			if chain >= 2 and _enemy_targetable():
				_fx.append(
					{"pos": _enemy_center(), "t": 0.25, "color": col, "r": 40.0, "slash": true}
				)
			if chain >= 2 and _enemy_targetable() and not reduce_motion:
				enemy.knock = maxf(enemy.knock, KNOCKBACK * 0.5)
			var weak := _weakness(kind)
			var hits := mult + (1 if Kit.zeal_procs(m, dice) else 0)
			for i in hits:
				var amount := m.strike_stat() * chain * weak
				events.credit(entry, "dmg", _strike(amount, col, slot))
			if m.uses_cannon() and _enemy_targetable():  # Only orbs that hit charge it.
				events.credit(entry, "charge", m.add_charge(m.charge_per_orb(chain)))
		StackBoard.Kind.HEART:
			_apply_heart(m, chain, slot, entry)
		StackBoard.Kind.DEFENSE, StackBoard.Kind.SPECIAL:
			if kind == StackBoard.Kind.SPECIAL and not _enemy_targetable():
				return
			var next := enemy != null and party.size() > 1 and aimed_at() != slot
			_apply_effects(Kit.on_orb(m, kind, chain, mult, next), slot, entry)
		StackBoard.Kind.STAR:
			var xp := roundi(EXP_PER_TILE * chain * Campaign.exp_scale(stage))
			_gain_exp(xp, slot)
			events.credit(entry, "exp", xp)


## ×WEAKNESS_MULT if the foe is weak to tile `kind`, else 1.
func _weakness(kind: int) -> int:
	if not _enemy_targetable() or enemy.weak != kind:
		return 1
	_tag("WEAK!", StackBoard.PALETTE[kind].lightened(0.3))
	return WEAKNESS_MULT


## The Mecha's Charge builds by itself; full, the cannon fires on its own,
## unless a chain of this member's is still landing: that chain fires it all.
func _charge_cannon(slot: int, real: float) -> void:
	var m := party[slot]
	m.idle_charge(real)
	if m.charge < m.charge_cap() or not _enemy_targetable():
		return
	if _volleys.values().any(func(v: Dictionary) -> bool: return v["slot"] == slot):
		return
	_apply_effects(Kit.cannon(m, 1), slot, events.add("FULL CHARGE"))


## One of clear `entry`'s orbs landed: once they all have, its cannon shot
## (if any) fires.
func _land_volley(entry: int) -> void:
	if not _volleys.has(entry):
		return
	var v: Dictionary = _volleys[entry]
	v["left"] -= 1
	if v["left"] > 0:
		return
	_volleys.erase(entry)
	if _enemy_targetable():
		_apply_effects(Kit.cannon(party[v["slot"]], v["chain"]), v["slot"], entry)


## A heart orb heals; a Healer's heals more, and smites the foe instead when
## at full HP.
func _apply_heart(m: PartyMember, chain: int, slot: int, entry: int = 0) -> void:
	var col: Color = StackBoard.PALETTE[StackBoard.Kind.HEART]
	var h := m.hero
	var healer := h.role == Classes.HEALER
	if healer and h.hp >= h.max_hp and _enemy_targetable():
		events.credit(entry, "dmg", _hit_enemy(h.mag * chain, col))
	var heal := HEAL_PER_TILE * chain * (Classes.HEALER_HEAL_MULT if healer else 1.0)
	var healed := _heal_hero(roundi(heal), slot)
	events.credit(entry, "heal", healed)
	if healed > 0:
		Kit.on_heal(m)  # Tower: a heal that restores HP restarts Fortify.
	_fx.append({"pos": _hero_center(slot), "t": 0.3, "color": col, "r": 30.0})
	var share := Kit.kinship_heal(m, roundi(heal))
	if share > 0 and party.size() > 1 and party[1 - slot].hero.hp > 0:
		var got := _heal_hero(share, 1 - slot)
		events.credit(entry, "heal", got)
		if got > 0:
			Kit.on_heal(party[1 - slot])


## Carries out Kit effects for the member in `slot`, noting them on event
## `entry`; their words float as one line. Returns this clear's casts: {tile
## kind: multiplier} for its orbs.
func _apply_effects(effects: Array[Dictionary], slot: int, entry: int = 0) -> Dictionary:
	var casts := {}
	var words := PackedStringArray()
	for fx in effects:
		if fx.has("say"):
			words.append(fx["say"])
			events.tag(entry, fx["say"])
		if fx.has("burst"):
			var col: Color = StackBoard.PALETTE[fx["kind"]].lightened(0.3)
			events.credit(entry, "dmg", _hit_enemy(fx["burst"], col))
		if fx.has("hit") and _enemy_targetable():
			var kind: int = fx["kind"]
			var spell := party[slot].spell_mult(enemy.buffs)
			var dmg := roundi(fx["hit"] * _weakness(kind) * spell)
			events.credit(entry, "dmg", _hit_enemy(dmg, StackBoard.PALETTE[kind]))
		if fx.has("stall") and _enemy_targetable():
			enemy.frost = minf(Kit.FROST_MAX, enemy.frost + fx["stall"])
		if fx.has("poison") and _enemy_targetable():
			if enemy.poison <= 0.0:
				enemy.poison_tick = Kit.POISON_TICK
			enemy.poison_slot = slot
			enemy.poison = minf(Kit.POISON_MAX, enemy.poison + fx["poison"])
		if fx.has("charge") and _enemy_targetable():  # Only orbs that hit charge it.
			events.credit(entry, "charge", party[slot].add_charge(fx["charge"]))
		if fx.has("break_fill"):
			_fill_break(fx["break_fill"])
		if fx.has("cast"):
			casts[fx["cast"]] = fx["mult"]
	if not words.is_empty():
		_say(" · ".join(words), slot)
	return casts


## An attack orb's hit, harder with Rage; with Cleave it may crit, and its
## number then says so ("36 CRIT"). Returns the damage dealt.
func _strike(amount: int, color: Color, slot: int = 0) -> int:
	amount = roundi(amount * Kit.rage_mult(party[slot]))
	var mult := Kit.crit_mult(party[slot], dice)
	if mult <= 1.0:
		return _hit_enemy(amount, color)
	return _hit_enemy(roundi(amount * mult), color, true, "%d CRIT", "crit")


## Heals the member in `slot`. Returns the HP actually restored.
func _heal_hero(amount: int, slot: int = 0) -> int:
	var healed := party[slot].hero.heal(amount)
	if healed > 0:
		_float_text("+%d", healed, _hero_center(slot) + Vector2(0, -50), HP_GOOD, "heal%d" % slot)
	return healed


## Skill buffs on the party and the foe.
func _step_buffs(delta: float) -> void:
	for m in party:
		m.buffs.step(delta)
	if enemy != null:
		enemy.buffs.step(delta)


func _enemy_targetable() -> bool:
	return enemy != null and phase != Phase.DYING and phase != Phase.DONE


## Damages the foe (×STAGGER_MULT while staggered) and floats the number,
## `fmt` with merging `key`. Returns the damage dealt (0 if nothing to hit).
func _hit_enemy(
	amount: int, color: Color, burst: bool = true, fmt: String = "%d", key: String = "dmg"
) -> int:
	if not _enemy_targetable():
		return 0
	if enemy.stagger > 0.0:
		amount = roundi(amount * STAGGER_MULT)
	var dealt := mini(amount, enemy.hp)  # Overkill isn't damage dealt.
	enemy.hp = maxi(0, enemy.hp - amount)
	if _enemy_flash_ready <= 0.0 and not reduce_flashing:
		enemy.flash = HIT_FLASH
		_enemy_flash_ready = FLASH_COOLDOWN
	var at := Vector2(enemy.x, GROUND_Y - 110)
	if key != "dmg":
		at += CRIT_FLOAT_SHIFT
	_float_text(fmt, amount, at, color, key, enemy.max_hp)
	if burst:
		_fx.append({"pos": _enemy_center(), "t": 0.25, "color": color, "r": 26.0})
	if enemy.hp <= 0:
		if enemy.boss:
			_impact(HITSTOP_BIG, SHAKE_BIG)
		phase = Phase.DYING
		_phase_t = 0.0
		enemy_defeated.emit(foe_index)
		for i in party.size():
			_gain_exp(enemy.exp_reward, i)
	return dealt


## A foe's hit on the member in `slot`: scaled by difficulty, maybe dodged
## (Evade), then softened by Plating and a Shield or Bubble (Kit.absorb).
## Fortify and Reflect send part of it back.
func _hurt_hero(amount: int, slot: int = 0) -> void:
	var m := party[slot]
	var h := m.hero
	var hit := maxi(1, roundi(amount * damage_mult))
	if Kit.dodges(m, dice):
		_say("EVADED", slot)
		events.add("Hit EVADED", {}, 1, 0, slot)
		return
	var back := Kit.reflected(m, hit)
	var dealt := Kit.absorb(m, hit)
	if back > 0:
		_hit_enemy(back, Color("#9fd8ff"))
	if dealt <= 0:
		_say("BLOCKED", slot)
		events.add("Hit BLOCKED", {}, 1, 0, slot)
		return
	var ko := h.take_damage(dealt)
	if m.flash <= 0.0 and not reduce_flashing:
		m.flash = HIT_FLASH
	_float_text("-%d", dealt, _hero_center(slot) + Vector2(0, -50), HP_LOW, "hurt%d" % slot)
	hero_hurt.emit(dealt)
	if ko:
		active = false
		phase = Phase.DONE
		hero_defeated.emit()


func _gain_exp(amount: int, slot: int = 0) -> void:
	var h := party[slot].hero
	_float_text(
		"+%d EXP",
		amount,
		_hero_center(slot) + Vector2(90 * party[slot].facing, -30),
		StackBoard.PALETTE[StackBoard.Kind.STAR].lightened(0.3),
		"exp%d" % slot
	)
	var points_before := h.skill_points
	var gained := h.add_exp(amount)
	if gained > 0:
		_say("LV UP!", slot)
		leveled_up.emit(h.lv, h.skill_points - points_before)


## Counts hit-stop down, then lets the shake die away.
func _settle_impact(delta: float) -> void:
	if _hitstop > 0.0:
		_hitstop = maxf(0.0, _hitstop - delta)
	else:
		_shake = maxf(0.0, _shake - SHAKE_DECAY * delta)


## A big moment: hold the strip's pose briefly, then shake it.
func _impact(hold: float, shake: float) -> void:
	_hitstop = maxf(_hitstop, hold)
	if not reduce_motion:
		_shake = maxf(_shake, shake)


## A big word over the foe, like "BREAK!".
func _shout(text: String, color: Color) -> void:
	var pos := Vector2(enemy_home_x, GROUND_Y - 150) if enemy == null else _enemy_center()
	for f in _floats:  # A second word from the same clear goes below the first.
		if f.get("shout", false) and f["t"] > 0.6:
			pos.y += 34.0
	_add_float(text, pos + Vector2(0, -70), 1.2, color, text, 30)["shout"] = true


## A short word near the foe, once per burst (e.g. "WEAK!").
func _tag(text: String, color: Color) -> void:
	for f in _floats:
		if f["key"] == text and f["t"] > 0.4:
			return
	var pos := _enemy_center() + Vector2(-70, -60)
	_add_float(text, pos, 0.9, color, text, 16)


## Skill words (and LV UP!) over the member in `slot`, like "RAGE ×2": one
## line, so words within 0.3 s of its first join it and later ones replace it.
func _say(text: String, slot: int) -> void:
	var key := "say%d" % slot
	for f in _floats:
		if f["key"] == key:
			if f["t"] > 0.7:  # The window runs from the first word: it doesn't slide.
				f["text"] = join_words(f["text"], text)
			else:
				f["text"] = text
				f["t"] = 1.0
			return
	_add_float(text, _hero_center(slot) + Vector2(0, -96), 1.0, Color("#ffe066"), key, 18)


## `line` with `text` joined on: a newer count of the same word ("SHIELD 24"
## after "SHIELD 12") takes the older one's place instead of repeating it.
static func join_words(line: String, text: String) -> String:
	var parts := line.split(" · ")
	for part in text.split(" · "):
		var word := part.get_slice(" ", 0)
		var at := -1
		for i in parts.size():
			if parts[i].get_slice(" ", 0) == word:
				at = i
		if at >= 0:
			parts[at] = part
		else:
			parts.append(part)
	return " · ".join(parts)


## Adds a floating number, merging into a recent one of the same key so a
## burst of orbs reads as one total.
## With `size_ref` (a foe's max HP) the number grows with its share of it.
func _float_text(
	fmt: String, amount: int, pos: Vector2, color: Color, key: String, size_ref: int = 0
) -> void:
	for f in _floats:
		if f["key"] == key and f["t"] > 0.75:
			f["n"] += amount
			f["text"] = fmt % f["n"]
			f["t"] = 1.0
			f["size"] = _float_size(f["n"], size_ref)
			return
	_add_float(fmt % amount, pos, 1.0, color, key, _float_size(amount, size_ref))["n"] = amount


## Adds floating text for `t` seconds and returns its entry (to add fields to).
func _add_float(
	text: String, pos: Vector2, t: float, color: Color, key: String, size: int = FLOAT_SIZE
) -> Dictionary:
	var f := {"text": text, "pos": pos, "t": t, "color": color, "key": key, "n": 0, "size": size}
	_floats.append(f)
	return f


## 16 px for a scratch up to 32 px for a third of the foe's HP or more.
static func _float_size(amount: int, size_ref: int) -> int:
	if size_ref <= 0:
		return FLOAT_SIZE
	return FLOAT_MIN_SIZE + roundi(16.0 * clampf(3.0 * amount / size_ref, 0.0, 1.0))


func _orb_point(o: Dictionary, t: float) -> Vector2:
	return (1 - t) * (1 - t) * o["p0"] + 2 * (1 - t) * t * o["p1"] + t * t * o["p2"]


func _hero_center(slot: int = 0) -> Vector2:
	return Vector2(party[slot].x, GROUND_Y - 40)


func _enemy_center() -> Vector2:
	var x := enemy.x if enemy != null else enemy_home_x
	var hover := enemy.hover if enemy != null else 0.0
	return Vector2(x, GROUND_Y - 40 - hover)


# --- Drawing ---------------------------------------------------------------


func _draw() -> void:
	BattleView.draw(self)
