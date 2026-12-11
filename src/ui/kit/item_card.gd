class_name ItemCard
extends Control
## The card that opens when something on a shelf is tapped: its own art, its short name, its full
## name, where it came from and the one line written about it. No buttons: tapping anywhere closes it.

signal dismissed

var shape := "round"
var color_token := "sky"
var title_text := ""
var full_name := ""
var place_text := ""
var line_text := ""

func setup(d: Dictionary) -> ItemCard:
	shape = str(d.get("shape", "round"))
	color_token = str(d.get("color", "sky"))
	title_text = str(d.get("label", ""))
	full_name = str(d.get("full", ""))
	place_text = str(d.get("place", ""))
	line_text = str(d.get("line", ""))
	return self

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var scrim := ColorRect.new()
	scrim.color = Doodle.col("ink", 0.34)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := DPanel.new("card", 28)
	panel.custom_minimum_size = Vector2(640, 320)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 28)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(row)
	var art := ItemIcon.new()
	art.shape = shape
	art.color_token = color_token
	art.custom_minimum_size = Vector2(120, 120)
	art.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(art)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	# The text column owns the width, so every line wraps inside the card instead of running past it.
	col.custom_minimum_size = Vector2(390, 0)
	row.add_child(col)
	col.add_child(UI.label(title_text, "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	if full_name != "" and full_name != title_text:
		var fn := UI.label(full_name, "small", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		fn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(fn)
	if place_text != "":
		var pl := UI.label(place_text, "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
		pl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(pl)
	if line_text != "":
		var sp := UI.spacer(Vector2(0, 10), false)
		col.add_child(sp)
		var ln := UI.label(line_text, "small", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		ln.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(ln)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		dismissed.emit()
	elif e is InputEventScreenTouch and e.pressed:
		dismissed.emit()
