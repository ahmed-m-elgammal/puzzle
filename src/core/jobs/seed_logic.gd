class_name SeedLogic
extends RefCounted
## Rules for "Seed Rows". Fill an n by n bed with n kinds of flower so every row and every column has each kind exactly once.
## level: {n, given: [kind or 0 ...], solution: [kind ...], min_moves: empty cells}. Cells are row-major. Given flowers are fixed.
## State: grid = [kind or 0 ...].

static func new_grid(level: Dictionary) -> Array:
	return level.given.duplicate()

static func is_given(level: Dictionary, i: int) -> bool:
	return int(level.given[i]) != 0

## Cells that share a kind with another cell in their row or column.
static func conflicts(level: Dictionary, grid: Array) -> Dictionary:
	var n := int(level.n)
	var out := {}
	for i in n * n:
		var v := int(grid[i])
		if v == 0:
			continue
		var x := i % n
		var y := i / n
		for k in n:
			var a := y * n + k
			var b := k * n + x
			if a != i and int(grid[a]) == v:
				out[i] = true
			if b != i and int(grid[b]) == v:
				out[i] = true
	return out

static func is_solved(level: Dictionary, grid: Array) -> bool:
	for v in grid:
		if int(v) == 0:
			return false
	return conflicts(level, grid).is_empty()

static func filled_count(grid: Array) -> int:
	var n := 0
	for v in grid:
		if int(v) != 0:
			n += 1
	return n

static func _ok(grid: Array, n: int, i: int, v: int) -> bool:
	var x := i % n
	var y := i / n
	for k in n:
		if int(grid[y * n + k]) == v or int(grid[k * n + x]) == v:
			return false
	return true

## Number of solutions of `given`, counted up to `limit`.
static func count_solutions(given: Array, n: int, limit: int = 2) -> int:
	var g := given.duplicate()
	# a clue that already breaks the rule means no solutions
	for i in n * n:
		if int(g[i]) != 0:
			var v := int(g[i])
			g[i] = 0
			var fine := _ok(g, n, i, v)
			g[i] = v
			if not fine:
				return 0
	return _count(g, n, limit)

static func _count(g: Array, n: int, limit: int) -> int:
	# choose the empty cell with the fewest options
	var best := -1
	var best_opts: Array = []
	for i in n * n:
		if int(g[i]) == 0:
			var opts := []
			for v in range(1, n + 1):
				if _ok(g, n, i, v):
					opts.append(v)
			if best == -1 or opts.size() < best_opts.size():
				best = i
				best_opts = opts
				if opts.size() <= 1:
					break
	if best == -1:
		return 1
	var total := 0
	for v in best_opts:
		g[best] = v
		total += _count(g, n, limit - total)
		g[best] = 0
		if total >= limit:
			break
	return total

static func solve(given: Array, n: int) -> Array:
	var g := given.duplicate()
	return g if _fill(g, n) else []

static func _fill(g: Array, n: int) -> bool:
	var best := -1
	var best_opts: Array = []
	for i in n * n:
		if int(g[i]) == 0:
			var opts := []
			for v in range(1, n + 1):
				if _ok(g, n, i, v):
					opts.append(v)
			if best == -1 or opts.size() < best_opts.size():
				best = i
				best_opts = opts
	if best == -1:
		return true
	for v in best_opts:
		g[best] = v
		if _fill(g, n):
			return true
		g[best] = 0
	return false

## {cell, kind, wrong}. A wrong flower comes first (wrong = true, kind = what belongs there), then an empty cell with one choice left,
## then any empty cell. {} when solved.
static func hint(level: Dictionary, grid: Array) -> Dictionary:
	var n := int(level.n)
	if is_solved(level, grid):
		return {}
	var bad := conflicts(level, grid)
	for i in n * n:
		if not is_given(level, i) and int(grid[i]) != 0 and int(grid[i]) != int(level.solution[i]):
			return {"cell": i, "kind": int(level.solution[i]), "wrong": true}
	var best := -1
	var best_n := 99
	for i in n * n:
		if int(grid[i]) == 0:
			var c := 0
			for v in range(1, n + 1):
				if _ok(grid, n, i, v):
					c += 1
			if c < best_n:
				best_n = c
				best = i
	if best >= 0:
		return {"cell": best, "kind": int(level.solution[best]), "wrong": false}
	if not bad.is_empty():
		var first: int = bad.keys()[0]
		return {"cell": first, "kind": int(level.solution[first]), "wrong": true}
	return {}

## 3 stamps with at most two extra moves, 2 with up to six, otherwise 1.
static func stamps_for(level: Dictionary, moves: int) -> int:
	var best := int(level.min_moves)
	if moves <= best + 2:
		return 3
	return 2 if moves <= best + 6 else 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var n := int(level.n)
	if n < 3 or n > RouteLogic.KINDS.size():
		errs.append("%s size must be 3 to %d" % [id, RouteLogic.KINDS.size()])
		return errs
	if level.given.size() != n * n or level.solution.size() != n * n:
		errs.append("%s grid size mismatch" % id)
		return errs
	var sol: Array = level.solution
	for i in n * n:
		if int(sol[i]) < 1 or int(sol[i]) > n:
			errs.append("%s solution has a bad kind" % id)
			return errs
		if int(level.given[i]) != 0 and int(level.given[i]) != int(sol[i]):
			errs.append("%s a clue disagrees with the solution" % id)
	if not conflicts(level, sol).is_empty():
		errs.append("%s solution repeats a flower in a row or column" % id)
	var empties := 0
	for v in level.given:
		if int(v) == 0:
			empties += 1
	if int(level.min_moves) != empties:
		errs.append("%s min_moves must equal the empty cells" % id)
	if errs.is_empty() and count_solutions(level.given, n, 2) != 1:
		errs.append("%s must have exactly one solution" % id)
	return errs
