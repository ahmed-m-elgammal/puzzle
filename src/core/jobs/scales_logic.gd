class_name ScalesLogic
extends RefCounted
## Rules for "Fair Scales". The left pan already holds a stone of weight `fixed`. Tap a weight in the tray to move it
## tray -> right pan -> left pan -> tray. Make both pans weigh the same.
## level: {fixed, weights: [int], solution: [0 tray | 1 right | 2 left per weight], min_moves}. State: [0|1|2 per weight].

static func new_state(level: Dictionary) -> Array:
	var s := []
	for _w in level.weights:
		s.append(0)
	return s

static func left_total(level: Dictionary, st: Array) -> int:
	var n := int(level.fixed)
	for i in st.size():
		if int(st[i]) == 2:
			n += int(level.weights[i])
	return n

static func right_total(level: Dictionary, st: Array) -> int:
	var n := 0
	for i in st.size():
		if int(st[i]) == 1:
			n += int(level.weights[i])
	return n

static func diff(level: Dictionary, st: Array) -> int:
	return left_total(level, st) - right_total(level, st)

static func is_solved(level: Dictionary, st: Array) -> bool:
	return diff(level, st) == 0

static func cycled(st: Array, i: int) -> Array:
	var s := st.duplicate()
	s[i] = (int(s[i]) + 1) % 3
	return s

static func cost_of(st: Array) -> int:
	var c := 0
	for v in st:
		c += int(v)
	return c

## {weight, to}: the first weight not yet where the stored answer wants it. {} when solved.
static func hint(level: Dictionary, st: Array) -> Dictionary:
	if is_solved(level, st):
		return {}
	for i in st.size():
		if int(st[i]) != int(level.solution[i]):
			return {"weight": i, "to": int(level.solution[i])}
	return {}

static func stamps_for(level: Dictionary, moves: int) -> int:
	var best := int(level.min_moves)
	if moves <= best + 1:
		return 3
	return 2 if moves <= best + 4 else 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	if level.weights.size() < 3 or level.solution.size() != level.weights.size() or int(level.fixed) < 1:
		errs.append("%s bad size" % id)
		return errs
	for w in level.weights:
		if int(w) < 1:
			errs.append("%s weights must be positive" % id)
	if not is_solved(level, level.solution):
		errs.append("%s stored answer does not balance" % id)
	if int(level.min_moves) != cost_of(level.solution):
		errs.append("%s min_moves is wrong" % id)
	if is_solved(level, new_state(level)):
		errs.append("%s starts balanced" % id)
	return errs
