class_name WorkbenchScreen
extends Control
## Workbench: merge board on one side; satchel and the current commission on the other.
## Every size comes from the rect the screen is actually given: the board takes the room that is
## left and the two side cards scroll, so nothing is cut off on a 16:9 phone, a 19.5:9 phone or a
## 4:3 tablet.

signal deliver_requested(pid: String)

const GAP := 18
var board: MergeBoardView
var satchel_box: VBoxContainer
var order_box: VBoxContainer
var deliver_btn: DButton
var order_panel: DPanel
var order_holder: Control
var satchel_panel: DPanel
var satchel_holder: Control
var right_col: VBoxContainer
var msg: Label
var store_btn: DButton

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, GAP)
	add_child(m)
	var root := HBoxContainer.new()
	root.add_theme_constant_override("separation", GAP)
	m.add_child(root)
	# left: title, then the board (it takes every pixel that is left), then one short foot row
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	left.add_theme_constant_override("separation", 10)
	left.add_child(UI.label(Loc.t("nav.workbench"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	board = MergeBoardView.new()
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(board)
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 14)
	msg = UI.label(Loc.t("wb.help"), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(msg)
	store_btn = DButton.make(Loc.t("wb.store"), "secondary", Vector2(280, 76))
	store_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	store_btn.pressed.connect(_store_selected)
	foot.add_child(store_btn)
	left.add_child(foot)
	root.add_child(left)
	# right: satchel above, commission below, each scrolling on its own so a long list never pushes
	# the other card or the Deliver button off the screen
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col = right
	right.add_theme_constant_override("separation", GAP)
	var sat := DPanel.new("card", 18)
	# The satchel keeps a height its own rows need (never less than one row) and the order card takes the rest,
	# so growing the order card can no longer squeeze the satchel below a single row of its content.
	satchel_panel = sat
	var sb := sat.body()
	sb.add_child(UI.label(Loc.t("wb.satchel"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	var sc := DragScroll.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	satchel_box = VBoxContainer.new()
	satchel_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	satchel_box.add_theme_constant_override("separation", 8)
	sc.add_child(satchel_box)
	satchel_holder = _fade_wrap(sc)
	sb.add_child(satchel_holder)
	right.add_child(sat)
	var ord := DPanel.new("card", 18)
	ord.size_flags_vertical = Control.SIZE_EXPAND_FILL
	order_panel = ord
	var ob := ord.body()
	ob.add_child(UI.label(Loc.t("wb.order"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	var osc := DragScroll.new()
	osc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	osc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	order_box = VBoxContainer.new()
	order_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	order_box.add_theme_constant_override("separation", 8)
	osc.add_child(order_box)
	order_holder = _fade_wrap(osc)
	ob.add_child(order_holder)
	# pinned under the scrolling order rows, so it is always reachable
	deliver_btn = DButton.make(Loc.t("order.deliver"), "primary", Vector2(240, 76))
	deliver_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deliver_btn.pressed.connect(func():
		var pid := current_project()
		if pid != "":
			deliver_requested.emit(pid))
	ob.add_child(deliver_btn)
	right.add_child(ord)
	root.add_child(right)
	board.merged.connect(_on_merged)
	board.message.connect(func(k): msg.text = Loc.t(k))
	board.selection_changed.connect(func(_c): _refresh_buttons())
	Game.inventory_changed.connect(refresh)
	_rebuild_satchel()
	_refresh_orders()
	_refresh_buttons()
	if not Game.flag("tut_wb") and Game.inventory.count("seed_packet") >= 2:
		msg.text = Loc.t("tut.workbench")
	resized.connect(func(): _fit_cards.call_deferred())

func _on_merged(res: Dictionary) -> void:
	var nm := UI.item_name(res.item)
	msg.text = Loc.t("wb.discovered", {"name": nm}) if res.new_discovery else Loc.t("wb.merged", {"name": nm})
	Game.note_merge(str(res.item), bool(res.new_discovery))
	refresh()

func _store_selected() -> void:
	if board.selected >= 0 and Game.merge.store(board.selected):
		board.selected = -1
		Game.save_now()
		refresh()

func _refresh_buttons() -> void:
	store_btn.disabled = board.selected < 0 or Game.merge.board[board.selected] == ""
	var pid := current_project()
	deliver_btn.disabled = pid == "" or not Game.world.can_deliver(pid, Game.owned)

## Rebuilds everything on the right. The satchel rows themselves wait for the frame to end: a press runs
## _bring() -> refresh() from inside the button's own pressed signal, so rebuilding here would remove and free the
## row the player is still touching. Deferring also folds the two refreshes one press causes (one from
## inventory_changed inside inventory.take, one at the end of _bring) into a single rebuild.
var _satchel_dirty := false

func refresh() -> void:
	if not _satchel_dirty:
		_satchel_dirty = true
		_rebuild_satchel.call_deferred()
	_refresh_orders()
	_refresh_buttons()

func _rebuild_satchel() -> void:
	_satchel_dirty = false
	if not is_inside_tree():
		return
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
		var nm := UI.label("%s  x%d" % [UI.item_name(id), Game.inventory.count(id)], "small", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(nm)
		var b := DButton.make(Loc.t("wb.bring"), "secondary", Vector2(180, 72))
		b.pressed.connect(func(): _bring(id))
		row.add_child(b)
		satchel_box.add_child(row)

## One press, one item. A second press that lands before the satchel has rebuilt must not consume a second one.
var _bringing := false

func _bring(id: String) -> void:
	if _bringing:
		return
	_bringing = true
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
	_bringing = false

## Static on purpose: the project card on the garden asks for this text without a WorkbenchScreen on screen, and
## WorkbenchScreen.new() there leaked a node for every requirement row, every time the card was opened.
static func source_text(item_id: String) -> String:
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
		var need_label := UI.label("%s   %d / %d" % [UI.item_name(r.item_id), r.have, r.need], "small", "ink" if r.have >= r.need else "invalid", HORIZONTAL_ALIGNMENT_LEFT)
		need_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(need_label)
		var from_label := UI.label(source_text(r.item_id), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
		from_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(from_label)
		row.add_child(col)
		order_box.add_child(row)
	var eff := UI.label(Loc.t("order.effect", {"effect": Loc.t(p.desc_key)}), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	eff.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	order_box.add_child(eff)
	_fit_cards.call_deferred()

## Both right-hand cards are given the height their own rows need, never less than one row, and the order card takes
## the remainder of the column. A fixed split cut the second requirement off under the Deliver button, and handing
## the satchel "whatever is left" then squeezed it below one row, which sliced the quantity in half.
func _fit_cards() -> void:
	var column: float = right_col.size.y if is_instance_valid(right_col) else 560.0
	if is_instance_valid(satchel_holder) and is_instance_valid(satchel_box):
		var srows: float = satchel_box.get_combined_minimum_size().y + 6.0
		satchel_holder.custom_minimum_size.y = clampf(srows, 132.0, maxf(132.0, column * 0.45))
	if is_instance_valid(order_holder) and is_instance_valid(order_box):
		var orows: float = order_box.get_combined_minimum_size().y + 6.0
		order_holder.custom_minimum_size.y = clampf(orows, 60.0, maxf(60.0, column * 0.62 - 170.0))


## Wraps a scroll area so a row cut by its bottom edge fades into the card colour and reads as
## "more below". The fade shows only while there is something left to scroll to, never blocks
## input, and the scrollbar stays.
func _fade_wrap(sc: ScrollContainer) -> Control:
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	holder.custom_minimum_size = Vector2(0, 60)
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(sc)
	var c: Color = Doodle.col("card")
	var grad := Gradient.new()
	grad.set_color(0, Color(c, 0.0))
	grad.set_color(1, Color(c, 1.0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)
	tex.width = 8
	tex.height = 64
	var fade := TextureRect.new()
	fade.texture = tex
	fade.stretch_mode = TextureRect.STRETCH_SCALE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.anchor_left = 0.0
	fade.anchor_right = 1.0
	fade.anchor_top = 1.0
	fade.anchor_bottom = 1.0
	fade.offset_top = -44.0
	fade.offset_bottom = 0.0
	fade.offset_right = -14.0  # leave the scrollbar uncovered
	holder.add_child(fade)
	var update := func():
		var bar := sc.get_v_scroll_bar()
		fade.visible = bar.max_value - bar.page > bar.value + 2.0
	sc.get_v_scroll_bar().value_changed.connect(func(_v): update.call())
	sc.get_v_scroll_bar().changed.connect(func(): update.call())
	sc.resized.connect(func(): update.call())
	update.call_deferred()
	return holder
