class_name MarketArt
extends RefCounted
## Draws Buttonbrook Market in base coordinates 1720x1080 (same frame as PageArt and BookshopArt).
## An open-air lane of five stalls. Each stall has a pencil-sketch stage and an inked, coloured stage;
## `reveal` (0..1) crossfades between them. The sky, sun, moon and string lights follow the time of day.

const BASE := Vector2(1720, 1080)
const NODES := {
	"awning": Rect2(40, 250, 520, 440),
	"scales": Rect2(610, 250, 420, 330),
	"buttons": Rect2(1080, 290, 440, 390),
	"crates": Rect2(600, 640, 480, 380),
	"lights": Rect2(1120, 720, 400, 310),
}
const LABEL_AT := {"awning": Vector2(300, 720), "scales": Vector2(820, 600), "buttons": Vector2(1300, 700), "crates": Vector2(840, 1030), "lights": Vector2(1330, 1040)}
const RESIDENT_POS := {"tansy": Vector2(300, 560), "fig": Vector2(1060, 800)}
const VISITOR_POS := Vector2(430, 880)
const GATE := Rect2(1560, 300, 150, 330)      # the arch at the end of the lane, back to the map
const GATE_LABEL := Vector2(1635, 650)
const STRIPES := ["rose", "card"]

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
	var life := 0.45 + 0.55 * float(done) / 5.0
	var L := Lighting.current(Lighting.mode_setting())
	Doodle.fill(ci, Doodle.rect_pts(Rect2(0, 0, BASE.x, 540)), Lighting.sky_color(L), 2.0)
	if L.dark > 0.4:
		for i in 36:
			var sp := Vector2(40.0 + _rnd(i * 1.7) * 1640.0, 20.0 + _rnd(i * 3.1 + 2.0) * 220.0)
			var tw := 1.0 if reduced else 0.6 + 0.4 * sin(t * 1.5 + i)
			ci.draw_circle(sp, 3.0 + _rnd(i * 5.3) * 3.0, Color(1.0, 0.97, 0.8, clampf((L.dark - 0.4) * 1.6, 0.0, 1.0) * tw))
	if L.sun_h > -0.12:
		var sc := Lighting.arc(L.sun_t)
		var vis := clampf((L.sun_h + 0.12) * 4.0, 0.0, 1.0)
		Doodle.shape(ci, Doodle.ellipse_pts(sc, 66, 66, 18), "sun", 3.0, 4.0, "ink", (0.6 + 0.4 * life) * vis)
	if L.dark > 0.5:
		var mc := Lighting.arc(L.moon_t)
		var ma := clampf((L.dark - 0.5) * 2.0, 0.0, 1.0)
		Doodle.fill(ci, Doodle.ellipse_pts(mc, 56, 56, 18), Color(0.96, 0.95, 0.85, ma), 3.0)
		Doodle.stroke(ci, Doodle.ellipse_pts(mc, 56, 56, 18), true, Color(0.2, 0.22, 0.35, ma), 4.0, 4.0)
	# rooftops of the town behind the lane
	for i in 9:
		var x := -20.0 + i * 200.0
		var h := 120.0 + _rnd(i * 2.2) * 90.0
		Doodle.shape(ci, _P([[x, 540], [x, 540 - h], [x + 90, 540 - h - 70], [x + 180, 540 - h], [x + 180, 540]]), "clay" if i % 2 == 0 else "paper_dark", float(i) + 7.0, 3.5, "ink", 0.35 + 0.2 * life)
		Doodle.shape(ci, Doodle.rect_pts(Rect2(x + 70, 540 - h + 30, 40, 50)), "sky", float(i) + 17.0, 3.0, "ink", 0.5)
	# cobbled lane
	Doodle.shape(ci, Doodle.rect_pts(Rect2(0, 540, BASE.x, 540)), "clay", 5.0, 4.0, "ink", 0.3 + 0.2 * life)
	for row in 9:
		for i in 17:
			var cx := 30.0 + i * 104.0 + (52.0 if row % 2 == 1 else 0.0)
			var cy := 580.0 + row * 56.0
			Doodle.stroke(ci, Doodle.ellipse_pts(Vector2(cx, cy), 36, 16, 8), true, Doodle.col("ink", 0.16), 2.5, float(row * 20 + i))
	_arch(ci, L)
	for id in ["awning", "scales", "buttons", "crates", "lights"]:
		_node(ci, id, reveal.get(id, 0.0), t, reduced)
	# string lights across the lane glow once the last stall is done
	if reveal.get("lights", 0.0) > 0.5:
		_string_lights(ci, L, t, reduced, reveal.get("lights", 0.0))

static func _arch(ci: CanvasItem, L: Dictionary) -> void:
	var r := GATE
	Doodle.shape(ci, _P([[r.position.x - 14, r.end.y], [r.position.x - 14, r.position.y + 60], [r.get_center().x, r.position.y - 20], [r.end.x + 14, r.position.y + 60], [r.end.x + 14, r.end.y]]), "wood", 41.0, 4.0)
	Doodle.shape(ci, Doodle.rect_pts(Rect2(r.position + Vector2(10, 60), Vector2(r.size.x - 20, r.size.y - 60))), "sky", 42.0, 4.0, "ink", 0.8)
	Doodle.fill(ci, Doodle.rect_pts(Rect2(r.position + Vector2(10, 60), Vector2(r.size.x - 20, r.size.y - 60))), Lighting.sky_color(L), 43.0)
	ItemArt.draw(ci, "lantern", "sun", r.position + Vector2(r.size.x * 0.5, 30), 56, 45.0)

static func _string_lights(ci: CanvasItem, L: Dictionary, t: float, reduced: bool, a: float) -> void:
	var pts := PackedVector2Array()
	for i in 21:
		var x := 20.0 + i * 80.0
		pts.append(Vector2(x, 70.0 + 55.0 * sin(PI * i / 20.0) + 18.0 * sin(i * 1.3)))
	Doodle.stroke(ci, pts, false, Doodle.col("ink", a), 3.0, 77.0)
	for i in pts.size():
		var tw := 1.0 if reduced else 0.75 + 0.25 * sin(t * 2.0 + i * 1.7)
		var glow: float = 0.5 + 0.5 * L.dark
		ci.draw_circle(pts[i] + Vector2(0, 14), 26.0, Color(1.0, 0.9, 0.5, 0.18 * glow * tw * a))
		Doodle.shape(ci, Doodle.ellipse_pts(pts[i] + Vector2(0, 14), 11, 13, 10), "sun" if i % 3 != 1 else "rose", float(i), 3.0, "ink", a)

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

## A stall frame: two posts and a counter. The sketch is a few pencil lines.
static func _stall(ci: CanvasItem, o: Vector2, w: float, top: float, counter_y: float, restored: bool, a: float, awning_tok: String, sd: float) -> void:
	if restored:
		Doodle.shape(ci, Doodle.rect_pts(Rect2(o.x + 10, o.y + top, 18, counter_y - top + 90)), "wood", sd, 3.5, "ink", a)
		Doodle.shape(ci, Doodle.rect_pts(Rect2(o.x + w - 28, o.y + top, 18, counter_y - top + 90)), "wood", sd + 1.0, 3.5, "ink", a)
		Doodle.shape(ci, Doodle.rect_pts(Rect2(o.x, o.y + counter_y, w, 90)), "wood", sd + 2.0, 4.0, "ink", a)
		Doodle.shape(ci, Doodle.rect_pts(Rect2(o.x - 12, o.y + counter_y - 16, w + 24, 24)), "clay", sd + 3.0, 4.0, "ink", a)
		# striped awning, scalloped at the front edge
		var n := 6
		var sw := (w + 40.0) / n
		for i in n:
			var x := o.x - 20.0 + i * sw
			var tok := awning_tok if i % 2 == 0 else "card"
			Doodle.shape(ci, _P([[x, o.y + top - 40], [x + sw, o.y + top - 40], [x + sw + 6, o.y + top + 30], [x + sw * 0.5, o.y + top + 52], [x - 6, o.y + top + 30]]), tok, sd + 5.0 + i, 3.5, "ink", a)
	else:
		Doodle.stroke(ci, _P([[o.x + 10, o.y + counter_y + 90], [o.x + 14, o.y + top]]), false, Doodle.col("pencil", a), 3.0, sd)
		Doodle.stroke(ci, _P([[o.x + w - 10, o.y + counter_y + 90], [o.x + w - 14, o.y + top]]), false, Doodle.col("pencil", a), 3.0, sd + 1.0)
		Doodle.stroke(ci, Doodle.rect_pts(Rect2(o.x, o.y + counter_y, w, 90)), true, Doodle.col("pencil", a), 3.0, sd + 2.0)
		Doodle.line(ci, Vector2(o.x - 20, o.y + top), Vector2(o.x + w + 20, o.y + top - 6), Doodle.col("pencil", a), 3.0, sd + 4.0)
		for i in 4:
			var x := o.x + 20.0 + i * (w / 4.0)
			Doodle.line(ci, Vector2(x, o.y + top), Vector2(x - 8, o.y + top + 40), Doodle.col("pencil", a), 2.5, sd + 6.0 + i)

static func _stage(ci: CanvasItem, id: String, r: Rect2, restored: bool, a: float) -> void:
	var o := r.position
	match id:
		"awning":
			_stall(ci, o, r.size.x, 20.0, 260.0, restored, a, "rose", 101.0)
			if restored:
				for i in 3:
					ItemArt.draw(ci, "folded", ["sky", "leaf", "sun"][i], o + Vector2(80 + i * 120, 215), 90, 3.0 + i, a)
				ItemArt.draw(ci, "scroll", "clay", o + Vector2(430, 215), 80, 9.0, a)
		"scales":
			_stall(ci, o, r.size.x, 10.0, 190.0, restored, a, "sky", 111.0)
			if restored:
				# a brass balance on the counter, a chalk board beside it
				var c := o + Vector2(150, 90)
				Doodle.line(ci, c + Vector2(0, 100), c + Vector2(0, -20), Doodle.col("ink", a), 5.0, 1.0)
				Doodle.line(ci, c + Vector2(-80, -8), c + Vector2(80, -8), Doodle.col("ink", a), 5.0, 2.0)
				for sgn in [-1, 1]:
					Doodle.shape(ci, _P([[c.x + sgn * 80 - 30, c.y + 30], [c.x + sgn * 80 + 30, c.y + 30], [c.x + sgn * 80, c.y + 50]]), "sun", 3.0 + sgn, 3.5, "ink", a)
					Doodle.line(ci, c + Vector2(sgn * 80, -8), c + Vector2(sgn * 80 - 28, 30), Doodle.col("ink", a), 2.5, 4.0)
					Doodle.line(ci, c + Vector2(sgn * 80, -8), c + Vector2(sgn * 80 + 28, 30), Doodle.col("ink", a), 2.5, 5.0)
				ItemArt.draw(ci, "sign", "leaf", o + Vector2(310, 110), 120, 6.0, a)
			else:
				Doodle.stroke(ci, Doodle.ellipse_pts(o + Vector2(150, 120), 70, 30, 12), true, Doodle.col("pencil", a), 3.0, 8.0)
		"buttons":
			_stall(ci, o, r.size.x, 20.0, 280.0, restored, a, "leaf", 121.0)
			if restored:
				for i in 4:
					ItemArt.draw(ci, "pot", ["sky", "rose", "sun", "leaf"][i], o + Vector2(70 + i * 100, 235), 80, 3.0 + i, a)
					for k in 5:
						Doodle.shape(ci, Doodle.ellipse_pts(o + Vector2(52 + i * 100 + k * 9, 218 - (k % 2) * 8), 6, 6, 8), ["rose", "card", "sun"][k % 3], float(i * 9 + k), 2.5, "ink", a)
				ItemArt.draw(ci, "ribbon", "rose", o + Vector2(215, 120), 90, 7.0, a)
		"crates":
			var base := o + Vector2(40, 100)
			if restored:
				for i in 3:
					ItemArt.draw(ci, "box", "wood", base + Vector2(60 + i * 150, 200), 140, 3.0 + i, a)
				ItemArt.draw(ci, "box", "wood", base + Vector2(135, 90), 130, 8.0, a)
				ItemArt.draw(ci, "packet", "sun", base + Vector2(330, 80), 90, 9.0, a)
				ItemArt.draw(ci, "leaf", "leaf", base + Vector2(60, 90), 70, 10.0, a)
			else:
				for i in 3:
					Doodle.stroke(ci, Doodle.rect_pts(Rect2(base + Vector2(i * 150, 140), Vector2(120, 100))), true, Doodle.col("pencil", a), 3.0, 70.0 + i)
				Doodle.stroke(ci, Doodle.rect_pts(Rect2(base + Vector2(75, 40), Vector2(120, 100))), true, Doodle.col("pencil", a), 3.0, 75.0)
		"lights":
			var c := r.get_center() + Vector2(0, 10)
			if restored:
				Doodle.shape(ci, Doodle.rect_pts(Rect2(c.x - 14, c.y - 120, 28, 280)), "wood", 131.0, 4.0, "ink", a)
				Doodle.shape(ci, Doodle.ellipse_pts(c + Vector2(0, 160), 60, 16, 12), "wood", 132.0, 3.5, "ink", a)
				ItemArt.draw(ci, "lantern", "clay", c + Vector2(0, -150), 120, 3.0, a)
				ItemArt.draw(ci, "lantern", "sun", c + Vector2(-110, -40), 80, 4.0, a)
				ItemArt.draw(ci, "ribbon", "rose", c + Vector2(100, -50), 80, 5.0, a)
			else:
				Doodle.stroke(ci, Doodle.rect_pts(Rect2(c.x - 14, c.y - 120, 28, 280)), true, Doodle.col("pencil", a), 3.0, 131.0)
				Doodle.stroke(ci, Doodle.ellipse_pts(c + Vector2(0, -150), 44, 44, 12), true, Doodle.col("pencil", a), 3.0, 133.0)

static func draw_resident(ci: CanvasItem, id: String, c: Vector2, t: float, reduced: bool, happy: bool) -> void:
	var bob := 0.0 if reduced else sin(t * 2.2 + c.x) * 4.0
	var p := c + Vector2(0, bob)
	var fill := "clay" if happy else ""
	var ink := "ink" if happy else "pencil"
	match id:
		"tansy":
			# a round hedgehog trader in a flat cap, spines fanned behind
			for i in 9:
				var ang := PI + PI * float(i) / 8.0
				var tip := p + Vector2(cos(ang) * 92, -10 + sin(ang) * 78)
				Doodle.shape(ci, _P([[p.x + cos(ang) * 50, p.y - 10 + sin(ang) * 44], [tip.x, tip.y], [p.x + cos(ang + 0.28) * 54, p.y - 10 + sin(ang + 0.28) * 48]]), "leaf_dark" if happy else "", float(i), 3.0, ink)
			Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(0, 20), 62, 52, 18), fill, 3.0, 4.0, ink)
			Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(-8, -10), 38, 32, 16), "card" if happy else "", 4.0, 4.0, ink)
			Doodle.shape(ci, _P([[p.x - 44, p.y - 28], [p.x + 28, p.y - 28], [p.x + 20, p.y - 48], [p.x - 36, p.y - 48]]), "sky" if happy else "", 5.0, 3.5, ink)
			ci.draw_circle(p + Vector2(-20, -10), 3.5, Doodle.col("ink"))
			ci.draw_circle(p + Vector2(-2, -10), 3.5, Doodle.col("ink"))
			ci.draw_circle(p + Vector2(-34, 0), 5.0, Doodle.col("ink"))
		"fig":
			# a plump pigeon with a parcel strap
			Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(0, 20), 58, 46, 16), "sky" if happy else "", 3.0, 4.0, ink)
			Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(34, -30), 26, 24, 14), "sky" if happy else "", 4.0, 4.0, ink)
			Doodle.shape(ci, _P([[p.x + 56, p.y - 32], [p.x + 82, p.y - 26], [p.x + 56, p.y - 18]]), "sun" if happy else "", 5.0, 3.5, ink)
			Doodle.shape(ci, _P([[p.x - 50, p.y + 30], [p.x - 96, p.y + 56], [p.x - 46, p.y + 54]]), "card" if happy else "", 6.0, 3.5, ink)
			ci.draw_circle(p + Vector2(40, -34), 3.5, Doodle.col("ink"))
			ItemArt.draw(ci, "packet", "sun", p + Vector2(-6, 28), 54, 7.0)
	OutfitOverlay.draw(ci, id, p)
