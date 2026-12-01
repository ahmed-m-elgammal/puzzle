class_name PageScreen
extends Control
## Atlas / page view: the illustrated Quiet Garden, restoration nodes, residents, decoration mode.

signal open_project(pid: String)
signal open_resident(rid: String)
signal play_requested
signal workbench_requested

const PAGE := "quiet_garden"
var reveal: Dictionary = {}
var t := 0.0
var deco_mode := false
var sel_deco := ""
var hover_slot := ""
var scene: Control
var hud: Control
var progress_label: Label
var deco_bar: HBoxContainer
var play_btn: DButton
var deco_btn: DButton
var msg: Label
var label_rects: Dictionary = {}

class Scene extends Control:
	var screen: PageScreen
	func _draw() -> void:
		var sc := size / PageArt.BASE
		var k: float = min(sc.x, sc.y)
		var off := (size - PageArt.BASE * k) / 2.0
		draw_set_transform(off, 0.0, Vector2(k, k))
		screen._draw_world(self)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		screen._draw_labels(self, off, k)
	func to_base(p: Vector2) -> Vector2:
		var sc := size / PageArt.BASE
		var k: float = min(sc.x, sc.y)
		var off := (size - PageArt.BASE * k) / 2.0
		return (p - off) / k
	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			for pid in screen.label_rects:
				if (screen.label_rects[pid] as Rect2).has_point(e.position) and not screen.deco_mode:
					screen.open_project.emit(pid)
					return
			screen._tap(to_base(e.position))
		elif e is InputEventMouseMotion:
			screen._hover(to_base(e.position))

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for pid in Game.content.project_order:
		reveal[Game.content.projects[pid].node] = 1.0 if Game.world.completed.has(pid) else 0.0
	scene = Scene.new()
	scene.screen = self
	scene.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scene)
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var card := DPanel.new("card", 18)
	card.position = Vector2(24, 20)
	var b := card.body()
	b.add_child(UI.label(Loc.t("page.quiet_garden"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	progress_label = UI.label("", "body", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	b.add_child(progress_label)
	hud.add_child(card)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -120
	bottom.offset_bottom = -20
	bottom.offset_left = 24
	bottom.offset_right = -24
	msg = UI.label("", "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(msg)
	deco_btn = DButton.make(Loc.t("page.decorate"), "secondary", Vector2(250, 92))
	deco_btn.pressed.connect(_toggle_deco)
	bottom.add_child(deco_btn)
	var wb := DButton.make(Loc.t("nav.workbench"), "secondary", Vector2(250, 92))
	wb.pressed.connect(func(): workbench_requested.emit())
	bottom.add_child(wb)
	play_btn = DButton.make("", "primary", Vector2(340, 92))
	play_btn.pressed.connect(func(): play_requested.emit())
	bottom.add_child(play_btn)
	hud.add_child(bottom)
	deco_bar = HBoxContainer.new()
	deco_bar.add_theme_constant_override("separation", 14)
	deco_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	deco_bar.offset_top = 20
	deco_bar.offset_left = 520
	deco_bar.offset_right = -24
	deco_bar.visible = false
	hud.add_child(deco_bar)
	refresh()

func refresh() -> void:
	var done := 0
	var total: int = Game.content.pages[PAGE].projects.size()
	for pid in Game.content.pages[PAGE].projects:
		if Game.world.completed.has(pid):
			done += 1
	progress_label.text = Loc.t("page.progress", {"done": done, "total": total})
	var nxt := Game.progression.next_level(PAGE)
	if nxt == "":
		play_btn.text = Loc.t("page.replay")
	else:
		play_btn.text = Loc.t("page.play_level", {"n": Game.content.level_order[PAGE].find(nxt) + 1})
	deco_btn.visible = not Game.world.owned_decorations.is_empty()
	deco_btn.text = Loc.t("page.done") if deco_mode else Loc.t("page.decorate")
	_rebuild_deco_bar()
	if not deco_mode:
		msg.text = ""
	scene.queue_redraw()

func _rebuild_deco_bar() -> void:
	UI.clear(deco_bar)
	deco_bar.visible = deco_mode
	if not deco_mode:
		return
	deco_bar.add_child(UI.label(Loc.t("page.pick_deco"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	for did in Game.world.owned_decorations:
		var d: Dictionary = Game.content.decorations[did]
		var b := DButton.make(Loc.t(d.name_key), "primary" if sel_deco == did else "secondary", Vector2(260, 86))
		b.set_icon(d.shape, d.color)
		b.pressed.connect(func(): sel_deco = did; _rebuild_deco_bar(); msg.text = Loc.t("page.tap_slot"); scene.queue_redraw())
		deco_bar.add_child(b)

func _toggle_deco() -> void:
	deco_mode = not deco_mode
	sel_deco = ""
	refresh()
	if deco_mode:
		msg.text = Loc.t("page.pick_deco")

func celebrate(pid: String) -> void:
	var node: String = Game.content.projects[pid].node
	reveal[node] = 0.0
	Sfx.play("restore")
	var tw := create_tween()
	tw.tween_method(func(v): reveal[node] = v; scene.queue_redraw(), 0.0, 1.0, UI.dur("restore", 0.9))
	await tw.finished
	refresh()

func _process(dt: float) -> void:
	t += dt
	if not UI.reduced_motion() or deco_mode:
		scene.queue_redraw()

func _node_state_badge(pid: String) -> String:
	var st := Game.world.project_state(pid)
	if st == "completed":
		return "done"
	if st == "locked":
		return "locked"
	return "ready" if Game.world.can_deliver(pid, Game.owned) else "open"

func _draw_world(ci: CanvasItem) -> void:
	PageArt.draw_scene(ci, reveal, t, UI.reduced_motion())
	var f := get_theme_default_font()
	# residents
	for rid in Game.content.residents:
		var happy := false
		for pid in Game.content.residents[rid].reacts_to:
			if Game.world.completed.has(pid):
				happy = true
		PageArt.draw_resident(ci, rid, PageArt.RESIDENT_POS[rid], t, UI.reduced_motion(), happy or rid == "pip")
	# decoration slots
	for z in Game.content.zones.values():
		for s in z.slots:
			var p := Vector2(s.pos[0] * PageArt.BASE.x, s.pos[1] * PageArt.BASE.y)
			var did: String = Game.world.placed.get(s.id, "")
			if deco_mode:
				var valid := did == "" and sel_deco != ""
				var pulse := 0.6 + 0.4 * sin(t * 5.0)
				Doodle.stroke(ci, Doodle.ellipse_pts(p + Vector2(0, 40), 70, 28, 18), true, Doodle.col("highlight" if valid else "pencil", pulse if valid else 0.7), 5.0 if valid else 3.0, 4.0)
				if hover_slot == s.id and sel_deco != "" and did == "":
					var dd: Dictionary = Game.content.decorations[sel_deco]
					ItemArt.draw(ci, dd.shape, dd.color, p, 130, 3.0, 0.5)
			if did != "":
				var d: Dictionary = Game.content.decorations[did]
				ItemArt.draw(ci, d.shape, d.color, p, 130, 3.0)
				if deco_mode and sel_deco == did:
					Doodle.stroke(ci, Doodle.ellipse_pts(p, 80, 80, 18), true, Doodle.col("rose"), 6.0, 3.0)
	# node badges
	if not deco_mode:
		for pid in Game.content.project_order:
			var node: String = Game.content.projects[pid].node
			var r: Rect2 = PageArt.NODES[node]
			var c := r.get_center() + Vector2(0, -r.size.y * 0.25)
			var b := _node_state_badge(pid)
			var bob := 0.0 if UI.reduced_motion() else sin(t * 4.0) * 6.0
			match b:
				"locked":
					Doodle.shape(ci, Doodle.round_rect_pts(Rect2(c + Vector2(-26, -20), Vector2(52, 42)), 8), "disabled", 3.0)
					Doodle.stroke(ci, Doodle.ellipse_pts(c + Vector2(0, -26), 14, 16, 10), false, Doodle.col("ink"), 4.0, 2.0)
				"ready":
					Doodle.circle(ci, c + Vector2(0, bob), 38, "sun", 3.0, 4.0)
					ci.draw_string(f, c + Vector2(-16, 18 + bob), "!", HORIZONTAL_ALIGNMENT_CENTER, 32, 56, Doodle.col("ink"))
				"open":
					Doodle.circle(ci, c + Vector2(0, bob), 34, "card", 3.0, 4.0)
					ci.draw_string(f, c + Vector2(-18, 16 + bob), "...", HORIZONTAL_ALIGNMENT_CENTER, 36, 44, Doodle.col("ink"))
				"done":
					Doodle.circle(ci, c, 30, "leaf", 3.0, 4.0)
					Doodle.stroke(ci, PackedVector2Array([c + Vector2(-13, 2), c + Vector2(-3, 13), c + Vector2(15, -11)]), false, Doodle.col("ink"), 5.0, 3.0)

## Readable name cards drawn in screen space so text stays legible on small phones.
func _draw_labels(ci: CanvasItem, off: Vector2, k: float) -> void:
	label_rects.clear()
	if deco_mode:
		return
	var f := get_theme_default_font()
	for pid in Game.content.project_order:
		var proj: Dictionary = Game.content.projects[pid]
		var r: Rect2 = PageArt.NODES[proj.node]
		var anchor := off + (PageArt.LABEL_AT[proj.node] as Vector2) * k
		var st := Game.world.project_state(pid)
		var title := Loc.t(proj.title_key)
		var sub := ""
		var tok := "card"
		match st:
			"completed":
				sub = Loc.t("page.restored")
				tok = "leaf"
			"locked":
				sub = Loc.t("page.locked")
				tok = "paper_dark"
			_:
				if Game.world.can_deliver(pid, Game.owned):
					sub = Loc.t("page.ready")
					tok = "highlight"
				else:
					var parts := []
					for rq in proj.requirements:
						parts.append("%d x %s" % [rq.amount, UI.item_name(rq.item_id)])
					sub = Loc.t("page.needs") + " " + ", ".join(parts)
		var fs := 30
		var w := minf(maxf(f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x, f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs - 6).x) + 40.0, size.x * 0.4)
		var rect := Rect2(anchor - Vector2(w / 2.0, 0), Vector2(w, 92))
		rect.position.x = clampf(rect.position.x, 8.0, size.x - w - 8.0)
		rect.position.y = minf(rect.position.y, size.y - 190.0)
		Doodle.fill(ci, Doodle.round_rect_pts(Rect2(rect.position + Vector2(0, 6), rect.size), 16), Doodle.col("ink", 0.14), 3.0)
		Doodle.shape(ci, Doodle.round_rect_pts(rect, 16), tok, 4.0, 3.5)
		ci.draw_string(f, rect.position + Vector2(0, 38), title, HORIZONTAL_ALIGNMENT_CENTER, w, fs, Doodle.col("ink"))
		ci.draw_string(f, rect.position + Vector2(0, 74), sub, HORIZONTAL_ALIGNMENT_CENTER, w, fs - 6, Doodle.col("ink" if st != "locked" else "pencil"))
		label_rects[pid] = rect

func _hover(p: Vector2) -> void:
	if not deco_mode:
		return
	var best := ""
	for z in Game.content.zones.values():
		for s in z.slots:
			var c := Vector2(s.pos[0] * PageArt.BASE.x, s.pos[1] * PageArt.BASE.y)
			if c.distance_to(p) < 100.0:
				best = s.id
	hover_slot = best

func _slot_at(p: Vector2) -> String:
	for z in Game.content.zones.values():
		for s in z.slots:
			var c := Vector2(s.pos[0] * PageArt.BASE.x, s.pos[1] * PageArt.BASE.y)
			if c.distance_to(p) < 100.0:
				return s.id
	return ""

func _tap(p: Vector2) -> void:
	if deco_mode:
		var sid := _slot_at(p)
		if sid == "":
			sel_deco = ""
			_rebuild_deco_bar()
			return
		var occupant: String = Game.world.placed.get(sid, "")
		if sel_deco == "":
			if occupant != "":
				sel_deco = occupant
				msg.text = Loc.t("page.tap_slot")
				_rebuild_deco_bar()
			return
		var res := Game.world.place_decoration(sel_deco, sid)
		if res.ok:
			Sfx.play("place")
			Game.track("decoration_placed", {"decoration_id": sel_deco, "page_id": PAGE})
			Game.save_now()
			sel_deco = ""
			msg.text = Loc.t("page.placed")
			_rebuild_deco_bar()
		else:
			Sfx.play("invalid")
			msg.text = Loc.t("reject.deco_" + res.reason)
		return
	for rid in PageArt.RESIDENT_POS:
		if PageArt.RESIDENT_POS[rid].distance_to(p) < 80.0:
			open_resident.emit(rid)
			return
	for pid in Game.content.project_order:
		var node: String = Game.content.projects[pid].node
		if (PageArt.NODES[node] as Rect2).has_point(p):
			open_project.emit(pid)
			return
