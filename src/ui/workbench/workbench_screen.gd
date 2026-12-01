class_name WorkbenchScreen
extends Control
## Workbench: merge board on the left; satchel and the current commission on the right.

signal deliver_requested(pid: String)

var board: MergeBoardView
var satchel_box: VBoxContainer
var order_box: VBoxContainer
var msg: Label
var store_btn: DButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 24)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 24)
	m.add_child(root)
	add_child(m)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 14)
	left.add_child(UI.label(Loc.t("nav.workbench"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	board = MergeBoardView.new()
	left.add_child(board)
	msg = UI.label(Loc.t("wb.help"), "body", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.custom_minimum_size = Vector2(700, 80)
	left.add_child(msg)
	store_btn = DButton.make(Loc.t("wb.store"), "secondary", Vector2(300, 80))
	store_btn.pressed.connect(_store_selected)
	left.add_child(store_btn)
	root.add_child(left)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 14)
	var sat := DPanel.new("card", 18)
	sat.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := sat.body()
	sb.add_child(UI.label(Loc.t("wb.satchel"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	satchel_box = VBoxContainer.new()
	satchel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	satchel_box.add_theme_constant_override("separation", 8)
	sc.add_child(satchel_box)
	sb.add_child(sc)
	right.add_child(sat)
	var ord := DPanel.new("card", 18)
	order_box = ord.body()
	right.add_child(ord)
	root.add_child(right)
	board.merged.connect(_on_merged)
	board.message.connect(func(k): msg.text = Loc.t(k))
	board.selection_changed.connect(func(_c): _refresh_buttons())
	Game.inventory_changed.connect(refresh)
	refresh()
	if not Game.flag("tut_wb") and Game.inventory.count("seed_packet") >= 2:
		msg.text = Loc.t("tut.workbench")

func _on_merged(res: Dictionary) -> void:
	var nm := UI.item_name(res.item)
	msg.text = Loc.t("wb.discovered", {"name": nm}) if res.new_discovery else Loc.t("wb.merged", {"name": nm})
	refresh()

func _store_selected() -> void:
	if board.selected >= 0 and Game.merge.store(board.selected):
		board.selected = -1
		Game.save_now()
		refresh()

func _refresh_buttons() -> void:
	store_btn.disabled = board.selected < 0 or Game.merge.board[board.selected] == ""

func refresh() -> void:
	UI.clear(satchel_box)
	var ids: Array = Game.inventory.items.keys()
	ids.sort()
	if ids.is_empty():
		var l := UI.label(Loc.t("wb.empty"), "body", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		satchel_box.add_child(l)
	for id in ids:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var ic := ItemIcon.new().setup(id)
		ic.custom_minimum_size = Vector2(80, 80)
		row.add_child(ic)
		var nm := UI.label("%s  x%d" % [UI.item_name(id), Game.inventory.count(id)], "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(nm)
		var b := DButton.make(Loc.t("wb.bring"), "secondary", Vector2(200, 72))
		b.pressed.connect(func(): _bring(id))
		row.add_child(b)
		satchel_box.add_child(row)
	_refresh_orders()
	_refresh_buttons()

func _bring(id: String) -> void:
	var res := Game.merge.bring_from_satchel(id)
	if res.ok:
		Sfx.play("place")
		Game.save_now()
		if not Game.flag("tut_wb"):
			Game.set_flag("tut_wb")
	else:
		msg.text = Loc.t("merge." + res.reason)
		Sfx.play("invalid")
	refresh()

func source_text(item_id: String) -> String:
	var it := Game.content.item(item_id)
	if int(it.get("merge_tier", 1)) > 1:
		var chain: Dictionary = Game.content.chains[it.merge_chain_id]
		for t in chain.tiers:
			if int(t.tier) == int(it.merge_tier) - 1:
				return Loc.t("order.from_merge", {"name": UI.item_name(t.item_id)})
	return Loc.t("order.from_puzzles")

func current_project() -> String:
	for pid in Game.content.project_order:
		if Game.world.project_state(pid) == "available":
			return pid
	return ""

func _refresh_orders() -> void:
	UI.clear(order_box)
	order_box.add_child(UI.label(Loc.t("wb.order"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	var pid := current_project()
	if pid == "":
		order_box.add_child(UI.label(Loc.t("wb.all_done"), "body", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
		return
	var p: Dictionary = Game.content.projects[pid]
	order_box.add_child(UI.label(Loc.t(p.title_key), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	for r in Game.world.requirement_status(pid, Game.owned):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var ic := ItemIcon.new().setup(r.item_id)
		ic.custom_minimum_size = Vector2(64, 64)
		row.add_child(ic)
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(UI.label("%s   %d / %d" % [UI.item_name(r.item_id), r.have, r.need], "small", "ink" if r.have >= r.need else "invalid", HORIZONTAL_ALIGNMENT_LEFT))
		col.add_child(UI.label(source_text(r.item_id), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
		row.add_child(col)
		order_box.add_child(row)
	var eff := UI.label(Loc.t("order.effect", {"effect": Loc.t(p.desc_key)}), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_box.add_child(eff)
	var d := DButton.make(Loc.t("order.deliver"), "primary", Vector2(300, 80))
	d.disabled = not Game.world.can_deliver(pid, Game.owned)
	d.pressed.connect(func(): deliver_requested.emit(pid))
	order_box.add_child(d)
