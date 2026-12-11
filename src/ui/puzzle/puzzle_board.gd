class_name PuzzleBoard
extends Control
## Draws and drives one sorting puzzle: piles on the left, drawers on the right, tray below the piles.
## Supports drag-and-drop and tap-select then tap-target. All rules come from PuzzleRuntime.

signal moved(result: Dictionary)
signal rejected(reason: String)
signal select_changed(obj_id: String)

const ITEM := 124.0
const STEP := 56.0

var rt: PuzzleRuntime
var content: Content
var pos: Dictionary = {}       # obj -> current Vector2 (item center)
var target: Dictionary = {}    # obj -> target Vector2
var pop: Dictionary = {}       # obj -> pulse 0..1
var selected := ""
var tol := TouchTolerance.new()
var hint_obj := ""
var hint_to := ""
var drag_obj := ""
var drag_start := Vector2.ZERO
var press_obj := ""
var dragging := false
var shake: Dictionary = {}     # container -> time left
var container_rects: Dictionary = {}
var tray_rects: Array = []
var pile_origin: Array = []
var t_anim := 0.0

func setup(runtime: PuzzleRuntime, c: Content) -> void:
	rt = runtime
	content = c
	selected = ""
	hint_obj = ""
	_layout()
	_retarget(true)
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and rt != null:
		_layout()
		_retarget(true)

func _layout() -> void:
	container_rects.clear()
	tray_rects.clear()
	pile_origin.clear()
	var W := size.x
	var H := size.y
	var left_w := W * 0.60
	var tray_h := 190.0 if rt.tray_capacity > 0 else 0.0
	# piles
	var n := rt.piles.size()
	var depth := 1
	for p in rt.level.piles:
		depth = max(depth, p.size())
	var cell_w := ITEM + 46.0
	var cell_h := ITEM + STEP * (depth - 1) + 40.0
	var area := Rect2(24, 10, left_w - 24, H - tray_h - 20)
	var cols: int = max(1, int(area.size.x / cell_w))
	cols = min(cols, n)
	var rows := int(ceil(float(n) / cols))
	while rows * cell_h > area.size.y and cols < n:
		cols += 1
		rows = int(ceil(float(n) / cols))
	var grid_w := cols * cell_w
	var grid_h := rows * cell_h
	var ox := area.position.x + (area.size.x - grid_w) / 2.0
	var oy := area.position.y + (area.size.y - grid_h) / 2.0
	for i in n:
		var cx := ox + (i % cols) * cell_w + cell_w / 2.0
		var cy := oy + (i / cols) * cell_h + cell_h - 40.0 - ITEM / 2.0
		pile_origin.append(Vector2(cx, cy))
	# tray
	if rt.tray_capacity > 0:
		var tw := rt.tray_capacity * (ITEM + 30.0)
		var tx := area.position.x + (area.size.x - tw) / 2.0
		for i in rt.tray_capacity:
			tray_rects.append(Rect2(tx + i * (ITEM + 30.0) + 6, H - tray_h + 40, ITEM + 18, ITEM + 18))
	# drawers
	var cn := rt.container_order.size()
	var rx := left_w + 20.0
	var rw := W - rx - 24.0
	var dcols := 2 if cn > 1 else 1
	var drows := int(ceil(float(cn) / dcols))
	var gap := 22.0
	var dw := (rw - gap * (dcols - 1)) / dcols
	var dh: float = min(300.0, (H - 40.0 - gap * (drows - 1)) / drows)
	var total_h := drows * dh + (drows - 1) * gap
	var dy0 := (H - total_h) / 2.0
	for i in cn:
		var r := Rect2(rx + (i % dcols) * (dw + gap), dy0 + (i / dcols) * (dh + gap), dw, dh)
		container_rects[rt.container_order[i]] = r

func _slot_pos(cid: String, idx: int) -> Vector2:
	var r: Rect2 = container_rects[cid]
	var cap := int(rt.containers[cid].capacity)
	var cols: int = min(cap, 4)
	var cell: float = minf(96.0, (r.size.x - 44.0) / cols)
	var rows := int(ceil(float(cap) / cols))
	var gx := r.position.x + (r.size.x - cols * cell) / 2.0 + cell / 2.0
	var gy := r.position.y + 78.0 + (r.size.y - 78.0 - rows * cell) / 2.0 + cell / 2.0
	return Vector2(gx + (idx % cols) * cell, gy + (idx / cols) * cell)

func _retarget(snap: bool = false) -> void:
	for i in rt.piles.size():
		var p: Array = rt.piles[i]
		for j in p.size():
			var up := (p.size() - 1 - j) * STEP
			target[p[j]] = pile_origin[i] + Vector2(-up * 0.5, -up)
	for ti in rt.tray.size():
		target[rt.tray[ti]] = tray_rects[ti].get_center()
	for cid in rt.container_order:
		for k in rt.placed[cid].size():
			target[rt.placed[cid][k]] = _slot_pos(cid, k)
	if snap or UI.reduced_motion():
		for o in target:
			pos[o] = target[o]
	for o in target:
		if not pos.has(o):
			pos[o] = target[o]

func item_scale(obj: String) -> float:
	for cid in rt.container_order:
		if rt.placed[cid].has(obj):
			return 0.6
	return 1.0

func _process(dt: float) -> void:
	if rt == null:
		return
	t_anim += dt
	var changed := false
	for o in target:
		if o == drag_obj and dragging:
			continue
		var cur: Vector2 = pos.get(o, target[o])
		if cur.distance_squared_to(target[o]) > 0.25:
			pos[o] = cur.lerp(target[o], 1.0 - exp(-dt * 16.0))
			changed = true
		elif cur != target[o]:
			pos[o] = target[o]
			changed = true
	for o in pop.keys():
		pop[o] = max(0.0, pop[o] - dt * 4.0)
		if pop[o] == 0.0:
			pop.erase(o)
		changed = true
	for c in shake.keys():
		shake[c] -= dt
		if shake[c] <= 0.0:
			shake.erase(c)
		changed = true
	if selected != "" or hint_obj != "" or dragging:
		changed = true
	if changed:
		queue_redraw()

func _is_covered(o: String) -> bool:
	return rt.is_covered(o)

func _draw() -> void:
	if rt == null:
		return
	# drawers
	var valid := {}
	if selected != "":
		for cid in rt.container_order:
			valid[cid] = rt.check_place(selected, cid).ok
	for cid in rt.container_order:
		_draw_container(cid, valid.get(cid, false))
	# tray
	if rt.tray_capacity > 0:
		var f := get_theme_default_font()
		draw_string(f, Vector2(tray_rects[0].position.x, tray_rects[0].position.y - 12), Loc.t("puzzle.tray"), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Doodle.col("pencil"))
		for i in tray_rects.size():
			var r: Rect2 = tray_rects[i]
			var hl: bool = selected != "" and rt.check_tray(selected).ok
			var col := Doodle.col("highlight") if hl else Doodle.col("pencil")
			Doodle.stroke(self, Doodle.round_rect_pts(r, 16), true, col, 4.0 if hl else 3.0, 11.0 + i)
	# objects: covered first (lower in stack), then exposed, then dragged
	var order: Array = []
	for p in rt.piles:
		for o in p:
			order.append(o)
	for o in rt.tray:
		order.append(o)
	for cid in rt.container_order:
		for o in rt.placed[cid]:
			order.append(o)
	for o in order:
		if o == drag_obj and dragging:
			continue
		_draw_object(o)
	if dragging and drag_obj != "":
		_draw_object(drag_obj)

func _draw_container(cid: String, is_valid: bool) -> void:
	var r: Rect2 = container_rects[cid]
	var cdef: Dictionary = rt.containers[cid]
	var locked := rt.is_locked(cid)
	var full := rt.is_full(cid)
	var rr := r
	if shake.has(cid):
		rr.position.x += sin(t_anim * 60.0) * 8.0 * shake[cid] / 0.35
	var pts := Doodle.round_rect_pts(rr, 24)
	Doodle.fill(self, Doodle.round_rect_pts(Rect2(rr.position + Vector2(0, 8), rr.size), 24), Doodle.col("ink", 0.14), 2.0)
	Doodle.shape(self, pts, "paper_dark" if locked else "card", float(abs(cid.hash()) % 30), 4.0)
	var f := get_theme_default_font()
	# symbol + label (rule never conveyed by colour alone)
	_draw_symbol(cdef.get("symbol", "star"), rr.position + Vector2(50, 44), 26.0)
	# a label that is longer than the drawer shrinks to fit instead of being cut off
	var lbl := Loc.t(cdef.label_key)
	var lw := rr.size.x - 110.0
	var fs := 34
	while fs > 20 and f.get_string_size(lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > lw:
		fs -= 2
	draw_string(f, rr.position + Vector2(92, 56), lbl, HORIZONTAL_ALIGNMENT_LEFT, lw, fs, Doodle.col("ink"))
	# capacity pips
	var cap := int(cdef.capacity)
	var cnt: int = rt.placed[cid].size()
	for i in cap:
		var c := rr.position + Vector2(rr.size.x - 26 - (cap - 1 - i) * 20, 26)
		Doodle.circle(self, c, 6.5, "leaf" if i < cnt else "paper", 4.0 + i, 2.5)
	# inner tray
	var inner := Rect2(rr.position + Vector2(22, 76), rr.size - Vector2(44, 98))
	Doodle.stroke(self, Doodle.round_rect_pts(inner, 14), true, Doodle.col("pencil", 0.6), 2.5, 21.0)
	if locked:
		_draw_lock(rr.get_center() + Vector2(0, 30))
		draw_string(f, Vector2(rr.position.x + 20, rr.end.y - 14), Loc.t("puzzle.locked_by", {"name": Loc.t(rt.containers[cdef.locked_by].label_key)}), HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 40, 24, Doodle.col("pencil"))
	if is_valid:
		var pulse := 0.6 + 0.4 * sin(t_anim * 6.0)
		Doodle.stroke(self, Doodle.round_rect_pts(rr.grow(7), 28), true, Doodle.col("highlight", pulse), 8.0, 3.0)
		Doodle.stroke(self, Doodle.round_rect_pts(rr.grow(7), 28), true, Doodle.col("sun"), 3.0, 5.0)
		# drop-here arrow (shape cue, not colour alone)
		var a := rr.position + Vector2(rr.size.x / 2, -8)
		draw_colored_polygon(PackedVector2Array([a + Vector2(-16, -22), a + Vector2(16, -22), a + Vector2(0, 2)]), Doodle.col("sun"))
	if full and not locked:
		draw_string(f, Vector2(rr.position.x + 20, rr.end.y - 10), Loc.t("puzzle.full"), HORIZONTAL_ALIGNMENT_LEFT, rr.size.x - 40, 24, Doodle.col("leaf_dark"))
	if hint_to == cid and hint_obj != "":
		var pulse2 := 0.5 + 0.5 * sin(t_anim * 7.0)
		Doodle.stroke(self, Doodle.round_rect_pts(rr.grow(10), 30), true, Doodle.col("rose", 0.5 + pulse2 * 0.5), 7.0, 8.0)

func _draw_symbol(sym: String, c: Vector2, r: float) -> void:
	match sym:
		"leaf":
			ItemArt.draw(self, "leaf", "leaf", c, r * 2.0, 3.0)
		"cross":
			Doodle.line(self, c + Vector2(-r, -r) * 0.8, c + Vector2(r, r) * 0.8, Doodle.col("ink"), 6.0, 2.0)
			Doodle.line(self, c + Vector2(r, -r) * 0.8, c + Vector2(-r, r) * 0.8, Doodle.col("ink"), 6.0, 3.0)
		"star":
			Doodle.shape(self, Doodle.star_pts(c, r), "sun", 4.0)
		"line":
			for i in 3:
				Doodle.line(self, c + Vector2(-r, -r * 0.7 + i * r * 0.7), c + Vector2(r, -r * 0.7 + i * r * 0.7), Doodle.col("ink"), 4.0, float(i))
		"rings":
			Doodle.circle(self, c, r * 0.9, "wood", 2.0)
			Doodle.circle(self, c, r * 0.45, "paper", 3.0, 3.0)
		"dots":
			for i in 3:
				Doodle.circle(self, c + Vector2(-r * 0.7 + i * r * 0.7, (i % 2) * r * 0.5 - r * 0.25), r * 0.3, "clay", float(i), 3.0)
		_:
			Doodle.circle(self, c, r * 0.7, "sky", 1.0)

func _draw_lock(c: Vector2) -> void:
	Doodle.stroke(self, Doodle.ellipse_pts(c + Vector2(0, -16), 18, 20, 12), false, Doodle.col("ink"), 5.0, 2.0)
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(c + Vector2(-28, -10), Vector2(56, 44)), 8), "sun", 3.0)
	Doodle.circle(self, c + Vector2(0, 10), 5.0, "ink", 4.0, 2.0)

func _draw_object(o: String) -> void:
	var it: Dictionary = content.item(rt.objects[o])
	var p: Vector2 = pos.get(o, Vector2.ZERO)
	var sc := item_scale(o)
	var is_cov := _is_covered(o)
	var lift := 0.0
	var s := ITEM * sc
	if o == selected:
		lift = -14.0
		s *= 1.1
		var pulse := 0.5 + 0.5 * sin(t_anim * 8.0)
		Doodle.stroke(self, Doodle.ellipse_pts(p + Vector2(0, lift), s * 0.62, s * 0.62, 20), true, Doodle.col("highlight", 0.7 + pulse * 0.3), 7.0, 6.0)
	if dragging and o == drag_obj:
		lift = -20.0
		s *= 1.15
	if pop.has(o):
		s *= 1.0 + 0.25 * sin(pop[o] * PI)
	if hint_obj == o:
		var pulse := 0.5 + 0.5 * sin(t_anim * 7.0)
		Doodle.stroke(self, Doodle.ellipse_pts(p, s * 0.66, s * 0.66, 20), true, Doodle.col("rose", 0.5 + pulse * 0.5), 7.0, 9.0)
	var seedv := float(abs(rt.objects[o].hash()) % 97)
	if is_cov:
		# covered objects peek out from under the one in front: dimmed
		ItemArt.draw(self, it.shape, it.color, p + Vector2(0, lift), s, seedv, 0.5)
	else:
		ItemArt.draw(self, it.shape, it.color, p + Vector2(0, lift), s, seedv)
	if o == selected and not (dragging and o == drag_obj):
		var f := get_theme_default_font()
		var nm := UI.item_name(rt.objects[o])
		draw_string(f, p + Vector2(-100, s * 0.62 + 22), nm, HORIZONTAL_ALIGNMENT_CENTER, 200, 28, Doodle.col("ink"))

# ---------- input ----------
func _obj_at(p: Vector2) -> String:
	var best := ""
	var best_d := 1e9
	for o in rt.exposed_objects():
		var c: Vector2 = pos.get(o, Vector2.ZERO)
		var half := ITEM * item_scale(o) * 0.55
		if Rect2(c - Vector2(half, half), Vector2(half, half) * 2.0).grow(tol.grow()).has_point(p):
			var d := c.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = o
	return best

func _container_at(p: Vector2) -> String:
	for cid in container_rects:
		if (container_rects[cid] as Rect2).grow(tol.grow()).has_point(p):
			return cid
	return ""

func _tray_hit(p: Vector2) -> bool:
	for r in tray_rects:
		if (r as Rect2).grow(20).has_point(p):
			return true
	if rt.tray_capacity > 0 and not tray_rects.is_empty():
		var u: Rect2 = tray_rects[0]
		for r in tray_rects:
			u = u.merge(r)
		return u.grow(26).has_point(p)
	return false

func _gui_input(e: InputEvent) -> void:
	if rt == null or rt.completed:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			press_obj = _obj_at(e.position)
			drag_start = e.position
			dragging = false
			if press_obj == "":
				_try_target(e.position)
			else:
				tol.on_hit()
				drag_obj = press_obj
		else:
			if dragging and drag_obj != "":
				var dst := _container_at(e.position)
				dragging = false
				var o := drag_obj
				drag_obj = ""
				if dst != "":
					_attempt_container(o, dst)
				elif _tray_hit(e.position):
					_attempt_tray(o)
				else:
					rejected.emit("")
					_retarget()
			elif press_obj != "":
				_tap_object(press_obj)
			press_obj = ""
			drag_obj = ""
			dragging = false
			queue_redraw()
	elif e is InputEventMouseMotion and press_obj != "":
		if not dragging and e.position.distance_to(drag_start) > 18.0:
			dragging = true
			selected = press_obj
			select_changed.emit(selected)
			Sfx.play("select")
		if dragging:
			pos[drag_obj] = e.position
			queue_redraw()

func _tap_object(o: String) -> void:
	if selected == o:
		selected = ""
	else:
		selected = o
		Sfx.play("select")
	hint_obj = ""
	select_changed.emit(selected)
	queue_redraw()

func _try_target(p: Vector2) -> void:
	if selected == "":
		return
	var dst := _container_at(p)
	if dst != "":
		_attempt_container(selected, dst)
	elif _tray_hit(p):
		_attempt_tray(selected)
	else:
		tol.on_miss()
		selected = ""
		select_changed.emit("")
		queue_redraw()

func _attempt_container(o: String, cid: String) -> void:
	var res := rt.place(o, cid)
	if res.ok:
		_after_move(o, res)
	else:
		shake[cid] = 0.35
		Sfx.play("invalid")
		rejected.emit(res.reason)
		_retarget()

func _attempt_tray(o: String) -> void:
	var res := rt.to_tray(o)
	if res.ok:
		_after_move(o, res)
	else:
		Sfx.play("invalid")
		rejected.emit(res.reason)
		_retarget()

func _after_move(o: String, res: Dictionary) -> void:
	selected = ""
	hint_obj = ""
	hint_to = ""
	pop[o] = 1.0
	_retarget()
	Sfx.play("place")
	Game.buzz(15)
	if not res.revealed.is_empty():
		Sfx.play("reveal")
	select_changed.emit("")
	moved.emit(res)
	queue_redraw()

func do_undo() -> void:
	if rt.undo():
		selected = ""
		hint_obj = ""
		_retarget(true)
		queue_redraw()

func do_restart() -> void:
	rt.restart()
	selected = ""
	hint_obj = ""
	_layout()
	_retarget(true)
	queue_redraw()

func show_hint() -> Dictionary:
	var solver := PuzzleSolver.new()
	var path := solver.solve(rt)
	if path.is_empty():
		return {}
	hint_obj = path[0].obj
	hint_to = path[0].to
	queue_redraw()
	return path[0]
