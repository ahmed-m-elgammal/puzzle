class_name Doodle
extends RefCounted
## Hand-drawn drawing toolkit. Every stroke is wobbled deterministically from a seed, so art is stable
## frame to frame but never perfectly straight. All colours come from data/theme.json tokens.

static var colors: Dictionary = {}
static var line_w := 4.0
static var wobble_amp := 1.6
static var paper_tex: ImageTexture

static func setup(theme: Dictionary) -> void:
	colors = theme.colors
	line_w = float(theme.line_width)
	wobble_amp = float(theme.wobble)
	paper_tex = _make_paper()

static func col(token: String, alpha: float = 1.0) -> Color:
	var c := Color.html(colors.get(token, "#ff00ff"))
	c.a = alpha
	return c

static func _hash(n: float) -> float:
	var s := sin(n * 12.9898) * 43758.5453
	return (s - floor(s)) * 2.0 - 1.0

static func _make_paper() -> ImageTexture:
	var sz := 256
	var img := Image.create(sz, sz, false, Image.FORMAT_RGB8)
	var base := Color.html(colors.paper)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for y in sz:
		for x in sz:
			var n := rng.randf_range(-0.022, 0.022)
			img.set_pixel(x, y, Color(base.r + n, base.g + n, base.b + n * 1.2))
	# soft fibres
	for i in 140:
		var x := rng.randi_range(0, sz - 1)
		var y := rng.randi_range(0, sz - 1)
		var a := rng.randf() * TAU
		var l := rng.randi_range(6, 18)
		for k in l:
			var px := posmod(x + int(cos(a) * k), sz)
			var py := posmod(y + int(sin(a) * k), sz)
			var c := img.get_pixel(px, py)
			img.set_pixel(px, py, c.darkened(0.035))
	var t := ImageTexture.create_from_image(img)
	return t

static func draw_paper(ci: CanvasItem, rect: Rect2) -> void:
	ci.draw_texture_rect(paper_tex, rect, true)

## Subdivide a polyline so wobble reads as a hand tremor rather than a few kinks.
static func resample(pts: PackedVector2Array, closed: bool, step: float = 16.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := pts.size()
	var last := n if closed else n - 1
	for i in last:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var d := a.distance_to(b)
		var k: int = max(1, int(d / step))
		for j in k:
			out.append(a.lerp(b, float(j) / k))
	if not closed:
		out.append(pts[n - 1])
	return out

static func wob(pts: PackedVector2Array, seed: float, amp: float = -1.0) -> PackedVector2Array:
	if amp < 0.0:
		amp = wobble_amp
	var out := PackedVector2Array()
	for i in pts.size():
		out.append(pts[i] + Vector2(_hash(seed + i * 1.713), _hash(seed * 1.3 + i * 3.117 + 9.0)) * amp)
	return out

static func line(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float = -1.0, seed: float = 1.0) -> void:
	if width < 0.0:
		width = line_w
	var pts := wob(resample(PackedVector2Array([a, b]), false, 18.0), seed)
	ci.draw_polyline(pts, color, width, true)

static func stroke(ci: CanvasItem, pts: PackedVector2Array, closed: bool, color: Color, width: float = -1.0, seed: float = 1.0) -> void:
	if width < 0.0:
		width = line_w
	var p := wob(resample(pts, closed), seed)
	if closed:
		p.append(p[0])
	ci.draw_polyline(p, color, width, true)

static func fill(ci: CanvasItem, pts: PackedVector2Array, color: Color, seed: float = 1.0) -> void:
	var p := wob(resample(pts, true), seed)
	if Geometry2D.triangulate_polygon(p).is_empty():
		return
	ci.draw_colored_polygon(p, color)

## Coloured-pencil look: a slightly misregistered soft fill under an inked outline.
static func shape(ci: CanvasItem, pts: PackedVector2Array, fill_token: String, seed: float = 1.0, width: float = -1.0, ink_token: String = "ink", alpha: float = 1.0) -> void:
	if fill_token != "":
		var off := PackedVector2Array()
		for p in pts:
			off.append(p + Vector2(2.5, 2.5))
		fill(ci, off, col(fill_token, 0.55 * alpha), seed + 50.0)
		fill(ci, pts, col(fill_token, 0.92 * alpha), seed)
	stroke(ci, pts, true, col(ink_token, alpha), width, seed + 7.0)

static func ellipse_pts(c: Vector2, rx: float, ry: float, n: int = 18) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in n:
		var a := TAU * i / n
		out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	return out

static func rect_pts(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])

static func round_rect_pts(r: Rect2, rad: float, seg: int = 4) -> PackedVector2Array:
	var out := PackedVector2Array()
	var corners := [[Vector2(r.end.x - rad, r.position.y + rad), -PI / 2], [Vector2(r.end.x - rad, r.end.y - rad), 0.0],
		[Vector2(r.position.x + rad, r.end.y - rad), PI / 2], [Vector2(r.position.x + rad, r.position.y + rad), PI]]
	for cr in corners:
		for i in seg + 1:
			var a: float = cr[1] + (PI / 2) * float(i) / seg
			out.append(cr[0] + Vector2(cos(a), sin(a)) * rad)
	return out

static func circle(ci: CanvasItem, c: Vector2, r: float, fill_token: String, seed: float = 1.0, width: float = -1.0) -> void:
	shape(ci, ellipse_pts(c, r, r, 14), fill_token, seed, width)

static func star_pts(c: Vector2, r: float, points: int = 5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var rr := r if i % 2 == 0 else r * 0.45
		var a := -PI / 2 + PI * i / points
		out.append(c + Vector2(cos(a), sin(a)) * rr)
	return out

static func heart_pts(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24
		var x := 16.0 * pow(sin(t), 3)
		var y := -(13.0 * cos(t) - 5.0 * cos(2 * t) - 2.0 * cos(3 * t) - cos(4 * t))
		out.append(c + Vector2(x, y) * (r / 17.0))
	return out
