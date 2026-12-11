class_name DButton
extends Control
## Hand-drawn paper button. Touch-friendly (min 88px tall by default), has pressed, disabled and focus states.

signal pressed

var kind := "secondary"       # primary | secondary | icon | danger
var text := "":
	set(v):
		text = v
		if _label:
			_label.text = v
var icon_shape := ""
var icon_color := "ink"
var disabled := false:
	set(v):
		disabled = v
		queue_redraw()
var glow := false:
	set(v):
		glow = v
		set_process(v and not UI.reduced_motion())
		queue_redraw()
var _t := 0.0
var _down := false
var _hover := false
var _label: Label
var _seed := 3.0

static func make(txt: String, k: String = "secondary", size_v: Vector2 = Vector2(240, 88)) -> DButton:
	var b := DButton.new()
	b.kind = k
	size_v.y = maxf(size_v.y, UI.min_touch())
	b.custom_minimum_size = size_v
	b.text = txt
	return b

## Shrinks the label until it fits inside the button, so a long word in another language is not cut off.
## Call it after the button is in the tree, when the theme font is available.
func fit_text(min_size: int = 20) -> void:
	if _label == null:
		return
	var room := custom_minimum_size.x - 40.0
	if room <= 0:
		return
	var f := get_theme_default_font()
	if f == null:
		return
	var fs := 32
	while fs > min_size and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 2
	_label.add_theme_font_size_override("font_size", fs)

func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_label = UI.label(text, "body", "ink")
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.offset_left = 18 + (56 if icon_shape != "" else 0)
	_label.offset_right = -18
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_label)
	_seed = float(abs(text.hash()) % 50)
	resized.connect(queue_redraw)
	set_process(glow and not UI.reduced_motion())   # only a glowing button animates; idle buttons cost nothing

func _process(dt: float) -> void:
	_t += dt
	if UI.redraw_due(self, dt):
		queue_redraw()

func set_icon(shape: String, color: String) -> DButton:
	icon_shape = shape
	icon_color = color
	if _label:
		_label.offset_left = 18 + 56
	queue_redraw()
	return self

func _gui_input(e: InputEvent) -> void:
	if disabled:
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			DragScroll.dragged = false
			_down = true
			queue_redraw()
		else:
			var was := _down
			_down = false
			queue_redraw()
			if was and not DragScroll.dragged and Rect2(Vector2.ZERO, size).has_point(e.position):
				Sfx.play("button")
				Game.buzz(10)
				pressed.emit()
	elif e is InputEventKey and e.pressed and (e.keycode == KEY_ENTER or e.keycode == KEY_SPACE) and has_focus():
		Sfx.play("button")
		pressed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_down = false
		_hover = false
		queue_redraw()
	elif what == NOTIFICATION_MOUSE_ENTER:
		_hover = true
		queue_redraw()
	elif what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()

func _draw() -> void:
	var off := Vector2(0, 4) if _down else Vector2.ZERO
	var r := Rect2(Vector2(6, 4), size - Vector2(12, 12))
	var fill_tok := "card"
	match kind:
		"primary":
			fill_tok = "leaf"
		"danger":
			fill_tok = "rose"
		"icon":
			fill_tok = "card"
	if disabled:
		fill_tok = "paper_dark"
	var alpha := 0.55 if disabled else 1.0
	# shadow
	var sh_pts := Doodle.round_rect_pts(Rect2(r.position + Vector2(0, 7), r.size), 22)
	Doodle.fill(self, sh_pts, Doodle.col("ink", 0.14), _seed)
	var rr := Rect2(r.position + off, r.size)
	var pts := Doodle.round_rect_pts(rr, 22)
	Doodle.shape(self, pts, fill_tok, _seed, 4.0, "ink", alpha)
	if glow and not disabled:
		var pulse := 0.5 + 0.5 * sin(_t * 3.0) if not UI.reduced_motion() else 1.0
		Doodle.stroke(self, Doodle.round_rect_pts(rr.grow(6 + 3 * pulse), 28), true, Doodle.col("sun", 0.55 + 0.45 * pulse), 6.0, _seed + 7)
	if _hover and not disabled and not _down:
		Doodle.stroke(self, Doodle.round_rect_pts(rr.grow(4), 26), true, Doodle.col("highlight"), 3.0, _seed + 3)
	if has_focus():
		Doodle.stroke(self, Doodle.round_rect_pts(rr.grow(8), 30), true, Doodle.col("sun"), 5.0, _seed + 5)
	if icon_shape != "":
		var is_rtl := Loc.is_rtl()
		var cx := (size.x - 50.0) if is_rtl else 50.0
		ItemArt.draw(self, icon_shape, icon_color, Vector2(cx, size.y / 2 - 4) + off, 52, _seed, alpha)
	if _label:
		_label.position = off
		_label.modulate.a = alpha
