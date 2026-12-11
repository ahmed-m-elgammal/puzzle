extends Control
## AppBootstrap + Navigation: starts services, owns the screen stack, rail and overlays. Holds no game rules.

## A card (dialog) resolves by tag, not by listening for one button: Continue, Rename and the Android back gesture can
## all close it, and whichever one did has to let the flow that is waiting on it carry on.
signal _card_done(tag: int)
var _card_seq := 0

var rail: VBoxContainer
var holder: Control
var overlay: Control
var current: Control
var current_name := ""
var toast_label: Label
var shell_row: Control
var _snapshot: TextureRect
var ink_label: Label
var sticker_label: Label
var tab_buttons: Dictionary = {}
var bubble: PipBubble
var _backgrounded := false

func _ready() -> void:
	Game.boot()
	Game.start_pack_check()
	Game.start_purchases()
	Game.achievement_unlocked.connect(_on_achievement)
	Game.achievements_backfilled.connect(func(n: int): show_toast("toast.achievements_backfilled", {"n": n}))
	Notify.opened.connect(func(a: Dictionary): _route_nudge(a))
	_apply_layout_direction()
	RenderingServer.set_default_clear_color(Doodle.col("paper"))
	apply_safe_area()
	get_viewport().size_changed.connect(apply_safe_area)
	Game.toast.connect(show_toast)
	# Connected once, here. _build_shell runs again on a language change, and reconnecting this signal there printed
	# a "signal already connected" error every time the player switched language.
	Game.inventory_changed.connect(_update_counters)
	Loc.locale_changed.connect(_apply_layout_direction)
	_build_shell()
	add_child(SplashOverlay.new())
	if Game.save_notice == "corrupt_recovered":
		show_toast("toast.save_recovered")
	elif Game.save_notice == "corrupt_reset":
		show_toast("toast.save_reset")
	if not Game.flag("tut_welcome"):
		_welcome()
	else:
		go("page")
	var pending_nudge := Notify.take_pending()
	if not pending_nudge.is_empty():
		_route_nudge.call_deferred(pending_nudge)

func _input(e: InputEvent) -> void:
	if e is InputEventMouseButton or e is InputEventScreenTouch or e is InputEventKey or e is InputEventScreenDrag:
		UI.last_input_ms = Time.get_ticks_msec()

## Battery: when the app goes to the background, save, mute and drop to a trickle of frames; undo all of it on return.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			if not _backgrounded:
				_backgrounded = true
				Game.on_pause()
				AudioServer.set_bus_mute(0, true)
				Engine.max_fps = 5
		NOTIFICATION_APPLICATION_FOCUS_IN, NOTIFICATION_APPLICATION_RESUMED, NOTIFICATION_WM_WINDOW_FOCUS_IN:
			if _backgrounded:
				_backgrounded = false
				Game.on_return()
				AudioServer.set_bus_mute(0, false)
				Engine.max_fps = 0
				UI.last_input_ms = Time.get_ticks_msec()
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_on_back()

func _apply_layout_direction() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL if Loc.is_rtl() else Control.LAYOUT_DIRECTION_LTR
	theme = Loc.ui_theme

func _build_shell() -> void:
	for c in get_children():
		if c is SplashOverlay:
			continue
		c.queue_free()
	current = null      # the screen was one of those children
	var bg := ColorRect.new()
	bg.color = Doodle.col("paper")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)
	shell_row = row
	_snapshot = null
	var rail_panel := DPanel.new("paper_dark", 14)
	rail_panel.custom_minimum_size = Vector2(230, 0)
	row.add_child(rail_panel)
	rail = rail_panel.body()
	rail.add_theme_constant_override("separation", 14)
	ink_label = UI.label("", "body", "ink")
	sticker_label = UI.label("", "body", "ink")
	rail.add_child(ink_label)
	rail.add_child(sticker_label)
	rail.add_child(UI.spacer(Vector2(0, 8), false))
	for tab in [["page", "nav.atlas", "leaf"], ["workbench", "nav.workbench", "stool"], ["collection", "nav.collection", "scroll"]]:
		var b := DButton.make(Loc.t(tab[1]), "secondary", Vector2(200, 92))
		b.pressed.connect(func(): go(tab[0]))
		rail.add_child(b)
		tab_buttons[tab[0]] = b
	rail.add_child(UI.spacer())
	var sb := DButton.make(Loc.t("settings.title"), "secondary", Vector2(200, 84))
	sb.pressed.connect(open_settings)
	rail.add_child(sb)
	holder = Control.new()
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	row.add_child(holder)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	toast_label = UI.label("", "body", "card")
	toast_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	toast_label.position = Vector2(size.x / 2 - 300, size.y - 220)
	toast_label.modulate.a = 0.0
	toast_label.add_theme_color_override("font_color", Doodle.col("card"))
	toast_label.add_theme_stylebox_override("normal", _toast_style())
	overlay.add_child(toast_label)
	_update_counters()

func _toast_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Doodle.col("ink", 0.92)
	s.set_corner_radius_all(18)
	s.content_margin_left = 24
	s.content_margin_right = 24
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s

func _update_counters() -> void:
	if ink_label:
		ink_label.text = Loc.t("hud.ink", {"n": Game.inventory.ink})
		sticker_label.text = Loc.t("hud.stickers", {"n": Game.inventory.stickers})
		var unread := Story.unread_letters(Game.content, Game.world).size()
		if tab_buttons.has("collection"):
			tab_buttons["collection"].text = Loc.t("nav.collection") + (" *" if unread > 0 else "")
			tab_buttons["collection"].queue_redraw()

## Phones with notches or rounded corners: keep the UI inside DisplayServer's safe area (native builds only;
## the web build leaves this to the browser, which letterboxes inside its own safe area).
func apply_safe_area() -> void:
	if OS.has_feature("web"):
		return
	var sa := DisplayServer.get_display_safe_area()
	var win := DisplayServer.window_get_size()
	var scr := DisplayServer.screen_get_size()
	# Insets only make sense when the window fills the screen (phones and tablets). A desktop window does not.
	if win.x <= 0 or win.y <= 0 or sa.size.x <= 0 or absi(win.x - scr.x) > 2 or absi(win.y - scr.y) > 2:
		offset_left = 0.0
		offset_top = 0.0
		offset_right = 0.0
		offset_bottom = 0.0
		return
	var vp := get_viewport().get_visible_rect().size
	var kx := vp.x / float(win.x)
	var ky := vp.y / float(win.y)
	offset_left = float(sa.position.x) * kx
	offset_top = float(sa.position.y) * ky
	offset_right = -float(win.x - sa.end.x) * kx
	offset_bottom = -float(win.y - sa.end.y) * ky

## One line at a time. Two achievements can land in the same frame (a clean first endless sort unlocks two), and two
## tweens on one label fight, so the second would never be read: the queue shows each in turn instead.
var _toast_queue: Array = []
var _toast_busy := false

## Achievements queue behind each other; everything else is urgent and goes to the front, because a rejected order
## or a save failure must never wait behind a minute of achievement toasts. Only the in-flight toast is not cut off.
func show_toast(key: String, args: Dictionary = {}) -> void:
	if key.begins_with("toast.achievement"):
		_toast_queue.append({"key": key, "args": args})
	else:
		_toast_queue = _toast_queue.filter(func(t: Dictionary): return not str(t.key).begins_with("toast.achievement"))
		_toast_queue.push_front({"key": key, "args": args})
	if not _toast_busy:
		_run_toasts()

func _run_toasts() -> void:
	_toast_busy = true
	while not _toast_queue.is_empty():
		var item: Dictionary = _toast_queue.pop_front()
		toast_label.text = Loc.t(str(item.key), item.args)
		toast_label.size = Vector2(600, 0)
		toast_label.position = Vector2((size.x - 600) / 2, size.y - 210)
		toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toast_label.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(toast_label, "modulate:a", 1.0, UI.dur("fade"))
		tw.tween_interval(2.2)
		tw.tween_property(toast_label, "modulate:a", 0.0, 0.4)
		await tw.finished
	_toast_busy = false

# ---------- the Android back gesture ----------
## Back is the first thing a player tries on a phone, and nothing used to handle it, so Godot quit the app outright.
## Now it closes what is on top, steps out of a puzzle or job (keeping the puzzle), and only asks before quitting.
func _on_back() -> void:
	if _dismiss_top():
		return
	if current_name == "puzzle" or current_name == "job":
		_leave_play()
	elif current_name != "" and current_name != "page":
		go("page")
	elif current_name == "page":
		_confirm_exit()

## Closes the topmost thing over the game: a card, Settings, the map, a speech bubble. False when nothing was open.
func _dismiss_top() -> bool:
	if not is_instance_valid(overlay):
		return false
	var kids := overlay.get_children()
	for i in range(kids.size() - 1, -1, -1):
		var c := kids[i]
		if c == toast_label or not (c is Control) or not c.visible or c.is_queued_for_deletion():
			continue
		if bool(c.get_meta("no_back", false)):
			return true      # this card refuses back: swallow the gesture rather than leave a blank screen behind it
		if c is PipBubble:
			close_bubble()
		else:
			_close(c)
		return true
	return false

func _leave_play() -> void:
	if current is PuzzleScreen:
		var ps := current as PuzzleScreen
		Game.save_puzzle(ps.level_id, ps.rt)
	go("page")

## The last back press, from the garden itself: ask, so a stray gesture does not end the session.
func _confirm_exit() -> void:
	var p := DPanel.new("card", 30)
	var b := p.body()
	b.custom_minimum_size = Vector2(760, 0)
	b.add_child(UI.label(Loc.t("quit.title"), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var l := UI.label(Loc.t("quit.body"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var stay := DButton.make(Loc.t("ui.cancel"), "secondary", Vector2(260, 84))
	var leave := DButton.make(Loc.t("quit.leave"), "primary", Vector2(280, 84))
	row.add_child(stay)
	row.add_child(UI.spacer())
	row.add_child(leave)
	b.add_child(row)
	var m := _modal(p)
	stay.pressed.connect(func(): _close(m))
	leave.pressed.connect(func():
		Game.on_pause()
		get_tree().quit())

func go(screen: String, args: Dictionary = {}) -> void:
	# A language change rebuilds the shell, which frees the screen that was on it: the old reference must not be
	# touched again, or going back to the same screen raises "previously freed instance" on the reparent.
	if is_instance_valid(current):
		if current.get_parent() != null:
			holder.remove_child(current)
		current.queue_free()
	current = null
	close_bubble()
	current_name = screen
	var fullscreen := screen == "puzzle" or screen == "job"
	rail.get_parent().get_parent().visible = not fullscreen
	# The achievements view is part of the collection, so the rail keeps Collection lit while it is open.
	var rail_key := "collection" if screen == "achievements" else screen
	for k in tab_buttons:
		tab_buttons[k].kind = "primary" if k == rail_key else "secondary"
		tab_buttons[k].queue_redraw()
	match screen:
		"page":
			var s := PageScreen.new()
			s.open_project.connect(open_project)
			s.open_resident.connect(open_resident)
			s.open_visitor.connect(open_visitor)
			s.travel_requested.connect(open_map)
			s.play_requested.connect(_play_next)
			s.previous_requested.connect(_play_previous)
			s.workbench_requested.connect(func(): go("workbench"))
			s.rename_requested.connect(func(kind, id): _rename(kind, id))
			current = s
		"workbench":
			var s := WorkbenchScreen.new()
			s.deliver_requested.connect(deliver)
			current = s
		"collection":
			var cs := CollectionScreen.new()
			cs.letter_requested.connect(func(lt): await open_letter(lt); go("collection"))
			cs.view_chosen.connect(func(id: String): go(id))
			current = cs
		"achievements":
			var achs := AchievementsScreen.new()
			achs.view_chosen.connect(func(id: String): go(id))
			current = achs
		"puzzle":
			var s := PuzzleScreen.new()
			s.setup(args.level_id)
			s.exit_requested.connect(func(): go("page"))
			s.finished.connect(_on_puzzle_finished)
			current = s
		"job":
			var s := JobScreen.new()
			s.setup(args.level_id)
			s.exit_requested.connect(func(): go("page"))
			s.finished.connect(_on_puzzle_finished)
			current = s
	holder.add_child(current)
	_update_counters()
	current.modulate.a = 0.0
	create_tween().tween_property(current, "modulate:a", 1.0, UI.dur("fade"))
	if screen == "page" and args.has("celebrate"):
		(current as PageScreen).celebrate(args.celebrate)

func start_level(id: String) -> void:
	go("job" if Game.is_job(id) else "puzzle", {"level_id": id})

func _play_next() -> void:
	start_level(Game.deal_next())

func _play_previous() -> void:
	var id := Game.previous_puzzle()
	if id != "":
		start_level(id)

# ---------- overlays ----------
func _modal(child: Control) -> Control:
	var m := Control.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0.17, 0.16, 0.2, 0.5)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sc := DragScroll.new()
	sc.add_child(child)
	cc.add_child(sc)
	m.add_child(cc)
	overlay.add_child(m)
	_card_seq += 1
	m.set_meta("card_tag", _card_seq)
	_fit_modal.call_deferred(sc, child, m)
	child.scale = Vector2(0.9, 0.9) if not UI.reduced_motion() else Vector2.ONE
	child.pivot_offset = child.size / 2
	create_tween().tween_property(child, "scale", Vector2.ONE, UI.dur("snap")).set_trans(Tween.TRANS_BACK)
	return m

## Keeps a modal inside the visible screen: the card scrolls (finger drag, wheel) when it is taller than the window.
func _fit_modal(sc: DragScroll, child: Control, m: Control) -> void:
	if not is_instance_valid(sc) or not is_instance_valid(child) or not is_instance_valid(m):
		return
	var vis: float = get_viewport_rect().size.y
	sc.custom_minimum_size.x = child.get_combined_minimum_size().x + 6.0
	sc.fit(child, vis - 24.0)

func _close(m: Control) -> void:
	if not is_instance_valid(m):
		return
	var tag := int(m.get_meta("card_tag", -1))
	m.set_meta("card_tag", -1)
	m.queue_free()
	if tag >= 0:
		_card_done.emit(tag)

## Waits until this card is closed, whichever button or gesture closed it. A card with no tag resolves at once.
func _await_card(m: Control) -> void:
	var tag := int(m.get_meta("card_tag", -1)) if is_instance_valid(m) else -1
	if tag < 0:
		return
	while true:
		var done: int = await _card_done
		if done == tag:
			return

func open_settings() -> void:
	var s := SettingsOverlay.new()
	overlay.add_child(s)
	s.closed.connect(func(): s.queue_free())
	s.language_changed.connect(func():
		s.queue_free()
		var prev := current_name
		_build_shell()
		go(prev if prev != "puzzle" else "page"))

func close_bubble() -> void:
	if is_instance_valid(bubble):
		bubble.queue_free()
	bubble = null

func say(key: String, args: Dictionary = {}) -> void:
	close_bubble()
	bubble = PipBubble.new()
	bubble.key = key
	bubble.args = args
	bubble.position = Vector2(30, size.y - 230)
	bubble.dismissed.connect(close_bubble)
	overlay.add_child(bubble)

func _welcome() -> void:
	rail.get_parent().get_parent().visible = false
	var p := DPanel.new("card", 36)
	var b := p.body()
	b.custom_minimum_size = Vector2(900, 0)
	var title := UI.label(Loc.t("game.title"), "huge", "ink")
	b.add_child(title)
	var l := UI.label(Loc.t("dialog.pip.welcome"), "body", "ink")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(l)
	var art := Control.new()
	art.custom_minimum_size = Vector2(0, 160)
	art.draw.connect(func():
		PipBubble.draw_pip(art, Vector2(art.size.x / 2, 90), 120.0, Time.get_ticks_msec() / 1000.0))
	var tm := Timer.new()
	tm.wait_time = 0.05
	tm.autostart = true
	tm.timeout.connect(art.queue_redraw)
	art.add_child(tm)
	b.add_child(art)
	var row := HBoxContainer.new()
	var skip := DButton.make(Loc.t("ui.skip"), "secondary", Vector2(240, 88))
	var go_btn := DButton.make(Loc.t("ui.start"), "primary", Vector2(320, 88))
	row.add_child(skip)
	row.add_child(UI.spacer())
	row.add_child(go_btn)
	b.add_child(row)
	var m := _modal(p)
	m.set_meta("no_back", true)      # closing this one would leave a screen with no rail and no game behind it
	var begin := func():
		_close(m)
		Game.set_flag("tut_welcome")
		start_level("garden_001")
	skip.pressed.connect(begin)
	go_btn.pressed.connect(begin)

## One soft toast per unlock. The Collection list is still the source of truth; this only says "well done" once.
func _on_achievement(id: String) -> void:
	var d: Dictionary = Game.meta.by_id.get(id, {})
	show_toast("toast.achievement", {"name": Loc.t(str(d.get("name_key", "ach." + id + ".name")))})
	Platform.mirror_unlock(str(d.get("gc_id", "")))

## The permission ask, on a small card right after the first restored project: the one moment it means something.
## Asked once per install: "Not now" sets asked_at and the card never comes back.
func _ask_nudges_once() -> void:
	if not Notify.available():
		return
	# Once per install, on the next project the player restores, whatever their save already holds. Keying this to
	# "exactly one project completed" meant every save past its first project was never asked at all.
	if str(Game.notify_state.get("permission", "unknown")) != "unknown" or int(Game.notify_state.get("asked_at", 0)) != 0:
		return
	var p := DPanel.new("card", 28)
	var b := p.body()
	b.custom_minimum_size = Vector2(780, 0)
	var t := UI.label(Loc.t("nudge.ask_title"), "title", "leaf_dark")
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(t)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var no := DButton.make(Loc.t("nudge.ask_no"), "secondary", Vector2(280, 84))
	var yes := DButton.make(Loc.t("nudge.ask_yes"), "primary", Vector2(320, 84))
	row.add_child(no)
	row.add_child(UI.spacer())
	row.add_child(yes)
	b.add_child(row)
	var m := _modal(p)
	no.pressed.connect(func():
		Game.notify_state["asked_at"] = int(Time.get_unix_time_from_system())
		Game.save_now()
		_close(m))
	yes.pressed.connect(func():
		_close(m)
		Notify.request())

## The one rating ask: the first spot the player restores, once per install. Only reachable from a delivery that
## succeeded, so a failed puzzle never brings it up, and the flag is set as the card is shown, so "Not now" is final.
func _ask_for_rating_once() -> void:
	if Game.flag("rating_asked") or not ReviewCard.available():
		return
	if Game.world.completed.size() != 1:
		return
	Game.set_flag("rating_asked")
	# The card is built before the modal exists, so the two answers reach it through a box rather than a
	# captured local: a GDScript lambda captures a local by value, and this one would capture null.
	var box := [null]
	var rate := func():
		_close(box[0])
		ReviewCard.open_store()
	var later := func():
		_close(box[0])
	box[0] = _modal(ReviewCard.make(rate, later))

## A tapped nudge only ever moves the player to a place (or a letter) that still exists. Otherwise: the page, quietly.
func _route_nudge(action: Dictionary) -> void:
	if action.is_empty():
		return
	if str(action.get("action", "")) == "letter":
		var lid := str(action.get("id", ""))
		for lt in Game.content.letters:
			if str(lt.id) == lid and not Game.world.letters_read.has(lid):
				go("collection")
				await open_letter(lt)
				go("collection")
				return
	var place := str(action.get("place", ""))
	if place != "" and Game.world.place_open(place):
		Game.world.current_place = place
		Game.save_now()
	go("page")

func _on_puzzle_finished(level_id: String, result: Dictionary) -> void:
	# The beat before the card, so the last move lands. It lives here rather than in the puzzle screen because Main
	# outlives that screen: tapping Back during the wait used to throw the results card away with the screen.
	var wait := float(result.get("card_delay", 0.0))
	if wait > 0.0 and not UI.reduced_motion():
		await get_tree().create_timer(wait).timeout
	Sfx.play("complete")
	var p := DPanel.new("card", 34)
	var b := p.body()
	b.custom_minimum_size = Vector2(880, 0)
	b.add_child(UI.label(Loc.t("results.title"), "title", "leaf_dark"))
	var stars := Control.new()
	stars.custom_minimum_size = Vector2(0, 110)
	stars.draw.connect(func():
		for k in 3:
			var c := Vector2(stars.size.x / 2 - 110 + k * 110, 55)
			Doodle.shape(stars, Doodle.star_pts(c, 44.0), "sun" if k < result.stamps else "", float(k), 4.0, "ink" if k < result.stamps else "pencil"))
	b.add_child(stars)
	var rr := HBoxContainer.new()
	rr.alignment = BoxContainer.ALIGNMENT_CENTER
	rr.add_theme_constant_override("separation", 30)
	var any_item := false
	for g in result.granted:
		var col := HBoxContainer.new()
		if g.type == "item":
			any_item = true
			var ic := ItemIcon.new().setup(g.id)
			ic.custom_minimum_size = Vector2(80, 80)
			col.add_child(ic)
			col.add_child(UI.label("x%d  %s" % [g.amount, UI.item_name(g.id)], "small"))
		elif g.type == "ink":
			col.add_child(UI.label(Loc.t("results.ink", {"n": g.amount}), "body"))
		elif g.type == "stickers":
			col.add_child(UI.label(Loc.t("results.stickers", {"n": g.amount}), "body"))
		elif g.type == "decoration":
			var dic := ItemIcon.new().setup(g.id, true)
			dic.custom_minimum_size = Vector2(80, 80)
			col.add_child(dic)
			col.add_child(UI.label(Loc.t("toast.deco_unlocked", {"name": Loc.t(Game.content.decorations[g.id].name_key)}), "small"))
		elif g.type == "keepsake" or g.type == "outfit":
			var kd: Dictionary = Game.content.keepsakes.get(g.id, {}) if g.type == "keepsake" else Game.content.outfits.get(g.id, {})
			var kic := ItemIcon.new()
			kic.shape = kd.get("shape", "heart")
			kic.color_token = kd.get("color", "rose")
			kic.custom_minimum_size = Vector2(80, 80)
			col.add_child(kic)
			col.add_child(UI.label(Loc.t("toast.keepsake_new" if g.type == "keepsake" else "toast.outfit_new", {"name": Loc.t(kd.get("name_key", ""))}), "small"))
		rr.add_child(col)
	if result.granted.is_empty():
		rr.add_child(UI.label(Loc.t("results.no_new"), "body", "pencil"))
	b.add_child(rr)
	if Game.content.levels.get(level_id, {}).get("generated", false):
		if int(result.get("score", 0)) > 0:
			b.add_child(UI.label(Loc.t("lb.run", {"n": int(result.score)}), "small", "leaf_dark"))
		if Platform.best_score() > 0:
			b.add_child(UI.label(Loc.t("lb.best", {"n": Platform.best_score()}), "small", "pencil"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var m := _modal(p)
	var replay := DButton.make(Loc.t("results.replay"), "secondary", Vector2(260, 88))
	replay.pressed.connect(func(): _close(m); start_level(level_id))
	row.add_child(replay)
	row.add_child(UI.spacer())
	var steer_wb := any_item and not Game.flag("tut_merge")
	var wbb := DButton.make(Loc.t("nav.workbench"), "primary" if steer_wb else "secondary", Vector2(260, 88))
	wbb.pressed.connect(func(): _close(m); go("workbench"); if steer_wb: say("tut.workbench"))
	row.add_child(wbb)
	var cont := DButton.make(Loc.t("page.next_puzzle"), "primary" if not steer_wb else "secondary", Vector2(260, 88))
	cont.pressed.connect(func(): _close(m); _play_next())
	row.add_child(cont)
	b.add_child(row)
	if steer_wb:
		var l := UI.label(Loc.t("tut.after_first"), "small", "pencil")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_child(l)

func open_project(pid: String) -> void:
	var proj: Dictionary = Game.content.projects[pid]
	var st := Game.world.project_state(pid)
	var p := DPanel.new("card", 32)
	var b := p.body()
	b.custom_minimum_size = Vector2(860, 0)
	b.add_child(UI.label(Loc.t(proj.title_key), "title", "leaf_dark"))
	var d := UI.label(Loc.t(proj.desc_key), "body", "ink")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(d)
	var m: Control
	if st == "locked":
		var names := []
		for pre in proj.prerequisites:
			if not Game.world.completed.has(pre):
				names.append(Loc.t(Game.content.projects[pre].title_key))
		var l := UI.label(Loc.t("order.locked", {"name": ", ".join(names)}), "body", "invalid")
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_child(l)
	elif st == "completed":
		b.add_child(UI.label(Loc.t("order.restored"), "body", "leaf_dark"))
	else:
		for r in Game.world.requirement_status(pid, Game.owned):
			var row := HBoxContainer.new()
			var ic := ItemIcon.new().setup(r.item_id)
			ic.custom_minimum_size = Vector2(80, 80)
			row.add_child(ic)
			var col := VBoxContainer.new()
			col.add_child(UI.label("%s   %d / %d" % [UI.item_name(r.item_id), r.have, r.need], "body", "ink" if r.have >= r.need else "invalid", HORIZONTAL_ALIGNMENT_LEFT))
			col.add_child(UI.label(WorkbenchScreen.source_text(r.item_id), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
			row.add_child(col)
			b.add_child(row)
	var row := HBoxContainer.new()
	var close := DButton.make(Loc.t("ui.close"), "secondary", Vector2(240, 88))
	row.add_child(close)
	row.add_child(UI.spacer())
	var delivering := st == "available" and Game.world.can_deliver(pid, Game.owned)
	var action: DButton = null
	if st == "available":
		action = DButton.make(Loc.t("order.deliver") if delivering else Loc.t("nav.workbench"), "primary", Vector2(320, 88))
		row.add_child(action)
	b.add_child(row)
	# Wire the buttons only once the card exists: a lambda captures its locals by value, so a handler
	# connected before `m` was assigned would capture null, close nothing and leave the card (and its
	# full-screen input blocker) on top of the screen it just opened.
	m = _modal(p)
	close.pressed.connect(func(): _close(m))
	if action:
		if delivering:
			action.pressed.connect(func(): _close(m); deliver(pid))
		else:
			action.pressed.connect(func(): _close(m); go("workbench"))

## The hand-drawn map: pick a place to travel to. Full screen, over everything.
func open_map() -> void:
	var m := MapScreen.new()
	overlay.add_child(m)
	m.closed.connect(func(): m.queue_free())
	m.chosen.connect(func(id: String):
		m.queue_free()
		if id != Game.world.current_place:
			Game.world.current_place = id
			Game.track("place_visited", {"place_id": id})
			Game.meta_event("place_visited", {"place": id, "night": Lighting.current(str(Game.settings.get("time_of_day", "auto"))).name == "night"})
			Game.save_now()
			go("page")
			show_toast("toast.arrived", {"name": Game.garden_title() if id == "quiet_garden" else Loc.t(Game.content.pages[id].name_key)}))

func deliver(pid: String) -> void:
	Game.world.current_place = Game.content.projects[pid].page_id
	var res := Game.deliver(pid)
	if not res.ok:
		show_toast("reject.order_" + res.reason)
		return
	Game.set_flag("tut_deliver")
	go("page", {"celebrate": pid})
	await get_tree().create_timer(UI.dur("restore", 0.9) + 0.4).timeout
	var proj: Dictionary = Game.content.projects[pid]
	await _dialog(proj.resident, proj.reaction_key)
	for g in res.granted:
		if g.type == "decoration":
			show_toast("toast.deco_unlocked", {"name": Loc.t(Game.content.decorations[g.id].name_key)})
	var pg: String = proj.page_id
	for other in Game.content.page_order:
		if Game.content.pages[other].get("unlock_after", "") == pid and Game.world.place_open(other):
			show_toast("toast.place_open", {"name": Loc.t(Game.content.pages[other].name_key)})
	if Game.world.is_page_complete(pg) and pg == "quiet_garden":
		Game.track("page_completed", {"page_id": pg})
		_page_complete()
	elif Game.world.is_page_complete(pg):
		Game.track("page_completed", {"page_id": pg})
		show_toast("toast.place_done", {"name": Loc.t(Game.content.pages[pg].name_key)})
	elif pid == "garden_path_project":
		say("tut.next_puzzle")
	await _show_new_letter()
	_ask_nudges_once()
	_ask_for_rating_once()

func open_resident(rid: String) -> void:
	_dialog(rid, Story.talk_key(Game.content, Game.world, rid))
	Game.meta_event("resident_talked", {"resident": rid})
	Game.save_now()

## A letter or memory on paper. Marks it read.
func open_letter(lt: Dictionary) -> void:
	Game.mark_letter_read(lt.id)
	var from: String = lt.from
	var who: String = Loc.t(Game.content.visitors[from.substr(8)].name_key) if from.begins_with("visitor:") else Game.resident_name(from)
	var p := DPanel.new("card", 34)
	var b := p.body()
	b.custom_minimum_size = Vector2(860, 0)
	b.add_child(UI.label(Loc.t(lt.title_key), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var body := UI.label(Loc.t(lt.body_key), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(body)
	b.add_child(UI.label("- " + Loc.t("letter.from", {"name": who}), "small", "pencil", HORIZONTAL_ALIGNMENT_RIGHT))
	var ok := DButton.make(Loc.t("letter.close"), "primary", Vector2(280, 84))
	b.add_child(ok)
	var m := _modal(p)
	ok.pressed.connect(func(): _close(m); _update_counters())
	await _await_card(m)

## Shows the oldest unread letter, if any (used after something unlocks one).
func _show_new_letter() -> void:
	var unread := Story.unread_letters(Game.content, Game.world)
	if unread.is_empty():
		return
	show_toast("letter.new")
	await open_letter(unread[0])

## A visitor waiting in the garden. No deadline: close and come back whenever.
func open_visitor(vid: String) -> void:
	var v: Dictionary = Game.content.visitors[vid]
	var p := DPanel.new("card", 32)
	var b := p.body()
	b.custom_minimum_size = Vector2(860, 0)
	b.add_child(UI.label(Loc.t(v.name_key), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var ask := UI.label(Loc.t(v.ask_key), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(ask)
	var have: int = Game.owned(v.wants.item_id)
	var need: int = int(v.wants.amount)
	var row0 := HBoxContainer.new()
	var ic := ItemIcon.new().setup(v.wants.item_id)
	ic.custom_minimum_size = Vector2(80, 80)
	row0.add_child(ic)
	row0.add_child(UI.label("%s   %s" % [UI.item_name(v.wants.item_id), Loc.t("visitor.have", {"have": have, "need": need})], "body", "ink" if have >= need else "pencil", HORIZONTAL_ALIGNMENT_LEFT))
	b.add_child(row0)
	if have < need:
		b.add_child(UI.label(Loc.t("visitor.no_rush"), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var later := DButton.make(Loc.t("visitor.later"), "secondary", Vector2(260, 84))
	row.add_child(later)
	row.add_child(UI.spacer())
	var giving := have >= need
	var action := DButton.make(Loc.t("visitor.give") if giving else Loc.t("nav.workbench"), "primary", Vector2(300, 84))
	row.add_child(action)
	b.add_child(row)
	# Wired after the card exists, for the same reason as the project card above.
	var m: Control = _modal(p)
	later.pressed.connect(func(): _close(m))
	if giving:
		action.pressed.connect(func():
			_close(m)
			_give_visitor(vid))
	else:
		action.pressed.connect(func(): _close(m); go("workbench"))

func _give_visitor(vid: String) -> void:
	var res := Game.give_visitor(vid)
	if not res.ok:
		show_toast("visitor.no_rush")
		return
	var v: Dictionary = Game.content.visitors[vid]
	_update_counters()
	if current is PageScreen:
		(current as PageScreen).refresh()
	Sfx.play("complete")
	await _dialog_text(Loc.t(v.name_key), Loc.t(v.thanks_key))
	for g in res.granted:
		if g.type == "decoration":
			show_toast("toast.deco_unlocked", {"name": Loc.t(Game.content.decorations[g.id].name_key)})
	await _show_new_letter()

func _dialog_text(title: String, text: String) -> void:
	var p := DPanel.new("card", 30)
	var b := p.body()
	b.custom_minimum_size = Vector2(840, 0)
	b.add_child(UI.label(title, "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var l := UI.label(text, "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(l)
	var ok := DButton.make(Loc.t("ui.continue"), "primary", Vector2(280, 84))
	b.add_child(ok)
	var m := _modal(p)
	ok.pressed.connect(func(): _close(m))
	await _await_card(m)

func _dialog(rid: String, key: String) -> void:
	var p := DPanel.new("card", 30)
	var b := p.body()
	b.custom_minimum_size = Vector2(840, 0)
	b.add_child(UI.label(Game.resident_name(rid), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var l := UI.label(Loc.t(key), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var ren := DButton.make(Loc.t("rename.button"), "secondary", Vector2(280, 84))
	var ok := DButton.make(Loc.t("ui.continue"), "primary", Vector2(280, 84))
	row.add_child(ren)
	row.add_child(ok)
	b.add_child(row)
	var m := _modal(p)
	ok.pressed.connect(func(): _close(m))
	ren.pressed.connect(func():
		# Renaming is a detour, not a dismissal: the delivery waiting on this card must not carry on underneath the
		# rename box, so this card hands its own resolution to the rename card and continues when that one closes.
		var tag := int(m.get_meta("card_tag", -1))
		m.set_meta("card_tag", -1)
		_close(m)
		await _rename("resident", rid)
		if tag >= 0:
			_card_done.emit(tag))
	await _await_card(m)

## Name the garden or a resident. Empty text goes back to the default name. Nothing else changes.
func _rename(kind: String, id: String) -> void:
	var p := DPanel.new("card", 30)
	var b := p.body()
	b.custom_minimum_size = Vector2(840, 0)
	b.add_child(UI.label(Loc.t("rename.title_garden") if kind == "garden" else Loc.t("rename.title_resident"), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var le := LineEdit.new()
	le.max_length = WorldState.NAME_MAX
	le.text = Game.garden_title() if kind == "garden" and Game.world.garden_name != "" else (Game.resident_name(id) if kind == "resident" else "")
	le.placeholder_text = Loc.t("rename.hint")
	le.custom_minimum_size = Vector2(0, 90)
	le.add_theme_font_size_override("font_size", 40)
	b.add_child(le)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var cancel := DButton.make(Loc.t("ui.cancel"), "secondary", Vector2(280, 84))
	var save := DButton.make(Loc.t("rename.save"), "primary", Vector2(280, 84))
	row.add_child(cancel)
	row.add_child(save)
	b.add_child(row)
	var m := _modal(p)
	cancel.pressed.connect(func(): _close(m))
	var commit := func():
		if kind == "garden":
			if Game.world.set_garden_name(le.text) != "":
				Game.meta_event("named", {"kind": "garden"})
		elif Game.world.set_resident_name(id, le.text) != "":
			Game.meta_event("named", {"kind": "resident"})
		Game.save_now()
		Sfx.play("place")
		_close(m)
		if current is PageScreen:
			current.refresh()
	save.pressed.connect(commit)
	le.text_submitted.connect(func(_t): commit.call())
	le.grab_focus()
	await _await_card(m)

func _page_complete() -> void:
	var p := DPanel.new("card", 36)
	var b := p.body()
	b.custom_minimum_size = Vector2(920, 0)
	b.add_child(UI.label(Loc.t("complete.title"), "title", "leaf_dark"))
	var art := Control.new()
	art.custom_minimum_size = Vector2(0, 230)
	art.draw.connect(func():
		ItemArt.draw(art, "garden_basket" if false else "basket", "wood", Vector2(art.size.x / 2, 115), 190, 3.0)
		for i in 6:
			Doodle.shape(art, Doodle.star_pts(Vector2(art.size.x / 2 + (i - 2.5) * 130, 40 + (i % 2) * 150), 22.0), "sun", float(i), 3.0))
	b.add_child(art)
	var l := UI.label(Loc.t("complete.body"), "body", "ink")
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(l)
	var next := UI.label(Loc.t("complete.next_page"), "small", "pencil")
	b.add_child(next)
	var ok := DButton.make(Loc.t("ui.continue"), "primary", Vector2(300, 88))
	b.add_child(ok)
	var m := _modal(p)
	Sfx.play("complete")
	ok.pressed.connect(func(): _close(m))

func _process(_dt: float) -> void:
	# While a card, Settings or the map is open: stop the garden animating behind it and show a still picture of it
	# instead. Drawing the whole doodle scene every frame under a modal made scrolling stutter on phones.
	var open_count := 0
	for c in overlay.get_children():
		if c != toast_label and c is Control and c.visible and not c.is_queued_for_deletion():
			open_count += 1
	var want: bool = UI.pause_enabled and open_count > 0
	UI.world_paused = want
	if want and not is_instance_valid(_snapshot) and is_instance_valid(shell_row):
		_freeze_world()
	elif not want and is_instance_valid(_snapshot):
		_thaw_world()

func _freeze_world() -> void:
	var img := get_viewport().get_texture().get_image()   # the last drawn frame, before the modal appeared
	if img == null or img.is_empty():
		return
	_snapshot = TextureRect.new()
	_snapshot.texture = ImageTexture.create_from_image(img)
	_snapshot.set_anchors_preset(Control.PRESET_FULL_RECT)
	_snapshot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_snapshot.stretch_mode = TextureRect.STRETCH_SCALE
	_snapshot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_snapshot)
	move_child(_snapshot, overlay.get_index())
	shell_row.visible = false

func _thaw_world() -> void:
	if is_instance_valid(_snapshot):
		_snapshot.queue_free()
	_snapshot = null
	if is_instance_valid(shell_row):
		shell_row.visible = true
