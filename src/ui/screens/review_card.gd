class_name ReviewCard
extends RefCounted
## The one rating ask in the game: after the first spot is restored, once, and never again.
##
## Soft on purpose. No badge, no star row, no "rate us!" - a card with one sentence and two answers, and
## "Not now" is a real answer because the caller sets the flag as soon as the card is shown. It is only ever
## reached from a delivery that succeeded, so a failed puzzle can never bring it up.

## Cozy Puzzle: Little Lines on the App Store (id from the live listing, bundle id com.littleline.game).
const APP_STORE_ID := "6841585213"
const ANDROID_PACKAGE := "com.littleline.game"

## A store to send the player to. Desktop, web and the editor have none, so the card is never built there.
static func available() -> bool:
	return OS.has_feature("ios") or OS.has_feature("android")

static func store_url() -> String:
	if OS.has_feature("ios"):
		return "https://apps.apple.com/app/id%s?action=write-review" % APP_STORE_ID
	return "market://details?id=%s" % ANDROID_PACKAGE

static func open_store() -> void:
	OS.shell_open(store_url())

## The card. `on_rate` opens the store, `on_later` just closes; both answers are final for this install.
static func make(on_rate: Callable, on_later: Callable) -> DPanel:
	var p := DPanel.new("card", 30)
	var b := p.body()
	b.custom_minimum_size = Vector2(760, 0)
	b.add_child(UI.label(Loc.t("review.title"), "title", "leaf_dark", HORIZONTAL_ALIGNMENT_LEFT))
	var line := UI.label(Loc.t("review.body"), "body", "ink", HORIZONTAL_ALIGNMENT_LEFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_child(line)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	var no := DButton.make(Loc.t("review.later"), "secondary", Vector2(280, 84))
	var yes := DButton.make(Loc.t("review.rate"), "primary", Vector2(300, 84))
	no.pressed.connect(on_later)
	yes.pressed.connect(on_rate)
	row.add_child(no)
	row.add_child(UI.spacer())
	row.add_child(yes)
	b.add_child(row)
	return p
