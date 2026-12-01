class_name DPanel
extends PanelContainer
## Paper card container with a wobbly inked border.

var fill_token := "card"
var pad := 24
var _seed := 5.0

func _init(token: String = "card", padding: int = 24) -> void:
	fill_token = token
	pad = padding
	mouse_filter = Control.MOUSE_FILTER_PASS

func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var m := MarginContainer.new()
	# children added to a margin wrapper via add_content
	resized.connect(queue_redraw)
	_seed = float(abs(get_path().hash()) % 40)

func _draw() -> void:
	var r := Rect2(Vector2(5, 4), size - Vector2(10, 10))
	Doodle.fill(self, Doodle.round_rect_pts(Rect2(r.position + Vector2(0, 8), r.size), 24), Doodle.col("ink", 0.13), _seed)
	Doodle.shape(self, Doodle.round_rect_pts(r, 24), fill_token, _seed, 4.0)

## Adds a padded content box and returns it for building into.
func body() -> VBoxContainer:
	var m := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, pad)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	m.add_child(v)
	add_child(m)
	return v
