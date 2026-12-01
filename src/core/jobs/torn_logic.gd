class_name TornLogic
extends RefCounted
## Rules for "Torn Page". A page was torn into cols x rows pieces. Each slot holds a piece, turned 0..3 quarter turns.
## Tap a piece to turn it a quarter turn clockwise. Drag one piece onto another to swap them. The torn edge must end up on top.
## level: {cols, rows, shapes: [[shape, color] per piece id], slots: [piece id per slot], rots: [0..3 per slot], min_moves}
## State: {slots, rots}. The finished page has piece i in slot i with no turn.
const SHAPES := [["key", "sun"], ["bird", "sky"], ["lantern", "rose"], ["pencil", "leaf"], ["book", "clay"], ["flower", "rose"],
	["mushroom", "clay"], ["leaf", "leaf"], ["heart", "rose"], ["scroll", "wood"], ["blade", "sky"], ["can", "sky"]]

static func new_state(level: Dictionary) -> Dictionary:
	return {"slots": level.slots.duplicate(), "rots": level.rots.duplicate()}

static func turned(st: Dictionary, i: int) -> Dictionary:
	var r: Array = st.rots.duplicate()
	r[i] = (int(r[i]) + 1) % 4
	return {"slots": st.slots.duplicate(), "rots": r}

static func swapped(st: Dictionary, i: int, j: int) -> Dictionary:
	var s: Array = st.slots.duplicate()
	var r: Array = st.rots.duplicate()
	var t = s[i]
	s[i] = s[j]
	s[j] = t
	t = r[i]
	r[i] = r[j]
	r[j] = t
	return {"slots": s, "rots": r}

static func placed_count(st: Dictionary) -> int:
	var n := 0
	for i in st.slots.size():
		if int(st.slots[i]) == i and int(st.rots[i]) == 0:
			n += 1
	return n

static func is_solved(st: Dictionary) -> bool:
	return placed_count(st) == st.slots.size()

static func min_moves_of(st: Dictionary) -> int:
	var taps := 0
	for r in st.rots:
		taps += (4 - int(r)) % 4
	var seen := {}
	var cycles := 0
	for i in st.slots.size():
		if seen.has(i):
			continue
		cycles += 1
		var j: int = i
		while not seen.has(j):
			seen[j] = true
			j = int(st.slots[j])
	return taps + st.slots.size() - cycles

## {slot, kind: "turn"|"swap", other}. {} when solved.
static func hint(st: Dictionary) -> Dictionary:
	for i in st.slots.size():
		if int(st.slots[i]) != i:
			return {"slot": i, "kind": "swap", "other": st.slots.find(i)}
	for i in st.slots.size():
		if int(st.rots[i]) != 0:
			return {"slot": i, "kind": "turn", "other": i}
	return {}

static func stamps_for(level: Dictionary, moves: int) -> int:
	var best := int(level.min_moves)
	if moves <= best + 1:
		return 3
	return 2 if moves <= best + 4 else 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var n := int(level.cols) * int(level.rows)
	if n < 4 or n > SHAPES.size() or level.slots.size() != n or level.rots.size() != n or level.shapes.size() != n:
		errs.append("%s bad size" % id)
		return errs
	var seen := {}
	for p in level.slots:
		seen[int(p)] = true
	if seen.size() != n or not seen.has(0) or not seen.has(n - 1):
		errs.append("%s slots must hold each piece once" % id)
		return errs
	for r in level.rots:
		if int(r) < 0 or int(r) > 3:
			errs.append("%s bad turn" % id)
	var st := new_state(level)
	if is_solved(st):
		errs.append("%s starts solved" % id)
	if int(level.min_moves) != min_moves_of(st):
		errs.append("%s min_moves is wrong" % id)
	return errs
