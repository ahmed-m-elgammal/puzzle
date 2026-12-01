class_name ToolLogic
extends RefCounted
## Rules and solver for "Tool repair": a sliding-piece puzzle. state is a flat array, row-major; 0 is the gap.
## Piece k (1..n*n-1) belongs at index k-1; the gap belongs in the last index. A move slides one piece next to the gap into it.

static func goal(level: Dictionary) -> Array:
	var n: int = int(level.cols) * int(level.rows)
	var g := []
	for i in range(1, n):
		g.append(i)
	g.append(0)
	return g

static func is_solved(level: Dictionary, state: Array) -> bool:
	return state == goal(level)

## Indices adjacent to the gap (the pieces that can move).
static func movable(level: Dictionary, state: Array) -> Array:
	var cols: int = int(level.cols)
	var rows: int = int(level.rows)
	var z := state.find(0)
	var out := []
	var x := z % cols
	var y := z / cols
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var nx: int = x + d.x
		var ny: int = y + d.y
		if nx >= 0 and ny >= 0 and nx < cols and ny < rows:
			out.append(ny * cols + nx)
	return out

## Slides the piece at `idx` into the gap. Returns the new state, or [] when the move is illegal.
static func apply(level: Dictionary, state: Array, idx: int) -> Array:
	if not movable(level, state).has(idx):
		return []
	var s := state.duplicate()
	var z := s.find(0)
	s[z] = s[idx]
	s[idx] = 0
	return s

static func manhattan(level: Dictionary, state: Array) -> int:
	var cols: int = int(level.cols)
	var d := 0
	for i in state.size():
		var v: int = state[i]
		if v == 0:
			continue
		var gi := v - 1
		d += absi(gi % cols - i % cols) + absi(gi / cols - i / cols)
	return d

## Shortest sequence of piece indices to slide, using A* with the Manhattan heuristic. [] if already solved or unsolvable.
static func solve(level: Dictionary, state: Array) -> Array:
	if is_solved(level, state):
		return []
	var start := []
	for v in state:
		start.append(int(v))
	var best := {str(start): 0}
	var came := {}
	var open := {}   # f -> Array of states
	var f0 := manhattan(level, start)
	open[f0] = [start]
	var fmin := f0
	var guard := 0
	while guard < 400000:
		guard += 1
		while not open.has(fmin) or (open[fmin] as Array).is_empty():
			open.erase(fmin)
			if open.is_empty():
				return []
			fmin += 1
		var cur: Array = (open[fmin] as Array).pop_back()
		var ck := str(cur)
		var g: int = best[ck]
		if g + manhattan(level, cur) > fmin:
			continue
		if is_solved(level, cur):
			var moves := []
			var k := ck
			while came.has(k):
				moves.push_front(came[k].idx)
				k = came[k].prev
			return moves
		for idx in movable(level, cur):
			var nxt := apply(level, cur, idx)
			var nk := str(nxt)
			if not best.has(nk) or g + 1 < best[nk]:
				best[nk] = g + 1
				came[nk] = {"prev": ck, "idx": idx}
				var f := g + 1 + manhattan(level, nxt)
				if not open.has(f):
					open[f] = []
				(open[f] as Array).append(nxt)
	return []

## The piece number that is wrong and most useful to point at: first misplaced piece in reading order.
static func first_misplaced(state: Array) -> int:
	for i in state.size():
		if state[i] != 0 and state[i] != i + 1:
			return i
	return -1

## 3 stamps within 2 extra moves of the best, 2 within 6, otherwise 1.
static func stamps_for(level: Dictionary, moves: int) -> int:
	var best := int(level.min_moves)
	if moves <= best + 2:
		return 3
	if moves <= best + 6:
		return 2
	return 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var n: int = int(level.cols) * int(level.rows)
	var sorted: Array = (level.state as Array).duplicate()
	sorted.sort()
	var want := []
	for i in n:
		want.append(i)
	var st := []
	for v in level.state:
		st.append(int(v))
	sorted = st.duplicate()
	sorted.sort()
	if sorted != want:
		errs.append("%s state is not a permutation of 0..%d" % [id, n - 1])
	# parity: reachable iff inversions parity matches the goal's (gap in last cell)
	var inv := 0
	for i in st.size():
		for j in range(i + 1, st.size()):
			if st[i] != 0 and st[j] != 0 and st[i] > st[j]:
				inv += 1
	if inv % 2 != 0 and int(level.cols) % 2 == 1:
		errs.append("%s state is unsolvable (odd inversions)" % id)
	return errs
