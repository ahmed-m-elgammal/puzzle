class_name PuzzleScreen
extends Control
## Puzzle screen: top bar, board, assist buttons. Results are shown by Main via signal.

signal exit_requested
signal finished(level_id: String, result: Dictionary)

var level_id := ""
var rt: PuzzleRuntime
var board: PuzzleBoard
var moves_label: Label
var title_label: Label
var msg_label: Label
var undo_btn: DButton
var hint_btn: DButton
var frustration := Frustration.new()
var t_start := 0.0
var stats := {"hints": 0, "undos": 0, "restarts": 0, "rejects": 0}
var done := false

func setup(id: String) -> void:
	level_id = id
	rt = Game.start_puzzle(id)

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	# top bar
	var top := HBoxContainer.new()
	top.custom_minimum_size = Vector2(0, 100)
	top.add_theme_constant_override("separation", 20)
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 24)
	m.add_theme_constant_override("margin_right", 24)
	m.add_theme_constant_override("margin_top", 8)
	m.add_child(top)
	root.add_child(m)
	var back := DButton.make(Loc.t("ui.back"), "secondary", Vector2(200, 84))
	back.pressed.connect(func(): Game.save_puzzle(level_id, rt); exit_requested.emit())
	top.add_child(back)
	var _lvl: Dictionary = Game.content.levels[level_id]
	title_label = UI.label(Loc.t("puzzle.endless_title") if _lvl.get("generated", false) else Loc.t("puzzle.level_title", {"n": Game.content.level_order[_lvl.page_id].find(level_id) + 1}), "title")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title_label)
	moves_label = UI.label("", "body")
	moves_label.custom_minimum_size = Vector2(460, 0)
	top.add_child(moves_label)
	var pause := DButton.make(Loc.t("ui.restart"), "secondary", Vector2(220, 84))
	pause.pressed.connect(_restart)
	top.add_child(pause)
	# board
	board = PuzzleBoard.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(board)
	# bottom bar
	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 104)
	bottom.add_theme_constant_override("separation", 20)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 24)
	bm.add_theme_constant_override("margin_right", 24)
	bm.add_theme_constant_override("margin_bottom", 10)
	bm.add_child(bottom)
	root.add_child(bm)
	msg_label = UI.label("", "body", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	msg_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(msg_label)
	hint_btn = DButton.make(Loc.t("puzzle.hint"), "secondary", Vector2(220, 84))
	hint_btn.pressed.connect(_hint)
	bottom.add_child(hint_btn)
	undo_btn = DButton.make(Loc.t("puzzle.undo"), "secondary", Vector2(220, 84))
	undo_btn.pressed.connect(_undo)
	bottom.add_child(undo_btn)
	board.moved.connect(_on_moved)
	board.rejected.connect(_on_rejected)
	board.select_changed.connect(func(o): _refresh_msg(o))
	await get_tree().process_frame
	t_start = Time.get_ticks_msec() / 1000.0
	board.setup(rt, Game.content)
	_refresh()
	_refresh_msg("")
	if not Game.flag("tut_sort") and level_id == "garden_001":
		msg_label.text = Loc.t("tut.sort")

func _process(dt: float) -> void:
	if done or rt == null:
		return
	frustration.tick(dt)
	var want := frustration.offer_hint()
	if hint_btn and hint_btn.glow != want:
		hint_btn.glow = want

func _refresh() -> void:
	var st: Dictionary = rt.level.get("stamps", {})
	moves_label.text = Loc.t("puzzle.moves", {"n": rt.moves, "goal": st.get("two", 0)})
	undo_btn.disabled = not rt.can_undo()

func _refresh_msg(o: String) -> void:
	if o != "":
		msg_label.text = Loc.t("puzzle.selected", {"name": UI.item_name(rt.objects[o])})
	else:
		msg_label.text = Loc.t(rt.level.get("hint_key", "hint.generic")) if rt.moves == 0 else ""

func _on_moved(res: Dictionary) -> void:
	frustration.on_success()
	_refresh()
	_refresh_msg("")
	if not res.revealed.is_empty():
		msg_label.text = Loc.t("puzzle.revealed")
	if not res.unlocked.is_empty():
		Sfx.play("discover")
		msg_label.text = Loc.t("puzzle.unlocked", {"name": Loc.t(rt.containers[res.unlocked[0]].label_key)})
	Game.save_puzzle(level_id, rt)
	if res.completed_now and not done:
		done = true
		Game.set_flag("tut_sort")
		Game.dealer.note_frustration(maxf(frustration.score, stats.undos * 0.12 + stats.restarts * 0.25 + stats.rejects * 0.08))
		Game.track("puzzle_summary", {"level_id": level_id, "seconds": int(Time.get_ticks_msec() / 1000.0 - t_start), "moves": rt.moves,
			"hints": stats.hints, "undos": stats.undos, "restarts": stats.restarts, "rejects": stats.rejects, "frustration": snappedf(frustration.score, 0.01)})
		var result := Game.finish_puzzle(level_id, rt, stats)
		await get_tree().create_timer(0.5 if not UI.reduced_motion() else 0.05).timeout
		Sfx.play("complete")
		finished.emit(level_id, result)

func _on_rejected(reason: String) -> void:
	if reason != "":
		frustration.on_rejected()
		stats.rejects += 1
	if reason != "":
		msg_label.text = Loc.t("reject." + reason)
	_refresh()

func _undo() -> void:
	board.do_undo()
	frustration.on_undo()
	stats.undos += 1
	Game.track("puzzle_undo_used", {"level_id": level_id})
	_refresh()
	Game.save_puzzle(level_id, rt)

func _restart() -> void:
	board.do_restart()
	frustration.on_restart()
	stats.restarts += 1
	Game.track("puzzle_restarted", {"level_id": level_id})
	_refresh()
	Game.puzzle_in_progress = {}
	Game.save_now()
	_refresh_msg("")

func _hint() -> void:
	var tier := frustration.hint_tier()
	var h := board.show_hint()
	stats.hints += 1
	Game.track("puzzle_hint_used", {"level_id": level_id, "hint_type": "specific" if tier == 1 else "gentle", "frustration": snappedf(frustration.score, 0.01)})
	frustration.on_hint_taken()
	if h.is_empty():
		msg_label.text = Loc.t("puzzle.no_hint")
		return
	var to_name := Loc.t("puzzle.tray") if h.to == "@tray" else Loc.t(rt.containers[h.to].label_key)
	if tier == 1:
		msg_label.text = Loc.t("puzzle.hint_text", {"item": UI.item_name(rt.objects[h.obj]), "to": to_name})
	else:
		# gentle: name the drawer only and hide the object highlight
		board.hint_obj = ""
		msg_label.text = Loc.t("puzzle.hint_gentle", {"to": to_name})
		board.queue_redraw()
