class_name ItemArt
extends RefCounted
## Draws doodle illustrations for items and decorations. Coordinates are unit space (-1..1) scaled to `s` px.
## Every shape keeps the same outline weight so the set reads as one sketchbook.

static func draw(ci: CanvasItem, shape: String, color_token: String, c: Vector2, s: float, seed: float = 1.0, alpha: float = 1.0) -> void:
	var h := s * 0.5
	var P := func(arr: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for a in arr:
			out.append(c + Vector2(a[0], a[1]) * h)
		return out
	var R := func(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
		return Doodle.rect_pts(Rect2(c + Vector2(x0, y0) * h, Vector2(x1 - x0, y1 - y0) * h))
	var E := func(cx: float, cy: float, rx: float, ry: float) -> PackedVector2Array:
		return Doodle.ellipse_pts(c + Vector2(cx, cy) * h, rx * h, ry * h, 16)
	var L := func(x0: float, y0: float, x1: float, y1: float, tok: String = "ink", w: float = -1.0) -> void:
		Doodle.line(ci, c + Vector2(x0, y0) * h, c + Vector2(x1, y1) * h, Doodle.col(tok, alpha), w, seed + x0 * 3 + y1)
	var fillc := color_token
	var sh := func(pts: PackedVector2Array, tok: String, sd: float = 0.0) -> void:
		Doodle.shape(ci, pts, tok, seed + sd, -1.0, "ink", alpha)
	match shape:
		"flower":
			L.call(0, 0.1, 0, 0.9, "leaf_dark")
			for i in 5:
				var a := TAU * i / 5 - PI / 2
				sh.call(E.call(cos(a) * 0.38, -0.3 + sin(a) * 0.38, 0.3, 0.3), fillc, i)
			sh.call(E.call(0, -0.3, 0.2, 0.2), "sun", 9)
		"leaf":
			sh.call(P.call([[0, -0.95], [0.5, -0.35], [0.5, 0.3], [0.2, 0.7], [0, 0.95], [-0.2, 0.7], [-0.5, 0.3], [-0.5, -0.35]]), fillc)
			L.call(0, -0.7, 0, 0.8, "leaf_dark", 3.0)
			L.call(0, -0.1, 0.3, -0.35, "leaf_dark", 3.0)
			L.call(0, 0.2, -0.3, -0.05, "leaf_dark", 3.0)
		"mushroom":
			sh.call(R.call(-0.22, 0.0, 0.22, 0.85), "paper_dark")
			sh.call(P.call([[-0.85, 0.05], [-0.7, -0.45], [-0.3, -0.8], [0.3, -0.8], [0.7, -0.45], [0.85, 0.05]]), fillc, 2)
			sh.call(E.call(-0.25, -0.4, 0.12, 0.1), "card", 3)
			sh.call(E.call(0.28, -0.3, 0.1, 0.08), "card", 4)
		"can":
			sh.call(P.call([[-0.55, -0.25], [0.45, -0.25], [0.5, 0.75], [-0.6, 0.75]]), fillc)
			L.call(0.45, 0.0, 0.9, -0.5)
			sh.call(P.call([[0.8, -0.65], [1.0, -0.45], [0.85, -0.35]]), fillc, 3)
			Doodle.stroke(ci, P.call([[-0.5, -0.25], [-0.85, 0.05], [-0.55, 0.45]]), false, Doodle.col("ink", alpha), -1.0, seed + 5)
		"blade":
			sh.call(R.call(-0.13, -0.95, 0.13, -0.3), "wood")
			sh.call(P.call([[-0.38, -0.3], [0.38, -0.3], [0.2, 0.75], [0.0, 0.95], [-0.2, 0.75]]), "disabled", 2)
			L.call(0, -0.2, 0, 0.7, "pencil", 3.0)
		"duster":
			L.call(0, 0.95, 0, -0.1, "wood", 7.0)
			L.call(0, 0.95, 0, -0.1, "ink", 2.0)
			sh.call(P.call([[-0.1, -0.1], [-0.55, -0.45], [-0.45, -0.85], [-0.15, -0.95], [0.0, -0.7], [0.15, -0.95], [0.45, -0.85], [0.55, -0.45], [0.1, -0.1]]), fillc, 2)
			L.call(0, -0.15, 0, -0.75, "ink", 2.5)
		"rake":
			L.call(0, -0.95, 0, 0.35, "wood", 7.0)
			L.call(0, -0.95, 0, 0.35, "ink", 2.0)
			sh.call(R.call(-0.75, 0.3, 0.75, 0.5), "wood", 2)
			for i in 5:
				var x := -0.65 + i * 0.325
				L.call(x, 0.5, x, 0.95, "ink", 4.0)
		"gloves":
			sh.call(P.call([[-0.5, 0.9], [-0.55, -0.1], [-0.35, -0.2], [-0.35, -0.75], [-0.1, -0.75], [-0.1, -0.2], [0.05, -0.8], [0.3, -0.8], [0.3, -0.1], [0.5, -0.45], [0.75, -0.35], [0.5, 0.35], [0.45, 0.9]]), fillc)
			L.call(-0.5, 0.45, 0.45, 0.45, "ink", 3.0)
		"box":
			sh.call(R.call(-0.8, -0.1, 0.8, 0.8), fillc)
			sh.call(P.call([[-0.8, -0.1], [-0.55, -0.55], [0.55, -0.55], [0.8, -0.1]]), "wood", 2)
			sh.call(E.call(0, 0.35, 0.16, 0.16), "sun", 3)
			L.call(0.8, 0.0, 1.0, -0.2)
		"heart":
			sh.call(Doodle.heart_pts(c + Vector2(0, 0.05) * h, h * 1.05), fillc)
			L.call(-0.35, -0.3, -0.15, -0.5, "card", 3.0)
		"key":
			sh.call(E.call(-0.4, -0.45, 0.38, 0.38), fillc)
			sh.call(E.call(-0.4, -0.45, 0.14, 0.14), "paper", 1)
			sh.call(R.call(-0.12, -0.2, 0.12, 0.9), fillc, 2)
			sh.call(R.call(0.12, 0.45, 0.45, 0.6), fillc, 3)
			sh.call(R.call(0.12, 0.7, 0.4, 0.85), fillc, 4)
		"frame":
			sh.call(R.call(-0.85, -0.7, 0.85, 0.7), fillc)
			sh.call(R.call(-0.6, -0.45, 0.6, 0.45), "sky", 2)
			sh.call(P.call([[-0.6, 0.45], [-0.15, -0.05], [0.15, 0.25], [0.35, 0.05], [0.6, 0.45]]), "leaf", 3)
			sh.call(E.call(0.3, -0.22, 0.1, 0.1), "sun", 4)
		"card":
			sh.call(R.call(-0.9, -0.55, 0.9, 0.55), "card")
			sh.call(R.call(0.45, -0.4, 0.78, -0.08), fillc, 2)
			L.call(-0.7, -0.1, 0.1, -0.1, "pencil", 3.0)
			L.call(-0.7, 0.15, 0.2, 0.15, "pencil", 3.0)
			L.call(-0.7, 0.38, -0.1, 0.38, "pencil", 3.0)
		"book":
			sh.call(R.call(-0.6, -0.9, 0.6, 0.9), fillc)
			sh.call(R.call(-0.38, -0.55, 0.45, 0.2), "card", 2)
			for i in 5:
				var y := -0.75 + i * 0.35
				L.call(-0.25, -0.3, 0.3, -0.3, "pencil", 3.0)
		"stamp":
			for r in 2:
				for q in 2:
					var x0 := -0.85 + q * 0.9
					var y0 := -0.85 + r * 0.9
					sh.call(R.call(x0, y0, x0 + 0.8, y0 + 0.8), "card" if (r + q) % 2 == 0 else fillc, r * 2 + q)
					Doodle.circle(ci, c + Vector2(x0 + 0.4, y0 + 0.4) * h, h * 0.15, "sun" if (r + q) % 2 == 0 else "card", seed + r + q, 3.0)
		"pencil":
			sh.call(P.call([[-0.85, 0.65], [-0.65, 0.85], [0.65, -0.45], [0.45, -0.65]]), fillc)
			sh.call(P.call([[0.45, -0.65], [0.65, -0.45], [0.9, -0.9]]), "paper_dark", 2)
			sh.call(P.call([[-0.85, 0.65], [-0.65, 0.85], [-1.0, 1.0]]), "rose", 3)
		"pot":
			sh.call(P.call([[-0.6, -0.1], [0.6, -0.1], [0.42, 0.85], [-0.42, 0.85]]), fillc)
			sh.call(R.call(-0.75, -0.4, 0.75, -0.1), fillc, 2)
			sh.call(P.call([[0, -0.4], [-0.35, -0.85], [0.0, -0.6]]), "leaf", 3)
		"bird":
			sh.call(E.call(0, 0.2, 0.7, 0.55), fillc)
			sh.call(E.call(0.55, -0.35, 0.33, 0.3), fillc, 2)
			sh.call(P.call([[0.85, -0.38], [1.1, -0.28], [0.85, -0.2]]), "sun", 3)
			sh.call(P.call([[-0.6, 0.15], [-1.0, -0.1], [-0.9, 0.35]]), fillc, 4)
			Doodle.circle(ci, c + Vector2(0.62, -0.42) * h, h * 0.05, "ink", seed, 2.0)
			L.call(-0.1, 0.75, -0.1, 0.95)
			L.call(0.2, 0.7, 0.2, 0.95)
		# --- merge chain art ---
		"packet":
			sh.call(P.call([[-0.6, -0.85], [0.6, -0.85], [0.6, 0.9], [-0.6, 0.9]]), "card")
			sh.call(R.call(-0.6, -0.85, 0.6, -0.5), fillc, 2)
			sh.call(P.call([[0, 0.55], [-0.28, 0.0], [0, 0.2]]), "leaf", 3)
			sh.call(P.call([[0, 0.55], [0.28, -0.05], [0, 0.2]]), "leaf", 4)
		"sprout":
			sh.call(P.call([[-0.5, 0.1], [0.5, 0.1], [0.35, 0.9], [-0.35, 0.9]]), "clay")
			L.call(0, 0.1, 0, -0.5, "leaf_dark", 4.0)
			sh.call(P.call([[0, -0.5], [-0.55, -0.7], [-0.4, -0.2]]), "leaf", 2)
			sh.call(P.call([[0, -0.5], [0.55, -0.8], [0.45, -0.25]]), "leaf", 3)
		"flowerpot":
			sh.call(P.call([[-0.5, 0.2], [0.5, 0.2], [0.35, 0.95], [-0.35, 0.95]]), "clay")
			L.call(0, 0.2, 0, -0.35, "leaf_dark", 4.0)
			sh.call(P.call([[0, 0.0], [-0.55, -0.1], [-0.3, 0.2]]), "leaf", 2)
			for i in 6:
				var a := TAU * i / 6
				sh.call(E.call(cos(a) * 0.3, -0.62 + sin(a) * 0.3, 0.22, 0.22), fillc, i)
			sh.call(E.call(0, -0.62, 0.15, 0.15), "sun", 9)
		"basket":
			sh.call(P.call([[-0.85, -0.1], [0.85, -0.1], [0.62, 0.85], [-0.62, 0.85]]), "wood")
			for i in 3:
				L.call(-0.7 + i * 0.05, 0.1 + i * 0.25, 0.7 - i * 0.05, 0.1 + i * 0.25, "ink", 2.5)
			Doodle.stroke(ci, P.call([[-0.8, -0.1], [-0.6, -0.8], [0, -1.0], [0.6, -0.8], [0.8, -0.1]]), false, Doodle.col("ink", alpha), -1.0, seed + 6)
			sh.call(E.call(-0.3, -0.35, 0.22, 0.22), "rose", 2)
			sh.call(E.call(0.2, -0.4, 0.22, 0.22), "sun", 3)
			sh.call(E.call(0.0, -0.2, 0.18, 0.18), "sky", 4)
		"twigs":
			for i in 3:
				var y := -0.5 + i * 0.5
				L.call(-0.9, y + 0.15, 0.9, y - 0.15, "wood", 9.0)
				L.call(-0.9, y + 0.15, 0.9, y - 0.15, "ink", 2.5)
			L.call(0.15, -0.85, 0.15, 0.85, "pencil", 3.0)
		"planks":
			for i in 3:
				var y := -0.8 + i * 0.58
				sh.call(R.call(-0.85 + (i % 2) * 0.1, y, 0.85 - ((i + 1) % 2) * 0.1, y + 0.5), "wood", i)
				L.call(-0.4, y + 0.25, 0.1, y + 0.25, "ink", 2.0)
		"stool":
			sh.call(E.call(0, -0.3, 0.8, 0.28), "wood")
			sh.call(P.call([[-0.55, -0.12], [-0.4, 0.9], [-0.2, 0.9], [-0.25, -0.05]]), "wood", 2)
			sh.call(P.call([[0.55, -0.12], [0.4, 0.9], [0.2, 0.9], [0.25, -0.05]]), "wood", 3)
		"bench":
			sh.call(R.call(-0.95, -0.3, 0.95, -0.05), "wood")
			sh.call(R.call(-0.95, -0.75, 0.95, -0.5), "wood", 2)
			sh.call(R.call(-0.8, -0.5, -0.65, -0.3), "wood", 3)
			sh.call(R.call(0.65, -0.5, 0.8, -0.3), "wood", 4)
			sh.call(R.call(-0.8, -0.05, -0.6, 0.85), "wood", 5)
			sh.call(R.call(0.6, -0.05, 0.8, 0.85), "wood", 6)
		"scraps":
			sh.call(P.call([[-0.85, -0.4], [-0.1, -0.7], [0.05, 0.05], [-0.7, 0.2]]), "card")
			sh.call(P.call([[0.0, -0.1], [0.8, -0.3], [0.9, 0.5], [0.15, 0.55]]), "paper_dark", 2)
			sh.call(P.call([[-0.4, 0.3], [0.2, 0.55], [0.0, 0.95], [-0.55, 0.8]]), fillc, 3)
		"folded":
			sh.call(P.call([[-0.85, -0.6], [0.85, -0.6], [0.85, 0.7], [-0.85, 0.7]]), "card")
			sh.call(P.call([[-0.85, -0.6], [0.0, 0.05], [0.85, -0.6]]), fillc, 2)
			L.call(-0.85, 0.7, -0.15, 0.1, "pencil", 3.0)
			L.call(0.85, 0.7, 0.15, 0.1, "pencil", 3.0)
		"scroll":
			sh.call(R.call(-0.8, -0.6, 0.8, 0.6), "card")
			sh.call(E.call(-0.8, 0.0, 0.14, 0.65), "paper_dark", 2)
			sh.call(E.call(0.8, 0.0, 0.14, 0.65), "paper_dark", 3)
			Doodle.stroke(ci, P.call([[-0.55, 0.3], [-0.2, -0.2], [0.15, 0.2], [0.5, -0.3]]), false, Doodle.col("rose", alpha), 5.0, seed + 8)
			Doodle.circle(ci, c + Vector2(0.5, -0.3) * h, h * 0.09, "sun", seed, 3.0)
		"sign":
			sh.call(R.call(-0.1, -0.2, 0.1, 0.95), "wood")
			sh.call(P.call([[-0.85, -0.85], [0.85, -0.8], [0.9, -0.1], [-0.8, -0.05]]), "card", 2)
			Doodle.stroke(ci, P.call([[-0.55, -0.55], [-0.2, -0.35], [0.1, -0.6], [0.55, -0.4]]), false, Doodle.col(fillc, alpha), 5.0, seed + 9)
		# --- decorations ---
		"pinwheel":
			L.call(0, 0, 0, 0.95, "wood", 6.0)
			for i in 4:
				var a := TAU * i / 4
				var d := Vector2(cos(a), sin(a))
				var e := Vector2(cos(a + 1.1), sin(a + 1.1))
				sh.call(P.call([[0, -0.45], [d.x * 0.7, -0.45 + d.y * 0.7], [e.x * 0.5, -0.45 + e.y * 0.5]]), fillc if i % 2 == 0 else "sun", i)
			Doodle.circle(ci, c + Vector2(0, -0.45) * h, h * 0.08, "ink", seed, 3.0)
		"tub":
			sh.call(P.call([[-0.7, 0.1], [0.7, 0.1], [0.55, 0.9], [-0.55, 0.9]]), "wood")
			for i in 3:
				var x := -0.4 + i * 0.4
				L.call(x, 0.1, x, -0.5 - (i % 2) * 0.2, "leaf_dark", 4.0)
				sh.call(E.call(x, -0.6 - (i % 2) * 0.2, 0.2, 0.2), fillc if i != 1 else "rose", i)
		"lantern":
			L.call(0, -0.95, 0, -0.65)
			sh.call(R.call(-0.45, -0.65, 0.45, -0.5), "wood")
			sh.call(P.call([[-0.45, -0.5], [0.45, -0.5], [0.5, 0.5], [-0.5, 0.5]]), fillc)
			sh.call(E.call(0, 0.0, 0.2, 0.28), "sun", 2)
			sh.call(R.call(-0.5, 0.5, 0.5, 0.65), "wood", 3)
		"raincoat":
			sh.call(P.call([[-0.8, 0.8], [-0.65, -0.1], [-0.3, -0.7], [0.3, -0.7], [0.65, -0.1], [0.8, 0.8]]), fillc)
			sh.call(P.call([[-0.3, -0.7], [0.0, -0.2], [0.3, -0.7], [0.0, -0.95]]), "paper_dark", 2)
			L.call(0, -0.2, 0, 0.8, "ink", 2.0)
		"apron":
			sh.call(P.call([[-0.35, -0.8], [0.35, -0.8], [0.3, -0.3], [0.7, 0.85], [-0.7, 0.85], [-0.3, -0.3]]), fillc)
			sh.call(R.call(-0.3, 0.2, 0.3, 0.6), "card", 2)
			L.call(-0.35, -0.8, -0.8, -0.95, "ink", 2.0)
			L.call(0.35, -0.8, 0.8, -0.95, "ink", 2.0)
		"vest":
			sh.call(P.call([[-0.8, -0.7], [-0.15, -0.7], [0.0, -0.1], [0.15, -0.7], [0.8, -0.7], [0.7, 0.8], [-0.7, 0.8]]), fillc)
			L.call(0, -0.1, 0, 0.8, "ink", 2.0)
		"scarf":
			sh.call(P.call([[-0.9, -0.4], [0.9, -0.4], [0.9, -0.05], [0.35, 0.0], [0.45, 0.9], [0.1, 0.9], [0.0, 0.0], [-0.9, -0.05]]), fillc)
			L.call(-0.6, -0.4, -0.6, -0.05, "paper_dark", 2.0)
			L.call(0.0, -0.4, 0.0, -0.02, "paper_dark", 2.0)
			L.call(0.2, 0.55, 0.38, 0.55, "paper_dark", 2.0)
		"ribbon":
			sh.call(P.call([[0.0, 0.0], [-0.9, -0.55], [-0.9, 0.55]]), fillc)
			sh.call(P.call([[0.0, 0.0], [0.9, -0.55], [0.9, 0.55]]), fillc, 2)
			sh.call(E.call(0, 0, 0.2, 0.25), "sun", 3)
			L.call(-0.1, 0.2, -0.4, 0.95, "ink", 2.0)
			L.call(0.1, 0.2, 0.4, 0.95, "ink", 2.0)
		_:
			sh.call(E.call(0, 0, 0.8, 0.8), fillc)
