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
	if content.jobs.has(level_id):
		return job_unlocked(level_id)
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

## Garden jobs unlock in order within their type.
func job_unlocked(job_id: String) -> bool:
	if content.jobs[job_id].get("place", "") != "":
		return true          # place jobs do not wait in the garden's queue
	var t: String = content.jobs[job_id].type
	var order: Array = content.job_order.get(t, [])
	var i := order.find(job_id)
	return i == 0 or (i > 0 and is_done(order[i - 1]))

## `places`: ids of open places. Jobs made for an open place come first (the place needs their tools);
## jobs for places that are still closed are never dealt.
func next_job(type: String, places: Array = []) -> String:
	for id in content.job_order.get(type, []):
		var pl: String = content.jobs[id].get("place", "")
		if pl != "" and places.has(pl) and not is_done(id):
			return id
	for id in content.job_order.get(type, []):
		if content.jobs[id].get("place", "") == "" and not is_done(id):
			return id
	return ""

func job_done_count(type: String) -> int:
	var n := 0
	for id in content.job_order.get(type, []):
		if is_done(id):
			n += 1
	return n
