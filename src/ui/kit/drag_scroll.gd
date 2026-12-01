class_name DragScroll
extends ScrollContainer
## A vertical scroll area you can drag with a finger, even when the drag starts on a button or slider.
## The content follows the finger 1:1, then glides a little after release (momentum).
## Godot's own touch scrolling is switched off (huge deadzone) so two scrollers never fight each other.
## When a drag takes over, buttons ignore the release so nothing is tapped by accident.

static var dragged := false     # true from the moment a drag starts until the next press anywhere
const THRESHOLD := 12.0
const FRICTION := 4.5           # momentum fades with exp(-FRICTION * t)
const MIN_FLING := 250.0        # units per second needed to glide at all

var _down := false
var _active := false
var _start := Vector2.ZERO
var _start_scroll := 0.0
var _pos := 0.0
var _samples: Array = []        # [{t, y}] of the last moments of the drag
var _vel := 0.0

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll_deadzone = 100000

func _max_scroll() -> float:
	var bar := get_v_scroll_bar()
	return maxf(0.0, bar.max_value - bar.page)

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = get_global_rect().has_point(e.position)
			_active = false
			_vel = 0.0
			_start = e.position
			_samples = []
		else:
			if _active:
				_vel = _fling_velocity()
			_down = false
			_active = false
	elif e is InputEventMouseMotion and _down:
		var d: Vector2 = e.position - _start
		if not _active and absf(d.y) > THRESHOLD and absf(d.y) > absf(d.x):
			_active = true
			dragged = true
			_pos = float(scroll_vertical)
			_start_scroll = _pos
			_start = e.position
			d = Vector2.ZERO
		if _active:
			_pos = clampf(_start_scroll - d.y, 0.0, _max_scroll())
			scroll_vertical = int(_pos)
			_samples.append({"t": Time.get_ticks_msec(), "y": _pos})
			if _samples.size() > 8:
				_samples.pop_front()
			get_viewport().set_input_as_handled()

func _fling_velocity() -> float:
	if _samples.size() < 2:
		return 0.0
	var now := Time.get_ticks_msec()
	var last: Dictionary = _samples.back()
	if now - int(last.t) > 90:
		return 0.0       # the finger rested before lifting: no glide
	var first: Dictionary = _samples[0]
	for s in _samples:
		if now - int(s.t) < 120:
			first = s
			break
	var dt := float(int(last.t) - int(first.t)) / 1000.0
	if dt <= 0.001:
		return 0.0
	var v := (float(last.y) - float(first.y)) / dt
	return v if absf(v) >= MIN_FLING else 0.0

func _process(dt: float) -> void:
	if _vel == 0.0 or _down:
		return
	_pos = clampf(_pos + _vel * dt, 0.0, _max_scroll())
	scroll_vertical = int(_pos)
	_vel *= exp(-FRICTION * dt)
	if absf(_vel) < 20.0 or _pos <= 0.0 or _pos >= _max_scroll():
		_vel = 0.0

## Sizes the scroll area to its content, but never taller than max_h.
func fit(content: Control, max_h: float) -> void:
	custom_minimum_size.y = minf(content.get_combined_minimum_size().y + 6.0, max_h)
