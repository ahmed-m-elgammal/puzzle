class_name CollectionShelf
extends Control
## One shelf of the collection: a quiet title, its own count, the things standing on it and the
## edge under them. A thing that has not been found is a faint sketch of its own shape with no
## label, so a gap reads as a shape missing rather than as the word "Unknown" repeated.

var title := ""
var count := ""
var entries: Array = []      # [{"shape": String, "color": String, "label": String, "found": bool}]
var per_row := 0             # 0 = every entry on one row
var icon := 88.0
var row_h := 152.0
var _seed := 1.0

signal item_tapped(entry: Dictionary)

func setup(t: String, c: String, list: Array, icon_px: float, row_px: float, cells_per_row: int = 0) -> CollectionShelf:
	title = t
	count = c
	entries = list
	icon = icon_px
	row_h = row_px
	per_row = cells_per_row
	_seed = float(abs(t.hash()) % 40)
	custom_minimum_size = Vector2(0, row_h * float(rows()))
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()
	return self

func rows() -> int:
	if per_row <= 0:
		return 1
	return int(ceil(float(entries.size()) / float(per_row)))

## Each thing on the shelf is its own target, at least a comfortable touch tall.
func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton) or not e.pressed or e.button_index != MOUSE_BUTTON_LEFT:
		return
	var cols := entries.size() if per_row <= 0 else per_row
	if cols <= 0:
		return
	var cell := size.x / float(cols)
	var hit_h := maxf(UI.min_touch(), row_h)
	for i in entries.size():
		var r := i / cols
		var top := float(r) * row_h
		if Rect2(cell * float(i % cols), top, cell, hit_h).has_point(e.position):
			item_tapped.emit(entries[i])
			return

func _draw() -> void:
	var f := get_theme_default_font()
	var body := UI.font_size("body")
	var small := UI.font_size("small")
	draw_string(f, Vector2(0, body - 6.0), title, HORIZONTAL_ALIGNMENT_LEFT, -1, body, Doodle.col("leaf_dark"))
	if count != "":
		draw_string(f, Vector2(size.x - 400.0, small - 2.0), count, HORIZONTAL_ALIGNMENT_RIGHT, 400.0, small, Doodle.col("pencil"))
	var cols := entries.size() if per_row <= 0 else per_row
	if cols <= 0:
		return
	var cell := size.x / float(cols)
	# Every cell reserves the same label line whether or not it has one: an empty slot keeps the
	# grid, so items, labels and shelf edges line up row after row and every shelf is one height.
	var label_band := 26.0
	for i in entries.size():
		var e: Dictionary = entries[i]
		var r := i / cols
		var top := float(r) * row_h + 32.0
		var cx := cell * (float(i % cols) + 0.5)
		var found := bool(e.get("found", false))
		ItemArt.draw(self, str(e.get("shape", "round")), str(e.get("color", "sky")) if found else "disabled",
			Vector2(cx, top + icon * 0.5), icon, float(i) + _seed, 1.0 if found else 0.34)
		var label := str(e.get("label", ""))
		if found and label != "":
			var w := cell - 10.0
			draw_multiline_string(f, Vector2(cx - w * 0.5, top + icon + label_band), label,
				HORIZONTAL_ALIGNMENT_CENTER, w, small, 1, Doodle.col("ink"))
	for r in rows():
		var edge := float(r) * row_h + row_h - 6.0
		Doodle.line(self, Vector2(0, edge), Vector2(size.x, edge), Doodle.col("wood", 0.5), 3.0, _seed + float(r))
		Doodle.line(self, Vector2(0, edge + 5.0), Vector2(size.x, edge + 5.0), Doodle.col("pencil", 0.18), 1.6, _seed + 1.0 + float(r))
