class_name PlantBoard
extends Control
## Pattern planting board: a sketch card on the left, the flower bed in the middle, a seed palette on the right.
## Pick a flower, then tap squares (or drag across them) to plant. Tap a planted square with the same flower to clear it.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var bed: Array = []
var history: Array = []
var actions := 0
var selected := 1
var finished := false
var peek := true
var painting := false
var last_paint := -1
var hint_cell := -1
var hint_kind := 0
var t := 0.0
var _cs := 120.0
var _bed_origin := Vector2.ZERO
var _card := Rect2()
var _pal: Array = []      # Rects; index 0..types-1 flowers, last = eraser

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	bed = PlantLogic.blank_bed(level)
	history = []
	actions = 0
	selected = 1
	finished = false
	peek = true
	_clear_hint()
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		bed = history.pop_back()
		actions = maxi(0, actions - 1)
		_clear_hint()

func status() -> String:
	var ok := 0
	var t_bed := PlantLogic.target(level)
	for i in t_bed.size():
		if t_bed[i] != 0 and bed[i] == t_bed[i]:
			ok += 1
	return Loc.t("job.plant.status", {"n": ok, "total": int(level.min_moves)})

func hint(tier: int) -> Dictionary:
	var h := PlantLogic.hint(level, bed)
	_clear_hint()
	if h.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	hint_cell = h.cell
	if tier == 1:
		hint_kind = h.kind
		selected = h.kind if h.kind > 0 else selected
		return {"key": "job.plant.hint_clear" if h.clear else "job.plant.hint_plant", "args": {}}
	return {"key": "job.plant.hint_cell", "args": {}}

func _clear_hint() -> void:
	hint_cell = -1
	hint_kind = 0

func _process(dt: float) -> void:
	t += dt
	if UI.redraw_due(self, dt):
		queue_redraw()

func _layout() -> void:
	var cols := int(level.cols)
	var rows := int(level.rows)
	var card_side := minf(size.x * 0.27, size.y * 0.62)
	_card = Rect2(Vector2(30, (size.y - card_side) / 2.0 - 10), Vector2(card_side, card_side))
	var pal_w := 130.0
	var avail_w := size.x - _card.end.x - pal_w - 90.0
	_cs = minf((size.y - 30.0) / rows, avail_w / cols)
	var gp := Vector2(cols, rows) * _cs
	_bed_origin = Vector2(_card.end.x + 40 + (avail_w - gp.x) / 2.0, (size.y - gp.y) / 2.0)
	_pal.clear()
	var n := int(level.types) + 1
	var ps := minf(110.0, (size.y - 30.0) / n)
	for i in n:
		_pal.append(Rect2(Vector2(size.x - pal_w - 20 + (pal_w - ps) / 2.0, (size.y - ps * n) / 2.0 + i * ps), Vector2(ps, ps)))

func _cell_at(p: Vector2) -> int:
	var q := (p - _bed_origin) / _cs
	var c := Vector2i(floori(q.x), floori(q.y))
	if c.x < 0 or c.y < 0 or c.x >= int(level.cols) or c.y >= int(level.rows):
		return -1
	return c.y * int(level.cols) + c.x

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if not e.pressed:
			painting = false
			last_paint = -1
			return
		if _card.has_point(e.position):
			peek = not peek
			Sfx.play("select")
			return
		for i in _pal.size():
			if (_pal[i] as Rect2).grow(8).has_point(e.position):
				selected = i + 1 if i < int(level.types) else 0
				Sfx.play("select")
				return
		var c := _cell_at(e.position)
		if c >= 0:
			painting = true
			last_paint = c
			_apply(c, true)
	elif e is InputEventMouseMotion and painting:
		var c := _cell_at(e.position)
		if c >= 0 and c != last_paint:
			last_paint = c
			_apply(c, false)

func _apply(c: int, toggle: bool) -> void:
	var nb: Array
	if toggle:
		nb = PlantLogic.plant(bed, c, selected)
	else:
		nb = bed.duplicate()
		nb[c] = selected
	if nb == bed:
		return
	history.append(bed)
	bed = nb
	actions += 1
	if bool(level.get("memory", false)):
		peek = false
	_clear_hint()
	Sfx.play("place")
	Game.buzz(8)
	changed.emit()
	if PlantLogic.is_solved(level, bed):
		finished = true
		painting = false
		Sfx.play("restore")
		completed.emit(actions, PlantLogic.stamps_for(level, actions))

# ---------------------------------------------------------------- drawing
func _kind_draw(kind: int, c: Vector2, s: float, sd: float, alpha: float = 1.0) -> void:
	var k: Dictionary = PlantLogic.KINDS[kind - 1]
	ItemArt.draw(self, k.shape, k.color, c, s, sd, alpha)

func _draw_grid(origin: Vector2, cs: float, cells: Array, cols: int, rows: int, show: bool, art_k: float) -> void:
	for y in rows:
		for x in cols:
			var r := Rect2(origin + Vector2(x, y) * cs + Vector2(2, 2), Vector2(cs - 4, cs - 4))
			Doodle.shape(self, Doodle.round_rect_pts(r, 8), "clay" if (x + y) % 2 == 0 else "paper_dark", float(x * 5 + y), 2.5, "pencil", 0.4 if (x + y) % 2 == 0 else 0.8)
			var v: int = cells[y * cols + x]
			if show and v > 0:
				_kind_draw(v, r.get_center(), cs * art_k, float(x + y * 7))

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var cols := int(level.cols)
	var rows := int(level.rows)
	var f := get_theme_default_font()
	# sketch card
	Doodle.shape(self, Doodle.round_rect_pts(_card.grow(10), 16), "card", 6.0, 4.0)
	var scs := _card.size.x / maxf(cols, rows)
	var so := _card.position + (_card.size - Vector2(cols, rows) * scs) / 2.0
	var shown := peek or not bool(level.get("memory", false))
	_draw_grid(so, scs, PlantLogic.sketch(level), cols, rows, shown, 0.8)
	if not shown:
		Doodle.shape(self, Doodle.round_rect_pts(_card.grow(2), 14), "paper_dark", 9.0, 4.0)
		draw_string(f, _card.position + Vector2(0, _card.size.y * 0.55), "?", HORIZONTAL_ALIGNMENT_CENTER, _card.size.x, 90, Doodle.col("pencil"))
	var rule: String = str(level.get("rule", "copy"))
	draw_string(f, Vector2(_card.position.x - 10, _card.end.y + 54), Loc.t("job.plant.rule_" + rule), HORIZONTAL_ALIGNMENT_CENTER, _card.size.x + 20, 30, Doodle.col("leaf_dark"))
	if bool(level.get("memory", false)):
		draw_string(f, Vector2(_card.position.x - 10, _card.position.y - 22), Loc.t("job.plant.peek"), HORIZONTAL_ALIGNMENT_CENTER, _card.size.x + 20, 24, Doodle.col("pencil"))
	# bed
	var gp := Vector2(cols, rows) * _cs
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(_bed_origin - Vector2(12, 12), gp + Vector2(24, 24)), 20), "leaf", 3.0, 5.0, "ink", 0.35)
	_draw_grid(_bed_origin, _cs, bed, cols, rows, true, 0.86)
	if hint_cell >= 0:
		var hc := Vector2(hint_cell % cols, hint_cell / cols)
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		Doodle.stroke(self, Doodle.round_rect_pts(Rect2(_bed_origin + hc * _cs + Vector2(5, 5), Vector2(_cs - 10, _cs - 10)), 10), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 9.0)
	# palette
	for i in _pal.size():
		var r: Rect2 = _pal[i]
		var is_sel := (selected == i + 1) or (i == int(level.types) and selected == 0)
		Doodle.shape(self, Doodle.round_rect_pts(r, 14), "highlight" if is_sel else "card", float(i), 5.0 if is_sel else 3.0)
		if i < int(level.types):
			_kind_draw(i + 1, r.get_center(), r.size.x * 0.82, float(i * 3))
		else:
			Doodle.line(self, r.position + r.size * 0.3, r.position + r.size * 0.7, Doodle.col("ink"), 6.0, 2.0)
			Doodle.line(self, r.position + Vector2(r.size.x * 0.7, r.size.y * 0.3), r.position + Vector2(r.size.x * 0.3, r.size.y * 0.7), Doodle.col("ink"), 6.0, 3.0)
		if hint_kind == i + 1:
			Doodle.stroke(self, Doodle.round_rect_pts(r.grow(6), 14), true, Doodle.col("sun"), 7.0, 5.0)
