class_name WhatsNewCard
extends RefCounted
## The card that runs once, on the first launch after the 1.1 update.
##
## It carries what is new and, in the same card, the one permission ask. That ask used to sit behind the
## project-delivery flow, which every 1.0 owner has already been through, so on an existing save it could never
## appear at all. Two answers, both final: yes asks the system once, not now is remembered.

static func make(on_nudges: Callable, on_later: Callable, ask_nudges: bool = true) -> DPanel:
	var p := DPanel.new("card", 30)
	var b := p.body()
	b.custom_minimum_size = Vector2(820, 0)
	b.add_child(UI.label(Loc.t("whats_new.title"), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	# One short line each, in the player's words: what is different, not a changelog.
	for key in ["whats_new.collection", "whats_new.share", "whats_new.puzzles"]:
		var line := UI.label(Loc.t(key), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	if ask_nudges:
		b.add_child(UI.label(Loc.t("nudge.ask_title"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
		var no := DButton.make(Loc.t("nudge.ask_no"), "secondary", Vector2(280, 84))
		var yes := DButton.make(Loc.t("nudge.ask_yes"), "primary", Vector2(320, 84))
		no.pressed.connect(on_later)
		yes.pressed.connect(on_nudges)
		row.add_child(no)
		row.add_child(UI.spacer())
		row.add_child(yes)
	else:
		# No system to deliver a nudge (desktop, browser): the card says what is new and closes.
		var go := DButton.make(Loc.t("ui.continue"), "primary", Vector2(300, 84))
		go.pressed.connect(on_later)
		row.add_child(UI.spacer())
		row.add_child(go)
	b.add_child(row)
	return p
