class_name AchievementsScreen
extends Control
## Achievements as moments that happened in this garden, grouped by where they happened.
## Earned ones carry a pressed stamp and their name in ink; the rest are an empty ring and a
## pencil name, with progress as dots for small targets and a quiet "6 / 16" for big ones.
## Groups come from each definition's own event, so data/achievements.json is unchanged.

signal view_chosen(id: String)

const MARGIN := 28
const GROUP_KEYS := ["garden", "playing", "people", "letters", "workbench", "touch"]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, MARGIN)
	add_child(m)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	m.add_child(sc)
	# Room on the right for the scroll bar, so no column of text runs under it.
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 20)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pad)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 24)
	pad.add_child(v)
	var head := ViewHeader.new().setup(
		[{"id": "collection", "text": Loc.t("nav.collection")}, {"id": "achievements", "text": Loc.t("ach.title")}],
		"achievements", Loc.t("ach.count", {"done": Game.meta.unlocked_count(), "total": Game.meta.total()}))
	head.chosen.connect(func(id: String): view_chosen.emit(id))
	v.add_child(head)
	# Two columns of group cards: the same rhythm as a spread in the garden journal.
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 24)
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(cols)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for c in [left, right]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 24)
		cols.add_child(c)
	var groups := _groups()
	var col := 0
	for g in groups:
		if (g.rows as Array).is_empty():
			continue
		(left if col % 2 == 0 else right).add_child(_group_card(g))
		col += 1
	left.add_child(UI.spacer())
	right.add_child(UI.spacer())
	v.add_child(UI.spacer(Vector2(0, 28), false))

## Grouped by where the moment happened, from each definition's own event field.
func _groups() -> Array:
	var by := {}
	for k in GROUP_KEYS:
		by[k] = []
	for d in Game.meta.defs:
		(by[_group_of(d.get("event", ""))] as Array).append(d)
	var out := []
	for k in GROUP_KEYS:
		out.append({"key": k, "rows": by[k]})
	return out

func _group_of(event: Variant) -> String:
	var ev := ""
	if event is Array:
		ev = str((event as Array)[0]) if not (event as Array).is_empty() else ""
	else:
		ev = str(event)
	match ev:
		"commission_completed", "place_visited":
			return "garden"
		"puzzle_completed":
			return "playing"
		"visitor_helped", "resident_talked":
			return "people"
		"letter_read":
			return "letters"
		"merge", "rewards_granted":
			return "workbench"
		_:
			return "touch"

func _group_card(g: Dictionary) -> DPanel:
	var rows: Array = g.rows
	var p := DPanel.new("card", 24)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := p.body()
	var earned := 0
	for d in rows:
		if Game.meta.is_unlocked(str(d.get("id", ""))):
			earned += 1
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	var t := UI.label(Loc.t("ach.group." + str(g.key)), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	head.add_child(UI.label("%d / %d" % [earned, rows.size()], "small", "pencil", HORIZONTAL_ALIGNMENT_RIGHT))
	b.add_child(head)
	for d in rows:
		b.add_child(_row(d))
	return p

func _row(d: Dictionary) -> Control:
	var id := str(d.get("id", ""))
	var on := Game.meta.is_unlocked(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(AchievementStamp.new().setup(on, float(abs(id.hash()) % 31)))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	var nm := UI.label(Loc.t(str(d.get("name_key", ""))), "small", "ink" if on else "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(nm)
	var ds := UI.label(_desc_for(d, on), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(ds)
	row.add_child(col)
	var target := Game.meta.target(id)
	if not on and target > 1:
		var prog := Game.meta.progress(id)
		if target <= 5:
			var dots := ProgressDots.new().setup(prog, target, float(abs(id.hash()) % 17))
			dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(dots)
		else:
			var pl := UI.label(Loc.t("ach.progress", {"n": prog, "total": target}), "small", "pencil", HORIZONTAL_ALIGNMENT_RIGHT)
			pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(pl)
	return row

## A hidden one says nothing about itself until it happens; the rest keep their own line.
func _desc_for(d: Dictionary, on: bool) -> String:
	if bool(d.get("hidden", false)) and not on:
		return Loc.t("ach.hidden_hint")
	return Loc.t(str(d.get("desc_key", "")))
