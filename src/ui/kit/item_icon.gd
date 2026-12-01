class_name ItemIcon
extends Control
## Draws one item or decoration as a doodle. Optional silhouette mode for undiscovered items.

var item_id := ""
var shape := "round"
var color_token := "sky"
var silhouette := false
var dimmed := false
var seed_val := 1.0

func setup(id: String, is_decoration: bool = false) -> ItemIcon:
	item_id = id
	var d: Dictionary = Game.content.decorations.get(id, {}) if is_decoration else Game.content.item(id)
	shape = d.get("shape", "round")
	color_token = d.get("color", "sky")
	seed_val = float(abs(id.hash()) % 97)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(96, 96)
	queue_redraw()
	return self

func _draw() -> void:
	var s: float = min(size.x, size.y) * 0.92
	var c := size / 2.0
	if silhouette:
		ItemArt.draw(self, shape, "disabled", c, s, seed_val, 0.45)
		var f := get_theme_default_font()
		draw_string(f, c + Vector2(-12, 14), "?", HORIZONTAL_ALIGNMENT_CENTER, -1, int(s * 0.5), Doodle.col("pencil"))
	else:
		ItemArt.draw(self, shape, color_token, c, s, seed_val, 0.45 if dimmed else 1.0)
