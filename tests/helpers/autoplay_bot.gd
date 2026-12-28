extends Node
## Test-only autoplay bot: the game's PartnerAI (board/partner_ai.gd) as a
## Node, so the balance sims can play a StackBoard through its public API like
## a player. Its blunders roll on the global rng, which the sims seed. Used by
## the tests in tests/slow/, the golden trace and the bench.

var board: StackBoard:
	set(value):
		board = value
		ai.board = value
var difficulty: int = PartnerAI.Difficulty.NORMAL:
	set(value):
		difficulty = value
		ai.difficulty = value as PartnerAI.Difficulty
var enabled: bool = false
var ai := PartnerAI.new()


## Forgets any plan; call when a new match starts.
func reset() -> void:
	ai.reset()


func _process(delta: float) -> void:
	if board == null:
		return
	if not enabled:
		board.raise_held = false
		return
	ai.step(delta)


func _column_heights(snap: Array[PackedInt32Array]) -> Array[int]:
	return PartnerAI.column_heights(snap)
