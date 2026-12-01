class_name SeedBoard
extends Control
## Seed Rows board. Pick a flower from the side row, then tap squares to plant it. Tap a planted flower of the same kind to lift it.
## Each row and column needs every kind once. Squares that clash wobble in a ring. Fixed flowers cannot be moved.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var grid: Array = []
var history: Array = []
var moves := 0
var selected := 1
var finished := false
var hint_info: Dictionary = {}
var hint_left := 0.0
var t := 0.0
var _cs := 100.0
var _origin := Vector2.ZERO
var _pal_origin := Vector2.ZERO
var _pal_cs := 80.0

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	grid = SeedLogic.new_grid(level)
	history = []
	moves = 0
	selected = 1
	finished = false
	hint_info = {}
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		grid = history.pop_back()
		moves = maxi(0, moves - 1)
		hint_info = {}

func status() -> String:
	var n := int(level.n)
	return Loc.t("job.seed.status", {"n": SeedLogic.filled_count(grid), "total": n * n})

func hint(tier: int) -> Dictionary:
	var h := SeedLogic.hint(level, grid)
	hint_info = {}
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_left = 4.0
	hint_info = {"cell": int(h.cell)}
	if tier >= 2:
		selected = int(h.kind)
		hint_info["kind"] = int(h.kind)
	return {"key": "job.seed.hint_wrong" if h.wrong else "job.seed.hint_cell", "args": {}}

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
	var pal_w := minf(size.x * 0.2, 150.0)
	_cs = minf((size.y - 24.0) / n, (size.x - pal_w - 80.0) / n)
	var gp := Vector2(n, n) * _cs
	_pal_cs = minf(pal_w, (size.y - 24.0) / n)
	var total_w := gp.x + 40.0 + _pal_cs
	_origin = Vector2((size.x - total_w) / 2.0, (size.y - gp.y) / 2.0)
	_pal_origin = Vector2(_origin.x + gp.x + 40.0, (size.y - _pal_cs * n) / 2.0)

func _cell_at(p: Vector2) -> int:
	var n := int(level.n)
	var q := (p - _origin) / _cs
	var x := floori(q.x)
	var y := floori(q.y)
	if x < 0 or y < 0 or x >= n or y >= n:
		return -1
	return y * n + x

func _pal_at(p: Vector2) -> int:
	var n := int(level.n)
	var q := (p - _pal_origin) / _pal_cs
	if q.x < 0 or q.x >= 1.0 or q.y < 0 or q.y >= n:
		return 0
	return floori(q.y) + 1

func _center(i: int) -> Vector2:
	var n := int(level.n)
	return _origin + (Vector2(i % n, i / n) + Vector2(0.5, 0.5)) * _cs

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		_layout()
		var k := _pal_at(e.position)
		if k > 0:
			selected = k
			Sfx.play("select")
			return
		var c := _cell_at(e.position)
		if c >= 0:
			tap_cell(c)

func tap_cell(c: int) -> void:
	if SeedLogic.is_given(level, c):
		rejected.emit("seed_fixed")
		Sfx.play("invalid")
		return
	history.append(grid.duplicate())
	if int(grid[c]) == selected:
		grid[c] = 0
	else:
		grid[c] = selected
	moves += 1
	hint_info = {}
	Sfx.play("place")
	Game.buzz(6)
	changed.emit()
	if SeedLogic.is_solved(level, grid):
		finished = true
		Sfx.play("restore")
		completed.emit(moves, SeedLogic.stamps_for(level, moves))

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var n := int(level.n)
	var gp := Vector2(n, n) * _cs
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(_origin - Vector2(14, 14), gp + Vector2(28, 28)), 22), "leaf", 3.0, 5.0, "ink", 0.3)
	var bad := SeedLogic.conflicts(level, grid)
	for y in n:
		for x in n:
			var i := y * n + x
			var r := Rect2(_origin + Vector2(x, y) * _cs + Vector2(3, 3), Vector2(_cs - 6, _cs - 6))
			var given := SeedLogic.is_given(level, i)
			Doodle.shape(self, Doodle.round_rect_pts(r, 10), "card" if given else ("clay" if (x + y) % 2 == 0 else "paper_dark"), float(i), 2.5, "pencil", 0.9 if given else (0.35 if (x + y) % 2 == 0 else 0.7))
			var v := int(grid[i])
			if v != 0:
				var k: Dictionary = RouteLogic.KINDS[v - 1]
				ItemArt.draw(self, k.shape, k.color, r.get_center(), _cs * 0.6, float(i))
				if given:
					Doodle.stroke(self, Doodle.round_rect_pts(r.grow(-4), 8), true, Doodle.col("leaf_dark", 0.8), 3.5, 3.0)
			if bad.has(i):
				var wob := 0.0 if UI.reduced_motion() else sin(t * 8.0 + i) * 2.0
				Doodle.stroke(self, Doodle.ellipse_pts(r.get_center(), _cs * 0.44 + wob, _cs * 0.44 + wob, 16), true, Doodle.col("rose", 0.9), 5.0, float(i))
	for k in range(1, n + 1):
		var r := Rect2(_pal_origin + Vector2(0, (k - 1) * _pal_cs) + Vector2(4, 4), Vector2(_pal_cs - 8, _pal_cs - 8))
		Doodle.shape(self, Doodle.round_rect_pts(r, 12), "sun" if k == selected else "card", float(k) + 50.0, 3.5, "ink", 1.0 if k == selected else 0.8)
		var kd: Dictionary = RouteLogic.KINDS[k - 1]
		ItemArt.draw(self, kd.shape, kd.color, r.get_center(), _pal_cs * 0.55, float(k))
	if not hint_info.is_empty():
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		var c := _center(int(hint_info.cell))
		Doodle.stroke(self, Doodle.round_rect_pts(Rect2(c - Vector2(_cs, _cs) * 0.46, Vector2(_cs, _cs) * 0.92), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)
		if hint_info.has("kind"):
			var pr := Rect2(_pal_origin + Vector2(0, (int(hint_info.kind) - 1) * _pal_cs), Vector2(_pal_cs, _pal_cs))
			Doodle.stroke(self, Doodle.round_rect_pts(pr.grow(-2), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 11.0)

## Test helper.
func _end_stroke_for_test() -> void:
	if SeedLogic.is_solved(level, grid):
		finished = true
		completed.emit(moves, SeedLogic.stamps_for(level, moves))
