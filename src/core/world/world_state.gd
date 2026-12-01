class_name WorldState
extends RefCounted
## Restoration state and decoration placement. Does not know about puzzle rules.

var content: Content
var completed: Dictionary = {}       # project_id -> true
var owned_decorations: Dictionary = {}   # deco_id -> true
var placed: Dictionary = {}          # slot_id -> deco_id
var keepsakes: Dictionary = {}       # keepsake id -> true
var resident_flags: Dictionary = {}  # flag -> true (seen dialogs)

func setup(c: Content) -> WorldState:
	content = c
	return self

func project_state(pid: String) -> String:
	if completed.has(pid):
		return "completed"
	for pre in content.projects[pid].prerequisites:
		if not completed.has(pre):
			return "locked"
	return "available"

func is_page_complete(page_id: String) -> bool:
	for pid in content.pages[page_id].get("projects", []):
		if not completed.has(pid):
			return false
	return true

## owned: Callable(item_id) -> int. Returns [{item_id, need, have}]
func requirement_status(pid: String, owned: Callable) -> Array:
	var out := []
	for r in content.projects[pid].requirements:
		out.append({"item_id": r.item_id, "need": int(r.amount), "have": int(owned.call(r.item_id))})
	return out

func can_deliver(pid: String, owned: Callable) -> bool:
	if project_state(pid) != "available":
		return false
	for r in requirement_status(pid, owned):
		if r.have < r.need:
			return false
	return true

## Delivers items for a project exactly once. consume: Callable(item_id, amount) -> bool.
## Returns {ok, reason, rewards}
func deliver(pid: String, owned: Callable, consume: Callable) -> Dictionary:
	var st := project_state(pid)
	if st == "completed":
		return {"ok": false, "reason": "already_done"}
	if st == "locked":
		return {"ok": false, "reason": "locked"}
	if not can_deliver(pid, owned):
		return {"ok": false, "reason": "missing_items"}
	for r in content.projects[pid].requirements:
		consume.call(r.item_id, int(r.amount))
	completed[pid] = true
	return {"ok": true, "reason": "", "rewards": content.projects[pid].rewards}

# --- decorations ---
func slot_valid(slot_id: String) -> bool:
	for z in content.zones.values():
		for s in z.slots:
			if s.id == slot_id:
				return true
	return false

func deco_slot(deco_id: String) -> String:
	for s in placed:
		if placed[s] == deco_id:
			return s
	return ""

## {ok, reason}. reasons: not_owned, bad_slot, occupied
func check_place(deco_id: String, slot_id: String) -> Dictionary:
	if not owned_decorations.has(deco_id):
		return {"ok": false, "reason": "not_owned"}
	if not slot_valid(slot_id):
		return {"ok": false, "reason": "bad_slot"}
	if placed.has(slot_id) and placed[slot_id] != deco_id:
		return {"ok": false, "reason": "occupied"}
	return {"ok": true, "reason": ""}

func place_decoration(deco_id: String, slot_id: String) -> Dictionary:
	var chk := check_place(deco_id, slot_id)
	if not chk.ok:
		return chk
	var old := deco_slot(deco_id)
	if old != "":
		placed.erase(old)   # moving, never duplicating
	placed[slot_id] = deco_id
	return chk

func remove_decoration(slot_id: String) -> bool:
	return placed.erase(slot_id)

func to_dict() -> Dictionary:
	return {"completed": completed.keys(), "owned_decorations": owned_decorations.keys(), "placed": placed.duplicate(),
		"keepsakes": keepsakes.keys(), "resident_flags": resident_flags.keys()}

func from_dict(d: Dictionary) -> void:
	completed = {}
	for k in d.get("completed", []):
		completed[str(k)] = true
	owned_decorations = {}
	for k in d.get("owned_decorations", []):
		owned_decorations[str(k)] = true
	placed = {}
	for k in d.get("placed", {}):
		placed[k] = str(d.placed[k])
	keepsakes = {}
	for k in d.get("keepsakes", []):
		keepsakes[str(k)] = true
	resident_flags = {}
	for k in d.get("resident_flags", []):
		resident_flags[str(k)] = true
