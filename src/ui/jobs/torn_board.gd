class_name TornBoard
extends Control
## Torn Page board. Tap a piece to turn it a quarter turn. Drag a piece onto another to swap them.
## Each piece has a zigzag torn edge: it belongs on the top of its piece when the page is whole again.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var st: Dictionary = {}
var history: Array = []
var moves := 0
var finished := false
var press := -1
var press_pos := Vector2.ZERO
var drag_pos := Vector2.ZERO
var hint_info: Dictionary = {}
var hint_left := 0.0
var t := 0.0
var _cs := 100.0
var _origin := Vector2.ZERO

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	st = TornLogic.new_state(level)
	history = []
	moves = 0
	finished = false
	press = -1
	hint_info = {}
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		st = history.pop_back()
		moves = maxi(0, moves - 1)
		hint_info = {}

func status() -> String:
	return Loc.t("job.torn.status", {"n": TornLogic.placed_count(st), "total": st.slots.size()})

func hint(_tier: int) -> Dictionary:
	var h := TornLogic.hint(st)
	hint_info = {}
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_left = 4.0
	hint_info = {"slot": int(h.slot), "other": int(h.other)}
	return {"key": "job.torn.hint_swap" if h.kind == "swap" else "job.torn.hint_turn", "args": {}}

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
	var cols := int(level.cols)
	var rows := int(level.rows)
	_cs = minf((size.y - 24.0) / rows, (size.x - 60.0) / cols)
	_origin = (size - Vector2(cols, rows) * _cs) / 2.0

func _slot_at(p: Vector2) -> int:
	var q := (p - _origin) / _cs
	var x := floori(q.x)
	var y := floori(q.y)
	if x < 0 or y < 0 or x >= int(level.cols) or y >= int(level.rows):
		return -1
	return y * int(level.cols) + x

func _center(i: int) -> Vector2:
	var cols := int(level.cols)
	return _origin + (Vector2(i % cols, i / cols) + Vector2(0.5, 0.5)) * _cs

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_layout()
		if e.pressed:
			press = _slot_at(e.position)
			press_pos = e.position
			drag_pos = e.position
		elif press >= 0:
			var to := _slot_at(e.position)
			var from := press
			press = -1
			if to < 0:
				return
			if to == from:
				_commit(TornLogic.turned(st, from))
			else:
				_commit(TornLogic.swapped(st, from, to))
	elif e is InputEventMouseMotion and press >= 0:
		drag_pos = e.position
		queue_redraw()

func _commit(ns: Dictionary) -> void:
	history.append(st)
	st = ns
	moves += 1
	hint_info = {}
	Sfx.play("place")
	Game.buzz(6)
	changed.emit()
	if TornLogic.is_solved(st):
		finished = true
		Sfx.play("restore")
		completed.emit(moves, TornLogic.stamps_for(level, moves))

func _draw_piece(c: Vector2, piece: int, rot: int, ok: bool, lift: bool) -> void:
	var h := _cs * 0.5 - 4.0
	draw_set_transform(c, rot * PI / 2.0, Vector2.ONE)
	var r := Rect2(Vector2(-h, -h), Vector2(h, h) * 2.0)
	Doodle.shape(self, Doodle.rect_pts(r), "sun" if lift else "card", float(piece) + 3.0, 3.5, "ink", 1.0)
	# torn top edge: a zigzag line along the top
	var zz := PackedVector2Array()
	for i in 9:
		zz.append(Vector2(-h + i * h / 4.0, -h + (6.0 if i % 2 == 0 else -2.0)))
	Doodle.stroke(self, zz, false, Doodle.col("rose"), 5.0, float(piece))
	var sp: Array = level.shapes[piece]
	ItemArt.draw(self, sp[0], sp[1], Vector2(0, 8), _cs * 0.55, float(piece))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if ok:
		Doodle.stroke(self, Doodle.round_rect_pts(Rect2(c - Vector2(h, h) + Vector2(5, 5), Vector2(h, h) * 2.0 - Vector2(10, 10)), 8), true, Doodle.col("leaf_dark", 0.8), 3.5, 2.0)

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var cols := int(level.cols)
	var rows := int(level.rows)
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(_origin - Vector2(14, 14), Vector2(cols, rows) * _cs + Vector2(28, 28)), 22), "paper_dark", 3.0, 5.0, "ink", 0.5)
	for i in st.slots.size():
		if i == press:
			continue
		_draw_piece(_center(i), int(st.slots[i]), int(st.rots[i]), int(st.slots[i]) == i and int(st.rots[i]) == 0, false)
	if press >= 0:
		_draw_piece(drag_pos, int(st.slots[press]), int(st.rots[press]), false, true)
	if not hint_info.is_empty():
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		for k in [int(hint_info.slot), int(hint_info.other)]:
			var c := _center(k)
			Doodle.stroke(self, Doodle.round_rect_pts(Rect2(c - Vector2(_cs, _cs) * 0.47, Vector2(_cs, _cs) * 0.94), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)

func _end_stroke_for_test() -> void:
	if TornLogic.is_solved(st):
		finished = true
		completed.emit(moves, TornLogic.stamps_for(level, moves))
