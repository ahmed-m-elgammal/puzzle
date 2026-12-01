class_name MergeBoard
extends Control
## "Merge basket" job board: the basket deals pieces one at a time onto a small grid.
## Drag (or tap-select then tap-target) two matching pieces together to merge them up their
## chain until every goal piece is made. Nothing is ever deleted: a full board only means the
## basket waits. Wrong drops just cost a stamp.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var content: Content
var board: Array = []
var dealt := 0
var discovered := {}
var misses := 0
var steps := 0
var finished := false
var selected := -1
var press_cell := -1
var dragging := false
var drag_pos := Vector2.ZERO
var pop := {}                 # cell -> pop life
var history: Array = []       # undo snapshots {board, dealt, misses}
var hint_a := -1
var hint_b := -1
var hint_basket := false
var hint_left := 0.0
var flash := ""
var flash_left := 0.0
var t := 0.0
var _cells: Array = []        # [Rect2]
var _basket := Rect2()
var _goals := Rect2()

func setup(lv: Dictionary, c: Content) -> void:
	level = lv
	content = c
	restart()

func restart() -> void:
	board = MergeLogic.new_board(level)
	dealt = 0
	discovered = {}
	misses = 0
	steps = 0
	finished = false
	selected = -1
	press_cell = -1
	dragging = false
	pop = {}
	history = []
	hint_a = -1
	hint_b = -1
	hint_basket = false
	flash = ""
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty()

func undo() -> void:
	if history.is_empty():
		return
	var s: Dictionary = history.pop_back()
	board = s.board
	dealt = s.dealt
	misses = s.misses
	selected = -1
	Sfx.play("button")
	queue_redraw()

func _save_state() -> void:
	history.append({"board": board.duplicate(), "dealt": dealt, "misses": misses})
	if history.size() > 60:
		history.pop_front()

func status() -> String:
	var p := MergeLogic.progress(level, board)
	return Loc.t("job.merge.status", {"n": p.have, "total": p.need})

func hint(tier: int) -> Dictionary:
	var h := MergeLogic.next_hint(level, board, dealt)
	hint_a = -1
	hint_b = -1
	hint_basket = false
	match h.kind:
		"pair":
			hint_a = h.a
			hint_b = h.b
			hint_left = 5.0
			return {"key": "job.merge.hint_pair", "args": {}}
		"deal":
			hint_basket = true
			hint_left = 5.0
			return {"key": "job.merge.hint_deal", "args": {}}
	return {"key": "puzzle.no_hint", "args": {}}

func _process(dt: float) -> void:
	t += dt
	if hint_left > 0.0:
		hint_left -= dt
		if hint_left <= 0.0:
			hint_a = -1
			hint_b = -1
			hint_basket = false
	if flash_left > 0.0:
		flash_left -= dt
	for k in pop.keys():
		pop[k] = maxf(0.0, pop[k] - dt * 3.0)
		if pop[k] == 0.0:
			pop.erase(k)
	if UI.redraw_due(self, dt):
		queue_redraw()

func _layout() -> void:
	var cs: int = MergeLogic.cols(level)
	var rs: int = MergeLogic.rows(level)
	var cell := minf((size.x * 0.46) / cs, (size.y - 40.0) / rs)
	var ox := 30.0
	var oy := (size.y - rs * cell) / 2.0
	_cells = []
	for i in cs * rs:
		_cells.append(Rect2(ox + (i % cs) * cell, oy + (i / cs) * cell, cell, cell))
	var rx := ox + cs * cell + 50.0
	_goals = Rect2(rx, 10.0, size.x - rx - 30.0, size.y * 0.5)
	_basket = Rect2(rx + 40.0, size.y * 0.58, 260.0, 240.0)

func _cell_at(p: Vector2) -> int:
	for i in _cells.size():
		if _cells[i].has_point(p):
			return i
	return -1

func _say(text: String) -> void:
	flash = text
	flash_left = 2.4

func _deal() -> void:
	if finished:
		return
	if MergeLogic.peek(level, dealt) == "":
		return
	_save_state()
	var cell := MergeLogic.deal(level, board, dealt)
	if cell < 0:
		history.pop_back()
		misses += 1
		rejected.emit("reject.merge_full")
		Sfx.play("invalid")
		return
	dealt += 1
	steps += 1
	pop[cell] = 1.0
	Sfx.play("place")
	changed.emit()
	_check_done()

func _try_drop(src: int, dst: int) -> void:
	if src == dst or finished:
		return
	if dst < 0:
		return
	if board[dst] == "":
		_save_state()
		if MergeLogic.move(board, src, dst):
			steps += 1
			Sfx.play("place")
			changed.emit()
		else:
			history.pop_back()
		return
	if board[dst] == board[src]:
		_save_state()
		var nxt := MergeLogic.merge(level, board, src, dst)
		if nxt == "":
			history.pop_back()
			misses += 1
			rejected.emit("reject.merge_max")
			Sfx.play("invalid")
			return
		steps += 1
		pop[dst] = 1.0
		var fresh := not discovered.has(nxt)
		discovered[nxt] = true
		Sfx.play("discover" if fresh else "merge")
		if fresh:
			_say(Loc.t("job.merge.new", {"name": Loc.t(content.item(nxt).get("name_key", ""))}))
		changed.emit()
		_check_done()
	else:
		misses += 1
		rejected.emit("reject.merge_mismatch")
		Sfx.play("invalid")

func _check_done() -> void:
	if not finished and MergeLogic.is_solved(level, board):
		finished = true
		completed.emit(steps, MergeLogic.stamps_for(misses))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			press_cell = _cell_at(e.position)
			drag_pos = e.position
			dragging = false
			if press_cell < 0 and _basket.has_point(e.position):
				_deal()
			elif press_cell >= 0 and board[press_cell] == "":
				press_cell = -1
				_tap_empty(e.position)
		else:
			if dragging and press_cell >= 0:
				var dst := _cell_at(e.position)
				var src := press_cell
				dragging = false
				press_cell = -1
				selected = -1
				if dst >= 0:
					_try_drop(src, dst)
			elif press_cell >= 0:
				var c := press_cell
				press_cell = -1
				_tap_cell(c)
			dragging = false
	elif e is InputEventMouseMotion and press_cell >= 0:
		if not dragging and e.position.distance_to(drag_pos) > 18.0:
			dragging = true
			selected = press_cell
		drag_pos = e.position

func _tap_empty(_p: Vector2) -> void:
	selected = -1

func _tap_cell(cell: int) -> void:
	if selected < 0:
		if board[cell] != "":
			selected = cell
			Sfx.play("select")
	elif selected == cell:
		selected = -1
	else:
		var src := selected
		selected = -1
		_try_drop(src, cell)

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
	# grid cells
	for i in _cells.size():
		var inner: Rect2 = _cells[i].grow(-10)
		var is_pair: bool = (i == hint_a or i == hint_b) and hint_left > 0.0
		var can := selected >= 0 and selected != i and MergeLogic.can_merge(level, board, selected, i)
		Doodle.shape(self, Doodle.round_rect_pts(inner, 18), "card", float(i) + 2.0, 3.0, "ink", 0.55)
		if can or is_pair:
			Doodle.stroke(self, Doodle.round_rect_pts(inner.grow(4), 20), true, Doodle.col("sun", 0.4 + 0.5 * pulse), 7.0, 4.0)
	# pieces
	for i in board.size():
		if board[i] == "" or (dragging and i == press_cell):
			continue
		_draw_item(i, board[i], _cells[i].get_center())
	if dragging and press_cell >= 0:
		_draw_item(press_cell, board[press_cell], drag_pos + Vector2(0, -24), 1.15)
	# goals
	var gf := get_theme_default_font()
	var gy := _goals.position.y + 30.0
	for item in MergeLogic.goal_items(level):
		var need: int = int(level.goals[item])
		var have: int = mini(MergeLogic.have_of(level, board, item), need)
		var it: Dictionary = content.item(item)
		var met := have >= need
		ItemArt.draw(self, it.get("shape", "flower"), it.get("color", "leaf"), Vector2(_goals.position.x + 70, gy + 55), 96.0, float(abs(item.hash()) % 97), 1.0 if met else 0.95)
		var nm := Loc.t(it.get("name_key", ""))
		draw_string(gf, Vector2(_goals.position.x + 140, gy + 48), nm, HORIZONTAL_ALIGNMENT_LEFT, _goals.size.x - 150, 56, Doodle.col("ink"))
		draw_string(gf, Vector2(_goals.position.x + 140, gy + 108), "%d/%d" % [have, need], HORIZONTAL_ALIGNMENT_LEFT, _goals.size.x - 150, 48, Doodle.col("leaf_dark" if met else "pencil"))
		gy += 150.0
	# basket
	var bcol := "sun" if hint_basket and hint_left > 0.0 else "wood"
	Doodle.shape(self, Doodle.round_rect_pts(_basket, 26), "card", 5.0, 5.0, bcol, 0.9)
	var nxt := MergeLogic.peek(level, dealt)
	if nxt != "":
		var nit: Dictionary = content.item(nxt)
		ItemArt.draw(self, nit.get("shape", "flower"), nit.get("color", "leaf"), _basket.get_center() + Vector2(0, -20), 130.0, float(abs(nxt.hash()) % 97))
		var left: int = level.queue.size() - dealt
		draw_string(gf, _basket.position + Vector2(0, _basket.size.y - 24), "x%d" % left, HORIZONTAL_ALIGNMENT_CENTER, _basket.size.x, 52, Doodle.col("pencil"))
	else:
		draw_string(gf, _basket.get_center() + Vector2(-100, 20), "-", HORIZONTAL_ALIGNMENT_CENTER, 200, 52, Doodle.col("pencil"))
	# flash line
	if flash_left > 0.0:
		draw_string(gf, Vector2(30, size.y - 70), flash, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5, 56, Doodle.col("leaf_dark"))

func _draw_item(i: int, id: String, c: Vector2, extra: float = 1.0) -> void:
	var it: Dictionary = content.item(id)
	var r: Rect2 = _cells[i]
	var s: float = (r.size.x - 30.0) * extra
	if pop.has(i):
		s *= 1.0 + 0.3 * sin(pop[i] * PI)
	if i == selected:
		Doodle.stroke(self, Doodle.ellipse_pts(c, s * 0.62, s * 0.62, 20), true, Doodle.col("highlight"), 7.0, 6.0)
	ItemArt.draw(self, it.get("shape", "flower"), it.get("color", "leaf"), c, s, float(abs(id.hash()) % 97))
	for k in int(it.get("merge_tier", 1)):
		Doodle.circle(self, c + Vector2(-s * 0.42 + k * 16, s * 0.46), 6.0, "sun", float(k), 2.5)
