class_name WaterBoard
extends Control
## Watering paths board. Drag from the spring (or tap neighbouring squares) to draw one water line that touches every thirsty plant.
## The line cannot cross rocks or itself. Dragging back along the line, or tapping an earlier square, shortens it.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var path: Array = []
var drawing := false
var bad_cell := Vector2i(-99, -99)
var shake: Dictionary = {}
var hint_cells: Array = []
var hint_plant := Vector2i(-99, -99)
var t := 0.0
var finished := false
var _origin := Vector2.ZERO
var _cs := 100.0
var _rocks: Dictionary = {}
var _plants: Array = []

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	_rocks = WaterLogic.rocks(lv)
	_plants = WaterLogic.plants(lv)
	restart()

func restart() -> void:
	path = [WaterLogic.spring(level)]
	finished = false
	drawing = false
	_clear_hint()
	queue_redraw()

func can_undo() -> bool:
	return path.size() > 1 and not finished

func undo() -> void:
	if can_undo():
		path.pop_back()
		_clear_hint()
		queue_redraw()

func status() -> String:
	return Loc.t("job.water.status", {"n": WaterLogic.watered(level, path), "total": _plants.size(), "steps": WaterLogic.steps(path), "goal": int(level.min_steps)})

func hint(tier: int) -> Dictionary:
	var h := WaterLogic.hint(level, path)
	_clear_hint()
	if h.kind == "next":
		if tier == 1:
			hint_cells = h.cells
			return {"key": "job.water.hint_next", "args": {}}
		# gentle: point at the nearest plant that is still dry
		var best := Vector2i(-99, -99)
		var bd := 9999
		for p in _plants:
			if not path.has(p):
				var d: int = absi(p.x - path[-1].x) + absi(p.y - path[-1].y)
				if d < bd:
					bd = d
					best = p
		hint_plant = best
		return {"key": "job.water.hint_plant", "args": {}}
	if h.kind == "undo":
		hint_cells = h.cells
		return {"key": "job.water.hint_undo", "args": {}}
	return {"key": "puzzle.no_hint", "args": {}}

func _clear_hint() -> void:
	hint_cells = []
	hint_plant = Vector2i(-99, -99)

func _process(dt: float) -> void:
	t += dt
	for k in shake.keys():
		shake[k] -= dt
		if shake[k] <= 0.0:
			shake.erase(k)
	if UI.redraw_due(self, dt):
		queue_redraw()

func _layout() -> void:
	var cols := int(level.cols)
	var rows := int(level.rows)
	_cs = minf((size.x - 40.0) / cols, (size.y - 24.0) / rows)
	_origin = Vector2((size.x - _cs * cols) / 2.0, (size.y - _cs * rows) / 2.0)

func _center(c: Vector2i) -> Vector2:
	return _origin + (Vector2(c) + Vector2(0.5, 0.5)) * _cs

## Cell under a point; null-like (-99) when outside. strict=true needs the point inside the central 76% (stops corner cutting).
func _cell_at(p: Vector2, strict: bool) -> Vector2i:
	var q := (p - _origin) / _cs
	var c := Vector2i(floori(q.x), floori(q.y))
	if not WaterLogic.in_bounds(level, c):
		return Vector2i(-99, -99)
	if strict:
		var f := q - Vector2(c)
		if absf(f.x - 0.5) > 0.38 or absf(f.y - 0.5) > 0.38:
			return Vector2i(-99, -99)
	return c

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press(e.position)
		else:
			drawing = false
			bad_cell = Vector2i(-99, -99)
	elif e is InputEventMouseMotion and drawing:
		_drag(e.position)

func _press(p: Vector2) -> void:
	var c := _cell_at(p, false)
	if c.x == -99:
		return
	var i := path.find(c)
	if i >= 0:
		if i < path.size() - 1:
			path = path.slice(0, i + 1)
			_clear_hint()
			Sfx.play("place")
			changed.emit()
		drawing = true
		return
	if WaterLogic.step_reason(level, path, c) == "":
		drawing = true
		_try(c)
	else:
		_reject(c, WaterLogic.step_reason(level, path, c))

func _drag(p: Vector2) -> void:
	var c := _cell_at(p, true)
	if c.x == -99 or c == path[-1]:
		return
	# fast swipes can skip squares: walk toward the pointer one square at a time
	var guard := 0
	while c != path[-1] and guard < 12:
		guard += 1
		var head: Vector2i = path[-1]
		var i := path.find(c)
		if i >= 0:
			path = path.slice(0, i + 1)
			_clear_hint()
			changed.emit()
			return
		var d := c - head
		var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
		var n := head + step
		var r := WaterLogic.step_reason(level, path, n)
		if r != "":
			_reject(n, r)
			return
		_try(n)
		if finished:
			return
	bad_cell = Vector2i(-99, -99)

func _try(c: Vector2i) -> void:
	path.append(c)
	_clear_hint()
	Sfx.play("place")
	Game.buzz(8)
	changed.emit()
	if WaterLogic.is_complete(level, path):
		finished = true
		drawing = false
		completed.emit(WaterLogic.steps(path), WaterLogic.stamps_for(level, WaterLogic.steps(path)))

func _reject(c: Vector2i, reason: String) -> void:
	if c == bad_cell or reason == "far" or reason == "edge":
		return
	bad_cell = c
	shake[c] = 0.35
	Sfx.play("invalid")
	rejected.emit(reason)

# ---------------------------------------------------------------- drawing
func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var cols := int(level.cols)
	var rows := int(level.rows)
	var board_rect := Rect2(_origin - Vector2(14, 14), Vector2(_cs * cols, _cs * rows) + Vector2(28, 28))
	Doodle.shape(self, Doodle.round_rect_pts(board_rect, 26), "leaf", 3.0, 5.0, "ink", 0.35)
	for y in rows:
		for x in cols:
			var c := Vector2i(x, y)
			var r := Rect2(_origin + Vector2(x, y) * _cs + Vector2(3, 3), Vector2(_cs - 6, _cs - 6))
			Doodle.shape(self, Doodle.round_rect_pts(r, 12), "clay" if (x + y) % 2 == 0 else "paper_dark", float(x * 7 + y * 3), 2.5, "pencil", 0.5 if (x + y) % 2 == 0 else 0.9)
	_draw_water()
	for r in _rocks.keys():
		_draw_rock(r)
	for p in _plants:
		_draw_plant(p)
	_draw_spring()
	for hc in hint_cells:
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		Doodle.stroke(self, Doodle.round_rect_pts(Rect2(_origin + Vector2(hc) * _cs + Vector2(6, 6), Vector2(_cs - 12, _cs - 12)), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)
	if hint_plant.x != -99:
		var pc := _center(hint_plant)
		Doodle.stroke(self, Doodle.ellipse_pts(pc, _cs * 0.52, _cs * 0.52, 20), true, Doodle.col("sun"), 7.0, 4.0)

func _draw_water() -> void:
	if path.size() < 1:
		return
	var pts := PackedVector2Array()
	for c in path:
		pts.append(_center(c))
	var w := _cs * 0.34
	if pts.size() > 1:
		draw_polyline(pts, Doodle.col("ink", 0.9), w + 8.0, true)
		draw_polyline(pts, Doodle.col("sky"), w, true)
		draw_polyline(pts, Color(1, 1, 1, 0.5), w * 0.28, true)
	for p in pts:
		draw_circle(p, w / 2.0 + 4.0, Doodle.col("ink", 0.9))
	for p in pts:
		draw_circle(p, w / 2.0, Doodle.col("sky"))
	var head := pts[pts.size() - 1]
	var bob := sin(t * 5.0) * 3.0 if not UI.reduced_motion() else 0.0
	draw_circle(head + Vector2(0, bob), w * 0.36, Color(1, 1, 1, 0.8))

func _draw_rock(c: Vector2i) -> void:
	var o := Vector2(sin(shake.get(c, 0.0) * 60.0) * 6.0, 0)
	var m := _center(c) + o
	var s := _cs * 0.34
	var pts := PackedVector2Array([m + Vector2(-s, s * 0.6), m + Vector2(-s * 0.8, -s * 0.4), m + Vector2(-s * 0.2, -s * 0.9), m + Vector2(s * 0.6, -s * 0.6), m + Vector2(s, s * 0.3), m + Vector2(s * 0.5, s * 0.8)])
	Doodle.shape(self, pts, "pencil", float(c.x * 5 + c.y), 4.0, "ink", 1.0)
	Doodle.line(self, m + Vector2(-s * 0.4, -s * 0.1), m + Vector2(s * 0.1, s * 0.2), Doodle.col("ink", 0.5), 3.0, 2.0)

func _draw_plant(c: Vector2i) -> void:
	var m := _center(c)
	var s := _cs * 0.34
	var wet: bool = path.has(c)
	var sway := sin(t * 3.0 + c.x) * 3.0 if wet and not UI.reduced_motion() else 0.0
	Doodle.shape(self, Doodle.ellipse_pts(m + Vector2(0, s * 0.85), s * 0.8, s * 0.22, 14), "ink", float(c.x), 2.0, "ink", 0.18)
	if wet:
		Doodle.line(self, m + Vector2(0, s * 0.8), m + Vector2(sway, -s * 0.35), Doodle.col("leaf_dark"), 5.0, 3.0)
		Doodle.shape(self, PackedVector2Array([m + Vector2(0, s * 0.2), m + Vector2(-s * 0.9, -s * 0.1), m + Vector2(-s * 0.3, s * 0.5)]), "leaf", 5.0, 3.5)
		Doodle.shape(self, PackedVector2Array([m + Vector2(0, s * 0.1), m + Vector2(s * 0.9, -s * 0.2), m + Vector2(s * 0.3, s * 0.4)]), "leaf", 6.0, 3.5)
		var fc := m + Vector2(sway, -s * 0.5)
		for k in 6:
			var a := TAU * k / 6.0
			Doodle.shape(self, Doodle.ellipse_pts(fc + Vector2(cos(a), sin(a)) * s * 0.42, s * 0.28, s * 0.28, 10), "rose", float(k), 3.0)
		Doodle.circle(self, fc, s * 0.26, "sun", 2.0, 3.0)
	else:
		# thirsty: droopy brown sprout with a drop bubble
		var droop := Vector2(s * 0.5, s * 0.15)
		draw_polyline(PackedVector2Array([m + Vector2(0, s * 0.8), m + Vector2(-s * 0.1, 0.0), m + Vector2(droop.x, -s * 0.1 + droop.y)]), Doodle.col("wood"), 6.0, true)
		Doodle.shape(self, PackedVector2Array([m + Vector2(droop.x, -s * 0.1 + droop.y), m + Vector2(s * 0.95, s * 0.5), m + Vector2(s * 0.3, s * 0.45)]), "warn", 5.0, 3.5, "ink", 0.8)
		var bub := m + Vector2(-s * 0.7, -s * 0.8 + (sin(t * 3.0 + c.y) * 3.0 if not UI.reduced_motion() else 0.0))
		Doodle.shape(self, Doodle.ellipse_pts(bub, s * 0.38, s * 0.38, 12), "card", 1.0, 3.0)
		var dp := PackedVector2Array([bub + Vector2(0, -s * 0.22), bub + Vector2(s * 0.14, s * 0.06), bub + Vector2(0, s * 0.18), bub + Vector2(-s * 0.14, s * 0.06)])
		Doodle.shape(self, dp, "sky", 2.0, 2.5)

func _draw_spring() -> void:
	var c := WaterLogic.spring(level)
	var m := _center(c)
	var s := _cs * 0.34
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(m + Vector2(-s * 0.75, -s * 0.2), Vector2(s * 1.5, s * 1.1)), 8), "wood", 3.0, 4.0)
	Doodle.shape(self, Doodle.ellipse_pts(m + Vector2(0, -s * 0.2), s * 0.75, s * 0.28, 14), "sky", 4.0, 3.5)
	Doodle.line(self, m + Vector2(0, -s * 0.2), m + Vector2(0, -s * 0.9), Doodle.col("ink"), 5.0, 1.0)
	Doodle.shape(self, Doodle.ellipse_pts(m + Vector2(0, -s * 1.0), s * 0.3, s * 0.2, 10), "sun", 2.0, 3.0)
