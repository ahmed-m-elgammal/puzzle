class_name ChangeBoard
extends Control
## Exact Change board. Tap a coin kind on the shelf to drop one in the pouch; tap a coin in the pouch to take it back.
## Reach the price using no more coins than the pouch holds.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var state: Array = []
var history: Array = []
var moves := 0
var finished := false
var hint_info: Dictionary = {}
var hint_left := 0.0
var t := 0.0
var _shelf: Array = []
var _pouch := Rect2()
var _pouch_hits: Array = []   # [Rect2, kind]

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	state = ChangeLogic.new_state(level)
	history = []
	moves = 0
	finished = false
	hint_info = {}
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		state = history.pop_back()
		moves = maxi(0, moves - 1)
		hint_info = {}

func status() -> String:
	return Loc.t("job.change.status", {"n": ChangeLogic.total(level, state), "total": level.target, "c": ChangeLogic.coin_count(state), "limit": level.limit})

func hint(_tier: int) -> Dictionary:
	var h := ChangeLogic.hint(level, state)
	hint_info = {}
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_left = 4.0
	if h.has("add"):
		hint_info = {"add": int(h.add)}
		return {"key": "job.change.hint_add", "args": {"n": level.coins[int(h.add)]}}
	hint_info = {"remove": int(h.remove)}
	return {"key": "job.change.hint_remove", "args": {}}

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

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		for i in _shelf.size():
			if _shelf[i].grow(8).has_point(e.position):
				tap_add(i)
				return
		for h in _pouch_hits:
			if h[0].grow(6).has_point(e.position):
				tap_remove(int(h[1]))
				return

func tap_add(i: int) -> void:
	var r := ChangeLogic.add(level, state, i)
	if not r.ok:
		rejected.emit(str(r.reason))
		Sfx.play("invalid")
		return
	_commit(r.state)

func tap_remove(i: int) -> void:
	var r := ChangeLogic.remove(state, i)
	if r.ok:
		_commit(r.state)

func _commit(ns: Array) -> void:
	history.append(state)
	state = ns
	moves += 1
	hint_info = {}
	Sfx.play("place")
	Game.buzz(6)
	changed.emit()
	if ChangeLogic.is_solved(level, state):
		finished = true
		Sfx.play("restore")
		completed.emit(moves, ChangeLogic.stamps_for(level, moves))

func _coin_r(v: int) -> float:
	return 34.0 + 5.0 * minf(float(v), 6.0)

func _coin(c: Vector2, v: int, r: float, glow: bool) -> void:
	Doodle.circle(self, c, r, "sun" if v < 5 else "clay", float(v) * 3.0, 4.0)
	Doodle.stroke(self, Doodle.ellipse_pts(c, r * 0.72, r * 0.72, 14), true, Doodle.col("ink", 0.35), 2.5, float(v))
	var f := get_theme_default_font()
	var fs := int(r * 0.95)
	draw_string(f, c + Vector2(-r, fs * 0.34), str(v), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Doodle.col("ink"))
	if glow:
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		Doodle.stroke(self, Doodle.ellipse_pts(c, r + 8, r + 8, 18), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)

func _draw() -> void:
	if level.is_empty():
		return
	var f := get_theme_default_font()
	var n: int = level.coins.size()
	# price tag
	var tag := Rect2(size.x * 0.5 - 130, 14, 260, 84)
	Doodle.shape(self, Doodle.round_rect_pts(tag, 16), "card", 5.0, 4.0)
	draw_string(f, tag.position + Vector2(0, 62), str(level.target), HORIZONTAL_ALIGNMENT_CENTER, tag.size.x, 58, Doodle.col("ink"))
	# pouch (left half)
	_pouch = Rect2(size.x * 0.06, 120, size.x * 0.88, size.y * 0.4)
	Doodle.shape(self, Doodle.round_rect_pts(_pouch, 30), "clay", 8.0, 4.5, "ink", 0.5)
	var total := ChangeLogic.total(level, state)
	var used := ChangeLogic.coin_count(state)
	_pouch_hits = []
	var x := _pouch.position.x + 56.0
	var y := _pouch.position.y + 56.0
	for k in n:
		for j in int(state[k]):
			var v := int(level.coins[k])
			var r := _coin_r(v) * 0.8
			if x + r > _pouch.end.x - 20:
				x = _pouch.position.x + 56.0
				y += 80.0
			_coin(Vector2(x, y), v, r, int(hint_info.get("remove", -1)) == k)
			_pouch_hits.append([Rect2(x - r, y - r, r * 2, r * 2), k])
			x += r * 2.0 + 10.0
	# slot dots show how many coins the pouch may still take
	var dots_y := _pouch.end.y - 26.0
	for i in int(level.limit):
		var dc := Vector2(_pouch.position.x + 40 + i * 30, dots_y)
		Doodle.circle(self, dc, 9.0, "sun" if i < used else "paper_dark", float(i), 3.0)
	draw_string(f, Vector2(_pouch.position.x, _pouch.end.y - 56), "%d / %d" % [total, int(level.target)], HORIZONTAL_ALIGNMENT_RIGHT, _pouch.size.x - 30.0, 30, Doodle.col("pencil"))
	# coin shelf
	_shelf = []
	var gap := minf(size.x / (n + 0.4), 220.0)
	var sx := (size.x - gap * (n - 1)) / 2.0
	var sy := size.y - 70.0
	Doodle.shape(self, Doodle.rect_pts(Rect2(sx - gap * 0.6, sy + 48, gap * (n - 1) + gap * 1.2, 16)), "wood", 3.0, 4.0)
	for i in n:
		var v := int(level.coins[i])
		var r := _coin_r(v)
		var c := Vector2(sx + i * gap, sy)
		_shelf.append(Rect2(c.x - r, c.y - r, r * 2, r * 2))
		_coin(c, v, r, int(hint_info.get("add", -1)) == i)

func _end_stroke_for_test() -> void:
	if ChangeLogic.is_solved(level, state):
		finished = true
		completed.emit(moves, ChangeLogic.stamps_for(level, moves))
