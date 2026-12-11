class_name AchievementsScreen
extends Control
## Achievements as its own view beside the collection, so the list is not buried at the top of a
## long scroll. This screen currently hosts the existing list unchanged; the grouped, stamped
## version replaces the list inside it in the next change.

signal view_chosen(id: String)

const MARGIN := 28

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
	v.add_theme_constant_override("separation", 16)
	pad.add_child(v)
	var head := ViewHeader.new().setup(
		[{"id": "collection", "text": Loc.t("nav.collection")}, {"id": "achievements", "text": Loc.t("ach.title")}],
		"achievements", Loc.t("ach.count", {"done": Game.meta.unlocked_count(), "total": Game.meta.total()}))
	head.chosen.connect(func(id: String): view_chosen.emit(id))
	v.add_child(head)
	v.add_child(_list_panel())
	v.add_child(UI.spacer(Vector2(0, 28), false))

## Every achievement, unlocked or not, offline. This list is the source of truth even when Game Center is off.
func _list_panel() -> DPanel:
	var p := DPanel.new("card", 16)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := p.body()
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	for d in Game.meta.defs:
		var id := str(d.get("id", ""))
		var on := Game.meta.is_unlocked(id)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var nm := UI.label(Loc.t(str(d.get("name_key", ""))), "small", "leaf_dark" if on else "pencil", HORIZONTAL_ALIGNMENT_LEFT)
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(nm)
		var txt := Loc.t("ach.hidden_hint") if bool(d.get("hidden", false)) and not on else Loc.t(str(d.get("desc_key", "")))
		if not on and int(d.get("count", 1)) > 1:
			txt += "  " + Loc.t("ach.progress", {"n": Game.meta.progress(id), "total": Game.meta.target(id)})
		var ds := UI.label(txt, "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
		ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(ds)
		grid.add_child(col)
	b.add_child(grid)
	return p
