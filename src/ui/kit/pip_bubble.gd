class_name PipBubble
extends Control
## Pip, the looping-ink-line guide, with a short dismissible speech card. Never blocks input outside itself.

signal dismissed
var key := ""
var args := {}
var t := 0.0
var _label: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(760, 190)
	_label = UI.label(Loc.t(key, args), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.position = Vector2(200, 24)
	_label.size = Vector2(530, 130)
	add_child(_label)
	size = Vector2(760, 190)

func _process(dt: float) -> void:
	t += dt
	if UI.redraw_due(self, dt):
		queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		dismissed.emit()

static func draw_pip(ci: CanvasItem, c: Vector2, s: float, time: float) -> void:
	var bob := 0.0 if UI.reduced_motion() else sin(time * 3.0) * 5.0
	var cc := c + Vector2(0, bob)
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0 * 1.5
		var rr := s * (0.25 + 0.55 * float(i) / 40.0)
		pts.append(cc + Vector2(cos(a) * rr, sin(a) * rr * 0.9))
	Doodle.stroke(ci, pts, false, Doodle.col("ink"), 7.0, 3.0)
	Doodle.circle(ci, cc + Vector2(s * 0.12, -s * 0.05), s * 0.1, "card", 2.0, 3.0)
	Doodle.circle(ci, cc + Vector2(s * 0.12, -s * 0.05), s * 0.04, "ink", 4.0, 2.0)

func _draw() -> void:
	draw_pip(self, Vector2(90, 100), 110.0, t)
	var r := Rect2(Vector2(180, 10), Vector2(570, 160))
	Doodle.fill(self, Doodle.round_rect_pts(Rect2(r.position + Vector2(0, 7), r.size), 24), Doodle.col("ink", 0.14), 1.0)
	Doodle.shape(self, Doodle.round_rect_pts(r, 24), "card", 5.0, 4.0)
	var tail := PackedVector2Array([Vector2(182, 90), Vector2(150, 110), Vector2(184, 120)])
	draw_colored_polygon(tail, Doodle.col("card"))
	Doodle.stroke(self, tail, false, Doodle.col("ink"), 4.0, 2.0)
	var f := get_theme_default_font()
	draw_string(f, Vector2(r.end.x - 120, r.end.y - 10), Loc.t("ui.tap_continue"), HORIZONTAL_ALIGNMENT_RIGHT, 110, 20, Doodle.col("pencil"))
