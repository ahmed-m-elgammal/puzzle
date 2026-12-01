class_name ChimeBoard
extends Control
## Memory sequence board (wind chimes). Watch the chimes ring, then ring them back. Wrong chimes replay the tune. Nothing is lost.

signal changed
signal rejected(reason: String)
signal completed(steps: int, stamps: int)

const KINDS := [
	{"shape": "flower", "color": "rose"}, {"shape": "flower", "color": "sun"}, {"shape": "flower", "color": "sky"},
	{"shape": "leaf", "color": "leaf"}, {"shape": "heart", "color": "clay"},
]
const PITCH := [0.84, 1.0, 1.19, 1.5, 1.78]
const STEP := 0.75

var level: Dictionary
var phase := "show"        # show | input | done
var pos := 0               # chimes rung correctly this attempt
var show_i := -1
var show_timer := 0.0
var show_gap := 0.0
var speed := 1.0
var attempts := 1
var actions := 0
var glow_pad := -1
var glow_left := 0.0
var wrong_pad := -1
var hint_pad := -1
var t := 0.0
var _rects: Array = []

func setup(lv: Dictionary, _content: Content) -> void:
	level = lv
	restart()

func restart() -> void:
	pos = 0
	attempts = 1
	actions = 0
	hint_pad = -1
	_start_show(0.8, 1.0)

func _start_show(delay: float, spd: float) -> void:
	phase = "show"
	show_i = -1
	show_gap = delay
	speed = spd
	glow_pad = -1
	hint_pad = -1
	queue_redraw()

func can_undo() -> bool:
	return phase == "input" and pos > 0

func undo() -> void:
	if can_undo():
		pos -= 1
		actions = maxi(0, actions - 1)
		hint_pad = -1

func status() -> String:
	if phase == "show":
		return Loc.t("job.chime.watch")
	return Loc.t("job.chime.status", {"n": pos, "total": level.sequence.size()})

func hint(tier: int) -> Dictionary:
	if phase == "show":
		return {"key": "job.chime.watch", "args": {}}
	var spd := 0.6 if tier == 1 else 1.0
	var keep_pos := pos
	_start_show(0.4, spd)
	pos = keep_pos
	if tier == 1:
		_hint_after_show = true
	return {"key": "job.chime.hint_tier1" if tier == 1 else "job.chime.hint_replay", "args": {}}

var _hint_after_show := false

func _ring(pad: int, dur: float = 0.5) -> void:
	glow_pad = pad
	glow_left = dur
	Sfx.play("select", PITCH[pad])

func _process(dt: float) -> void:
	t += dt
	if level.is_empty():
		return
	if glow_left > 0.0:
		glow_left -= dt
		if glow_left <= 0.0:
			glow_pad = -1
			wrong_pad = -1
	if phase == "show":
		show_gap -= dt
		if show_gap <= 0.0:
			show_i += 1
			if show_i >= level.sequence.size():
				phase = "input"
				glow_pad = -1
				if _hint_after_show and pos < level.sequence.size():
					hint_pad = int(level.sequence[pos])
				_hint_after_show = false
				changed.emit()
			else:
				_ring(int(level.sequence[show_i]), STEP * speed * 0.8)
				show_gap = STEP * speed
	if UI.redraw_due(self, dt):
		queue_redraw()

func _layout() -> void:
	_rects.clear()
	var k := int(level.pads)
	var w := minf((size.x - 80.0) / k, 260.0)
	var h := minf(size.y - 120.0, w * 1.15)
	var total := w * k
	var x0 := (size.x - total) / 2.0
	for i in k:
		_rects.append(Rect2(Vector2(x0 + i * w + 10, (size.y - h) / 2.0 + 30.0), Vector2(w - 20, h)))

func _gui_input(e: InputEvent) -> void:
	if level.is_empty() or phase != "input":
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.pressed:
		for i in _rects.size():
			if (_rects[i] as Rect2).grow(10).has_point(e.position):
				_tap(i)
				return

func _tap(pad: int) -> void:
	actions += 1
	hint_pad = -1
	var r := ChimeLogic.press(level, pos, pad)
	if r.ok:
		pos += 1
		_ring(pad, 0.4)
		Game.buzz(8)
		changed.emit()
		if r.done:
			phase = "done"
			Sfx.play("restore")
			completed.emit(actions, ChimeLogic.stamps_for(attempts))
	else:
		wrong_pad = pad
		glow_left = 0.5
		Sfx.play("invalid")
		attempts += 1
		pos = 0
		rejected.emit("chime_wrong")
		_start_show(1.1, 1.0)

func _draw() -> void:
	if level.is_empty():
		return
	_layout()
	var f := get_theme_default_font()
	var k := int(level.pads)
	# hanging bar
	var top := (_rects[0] as Rect2).position.y - 40.0
	Doodle.line(self, Vector2((_rects[0] as Rect2).position.x - 30, top), Vector2((_rects[k - 1] as Rect2).end.x + 30, top), Doodle.col("ink"), 10.0, 4.0)
	for i in k:
		var r: Rect2 = _rects[i]
		var on := glow_pad == i
		var sway := 0.0 if UI.reduced_motion() else sin(t * 1.6 + i) * 3.0
		Doodle.line(self, Vector2(r.get_center().x, top), Vector2(r.get_center().x + sway, r.position.y), Doodle.col("pencil"), 4.0, float(i))
		var rr := Rect2(r.position + Vector2(sway, 0), r.size)
		var tok := "highlight" if on else ("invalid" if wrong_pad == i else "card")
		Doodle.shape(self, Doodle.round_rect_pts(rr, 24), tok, float(i) + 2.0, 6.0 if on else 4.0)
		var kd: Dictionary = KINDS[i]
		var s := rr.size.x * (0.78 if on else 0.62)
		ItemArt.draw(self, kd.shape, kd.color, rr.get_center(), s, float(i * 3))
		if hint_pad == i:
			var pulse := 0.5 + 0.5 * sin(t * 6.0) if not UI.reduced_motion() else 1.0
			Doodle.stroke(self, Doodle.round_rect_pts(rr.grow(8), 26), true, Doodle.col("sun", 0.5 + 0.5 * pulse), 8.0, 7.0)
	# progress dots
	var n: int = level.sequence.size()
	var dw := 34.0
	var dx := (size.x - dw * n) / 2.0
	for j in n:
		var c := Vector2(dx + dw * (j + 0.5), size.y - 36.0)
		var filled := j < pos if phase == "input" or phase == "done" else j <= show_i
		Doodle.circle(self, c, 11.0, "sun" if filled else "paper_dark", float(j), 3.0)
