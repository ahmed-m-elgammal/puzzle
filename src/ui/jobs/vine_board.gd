class_name VineBoard
extends Control
## Vine Trail board. Press the sprout (or any leaf of the vine) and drag through side-by-side tiles to grow the vine over every
## open tile. Drag back over the vine to pull it in. Stones are skipped.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var path: Array = []
var history: Array = []
var strokes := 0
var finished := false
var dragging := false
var warned := false
var hint_info: Dictionary = {}
var hint_left := 0.0
var t := 0.0
var _cs := 100.0
var _origin := Vector2.ZERO
var _pre: Array = []

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	path = VineLogic.new_path(level)
	history = []
	strokes = 0
	finished = false
	dragging = false
	hint_info = {}
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		path = history.pop_back()
		strokes = maxi(0, strokes - 1)
		hint_info = {}

func status() -> String:
	return Loc.t("job.vine.status", {"n": path.size(), "total": VineLogic.open_count(level)})

func hint(_tier: int) -> Dictionary:
	var h := VineLogic.hint(level, path)
	hint_info = {}
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_left = 4.0
	if h.has("back_to"):
		hint_info = {"cell": int(h.back_to)}
		return {"key": "job.vine.hint_back", "args": {}}
	hint_info = {"cell": int(h.next)}
	return {"key": "job.vine.hint_next", "args": {}}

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

func _cell_at(p: Vector2) -> int:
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
		if e.pressed:
			var c := _cell_at(e.position)
			if c >= 0 and path.has(c):
				_pre = path.duplicate()
				path = VineLogic.cut_to(path, c)
				dragging = true
				warned = false
				hint_info = {}
				Sfx.play("select")
		else:
			_end_stroke()
	elif e is InputEventMouseMotion and dragging:
		var c := _cell_at(e.position)
		if c >= 0 and c != path[path.size() - 1]:
			_walk_to(c)

func _walk_to(target: int) -> void:
	var guard := 0
	var cols := int(level.cols)
	while path[path.size() - 1] != target and guard < 20:
		guard += 1
		var head: int = path[path.size() - 1]
		var hx := head % cols
		var hy := head / cols
		var tx := target % cols
		var ty := target / cols
		var nx := hx
		var ny := hy
		if hx != tx:
			nx += signi(tx - hx)
		else:
			ny += signi(ty - hy)
		var r := VineLogic.step(level, path, ny * cols + nx)
		if r.ok:
			path = r.path
			Game.buzz(6)
		else:
			if r.reason != "" and not warned:
				warned = true
				rejected.emit(r.reason)
				Sfx.play("invalid")
			return

func _end_stroke() -> void:
	if not dragging:
		return
	dragging = false
	if path == _pre:
		return
	history.append(_pre)
	strokes += 1
	changed.emit()
	if VineLogic.is_solved(level, path):
		finished = true
		Sfx.play("restore")
		completed.emit(strokes, VineLogic.stamps_for(level, strokes))

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var cols := int(level.cols)
	var rows := int(level.rows)
	var gp := Vector2(cols, rows) * _cs
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(_origin - Vector2(14, 14), gp + Vector2(28, 28)), 22), "leaf", 3.0, 5.0, "ink", 0.3)
	var on_vine := {}
	for i in path:
		on_vine[i] = true
	for y in rows:
		for x in cols:
			var i := y * cols + x
			var r := Rect2(_origin + Vector2(x, y) * _cs + Vector2(3, 3), Vector2(_cs - 6, _cs - 6))
			if VineLogic.is_blocked(level, i):
				Doodle.shape(self, Doodle.ellipse_pts(r.get_center(), _cs * 0.36, _cs * 0.3, 10), "paper_dark", float(i), 3.5, "ink", 0.9)
				Doodle.line(self, r.get_center() + Vector2(-_cs * 0.12, -_cs * 0.05), r.get_center() + Vector2(_cs * 0.1, -_cs * 0.1), Doodle.col("pencil", 0.7), 3.0, float(i))
			else:
				Doodle.shape(self, Doodle.round_rect_pts(r, 10), "clay" if (x + y) % 2 == 0 else "paper_dark", float(i), 2.5, "pencil", 0.35 if on_vine.has(i) else 0.7)
	for j in range(1, path.size()):
		Doodle.line(self, _center(path[j - 1]), _center(path[j]), Doodle.col("leaf_dark"), _cs * 0.26, float(j))
	for j in range(1, path.size()):
		Doodle.line(self, _center(path[j - 1]), _center(path[j]), Doodle.col("leaf"), _cs * 0.16, float(j) + 40.0)
	for j in range(2, path.size(), 2):
		ItemArt.draw(self, "leaf", "leaf", _center(path[j]) + Vector2(_cs * 0.18, -_cs * 0.18), _cs * 0.3, float(j))
	ItemArt.draw(self, "sprout", "leaf", _center(int(level.start)), _cs * 0.62, 5.0)
	if not path.is_empty():
		var head := _center(path[path.size() - 1])
		var bob := 0.0 if UI.reduced_motion() else sin(t * 4.0) * 2.0
		Doodle.circle(self, head + Vector2(0, bob), _cs * 0.2, "sun" if not finished else "rose", 9.0, 3.5)
	if not hint_info.is_empty():
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		var c := _center(int(hint_info.cell))
		Doodle.stroke(self, Doodle.round_rect_pts(Rect2(c - Vector2(_cs, _cs) * 0.46, Vector2(_cs, _cs) * 0.92), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)

## Test helper.
func _end_stroke_for_test() -> void:
	if VineLogic.is_solved(level, path):
		finished = true
		completed.emit(strokes, VineLogic.stamps_for(level, strokes))
