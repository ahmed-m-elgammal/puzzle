class_name MergeRuntime
extends RefCounted
## Workbench rules: a small board, two-identical-to-next-tier merging, never silently deletes an item.

const COLS := 5
const ROWS := 4

var content: Content
var inventory: Inventory
var board: Array = []            # item_id or "" per cell
var discovered: Dictionary = {}  # item_id -> true

func setup(c: Content, inv: Inventory) -> MergeRuntime:
	content = c
	inventory = inv
	board = []
	board.resize(COLS * ROWS)
	board.fill("")
	return self

func cell_count() -> int:
	return COLS * ROWS

func first_empty() -> int:
	return board.find("")

func is_full() -> bool:
	return first_empty() < 0

func on_board(item_id: String) -> int:
	var n := 0
	for b in board:
		if b == item_id:
			n += 1
	return n

func discover(item_id: String) -> bool:
	if discovered.has(item_id):
		return false
	discovered[item_id] = true
	return true

## Moves one item from the satchel onto the board. Fails (nothing lost) if the board is full.
func bring_from_satchel(item_id: String) -> Dictionary:
	if inventory.count(item_id) < 1:
		return {"ok": false, "reason": "none_left"}
	var cell := first_empty()
	if cell < 0:
		return {"ok": false, "reason": "board_full"}
	inventory.take(item_id)
	board[cell] = item_id
	discover(item_id)
	return {"ok": true, "cell": cell}

## Moves a board item back into the satchel (the non-punitive way to free space).
func store(cell: int) -> bool:
	if cell < 0 or cell >= board.size() or board[cell] == "":
		return false
	inventory.add(board[cell])
	board[cell] = ""
	return true

func move(from: int, to: int) -> bool:
	if from == to or board[from] == "" or board[to] != "":
		return false
	board[to] = board[from]
	board[from] = ""
	return true

func can_merge(a: int, b: int) -> bool:
	if a == b or a < 0 or b < 0 or board[a] == "" or board[a] != board[b]:
		return false
	return content.next_tier_item(board[a]) != ""

## Merge result: {ok, item, cell, new_discovery} or {ok:false, reason}
func merge(a: int, b: int) -> Dictionary:
	if a == b or board[a] == "" or board[b] == "":
		return {"ok": false, "reason": "invalid"}
	if board[a] != board[b]:
		return {"ok": false, "reason": "mismatch"}
	var nxt := content.next_tier_item(board[a])
	if nxt == "":
		return {"ok": false, "reason": "max_tier"}
	board[a] = ""
	board[b] = nxt
	var fresh := discover(nxt)
	return {"ok": true, "item": nxt, "cell": b, "new_discovery": fresh}

func to_dict() -> Dictionary:
	return {"board": board.duplicate(), "discovered": discovered.keys()}

func from_dict(d: Dictionary) -> void:
	board = []
	board.resize(COLS * ROWS)
	board.fill("")
	var saved: Array = d.get("board", [])
	for i in min(saved.size(), board.size()):
		board[i] = str(saved[i])
	discovered = {}
	for k in d.get("discovered", []):
		discovered[str(k)] = true
