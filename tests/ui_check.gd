extends SceneTree
## Scripted UI check: boots the real app at a given window size, walks every screen, and fails
## when a control that cannot be scrolled sits outside the visible rect, or when a dialog's
## navigation button leaves its card open. Saves a PNG per step.
##   SHOT_W=1440 SHOT_H=664 LANG_CODE=ar OUT=/tmp/uicheck/wide \
##     xvfb-run -a godot --rendering-driver opengl3 --resolution 1440x664 --path . --script tests/ui_check.gd

var main
var passes := 0
var fails := 0
var out_dir := "/tmp/uicheck"
var win := Vector2i(1440, 810)
var to_win := Vector2.ONE   # canvas units -> window pixels

func check(cond: bool, msg: String) -> void:
	if cond:
		passes += 1
		print("PASS  ", msg)
	else:
		fails += 1
		print("FAIL  ", msg)

func _env_int(k: String, d: int) -> int:
	var v := OS.get_environment(k)
	return int(v) if v != "" else d

func shot(n: String, frames: int = 12) -> void:
	for i in frames:
		await process_frame
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(out_dir)
	img.save_png(out_dir + "/" + n + ".png")
	print("SHOT  ", n, "  canvas=", root.get_visible_rect().size, "  png=", img.get_size())

func rect_of(c: Control) -> Rect2:
	return c.get_global_rect() if is_instance_valid(c) else Rect2()

func _initialize() -> void:
	win = Vector2i(_env_int("SHOT_W", 1440), _env_int("SHOT_H", 810))
	out_dir = "/tmp/uicheck" + OS.get_environment("OUT")
	var lang := OS.get_environment("LANG_CODE")
	if lang == "":
		lang = "en"
	root.size = win
	DisplayServer.window_set_size(win)
	root.content_scale_size = Vector2i(1440, _env_int("BASE_H", 810))   # BASE_H emulates a shorter design canvas
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH if OS.get_environment("ASPECT") == "keep_width" else Window.CONTENT_SCALE_ASPECT_EXPAND
	await process_frame          # autoloads are ready after one frame, so a locale set now sticks
	root.get_node("Loc").set_locale(lang)
	var scene: PackedScene = load("res://src/app/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	await process_frame
	root.size = win
	DisplayServer.window_set_size(win)
	for i in 4:
		await process_frame
	var vr: Vector2 = root.get_visible_rect().size
	to_win = Vector2(win) / vr
	print("UI    window=", DisplayServer.window_get_size(), " lang=", lang, " canvas=", vr, " aspect=", snappedf(vr.x / vr.y, 0.01))
	await shot("00_boot")
	var Game = root.get_node("Game")
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label:
			ov.queue_free()
	Game.set_flag("tut_welcome")
	# a satchel with things in it: the widest rows are what push the side cards around
	Game.inventory.add("seed_packet", 4)
	Game.inventory.add("twig_bundle", 2)
	Game.inventory.add("paper_scraps", 1)
	Game.inventory.add("plank_stack", 1)
	await process_frame

	# ---------- every screen fits ----------
	var job_id := ""
	var jobs: Array = Game.content.job_order.get("merge_board", [])
	if not jobs.is_empty():
		job_id = jobs[0]
	var screens := [["01_atlas", "page", {}], ["02_workbench", "workbench", {}], ["03_collection", "collection", {}],
		["04_puzzle", "puzzle", {"level_id": "garden_001"}], ["05_job", "job", {"level_id": job_id}]]
	for s in screens:
		if s[1] == "job" and job_id == "":
			continue
		main.go(s[1], s[2])
		await shot(s[0])
		check_fits(s[0])
		if s[1] == "page":
			check_cards(s[0])
		if OS.get_environment("DEBUG") == "1" and s[1] == "workbench":
			_dump(main.current, 0)
			quit(0)
	# overlays that live on top of a screen
	main.go("page")
	await process_frame
	main.open_settings()
	await shot("06_settings")
	check_fits("06_settings")
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label:
			ov.queue_free()
	await process_frame
	main.open_map()
	await shot("07_map")
	check_fits("07_map")
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label:
			ov.queue_free()
	await process_frame

	# ---------- dialogs with a navigation button ----------
	main.go("page")
	await process_frame
	main.open_project("garden_path_project")
	await shot("08_quest_dialog")
	check_fits("08_quest_dialog")
	await press_in_modal("nav.workbench", "quest dialog: workbench button opens the workbench")
	await shot("09_after_workbench_press")

	await clear_overlay()
	main.go("page")
	await process_frame
	main.open_project("garden_path_project")
	await process_frame
	await press_in_modal("ui.close", "quest dialog: close button closes the card")
	await shot("10_after_close_press")

	# the visitor card, when one is waiting
	var vis: Dictionary = {}
	var order: Array = Game.content.visitor_order
	for vid in order:
		var v: Dictionary = Game.content.visitors[vid]
		if str(v.get("place", "quiet_garden")) == Game.world.current_place:
			vis = v
			break
	if not vis.is_empty():
		await clear_overlay()
		main.open_visitor(vis.id)
		await shot("11_visitor_dialog")
		check_fits("11_visitor_dialog")
		await press_in_modal("nav.workbench", "visitor card: workbench button opens the workbench")
		await shot("12_after_visitor_press")
	else:
		print("SKIP  no visitor waiting")

	# the garden with several jobs restored and a decoration owned: the state a store screenshot uses
	await clear_overlay()
	var order_ids: Array = Game.content.pages[Game.world.current_place].projects
	var herbs := "herb_patch_project"
	for pid in Game.content.project_order:
		if pid == herbs:
			break
		if order_ids.has(pid):
			Game.world.completed[pid] = true
	for did in Game.content.decorations.keys():
		Game.world.owned_decorations[did] = true
		break
	main.go("page")
	await process_frame
	await shot("13_garden_restored", 20)
	check_fits("13_garden_restored")
	check_cards("13_garden_restored")

	# ---------- To board: a burst of presses on one row must leave the workbench usable ----------
	await clear_overlay()
	Game.merge.board.fill("")
	Game.inventory.items.clear()
	Game.inventory.add("paper_scraps", 1)
	Game.inventory.add("rake", 1)
	Game.inventory.add("seed_packet", 6)
	main.go("workbench", {})
	await shot("14_workbench_satchel", 4)
	var wb = main.current
	var owned_before: int = _owned_total(Game)
	var row = _find_button(wb.satchel_box, "wb.bring")
	check(row != null, "workbench: the satchel offers a To board row")
	if row != null:
		# the row a tap lands on is freed only after the frame ends, never from inside its own press
		var survived := [false]
		row.pressed.connect(func(): survived[0] = is_instance_valid(row) and row.is_inside_tree(), CONNECT_ONE_SHOT)
		row.pressed.emit()
		check(survived[0], "workbench: the tapped satchel row survives its own press")
		await process_frame
		await process_frame
		# a burst on the same spot, faster than the board redraws
		for k in 4:
			var next_row = _find_button(wb.satchel_box, "wb.bring")
			if next_row == null:
				break
			_click(next_row)
			await process_frame
		check(_owned_total(Game) == owned_before, "workbench: a burst of To board presses loses nothing (%d owned, was %d)" % [_owned_total(Game), owned_before])
		var on_board: int = Game.merge.board.filter(func(x): return x != "").size()
		check(on_board > 0, "workbench: the burst put %d item(s) on the board" % on_board)
		# and the screen still works: one more press moves one more item
		var again = _find_button(wb.satchel_box, "wb.bring")
		check(again != null, "workbench: To board is still offered after the burst")
		if again != null:
			var before: int = Game.merge.board.filter(func(x): return x != "").size()
			_click(again)
			await process_frame
			check(Game.merge.board.filter(func(x): return x != "").size() == before + 1, "workbench: the workbench still responds after the burst")
	if Game.content.has_method("tier"):
		check(Game.content.tier(Game.content.item("rake")) == 1, "workbench: a rake on the board draws one pip, not an error every frame")
	else:
		check(false, "workbench: content exposes the tier rule the board draws pips from")
	await shot("15_workbench_after_burst", 6)
	check_fits("15_workbench_after_burst")

	print("UI CHECK: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 else 0)

# ---------- helpers ----------
## A control that is not inside a scroll area must sit fully inside the visible canvas.
func check_fits(label: String) -> void:
	var vr: Rect2 = root.get_visible_rect()
	var found: Array = []
	_scan(main, vr, found, false)
	var bad: Array = _leaf_offenders(found)
	if bad.is_empty():
		check(true, label + ": everything visible fits the screen")
	else:
		for b in bad:
			print("      overflow ", b)
		check(false, label + ": %d control(s) outside the visible rect: %s" % [bad.size(), bad[0]])

## Only the deepest offenders: a container that is too tall is just reporting its children.
func _leaf_offenders(found: Array) -> Array:
	var out: Array = []
	for i in found.size():
		var c: Control = found[i][0]
		var covered := false
		for j in found.size():
			if i != j and c.is_ancestor_of(found[j][0]):
				covered = true
				break
		if not covered:
			out.append(found[i][1])
	return out

func _scan(n: Node, vr: Rect2, bad: Array, in_scroll: bool) -> void:
	if n is Control and not (n as Control).visible:
		return
	if n == main.toast_label:
		return   # hidden until a toast fires, then positioned by show_toast()
	var scrolling: bool = in_scroll or n is ScrollContainer
	if n is Control and not in_scroll:
		var c := n as Control
		var g := c.get_global_rect()
		if g.size.x > 0.5 and g.size.y > 0.5 and not (c is ColorRect):
			if g.end.y > vr.end.y + 1.0 or g.end.x > vr.end.x + 1.0 or g.position.y < -1.0 or g.position.x < -1.0:
				bad.append([c, "%s '%s' path=%s pos=%s size=%s" % [c.get_class(), _desc(c), c.get_path(), g.position.round(), g.size.round()]])
	for ch in n.get_children():
		_scan(ch, vr, bad, scrolling)

func _dump(n: Node, depth: int) -> void:
	if n is Control:
		var c := n as Control
		var g := c.get_global_rect()
		print("DUMP ", "  ".repeat(depth), c.get_class(), " '", _desc(c), "' pos=", g.position.round(), " size=", g.size.round(), " min=", c.get_combined_minimum_size().round(), " vflags=", c.size_flags_vertical)
	for ch in n.get_children():
		_dump(ch, depth + 1)

func _desc(c: Control) -> String:
	if "text" in c and c.get("text") != null:
		return str(c.get("text")).substr(0, 24)
	if "kind" in c and c.get("kind") != null:
		return "button"
	return c.name

func clear_overlay() -> void:
	for c in main.overlay.get_children():
		if c is Control and c != main.toast_label:
			c.queue_free()
	await process_frame
	await process_frame

func _modal() -> Control:
	var last: Control = null
	for c in main.overlay.get_children():
		if c is Control and c != main.toast_label and not c.is_queued_for_deletion():
			last = c
	return last

func _all(n: Node) -> Array:
	var out: Array = []
	for ch in n.get_children():
		out.append(ch)
		out.append_array(_all(ch))
	return out

## Every item the player owns, on the board or in the satchel. A To board press must only move one from one to the other.
func _owned_total(g) -> int:
	var n := 0
	for b in g.merge.board:
		if b != "":
			n += 1
	for id in g.inventory.items.keys():
		n += g.inventory.count(id)
	return n

func _find_button(n: Node, text_key: String) -> Node:
	var want: String = root.get_node("Loc").t(text_key)
	for ch in _all(n):
		if ch is Control and ch.get("kind") != null and ch.get("text") == want:
			return ch
	return null

func _click(b: Control) -> void:
	var c: Vector2 = b.get_global_rect().get_center() * to_win
	for pressed in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = pressed
		e.position = c
		e.global_position = c
		root.push_input(e)

## Presses a button inside the open card, then checks the card is gone and the screen changed.
func press_in_modal(text_key: String, msg: String) -> void:
	var m := _modal()
	if m == null:
		check(false, msg + " (no card was open)")
		return
	var b := _find_button(m, text_key)
	if b == null:
		check(false, msg + " (no such button in the card)")
		return
	_click(b)
	for i in 8:
		await process_frame
	var left := 0
	for c in main.overlay.get_children():
		if c is Control and c != main.toast_label and not c.is_queued_for_deletion():
			left += 1
	var want_screen: String = "workbench" if text_key == "nav.workbench" else main.current_name
	check(left == 0, msg + " -> card closed (%d card(s) left on screen)" % left)
	if text_key == "nav.workbench":
		check(main.current_name == "workbench", msg + " -> workbench is the current screen (%s)" % main.current_name)
	else:
		check(main.current_name == want_screen, msg + " -> screen kept (%s)" % main.current_name)

## Name cards on the place screen: every line of text must be narrower than its card, the card must
## sit inside the screen, clear of the bottom buttons, and off the other cards. check_fits cannot see
## this, because a card is drawn on a canvas, not a Control, and text can overrun its own rect.
func check_cards(label: String) -> void:
	var pg: Control = main.current
	if pg == null or not ("label_rects" in pg):
		check(false, label + ": no place screen to check")
		return
	var f: Font = pg.get_theme_default_font()
	var vr: Rect2 = root.get_visible_rect()
	var rects: Dictionary = pg.label_rects
	var lines: Dictionary = pg.card_lines
	var bad: Array = []
	# the bottom button row: any visible button of the place screen
	var limit: float = pg.size.y - 136.0
	for key in rects.keys():
		var r: Rect2 = rects[key]
		if not vr.grow(0.5).encloses(Rect2(pg.global_position + r.position, r.size)):
			bad.append("%s card is outside the screen %s" % [key, r])
		if r.end.y > limit + 0.5:
			bad.append("%s card runs under the bottom buttons (ends %d, buttons start %d)" % [key, int(r.end.y), int(limit)])
		var info: Dictionary = lines.get(key, {})
		var widest := 0.0
		widest = maxf(widest, f.get_string_size(str(info.get("title", "")), HORIZONTAL_ALIGNMENT_LEFT, -1, int(info.get("fs", 30))).x)
		for l in info.get("lines", []):
			widest = maxf(widest, f.get_string_size(str(l), HORIZONTAL_ALIGNMENT_LEFT, -1, int(info.get("sfs", 24))).x)
		if widest > r.size.x - 20.0:
			bad.append("%s card text is %d wide in a %d wide card" % [key, int(widest), int(r.size.x)])
		for other in rects.keys():
			if str(other) > str(key) and r.intersects(rects[other]):
				bad.append("%s card overlaps %s card" % [key, other])
	for b in bad:
		print("      card ", b)
	check(bad.is_empty() and rects.size() > 0, label + ": %d name card(s), text inside, clear of the buttons and each other%s" % [rects.size(), "" if bad.is_empty() else " (" + str(bad[0]) + ")"])
