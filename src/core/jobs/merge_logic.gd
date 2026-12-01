class_name MergeLogic
extends RefCounted
## Rules for "Merge basket". A small board; a basket deals pieces one at a time, two matching
## pieces merge into the next tier of their chain. Nothing is ever deleted: a full board just
## means the basket waits until a pair is merged. Level data: cols/rows, queue (pieces dealt in
## order), next (item_id -> next tier item_id), goals (item_id -> count).

static func cols(level: Dictionary) -> int:
	return int(level.get("cols", 4))

static func rows(level: Dictionary) -> int:
	return int(level.get("rows", 3))

static func cell_count(level: Dictionary) -> int:
	return cols(level) * rows(level)

static func new_board(level: Dictionary) -> Array:
	var b := []
	b.resize(cell_count(level))
	b.fill("")
	return b

static func next_item(level: Dictionary, item_id: String) -> String:
	return str(level.get("next", {}).get(item_id, ""))

## The piece the basket will deal next, or "" when the queue is spent.
static func peek(level: Dictionary, dealt: int) -> String:
	var q: Array = level.get("queue", [])
	if dealt < 0 or dealt >= q.size():
		return ""
	return str(q[dealt])

## Places the next queued piece in the first empty cell. Returns the cell or -1 (no room / queue spent).
static func deal(level: Dictionary, board: Array, dealt: int) -> int:
	var piece := peek(level, dealt)
	if piece == "":
		return -1
	var cell := board.find("")
	if cell < 0:
		return -1
	board[cell] = piece
	return cell

static func can_merge(level: Dictionary, board: Array, a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or a >= board.size() or b >= board.size():
		return false
	if board[a] == "" or board[a] != board[b]:
		return false
	return next_item(level, board[a]) != ""

## Merges cell a into cell b. Returns the new item id, or "" when the merge is not allowed.
static func merge(level: Dictionary, board: Array, a: int, b: int) -> String:
	if not can_merge(level, board, a, b):
		return ""
	var nxt := next_item(level, board[a])
	board[a] = ""
	board[b] = nxt
	return nxt

static func move(board: Array, from: int, to: int) -> bool:
	if from == to or from < 0 or to < 0 or from >= board.size() or to >= board.size():
		return false
	if board[from] == "" or board[to] != "":
		return false
	board[to] = board[from]
	board[from] = ""
	return true

static func counts(board: Array) -> Dictionary:
	var out := {}
	for c in board:
		if c != "":
			out[c] = int(out.get(c, 0)) + 1
	return out

static func goal_items(level: Dictionary) -> Array:
	return level.get("goals", {}).keys()

static func have_of(level: Dictionary, board: Array, item_id: String) -> int:
	return int(counts(board).get(item_id, 0))

static func is_solved(level: Dictionary, board: Array) -> bool:
	var have := counts(board)
	for item in level.get("goals", {}):
		if int(have.get(item, 0)) < int(level.goals[item]):
			return false
	return true

## {have, need}: goal pieces made so far vs goal pieces asked for.
static func progress(level: Dictionary, board: Array) -> Dictionary:
	var have := counts(board)
	var h := 0
	var n := 0
	for item in level.get("goals", {}):
		n += int(level.goals[item])
		h += mini(int(have.get(item, 0)), int(level.goals[item]))
	return {"have": h, "need": n}

## How deep an item sits in its chain (roots are 0). -1 when the item is in no chain.
static func depth_of(level: Dictionary, item_id: String) -> int:
	var next: Dictionary = level.get("next", {})
	var produced := {}
	for k in next:
		produced[str(next[k])] = true
	var d := 0
	var cur := item_id
	# walk up to the root, then the root's depth is 0; count steps from the root instead
	var chain := [item_id]
	while produced.has(cur):
		# find a predecessor
		var pred := ""
		for k in next:
			if str(next[k]) == cur:
				pred = str(k)
				break
		if pred == "":
			break
		cur = pred
		chain.push_front(cur)
		if chain.size() > 16:
			break
	# chain[0] is now the root (or as far up as we got); depth is position in the chain
	if not next.has(chain[0]) and not produced.has(chain[0]):
		return -1
	return chain.find(item_id)

## A mergeable pair [a, b] that best helps the goals: prefer pairs whose result (or its
## descendants) is still needed, then any pair. [] when nothing can merge.
static func find_pair(level: Dictionary, board: Array) -> Array:
	var have := counts(board)
	var goals: Dictionary = level.get("goals", {})
	var best := []
	var best_score := -1
	for a in board.size():
		if board[a] == "":
			continue
		for b in range(a + 1, board.size()):
			if not can_merge(level, board, a, b):
				continue
			var nxt := next_item(level, board[a])
			var score := 0
			# walk up the chain from the result; every still-needed goal on the way adds score
			var cur := nxt
			var steps := 0
			while cur != "" and steps < 8:
				if goals.has(cur) and int(have.get(cur, 0)) < int(goals[cur]):
					score += 4 - steps
				cur = next_item(level, cur)
				steps += 1
			if score > best_score:
				best_score = score
				best = [a, b]
	return best

## What to suggest: {kind: "pair", a, b}, {kind: "deal"}, {kind: "done"} or {kind: "stuck"}.
static func next_hint(level: Dictionary, board: Array, dealt: int) -> Dictionary:
	if is_solved(level, board):
		return {"kind": "done"}
	var pair := find_pair(level, board)
	if not pair.is_empty():
		return {"kind": "pair", "a": pair[0], "b": pair[1]}
	if peek(level, dealt) != "" and board.find("") >= 0:
		return {"kind": "deal"}
	return {"kind": "stuck"}

## 3 stamps with up to 3 rejected merges, 2 with up to 8, otherwise 1.
static func stamps_for(misses: int) -> int:
	if misses <= 3:
		return 3
	if misses <= 8:
		return 2
	return 1

## Greedy proof of solvability: merge the most helpful pair when one exists, otherwise deal.
static func simulate(level: Dictionary) -> bool:
	var board := new_board(level)
	var dealt := 0
	for step in 400:
		if is_solved(level, board):
			return true
		var pair := find_pair(level, board)
		if not pair.is_empty():
			merge(level, board, pair[0], pair[1])
			continue
		if peek(level, dealt) != "" and board.find("") >= 0:
			deal(level, board, dealt)
			dealt += 1
			continue
		return false
	return false

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var c := cols(level)
	var r := rows(level)
	if c < 3 or c > 6 or r < 2 or r > 4:
		errs.append("%s board %dx%d is outside 3..6 x 2..4" % [id, c, r])
	var next: Dictionary = level.get("next", {})
	if next.is_empty():
		errs.append("%s has no merge chains" % id)
		return errs
	var produced := {}
	for k in next:
		produced[str(next[k])] = true
	var in_chain := func(item_id: String) -> bool:
		return next.has(item_id) or produced.has(item_id)
	var q: Array = level.get("queue", [])
	if q.is_empty():
		errs.append("%s has an empty basket" % id)
	for piece in q:
		if not in_chain.call(str(piece)):
			errs.append("%s basket piece %s is in no chain" % [id, piece])
	var goals: Dictionary = level.get("goals", {})
	if goals.is_empty():
		errs.append("%s has no goals" % id)
	for g in goals:
		if not in_chain.call(str(g)):
			errs.append("%s goal %s is in no chain" % [id, g])
		if int(goals[g]) < 1:
			errs.append("%s goal %s asks for nothing" % [id, g])
		if depth_of(level, str(g)) < 0:
			errs.append("%s goal %s has a broken chain" % [id, g])
	# the greedy simulation below is the real solvability proof
	if errs.is_empty() and not simulate(level):
		errs.append("%s cannot be solved by greedy play" % id)
	return errs
