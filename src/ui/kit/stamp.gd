class_name AchievementStamp
extends Control
## The mark an achievement leaves: a pressed green stamp once it has happened, an empty ring
## until then. Drawn with the same doodle primitives as everything else, no badge, no red.

var earned := false
var _seed := 1.0

func setup(on: bool, seed_val: float) -> AchievementStamp:
	earned = on
	_seed = seed_val
	custom_minimum_size = Vector2(44, 44)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()
	return self

func _draw() -> void:
	var c := size * 0.5
	if earned:
		Doodle.fill(self, Doodle.ellipse_pts(c + Vector2(0, 4), 21, 21, 16), Doodle.col("ink", 0.12), _seed)
		Doodle.shape(self, Doodle.ellipse_pts(c, 21, 21, 16), "leaf", _seed, 2.6)
		Doodle.stroke(self, Doodle.ellipse_pts(c, 14, 14, 14), true, Doodle.col("card", 0.7), 1.6, _seed + 7.0)
		ItemArt.draw(self, "leaf", "card", c, 24.0, _seed + 3.0, 0.95)
	else:
		Doodle.stroke(self, Doodle.ellipse_pts(c, 20, 20, 14), true, Doodle.col("disabled", 0.9), 2.2, _seed)
