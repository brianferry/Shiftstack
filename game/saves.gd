class_name Saves
extends RefCounted
## The game's save files, as pure static helpers: best progress, and the run
## in progress (a pair of heroes; D-026 left one mode). The profile saves
## itself (Profile.save_to). Tests point every path at user://test_* files.

## The run save's format: {version, mode, stage, score, heroes: [Hero dicts],
## tree}. `tree` (optional, false if missing) is true for a save made at a
## stage clear or in the skill tree after it: Continue offers the tree first.
## A save at a stage's start has it false, so a point left unspent there
## waits for the next clear.
const RUN_VERSION: int = 3
## The run's mode, as saved: every run is a pair (a "normal" save, from before
## D-026, is not loaded).
const DUAL: String = "dual"
const PARTY_SIZE: int = 2


## Best progress: {"stage": highest stage cleared, "score": best score}.
static func load_best(path: String) -> Dictionary:
	var best := {"stage": 0, "score": 0}
	if not FileAccess.file_exists(path):
		return best
	var f := FileAccess.open(path, FileAccess.READ)
	var data: Variant = f.get_var() if f != null else null
	if data is Dictionary:
		best.merge(data, true)
	return best


static func save_best(path: String, best: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_var(best)


## Saves the run so Continue resumes at the start of `stage`, through the
## skill tree first if `tree`.
static func save_run(
	path: String, stage: int, score: int, heroes: Array, tree: bool = false
) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	var dicts: Array = []
	for h: Hero in heroes:
		dicts.append(h.to_dict())
	(
		f
		. store_var(
			{
				"version": RUN_VERSION,
				"mode": DUAL,
				"stage": stage,
				"score": score,
				"heroes": dicts,
				"tree": tree,
			}
		)
	)


## The saved run as {stage, score, heroes: Array[Hero], tree}, or {} if there
## is none, it is damaged, or it is an old format or a one-hero run.
static func load_run(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	var data: Variant = f.get_var() if f != null else null
	if not data is Dictionary or not _readable(data):
		return {}
	var save: Dictionary = data
	var at: Variant = save.get("stage")
	var pts: Variant = save.get("score")
	var list: Variant = save.get("heroes")
	if typeof(at) != TYPE_INT or typeof(pts) != TYPE_INT or not list is Array:
		return {}
	if at < 1 or at > Campaign.stage_count() or (list as Array).size() != PARTY_SIZE:
		return {}
	var heroes: Array[Hero] = []
	for d: Variant in list:
		if not d is Dictionary:
			return {}
		heroes.append(Hero.from_dict(d, true))
	var tree: bool = save.get("tree", false) is bool and save.get("tree", false)
	return {"stage": at, "score": maxi(0, pts), "heroes": heroes, "tree": tree}


static func clear_run(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## True for the current format of a pair's run. A text "3" is damaged, not a
## version.
static func _readable(data: Dictionary) -> bool:
	return is_same(data.get("version"), RUN_VERSION) and data.get("mode") == DUAL
