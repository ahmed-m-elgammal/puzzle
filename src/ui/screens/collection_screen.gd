class_name CollectionScreen
extends Control

signal letter_requested(letter: Dictionary)
## Collection: discovered merge items (silhouettes for unknown), keepsakes, completed pages.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for s in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + s, 28)
	add_child(m)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	m.add_child(sc)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 16)
	sc.add_child(v)
	v.add_child(UI.label(Loc.t("nav.collection"), "title", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	for cid in Game.content.chains:
		var chain: Dictionary = Game.content.chains[cid]
		var p := DPanel.new("card", 16)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var b := p.body()
		var tiers_found := 0
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 24)
		for t in chain.tiers:
			var known := Game.merge.discovered.has(t.item_id)
			if known:
				tiers_found += 1
			var col := VBoxContainer.new()
			var ic := ItemIcon.new().setup(t.item_id)
			ic.silhouette = not known
			ic.custom_minimum_size = Vector2(110, 110)
			col.add_child(ic)
			col.add_child(UI.label(UI.item_name(t.item_id) if known else Loc.t("collection.unknown"), "small", "ink" if known else "pencil"))
			row.add_child(col)
		b.add_child(UI.label(("%s   %d من %d" if Loc.is_rtl() else "%s   %d / %d") % [Loc.t(chain.name_key), tiers_found, chain.tiers.size()], "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
		b.add_child(row)
		v.add_child(p)
	# golden rares: merge-kind items tagged category:golden, discovered via merge play or golden rewards
	var gp := DPanel.new("card", 16)
	gp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gb := gp.body()
	gb.add_child(UI.label(Loc.t("collection.golden"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var grow2 := HFlowContainer.new()
	grow2.add_theme_constant_override("separation", 24)
	for iid in Game.content.items:
		var it: Dictionary = Game.content.items[iid]
		if not it.get("tags", []).has("category:golden"):
			continue
		var gknown := Game.merge.discovered.has(iid)
		var gcol := VBoxContainer.new()
		var gic := ItemIcon.new().setup(iid)
		gic.silhouette = not gknown
		gic.custom_minimum_size = Vector2(110, 110)
		gcol.add_child(gic)
		gcol.add_child(_cap(UI.label(UI.item_name(iid) if gknown else Loc.t("collection.unknown"), "small", "ink" if gknown else "pencil")))
		grow2.add_child(gcol)
	gb.add_child(grow2)
	v.add_child(gp)
	# keepsakes, data-driven from data/keepsakes.json
	var kp := DPanel.new("card", 16)
	kp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var kb := kp.body()
	kb.add_child(UI.label(Loc.t("collection.keepsakes"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var krow := HFlowContainer.new()
	krow.add_theme_constant_override("separation", 24)
	for kid in Game.content.keepsakes:
		var kdef: Dictionary = Game.content.keepsakes[kid]
		var kowned := Game.world.keepsakes.has(kid)
		var kcol := VBoxContainer.new()
		var kic := ItemIcon.new()
		kic.shape = kdef.get("shape", "heart")
		kic.color_token = kdef.get("color", "rose")
		kic.silhouette = not kowned
		kic.custom_minimum_size = Vector2(110, 110)
		kcol.add_child(kic)
		kcol.add_child(_cap(UI.label(Loc.t(kdef.name_key) if kowned else Loc.t("collection.unknown"), "small", "ink" if kowned else "pencil")))
		krow.add_child(kcol)
	kb.add_child(krow)
	v.add_child(kp)
	# decorations and furniture, owned via world.owned_decorations
	var dp := DPanel.new("card", 16)
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var db := dp.body()
	db.add_child(UI.label(Loc.t("collection.decorations"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var drow := HFlowContainer.new()
	drow.add_theme_constant_override("separation", 24)
	for did in Game.content.decorations:
		var ddef: Dictionary = Game.content.decorations[did]
		var downed := Game.world.owned_decorations.has(did)
		var dcol := VBoxContainer.new()
		var dic := ItemIcon.new().setup(did, true)
		dic.silhouette = not downed
		dic.custom_minimum_size = Vector2(110, 110)
		dcol.add_child(dic)
		dcol.add_child(_cap(UI.label(Loc.t(ddef.name_key) if downed else Loc.t("collection.unknown"), "small", "ink" if downed else "pencil")))
		drow.add_child(dcol)
	db.add_child(drow)
	v.add_child(dp)
	# outfits, owned via world.owned_outfits
	var op := DPanel.new("card", 16)
	op.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ob := op.body()
	ob.add_child(UI.label(Loc.t("collection.outfits"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var orow := HFlowContainer.new()
	orow.add_theme_constant_override("separation", 24)
	for oid in Game.content.outfits:
		var odef: Dictionary = Game.content.outfits[oid]
		var oowned := Game.world.owned_outfits.has(oid)
		var ocol := VBoxContainer.new()
		var oic := ItemIcon.new()
		oic.shape = odef.get("shape", "folded")
		oic.color_token = odef.get("color", "sky")
		oic.silhouette = not oowned
		oic.custom_minimum_size = Vector2(110, 110)
		ocol.add_child(oic)
		ocol.add_child(_cap(UI.label(Loc.t(odef.name_key) if oowned else Loc.t("collection.unknown"), "small", "ink" if oowned else "pencil")))
		orow.add_child(ocol)
	ob.add_child(orow)
	v.add_child(op)
	# letters and memories
	var lp := DPanel.new("card", 16)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lb := lp.body()
	lb.add_child(UI.label(Loc.t("collection.letters"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var got := Story.unlocked_letters(Game.content, Game.world)
	for lt in got:
		var is_new := not Game.world.letters_read.has(lt.id)
		var btn := DButton.make(Loc.t(lt.title_key) + ("  (" + Loc.t("letter.new_tag") + ")" if is_new else ""), "primary" if is_new else "secondary", Vector2(700, 78))
		btn.pressed.connect(func(): letter_requested.emit(lt))
		lb.add_child(btn)
	var more := Game.content.letters.size() - got.size()
	if more > 0:
		lb.add_child(UI.label(Loc.t("collection.letters_more", {"n": more}), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(lp)

func _cap(l: Label) -> Label:
	l.custom_minimum_size.x = 120
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l
