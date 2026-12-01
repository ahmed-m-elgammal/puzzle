class_name LevelsScreen
extends Control
## Level select: a winding row of numbered sketchbook tabs with stamps.

signal play(level_id: String)
const PAGE := "quiet_garden"
var t := 0.0
var rects: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bar := HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_left = 30
	bar.offset_right = -30
	bar.offset_top = -120
	bar.offset_bottom = -30
	bar.add_theme_constant_override("separation", 16)
	add_child(bar)
	for jt in ["water_path", "tool_repair", "pattern_plant"]:
		if not Game.content.job_order.has(jt) or Game.content.job_order[jt].is_empty():
			continue
		var total: int = Game.content.job_order[jt].size()
		var jb := DButton.make(Loc.t("job.%s.btn" % jt, {"done": Game.progression.job_done_count(jt), "total": total}), "secondary", Vector2(300, 88))
		jb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jb.pressed.connect(func():
			var nid := Game.progression.next_job(jt)
			play.emit(nid if nid != "" else Game.content.job_order[jt][0]))
		bar.add_child(jb)
	var eb := DButton.make(Loc.t("levels.endless"), "primary", Vector2(300, 88))
	eb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eb.pressed.connect(func():
		var done := 0
		for id in Game.content.level_order[PAGE]:
			if Game.progression.levels.has(id):
				done += 1
		var gid := Game.start_generated(randi(), clampi(1 + done / 3, 1, 4))
		if gid != "":
			play.emit(gid))
	bar.add_child(eb)

func _process(dt: float) -> void:
	t += dt
	queue_redraw()

func _layout() -> void:
	rects.clear()
	var ids: Array = Game.content.level_order[PAGE]
	var cols := 6
	var cw := (size.x - 120.0) / cols
	for i in ids.size():
		var row := i / cols
		var col := i % cols
		if row % 2 == 1:
			col = cols - 1 - col
		var c := Vector2(60 + cw * (col + 0.5), 290 + row * 270)
		rects[ids[i]] = Rect2(c - Vector2(100, 100), Vector2(200, 200))

func _draw() -> void:
	_layout()
	var f := get_theme_default_font()
	draw_string(f, Vector2(40, 90), Loc.t("page.quiet_garden") + " - " + Loc.t("nav.puzzles"), HORIZONTAL_ALIGNMENT_LEFT, -1, 52, Doodle.col("ink"))
	var ids: Array = Game.content.level_order[PAGE]
	var prev := Vector2.ZERO
	for i in ids.size():
		var r: Rect2 = rects[ids[i]]
		var c := r.get_center()
		if i > 0:
			Doodle.stroke(self, PackedVector2Array([prev, c]), false, Doodle.col("pencil", 0.7), 4.0, float(i))
		prev = c
	for i in ids.size():
		var id: String = ids[i]
		var r: Rect2 = rects[id]
		var c := r.get_center()
		var unlocked := Game.progression.is_unlocked(PAGE, id)
		var done := Game.progression.is_done(id)
		var is_next := unlocked and not done
		var tok := "card"
		if done:
			tok = "leaf"
		elif not unlocked:
			tok = "paper_dark"
		var bob := sin(t * 4.0) * 6.0 if is_next and not UI.reduced_motion() else 0.0
		Doodle.shape(self, Doodle.ellipse_pts(c + Vector2(0, bob), 78, 78, 22), tok, float(i), 5.0, "ink", 1.0 if unlocked else 0.6)
		if is_next:
			Doodle.stroke(self, Doodle.ellipse_pts(c + Vector2(0, bob), 92, 92, 22), true, Doodle.col("sun"), 6.0, 3.0)
		if unlocked:
			draw_string(f, c + Vector2(-40, 24 + bob), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, 80, 64, Doodle.col("ink"))
		var st := Game.progression.stamps(id)
		for k in 3:
			var sc := c + Vector2(-44 + k * 44, 102)
			Doodle.shape(self, Doodle.star_pts(sc, 18.0), "sun" if k < st else "", float(k), 3.0, "ink" if k < st else "pencil")
		if not unlocked:
			Doodle.stroke(self, Doodle.ellipse_pts(c + Vector2(0, -22), 14, 16, 10), true, Doodle.col("ink"), 5.0, 2.0)
			Doodle.shape(self, Doodle.round_rect_pts(Rect2(c + Vector2(-24, -14), Vector2(48, 38)), 8), "sun", 4.0, 4.0)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		for id in rects:
			if (rects[id] as Rect2).has_point(e.position) and Game.progression.is_unlocked(PAGE, id):
				play.emit(id)
				return
