class_name JobScreen
extends Control
## Shared chrome for garden-job puzzles (watering paths, tool repair, pattern planting).
## A job board is a Control with: setup(level, content), undo(), restart(), can_undo(), hint() -> Dictionary,
## status() -> String, signals changed, rejected(reason), completed(steps, stamps).

signal exit_requested
signal finished(level_id: String, result: Dictionary)

var level_id := ""
var level: Dictionary
var board: Control
var status_label: Label
var msg_label: Label
var undo_btn: DButton
var hint_btn: DButton
var frustration := Frustration.new()
var stats := {"hints": 0, "undos": 0, "restarts": 0, "rejects": 0}
var done := false
var t_start := 0.0

func setup(id: String) -> void:
	level_id = id
	level = Game.content.jobs[id]

static func make_board(type: String) -> Control:
	match type:
		"water_path":
			return WaterBoard.new()
		"tool_repair":
			return ToolBoard.new()
		"pattern_plant":
			return PlantBoard.new()
		"route_connect":
			return RouteBoard.new()
		"spot_find":
			return SpotBoard.new()
		"memory_sequence":
			return ChimeBoard.new()
		"nonogram":
			return NonoBoard.new()
		"word_garden":
			return WordBoard.new()
		"merge_board":
			return MergeBoard.new()
		"vine_trail":
			return VineBoard.new()
		"seed_rows":
			return SeedBoard.new()
		"shelf_order":
			return ShelfBoard.new()
		"torn_page":
			return TornBoard.new()
		"fair_scales":
			return ScalesBoard.new()
		"exact_change":
			return ChangeBoard.new()
	return null

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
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
	back.pressed.connect(func(): exit_requested.emit())
	top.add_child(back)
	var n: int = Game.content.job_order[level.type].find(level_id) + 1
	var title := UI.label(Loc.t("puzzle.endless_title") if level.get("generated", false) else Loc.t("job.%s.title" % level.type, {"n": n}), "title")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	status_label = UI.label("", "body")
	status_label.custom_minimum_size = Vector2(460, 0)
	top.add_child(status_label)
	var rs := DButton.make(Loc.t("ui.restart"), "secondary", Vector2(220, 84))
	rs.pressed.connect(_restart)
	top.add_child(rs)
	board = make_board(level.type)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(board)
	var bottom := HBoxContainer.new()
	bottom.layout_direction = Control.LAYOUT_DIRECTION_LTR
	bottom.custom_minimum_size = Vector2(0, 104)
	bottom.add_theme_constant_override("separation", 20)
	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 24)
	bm.add_theme_constant_override("margin_right", 24)
	bm.add_theme_constant_override("margin_bottom", 10)
	bm.add_child(bottom)
	root.add_child(bm)
	msg_label = UI.label("", "body", "pencil", HORIZONTAL_ALIGNMENT_RIGHT if Loc.locale == "ar" else HORIZONTAL_ALIGNMENT_LEFT)
	msg_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(msg_label)
	hint_btn = DButton.make(Loc.t("puzzle.hint"), "secondary", Vector2(220, 84))
	hint_btn.pressed.connect(_hint)
	bottom.add_child(hint_btn)
	undo_btn = DButton.make(Loc.t("puzzle.undo"), "secondary", Vector2(220, 84))
	undo_btn.pressed.connect(_undo)
	bottom.add_child(undo_btn)
	board.changed.connect(_on_changed)
	board.rejected.connect(_on_rejected)
	board.completed.connect(_on_completed)
	await get_tree().process_frame
	t_start = Time.get_ticks_msec() / 1000.0
	board.setup(level, Game.content)
	Game.track("puzzle_started", {"level_id": level_id})
	_refresh()
	msg_label.text = Loc.t(level.get("hint_key", "hint.generic"))

func _process(dt: float) -> void:
	if done:
		return
	frustration.tick(dt)
	var want := frustration.offer_hint()
	if hint_btn and hint_btn.glow != want:
		hint_btn.glow = want

func _refresh() -> void:
	status_label.text = board.status()
	undo_btn.disabled = not board.can_undo()

func _on_changed() -> void:
	frustration.on_success()
	_refresh()
	msg_label.text = ""

func _on_rejected(reason: String) -> void:
	frustration.on_rejected()
	stats.rejects += 1
	msg_label.text = Loc.t("reject." + reason)

func _on_completed(steps: int, stamps: int) -> void:
	if done:
		return
	done = true
	_refresh()
	Game.dealer.note_frustration(maxf(frustration.score, stats.undos * 0.12 + stats.restarts * 0.25 + stats.rejects * 0.08))
	Game.track("puzzle_summary", {"level_id": level_id, "seconds": int(Time.get_ticks_msec() / 1000.0 - t_start), "moves": steps,
		"hints": stats.hints, "undos": stats.undos, "restarts": stats.restarts, "rejects": stats.rejects, "frustration": snappedf(frustration.score, 0.01)})
	var result := Game.finish_job(level_id, steps, stamps, stats)
	await get_tree().create_timer(0.9 if not UI.reduced_motion() else 0.05).timeout
	Sfx.play("complete")
	finished.emit(level_id, result)

func _undo() -> void:
	board.undo()
	frustration.on_undo()
	stats.undos += 1
	Game.track("puzzle_undo_used", {"level_id": level_id})
	_refresh()

func _restart() -> void:
	board.restart()
	frustration.on_restart()
	stats.restarts += 1
	Game.track("puzzle_restarted", {"level_id": level_id})
	_refresh()
	msg_label.text = Loc.t(level.get("hint_key", "hint.generic"))

func _hint() -> void:
	var tier := frustration.hint_tier()
	var h: Dictionary = board.hint(tier)
	stats.hints += 1
	Game.track("puzzle_hint_used", {"level_id": level_id, "hint_type": "specific" if tier == 1 else "gentle", "frustration": snappedf(frustration.score, 0.01)})
	frustration.on_hint_taken()
	msg_label.text = Loc.t(h.get("key", "puzzle.no_hint"), h.get("args", {}))
