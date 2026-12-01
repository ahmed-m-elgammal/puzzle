class_name NonoBoard
extends Control
## Picture by numbers board. Fill cells to match the row and column numbers and a doodle of a resident appears.
## Touch first: tap a cell, or drag across cells to paint a line. A Fill / Cross switch on the side picks what a tap does.
## Mistakes cost nothing but a stamp, and anything can be undone.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var cells: Array = []
var undo_stack: Array = []
var taps := 0
var wrong_fills := 0
var finished := false
var tool := 1                # 1 fill, 2 cross
var paint_value := -1
var painting := false
var hint_cell: Dictionary = {}
var hint_tier := 0
var hint_left := 0.0
var t := 0.0
var _grid := Rect2()
var _cell := 40.0
var _clue_w := 0.0
var _clue_h := 0.0
var _fill_btn := Rect2()
var _cross_btn := Rect2()
var _before: Array = []
var _pushed := false

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	cells = NonoLogic.new_cells(level)
	undo_stack = []
	taps = 0
	wrong_fills = 0
	finished = false
	hint_cell = {}
	painting = false
	queue_redraw()

func can_undo() -> bool:
	return not undo_stack.is_empty() and not finished

func undo() -> void:
	if undo_stack.is_empty():
		return
	cells = undo_stack.pop_back()
	queue_redraw()
	changed.emit()

func status() -> String:
	return Loc.t("job.nono.status", {"n": NonoLogic.correct_filled(level, cells), "total": NonoLogic.filled_count(level)})

func hint(tier: int) -> Dictionary:
	hint_cell = NonoLogic.next_hint(level, cells)
	if hint_cell.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_tier = tier
	hint_left = 5.0
	if hint_cell.kind == "wrong":
		return {"key": "job.nono.hint_wrong", "args": {}}
	return {"key": "job.nono.hint_cell" if tier == 1 else "job.nono.hint_row", "args": {}}

func _process(dt: float) -> void:
	t += dt
	if hint_left > 0.0:
		hint_left -= dt
		if hint_left <= 0.0:
			hint_cell = {}
	if not level.is_empty():
		if UI.redraw_due(self, dt):
			queue_redraw()

func _layout() -> void:
	var W := NonoLogic.w(level)
	var H := NonoLogic.h(level)
	var rc := NonoLogic.row_clues(level)
	var cc := NonoLogic.col_clues(level)
	var max_r := 1
	for c in rc:
		max_r = maxi(max_r, c.size())
	var max_c := 1
	for c in cc:
		max_c = maxi(max_c, c.size())
	var side := 250.0
	var avail_w := size.x - side - 40.0
	var avail_h := size.y - 20.0
	_cell = minf(minf(avail_w / (W + max_r * 0.78), avail_h / (H + max_c * 0.78)), 84.0)
	_clue_w = _cell * 0.78 * max_r
	_clue_h = _cell * 0.78 * max_c
	var total := Vector2(_clue_w + _cell * W, _clue_h + _cell * H)
	var origin := Vector2(20.0 + (avail_w - total.x) / 2.0, 10.0 + (avail_h - total.y) / 2.0)
	_grid = Rect2(origin + Vector2(_clue_w, _clue_h), Vector2(_cell * W, _cell * H))
	var bx := size.x - side
	_fill_btn = Rect2(Vector2(bx, size.y * 0.5 - 100), Vector2(side - 20, 90))
	_cross_btn = Rect2(Vector2(bx, size.y * 0.5 + 10), Vector2(side - 20, 90))

func _cell_at(p: Vector2) -> Vector2i:
	if not _grid.has_point(p):
		return Vector2i(-1, -1)
	return Vector2i(int((p.x - _grid.position.x) / _cell), int((p.y - _grid.position.y) / _cell))

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_layout()
			if _fill_btn.has_point(e.position):
				tool = 1
				Sfx.play("button")
				return
			if _cross_btn.has_point(e.position):
				tool = 2
				Sfx.play("button")
				return
			var c := _cell_at(e.position)
			if c.x < 0:
				return
			_before = cells.duplicate(true)
			_pushed = false
			var cur: int = cells[c.y][c.x]
			paint_value = 0 if cur == tool else tool
			painting = true
			taps += 1
			_apply(c)
		else:
			painting = false
	elif e is InputEventMouseMotion and painting:
		var c := _cell_at(e.position)
		if c.x >= 0:
			_apply(c)

func _apply(c: Vector2i) -> void:
	var cur: int = cells[c.y][c.x]
	if cur == paint_value:
		return
	# painting never overwrites the other mark; clearing only clears what the tool placed
	if paint_value == 0 and cur != tool:
		return
	if paint_value != 0 and cur != 0 and cur != tool:
		return
	if not _pushed:
		undo_stack.append(_before)
		_pushed = true
		if undo_stack.size() > 60:
			undo_stack.pop_front()
	cells[c.y][c.x] = paint_value
	hint_cell = {}
	Sfx.play("select" if paint_value == 1 else "button")
	Game.buzz(6)
	if paint_value == 1 and int(NonoLogic.solution(level)[c.y][c.x]) == 0:
		wrong_fills += 1
	changed.emit()
	if NonoLogic.is_solved(level, cells):
		finished = true
		painting = false
		Sfx.play("restore")
		completed.emit(taps, NonoLogic.stamps_for(wrong_fills))

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var f := get_theme_default_font()
	var W := NonoLogic.w(level)
	var H := NonoLogic.h(level)
	var rc := NonoLogic.row_clues(level)
	var cc := NonoLogic.col_clues(level)
	var col_tok: String = level.get("color", "leaf")
	var fs := int(_cell * 0.64)
	Doodle.shape(self, Doodle.round_rect_pts(_grid.grow(8), 14), "card", 3.0, 4.0, "ink", 0.9)
	for y in H:
		var line: Array = cells[y]
		var ok := NonoLogic.line_ok(rc[y], line)
		var txt := "  ".join(rc[y].map(func(n): return str(n))) if not rc[y].is_empty() else "0"
		var r := Rect2(_grid.position.x - _clue_w - 10, _grid.position.y + y * _cell, _clue_w, _cell)
		draw_string(f, r.position + Vector2(0, _cell * 0.68), txt, HORIZONTAL_ALIGNMENT_RIGHT, _clue_w, fs, Doodle.col("ink" if not ok else "pencil", 0.45 if ok else 1.0))
	for x in W:
		var col := []
		for y in H:
			col.append(cells[y][x])
		var ok := NonoLogic.line_ok(cc[x], col)
		var parts: Array = cc[x] if not cc[x].is_empty() else [0]
		for i in parts.size():
			var py: float = _grid.position.y - 12 - (parts.size() - 1 - i) * _cell * 0.78
			draw_string(f, Vector2(_grid.position.x + x * _cell, py), str(parts[i]), HORIZONTAL_ALIGNMENT_CENTER, _cell, fs, Doodle.col("ink" if not ok else "pencil", 0.45 if ok else 1.0))
	var sol := NonoLogic.solution(level)
	for y in H:
		for x in W:
			var r := Rect2(_grid.position + Vector2(x, y) * _cell, Vector2(_cell, _cell)).grow(-2)
			var v: int = cells[y][x]
			if finished:
				if int(sol[y][x]) == 1:
					Doodle.shape(self, Doodle.round_rect_pts(r.grow(1), _cell * 0.18), col_tok, float(x * 7 + y), 3.0, "ink", 0.95)
				continue
			Doodle.stroke(self, Doodle.round_rect_pts(r, _cell * 0.16), true, Doodle.col("pencil", 0.35), 2.0, float(x + y * 9))
			if v == 1:
				Doodle.shape(self, Doodle.round_rect_pts(r.grow(-1), _cell * 0.16), col_tok, float(x * 7 + y), 3.0, "ink", 0.9)
			elif v == 2:
				var c := r.get_center()
				var d := _cell * 0.2
				Doodle.line(self, c + Vector2(-d, -d), c + Vector2(d, d), Doodle.col("pencil", 0.7), 4.0, 1.0)
				Doodle.line(self, c + Vector2(d, -d), c + Vector2(-d, d), Doodle.col("pencil", 0.7), 4.0, 2.0)
	# group guides every five cells, so counting is easier
	for i in range(5, W, 5):
		draw_line(_grid.position + Vector2(i * _cell, 0), _grid.position + Vector2(i * _cell, _grid.size.y), Doodle.col("ink", 0.35), 3.0)
	for i in range(5, H, 5):
		draw_line(_grid.position + Vector2(0, i * _cell), _grid.position + Vector2(_grid.size.x, i * _cell), Doodle.col("ink", 0.35), 3.0)
	if not hint_cell.is_empty():
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		var hc := Rect2(_grid.position + Vector2(hint_cell.x, hint_cell.y) * _cell, Vector2(_cell, _cell))
		if hint_cell.kind == "missing" and hint_tier != 1:
			var row := Rect2(_grid.position + Vector2(0, hint_cell.y * _cell), Vector2(_grid.size.x, _cell))
			Doodle.stroke(self, Doodle.round_rect_pts(row, 8), true, Doodle.col("sun", 0.4 + 0.5 * pulse), 6.0, 5.0)
		else:
			Doodle.stroke(self, Doodle.round_rect_pts(hc, 8), true, Doodle.col("sun" if hint_cell.kind == "missing" else "rose", 0.5 + 0.5 * pulse), 7.0, 5.0)
	if finished:
		var rn := Loc.t("resident." + String(level.resident) + ".name")
		draw_string(f, Vector2(_grid.position.x, _grid.end.y + _cell * 0.8), Loc.t("job.nono.reveal", {"name": rn}), HORIZONTAL_ALIGNMENT_CENTER, _grid.size.x, int(_cell * 0.5), Doodle.col("leaf_dark"))
	_draw_tool_btn(_fill_btn, Loc.t("job.nono.fill"), tool == 1, true)
	_draw_tool_btn(_cross_btn, Loc.t("job.nono.cross"), tool == 2, false)

func _draw_tool_btn(r: Rect2, label: String, on: bool, is_fill: bool) -> void:
	var f := get_theme_default_font()
	Doodle.shape(self, Doodle.round_rect_pts(r, 16), "leaf" if on else "card", 11.0 if is_fill else 12.0, 4.0, "ink", 1.0)
	var ic := r.position + Vector2(r.size.y * 0.5, r.size.y * 0.5)
	if is_fill:
		Doodle.shape(self, Doodle.round_rect_pts(Rect2(ic - Vector2(16, 16), Vector2(32, 32)), 6), level.get("color", "leaf"), 3.0, 3.0)
	else:
		Doodle.line(self, ic + Vector2(-14, -14), ic + Vector2(14, 14), Doodle.col("pencil"), 5.0, 1.0)
		Doodle.line(self, ic + Vector2(14, -14), ic + Vector2(-14, 14), Doodle.col("pencil"), 5.0, 2.0)
	draw_string(f, r.position + Vector2(r.size.y, r.size.y * 0.62), label, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - r.size.y - 6, 30, Doodle.col("ink"))
