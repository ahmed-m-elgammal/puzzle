class_name RouteBoard
extends Control
## Route and connect board. Drag from a flower to its partner to lay stepping stones. Drag back over your own path to undo steps.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var paths: Dictionary = {}
var history: Array = []
var strokes := 0
var finished := false
var drag_color := 0
var drag_pre: Dictionary = {}
var last_cell := -1
var warned := false
var hint_info: Dictionary = {}
var hint_left := 0.0
var t := 0.0
var _cs := 100.0
var _origin := Vector2.ZERO

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	paths = {}
	history = []
	strokes = 0
	finished = false
	drag_color = 0
	hint_info = {}
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		paths = history.pop_back()
		strokes = maxi(0, strokes - 1)
		hint_info = {}

func status() -> String:
	return Loc.t("job.route.status", {"n": RouteLogic.connected_count(level, paths), "total": level.pairs.size()})

func hint(tier: int) -> Dictionary:
	var h := RouteLogic.hint(level, paths)
	hint_info = {}
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_left = 4.0
	if h.reset:
		hint_info = {"cells": [h.first], "tier": 0, "color": h.blocker}
		return {"key": "job.route.hint_reset", "args": {}}
	if tier == 1:
		hint_info = {"cells": h.cells, "tier": 1, "color": h.color}
		return {"key": "job.route.hint_path", "args": {}}
	var p := RouteLogic.pair_of(level, h.color)
	hint_info = {"cells": [RouteLogic.idx(level, int(p.a[0]), int(p.a[1])), RouteLogic.idx(level, int(p.b[0]), int(p.b[1]))], "tier": 0, "color": h.color}
	return {"key": "job.route.hint_pair", "args": {}}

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
	var gp := Vector2(cols, rows) * _cs
	_origin = (size - gp) / 2.0

func _cell_at(p: Vector2) -> int:
	var q := (p - _origin) / _cs
	var x := floori(q.x)
	var y := floori(q.y)
	if x < 0 or y < 0 or x >= int(level.cols) or y >= int(level.rows):
		return -1
	return y * int(level.cols) + x

func _center(i: int) -> Vector2:
	var c := RouteLogic.cell_xy(level, i)
	return _origin + (Vector2(c) + Vector2(0.5, 0.5)) * _cs

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			var c := _cell_at(e.position)
			if c < 0:
				return
			var b := RouteLogic.begin(level, paths, c)
			if b.is_empty():
				return
			drag_pre = paths
			paths = b.paths
			drag_color = b.color
			last_cell = c
			warned = false
			hint_info = {}
			Sfx.play("select")
		else:
			_end_stroke()
	elif e is InputEventMouseMotion and drag_color != 0:
		var c := _cell_at(e.position)
		if c >= 0 and c != last_cell:
			_walk_to(c)

func _walk_to(target: int) -> void:
	var guard := 0
	while last_cell != target and guard < 40:
		guard += 1
		var a := RouteLogic.cell_xy(level, last_cell)
		var b := RouteLogic.cell_xy(level, target)
		var step := a
		if a.x != b.x:
			step.x += signi(b.x - a.x)
		else:
			step.y += signi(b.y - a.y)
		var ni := RouteLogic.idx(level, step.x, step.y)
		var r := RouteLogic.extend(level, paths, drag_color, ni)
		if r.ok:
			paths = r.paths
			last_cell = ni
			Game.buzz(6)
		else:
			if r.reason != "" and not warned:
				warned = true
				rejected.emit(r.reason)
				Sfx.play("invalid")
			return

func _end_stroke() -> void:
	if drag_color == 0:
		return
	drag_color = 0
	if paths == drag_pre:
		return
	history.append(drag_pre)
	strokes += 1
	changed.emit()
	if RouteLogic.is_solved(level, paths):
		finished = true
		Sfx.play("restore")
		completed.emit(strokes, RouteLogic.stamps_for(level, strokes))

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var cols := int(level.cols)
	var rows := int(level.rows)
	var gp := Vector2(cols, rows) * _cs
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(_origin - Vector2(14, 14), gp + Vector2(28, 28)), 22), "leaf", 3.0, 5.0, "ink", 0.3)
	for y in rows:
		for x in cols:
			var r := Rect2(_origin + Vector2(x, y) * _cs + Vector2(3, 3), Vector2(_cs - 6, _cs - 6))
			Doodle.shape(self, Doodle.round_rect_pts(r, 10), "clay" if (x + y) % 2 == 0 else "paper_dark", float(x * 5 + y), 2.5, "pencil", 0.35 if (x + y) % 2 == 0 else 0.7)
	for c in paths:
		var pa: Array = paths[c]
		var k: Dictionary = RouteLogic.KINDS[int(c) - 1]
		for j in pa.size():
			var p := _center(pa[j])
			if j > 0:
				Doodle.line(self, _center(pa[j - 1]), p, Doodle.col(k.ink), _cs * 0.3, float(j + int(c)))
		for j in pa.size():
			Doodle.circle(self, _center(pa[j]), _cs * 0.2, k.ink, float(j), 3.0)
	var ends := RouteLogic.endpoints(level)
	for i in ends:
		var k: Dictionary = RouteLogic.KINDS[int(ends[i]) - 1]
		var linked := RouteLogic.pair_linked(level, paths, int(ends[i]))
		Doodle.circle(self, _center(i), _cs * 0.42, "card", float(i), 4.0)
		ItemArt.draw(self, k.shape, k.color, _center(i), _cs * 0.62, float(i))
		if linked:
			Doodle.stroke(self, Doodle.ellipse_pts(_center(i), _cs * 0.48, _cs * 0.48, 16), true, Doodle.col("leaf_dark"), 6.0, 2.0)
	if not hint_info.is_empty():
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		for i in hint_info.cells:
			Doodle.stroke(self, Doodle.round_rect_pts(Rect2(_center(i) - Vector2(_cs, _cs) * 0.46, Vector2(_cs, _cs) * 0.92), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)

## Test helper: runs the end-of-stroke check after paths were set directly.
func _end_stroke_for_test() -> void:
	if RouteLogic.is_solved(level, paths):
		finished = true
		completed.emit(strokes, RouteLogic.stamps_for(level, strokes))
