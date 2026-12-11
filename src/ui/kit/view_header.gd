class_name ViewHeader
extends Control
## The header the two collection views share: chapter tabs on the left, one quiet count on the right,
## and a wobbly rule under the lot. The active tab is the screen's own title, so nothing repeats.

signal chosen(id: String)

const HEIGHT := 124.0

var tabs: Array = []        # [{"id": String, "text": String}]
var active_id := ""
var count_text := ""

func setup(list: Array, active: String, count: String) -> ViewHeader:
	tabs = list
	active_id = active
	count_text = count
	custom_minimum_size = Vector2(0, HEIGHT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()
	return self

func _draw() -> void:
	var f := get_theme_default_font()
	var fs := UI.font_size("title")
	var x := 0.0
	for t in tabs:
		var label := str(t.get("text", ""))
		var on := str(t.get("id", "")) == active_id
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(x, fs), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs,
			Doodle.col("ink") if on else Doodle.col("pencil", 0.7))
		if on:
			Doodle.line(self, Vector2(x, fs + 14.0), Vector2(x + w, fs + 14.0), Doodle.col("leaf_dark"), 3.4, 11.0)
		x += w + 54.0
	if count_text != "":
		draw_string(f, Vector2(size.x - 600.0, fs), count_text, HORIZONTAL_ALIGNMENT_RIGHT, 600.0,
			UI.font_size("small"), Doodle.col("pencil"))
	Doodle.line(self, Vector2(0, HEIGHT - 8.0), Vector2(size.x, HEIGHT - 8.0), Doodle.col("pencil", 0.26), 2.0, 4.0)

## Tabs are the only thing here that can be pressed, and only the one that is not already showing.
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or not e.pressed or e.button_index != MOUSE_BUTTON_LEFT:
		return
	var f := get_theme_default_font()
	var fs := UI.font_size("title")
	var x := 0.0
	for t in tabs:
		var label := str(t.get("text", ""))
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		if Rect2(x, 0, w, HEIGHT).has_point(e.position):
			if str(t.get("id", "")) != active_id:
				chosen.emit(str(t.get("id", "")))
			return
		x += w + 54.0
