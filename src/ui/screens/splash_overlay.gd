class_name SplashOverlay
extends Control
## Launch splash: paper background, the doodle flowerpot and the game name in English and
## Arabic. Holds about 1.6 s, any tap or key skips it, no flashing. With reduced motion it
## appears already settled and simply disappears instead of scaling and fading.

signal done

var t := 0.0
var life := 1.6
var closing := false
var fade := 0.0
var started := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	if OS.get_environment("DBG") == "1":
		print("DBG splash ready, frame=", Engine.get_process_frames())

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_close()
	elif e is InputEventScreenTouch and e.pressed:
		_close()

func _unhandled_key_input(_e: InputEvent) -> void:
	_close()

func _close() -> void:
	if closing:
		return
	if UI.reduced_motion():
		_finish()
	else:
		closing = true

func _process(dt: float) -> void:
	if OS.get_environment("DBG") == "1" and Engine.get_process_frames() == 5:
		print("DBG f5 size=", size, " visible=", visible, " in_tree=", is_inside_tree(), " anchors=", anchor_left, ",", anchor_top, ",", anchor_right, ",", anchor_bottom, " parent=", get_parent().get_class(), " psize=", (get_parent() as Control).size if get_parent() is Control else "?")
	if size.x < 100.0 and get_parent() is Control:
		var ps: Vector2 = (get_parent() as Control).size
		if ps.x > 100.0:
			position = Vector2.ZERO
			size = ps
	if not started:
		return
	t += dt
	if UI.reduced_motion():
		if t >= life:
			_finish()
	elif closing:
		fade += dt * 4.0
		if fade >= 1.0:
			_finish()
	elif t >= life:
		closing = true
	modulate.a = 1.0 - fade
	queue_redraw()

func _finish() -> void:
	if OS.get_environment("DBG") == "1":
		print("DBG splash finish, frame=", Engine.get_process_frames(), " t=", t)
	done.emit()
	queue_free()

func _draw() -> void:
	if size.x < 100.0:
		return
	if not started and OS.get_environment("DBG") == "1":
		print("DBG splash first draw, frame=", Engine.get_process_frames(), " size=", size)
	started = true
	var vp := size
	var c := vp / 2.0
	var u := minf(vp.x, vp.y) / 810.0
	draw_rect(Rect2(Vector2.ZERO, vp), Doodle.col("paper", 1.0))
	Doodle.shape(self, Doodle.rect_pts(Rect2(Vector2.ZERO, vp)), "paper", 1.0, 8.0, "paper", 1.0)
	Doodle.shape(self, Doodle.ellipse_pts(c + Vector2(0, vp.y * 0.66), vp.x * 0.7, vp.y * 0.24, 24), "leaf", 3.0, 8.0, "leaf_dark", 0.3)
	var grow := 1.0
	if not UI.reduced_motion():
		grow = clampf(t * 3.0, 0.0, 1.0)
		grow = 1.0 - (1.0 - grow) * (1.0 - grow)
	var f := get_theme_default_font()
	var ink := Doodle.col("ink", grow)
	Doodle.stroke(self, Doodle.ellipse_pts(c + Vector2(0, -170 * u), 170 * u * grow, 170 * u * grow, 24), true, ink, 14.0 * u, 7.0)
	ItemArt.draw(self, "flowerpot", "rose", c + Vector2(0, -148 * u), 245 * u * grow, 11.0)
	Doodle.circle(self, c + Vector2(130, -312) * u * grow, 16.0 * u, "sun", 5.0, 6.0)
	draw_string(f, c + Vector2(-400 * u, 95 * u), Loc.t("game.name_en"), HORIZONTAL_ALIGNMENT_CENTER, 800 * u, 84 * u, ink)
	draw_string(f, c + Vector2(-400 * u, 205 * u), Loc.t("game.name_ar"), HORIZONTAL_ALIGNMENT_CENTER, 800 * u, 72 * u, Doodle.col("pencil", grow))
