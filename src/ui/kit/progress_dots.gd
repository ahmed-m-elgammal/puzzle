class_name ProgressDots
extends Control
## Progress for a small target, as dots rather than a bar: filled leaves for what is done,
## empty rings for what is not. Quiet enough to sit beside a name.

var have := 0
var total := 0
var _seed := 1.0

const DOT := 10.0
const GAP := 5.0

func setup(done: int, of: int, seed_val: float = 1.0) -> ProgressDots:
	have = done
	total = of
	_seed = seed_val
	custom_minimum_size = Vector2(float(total) * (DOT + GAP) - GAP, DOT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self

func _draw() -> void:
	var r := DOT * 0.5
	for i in total:
		var c := Vector2(r + float(i) * (DOT + GAP), size.y * 0.5)
		if i < have:
			Doodle.fill(self, Doodle.ellipse_pts(c, r, r, 10), Doodle.col("leaf", 0.85), _seed + float(i))
		else:
			Doodle.stroke(self, Doodle.ellipse_pts(c, r, r, 10), true, Doodle.col("disabled", 0.9), 1.6, _seed + float(i))
