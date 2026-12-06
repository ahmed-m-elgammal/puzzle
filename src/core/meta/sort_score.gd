class_name SortScore
extends RefCounted
## The endless-sorting leaderboard score. Pure arithmetic on data the level already carries.
##
## score = round(base * min_moves / moves),  base = objects * 100 + difficulty * 50
##
## Only a generated sorting puzzle counts, finished with no hint, no undo and no restart. Anything else is 0 and is
## never submitted. That closes the one real exploit: undo() restores a snapshot and rewinds `moves`, so a player
## could otherwise undo their way to a perfect move count.

const MAX_OBJECTS := 12
const MAX_DIFFICULTY := 4

static func base(objects: int, difficulty: int) -> int:
	return objects * 100 + difficulty * 50

## Returns the score to submit, or 0 when this run does not count.
static func compute(level: Dictionary, moves: int, stats: Dictionary = {}) -> int:
	if not bool(level.get("generated", false)):
		return 0
	var min_moves := int(level.get("min_moves", 0))
	if min_moves <= 0 or moves < min_moves:
		return 0
	var used := int(stats.get("hints", 0)) + int(stats.get("undos", 0)) + int(stats.get("restarts", 0))
	if used > 0:
		return 0
	var objects := (level.get("objects", []) as Array).size()
	if objects <= 0 or objects > MAX_OBJECTS:
		return 0
	var difficulty := clampi(int(level.get("difficulty", 1)), 1, MAX_DIFFICULTY)
	var top := base(objects, difficulty)
	var score := int(round(float(top) * float(min_moves) / float(moves)))
	return clampi(score, 1, top)
