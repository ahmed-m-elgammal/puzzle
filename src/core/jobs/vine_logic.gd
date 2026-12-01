class_name VineLogic
extends RefCounted
## Rules for "Vine Trail". Grow one vine from the sprout through every open tile exactly once, moving to a side-by-side tile.
## Stones (level.blocked) cannot be crossed. State: path = [tile index, ...] starting at level.start.
## level: {cols, rows, blocked: [idx], start: idx, solution: [idx, ...], min_moves: 1}

static func open_count(level: Dictionary) -> int:
	return int(level.cols) * int(level.rows) - level.blocked.size()

static func is_blocked(level: Dictionary, i: int) -> bool:
	return level.blocked.has(i)

static func neighbors(level: Dictionary, i: int) -> Array:
	var cols := int(level.cols)
	var rows := int(level.rows)
	var x := i % cols
	var y := i / cols
	var out := []
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx >= 0 and ny >= 0 and nx < cols and ny < rows and not level.blocked.has(ny * cols + nx):
			out.append(ny * cols + nx)
	return out

static func new_path(level: Dictionary) -> Array:
	return [int(level.start)]

## One step onto tile i. Stepping back onto the previous tile pulls the vine back. {ok, path, reason}.
static func step(level: Dictionary, path: Array, i: int) -> Dictionary:
	if path.is_empty():
		return {"ok": false, "path": path, "reason": ""}
	var head: int = path[path.size() - 1]
	if i == head:
		return {"ok": false, "path": path, "reason": ""}
	if not neighbors(level, head).has(i):
		return {"ok": false, "path": path, "reason": ""}
	if path.size() >= 2 and path[path.size() - 2] == i:
		var back := path.duplicate()
		back.pop_back()
		return {"ok": true, "path": back, "reason": ""}
	if path.has(i):
		return {"ok": false, "path": path, "reason": "vine_crossed"}
	var np := path.duplicate()
	np.append(i)
	return {"ok": true, "path": np, "reason": ""}

## Cut the vine back so tile i is its head (i must already be on the vine).
static func cut_to(path: Array, i: int) -> Array:
	var k := path.find(i)
	if k < 0:
		return path
	return path.slice(0, k + 1)

static func is_solved(level: Dictionary, path: Array) -> bool:
	return path.size() == open_count(level)

## Can the vine be finished from this path? Returns a full path or [] (depth-first with a reachability prune).
static func complete(level: Dictionary, path: Array, budget: int = 60000) -> Array:
	if path.is_empty():
		return []
	var used := {}
	for p in path:
		used[p] = true
	var out := path.duplicate()
	var state := {"left": budget}
	if _dfs(level, out, used, open_count(level), state):
		return out
	return []

static func _dfs(level: Dictionary, path: Array, used: Dictionary, total: int, state: Dictionary) -> bool:
	if path.size() == total:
		return true
	state.left -= 1
	if state.left <= 0:
		return false
	var head: int = path[path.size() - 1]
	if not _all_reachable(level, head, used, total - path.size()):
		return false
	var opts := []
	for nb in neighbors(level, head):
		if not used.has(nb):
			opts.append(nb)
	# fewest onward moves first: finds dead ends early
	opts.sort_custom(func(a, b): return _free_degree(level, a, used) < _free_degree(level, b, used))
	for nb in opts:
		used[nb] = true
		path.append(nb)
		if _dfs(level, path, used, total, state):
			return true
		path.pop_back()
		used.erase(nb)
	return false

static func _free_degree(level: Dictionary, i: int, used: Dictionary) -> int:
	var n := 0
	for nb in neighbors(level, i):
		if not used.has(nb):
			n += 1
	return n

static func _all_reachable(level: Dictionary, head: int, used: Dictionary, need: int) -> bool:
	var seen := {head: true}
	var q := [head]
	var found := 0
	while not q.is_empty():
		var c: int = q.pop_back()
		for nb in neighbors(level, c):
			if not used.has(nb) and not seen.has(nb):
				seen[nb] = true
				found += 1
				q.append(nb)
	return found == need

## {} when solved. {back_to: tile} when the vine is stuck and should be pulled back there. {next: tile} otherwise.
static func hint(level: Dictionary, path: Array) -> Dictionary:
	if is_solved(level, path):
		return {}
	var k := path.size()
	while k >= 1:
		var pre := path.slice(0, k)
		var full := complete(level, pre)
		if not full.is_empty():
			if k == path.size():
				return {"next": full[k]}
			return {"back_to": pre[k - 1]}
		k -= 1
	return {"back_to": int(level.start)}

## 3 stamps for one or two strokes, 2 for up to six, otherwise 1.
static func stamps_for(_level: Dictionary, strokes: int) -> int:
	if strokes <= 2:
		return 3
	return 2 if strokes <= 6 else 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var total: int = int(level.cols) * int(level.rows) - level.blocked.size()
	var sol: Array = level.get("solution", [])
	if sol.size() != total:
		errs.append("%s solution must visit every open tile" % id)
		return errs
	if sol[0] != level.start:
		errs.append("%s solution must begin at the sprout" % id)
	var seen := {}
	for k in sol.size():
		var i := int(sol[k])
		if i < 0 or i >= int(level.cols) * int(level.rows) or level.blocked.has(i):
			errs.append("%s solution uses a stone or leaves the board" % id)
			return errs
		if seen.has(i):
			errs.append("%s solution reuses a tile" % id)
		seen[i] = true
		if k > 0 and not neighbors(level, int(sol[k - 1])).has(i):
			errs.append("%s solution has a jump" % id)
	return errs
