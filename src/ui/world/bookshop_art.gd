class_name BookshopArt
extends RefCounted
## Draws the Lantern Lane Books page in base coordinates 1720x1080 (same frame as PageArt).
## Each spot has a pencil sketch stage and an inked, coloured stage; `reveal` (0..1) crossfades between them.

const BASE := Vector2(1720, 1080)
const NODES := {
	"shelves": Rect2(40, 170, 500, 520),
	"window": Rect2(590, 170, 380, 330),
	"counter": Rect2(1030, 420, 480, 340),
	"nook": Rect2(500, 700, 560, 340),
}
const LABEL_AT := {"shelves": Vector2(290, 720), "window": Vector2(780, 530), "counter": Vector2(1270, 790), "nook": Vector2(780, 1000)}
const RESIDENT_POS := {"quill": Vector2(1000, 640), "marmalade": Vector2(1330, 400)}
const GATE := Rect2(1560, 300, 150, 330)      # the shop door, back to the garden
const GATE_LABEL := Vector2(1635, 650)
const BOOK_COLS := ["rose", "sky", "leaf", "sun", "clay"]

static func _rnd(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)

static func _P(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in arr:
		out.append(Vector2(a[0], a[1]))
	return out

static func draw_scene(ci: CanvasItem, reveal: Dictionary, t: float, reduced: bool) -> void:
	Doodle.draw_paper(ci, Rect2(Vector2.ZERO, BASE))
	var done := 0
	for k in NODES:
		done += 1 if reveal.get(k, 0.0) > 0.5 else 0
	var life := 0.5 + 0.5 * float(done) / 4.0
	# back wall and wainscot
	Doodle.shape(ci, Doodle.rect_pts(Rect2(0, 0, BASE.x, 660)), "paper_dark", 1.0, 3.5, "ink", 0.55 + 0.25 * life)
	for i in 15:
		Doodle.line(ci, Vector2(60 + i * 118, 40), Vector2(60 + i * 118, 640), Doodle.col("clay", 0.12), 5.0, float(i))
	Doodle.shape(ci, Doodle.rect_pts(Rect2(0, 560, BASE.x, 100)), "wood", 2.0, 3.5, "ink", 0.45)
	# floor boards
	Doodle.shape(ci, _P([[0, 660], [BASE.x, 660], [BASE.x, BASE.y], [0, BASE.y]]), "wood", 3.0, 4.0, "ink", 0.5 + 0.25 * life)
	for i in 7:
		var y := 700.0 + i * 58.0
		Doodle.line(ci, Vector2(10, y), Vector2(BASE.x - 10, y + 5), Doodle.col("ink", 0.22), 3.0 + i * 0.4, float(i) * 2.3)
	# hanging lamp strings
	for i in 3:
		var x := 420.0 + i * 430.0
		Doodle.line(ci, Vector2(x, 0), Vector2(x, 70), Doodle.col("ink"), 3.0, float(i))
		ItemArt.draw(ci, "lantern", "sun", Vector2(x, 105), 70, float(i) + 2.0, 0.55 + 0.45 * life)
	_door(ci)
	for id in ["shelves", "window", "counter", "nook"]:
		_node(ci, id, reveal.get(id, 0.0), t, reduced)

static func _door(ci: CanvasItem) -> void:
	var r := GATE
	Doodle.shape(ci, _P([[r.position.x - 14, r.end.y], [r.position.x - 14, r.position.y + 70], [r.get_center().x, r.position.y - 10], [r.end.x + 14, r.position.y + 70], [r.end.x + 14, r.end.y]]), "wood", 41.0, 4.0)
	Doodle.shape(ci, Doodle.rect_pts(Rect2(r.position + Vector2(10, 70), Vector2(r.size.x - 20, r.size.y - 70))), "sky", 42.0, 4.0, "ink", 0.8)
	Doodle.shape(ci, Doodle.rect_pts(Rect2(r.position + Vector2(10, 70), Vector2(r.size.x * 0.5 - 10, r.size.y - 70))), "wood", 43.0, 4.0)
	Doodle.circle(ci, r.position + Vector2(r.size.x * 0.5 - 22, 220), 8, "sun", 44.0, 3.0)
	ItemArt.draw(ci, "lantern", "sun", r.position + Vector2(r.size.x * 0.5, 40), 60, 45.0)

static func _node(ci: CanvasItem, id: String, rv: float, t: float, reduced: bool) -> void:
	var r: Rect2 = NODES[id]
	if rv < 1.0:
		PageArt._needs_patch(ci, r.grow(-20), 1.0 - rv)
	if rv < 1.0:
		_stage(ci, id, r, false, 1.0 - rv * 0.7 if rv > 0.0 else 1.0)
	if rv > 0.0:
		_stage(ci, id, r, true, rv)
	if rv > 0.0 and rv < 1.0 and not reduced:
		var c := r.get_center()
		var rad := 40.0 + rv * 300.0
		Doodle.stroke(ci, Doodle.ellipse_pts(c, rad, rad * 0.8, 28), true, Doodle.col("sun", 1.0 - rv), 8.0, 4.0)
		for i in 8:
			var a := TAU * i / 8.0 + t
			Doodle.shape(ci, Doodle.star_pts(c + Vector2(cos(a), sin(a)) * rad * 0.9, 14.0), "sun", float(i), 3.0, "ink", 1.0 - rv)

static func _stage(ci: CanvasItem, id: String, r: Rect2, restored: bool, a: float) -> void:
	var o := r.position
	match id:
		"shelves":
			var body := Rect2(o + Vector2(20, 10), Vector2(460, 500))
			if restored:
				Doodle.shape(ci, Doodle.rect_pts(body), "wood", 51.0, 4.0, "ink", a)
				for row in 4:
					var y := body.position.y + 20 + row * 118.0
					var x := body.position.x + 20.0
					var i := 0
					while x < body.end.x - 50:
						var w := 22.0 + _rnd(row * 9.0 + i) * 22.0
						var h := 64.0 + _rnd(row * 5.0 + i * 3.0) * 34.0
						Doodle.shape(ci, Doodle.rect_pts(Rect2(x, y + 96 - h, w, h)), BOOK_COLS[(row + i) % 5], float(row * 20 + i), 3.0, "ink", a)
						x += w + 3.0
						i += 1
					Doodle.line(ci, Vector2(body.position.x, y + 100), Vector2(body.end.x, y + 100), Doodle.col("ink", a), 5.0, float(row))
			else:
				Doodle.stroke(ci, Doodle.rect_pts(body), true, Doodle.col("pencil", a), 3.0, 51.0)
				for row in 4:
					var y := body.position.y + 118 + row * 118.0
					Doodle.line(ci, Vector2(body.position.x, y - 18 + row * 4), Vector2(body.end.x, y - 8), Doodle.col("pencil", a), 3.0, float(row))
				for i in 6:
					var b := body.position + Vector2(60 + i * 62, 440 - (i % 2) * 8)
					Doodle.stroke(ci, _P([[b.x, b.y], [b.x + 30, b.y - 10], [b.x + 52, b.y + 50], [b.x + 22, b.y + 58]]), true, Doodle.col("pencil", a), 3.0, float(i))
		"window":
			var fr := Rect2(o + Vector2(40, 30), Vector2(300, 290))
			if restored:
				var L := Lighting.current(Lighting.mode_setting())
				Doodle.shape(ci, Doodle.round_rect_pts(fr, 70, 8), "sky", 52.0, 4.0, "ink", a)
				Doodle.fill(ci, Doodle.round_rect_pts(fr.grow(-8), 62, 8), Lighting.sky_color(L), 53.0)
				Doodle.line(ci, Vector2(fr.get_center().x, fr.position.y), Vector2(fr.get_center().x, fr.end.y), Doodle.col("ink", a), 5.0, 1.0)
				Doodle.line(ci, Vector2(fr.position.x, fr.get_center().y), Vector2(fr.end.x, fr.get_center().y), Doodle.col("ink", a), 5.0, 2.0)
				Doodle.shape(ci, _P([[fr.position.x - 22, fr.position.y + 20], [fr.position.x + 50, fr.position.y + 20], [fr.position.x + 20, fr.end.y - 20], [fr.position.x - 26, fr.end.y]]), "rose", 54.0, 3.5, "ink", a)
				Doodle.shape(ci, _P([[fr.end.x + 22, fr.position.y + 20], [fr.end.x - 50, fr.position.y + 20], [fr.end.x - 20, fr.end.y - 20], [fr.end.x + 26, fr.end.y]]), "rose", 55.0, 3.5, "ink", a)
				Doodle.shape(ci, Doodle.rect_pts(Rect2(fr.position.x - 20, fr.end.y, fr.size.x + 40, 22)), "wood", 56.0, 4.0, "ink", a)
				ItemArt.draw(ci, "flowerpot", "rose", Vector2(fr.get_center().x + 90, fr.end.y - 30), 90, 3.0, a)
			else:
				Doodle.stroke(ci, Doodle.round_rect_pts(fr, 70, 8), true, Doodle.col("pencil", a), 3.0, 52.0)
				Doodle.line(ci, fr.position + Vector2(70, 40), fr.position + Vector2(150, 130), Doodle.col("pencil", a), 3.0, 1.0)
				Doodle.line(ci, fr.position + Vector2(150, 130), fr.position + Vector2(120, 210), Doodle.col("pencil", a), 3.0, 2.0)
				Doodle.line(ci, fr.position + Vector2(150, 130), fr.position + Vector2(230, 150), Doodle.col("pencil", a), 3.0, 3.0)
		"counter":
			var cb := Rect2(o + Vector2(20, 130), Vector2(440, 200))
			if restored:
				Doodle.shape(ci, Doodle.rect_pts(cb), "wood", 57.0, 4.0, "ink", a)
				Doodle.shape(ci, Doodle.rect_pts(Rect2(cb.position + Vector2(-16, -22), Vector2(cb.size.x + 32, 30))), "clay", 58.0, 4.0, "ink", a)
				for i in 3:
					Doodle.shape(ci, Doodle.rect_pts(Rect2(cb.position + Vector2(30 + i * 130, 40), Vector2(100, 130))), "paper_dark", float(i) + 59.0, 3.0, "ink", a)
				ItemArt.draw(ci, "book", "sky", cb.position + Vector2(90, -80), 110, 3.0, a)
				ItemArt.draw(ci, "book", "leaf", cb.position + Vector2(110, -140), 90, 4.0, a)
				ItemArt.draw(ci, "stamp", "rose", cb.position + Vector2(330, -70), 90, 5.0, a)
			else:
				Doodle.stroke(ci, Doodle.rect_pts(cb), true, Doodle.col("pencil", a), 3.0, 57.0)
				Doodle.line(ci, cb.position + Vector2(-16, -10), cb.position + Vector2(cb.size.x + 16, -6), Doodle.col("pencil", a), 3.0, 58.0)
				for i in 4:
					Doodle.line(ci, cb.position + Vector2(50 + i * 100, 40), cb.position + Vector2(70 + i * 100, 160), Doodle.col("pencil", a), 2.5, float(i))
		"nook":
			var c := r.get_center() + Vector2(0, 40)
			if restored:
				Doodle.shape(ci, Doodle.ellipse_pts(c + Vector2(0, 60), 250, 90, 22), "rose", 61.0, 4.0, "ink", a)
				Doodle.stroke(ci, Doodle.ellipse_pts(c + Vector2(0, 60), 190, 60, 22), true, Doodle.col("sun", a), 4.0, 62.0)
				ItemArt.draw(ci, "stool", "wood", c + Vector2(-80, 20), 150, 3.0, a)
				ItemArt.draw(ci, "flowerpot", "rose", c + Vector2(90, 30), 120, 4.0, a)
				ItemArt.draw(ci, "book", "sun", c + Vector2(-80, -70), 70, 5.0, a)
				ItemArt.draw(ci, "lantern", "sun", c + Vector2(190, -30), 90, 6.0, a)
			else:
				Doodle.stroke(ci, Doodle.ellipse_pts(c + Vector2(0, 60), 250, 90, 22), true, Doodle.col("pencil", a), 3.0, 61.0)
				Doodle.stroke(ci, _P([[c.x - 120, c.y + 50], [c.x - 110, c.y - 40], [c.x - 40, c.y - 40], [c.x - 30, c.y + 50]]), true, Doodle.col("pencil", a), 3.0, 3.0)

static func draw_resident(ci: CanvasItem, id: String, c: Vector2, t: float, reduced: bool, happy: bool) -> void:
	var bob := 0.0 if reduced else sin(t * 2.2 + c.x) * 4.0
	var p := c + Vector2(0, bob)
	match id:
		"quill":
			# a bookworm in round glasses, rising out of a book
			ItemArt.draw(ci, "book", "sky" if happy else "", p + Vector2(0, 60), 120, 3.0)
			for i in 4:
				var q := p + Vector2(-14 + sin(i * 1.2 + (0.0 if reduced else t)) * 10.0, 30 - i * 30)
				Doodle.shape(ci, Doodle.ellipse_pts(q, 26, 24, 14), "leaf" if happy else "", float(i), 3.5, "ink" if happy else "pencil")
			var h := p + Vector2(-14, -90)
			Doodle.stroke(ci, Doodle.ellipse_pts(h + Vector2(-9, 0), 9, 9, 10), true, Doodle.col("ink"), 3.0, 8.0)
			Doodle.stroke(ci, Doodle.ellipse_pts(h + Vector2(11, 0), 9, 9, 10), true, Doodle.col("ink"), 3.0, 9.0)
			Doodle.line(ci, h + Vector2(0, 0), h + Vector2(2, 0), Doodle.col("ink"), 3.0, 4.0)
		"marmalade":
			# a cat curled on the counter
			Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(0, 10), 70, 40, 16), "sun" if happy else "", 3.0, 4.0, "ink" if happy else "pencil")
			Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(-56, -14), 34, 30, 14), "sun" if happy else "", 4.0, 4.0, "ink" if happy else "pencil")
			Doodle.shape(ci, _P([[p.x - 78, p.y - 36], [p.x - 70, p.y - 62], [p.x - 56, p.y - 40]]), "sun" if happy else "", 5.0, 3.5, "ink" if happy else "pencil")
			Doodle.shape(ci, _P([[p.x - 54, p.y - 40], [p.x - 42, p.y - 62], [p.x - 36, p.y - 34]]), "sun" if happy else "", 6.0, 3.5, "ink" if happy else "pencil")
			Doodle.stroke(ci, _P([[p.x + 60, p.y + 20], [p.x + 100, p.y + 10], [p.x + 110, p.y - 20]]), false, Doodle.col("ink"), 6.0, 7.0)
			Doodle.line(ci, p + Vector2(-68, -16), p + Vector2(-56, -12), Doodle.col("ink"), 3.0, 1.0)
			Doodle.line(ci, p + Vector2(-48, -16), p + Vector2(-38, -12), Doodle.col("ink"), 3.0, 2.0)
	OutfitOverlay.draw(ci, id, p)
