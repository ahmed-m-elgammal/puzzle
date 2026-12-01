class_name WorldState
extends RefCounted
## Restoration state and decoration placement. Does not know about puzzle rules.

var content: Content
var completed: Dictionary = {}       # project_id -> true
var owned_decorations: Dictionary = {}   # deco_id -> true
var placed: Dictionary = {}          # slot_id -> deco_id
var keepsakes: Dictionary = {}       # keepsake id -> true
var owned_outfits: Dictionary = {}   # outfit id -> true
var resident_flags: Dictionary = {}  # flag -> true (seen dialogs)
var current_place := "quiet_garden"
var letters_read: Dictionary = {}      # letter id -> true
var visitors_done: Dictionary = {}     # visitor id -> true
var talk_count: Dictionary = {}        # resident id -> times talked (rotates chatter)
var garden_name := ""                # player-chosen; "" means the page default
var names: Dictionary = {}           # resident id -> player-chosen name
var free_placed: Dictionary = {}     # deco_id -> Vector2 in 0..1 page space (placed anywhere, not in a slot)

const NAME_MAX := 20
const FREE_Y_MIN := 0.44             # decorations go on the ground, not the sky

## Cleans a player-typed name: trims, collapses whitespace, drops control characters, caps the length.
static func clean_name(raw: String) -> String:
	var out := ""
	for ch in raw.strip_edges():
		if ch.unicode_at(0) >= 32 and ch.unicode_at(0) != 127:
			out += ch
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.substr(0, NAME_MAX).strip_edges()

func set_garden_name(raw: String) -> String:
	garden_name = clean_name(raw)
	return garden_name

func set_resident_name(rid: String, raw: String) -> String:
	var n := clean_name(raw)
	if n == "":
		names.erase(rid)
	else:
		names[rid] = n
	return n

## Places an owned decoration anywhere on the ground. Moving never duplicates. {ok, reason}
func place_free(deco_id: String, pos: Vector2) -> Dictionary:
	if not owned_decorations.has(deco_id):
		return {"ok": false, "reason": "not_owned"}
	if pos.x < 0.03 or pos.x > 0.97 or pos.y < FREE_Y_MIN or pos.y > 0.97:
		return {"ok": false, "reason": "bad_slot"}
	var old := deco_slot(deco_id)
	if old != "":
		placed.erase(old)
	free_placed[deco_id] = pos
	return {"ok": true, "reason": ""}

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

## A place is open when the project it waits for is restored (the first place waits for nothing).
func place_open(page_id: String) -> bool:
	var pg: Dictionary = content.pages.get(page_id, {})
	if not pg.get("available", false):
		return false
	var a: String = pg.get("unlock_after", "")
	return a == "" or completed.has(a)

func open_places() -> Array:
	var out := []
	for id in content.page_order:
		if place_open(id):
			out.append(id)
	return out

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
	free_placed.erase(deco_id)
	placed[slot_id] = deco_id
	return chk

func remove_decoration(slot_id: String) -> bool:
	return placed.erase(slot_id)

func to_dict() -> Dictionary:
	return {"completed": completed.keys(), "owned_decorations": owned_decorations.keys(), "placed": placed.duplicate(),
		"keepsakes": keepsakes.keys(), "owned_outfits": owned_outfits.keys(), "resident_flags": resident_flags.keys(), "garden_name": garden_name, "current_place": current_place, "letters_read": letters_read.keys(), "visitors_done": visitors_done.keys(), "talk_count": talk_count.duplicate(), "names": names.duplicate(),
		"free_placed": _free_to_dict()}

func _free_to_dict() -> Dictionary:
	var o := {}
	for k in free_placed:
		o[k] = [free_placed[k].x, free_placed[k].y]
	return o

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
	owned_outfits = {}
	for k in d.get("owned_outfits", []):
		owned_outfits[str(k)] = true
	resident_flags = {}
	for k in d.get("resident_flags", []):
		resident_flags[str(k)] = true
	garden_name = clean_name(str(d.get("garden_name", "")))
	names = {}
	for k in d.get("names", {}):
		var nn := clean_name(str(d.names[k]))
		if nn != "":
			names[str(k)] = nn
	free_placed = {}
	for k in d.get("free_placed", {}):
		var a: Array = d.free_placed[k]
		if a.size() == 2 and owned_decorations.has(str(k)):
			free_placed[str(k)] = Vector2(float(a[0]), float(a[1]))
	current_place = str(d.get("current_place", "quiet_garden"))
	if not place_open(current_place):
		current_place = "quiet_garden"
	letters_read = {}
	for k in d.get("letters_read", []):
		letters_read[str(k)] = true
	visitors_done = {}
	for k in d.get("visitors_done", []):
		visitors_done[str(k)] = true
	talk_count = {}
	for k in d.get("talk_count", {}):
		talk_count[str(k)] = int(d.talk_count[k])
