class_name NonoLogic
extends RefCounted
## Rules for "Picture by numbers" (nonogram). level.rows is a list of strings, "#" filled and "." empty.
## Player cells: 0 empty, 1 filled, 2 crossed (a note to self, ignored when checking). Solved when the filled cells equal the picture.
## Every shipped picture can be solved by line logic alone (no guessing), which validate() proves.

static func w(level: Dictionary) -> int:
	return String(level.rows[0]).length()

static func h(level: Dictionary) -> int:
	return level.rows.size()

static func solution(level: Dictionary) -> Array:
	var g := []
	for r in level.rows:
		var row := []
		for ch in String(r):
			row.append(1 if ch == "#" else 0)
		g.append(row)
	return g

static func clue_of(line: Array) -> Array:
	var out := []
	var c := 0
	for v in line:
		if int(v) == 1:
			c += 1
		elif c > 0:
			out.append(c)
			c = 0
	if c > 0:
		out.append(c)
	return out

static func row_clues(level: Dictionary) -> Array:
	var out := []
	for row in solution(level):
		out.append(clue_of(row))
	return out

static func col_clues(level: Dictionary) -> Array:
	var sol := solution(level)
	var out := []
	for x in w(level):
		var col := []
		for y in h(level):
			col.append(sol[y][x])
		out.append(clue_of(col))
	return out

static func filled_count(level: Dictionary) -> int:
	var n := 0
	for r in level.rows:
		n += String(r).count("#")
	return n

static func new_cells(level: Dictionary) -> Array:
	var g := []
	for y in h(level):
		var row := []
		row.resize(w(level))
		row.fill(0)
		g.append(row)
	return g

static func is_solved(level: Dictionary, cells: Array) -> bool:
	var sol := solution(level)
	for y in h(level):
		for x in w(level):
			if (int(cells[y][x]) == 1) != (int(sol[y][x]) == 1):
				return false
	return true

static func correct_filled(level: Dictionary, cells: Array) -> int:
	var sol := solution(level)
	var n := 0
	for y in h(level):
		for x in w(level):
			if int(cells[y][x]) == 1 and int(sol[y][x]) == 1:
				n += 1
	return n

## Whether the player's filled cells in one line already match its clue (used to dim finished clues).
static func line_ok(clue: Array, line: Array) -> bool:
	var norm := []
	for v in line:
		norm.append(1 if int(v) == 1 else 0)
	return clue_of(norm) == clue

## A gentle hint: a wrongly filled cell first, otherwise the first missing cell. {} when solved.
static func next_hint(level: Dictionary, cells: Array) -> Dictionary:
	var sol := solution(level)
	for y in h(level):
		for x in w(level):
			if int(cells[y][x]) == 1 and int(sol[y][x]) == 0:
				return {"kind": "wrong", "x": x, "y": y}
	for y in h(level):
		for x in w(level):
			if int(cells[y][x]) != 1 and int(sol[y][x]) == 1:
				return {"kind": "missing", "x": x, "y": y}
	return {}

## 3 stamps with at most two wrong fills along the way, 2 with up to six, otherwise 1. Wrong fills are free to undo.
static func stamps_for(wrong_fills: int) -> int:
	if wrong_fills <= 2:
		return 3
	if wrong_fills <= 6:
		return 2
	return 1

# ---- line solver (validation) ----
static func _arrangements(clue: Array, n: int) -> Array:
	var res := []
	_rec(clue, 0, n, 0, [], res)
	return res

static func _rec(clue: Array, i: int, n: int, pos: int, cur: Array, res: Array) -> void:
	if i == clue.size():
		var line := cur.duplicate()
		while line.size() < n:
			line.append(0)
		res.append(line)
		return
	var b: int = clue[i]
	for s in range(pos, n - b + 1):
		var nxt := cur.duplicate()
		while nxt.size() < s:
			nxt.append(0)
		for k in b:
			nxt.append(1)
		if i < clue.size() - 1:
			nxt.append(0)
		_rec(clue, i + 1, n, nxt.size(), nxt, res)

## Solves by repeated line logic. Returns the grid with -1 for cells still unknown.
static func solve_by_lines(level: Dictionary) -> Array:
	var W := w(level)
	var H := h(level)
	var rc := row_clues(level)
	var cc := col_clues(level)
	var g := []
	for y in H:
		var row := []
		row.resize(W)
		row.fill(-1)
		g.append(row)
	var changed := true
	while changed:
		changed = false
		for y in H:
			changed = _line_pass(g, rc[y], W, func(i): return g[y][i], func(i, v): g[y][i] = v) or changed
		for x in W:
			changed = _line_pass(g, cc[x], H, func(i): return g[i][x], func(i, v): g[i][x] = v) or changed
	return g

static func _line_pass(_g: Array, clue: Array, n: int, getter: Callable, setter: Callable) -> bool:
	var ok := []
	for a in _arrangements(clue, n):
		var fits := true
		for i in n:
			var k: int = getter.call(i)
			if k != -1 and k != a[i]:
				fits = false
				break
		if fits:
			ok.append(a)
	var changed := false
	for i in n:
		if int(getter.call(i)) != -1 or ok.is_empty():
			continue
		var v: int = ok[0][i]
		var same := true
		for a in ok:
			if a[i] != v:
				same = false
				break
		if same:
			setter.call(i, v)
			changed = true
	return changed

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	if level.rows.is_empty():
		return ["%s has no picture" % id]
	for r in level.rows:
		if String(r).length() != w(level):
			errs.append("%s rows have different lengths" % id)
			return errs
		for ch in String(r):
			if ch != "#" and ch != ".":
				errs.append("%s picture has a bad character" % id)
	if int(level.min_moves) != filled_count(level):
		errs.append("%s min_moves must equal the number of filled cells" % id)
	if w(level) > 10 or h(level) > 8:
		errs.append("%s picture is too big for a phone screen" % id)
	var g := solve_by_lines(level)
	var sol := solution(level)
	for y in h(level):
		for x in w(level):
			if int(g[y][x]) != int(sol[y][x]):
				errs.append("%s cannot be solved by line logic alone (cell %d,%d)" % [id, x, y])
				return errs
	if not level.has("resident") or String(level.resident) == "":
		errs.append("%s has no resident to reveal" % id)
	return errs
