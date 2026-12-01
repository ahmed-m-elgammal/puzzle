class_name ScalesBoard
extends Control
## Fair Scales board. The left pan holds a stone. Tap a weight in the tray to put it on the right pan, tap again for the left pan,
## tap again to take it off. The beam tips toward the heavier side and the pans level when they match.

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
var _tray: Array = []   # Rect2 per weight

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	state = ScalesLogic.new_state(level)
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
	var d := ScalesLogic.diff(level, state)
	return Loc.t("job.scales.balanced") if d == 0 else Loc.t("job.scales.status", {"n": absi(d)})

func hint(_tier: int) -> Dictionary:
	var h := ScalesLogic.hint(level, state)
	hint_info = {}
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_left = 4.0
	hint_info = {"w": int(h.weight)}
	var key := "job.scales.hint_off"
	if int(h.to) == 1:
		key = "job.scales.hint_right"
	elif int(h.to) == 2:
		key = "job.scales.hint_left"
	return {"key": key, "args": {}}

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
		for i in _tray.size():
			if _tray[i].grow(6).has_point(e.position):
				tap_weight(i)
				return

func tap_weight(i: int) -> void:
	history.append(state.duplicate())
	state = ScalesLogic.cycled(state, i)
	moves += 1
	hint_info = {}
	Sfx.play("place")
	changed.emit()
	if ScalesLogic.is_solved(level, state):
		finished = true
		Sfx.play("restore")
		completed.emit(moves, ScalesLogic.stamps_for(level, moves))

func _weight_block(r: Rect2, w: int, tok: String, glow: bool) -> void:
	Doodle.shape(self, Doodle.round_rect_pts(r, 10), tok, float(w) + r.position.x, 3.5, "ink", 1.0)
	var f := get_theme_default_font()
	var fs := int(r.size.y * 0.55)
	draw_string(f, r.position + Vector2(0, r.size.y * 0.7), str(w), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Doodle.col("ink"))
	if glow:
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		Doodle.stroke(self, Doodle.round_rect_pts(r.grow(5), 12), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)

func _draw() -> void:
	if level.is_empty():
		return
	var d := ScalesLogic.diff(level, state)
	var tilt := clampf(float(d) / maxf(8.0, float(int(level.fixed) + 6)), -1.0, 1.0) * 0.22
	var cx := size.x * 0.5
	var top := size.y * 0.08
	var arm := minf(size.x * 0.3, 380.0)
	var post_h := size.y * 0.42
	# stand
	Doodle.shape(self, _poly([[cx - 16, top], [cx + 16, top], [cx + 22, top + post_h], [cx - 22, top + post_h]]), "wood", 3.0, 4.0)
	Doodle.shape(self, Doodle.ellipse_pts(Vector2(cx, top + post_h + 10), 90, 18, 14), "wood", 4.0, 4.0)
	# beam: positive d (left heavier) lowers the left side
	var lp := Vector2(cx - cos(tilt) * arm, top + 30.0 + sin(tilt) * arm)
	var rp := Vector2(cx + cos(tilt) * arm, top + 30.0 - sin(tilt) * arm)
	Doodle.line(self, lp, rp, Doodle.col("ink"), 10.0, 5.0)
	Doodle.circle(self, Vector2(cx, top + 30), 14.0, "sun", 6.0, 3.5)
	var pan_w := minf(arm * 0.9, 240.0)
	for side in [0, 1]:
		var anchor: Vector2 = lp if side == 0 else rp
		var pan := Rect2(anchor.x - pan_w / 2.0, anchor.y + size.y * 0.16, pan_w, 20.0)
		Doodle.line(self, anchor, pan.position + Vector2(8, 0), Doodle.col("ink"), 3.0, 7.0)
		Doodle.line(self, anchor, pan.position + Vector2(pan_w - 8, 0), Doodle.col("ink"), 3.0, 8.0)
		Doodle.shape(self, _poly([[pan.position.x, pan.position.y], [pan.end.x, pan.position.y], [pan.end.x - 20, pan.end.y + 8], [pan.position.x + 20, pan.end.y + 8]]), "sun", 9.0 + side, 4.0)
		var bx := pan.position.x + 8.0
		var bs := minf(48.0, (pan_w - 16.0) / 4.0)
		var by := pan.position.y - bs
		if side == 0:
			var fr := Rect2(bx, by - bs * 0.2, bs * 1.4, bs * 1.2)
			_weight_block(fr, int(level.fixed), "clay", false)
			bx += bs * 1.5
		for i in state.size():
			if int(state[i]) == (2 if side == 0 else 1):
				_weight_block(Rect2(bx, by, bs, bs), int(level.weights[i]), "leaf", int(hint_info.get("w", -1)) == i)
				bx += bs + 4.0
				if bx > pan.end.x - bs:
					bx = pan.position.x + 8.0
					by -= bs + 4.0
	# tray of weights along the bottom
	_tray = []
	var n := state.size()
	var tw := minf((size.x - 60.0) / n, 90.0)
	var ty := size.y - tw - 18.0
	var tx := (size.x - tw * n) / 2.0
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(tx - 12, ty - 12, tw * n + 24, tw + 24), 16), "paper_dark", 11.0, 3.5, "ink", 0.5)
	for i in n:
		var r := Rect2(tx + i * tw + 4, ty + 4, tw - 8, tw - 8)
		_tray.append(r)
		if int(state[i]) == 0:
			_weight_block(r, int(level.weights[i]), "leaf", int(hint_info.get("w", -1)) == i)
		else:
			Doodle.stroke(self, Doodle.round_rect_pts(r, 10), true, Doodle.col("pencil", 0.6), 3.0, float(i))
			var f := get_theme_default_font()
			draw_string(f, r.position + Vector2(0, r.size.y * 0.66), "L" if int(state[i]) == 2 else "R", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, int(r.size.y * 0.4), Doodle.col("pencil"))
			if int(hint_info.get("w", -1)) == i:
				Doodle.stroke(self, Doodle.round_rect_pts(r.grow(5), 12), true, Doodle.col("sun"), 7.0, 9.0)

static func _poly(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in arr:
		out.append(Vector2(a[0], a[1]))
	return out

func _end_stroke_for_test() -> void:
	if ScalesLogic.is_solved(level, state):
		finished = true
		completed.emit(moves, ScalesLogic.stamps_for(level, moves))
