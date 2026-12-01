class_name PageArt
extends RefCounted
## Draws the Quiet Garden page in base coordinates 1720x1080. Each landmark has a pencil-sketch stage
## and an inked, coloured stage; `reveal` (0..1) crossfades between them with an ink bloom.

const BASE := Vector2(1720, 1080)
const NODES := {
	"path": Rect2(520, 640, 620, 400),
	"greenhouse": Rect2(1000, 250, 560, 430),
	"bench": Rect2(110, 520, 440, 300),
	"bed": Rect2(560, 300, 380, 240),
	"herbs": Rect2(1090, 700, 420, 240),
	"hedge": Rect2(40, 160, 420, 250),
}
const LABEL_AT := {"path": Vector2(830, 790), "greenhouse": Vector2(1280, 690), "bench": Vector2(330, 790), "bed": Vector2(750, 480), "herbs": Vector2(1230, 985), "hedge": Vector2(250, 420)}
const GATE := Rect2(1530, 330, 190, 280)      # gate in the right-hand fence: leads to the map
const GATE_LABEL := Vector2(1625, 640)
const VISITOR_POS := Vector2(1600, 800)
const RESIDENT_POS := {"wren": Vector2(520, 220), "bramble": Vector2(930, 560), "pip": Vector2(300, 880)}

static func _P(arr: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for a in arr:
		out.append(Vector2(a[0], a[1]))
	return out

static func _rnd(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)

static func draw_scene(ci: CanvasItem, reveal: Dictionary, t: float, reduced: bool) -> void:
	Doodle.draw_paper(ci, Rect2(Vector2.ZERO, BASE))
	var done_count := 0
	for k in reveal:
		done_count += 1 if reveal[k] > 0.5 else 0
	var life := 0.45 + 0.55 * float(done_count) / 3.0
	# sky wash, sun / moon, stars follow the time of day
	var L := Lighting.current(Lighting.mode_setting())
	Doodle.fill(ci, Doodle.rect_pts(Rect2(0, 0, BASE.x, 520)), Lighting.sky_color(L), 2.0)
	if L.dark > 0.4:
		for i in 40:
			var sp := Vector2(40.0 + _rnd(i * 1.3) * 1640.0, 30.0 + _rnd(i * 2.9 + 4.0) * 330.0)
			var tw := 1.0 if reduced else 0.6 + 0.4 * sin(t * 1.5 + i)
			ci.draw_circle(sp, 3.0 + _rnd(i * 6.1) * 3.0, Color(1.0, 0.97, 0.8, clampf((L.dark - 0.4) * 1.6, 0.0, 1.0) * tw))
	if L.sun_h > -0.12:
		var sc := Lighting.arc(L.sun_t)
		var vis := clampf((L.sun_h + 0.12) * 4.0, 0.0, 1.0)
		for i in 12:
			var a := TAU * i / 12.0 + (0.0 if reduced else t * 0.15)
			Doodle.line(ci, sc + Vector2(cos(a), sin(a)) * 92, sc + Vector2(cos(a), sin(a)) * 128, Doodle.col("sun", (0.5 + 0.5 * life) * vis), 5.0, float(i))
		Doodle.shape(ci, Doodle.ellipse_pts(sc, 72, 72, 18), "sun", 3.0, 4.0, "ink", (0.6 + 0.4 * life) * vis)
	if L.dark > 0.5:
		var mc := Lighting.arc(L.moon_t)
		var ma := clampf((L.dark - 0.5) * 2.0, 0.0, 1.0)
		Doodle.fill(ci, Doodle.ellipse_pts(mc, 62, 62, 18), Color(0.96, 0.95, 0.85, ma), 3.0)
		Doodle.stroke(ci, Doodle.ellipse_pts(mc, 62, 62, 18), true, Color(0.2, 0.22, 0.35, ma), 4.0, 4.0)
		Doodle.fill(ci, Doodle.ellipse_pts(mc + Vector2(-18, -10), 12, 11, 8), Color(0.8, 0.8, 0.72, ma), 5.0)
		Doodle.fill(ci, Doodle.ellipse_pts(mc + Vector2(20, 16), 9, 8, 8), Color(0.8, 0.8, 0.72, ma), 6.0)
	# drifting clouds
	for i in 3:
		var cx := fposmod(260.0 + i * 600.0 + (0.0 if reduced else t * 14.0), BASE.x + 400.0) - 200.0
		var cy := 120.0 + i * 55.0
		Doodle.shape(ci, _P([[cx - 110, cy + 30], [cx - 70, cy - 10], [cx - 20, cy - 24], [cx + 30, cy - 40], [cx + 85, cy - 8], [cx + 120, cy + 30], [cx + 30, cy + 44]]), "card", 9.0 + i, 3.5)
	# far hills (depth layer 1 and 2)
	Doodle.shape(ci, _P([[0, 470], [180, 340], [420, 410], [700, 300], [980, 400], [1240, 330], [1500, 420], [1720, 360], [1720, 540], [0, 540]]), "leaf_dark", 1.0, 3.5, "ink", 0.35)
	Doodle.shape(ci, _P([[0, 520], [260, 430], [560, 480], [900, 410], [1240, 480], [1500, 440], [1720, 490], [1720, 600], [0, 600]]), "leaf", 2.0, 3.5, "ink", 0.55)
	# fence behind the meadow
	for i in 15:
		var x := 40.0 + i * 118.0
		var top := 470.0 - 6.0 * sin(i * 0.7)
		Doodle.shape(ci, _P([[x, top], [x + 22, top - 14], [x + 44, top], [x + 44, top + 92], [x, top + 92]]), "card", float(i), 3.5)
	Doodle.line(ci, Vector2(30, 505), Vector2(1700, 505), Doodle.col("ink"), 4.0, 4.0)
	Doodle.line(ci, Vector2(30, 540), Vector2(1700, 540), Doodle.col("ink"), 4.0, 5.0)
	# meadow
	var ground := _P([[0, 560], [260, 530], [620, 556], [1000, 520], [1360, 550], [1720, 524], [1720, 1080], [0, 1080]])
	Doodle.shape(ci, ground, "leaf", 4.0, 4.0, "ink", 0.7 + 0.3 * life)
	# lawn stripes for depth
	for i in 6:
		var y := 620.0 + i * 80.0
		Doodle.line(ci, Vector2(20 + i * 18, y), Vector2(BASE.x - 20 - i * 18, y + 6), Doodle.col("leaf_dark", 0.25), 4.0 + i, float(i) * 3.1)
	# trees
	for tp in [[Vector2(140, 330), 1.0]]:
		var tb: Vector2 = tp[0] + Vector2(0, 205.0 * tp[1])
		Doodle.fill(ci, Doodle.ellipse_pts(tb + L.shadow * 1.1 * tp[1], 120.0 * tp[1] + absf(L.shadow.x) * 0.5, 22.0, 16), Color(0.1, 0.12, 0.2, L.shadow_a * 1.4), 7.0)
	_tree(ci, Vector2(140, 330), 1.0)
	draw_gate(ci, t, reduced)
	# grass tufts and little flowers (more of them as the garden wakes up)
	for i in 46:
		var gx := 40.0 + _rnd(i * 1.7) * 1640.0
		var gy := 600.0 + _rnd(i * 3.3) * 440.0
		if _in_nodes(Vector2(gx, gy)):
			continue
		var sz := 14.0 + gy / 1080.0 * 18.0
		for k in 3:
			Doodle.line(ci, Vector2(gx, gy), Vector2(gx + (k - 1) * sz * 0.5, gy - sz), Doodle.col("leaf_dark", 0.8), 3.0, float(i * 3 + k))
	for i in 16:
		var fx := 60.0 + _rnd(i * 5.1 + 2.0) * 1600.0
		var fy := 640.0 + _rnd(i * 7.7 + 1.0) * 380.0
		if _in_nodes(Vector2(fx, fy)):
			continue
		if _rnd(i * 2.2) > life:
			continue
		ItemArt.draw(ci, "flower", ["rose", "sun", "sky"][i % 3], Vector2(fx, fy), 46.0 + fy / 1080.0 * 20.0, float(i), 0.9)
	# landmarks
	_node(ci, "path", reveal.get("path", 0.0), t, reduced)
	_node(ci, "greenhouse", reveal.get("greenhouse", 0.0), t, reduced)
	_node(ci, "bench", reveal.get("bench", 0.0), t, reduced)
	for extra in ["bed", "herbs", "hedge"]:
		_node(ci, extra, reveal.get(extra, 0.0), t, reduced)
	# foreground bushes frame the scene
	Doodle.shape(ci, Doodle.ellipse_pts(Vector2(40, 1060), 190, 110, 22), "leaf_dark", 11.0, 4.0)
	Doodle.shape(ci, Doodle.ellipse_pts(Vector2(210, 1075), 130, 80, 18), "leaf", 12.0, 4.0)
	Doodle.shape(ci, Doodle.ellipse_pts(Vector2(1700, 1065), 200, 110, 22), "leaf_dark", 13.0, 4.0)
	Doodle.shape(ci, Doodle.ellipse_pts(Vector2(1520, 1080), 120, 70, 18), "leaf", 14.0, 4.0)

static func _in_nodes(p: Vector2) -> bool:
	for k in NODES:
		if (NODES[k] as Rect2).grow(30).has_point(p):
			return true
	return false

## Pencil hatching on a faded patch: shows "this spot is waiting to be restored".
static func _needs_patch(ci: CanvasItem, r: Rect2, a: float) -> void:
	var c := r.get_center()
	var rx := r.size.x * 0.5
	var ry := r.size.y * 0.42
	Doodle.shape(ci, Doodle.ellipse_pts(c, rx, ry, 26), "paper_dark", 21.0, 3.0, "pencil", 0.6 * a)
	var y := -ry * 0.85
	var i := 0
	while y < ry * 0.9:
		var hw := rx * sqrt(maxf(0.0, 1.0 - (y / ry) * (y / ry))) * 0.92
		Doodle.line(ci, c + Vector2(-hw, y), c + Vector2(hw, y + 10), Doodle.col("pencil", 0.3 * a), 2.5, float(i))
		y += 26.0
		i += 1

static func _tree(ci: CanvasItem, c: Vector2, s: float) -> void:
	Doodle.shape(ci, _P([[c.x - 22 * s, c.y + 200 * s], [c.x - 14 * s, c.y + 40 * s], [c.x + 14 * s, c.y + 40 * s], [c.x + 22 * s, c.y + 200 * s]]), "wood", c.x, 4.0)
	Doodle.shape(ci, Doodle.ellipse_pts(c + Vector2(0, -20) * s, 110 * s, 100 * s, 22), "leaf", c.x + 3, 4.0)
	Doodle.shape(ci, Doodle.ellipse_pts(c + Vector2(-60, 20) * s, 70 * s, 60 * s, 18), "leaf", c.x + 5, 4.0)
	Doodle.circle(ci, c + Vector2(40, -40) * s, 12 * s, "rose", c.x + 8, 3.0)

static func _node(ci: CanvasItem, id: String, rv: float, t: float, reduced: bool) -> void:
	var r: Rect2 = NODES[id]
	if rv < 1.0:
		_needs_patch(ci, r, 1.0 - rv)
	else:
		# soft shadow under a restored landmark
		Doodle.fill(ci, Doodle.ellipse_pts(r.get_center() + Vector2(0, r.size.y * 0.38), r.size.x * 0.5, 30, 20), Doodle.col("ink", 0.14), 2.0)
	if rv < 1.0:
		_draw_stage(ci, id, r, false, 1.0 - rv * 0.7 if rv > 0.0 else 1.0)
	if rv > 0.0:
		_draw_stage(ci, id, r, true, rv)
	if rv > 0.0 and rv < 1.0 and not reduced:
		var c := r.get_center()
		var rad := 40.0 + rv * 340.0
		Doodle.stroke(ci, Doodle.ellipse_pts(c, rad, rad * 0.8, 28), true, Doodle.col("sun", 1.0 - rv), 8.0, 4.0)
		for i in 8:
			var a := TAU * i / 8.0 + t
			Doodle.shape(ci, Doodle.star_pts(c + Vector2(cos(a), sin(a)) * rad * 0.9, 14.0), "sun", float(i), 3.0, "ink", 1.0 - rv)

static func _draw_stage(ci: CanvasItem, id: String, r: Rect2, restored: bool, a: float) -> void:
	if id in ["bed", "herbs", "hedge"]:
		_draw_tool_stage(ci, id, r, restored, a)
		return
	var ink := "ink" if restored else "pencil"
	var f := func(tok: String) -> String: return tok if restored else ""
	match id:
		"path":
			var strip := _P([[r.position.x + 260, r.end.y], [r.position.x + 150, r.position.y + 250], [r.position.x + 60, r.position.y + 90],
				[r.position.x + 170, r.position.y], [r.position.x + 330, r.position.y + 100], [r.position.x + 440, r.position.y + 250], [r.position.x + 600, r.end.y]])
			if restored:
				Doodle.shape(ci, strip, "paper_dark", 3.0, 4.0, "ink", a)
				for i in 7:
					var p := Vector2(r.position.x + 300 + sin(i * 1.7) * 80, r.end.y - 40 - i * 48)
					Doodle.shape(ci, Doodle.ellipse_pts(p, 46, 20, 12), "card", float(i), 3.0, "ink", a)
			else:
				Doodle.stroke(ci, strip, true, Doodle.col("pencil", a), 3.0, 3.0)
				for i in 6:
					var p := Vector2(r.position.x + 180 + (i * 53) % 260, r.end.y - 60 - i * 55)
					ItemArt.draw(ci, "leaf", "pencil", p, 50, float(i), a * 0.8)
		"greenhouse":
			var body := Rect2(r.position + Vector2(40, 170), Vector2(480, 250))
			var roof := _P([[body.position.x - 30, body.position.y], [body.get_center().x, r.position.y], [body.end.x + 30, body.position.y]])
			if restored:
				Doodle.shape(ci, Doodle.rect_pts(body), "sky", 6.0, 4.0, "ink", a)
				for i in 1:
					pass
				for i in 4:
					Doodle.line(ci, Vector2(body.position.x + 120 * (i + 1), body.position.y), Vector2(body.position.x + 120 * (i + 1), body.end.y), Doodle.col("ink", a), 3.5, float(i))
				Doodle.line(ci, Vector2(body.position.x, body.position.y + 110), Vector2(body.end.x, body.position.y + 110), Doodle.col("ink", a), 3.5, 9.0)
				Doodle.shape(ci, roof, "wood", 7.0, 4.0, "ink", a)
				for i in 3:
					ItemArt.draw(ci, "flower", ["rose", "sun", "sky"][i], Vector2(body.position.x + 110 + i * 130, body.end.y - 60), 90, float(i), a)
				Doodle.shape(ci, Doodle.rect_pts(Rect2(body.get_center().x - 45, body.end.y - 140, 90, 140)), "wood", 3.0, 4.0, "ink", a)
			else:
				Doodle.stroke(ci, Doodle.rect_pts(body), true, Doodle.col("pencil", a), 3.0, 6.0)
				Doodle.stroke(ci, _P([[roof[0].x, roof[0].y], [roof[1].x - 120, roof[1].y + 110]]), false, Doodle.col("pencil", a), 3.0, 7.0)
				Doodle.stroke(ci, _P([[roof[1].x - 40, roof[1].y + 30], [roof[2].x, roof[2].y]]), false, Doodle.col("pencil", a), 3.0, 8.0)
				Doodle.stroke(ci, _P([[body.position.x + 60, body.position.y + 20], [body.position.x + 100, body.position.y + 90], [body.position.x + 70, body.position.y + 160]]), false, Doodle.col("pencil", a), 2.5, 9.0)
				ItemArt.draw(ci, "leaf", "pencil", body.position + Vector2(380, 200), 70, 2.0, a * 0.8)
		"bench":
			var o := r.position
			if restored:
				ItemArt.draw(ci, "bench", "wood", o + Vector2(220, 150), 300, 3.0, a)
			else:
				Doodle.stroke(ci, _P([[o.x + 40, o.y + 220], [o.x + 190, o.y + 190], [o.x + 200, o.y + 215], [o.x + 50, o.y + 245]]), true, Doodle.col("pencil", a), 3.0, 1.0)
				Doodle.stroke(ci, _P([[o.x + 230, o.y + 200], [o.x + 400, o.y + 150], [o.x + 410, o.y + 180], [o.x + 240, o.y + 230]]), true, Doodle.col("pencil", a), 3.0, 2.0)
				Doodle.stroke(ci, _P([[o.x + 120, o.y + 120], [o.x + 140, o.y + 20], [o.x + 165, o.y + 25], [o.x + 150, o.y + 125]]), true, Doodle.col("pencil", a), 3.0, 3.0)

## Stages for the tool-unlocked spots. Unrestored = pencil scribbles; restored = inked and coloured.
static func _draw_tool_stage(ci: CanvasItem, id: String, r: Rect2, restored: bool, a: float) -> void:
	var o := r.position
	match id:
		"bed":
			var soil := Rect2(o + Vector2(30, 70), Vector2(320, 140))
			if restored:
				Doodle.shape(ci, Doodle.round_rect_pts(soil, 26), "wood", 3.0, 4.0, "ink", a)
				for i in 5:
					ItemArt.draw(ci, "flower", ["rose", "sun", "sky", "rose", "sun"][i], o + Vector2(70 + i * 62, 120 + (i % 2) * 36), 78, float(i), a)
				for i in 6:
					Doodle.shape(ci, Doodle.ellipse_pts(o + Vector2(30 + i * 64, 218), 22, 12, 10), "pencil", float(i), 3.0, "ink", a)
			else:
				Doodle.stroke(ci, Doodle.round_rect_pts(soil, 26), true, Doodle.col("pencil", a), 3.0, 3.0)
				for i in 7:
					var b := o + Vector2(60 + i * 42, 190 - (i % 3) * 36)
					Doodle.line(ci, b, b + Vector2(-14, -52), Doodle.col("pencil", a), 3.0, float(i))
					Doodle.line(ci, b, b + Vector2(18, -44), Doodle.col("pencil", a), 3.0, float(i) + 4.0)
					Doodle.line(ci, b, b + Vector2(2, -60), Doodle.col("pencil", a), 3.0, float(i) + 8.0)
		"herbs":
			if restored:
				for i in 4:
					var p := o + Vector2(70 + i * 95, 150 + (i % 2) * 40)
					ItemArt.draw(ci, "pot", "clay", p, 110, float(i), a)
					ItemArt.draw(ci, "leaf", "leaf", p + Vector2(0, -70), 70, float(i) + 3.0, a)
				ItemArt.draw(ci, "can", "sky", o + Vector2(360, 110), 90, 4.0, a)
			else:
				for i in 4:
					var p := o + Vector2(70 + i * 95, 170 + (i % 2) * 40)
					Doodle.stroke(ci, _P([[p.x - 40, p.y - 30], [p.x + 40, p.y - 30], [p.x + 28, p.y + 40], [p.x - 28, p.y + 40]]), true, Doodle.col("pencil", a), 3.0, float(i))
					Doodle.line(ci, p + Vector2(0, -30), p + Vector2(-8, -75), Doodle.col("pencil", a), 3.0, float(i) + 2.0)
		"hedge":
			var hb := Rect2(o + Vector2(30, 80), Vector2(360, 150))
			if restored:
				Doodle.shape(ci, Doodle.round_rect_pts(hb, 40, 6), "leaf_dark", 5.0, 4.0, "ink", a)
				for i in 9:
					Doodle.shape(ci, Doodle.ellipse_pts(hb.position + Vector2(40 + (i % 5) * 70, 40 + (i / 5) * 70 + (i % 2) * 8), 22, 16, 10), "leaf", float(i), 3.0, "ink", a)
				ItemArt.draw(ci, "bird", "rose", hb.position + Vector2(310, -20), 60, 6.0, a)
			else:
				var pts := PackedVector2Array()
				for i in 18:
					var ang := TAU * i / 18.0
					var rad := 1.0 + 0.18 * sin(i * 2.7) + (0.14 if i % 3 == 0 else 0.0)
					pts.append(hb.get_center() + Vector2(cos(ang) * hb.size.x * 0.5 * rad, sin(ang) * hb.size.y * 0.5 * rad))
				Doodle.stroke(ci, pts, true, Doodle.col("pencil", a), 3.0, 4.0)
				for i in 8:
					var q := hb.position + Vector2(40 + i * 40, 40 + (i * 37) % 80)
					Doodle.line(ci, q, q + Vector2(14, -24), Doodle.col("pencil", a), 2.5, float(i))

static func draw_resident(ci: CanvasItem, id: String, c: Vector2, t: float, reduced: bool, happy: bool) -> void:
	var bob := 0.0 if reduced else sin(t * 2.5 + c.x) * 4.0
	var p := c + Vector2(0, bob)
	match id:
		"wren":
			ItemArt.draw(ci, "bird", "sky" if happy else "pencil", p, 110, 5.0)
		"bramble":
			# snail: shell spiral + body
			Doodle.shape(ci, _P([[p.x - 60, p.y + 30], [p.x + 50, p.y + 30], [p.x + 80, p.y + 10], [p.x + 55, p.y], [p.x - 50, p.y]]), "clay" if happy else "", 3.0, 4.0, "ink" if happy else "pencil")
			Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(-10, -20), 45, 45, 16), "sun" if happy else "", 4.0, 4.0, "ink" if happy else "pencil")
			Doodle.stroke(ci, Doodle.ellipse_pts(p + Vector2(-10, -20), 22, 22, 12), false, Doodle.col("ink"), 3.0, 5.0)
			Doodle.line(ci, p + Vector2(70, 0), p + Vector2(85, -28), Doodle.col("ink"), 3.5, 4.0)
			Doodle.line(ci, p + Vector2(60, 0), p + Vector2(62, -30), Doodle.col("ink"), 3.5, 5.0)
		"pip":
			PipBubble.draw_pip(ci, p, 90.0, t)
	OutfitOverlay.draw(ci, id, p)


## A traveller waiting at the edge of the garden, with a bubble showing what they hope for. Look comes from story.json.
static func draw_visitor(ci: CanvasItem, v: Dictionary, c: Vector2, t: float, reduced: bool) -> void:
	var bob := 0.0 if reduced else sin(t * 2.0) * 4.0
	var p := c + Vector2(0, bob)
	var look: Dictionary = v.look
	Doodle.fill(ci, Doodle.ellipse_pts(c + Vector2(0, 70), 60, 14, 12), Doodle.col("ink", 0.15), 3.0)
	# cloak, head, hat, bag
	Doodle.shape(ci, _P([[p.x - 46, p.y + 66], [p.x - 30, p.y - 6], [p.x + 30, p.y - 6], [p.x + 46, p.y + 66]]), look.body, 3.0, 4.0)
	Doodle.shape(ci, Doodle.ellipse_pts(p + Vector2(0, -34), 30, 30, 16), "card", 4.0, 4.0)
	Doodle.shape(ci, _P([[p.x - 42, p.y - 52], [p.x + 42, p.y - 52], [p.x + 24, p.y - 66], [p.x + 8, p.y - 96], [p.x - 8, p.y - 96], [p.x - 24, p.y - 66]]), look.hat, 5.0, 4.0)
	Doodle.shape(ci, Doodle.round_rect_pts(Rect2(p + Vector2(28, 20), Vector2(34, 40)), 8), "wood", 6.0, 3.5)
	ci.draw_circle(p + Vector2(-9, -36), 3.5, Doodle.col("ink"))
	ci.draw_circle(p + Vector2(9, -36), 3.5, Doodle.col("ink"))
	# speech bubble with the item they hope for
	var bp := p + Vector2(-96, -150)
	Doodle.shape(ci, Doodle.round_rect_pts(Rect2(bp, Vector2(84, 66)), 14), "card", 7.0, 4.0)
	var it: Dictionary = Game.content.item(v.wants.item_id)
	if not it.is_empty() and it.has("shape"):
		ItemArt.draw(ci, it.shape, it.get("color", "wood"), bp + Vector2(42, 33), 52.0, 8.0)
	else:
		ci.draw_string(ThemeDB.fallback_font, bp + Vector2(0, 46), "?", HORIZONTAL_ALIGNMENT_CENTER, 84, 44, Doodle.col("ink"))


## The gate in the right-hand fence. Ajar with a lit lantern once another place is open, shut and quiet before that.
static func draw_gate(ci: CanvasItem, t: float, reduced: bool) -> void:
	var r := GATE
	var ajar := Game.world.open_places().size() > 1
	# the fence posts either side are covered by two taller gate posts and an arch
	Doodle.fill(ci, Doodle.ellipse_pts(r.get_center() + Vector2(0, r.size.y * 0.5 + 6), 110, 20, 14), Doodle.col("ink", 0.16), 31.0)
	if ajar:
		# a little path leading out
		Doodle.shape(ci, _P([[r.position.x + 40, r.end.y], [r.position.x + 70, r.position.y + 90], [r.end.x - 70, r.position.y + 90], [r.end.x - 20, r.end.y + 40]]), "paper_dark", 32.0, 3.5)
	Doodle.shape(ci, Doodle.rect_pts(Rect2(r.position.x, r.position.y + 40, 36, r.size.y - 40)), "wood", 33.0, 4.0)
	Doodle.shape(ci, Doodle.rect_pts(Rect2(r.end.x - 36, r.position.y + 40, 36, r.size.y - 40)), "wood", 34.0, 4.0)
	Doodle.shape(ci, _P([[r.position.x - 6, r.position.y + 60], [r.position.x + 30, r.position.y + 6], [r.get_center().x, r.position.y - 16], [r.end.x - 30, r.position.y + 6], [r.end.x + 6, r.position.y + 60], [r.end.x - 36, r.position.y + 64], [r.get_center().x, r.position.y + 28], [r.position.x + 36, r.position.y + 64]]), "wood", 35.0, 4.0)
	if ajar:
		Doodle.shape(ci, _P([[r.position.x + 36, r.position.y + 70], [r.position.x + 78, r.position.y + 84], [r.position.x + 78, r.end.y - 6], [r.position.x + 36, r.end.y]]), "wood", 36.0, 3.5)
		Doodle.fill(ci, _P([[r.position.x + 78, r.position.y + 84], [r.end.x - 36, r.position.y + 70], [r.end.x - 36, r.end.y], [r.position.x + 78, r.end.y - 6]]), Doodle.col("sun", 0.35), 37.0)
		var glow := 1.0 if reduced else 0.85 + 0.15 * sin(t * 3.0)
		ItemArt.draw(ci, "lantern", "sun", Vector2(r.get_center().x, r.position.y + 60), 64.0 * glow, 38.0)
	else:
		Doodle.shape(ci, Doodle.rect_pts(Rect2(r.position.x + 36, r.position.y + 70, r.size.x - 72, r.size.y - 70)), "wood", 36.0, 3.5)
		for i in 3:
			var x := r.position.x + 36 + (i + 1) * (r.size.x - 72) / 4.0
			Doodle.line(ci, Vector2(x, r.position.y + 72), Vector2(x, r.end.y - 2), Doodle.col("ink", 0.7), 3.0, float(i))
		Doodle.circle(ci, Vector2(r.end.x - 56, r.position.y + 170), 8, "sun", 39.0, 3.0)
