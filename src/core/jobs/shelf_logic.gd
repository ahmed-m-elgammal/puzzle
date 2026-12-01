class_name ShelfLogic
extends RefCounted
## Rules for "Shelf Order". Put n coloured books on a shelf so every clue holds. Tap a book, then another, to swap them.
## level: {n, colors: [token per book id 1..n], clues: [{t, a, b?}], start: [book id per slot], solution: [...], min_moves}
## Clue kinds: left (a is somewhere left of b), next (a and b touch), first (a is the leftmost), last (a is the rightmost).
const COLORS := ["rose", "sky", "leaf", "sun", "clay", "pencil"]

static func clue_ok(order: Array, c: Dictionary) -> bool:
	var a := order.find(int(c.a))
	match str(c.t):
		"left":
			return a < order.find(int(c.b))
		"next":
			return absi(a - order.find(int(c.b))) == 1
		"first":
			return a == 0
		"last":
			return a == order.size() - 1
	return false

static func met_count(level: Dictionary, order: Array) -> int:
	var n := 0
	for c in level.clues:
		if clue_ok(order, c):
			n += 1
	return n

static func is_solved(level: Dictionary, order: Array) -> bool:
	return met_count(level, order) == level.clues.size()

static func swapped(order: Array, i: int, j: int) -> Array:
	var o := order.duplicate()
	var t = o[i]
	o[i] = o[j]
	o[j] = t
	return o

## Number of orders that satisfy every clue, counted up to limit.
static func count_solutions(n: int, clues: Array, limit: int = 2) -> int:
	var res := {"n": 0}
	_perm([], n, clues, limit, res)
	return res.n

static func _perm(cur: Array, n: int, clues: Array, limit: int, res: Dictionary) -> void:
	if res.n >= limit:
		return
	if cur.size() == n:
		for c in clues:
			if not clue_ok(cur, c):
				return
		res.n += 1
		return
	for b in range(1, n + 1):
		if not cur.has(b):
			cur.append(b)
			_perm(cur, n, clues, limit, res)
			cur.pop_back()

static func swaps_needed(from: Array, to: Array) -> int:
	var seen := {}
	var cycles := 0
	for i in from.size():
		if seen.has(i):
			continue
		cycles += 1
		var j: int = i
		while not seen.has(j):
			seen[j] = true
			j = to.find(from[j])
	return from.size() - cycles

## {slot, from}: the first wrong slot and where the book that belongs there now sits. {} when solved.
static func hint(level: Dictionary, order: Array) -> Dictionary:
	if is_solved(level, order):
		return {}
	for i in order.size():
		if int(order[i]) != int(level.solution[i]):
			return {"slot": i, "from": order.find(int(level.solution[i]))}
	return {}

static func stamps_for(level: Dictionary, moves: int) -> int:
	var best := int(level.min_moves)
	if moves <= best + 1:
		return 3
	return 2 if moves <= best + 4 else 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var n := int(level.n)
	if n < 3 or n > COLORS.size() or level.start.size() != n or level.solution.size() != n or level.colors.size() != n:
		errs.append("%s bad size" % id)
		return errs
	for k in [level.start, level.solution]:
		var s := {}
		for b in k:
			s[int(b)] = true
		if s.size() != n or not s.has(1) or not s.has(n):
			errs.append("%s is not a permutation of the books" % id)
			return errs
	if not is_solved(level, level.solution):
		errs.append("%s solution breaks a clue" % id)
	if is_solved(level, level.start):
		errs.append("%s starts solved" % id)
	if count_solutions(n, level.clues, 2) != 1:
		errs.append("%s must have exactly one answer" % id)
	if int(level.min_moves) != swaps_needed(level.start, level.solution):
		errs.append("%s min_moves is wrong" % id)
	return errs
