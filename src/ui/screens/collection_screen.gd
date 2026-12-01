class_name CollectionScreen
extends Control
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
		b.add_child(UI.label("%s   %d / %d" % [Loc.t(chain.name_key), tiers_found, chain.tiers.size()], "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
		b.add_child(row)
		v.add_child(p)
	var kp := DPanel.new("card", 16)
	var kb := kp.body()
	kb.add_child(UI.label(Loc.t("collection.keepsakes"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	if Game.world.keepsakes.has("garden_keepsake"):
		kb.add_child(UI.label(Loc.t("keepsake.garden"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	else:
		kb.add_child(UI.label(Loc.t("collection.none_yet"), "body", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(kp)
