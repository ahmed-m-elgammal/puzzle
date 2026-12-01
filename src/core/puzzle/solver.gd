class_name PuzzleSolver
extends RefCounted
## Breadth-first solver. Used to validate that every authored level is solvable,
## to compute minimum moves, and to drive the Hint button.

const MAX_STATES := 200000

## Returns an Array of {obj, to} where to is a container id or "@tray". Empty array if unsolvable
## (or already complete). Check `last_solved` to tell the two apart.
var last_solved := false

func solve(start: PuzzleRuntime) -> Array:
	last_solved = false
	if start.completed or start._all_placed():
		last_solved = true
		return []
	var seen := {start.state_key(): true}
	var frontier: Array = [[start, []]]
	var visited := 0
	while not frontier.is_empty():
		var next: Array = []
		for entry in frontier:
			var rt: PuzzleRuntime = entry[0]
			var path: Array = entry[1]
			for mv in _legal_moves(rt):
				var c := rt.clone()
				var res: Dictionary
				if mv.to == "@tray":
					res = c.to_tray(mv.obj)
				else:
					res = c.place(mv.obj, mv.to)
				if not res.ok:
					continue
				var np := path.duplicate()
				np.append(mv)
				if c.completed or c._all_placed():
					last_solved = true
					return np
				var key := c.state_key()
				if seen.has(key):
					continue
				seen[key] = true
				visited += 1
				if visited > MAX_STATES:
					return []
				next.append([c, np])
		frontier = next
	return []

func _legal_moves(rt: PuzzleRuntime) -> Array:
	var out := []
	for oid in rt.exposed_objects():
		for cid in rt.container_order:
			if rt.check_place(oid, cid).ok:
				out.append({"obj": oid, "to": cid})
		if rt.check_tray(oid).ok:
			out.append({"obj": oid, "to": "@tray"})
	return out
