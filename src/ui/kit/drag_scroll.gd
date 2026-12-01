class_name DragScroll
extends ScrollContainer
## A vertical scroll area you can drag with a finger, even when the drag starts on a button or slider.
## (Godot's own ScrollContainer only scrolls when the drag starts on empty space, which is nearly never in a settings list.)
## When a drag takes over, buttons ignore the release so nothing is tapped by accident.

static var dragged := false     # true from the moment a drag starts until the next press anywhere
const THRESHOLD := 14.0

var _down := false
var _active := false
var _start := Vector2.ZERO
var _start_scroll := 0

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			_down = get_global_rect().has_point(e.position)
			_active = false
			_start = e.position
			_start_scroll = scroll_vertical
		else:
			_down = false
			_active = false
	elif e is InputEventMouseMotion and _down:
		var d: Vector2 = e.position - _start
		if not _active and absf(d.y) > THRESHOLD and absf(d.y) > absf(d.x):
			_active = true
			dragged = true
			_start_scroll = scroll_vertical
			_start = e.position
			d = Vector2.ZERO
		if _active:
			scroll_vertical = _start_scroll - int(d.y)
			get_viewport().set_input_as_handled()

## Sizes the scroll area to its content, but never taller than max_h.
func fit(content: Control, max_h: float) -> void:
	custom_minimum_size.y = minf(content.get_combined_minimum_size().y + 6.0, max_h)
