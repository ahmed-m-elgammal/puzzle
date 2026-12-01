extends Control
## Test-only: residents with and without their outfits side by side, scaled up.
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Doodle.col("paper"))
	var ids := ["pip", "wren", "bramble", "quill", "marmalade"]
	for k in 2:
		for i in ids.size():
			var c := Vector2(160 + i * 260, 170 + k * 300)
			draw_set_transform(c, 0, Vector2(1.6, 1.6))
			var rid: String = ids[i]
			if rid == "pip": PipBubble.draw_pip(self, Vector2.ZERO, 90.0, 0.0)
			elif rid == "wren": ItemArt.draw(self, "bird", "sky", Vector2.ZERO, 110, 5.0)
			elif rid == "bramble":
				Doodle.shape(self, PackedVector2Array([Vector2(-60, 30), Vector2(50, 30), Vector2(80, 10), Vector2(55, 0), Vector2(-50, 0)]), "clay", 3.0, 4.0)
				Doodle.shape(self, Doodle.ellipse_pts(Vector2(-10, -20), 45, 45, 16), "sun", 4.0, 4.0)
			elif rid == "quill":
				ItemArt.draw(self, "book", "sky", Vector2(0, 60), 120, 3.0)
				for j in 4:
					Doodle.shape(self, Doodle.ellipse_pts(Vector2(-14, 30 - j * 30), 26, 24, 14), "leaf", float(j), 3.5)
				Doodle.stroke(self, Doodle.ellipse_pts(Vector2(-23, -90), 9, 9, 10), true, Doodle.col("ink"), 3.0, 8.0)
				Doodle.stroke(self, Doodle.ellipse_pts(Vector2(-3, -90), 9, 9, 10), true, Doodle.col("ink"), 3.0, 9.0)
			else:
				Doodle.shape(self, Doodle.ellipse_pts(Vector2(0, 10), 70, 40, 16), "sun", 3.0, 4.0)
				Doodle.shape(self, Doodle.ellipse_pts(Vector2(-56, -14), 34, 30, 14), "sun", 4.0, 4.0)
			if k == 1:
				OutfitOverlay.draw(self, rid, Vector2.ZERO)
			draw_set_transform(Vector2.ZERO, 0, Vector2.ONE)
