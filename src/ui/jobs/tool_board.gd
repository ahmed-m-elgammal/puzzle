class_name ToolBoard
extends Control
## Tool repair board. The broken tool is cut into sliding pieces. Tap a piece next to the gap, or swipe it into the gap.
## A small picture of the finished tool sits on the left as the guide.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

const ART_K := 1.12

class Piece extends Control:
	var shape := "rake"
	var color_token := "wood"
	var grid_origin := Vector2.ZERO   # this piece's home offset inside the whole picture
	var grid_size := Vector2(300, 300)
	var seed_val := 3.0
	var glow := false
	var wrong := false
	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, Doodle.col("card"))
		draw_rect(r, Doodle.col("paper_dark", 0.35))
		var c := grid_size / 2.0 - grid_origin
		ItemArt.draw(self, shape, color_token, c, minf(grid_size.x, grid_size.y) * ToolBoard.ART_K, seed_val, 1.0)
		if glow:
			Doodle.stroke(self, Doodle.round_rect_pts(r.grow(-6), 10), true, Doodle.col("sun"), 8.0, 4.0)
		Doodle.stroke(self, Doodle.round_rect_pts(r.grow(-2), 10), true, Doodle.col("ink"), 4.0, 2.0)

var level: Dictionary
var state: Array = []
var history: Array = []
var moves := 0
var pieces: Dictionary = {}      # piece number -> Piece
var finished := false
var t := 0.0
var hint_idx := -1
var hint_ring := -1
var _cs := 150.0
var _origin := Vector2.ZERO
var _press_idx := -1
var _press_pos := Vector2.ZERO
var _moved := false

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	for p in pieces.values():
		p.queue_free()
	pieces.clear()
	var shape := "rake"
	var col := "wood"
	var d: Dictionary = Game.content.item(lv.tool)
	shape = d.get("shape", "rake")
	col = d.get("color", "wood")
	for k in range(1, int(lv.cols) * int(lv.rows)):
		var pc := Piece.new()
		pc.shape = shape
		pc.color_token = col
		pieces[k] = pc
		add_child(pc)
	restart()

func restart() -> void:
	state = []
	for v in level.state:
		state.append(int(v))
	history = []
	moves = 0
	finished = false
	_clear_hint()
	_layout(true)
	queue_redraw()

func can_undo() -> bool:
	return not history.is_empty() and not finished

func undo() -> void:
	if can_undo():
		state = history.pop_back()
		moves = maxi(0, moves - 1)
		_clear_hint()
		_layout(false)

func status() -> String:
	var wrong := 0
	for i in state.size():
		if state[i] != 0 and state[i] != i + 1:
			wrong += 1
	return Loc.t("job.tool.status", {"moves": moves, "goal": int(level.min_moves) + 2})

func hint(tier: int) -> Dictionary:
	var sol := ToolLogic.solve(level, state)
	_clear_hint()
	if sol.is_empty():
		return {"key": "puzzle.no_hint", "args": {}}
	if tier == 1:
		hint_idx = sol[0]
		_refresh_glow()
		return {"key": "job.tool.hint_next", "args": {}}
	hint_ring = ToolLogic.first_misplaced(state)
	_refresh_glow()
	return {"key": "job.tool.hint_gentle", "args": {}}

func _clear_hint() -> void:
	hint_idx = -1
	hint_ring = -1
	_refresh_glow()

func _refresh_glow() -> void:
	for k in pieces:
		var i := state.find(k)
		(pieces[k] as Piece).glow = (i == hint_idx or i == hint_ring) and i >= 0
		(pieces[k] as Piece).queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and not level.is_empty():
		_layout(true)

func _process(dt: float) -> void:
	t += dt
	if UI.redraw_due(self, dt):
		queue_redraw()

func _grid_px() -> Vector2:
	return Vector2(int(level.cols), int(level.rows)) * _cs

func _layout(snap: bool) -> void:
	if level.is_empty() or pieces.is_empty():
		return
	var cols := int(level.cols)
	var rows := int(level.rows)
	_cs = minf((size.y - 24.0) / rows, (size.x * 0.58) / cols)
	var gp := _grid_px()
	_origin = Vector2(size.x - gp.x - maxf(20.0, size.x * 0.06), (size.y - gp.y) / 2.0)
	for k in pieces:
		var pc: Piece = pieces[k]
		var home := Vector2((k - 1) % cols, (k - 1) / cols) * _cs
		pc.grid_origin = home
		pc.grid_size = gp
		pc.size = Vector2(_cs, _cs)
		var i := state.find(k)
		var target := _origin + Vector2(i % cols, i / cols) * _cs
		if snap or UI.reduced_motion():
			pc.position = target
		else:
			create_tween().tween_property(pc, "position", target, UI.dur("snap")).set_trans(Tween.TRANS_QUAD)
		pc.queue_redraw()
	_refresh_glow()

func _idx_at(p: Vector2) -> int:
	var q := (p - _origin) / _cs
	var c := Vector2i(floori(q.x), floori(q.y))
	if c.x < 0 or c.y < 0 or c.x >= int(level.cols) or c.y >= int(level.rows):
		return -1
	return c.y * int(level.cols) + c.x

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_press_idx = _idx_at(e.position)
			_press_pos = e.position
			_moved = false
		else:
			if _press_idx >= 0 and not _moved:
				_slide(_press_idx)
			_press_idx = -1
	elif e is InputEventMouseMotion and _press_idx >= 0 and not _moved:
		if e.position.distance_to(_press_pos) > _cs * 0.25:
			_moved = true
			_slide(_press_idx)

func _slide(idx: int) -> void:
	var ns := ToolLogic.apply(level, state, idx)
	if ns.is_empty():
		if state[idx] != 0:
			rejected.emit("tool_blocked")
			Sfx.play("invalid")
			var pc: Piece = pieces[state[idx]]
			var tw := create_tween()
			tw.tween_property(pc, "position:x", pc.position.x + 8, 0.05)
			tw.tween_property(pc, "position:x", pc.position.x - 8, 0.05)
			tw.tween_property(pc, "position:x", pc.position.x, 0.05)
		return
	history.append(state)
	state = ns
	moves += 1
	_clear_hint()
	Sfx.play("place")
	Game.buzz(8)
	_layout(false)
	changed.emit()
	if ToolLogic.is_solved(level, state):
		finished = true
		Sfx.play("restore")
		completed.emit(moves, ToolLogic.stamps_for(level, moves))

func _draw() -> void:
	if level.is_empty():
		return
	var gp := _grid_px()
	# frame behind the grid
	Doodle.shape(self, Doodle.round_rect_pts(Rect2(_origin - Vector2(12, 12), gp + Vector2(24, 24)), 20), "wood", 3.0, 5.0, "ink", 0.35)
	# the gap shows a faint outline of the missing slot; when solved the whole picture glows
	var cols := int(level.cols)
	var zi := state.find(0)
	if zi >= 0:
		var zr := Rect2(_origin + Vector2(zi % cols, zi / cols) * _cs, Vector2(_cs, _cs)).grow(-6)
		Doodle.stroke(self, Doodle.round_rect_pts(zr, 10), true, Doodle.col("pencil", 0.7), 4.0, 8.0)
	# guide card with the finished tool
	var gw := _origin.x - 60.0
	if gw > 120.0:
		var side := minf(gw, size.y * 0.62)
		var cr := Rect2(Vector2(30 + (gw - side) / 2.0, (size.y - side) / 2.0 - 22), Vector2(side, side))
		Doodle.shape(self, Doodle.round_rect_pts(cr, 18), "card", 5.0, 4.0)
		var d: Dictionary = Game.content.item(level.tool)
		ItemArt.draw(self, d.get("shape", "rake"), d.get("color", "wood"), cr.get_center(), side * ART_K, 5.0, 1.0)
		var f := get_theme_default_font()
		draw_string(f, Vector2(30, cr.end.y + 44), UI.item_name(level.tool), HORIZONTAL_ALIGNMENT_CENTER, gw, 32, Doodle.col("ink"))
