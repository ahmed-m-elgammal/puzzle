class_name PuzzleRuntime
extends RefCounted
## Pure sorting-puzzle rules. No scene tree, no UI. All moves are validated here.
##
## State: piles (Array of Array of object ids, last element = exposed top), tray, placed (container -> ids).

const MAX_HISTORY := 500
const SAVED_UNDO := 12       # undo steps carried in the save, so a resumed puzzle can still be taken back

var level: Dictionary = {}
var tags_of_item: Callable          # (item_id) -> Array of tag strings
var objects: Dictionary = {}        # instance_id -> item_id
var containers: Dictionary = {}     # id -> container def
var container_order: Array = []
var piles: Array = []
var tray: Array = []
var tray_capacity := 0
var placed: Dictionary = {}
var moves := 0
var completed := false
var history: Array = []

func setup(level_def: Dictionary, tag_lookup: Callable) -> PuzzleRuntime:
	level = level_def
	tags_of_item = tag_lookup
	for o in level.objects:
		objects[o.instance_id] = o.item_id
	for c in level.containers:
		containers[c.id] = c
		container_order.append(c.id)
	tray_capacity = int(level.get("tray", 0))
	restart()
	return self

func restart() -> void:
	piles = []
	for p in level.piles:
		piles.append(p.duplicate())
	tray = []
	placed = {}
	for c in container_order:
		placed[c] = []
	moves = 0
	completed = false
	history = []

func snapshot() -> Dictionary:
	var pc := []
	for p in piles:
		pc.append(p.duplicate())
	var pl := {}
	for k in placed:
		pl[k] = placed[k].duplicate()
	return {"piles": pc, "tray": tray.duplicate(), "placed": pl, "moves": moves, "completed": completed}

## Restores a snapshot, but only one that still fits this level. A save written before a content change can name a
## container or a pile the level no longer has, and the runtime indexes those directly. Returns false, leaving the
## board fresh, when the snapshot does not fit.
func load_snapshot(s: Dictionary) -> bool:
	if not _snapshot_fits(s):
		return false
	piles = []
	for p in s.piles:
		piles.append(Array(p))
	tray = Array(s.tray)
	placed = {}
	for k in s.placed:
		placed[k] = Array(s.placed[k])
	moves = int(s.moves)
	completed = bool(s.completed)
	# Undo steps come back with a saved state, but never from an undo: those states carry no history of their own.
	if s.has("history"):
		history = []
		var hs = s.get("history")
		if hs is Array:
			for h in hs:
				if _snapshot_fits(h):
					history.append(h)
	return true

## What goes into the save: the board plus the last few undo steps. Undo used to be lost on resume, so the button
## came back disabled on a board that plainly still had a move to take back.
func save_state() -> Dictionary:
	var s := snapshot()
	s["history"] = history.slice(maxi(0, history.size() - SAVED_UNDO))
	return s

## Every container, every pile, and every object exactly once, and nothing the level does not have.
func _snapshot_fits(s: Variant) -> bool:
	if not (s is Dictionary):
		return false
	var d: Dictionary = s
	if not (d.get("piles") is Array) or not (d.get("tray") is Array) or not (d.get("placed") is Dictionary):
		return false
	if (d.piles as Array).size() != level.piles.size():
		return false
	if (d.placed as Dictionary).size() != container_order.size():
		return false
	var seen := {}
	for p in d.piles:
		if not (p is Array):
			return false
		for o in p:
			if not _take_object(seen, o):
				return false
	for o in d.tray:
		if not _take_object(seen, o):
			return false
	for k in d.placed:
		if not containers.has(str(k)) or not (d.placed[k] is Array):
			return false
		var arr: Array = d.placed[k]
		if arr.size() > int(containers[str(k)].capacity):
			return false
		for o in arr:
			if not _take_object(seen, o):
				return false
	return seen.size() == objects.size()

func _take_object(seen: Dictionary, o: Variant) -> bool:
	var id := str(o)
	if not objects.has(id) or seen.has(id):
		return false
	seen[id] = true
	return true

func is_exposed(obj_id: String) -> bool:
	if tray.has(obj_id):
		return true
	for p in piles:
		if not p.is_empty() and p.back() == obj_id:
			return true
	return false

func exposed_objects() -> Array:
	var out := []
	for p in piles:
		if not p.is_empty():
			out.append(p.back())
	out.append_array(tray)
	return out

func pile_index_of(obj_id: String) -> int:
	for i in piles.size():
		if piles[i].has(obj_id):
			return i
	return -1

func is_covered(obj_id: String) -> bool:
	var i := pile_index_of(obj_id)
	return i >= 0 and piles[i].back() != obj_id

func is_locked(container_id: String) -> bool:
	var by: String = containers[container_id].get("locked_by", "")
	return by != "" and not is_full(by)

func is_full(container_id: String) -> bool:
	return placed[container_id].size() >= int(containers[container_id].capacity)

func matches(obj_id: String, container_id: String) -> bool:
	var tags: Array = tags_of_item.call(objects[obj_id])
	for rule in containers[container_id].accepts:
		if tags.has(rule):
			return true
	return false

## Returns {ok: bool, reason: String}. Reasons: not_exposed, locked, full, wrong_rule, done.
func check_place(obj_id: String, container_id: String) -> Dictionary:
	if completed:
		return {"ok": false, "reason": "done"}
	if not objects.has(obj_id) or not is_exposed(obj_id):
		return {"ok": false, "reason": "not_exposed"}
	if is_locked(container_id):
		return {"ok": false, "reason": "locked"}
	if is_full(container_id):
		return {"ok": false, "reason": "full"}
	if not matches(obj_id, container_id):
		return {"ok": false, "reason": "wrong_rule"}
	return {"ok": true, "reason": ""}

func check_tray(obj_id: String) -> Dictionary:
	if completed:
		return {"ok": false, "reason": "done"}
	if tray_capacity <= 0:
		return {"ok": false, "reason": "no_tray"}
	if tray.has(obj_id):
		return {"ok": false, "reason": "already_in_tray"}
	if not objects.has(obj_id) or not is_exposed(obj_id):
		return {"ok": false, "reason": "not_exposed"}
	if tray.size() >= tray_capacity:
		return {"ok": false, "reason": "tray_full"}
	return {"ok": true, "reason": ""}

func _remove_from_source(obj_id: String) -> void:
	var ti := tray.find(obj_id)
	if ti >= 0:
		tray.remove_at(ti)
		return
	var pi := pile_index_of(obj_id)
	piles[pi].pop_back()

func _push_history() -> void:
	history.append(snapshot())
	if history.size() > MAX_HISTORY:
		history.pop_front()

## Returns {ok, reason, completed_now, revealed: Array of object ids, unlocked: Array of container ids}
func place(obj_id: String, container_id: String) -> Dictionary:
	var chk := check_place(obj_id, container_id)
	if not chk.ok:
		return chk
	_push_history()
	var locked_before := {}
	for c in container_order:
		locked_before[c] = is_locked(c)
	var pi := pile_index_of(obj_id)
	_remove_from_source(obj_id)
	placed[container_id].append(obj_id)
	moves += 1
	var revealed := []
	if pi >= 0 and not piles[pi].is_empty():
		revealed.append(piles[pi].back())
	var unlocked := []
	for c in container_order:
		if locked_before[c] and not is_locked(c):
			unlocked.append(c)
	var done_now := false
	if _all_placed() and not completed:
		completed = true
		done_now = true
	return {"ok": true, "reason": "", "completed_now": done_now, "revealed": revealed, "unlocked": unlocked}

func to_tray(obj_id: String) -> Dictionary:
	var chk := check_tray(obj_id)
	if not chk.ok:
		return chk
	_push_history()
	var pi := pile_index_of(obj_id)
	_remove_from_source(obj_id)
	tray.append(obj_id)
	moves += 1
	var revealed := []
	if pi >= 0 and not piles[pi].is_empty():
		revealed.append(piles[pi].back())
	return {"ok": true, "reason": "", "completed_now": false, "revealed": revealed, "unlocked": []}

func can_undo() -> bool:
	return not history.is_empty() and not completed

func undo() -> bool:
	if not can_undo():
		return false
	load_snapshot(history.pop_back())
	return true

func _all_placed() -> bool:
	for p in piles:
		if not p.is_empty():
			return false
	return tray.is_empty()

func stamps_for(move_count: int) -> int:
	var st: Dictionary = level.get("stamps", {})
	if st.has("three") and move_count <= int(st.three):
		return 3
	if st.has("two") and move_count <= int(st.two):
		return 2
	return 1

func remaining_count() -> int:
	var n := tray.size()
	for p in piles:
		n += p.size()
	return n

func state_key() -> String:
	var parts := []
	for p in piles:
		parts.append(",".join(p))
	var t := tray.duplicate()
	t.sort()
	var pl := []
	for c in container_order:
		var arr: Array = placed[c].duplicate()
		arr.sort()
		pl.append(",".join(arr))
	return "|".join(parts) + "#" + ",".join(t) + "#" + "|".join(pl)

func clone() -> PuzzleRuntime:
	var r := PuzzleRuntime.new()
	r.level = level
	r.tags_of_item = tags_of_item
	r.objects = objects
	r.containers = containers
	r.container_order = container_order
	r.tray_capacity = tray_capacity
	r.load_snapshot(snapshot())
	return r
