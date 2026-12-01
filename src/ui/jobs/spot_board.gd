class_name SpotBoard
extends Control
## Spot and find board. A cluttered garden picture and a strip of things to find. Tap them. Misses only cost stamps.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

var level: Dictionary
var found: Array = []
var misses := 0
var taps := 0
var finished := false
var hint_target := -1
var hint_tier := 0
var hint_left := 0.0
var marks: Array = []     # [{pos, age}] missed taps, fade out
var t := 0.0
var _scene := Rect2()
var _strip := Rect2()

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	found = []
	misses = 0
	taps = 0
	finished = false
	hint_target = -1
	marks = []
	queue_redraw()

func can_undo() -> bool:
	return false

func undo() -> void:
	pass

func status() -> String:
	return Loc.t("job.spot.status", {"n": found.size(), "total": level.targets.size()})

func hint(tier: int) -> Dictionary:
	hint_target = SpotLogic.next_target(level, found)
	if hint_target < 0:
		return {"key": "puzzle.no_hint", "args": {}}
	hint_tier = tier
	hint_left = 5.0
	return {"key": "job.spot.hint_close" if tier == 1 else "job.spot.hint_area", "args": {}}

func _process(dt: float) -> void:
	t += dt
	if level.is_empty():
		return
	if hint_left > 0.0:
		hint_left -= dt
		if hint_left <= 0.0:
			hint_target = -1
	for m in marks:
		m.age += dt
	marks = marks.filter(func(m): return m.age < 0.8)
	if UI.redraw_due(self, dt):
		queue_redraw()

func _layout() -> void:
	var strip_w := minf(220.0, size.x * 0.2)
	var avail := Vector2(size.x - strip_w - 50.0, size.y - 20.0)
	var asp := float(level.aspect)
	var sh := minf(avail.y, avail.x / asp)
	_scene = Rect2(Vector2(20, (size.y - sh) / 2.0), Vector2(sh * asp, sh))
	_strip = Rect2(Vector2(_scene.end.x + 20, 10), Vector2(strip_w, size.y - 20))

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or finished:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed and _scene.has_point(e.position):
		var sp := Vector2((e.position.x - _scene.position.x) / _scene.size.x, (e.position.y - _scene.position.y) / _scene.size.y)
		taps += 1
		var i := SpotLogic.hit(level, found, sp)
		if i >= 0:
			found.append(i)
			hint_target = -1
			Sfx.play("place")
			Game.buzz(10)
			changed.emit()
			if SpotLogic.is_solved(level, found):
				finished = true
				Sfx.play("restore")
				completed.emit(taps, SpotLogic.stamps_for(level, misses))
		else:
			misses += 1
			marks.append({"pos": e.position, "age": 0.0})
			Sfx.play("invalid")
			rejected.emit("spot_miss")

func _p(n: Array) -> Vector2:
	return _scene.position + Vector2(float(n[0]) * _scene.size.x, float(n[1]) * _scene.size.y)

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var f := get_theme_default_font()
	var H := _scene.size.y
	Doodle.shape(self, Doodle.round_rect_pts(_scene.grow(8), 18), "leaf", 3.0, 5.0, "ink", 0.45)
	Doodle.shape(self, Doodle.round_rect_pts(_scene, 14), "paper_dark", 4.0, 3.0, "pencil", 0.55)
	for c in level.clutter:
		if int(c.z) == 0:
			ItemArt.draw(self, c.shape, c.color, _p(c.pos), H * 0.13, float(c.pos[0] * 50.0))
	for i in level.targets.size():
		var tg: Dictionary = level.targets[i]
		ItemArt.draw(self, tg.shape, tg.color, _p(tg.pos), H * SpotLogic.SIZE, float(i), 0.5 if found.has(i) else 1.0)
	for c in level.clutter:
		if int(c.z) == 1:
			ItemArt.draw(self, c.shape, c.color, _p(c.pos), H * 0.13, float(c.pos[0] * 50.0))
	for i in found:
		var p := _p(level.targets[i].pos)
		Doodle.stroke(self, Doodle.ellipse_pts(p, H * 0.11, H * 0.11, 18), true, Doodle.col("leaf_dark"), 7.0, 3.0)
		Doodle.stroke(self, PackedVector2Array([p + Vector2(-0.04, 0.0) * H, p + Vector2(-0.01, 0.04) * H, p + Vector2(0.05, -0.05) * H]), false, Doodle.col("leaf_dark"), 7.0, 4.0)
	if hint_target >= 0:
		var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
		var tp := _p(level.targets[hint_target].pos)
		var rad := H * (0.12 if hint_tier == 1 else 0.36)
		Doodle.stroke(self, Doodle.ellipse_pts(tp, rad, rad, 22), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 8.0, 6.0)
	for m in marks:
		var a: float = 1.0 - m.age / 0.8
		Doodle.line(self, m.pos + Vector2(-16, -16), m.pos + Vector2(16, 16), Doodle.col("invalid", a), 6.0, 1.0)
		Doodle.line(self, m.pos + Vector2(16, -16), m.pos + Vector2(-16, 16), Doodle.col("invalid", a), 6.0, 2.0)
	# the list of things to find
	Doodle.shape(self, Doodle.round_rect_pts(_strip, 16), "card", 5.0, 4.0)
	draw_string(f, _strip.position + Vector2(0, 40), Loc.t("job.spot.find"), HORIZONTAL_ALIGNMENT_CENTER, _strip.size.x, 28, Doodle.col("pencil"))
	var n: int = level.targets.size()
	var rowh := minf((_strip.size.y - 60.0) / n, 120.0)
	for i in n:
		var tg: Dictionary = level.targets[i]
		var c := _strip.position + Vector2(_strip.size.x / 2.0, 60.0 + rowh * (i + 0.5))
		ItemArt.draw(self, tg.shape, tg.color, c, rowh * 0.8, float(i) + 20.0, 0.35 if found.has(i) else 1.0)
		if found.has(i):
			Doodle.stroke(self, PackedVector2Array([c + Vector2(-26, 2), c + Vector2(-8, 22), c + Vector2(30, -22)]), false, Doodle.col("leaf_dark"), 7.0, 4.0)
