class_name ShelfBoard
extends Control
## Shelf Order board. Clue cards sit above the shelf. Tap a book, then another book, to swap them. A tick shows a clue that holds.
## Cards: A then B with a dotted arrow = A is somewhere left of B. A touching B = they sit side by side. A with a left bar = leftmost, right bar = rightmost.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var order: Array = []
var history: Array = []
var moves := 0
var sel := -1
var finished := false
var hint_info: Dictionary = {}
var hint_left := 0.0
var t := 0.0
var _slot_w := 100.0
var _shelf := Rect2()

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	order = level.start.duplicate()
	history = []
	moves = 0
	sel = -1
	finished = false
	hint_info = {}
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		order = history.pop_back()
		moves = maxi(0, moves - 1)
		sel = -1
		hint_info = {}

func status() -> String:
	return Loc.t("job.shelf.status", {"n": ShelfLogic.met_count(level, order), "total": level.clues.size()})

func hint(_tier: int) -> Dictionary:
	var h := ShelfLogic.hint(level, order)
	hint_info = {}
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_left = 4.0
	hint_info = {"slot": int(h.slot), "from": int(h.from)}
	return {"key": "job.shelf.hint_slot", "args": {}}

func _process(dt: float) -> void:
	t += dt
	if level.is_empty():
		return
	if hint_left > 0.0:
		hint_left -= dt
		if hint_left <= 0.0:
			hint_info = {}
	if UI.redraw_due(self, dt):
		queue_redraw()

func _layout() -> void:
	var n := int(level.n)
	_slot_w = minf((size.x - 80.0) / n, 150.0)
	var w := _slot_w * n
	_shelf = Rect2((size.x - w) / 2.0, size.y * 0.58, w, minf(size.y * 0.3, _slot_w * 1.3))

func _slot_at(p: Vector2) -> int:
	if p.y < _shelf.position.y - 40.0 or p.y > _shelf.end.y + 20.0:
		return -1
	var k := floori((p.x - _shelf.position.x) / _slot_w)
	return k if k >= 0 and k < int(level.n) else -1

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_layout()
		tap_slot(_slot_at(e.position))

func tap_slot(k: int) -> void:
	if k < 0:
		sel = -1
		return
	if sel < 0:
		sel = k
		Sfx.play("select")
		return
	if sel == k:
		sel = -1
		return
	history.append(order.duplicate())
	order = ShelfLogic.swapped(order, sel, k)
	sel = -1
	moves += 1
	hint_info = {}
	Sfx.play("place")
	changed.emit()
	if ShelfLogic.is_solved(level, order):
		finished = true
		Sfx.play("restore")
		completed.emit(moves, ShelfLogic.stamps_for(level, moves))

func _book_center(k: int) -> Vector2:
	return Vector2(_shelf.position.x + (k + 0.5) * _slot_w, _shelf.end.y - _slot_w * 0.62)

func _mini(c: Vector2, b: int, sz: float) -> void:
	ItemArt.draw(self, "book", level.colors[b - 1], c, sz, float(b))

func _draw_clue(c: Dictionary, r: Rect2, ok: bool) -> void:
	Doodle.shape(self, Doodle.round_rect_pts(r, 14), "leaf" if ok else "card", float(r.position.x), 3.0, "ink", 0.95)
	var sz := minf(r.size.y * 0.7, 56.0)
	var cy := r.get_center().y
	var cx := r.get_center().x
	match str(c.t):
		"left":
			_mini(Vector2(cx - r.size.x * 0.28, cy), int(c.a), sz)
			_mini(Vector2(cx + r.size.x * 0.28, cy), int(c.b), sz)
			for i in 3:
				Doodle.circle(self, Vector2(cx - 12 + i * 12, cy), 3.0, "ink", float(i), 2.0)
			Doodle.line(self, Vector2(cx + 10, cy - 8), Vector2(cx + 20, cy), Doodle.col("ink"), 3.0, 1.0)
			Doodle.line(self, Vector2(cx + 10, cy + 8), Vector2(cx + 20, cy), Doodle.col("ink"), 3.0, 2.0)
		"next":
			_mini(Vector2(cx - sz * 0.45, cy), int(c.a), sz)
			_mini(Vector2(cx + sz * 0.45, cy), int(c.b), sz)
			Doodle.line(self, Vector2(cx - sz * 0.6, cy + sz * 0.62), Vector2(cx + sz * 0.6, cy + sz * 0.62), Doodle.col("ink"), 4.0, 3.0)
		"first":
			_mini(Vector2(cx + 8, cy), int(c.a), sz)
			Doodle.line(self, Vector2(r.position.x + 14, cy - sz * 0.5), Vector2(r.position.x + 14, cy + sz * 0.5), Doodle.col("ink"), 5.0, 4.0)
		"last":
			_mini(Vector2(cx - 8, cy), int(c.a), sz)
			Doodle.line(self, Vector2(r.end.x - 14, cy - sz * 0.5), Vector2(r.end.x - 14, cy + sz * 0.5), Doodle.col("ink"), 5.0, 5.0)
	if ok:
		Doodle.circle(self, Vector2(r.end.x - 4, r.position.y + 4), 11.0, "sun", 6.0, 3.0)

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var n := int(level.n)
	var clues: Array = level.clues
	var per_row := mini(clues.size(), 4)
	var rows_n := ceili(float(clues.size()) / per_row)
	var cw := minf((size.x - 60.0) / per_row, 210.0)
	var ch := minf((_shelf.position.y - 70.0) / rows_n - 10.0, 80.0)
	for i in clues.size():
		var rx := (size.x - cw * per_row) / 2.0 + (i % per_row) * cw
		var ry := 14.0 + (i / per_row) * (ch + 10.0)
		_draw_clue(clues[i], Rect2(rx + 5, ry, cw - 10, ch), ShelfLogic.clue_ok(order, clues[i]))
	Doodle.shape(self, Doodle.rect_pts(Rect2(_shelf.position.x - 16, _shelf.end.y - 14, _shelf.size.x + 32, 22)), "wood", 3.0, 4.0)
	Doodle.shape(self, Doodle.rect_pts(Rect2(_shelf.position.x - 16, _shelf.position.y - 30, _shelf.size.x + 32, _shelf.size.y + 8)), "paper_dark", 4.0, 3.5, "ink", 0.35)
	for k in n:
		var c := _book_center(k)
		var b := int(order[k])
		var lift := -14.0 if sel == k else 0.0
		_mini(c + Vector2(0, lift), b, _slot_w * 0.9)
		if sel == k:
			Doodle.stroke(self, Doodle.round_rect_pts(Rect2(c.x - _slot_w * 0.45, c.y - _slot_w * 0.55 + lift, _slot_w * 0.9, _slot_w * 1.1), 12), true, Doodle.col("sun"), 5.0, 8.0)
	if not hint_info.is_empty():
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		for k in [int(hint_info.slot), int(hint_info.from)]:
			var c := _book_center(k)
			Doodle.stroke(self, Doodle.round_rect_pts(Rect2(c.x - _slot_w * 0.47, c.y - _slot_w * 0.57, _slot_w * 0.94, _slot_w * 1.14), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)

func _end_stroke_for_test() -> void:
	if ShelfLogic.is_solved(level, order):
		finished = true
		completed.emit(moves, ShelfLogic.stamps_for(level, moves))
