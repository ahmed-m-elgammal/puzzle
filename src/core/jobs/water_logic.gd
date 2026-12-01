class_name WaterLogic
extends RefCounted
## Rules, solver and hints for "Watering paths". Pure logic, no UI.
## A path is an Array of Vector2i starting at the spring. It may not enter rocks or revisit a cell.
## The puzzle is complete when every plant lies on the path.

static func cell(a: Variant) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))

static func spring(level: Dictionary) -> Vector2i:
	return cell(level.spring)

static func plants(level: Dictionary) -> Array:
	var out := []
	for p in level.plants:
		out.append(cell(p))
	return out

static func rocks(level: Dictionary) -> Dictionary:
	var out := {}
	for r in level.rocks:
		out[cell(r)] = true
	return out

static func in_bounds(level: Dictionary, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < int(level.cols) and c.y < int(level.rows)

## "" when stepping from the end of `path` to `c` is legal, else a reject reason: far | rock | loop | edge.
static func step_reason(level: Dictionary, path: Array, c: Vector2i) -> String:
	if not in_bounds(level, c):
		return "edge"
	var head: Vector2i = path[path.size() - 1]
	if absi(head.x - c.x) + absi(head.y - c.y) != 1:
		return "far"
	if rocks(level).has(c):
		return "rock"
	if path.has(c):
		return "loop"
	return ""

static func watered(level: Dictionary, path: Array) -> int:
	var n := 0
	for p in plants(level):
		if path.has(p):
			n += 1
	return n

static func is_complete(level: Dictionary, path: Array) -> bool:
	return path.size() > 0 and watered(level, path) == level.plants.size()

static func steps(path: Array) -> int:
	return maxi(0, path.size() - 1)

## 3 stamps for the shortest route, 2 within 3 extra steps, otherwise 1.
static func stamps_for(level: Dictionary, step_count: int) -> int:
	var best := int(level.min_steps)
	if step_count <= best:
		return 3
	if step_count <= best + 3:
		return 2
	return 1

## Shortest completion starting from `prefix`. Returns the full path, or [] if the prefix is a dead end.
static func solve(level: Dictionary, prefix: Array = []) -> Array:
	var start: Array = prefix.duplicate() if not prefix.is_empty() else [spring(level)]
	var pl := plants(level)
	var rk := rocks(level)
	var limit_max: int = int(level.cols) * int(level.rows)
	for limit in range(0, limit_max):
		var path := start.duplicate()
		var seen := {}
		for c in path:
			seen[c] = true
		if _dfs(level, pl, rk, path, seen, limit):
			return path
	return []

static func _dfs(level: Dictionary, pl: Array, rk: Dictionary, path: Array, seen: Dictionary, left: int) -> bool:
	var c: Vector2i = path[path.size() - 1]
	var far := 0
	var rem := 0
	for p in pl:
		if not seen.has(p):
			rem += 1
			far = maxi(far, absi(p.x - c.x) + absi(p.y - c.y))
	if rem == 0:
		return true
	if left == 0 or far > left:
		return false
	for d in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if not in_bounds(level, n) or rk.has(n) or seen.has(n):
			continue
		seen[n] = true
		path.append(n)
		if _dfs(level, pl, rk, path, seen, left - 1):
			return true
		path.pop_back()
		seen.erase(n)
	return false

## Hint for the current path: {kind: "next"|"undo"|"done", cells: [Vector2i], back_to: int}.
## "next": the next few cells of a shortest finish. "undo": the path is a dead end; back_to is the longest prefix length that can still finish.
static func hint(level: Dictionary, path: Array) -> Dictionary:
	if is_complete(level, path):
		return {"kind": "done", "cells": []}
	var full := solve(level, path)
	if not full.is_empty():
		return {"kind": "next", "cells": full.slice(path.size(), mini(full.size(), path.size() + 3))}
	for keep in range(path.size() - 1, 0, -1):
		var pre := path.slice(0, keep)
		if not solve(level, pre).is_empty():
			return {"kind": "undo", "cells": [path[keep]], "back_to": keep}
	return {"kind": "undo", "cells": [], "back_to": 1}

## Level data check used by content validation and tests. Returns error strings.
static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var sp := spring(level)
	if not in_bounds(level, sp):
		errs.append("%s spring out of bounds" % id)
	var rk := rocks(level)
	if rk.has(sp):
		errs.append("%s spring is on a rock" % id)
	if level.plants.is_empty():
		errs.append("%s has no plants" % id)
	for p in plants(level):
		if not in_bounds(level, p) or rk.has(p) or p == sp:
			errs.append("%s plant %s is out of bounds, on a rock, or on the spring" % [id, str(p)])
	return errs
