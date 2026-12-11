class_name WhatsNewCard
extends RefCounted
## The card that runs once, on the first launch after the 1.1 update.
##
## It carries what is new and, in the same card, the one permission ask. That ask used to sit behind the
## project-delivery flow, which every 1.0 owner has already been through, so on an existing save it could never
## appear at all. Two answers, both final: yes asks the system once, not now is remembered.

static func make(on_nudges: Callable, on_later: Callable) -> DPanel:
	var p := DPanel.new("card", 30)
	var b := p.body()
	b.custom_minimum_size = Vector2(820, 0)
	b.add_child(UI.label(Loc.t("whats_new.title"), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var share := UI.label(Loc.t("whats_new.share"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	share.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(share)
	b.add_child(UI.label(Loc.t("nudge.ask_title"), "body", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var no := DButton.make(Loc.t("nudge.ask_no"), "secondary", Vector2(280, 84))
	var yes := DButton.make(Loc.t("nudge.ask_yes"), "primary", Vector2(320, 84))
	no.pressed.connect(on_later)
	yes.pressed.connect(on_nudges)
	row.add_child(no)
	row.add_child(UI.spacer())
	row.add_child(yes)
	b.add_child(row)
	return p
