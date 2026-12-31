class_name ClayCast
extends RefCounted
## The clay heroes and foes: which photographed pose to show, and how to draw
## it. Each has one sheet (assets/sprites/original/clay/cast), poses across,
## facing right on the top row and left on the bottom, both lit from the left.
## Choosing a pose is pure, so tests can check it; nothing here changes a
## fight.

enum Pose { REST, BREATHE, SETTLE, WINDUP, STRIKE, HURT, FALLEN }

const DIR := "res://assets/sprites/original/clay/cast/"
const HEROES: Array[String] = ["knight", "mage", "healer", "rogue", "mecha"]
## Poses change this many times a second, like stop-motion.
const POSE_RATE: float = 6.0
const IDLE: Array[Pose] = [
	Pose.REST, Pose.SETTLE, Pose.BREATHE, Pose.BREATHE, Pose.SETTLE, Pose.REST
]
## A pose's square is this many times as tall as the figure it was made for
## (16 px of the old sprites, times Battle's scales), and its feet are this far
## down it.
const SQUARE: float = 1.3
const FEET: float = 0.87
## Everyone stands this far into the ground's front edge.
const STAND: float = 12.0
## A foe holds its strike this many seconds after it lands.
const STRIKE_TIME: float = 0.3


static func path(id: String) -> String:
	return DIR + id + ".png"


static func sheet(id: String) -> Texture2D:
	return load(path(id))


## A member's pose: `lunge` is how much of its swing is left, 1 to 0.
static func hero_pose(hp: int, flash: float, lunge: float, time: float, still: bool) -> Pose:
	if hp <= 0:
		return Pose.FALLEN
	if lunge > 0.0:
		return Pose.WINDUP if lunge > 0.7 else Pose.STRIKE
	if flash > 0.0:
		return Pose.HURT
	return idle_pose(time, still)


## A foe's pose. `windup`: about to hit.
static func foe_pose(e: Enemy, windup: bool, time: float, still: bool) -> Pose:
	if e.hp <= 0 or e.stagger > 0.0:
		return Pose.HURT
	if e.frost > 0.0:
		return Pose.REST  # Frozen stiff.
	if e.struck > 0.0:
		return Pose.STRIKE
	if windup:
		return Pose.WINDUP
	if e.flash > 0.0:
		return Pose.HURT
	return idle_pose(time, still)


## Breathing in and out, held at rest when `still` (Reduce motion).
static func idle_pose(time: float, still: bool) -> Pose:
	if still:
		return Pose.REST
	return IDLE[int(time * POSE_RATE) % IDLE.size()]


## The part of sheet `tex` showing `pose`.
static func region(tex: Texture2D, pose: Pose, left: bool) -> Rect2:
	var side := tex.get_height() / 2.0
	return Rect2(pose * side, side if left else 0.0, side, side)


## Draws `pose` for a figure `height` px tall, standing at `feet`.
static func draw(
	ci: CanvasItem,
	tex: Texture2D,
	pose: Pose,
	left: bool,
	feet: Vector2,
	height: float,
	tint: Color = Color.WHITE
) -> void:
	var side := Vector2.ONE * height * SQUARE
	var at := feet - Vector2(side.x / 2.0, side.y * FEET)
	ci.draw_texture_rect_region(tex, Rect2(at, side), region(tex, pose, left), tint)
