class_name CollectionScreen
extends Control
## Collection: everything the garden has given up so far, as shelves that fill.
## The number at the top right is the whole collection; each shelf keeps its own quiet count.
## A thing that has not been found yet is a faint sketch of its own shape, with no label.

signal letter_requested(letter: Dictionary)
signal view_chosen(id: String)

const MARGIN := 28
const CHAIN_ICON := 88.0
const CHAIN_ROW := 156.0
const KEEPSAKE_ICON := 84.0
const KEEPSAKE_ROW := 152.0
const DECO_ICON := 72.0
const DECO_ROW := 148.0
const OUTFIT_ICON := 80.0
const OUTFIT_ROW := 148.0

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
	# Room on the right for the scroll bar, so no shelf count and no shelf edge runs under it.
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_right", 20)
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(pad)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	pad.add_child(v)
	var head := ViewHeader.new().setup(
		[{"id": "collection", "text": Loc.t("nav.collection")}, {"id": "achievements", "text": Loc.t("ach.title")}],
		"collection", _total_count())
	head.chosen.connect(func(id: String): view_chosen.emit(id))
	v.add_child(head)
	for sh in _shelves():
		sh.item_tapped.connect(_open_card)
		v.add_child(sh)
	v.add_child(UI.spacer(Vector2(0, 28), false))
	v.add_child(_letters_panel())
	v.add_child(UI.spacer(Vector2(0, 24), false))
	v.add_child(_leaderboard_panel())
	v.add_child(UI.spacer(Vector2(0, 28), false))
	Platform.note_panel_opened()

func _shelves() -> Array:
	var out := []
	for cid in Game.content.chains:
		out.append(_chain_shelf(str(cid)))
	out.append(_golden_shelf())
	out.append(_keepsake_shelf())
	out.append(_decoration_shelf())
	out.append(_outfit_shelf())
	return out

## The card opens over the dimmed shelf; tapping anywhere on it closes it again.
func _open_card(entry: Dictionary) -> void:
	if entry.is_empty():
		return
	var card := ItemCard.new().setup(entry)
	card.dismissed.connect(func(): card.queue_free())
	add_child(card)

## "found / total" across every shelf, so the whole collection has one number.
func _total_count() -> String:
	var found := 0
	var total := 0
	for cid in Game.content.chains:
		for t in (Game.content.chains[cid].tiers as Array):
			total += 1
			if Game.merge.discovered.has(str(t.item_id)):
				found += 1
	for iid in _golden_ids():
		total += 1
		if Game.merge.discovered.has(iid):
			found += 1
	for kid in Game.content.keepsakes:
		total += 1
		if Game.world.keepsakes.has(kid):
			found += 1
	for did in Game.content.decorations:
		total += 1
		if Game.world.owned_decorations.has(did):
			found += 1
	for oid in Game.content.outfits:
		total += 1
		if Game.world.owned_outfits.has(oid):
			found += 1
	return "%d / %d" % [found, total]

func _chain_shelf(cid: String) -> CollectionShelf:
	var chain: Dictionary = Game.content.chains[cid]
	var entries := []
	var found := 0
	for t in (chain.tiers as Array):
		var id := str(t.item_id)
		var known := Game.merge.discovered.has(id)
		if known:
			found += 1
		entries.append(_entry(id, known, false))
	return CollectionShelf.new().setup(Loc.t(str(chain.name_key)), "%d / %d" % [found, entries.size()],
		entries, CHAIN_ICON, CHAIN_ROW)

func _golden_shelf() -> CollectionShelf:
	var entries := []
	var found := 0
	for id in _golden_ids():
		var known := Game.merge.discovered.has(id)
		if known:
			found += 1
		entries.append(_entry(id, known, false))
	return CollectionShelf.new().setup(Loc.t("collection.golden"), "%d / %d" % [found, entries.size()],
		entries, CHAIN_ICON, CHAIN_ROW)

func _keepsake_shelf() -> CollectionShelf:
	var entries := []
	var found := 0
	for kid in Game.content.keepsakes:
		var owned := Game.world.keepsakes.has(kid)
		if owned:
			found += 1
		var d: Dictionary = Game.content.keepsakes[kid]
		entries.append({"shape": str(d.get("shape", "heart")), "color": str(d.get("color", "rose")),
			"label": _keepsake_label(str(kid), d), "found": owned,
			"full": Loc.t(str(d.get("name_key", ""))), "place": _place_line(d),
			"line": Loc.t("keepsake.line." + str(kid)) if Loc.has_key("keepsake.line." + str(kid)) else ""})
	return CollectionShelf.new().setup(Loc.t("collection.keepsakes"), "%d / %d" % [found, entries.size()],
		entries, KEEPSAKE_ICON, KEEPSAKE_ROW, 6)

## Keepsakes keep their full name for the card that opens on tap; on a shelf they need the short one,
## because the full names are phrases up to forty-eight characters and cannot sit under an icon.
func _keepsake_label(id: String, d: Dictionary) -> String:
	var short_key := "keepsake.short." + id
	if Loc.has_key(short_key):
		return Loc.t(short_key)
	return Loc.t(str(d.get("name_key", "")))

## Where it came from, from the keepsake's own place, so the line needs no new content.
func _place_line(d: Dictionary) -> String:
	var place_id := str(d.get("place_id", ""))
	if place_id == "" or not Loc.has_key("keepsake.from_place"):
		return ""
	var page: Dictionary = Game.content.pages.get(place_id, {}) if Game.content.pages != null else {}
	if page.is_empty():
		return ""
	return Loc.t("keepsake.from_place", {"place": Loc.t(str(page.get("name_key", "")))})

func _decoration_shelf() -> CollectionShelf:
	var entries := []
	var found := 0
	for did in Game.content.decorations:
		var owned := Game.world.owned_decorations.has(did)
		if owned:
			found += 1
		var d: Dictionary = Game.content.decorations[did]
		entries.append({"shape": str(d.get("shape", "round")), "color": str(d.get("color", "wood")),
			"label": Loc.t(str(d.get("name_key", ""))), "full": "", "place": "", "line": "", "found": owned})
	return CollectionShelf.new().setup(Loc.t("collection.decorations"), "%d / %d" % [found, entries.size()],
		entries, DECO_ICON, DECO_ROW, 5)

func _outfit_shelf() -> CollectionShelf:
	var entries := []
	var found := 0
	for oid in Game.content.outfits:
		var owned := Game.world.owned_outfits.has(oid)
		if owned:
			found += 1
		var d: Dictionary = Game.content.outfits[oid]
		entries.append({"shape": str(d.get("shape", "folded")), "color": str(d.get("color", "sky")),
			"label": Loc.t(str(d.get("name_key", ""))), "full": "", "place": "", "line": "", "found": owned})
	return CollectionShelf.new().setup(Loc.t("collection.outfits"), "%d / %d" % [found, entries.size()],
		entries, OUTFIT_ICON, OUTFIT_ROW, 4)

func _entry(id: String, known: bool, _unused: bool) -> Dictionary:
	var it: Dictionary = Game.content.item(id)
	return {"shape": str(it.get("shape", "round")), "color": str(it.get("color", "sky")),
		"label": UI.item_name(id), "full": "", "place": "", "line": "", "found": known}

func _golden_ids() -> Array:
	var out := []
	for iid in Game.content.items:
		var it: Dictionary = Game.content.items[iid]
		if (it.get("tags", []) as Array).has("category:golden"):
			out.append(str(iid))
	return out

## Letters are papers, not shelf things: they keep their own card and their own buttons.
func _letters_panel() -> DPanel:
	var lp := DPanel.new("card", 16)
	lp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var lb := lp.body()
	lb.add_child(UI.label(Loc.t("collection.letters"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var got := Story.unlocked_letters(Game.content, Game.world)
	for lt in got:
		var is_new := not Game.world.letters_read.has(lt.id)
		var btn := DButton.make(Loc.t(lt.title_key) + ("  (" + Loc.t("letter.new_tag") + ")" if is_new else ""),
			"secondary", Vector2(700, 78))
		btn.pressed.connect(func(): letter_requested.emit(lt))
		lb.add_child(btn)
	var more := Game.content.letters.size() - got.size()
	if more > 0:
		lb.add_child(UI.label(Loc.t("collection.letters_more", {"n": more}), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
	return lp

## The endless-sorting best: always shown locally, and the native board only when the player signed in for it.
func _leaderboard_panel() -> DPanel:
	var p := DPanel.new("card", 16)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := p.body()
	b.add_child(UI.label(Loc.t("lb.title"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	b.add_child(UI.label(Loc.t("lb.best", {"n": Platform.best_score()}) if Platform.best_score() > 0 else Loc.t("lb.none"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var st := UI.label(Loc.t(Platform.status_key()), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT)
	row.add_child(st)
	row.add_child(UI.spacer())
	var btn := DButton.make(Loc.t("lb.open"), "primary", Vector2(340, 76))
	btn.disabled = not Platform.available()
	btn.pressed.connect(func(): Platform.open_panels())
	# Signing in happens from this button, so the state line has to follow it rather than freeze at panel build time.
	Platform.changed.connect(func():
		if is_instance_valid(st):
			st.text = Loc.t(Platform.status_key()))
	row.add_child(btn)
	b.add_child(row)
	b.add_child(UI.label(Loc.t("lb.local"), "small", "pencil", HORIZONTAL_ALIGNMENT_LEFT))
	return p
