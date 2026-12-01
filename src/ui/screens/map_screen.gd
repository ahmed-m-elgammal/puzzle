class_name MapScreen
extends Control
## A hand-drawn map of the places. Open places can be tapped; places still to come are drawn faded.

signal chosen(place_id: String)
signal closed

## Normalised positions on the map sheet.
const SPOTS := {
	"quiet_garden": Vector2(0.16, 0.58), "lantern_books": Vector2(0.43, 0.28), "buttonbrook_market": Vector2(0.70, 0.58),
	"_far": Vector2(0.93, 0.22),
}
const ICONS := {"quiet_garden": ["flower", "rose"], "lantern_books": ["book", "sky"], "buttonbrook_market": ["basket", "wood"], "_far": ["scroll", "pencil"]}
var rects: Dictionary = {}     # place id -> tap rect (screen space)
var t := 0.0
var back_btn: DButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back_btn = DButton.make(Loc.t("map.back"), "secondary", Vector2(220, 84))
	back_btn.position = Vector2(24, 20)
	back_btn.pressed.connect(func(): closed.emit())
	add_child(back_btn)

func _process(dt: float) -> void:
	t += dt
	if not UI.reduced_motion():
		if UI.redraw_due(self, dt):
			queue_redraw()

static func place_state(id: String) -> String:
	if id == "_far":
		return "soon"
	var pg: Dictionary = Game.content.pages.get(id, {})
	if not pg.get("available", false):
		return "soon"
	return "open" if Game.world.place_open(id) else "locked"

func _pos(id: String) -> Vector2:
	var m := Vector2(size.x * 0.12, size.y * 0.2)
	var inner := size - m * 2.0
	return m + Vector2(SPOTS[id].x * inner.x * 1.0 - 0.0, SPOTS[id].y * inner.y * 1.0 - inner.y * 0.1)

func _draw() -> void:
	var f := get_theme_default_font()
	Doodle.draw_paper(self, Rect2(Vector2.ZERO, size))
	# frame
	Doodle.stroke(self, Doodle.round_rect_pts(Rect2(Vector2(14, 14), size - Vector2(28, 28)), 22), true, Doodle.col("ink", 0.6), 4.0, 3.0)
	var fs := clampf(size.y * 0.06, 22.0, 40.0)
	draw_string(f, Vector2(0, 62), Loc.t("map.title"), HORIZONTAL_ALIGNMENT_CENTER, size.x, int(fs * 1.4), Doodle.col("ink"))
	# paths first: dashed lines from the garden outwards
	var order := ["quiet_garden", "lantern_books", "buttonbrook_market", "_far"]
	for pair in [["quiet_garden", "lantern_books"], ["lantern_books", "buttonbrook_market"], ["buttonbrook_market", "_far"]]:
		var a := _pos(pair[0])
		var b := _pos(pair[1])
		var live: bool = place_state(pair[0]) == "open" and place_state(pair[1]) == "open"
		var n := 14
		for i in n:
			if i % 2 == 1:
				continue
			var p0 := a.lerp(b, float(i) / n) + Vector2(0, sin(i * 1.3) * 8.0)
			var p1 := a.lerp(b, float(i + 1) / n) + Vector2(0, sin((i + 1) * 1.3) * 8.0)
			Doodle.line(self, p0, p1, Doodle.col("ink" if live else "pencil", 0.9 if live else 0.4), 5.0 if live else 3.0, float(i))
	rects.clear()
	var isz := clampf(minf(size.x * 0.1, size.y * 0.2), 60.0, 120.0)
	for id in order:
		var c := _pos(id)
		var st := place_state(id)
		var a := 1.0 if st == "open" else 0.4
		var here: bool = id == Game.world.current_place
		var bob := 0.0 if (UI.reduced_motion() or st != "open") else sin(t * 2.0 + c.x) * 4.0
		Doodle.fill(self, Doodle.ellipse_pts(c + Vector2(0, isz * 0.62), isz * 0.8, isz * 0.16, 14), Doodle.col("ink", 0.16 * a), 5.0)
		Doodle.shape(self, Doodle.ellipse_pts(c + Vector2(0, bob), isz * 0.78, isz * 0.66, 22), "highlight" if here else "card", 7.0, 4.0, "ink", a)
		var ic: Array = ICONS[id]
		if st == "open":
			ItemArt.draw(self, ic[0], ic[1], c + Vector2(0, bob), isz * 0.8, 3.0, 1.0)
		elif id == "_far":
			draw_string(f, c + Vector2(-isz * 0.5, isz * 0.2), "?", HORIZONTAL_ALIGNMENT_CENTER, isz, int(isz * 0.8), Doodle.col("pencil", 0.7))
		else:
			ItemArt.draw(self, ic[0], "pencil", c, isz * 0.8, 3.0, 0.45)
		var title := Loc.t("map.far") if id == "_far" else Loc.t(Game.content.pages[id].name_key)
		if id == "quiet_garden":
			title = Game.garden_title()
		var sub := ""
		match st:
			"open":
				sub = Loc.t("map.here") if here else Loc.t("map.go")
			"locked":
				var ua: String = Game.content.pages[id].get("unlock_after", "")
				sub = Loc.t("map.locked", {"name": Loc.t(Game.content.projects[ua].title_key)}) if ua != "" else Loc.t("map.soon")
			_:
				sub = Loc.t("map.soon")
		var ty := c.y + isz * 0.78
		draw_string(f, Vector2(c.x - 260, ty + fs), title, HORIZONTAL_ALIGNMENT_CENTER, 520, int(fs), Doodle.col("ink", 1.0 if st == "open" else 0.5))
		draw_string(f, Vector2(c.x - 260, ty + fs * 2.0), sub, HORIZONTAL_ALIGNMENT_CENTER, 520, int(fs * 0.68), Doodle.col("pencil", 1.0 if st == "open" else 0.7))
		if st == "locked":
			Doodle.shape(self, Doodle.round_rect_pts(Rect2(c + Vector2(-14, -isz * 0.2), Vector2(28, 24)), 5), "disabled", 9.0, 3.0)
			Doodle.stroke(self, Doodle.ellipse_pts(c + Vector2(0, -isz * 0.2 - 8), 8, 9, 10), false, Doodle.col("ink"), 3.0, 2.0)
		rects[id] = Rect2(c - Vector2(isz * 0.9, isz * 0.75), Vector2(isz * 1.8, isz * 1.5 + fs * 2.4))

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		for id in rects:
			if (rects[id] as Rect2).has_point(e.position) and place_state(id) == "open":
				chosen.emit(id)
				return
