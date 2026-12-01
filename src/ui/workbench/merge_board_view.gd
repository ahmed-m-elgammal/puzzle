class_name MergeBoardView
extends Control
## Draws the merge board and handles tap-select / tap-target and drag merging.

signal merged(result: Dictionary)
signal message(key: String)
signal selection_changed(cell: int)

const CELL := 132.0
var selected := -1
var press_cell := -1
var dragging := false
var drag_pos := Vector2.ZERO
var pop: Dictionary = {}
var t := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(MergeRuntime.COLS * CELL + 20, MergeRuntime.ROWS * CELL + 20)
	mouse_filter = Control.MOUSE_FILTER_STOP

func _cell_rect(i: int) -> Rect2:
	return Rect2(10 + (i % MergeRuntime.COLS) * CELL, 10 + (i / MergeRuntime.COLS) * CELL, CELL, CELL)

func _cell_at(p: Vector2) -> int:
	var cx := int((p.x - 10) / CELL)
	var cy := int((p.y - 10) / CELL)
	if cx < 0 or cy < 0 or cx >= MergeRuntime.COLS or cy >= MergeRuntime.ROWS:
		return -1
	return cy * MergeRuntime.COLS + cx

func _process(dt: float) -> void:
	t += dt
	for k in pop.keys():
		pop[k] = max(0.0, pop[k] - dt * 3.5)
		if pop[k] == 0.0:
			pop.erase(k)
	if UI.redraw_due(self, dt):
		queue_redraw()

func _draw() -> void:
	var mr := Game.merge
	var board_r := Rect2(Vector2(2, 2), size - Vector2(4, 4))
	Doodle.shape(self, Doodle.round_rect_pts(board_r, 26), "paper_dark", 2.0, 4.0)
	for i in mr.cell_count():
		var r := _cell_rect(i)
		var inner := r.grow(-8)
		var can := selected >= 0 and selected != i and mr.can_merge(selected, i)
		var col := Doodle.col("highlight") if can else Doodle.col("pencil", 0.6)
		Doodle.stroke(self, Doodle.round_rect_pts(inner, 14), true, col, 5.0 if can else 2.5, float(i))
		if can:
			var pulse := 0.5 + 0.5 * sin(t * 7.0)
			Doodle.stroke(self, Doodle.round_rect_pts(inner.grow(3), 16), true, Doodle.col("sun", pulse), 4.0, 3.0)
	for i in mr.cell_count():
		var id: String = mr.board[i]
		if id == "" or (dragging and i == press_cell):
			continue
		_draw_item(i, id, _cell_rect(i).get_center())
	if dragging and press_cell >= 0:
		_draw_item(press_cell, mr.board[press_cell], drag_pos + Vector2(0, -16), 1.15)

func _draw_item(i: int, id: String, c: Vector2, extra: float = 1.0) -> void:
	var it: Dictionary = Game.content.item(id)
	var s := (CELL - 26.0) * extra
	if pop.has(i):
		s *= 1.0 + 0.3 * sin(pop[i] * PI)
	if i == selected:
		Doodle.stroke(self, Doodle.ellipse_pts(c, s * 0.62, s * 0.62, 20), true, Doodle.col("highlight"), 7.0, 6.0)
	ItemArt.draw(self, it.shape, it.color, c, s, float(abs(id.hash()) % 97))
	# tier pips: shape cue for tier, not colour only
	for k in int(it.merge_tier):
		Doodle.circle(self, c + Vector2(-s * 0.42 + k * 14, s * 0.5), 5.0, "sun", float(k), 2.5)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			press_cell = _cell_at(e.position)
			drag_pos = e.position
			dragging = false
			if press_cell >= 0 and Game.merge.board[press_cell] == "":
				press_cell = -1
				_tap(_cell_at(e.position))
		else:
			if dragging and press_cell >= 0:
				var dst := _cell_at(e.position)
				var src := press_cell
				dragging = false
				press_cell = -1
				if dst >= 0 and dst != src:
					selected = src
					_tap(dst)
				else:
					selected = -1
			elif press_cell >= 0:
				var c := press_cell
				press_cell = -1
				_tap(c)
			dragging = false
	elif e is InputEventMouseMotion and press_cell >= 0:
		if not dragging and e.position.distance_to(drag_pos) > 18.0:
			dragging = true
			selected = press_cell
			selection_changed.emit(selected)
		drag_pos = e.position

func _tap(cell: int) -> void:
	if cell < 0:
		selected = -1
		selection_changed.emit(-1)
		return
	var mr := Game.merge
	if selected < 0:
		if mr.board[cell] != "":
			selected = cell
			Sfx.play("select")
	elif selected == cell:
		selected = -1
	else:
		if mr.board[cell] == "":
			mr.move(selected, cell)
			selected = -1
			Sfx.play("place")
			Game.save_now()
		else:
			var res := mr.merge(selected, cell)
			if res.ok:
				pop[res.cell] = 1.0
				selected = -1
				Sfx.play("discover" if res.new_discovery else "merge")
				Game.buzz(25)
				Game.track("merge_performed", {"chain_id": Game.content.item(res.item).merge_chain_id, "to_tier": Game.content.item(res.item).merge_tier})
				if res.new_discovery:
					Game.track("item_discovered", {"item_id": res.item, "source": "merge"})
				Game.set_flag("tut_merge")
				Game.save_now()
				merged.emit(res)
			else:
				Sfx.play("invalid")
				message.emit("merge." + res.reason)
				if mr.board[cell] != "":
					selected = cell
	selection_changed.emit(selected)
