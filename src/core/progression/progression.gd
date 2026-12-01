class_name Progression
extends RefCounted
## Level unlocks, completion records and stamps.

var content: Content
var levels: Dictionary = {}   # level_id -> {done: bool, stamps: int, best_moves: int}

func setup(c: Content) -> Progression:
	content = c
	return self

func is_done(level_id: String) -> bool:
	return levels.get(level_id, {}).get("done", false)

func stamps(level_id: String) -> int:
	return int(levels.get(level_id, {}).get("stamps", 0))

func is_unlocked(page_id: String, level_id: String) -> bool:
	var order: Array = content.level_order.get(page_id, [])
	var i := order.find(level_id)
	if i < 0:
		return false
	return i == 0 or is_done(order[i - 1])

func next_level(page_id: String) -> String:
	for id in content.level_order.get(page_id, []):
		if not is_done(id):
			return id
	return ""

func completed_count(page_id: String) -> int:
	var n := 0
	for id in content.level_order.get(page_id, []):
		if is_done(id):
			n += 1
	return n

## Records a completion. Returns {first_time: bool, new_stamps: int}.
func record(level_id: String, move_count: int, earned_stamps: int) -> Dictionary:
	var prev: Dictionary = levels.get(level_id, {})
	var first: bool = not prev.get("done", false)
	var old_stamps := int(prev.get("stamps", 0))
	var best := int(prev.get("best_moves", 0))
	if best == 0 or move_count < best:
		best = move_count
	var st: int = max(old_stamps, earned_stamps)
	levels[level_id] = {"done": true, "stamps": st, "best_moves": best}
	return {"first_time": first, "new_stamps": st - old_stamps}

func to_dict() -> Dictionary:
	return {"levels": levels.duplicate(true)}

func from_dict(d: Dictionary) -> void:
	levels = {}
	for k in d.get("levels", {}):
		var v: Dictionary = d.levels[k]
		levels[k] = {"done": bool(v.get("done", false)), "stamps": int(v.get("stamps", 0)), "best_moves": int(v.get("best_moves", 0))}
