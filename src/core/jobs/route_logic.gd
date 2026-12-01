class_name RouteLogic
extends RefCounted
## Rules for "Route and connect". Each colour has two flowers (level.pairs a and b, [x, y]). Draw a path of stepping stones
## between them. Paths never share a cell. State: paths = {colour: [cell index, ...]} in the order they were drawn.

const KINDS := [
	{"shape": "flower", "color": "rose", "ink": "rose"},
	{"shape": "flower", "color": "sun", "ink": "sun"},
	{"shape": "flower", "color": "sky", "ink": "sky"},
	{"shape": "leaf", "color": "leaf", "ink": "leaf"},
	{"shape": "heart", "color": "clay", "ink": "clay"},
	{"shape": "mushroom", "color": "wood", "ink": "wood"},
]

static func idx(level: Dictionary, x: int, y: int) -> int:
	return y * int(level.cols) + x

static func cell_xy(level: Dictionary, i: int) -> Vector2i:
	return Vector2i(i % int(level.cols), i / int(level.cols))

## endpoint cell index -> colour
static func endpoints(level: Dictionary) -> Dictionary:
	var out := {}
	for p in level.pairs:
		out[idx(level, int(p.a[0]), int(p.a[1]))] = int(p.color)
		out[idx(level, int(p.b[0]), int(p.b[1]))] = int(p.color)
	return out

static func pair_of(level: Dictionary, color: int) -> Dictionary:
	for p in level.pairs:
		if int(p.color) == color:
			return p
	return {}

static func blank(_level: Dictionary) -> Dictionary:
	return {}

## cell index -> colour for every drawn cell
static func owner_map(paths: Dictionary) -> Dictionary:
	var m := {}
	for c in paths:
		for i in paths[c]:
			m[i] = int(c)
	return m

static func pair_linked(level: Dictionary, paths: Dictionary, color: int) -> bool:
	var pa: Array = paths.get(color, [])
	if pa.size() < 2:
		return false
	var p := pair_of(level, color)
	var a := idx(level, int(p.a[0]), int(p.a[1]))
	var b := idx(level, int(p.b[0]), int(p.b[1]))
	return (pa[0] == a and pa[pa.size() - 1] == b) or (pa[0] == b and pa[pa.size() - 1] == a)

static func connected_count(level: Dictionary, paths: Dictionary) -> int:
	var n := 0
	for p in level.pairs:
		if pair_linked(level, paths, int(p.color)):
			n += 1
	return n

static func is_solved(level: Dictionary, paths: Dictionary) -> bool:
	return connected_count(level, paths) == level.pairs.size()

static func adjacent(level: Dictionary, a: int, b: int) -> bool:
	var pa := cell_xy(level, a)
	var pb := cell_xy(level, b)
	return absi(pa.x - pb.x) + absi(pa.y - pb.y) == 1

## Begins a stroke on cell i: on a flower it restarts that colour from there, on a drawn cell it cuts the path back to that cell.
## Returns {color, paths} or {} when nothing is there.
static func begin(level: Dictionary, paths: Dictionary, i: int) -> Dictionary:
	var ends := endpoints(level)
	var np := paths.duplicate(true)
	if ends.has(i):
		var c: int = ends[i]
		np[c] = [i]
		return {"color": c, "paths": np}
	var om := owner_map(paths)
	if om.has(i):
		var c: int = om[i]
		var pa: Array = np[c]
		np[c] = pa.slice(0, pa.find(i) + 1)
		return {"color": c, "paths": np}
	return {}

## Extends colour c to cell i while dragging. {ok, paths, reason}. Going back onto its own path undoes the steps after it.
static func extend(level: Dictionary, paths: Dictionary, c: int, i: int) -> Dictionary:
	var pa: Array = paths.get(c, [])
	if pa.is_empty():
		return {"ok": false, "paths": paths, "reason": ""}
	var last: int = pa[pa.size() - 1]
	if i == last:
		return {"ok": false, "paths": paths, "reason": ""}
	var np := paths.duplicate(true)
	var at: int = pa.find(i)
	if at >= 0:
		np[c] = pa.slice(0, at + 1)
		return {"ok": true, "paths": np, "reason": ""}
	if pair_linked(level, paths, c):
		return {"ok": false, "paths": paths, "reason": ""}
	if not adjacent(level, last, i):
		return {"ok": false, "paths": paths, "reason": ""}
	var ends := endpoints(level)
	if ends.has(i) and ends[i] != c:
		return {"ok": false, "paths": paths, "reason": "route_blocked"}
	if owner_map(paths).has(i):
		return {"ok": false, "paths": paths, "reason": "route_blocked"}
	(np[c] as Array).append(i)
	return {"ok": true, "paths": np, "reason": ""}

## Hint: {color, cells (solution cells to show), reset (a path in the way must be redrawn), blocker}. {} when solved.
static func hint(level: Dictionary, paths: Dictionary) -> Dictionary:
	var om := owner_map(paths)
	for p in level.pairs:
		var c := int(p.color)
		if pair_linked(level, paths, c):
			continue
		var sol: Array = []
		for q in level.solution[str(c)]:
			sol.append(idx(level, int(q[0]), int(q[1])))
		var cur: Array = paths.get(c, [])
		var rsol := sol.duplicate()
		rsol.reverse()
		var best := sol
		if _prefix(cur, rsol) > _prefix(cur, sol):
			best = rsol
		var k := _prefix(cur, best)
		if k < cur.size():
			return {"color": c, "cells": [cur[k]], "reset": true, "blocker": c, "first": cur[k]}
		for j in range(k, best.size()):
			var o: int = om.get(best[j], c)
			if o != c:
				return {"color": c, "cells": [best[j]], "reset": true, "blocker": o, "first": best[j]}
		return {"color": c, "cells": best.slice(maxi(k - 1, 0), mini(k + 3, best.size())), "reset": false, "blocker": 0, "first": best[maxi(k, 0)] if k < best.size() else best[0]}
	return {}

static func _prefix(a: Array, b: Array) -> int:
	var n := 0
	while n < a.size() and n < b.size() and a[n] == b[n]:
		n += 1
	return n

## 3 stamps with at most one extra stroke, 2 with up to four extra, otherwise 1.
static func stamps_for(level: Dictionary, strokes: int) -> int:
	var best := int(level.min_moves)
	if strokes <= best + 1:
		return 3
	if strokes <= best + 4:
		return 2
	return 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var cols := int(level.cols)
	var rows := int(level.rows)
	var used := {}
	var ends := {}
	if int(level.min_moves) != level.pairs.size():
		errs.append("%s min_moves must equal the number of pairs" % id)
	if level.pairs.size() > KINDS.size():
		errs.append("%s has more pairs than flower kinds" % id)
	for p in level.pairs:
		for e in [p.a, p.b]:
			var key := "%d,%d" % [int(e[0]), int(e[1])]
			if ends.has(key):
				errs.append("%s two flowers share a cell" % id)
			ends[key] = true
		var sol: Array = level.solution.get(str(int(p.color)), [])
		if sol.size() < 2:
			errs.append("%s colour %d has no solution path" % [id, int(p.color)])
			continue
		if sol[0] != p.a or sol[sol.size() - 1] != p.b:
			errs.append("%s colour %d solution does not join its flowers" % [id, int(p.color)])
		for k in sol.size():
			var q: Array = sol[k]
			if int(q[0]) < 0 or int(q[1]) < 0 or int(q[0]) >= cols or int(q[1]) >= rows:
				errs.append("%s solution leaves the board" % id)
				continue
			var key := "%d,%d" % [int(q[0]), int(q[1])]
			if used.has(key):
				errs.append("%s solution reuses cell %s" % [id, key])
			used[key] = true
			if k > 0 and absi(int(q[0]) - int(sol[k - 1][0])) + absi(int(q[1]) - int(sol[k - 1][1])) != 1:
				errs.append("%s solution has a jump" % id)
	return errs
