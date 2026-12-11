class_name WordBoard
extends Control
## Word garden board. A ring of letter tiles on the left, the garden words to spell on the right.
## Touch first: tap letters in order, or drag across them (lifting your finger checks the word). Check, Clear and Shuffle buttons too.
## English and Arabic use separate word lists. Wrong tries cost nothing but a stamp.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var wset: Dictionary
var rtl_letters := false   # from the manifest: joined letters read right to left
var order: Array = []          # tile slot -> letter index
var picked: Array = []         # slots in the order tapped
var found: Array = []
var bonus: Array = []
var revealed := {}             # target index -> letters shown as help
var misses := 0
var taps := 0
var finished := false
var dragging := false
var dragged_over := false
var hint_target := -1
var hint_tier := 0
var hint_left := 0.0
var flash := ""
var flash_left := 0.0
var t := 0.0
var _tiles: Array = []         # [Vector2 center]
var _tile_r := 40.0
var _ring := Rect2()
var _slots := Rect2()
var _btns := {}                # name -> Rect2

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	rtl_letters = Locales.letter_joining(Loc.locale)
	wset = WordLogic.set_for(lv, Loc.locale)
	restart()

func restart() -> void:
	order = range(wset.letters.size())
	picked = []
	found = []
	bonus = []
	revealed = {}
	misses = 0
	taps = 0
	finished = false
	dragging = false
	hint_target = -1
	flash = ""
	queue_redraw()

func can_undo() -> bool:
	return false

func undo() -> void:
	pass

func status() -> String:
	return Loc.t("job.word.status", {"n": found.size(), "total": wset.targets.size()})

func hint(tier: int) -> Dictionary:
	hint_target = WordLogic.next_target(wset, found)
	if hint_target < 0:
		return {"key": "puzzle.no_hint", "args": {}}
	hint_tier = tier
	hint_left = 5.0
	if tier == 1:
		revealed[hint_target] = maxi(int(revealed.get(hint_target, 0)), 1)
		return {"key": "job.word.hint_letter", "args": {}}
	return {"key": "job.word.hint_slot", "args": {}}

func _process(dt: float) -> void:
	t += dt
	if hint_left > 0.0:
		hint_left -= dt
		if hint_left <= 0.0:
			hint_target = -1
	if flash_left > 0.0:
		flash_left -= dt
	if not level.is_empty():
		if UI.redraw_due(self, dt):
			queue_redraw()

func _layout() -> void:
	var n: int = wset.letters.size()
	var left_w := minf(size.x * 0.44, size.y * 1.05)
	var cx := 20.0 + left_w / 2.0
	# the ring lives between the word strip at the top and the hint line just under the board, so no letter tile
	# can cover either of them, in any language and whatever the hint's length
	var top_room := 104.0
	var bottom_room := 26.0
	var avail := maxf(size.y - top_room - bottom_room, 120.0)
	var ring_r := minf(left_w, size.y) * 0.5 - 92.0
	_tile_r = clampf(ring_r * 0.55, 40.0, 64.0) if n > 3 else 64.0
	ring_r = minf(ring_r, avail * 0.5 - _tile_r)
	var cy := top_room + avail * 0.5
	_ring = Rect2(Vector2(cx - left_w / 2.0, 0), Vector2(left_w, size.y))
	_tiles = []
	for i in n:
		var a := -PI / 2.0 + TAU * i / n
		_tiles.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * ring_r)
	_slots = Rect2(Vector2(_ring.end.x + 20, 10), Vector2(size.x - _ring.end.x - 40, size.y - 130))
	var by := size.y - 100.0
	var bw := (_slots.size.x - 24.0) / 3.0
	_btns = {"check": Rect2(Vector2(_slots.position.x, by), Vector2(bw, 84)), "clear": Rect2(Vector2(_slots.position.x + bw + 12, by), Vector2(bw, 84)),
		"shuffle": Rect2(Vector2(_slots.position.x + (bw + 12) * 2, by), Vector2(bw, 84))}

func _tile_at(p: Vector2) -> int:
	for i in _tiles.size():
		if p.distance_to(_tiles[i]) <= _tile_r * 1.1:
			return i
	return -1

func _current_word() -> String:
	var s := ""
	for slot in picked:
		s += String(wset.letters[order[slot]])
	return s

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_layout()
		if e.pressed:
			for k in _btns:
				if _btns[k].has_point(e.position):
					_button(k)
					return
			var i := _tile_at(e.position)
			if i >= 0:
				dragging = true
				dragged_over = false
				taps += 1
				if picked.has(i):
					if picked.back() == i:
						picked.pop_back()
				else:
					picked.append(i)
					Sfx.play("select", 1.0 + 0.06 * picked.size())
		else:
			if dragging and dragged_over and picked.size() >= 2:
				_submit()
			dragging = false
	elif e is InputEventMouseMotion and dragging:
		var i := _tile_at(e.position)
		if i >= 0 and not picked.has(i):
			picked.append(i)
			dragged_over = true
			Sfx.play("select", 1.0 + 0.06 * picked.size())
		elif i >= 0 and picked.size() >= 2 and picked[picked.size() - 2] == i:
			picked.pop_back()   # sliding back over the last tile un-picks it

func _button(k: String) -> void:
	Sfx.play("button")
	match k:
		"check":
			_submit()
		"clear":
			picked = []
		"shuffle":
			order.shuffle()
			picked = []

func _say(text: String) -> void:
	flash = text
	flash_left = 1.6

func _submit() -> void:
	var w := _current_word()
	picked = []
	var r := WordLogic.try_word(wset, found, bonus, w)
	match r.kind:
		"target":
			found.append(r.index)
			hint_target = -1
			Sfx.play("place")
			Game.buzz(10)
			_say(Loc.t("job.word.found"))
			changed.emit()
			if WordLogic.is_solved(wset, found):
				finished = true
				Sfx.play("restore")
				completed.emit(taps, WordLogic.stamps_for(misses))
		"extra":
			bonus.append(w)
			Sfx.play("reveal")
			_say(Loc.t("job.word.bonus"))
			changed.emit()
		"again":
			_say(Loc.t("job.word.again"))
		"short":
			_say(Loc.t("job.word.short"))
		_:
			misses += 1
			Sfx.play("invalid")
			rejected.emit("word_miss")

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var f := get_theme_default_font()
	# the word being spelled
	var cur := _current_word()
	var wr := Rect2(Vector2(_ring.position.x, 4), Vector2(_ring.size.x, 84))
	Doodle.shape(self, Doodle.round_rect_pts(wr.grow(-10), 16), "card", 2.0, 4.0, "ink", 0.9)
	draw_string(f, wr.position + Vector2(0, 58), cur, HORIZONTAL_ALIGNMENT_CENTER, wr.size.x, 52, Doodle.col("ink"))
	# link lines between picked tiles
	if picked.size() >= 2:
		for i in range(1, picked.size()):
			draw_line(_tiles[picked[i - 1]], _tiles[picked[i]], Doodle.col("leaf_dark", 0.7), 10.0)
	for i in _tiles.size():
		var on := picked.has(i)
		var hl := hint_target >= 0 and hint_tier == 1 and String(wset.targets[hint_target]).substr(0, 1) == String(wset.letters[order[i]])
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		var c: Vector2 = _tiles[i]
		Doodle.shape(self, Doodle.ellipse_pts(c, _tile_r, _tile_r, 16), "leaf" if on else "card", float(i) + 3.0, 4.0, "ink", 1.0)
		if hl and not on:
			Doodle.stroke(self, Doodle.ellipse_pts(c, _tile_r + 8, _tile_r + 8, 20), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 7.0, 5.0)
		draw_string(f, c + Vector2(-_tile_r, _tile_r * 0.36), String(wset.letters[order[i]]), HORIZONTAL_ALIGNMENT_CENTER, _tile_r * 2.0, int(_tile_r * 1.15), Doodle.col("ink"))
	# the words to find
	var n: int = wset.targets.size()
	var rowh := minf((_slots.size.y - 10.0) / n, 96.0)
	for ti in n:
		var word: String = wset.targets[ti]
		var L := word.length()
		var bs := minf(rowh - 10.0, (_slots.size.x - 20.0) / maxf(L, 1.0) - 6.0)
		bs = minf(bs, 64.0)
		var row_w := L * (bs + 6.0) - 6.0
		var x0 := _slots.position.x + (_slots.size.x - row_w) / 2.0
		var y0 := _slots.position.y + ti * rowh + (rowh - bs) / 2.0
		var done := found.has(ti)
		for k in L:
			var kx := (L - 1 - k) if rtl_letters else k
			var r := Rect2(Vector2(x0 + kx * (bs + 6.0), y0), Vector2(bs, bs))
			var glow := hint_target == ti and hint_tier != 1
			Doodle.shape(self, Doodle.round_rect_pts(r, bs * 0.2), "leaf" if done else "card", float(ti * 9 + k), 3.0, "ink", 1.0 if done else 0.85)
			if glow:
				var pulse2 := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
				Doodle.stroke(self, Doodle.round_rect_pts(r.grow(3), bs * 0.2), true, Doodle.col("sun", 0.4 + 0.5 * pulse2), 6.0, 5.0)
			var show := done or k < int(revealed.get(ti, 0))
			if show:
				draw_string(f, r.position + Vector2(0, bs * 0.72), word.substr(k, 1), HORIZONTAL_ALIGNMENT_CENTER, bs, int(bs * 0.8), Doodle.col("ink" if done else "pencil"))
	# buttons
	for k in _btns:
		var br: Rect2 = _btns[k]
		Doodle.shape(self, Doodle.round_rect_pts(br, 16), "leaf" if k == "check" else "card", float(k.length()), 4.0, "ink", 1.0)
		draw_string(f, br.position + Vector2(0, br.size.y * 0.64), Loc.t("job.word." + k), HORIZONTAL_ALIGNMENT_CENTER, br.size.x, 34, Doodle.col("ink"))
	if flash_left > 0.0:
		draw_string(f, Vector2(_slots.position.x, _slots.end.y + 6), flash, HORIZONTAL_ALIGNMENT_CENTER, _slots.size.x, 30, Doodle.col("leaf_dark", minf(1.0, flash_left)))
	if bonus.size() > 0:
		draw_string(f, Vector2(_ring.position.x, size.y - 12), Loc.t("job.word.bonus_count", {"n": bonus.size()}), HORIZONTAL_ALIGNMENT_CENTER, _ring.size.x, 26, Doodle.col("pencil"))
