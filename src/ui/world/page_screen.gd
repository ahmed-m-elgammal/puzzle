class_name PageScreen
extends Control
## Atlas / page view: the illustrated Quiet Garden, restoration nodes, residents, decoration mode.

signal open_project(pid: String)
signal open_resident(rid: String)
signal open_visitor(vid: String)
signal play_requested
signal previous_requested
signal workbench_requested
signal travel_requested
signal rename_requested(kind: String, id: String)

var place := "quiet_garden"
var PAGE: String:
	get: return place

func _is_garden() -> bool:
	return place == "quiet_garden"
func _is_market() -> bool:
	return place == "buttonbrook_market"
## The art class for this place: PageArt (garden), BookshopArt or MarketArt. All share the same constants.
func _art() -> Variant:
	if _is_garden():
		return PageArt
	return MarketArt if _is_market() else BookshopArt
func _nodes() -> Dictionary:
	return _art().NODES
func _label_at() -> Dictionary:
	return _art().LABEL_AT
func _res_pos() -> Dictionary:
	return _art().RESIDENT_POS
func _gate() -> Rect2:
	return _art().GATE
func _gate_label() -> Vector2:
	return _art().GATE_LABEL
func _place_projects() -> Array:
	return Game.content.pages[place].projects
func _title() -> String:
	return Game.garden_title() if _is_garden() else Loc.t(Game.content.pages[place].name_key)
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
var prev_btn: DButton
var deco_btn: DButton
var msg: Label
var label_rects: Dictionary = {}
var card_lines: Dictionary = {}   # card key -> text actually drawn, read by tests/ui_check.gd
var capture := false
var sharing := false
var hover_free := Vector2.ZERO
var title_label: Label
var share_btn: DButton

class Scene extends Control:
	var screen: PageScreen
	func _draw() -> void:
		var sc := size / PageArt.BASE
		var k: float = min(sc.x, sc.y)
		var off := (size - PageArt.BASE * k) / 2.0
		screen._draw_margins(self, off, k)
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
					if pid == "__gate":
						screen.travel_requested.emit()
					else:
						screen.open_project.emit(pid)
					return
			screen._tap(to_base(e.position))
		elif e is InputEventMouseMotion:
			screen._hover(to_base(e.position))

func _ready() -> void:
	place = Game.world.current_place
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
	title_label = UI.label(_title(), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	title_label.mouse_filter = Control.MOUSE_FILTER_STOP
	title_label.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed and _is_garden():
			rename_requested.emit("garden", ""))
	b.add_child(title_label)
	progress_label = UI.label("", "body", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	b.add_child(progress_label)
	hud.add_child(card)
	# One button, one thing: the picture goes to the phone's share sheet (or to the browser as a download).
	share_btn = DButton.make(Loc.t("page.share"), "secondary", Vector2(220, 84))
	share_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	share_btn.offset_left = -250
	share_btn.offset_right = -24
	share_btn.offset_top = 20
	share_btn.offset_bottom = 104
	share_btn.pressed.connect(share_garden)
	hud.add_child(share_btn)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 20)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bottom.offset_top = -136
	bottom.offset_bottom = -20
	bottom.offset_left = 24
	bottom.offset_right = -24
	msg = UI.label("", "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(msg)
	deco_btn = DButton.make(Loc.t("page.decorate"), "secondary", Vector2(250, 92))
	deco_btn.pressed.connect(_toggle_deco)
	bottom.add_child(deco_btn)
	prev_btn = DButton.make(Loc.t("page.prev_puzzle"), "secondary", Vector2(300, 92))
	prev_btn.pressed.connect(func(): previous_requested.emit())
	bottom.add_child(prev_btn)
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
	play_btn.text = Loc.t("page.next_puzzle")
	prev_btn.visible = not Game.dealer.history.is_empty() and not deco_mode
	title_label.text = _title()
	share_btn.visible = not deco_mode and ShareSheet.available()
	deco_btn.visible = not Game.world.owned_decorations.is_empty() and _is_garden()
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

var _redraw_acc := 0.0

func _process(dt: float) -> void:
	t += dt
	# The garden redraws about 30 times a second, and not at all while a card or the map is open on top.
	# (Redrawing the whole doodle scene every frame behind a modal made scrolling stutter on phones.)
	_redraw_acc += dt
	if UI.world_paused or _redraw_acc < 1.0 / UI.ambient_fps(UI.scene_fps):
		return
	_redraw_acc = 0.0
	if not UI.reduced_motion() or deco_mode:
		scene.queue_redraw()

func _node_state_badge(pid: String) -> String:
	var st := Game.world.project_state(pid)
	if st == "completed":
		return "done"
	if st == "locked":
		return "locked"
	return "ready" if Game.world.can_deliver(pid, Game.owned) else "open"

## Wide or tall screens leave bands beside the 1720x1080 picture. Fill them with more sky, meadow, wall or floor
## so the place seems to carry on instead of ending in a cream bar.
func _draw_margins(ci: CanvasItem, off: Vector2, k: float) -> void:
	var L := Lighting.current(Lighting.mode_setting())
	var outdoor := _is_garden() or _is_market()
	var horizon := off.y + (540.0 if outdoor else 660.0) * k
	var top_col: Color = Lighting.sky_color(L) if outdoor else Doodle.col("paper_dark")
	var bot_tok := "leaf" if _is_garden() else ("clay" if _is_market() else "wood")
	var rects: Array = []
	if off.x > 1.0:
		rects.append(Rect2(0, 0, off.x + 2.0, size.y))
		rects.append(Rect2(size.x - off.x - 2.0, 0, off.x + 2.0, size.y))
	if off.y > 1.0:
		rects.append(Rect2(0, 0, size.x, off.y + 2.0))
		rects.append(Rect2(0, size.y - off.y - 2.0, size.x, off.y + 2.0))
	for r in rects:
		var up := Rect2(r.position, Vector2(r.size.x, clampf(horizon - r.position.y, 0.0, r.size.y)))
		if up.size.y > 0.0:
			ci.draw_rect(up, top_col if outdoor else Doodle.col("paper_dark", 0.8))
		var dn := Rect2(Vector2(r.position.x, maxf(r.position.y, horizon)), Vector2(r.size.x, r.end.y - maxf(r.position.y, horizon)))
		if dn.size.y > 0.0:
			ci.draw_rect(dn, Doodle.col(bot_tok, 0.8 if outdoor else 0.5))
	if _is_garden() and off.x > 1.0:
		for i in 6:
			var gy := horizon + 40.0 + float(i) * 55.0 * k
			Doodle.line(ci, Vector2(10, gy), Vector2(off.x, gy + 6), Doodle.col("leaf_dark", 0.3), 4.0, float(i))
			Doodle.line(ci, Vector2(size.x - off.x, gy), Vector2(size.x - 10, gy + 6), Doodle.col("leaf_dark", 0.3), 4.0, float(i) + 9.0)

func _draw_world(ci: CanvasItem) -> void:
	_art().draw_scene(ci, reveal, t, UI.reduced_motion())
	var f := get_theme_default_font()
	# residents
	for rid in Game.content.pages[place].get("residents", []):
		var happy := false
		for pid in Game.content.residents[rid].reacts_to:
			if Game.world.completed.has(pid):
				happy = true
		if _is_garden():
			PageArt.draw_resident(ci, rid, PageArt.RESIDENT_POS[rid], t, UI.reduced_motion(), happy or rid == "pip")
		else:
			_art().draw_resident(ci, rid, _art().RESIDENT_POS[rid], t, UI.reduced_motion(), happy)
	# a visitor waiting for something (no deadline)
	var vis := Story.active_visitor(Game.content, Game.world, place) if (_is_garden() or _is_market()) else {}
	if not vis.is_empty():
		PageArt.draw_visitor(ci, vis, PageArt.VISITOR_POS if _is_garden() else MarketArt.VISITOR_POS, t, UI.reduced_motion())
	# decoration slots
	for z in (Game.content.zones.values() if _is_garden() else []):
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
	# decorations placed anywhere on the ground, back to front
	var order := Game.world.free_placed.keys() if _is_garden() else []
	order.sort_custom(func(a, b): return Game.world.free_placed[a].y < Game.world.free_placed[b].y)
	for did in order:
		var fp: Vector2 = Game.world.free_placed[did] * PageArt.BASE
		var fd: Dictionary = Game.content.decorations[did]
		var Ls := Lighting.current(Lighting.mode_setting())
		Doodle.fill(ci, Doodle.ellipse_pts(fp + Vector2(0, 52) + Ls.shadow * 0.5, 60 + absf(Ls.shadow.x) * 0.3, 16, 14), Doodle.col("ink", Ls.shadow_a), 2.0)
		ItemArt.draw(ci, fd.shape, fd.color, fp, 130, 3.0)
		if deco_mode and sel_deco == did:
			Doodle.stroke(ci, Doodle.ellipse_pts(fp, 80, 80, 18), true, Doodle.col("rose"), 6.0, 3.0)
	if deco_mode and sel_deco != "" and hover_free.y > 0.0:
		var hd: Dictionary = Game.content.decorations[sel_deco]
		ItemArt.draw(ci, hd.shape, hd.color, hover_free * PageArt.BASE, 130, 3.0, 0.5)
	# light of the hour over the whole garden (name cards and buttons stay readable)
	Lighting.draw_overlay(ci, Lighting.current(Lighting.mode_setting()), t, UI.reduced_motion())
	# node badges
	if not deco_mode:
		for pid in _place_projects():
			var node: String = Game.content.projects[pid].node
			var r: Rect2 = _nodes()[node]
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
	card_lines.clear()
	if capture:
		# The share card in src/ui/share/share_card.gd carries the name and the place, so the picture of the
		# garden itself is captured clean: no caption card burned into the image.
		return
	if deco_mode:
		return
	var f := get_theme_default_font()
	var cards: Array = []
	cards.append(_gate_card_entry(f, off, k))
	for pid in _place_projects():
		var proj: Dictionary = Game.content.projects[pid]
		var anchor := off + (_label_at()[proj.node] as Vector2) * k
		var st := Game.world.project_state(pid)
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
		cards.append(_card_entry(f, pid, anchor, Loc.t(proj.title_key), sub, tok, "pencil" if st == "locked" else "ink"))
	_place_cards(cards)
	for c in cards:
		_draw_card(ci, f, c)
		label_rects[c.key] = c.rect

const CARD_FS := 30
const CARD_SUB_FS := 24
const CARD_GAP := 8.0
## Top edge of the bottom button row, in screen space. A card must stay above it.
func _bottom_limit() -> float:
	return size.y - 136.0 - CARD_GAP

## Greedy word wrap to a pixel width. A single word wider than the width stays on its own line.
func _wrap(f: Font, text: String, fs: int, w: float) -> PackedStringArray:
	var lines := PackedStringArray()
	var cur := ""
	for word in text.split(" ", false):
		var trial: String = word if cur == "" else cur + " " + word
		if cur != "" and f.get_string_size(trial, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > w:
			lines.append(cur)
			cur = word
		else:
			cur = trial
	if cur != "":
		lines.append(cur)
	return lines

## A name card sized to its text, within the space the screen gives it: the title shrinks a little
## before it would overflow, and the sub line wraps instead of running past the card.
func _card_entry(f: Font, key: String, anchor: Vector2, title: String, sub: String, tok: String, sub_col: String) -> Dictionary:
	var max_w := maxf(220.0, minf(size.x * 0.4, size.x - 16.0))
	var fs := CARD_FS
	while fs > 20 and f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > max_w - 40.0:
		fs -= 2
	var sfs := CARD_SUB_FS
	var lines := _wrap(f, sub, sfs, max_w - 40.0)
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	for l in lines:
		tw = maxf(tw, f.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, sfs).x)
	var w := minf(tw + 40.0, max_w)
	var h := 56.0 + 28.0 * maxi(lines.size(), 1) + 8.0
	return {"key": key, "anchor": anchor, "title": title, "lines": lines, "tok": tok, "sub_col": sub_col,
		"fs": fs, "sfs": sfs, "rect": Rect2(anchor - Vector2(w / 2.0, 0), Vector2(w, h))}

func _fit_rect(r: Rect2) -> Rect2:
	r.position.x = clampf(r.position.x, 8.0, maxf(8.0, size.x - r.size.x - 8.0))
	r.position.y = clampf(r.position.y, 8.0, maxf(8.0, _bottom_limit() - r.size.y))
	return r

func _hits(r: Rect2, placed: Array) -> bool:
	for q in placed:
		if r.grow(CARD_GAP * 0.5).intersects(q):
			return true
	return false

var _place_sig := ""
var _place_pos: Dictionary = {}

## Keeps every card on the screen, above the bottom buttons, and off the other cards. A card that
## collides moves to the nearest free spot. The result is cached until the layout changes, so the
## search does not run every frame.
func _place_cards(cards: Array) -> void:
	var sig := str(size)
	for c in cards:
		sig += "|%s:%s" % [c.key, c.rect]
	if sig == _place_sig:
		for c in cards:
			c.rect = Rect2(_place_pos[c.key], (c.rect as Rect2).size)
		return
	var placed: Array = []
	var pos: Dictionary = {}
	for c in cards:
		var r := _fit_rect(c.rect)
		if _hits(r, placed):
			var best := r
			var best_d := INF
			var x0 := 8.0
			var x1 := maxf(8.0, size.x - r.size.x - 8.0)
			var y0 := 8.0
			var y1 := maxf(8.0, _bottom_limit() - r.size.y)
			var y := y0
			while y <= y1:
				var x := x0
				while x <= x1:
					var d := Vector2(x, y).distance_squared_to(r.position)
					if d < best_d:
						var t := Rect2(Vector2(x, y), r.size)
						if not _hits(t, placed):
							best = t
							best_d = d
					x += 12.0
				y += 12.0
			r = best
		c.rect = r
		placed.append(r)
		pos[c.key] = r.position
	_place_sig = sig
	_place_pos = pos

func _draw_card(ci: CanvasItem, f: Font, c: Dictionary) -> void:
	var rect: Rect2 = c.rect
	Doodle.fill(ci, Doodle.round_rect_pts(Rect2(rect.position + Vector2(0, 6), rect.size), 16), Doodle.col("ink", 0.14), 3.0)
	Doodle.shape(ci, Doodle.round_rect_pts(rect, 16), c.tok, 4.0, 3.5)
	ci.draw_string(f, rect.position + Vector2(0, 38), c.title, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, c.fs, Doodle.col("ink"))
	var y := 74.0
	for l in c.lines:
		ci.draw_string(f, rect.position + Vector2(0, y), l, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, c.sfs, Doodle.col(c.sub_col))
		y += 28.0
	card_lines[c.key] = {"title": c.title, "fs": c.fs, "lines": c.lines, "sfs": c.sfs}

## A small name card under the gate / door so it reads as something to tap.
func _gate_card_entry(f: Font, off: Vector2, k: float) -> Dictionary:
	var title := Loc.t("page.gate") if (_is_garden() or _is_market()) else Loc.t("page.door")
	return _card_entry(f, "__gate", off + _gate_label() * k, title, Loc.t("page.gate_sub"), "card", "pencil")

func _hover(p: Vector2) -> void:
	if not deco_mode:
		return
	hover_free = Vector2.ZERO
	if sel_deco != "" and _slot_at(p) == "":
		var np := p / PageArt.BASE
		if np.y >= WorldState.FREE_Y_MIN:
			hover_free = np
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
			if sel_deco != "":
				var res0 := Game.world.place_free(sel_deco, p / PageArt.BASE)
				if res0.ok:
					Sfx.play("place")
					Game.track("decoration_placed", {"decoration_id": sel_deco, "page_id": PAGE, "free": true})
					Game.note_deco_placed()
					Game.save_now()
					sel_deco = ""
					msg.text = Loc.t("page.placed")
				else:
					Sfx.play("invalid")
					msg.text = Loc.t("page.free_tip")
				_rebuild_deco_bar()
				return
			for did in Game.world.free_placed:
				if (Game.world.free_placed[did] * PageArt.BASE).distance_to(p) < 80.0:
					sel_deco = did
					msg.text = Loc.t("page.free_tip")
					_rebuild_deco_bar()
					return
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
			Game.note_deco_placed()
			Game.save_now()
			sel_deco = ""
			msg.text = Loc.t("page.placed")
			_rebuild_deco_bar()
		else:
			Sfx.play("invalid")
			msg.text = Loc.t("reject.deco_" + res.reason)
		return
	if _gate().grow(20).has_point(p):
		travel_requested.emit()
		return
	var vis := Story.active_visitor(Game.content, Game.world, place) if (_is_garden() or _is_market()) else {}
	if not vis.is_empty() and (PageArt.VISITOR_POS if _is_garden() else MarketArt.VISITOR_POS).distance_to(p) < 100.0:
		open_visitor.emit(vis.id)
		return
	for rid in _res_pos():
		if _res_pos()[rid].distance_to(p) < 80.0:
			open_resident.emit(rid)
			return
	for pid in _place_projects():
		var node: String = Game.content.projects[pid].node
		if (_nodes()[node] as Rect2).has_point(p):
			open_project.emit(pid)
			return

## Renders just the garden (no buttons or cards) with a caption, and returns it as an Image. Used by the Share button.
func capture_garden() -> Image:
	capture = true
	hud.visible = false
	scene.queue_redraw()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var full := get_viewport().get_texture().get_image()
	var vr := scene.get_global_rect()
	var out: Image = full
	if full != null and not full.is_empty():
		var rx := float(full.get_width()) / get_viewport_rect().size.x
		var ry := float(full.get_height()) / get_viewport_rect().size.y
		var rect := Rect2i(int(vr.position.x * rx), int(vr.position.y * ry), int(vr.size.x * rx), int(vr.size.y * ry))
		rect = rect.intersection(Rect2i(0, 0, full.get_width(), full.get_height()))
		out = full.get_region(rect)
	capture = false
	hud.visible = true
	scene.queue_redraw()
	return out

signal shared(error: String)
func share_garden() -> void:
	if sharing:
		return
	sharing = true
	var img: Image = await capture_share_card()
	var err := ShareSheet.share_image(img, _title())
	Game.track("garden_shared", {"ok": err == "", "web": OS.has_feature("web")})
	shared.emit(err)
	msg.text = Loc.t("share.done") if err == "" else Loc.t(err)
	sharing = false

## The picture that leaves the game: portrait, the garden, the game's name and the words App Store.
func capture_share_card() -> Image:
	var garden_img: Image = await capture_garden()
	var vp := SubViewport.new()
	vp.size = ShareCard.SIZE
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var card := ShareCard.new()
	card.size = Vector2(ShareCard.SIZE)
	if garden_img != null and not garden_img.is_empty():
		card.garden = ImageTexture.create_from_image(garden_img)
	card.title_en = Loc.t("game.name_en")
	card.title_ar = Loc.t("game.name_ar")
	card.store_line = Loc.t("share.store_line")
	card.listing = Loc.t("share.listing")
	card.font_main = Loc.font_main
	card.font_ar = Loc.font_ar
	vp.add_child(card)
	add_child(vp)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	return img
