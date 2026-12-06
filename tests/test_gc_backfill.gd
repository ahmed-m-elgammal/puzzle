extends RefCounted
## Backfill: the achievements a save has already earned.
## Spec: docs/game-center-notifications-plan.md §4.4 ("nothing missable") and §7 (a save from an older build).
##
## The live path only ever sees events. Progress that happened before achievements existed can never fire
## those events again, so without a reconcile the player is permanently short: first_project, all_projects,
## garden_whole, books_whole, market_whole, first_letter, all_letters, first_visitor and all_visitors on a
## save that has already finished the content.
##
## Achievements.reconcile(props) is pure, so this suite drives it with save states and checks both
## directions: it must unlock what the save proves, and it must not unlock what the save does not prove.
var t
const U := preload("res://tests/gc_util.gd")

## The nine whose events cannot happen again once the content is finished.
const STUCK_IDS := ["first_project", "all_projects", "garden_whole", "books_whole", "market_whole",
	"first_letter", "all_letters", "first_visitor", "all_visitors"]

func run() -> void:
	print("SUITE test_gc_backfill")
	var c := Content.new()
	c.load_all()
	var s := U.script_at(U.find_file(["res://src/core/meta/achievements.gd"]))
	if s == null or not U.method_names(s).has("reconcile"):
		t.check(false, "Achievements.reconcile(props) exists so a save's earned achievements can be backfilled")
		return
	var defs: Array = c.achievements
	if defs.size() != 30:
		t.check(false, "content carries 30 achievement definitions: got %d" % defs.size())
		return

	# ---------- a save that has finished everything ----------
	var maxed := _maxed(c)
	var o = _new(s, defs)
	var fresh: Array = o.call("reconcile", maxed)
	print("  maxed save unlocks %d of %d: %s" % [fresh.size(), defs.size(), str(fresh)])
	for id in STUCK_IDS:
		t.check(bool(o.call("is_unlocked", id)), "a finished save gets %s back, which it can never earn again" % id)
	t.check(fresh.size() >= STUCK_IDS.size(), "the backfill unlocks at least the nine stuck achievements: got %d" % fresh.size())
	t.check(fresh.size() <= 30, "the backfill cannot unlock more than exist: got %d" % fresh.size())

	# what the save also proves, it should also grant
	for id in ["all_residents", "all_keepsakes", "first_keepsake", "first_outfit", "deco_5", "deco_all", "all_chains", "all_types"]:
		t.check(bool(o.call("is_unlocked", id)), "a finished save also gets %s, which its state proves" % id)
	# and what it does not prove is left alone, never guessed
	for id in ["three_stamps", "endless_20", "clean_run", "night", "name_garden", "first_merge"]:
		t.check(not bool(o.call("is_unlocked", id)), "%s is not granted: the save does not prove it" % id)

	# ---------- a new player gets nothing ----------
	var empty := {"puzzles": 0, "types": [], "generated": 0, "clean": 0, "merges": 0, "chains_top": 0,
		"completed": 0, "pages_complete": [], "letters": 0, "visitors": [], "residents": [],
		"keepsakes": 0, "decorations": 0, "outfits": 0, "placed": 0, "places": [], "named": []}
	var o2 = _new(s, defs)
	var none: Array = o2.call("reconcile", empty)
	t.check(none.is_empty(), "a fresh save unlocks nothing: got %s" % str(none))
	t.check(int(o2.call("unlocked_count")) == 0, "a fresh save ends with zero achievements")

	# ---------- partial progress unlocks exactly what it proves ----------
	var part := empty.duplicate()
	part["letters"] = 7
	var o3 = _new(s, defs)
	o3.call("reconcile", part)
	t.check(bool(o3.call("is_unlocked", "first_letter")), "7 letters read gets Letter Opener")
	t.check(bool(o3.call("is_unlocked", "five_letters")), "7 letters read gets Five Letters")
	t.check(not bool(o3.call("is_unlocked", "all_letters")), "7 letters read does not get the whole postbag")
	t.check(int(o3.call("unlocked_count")) == 2, "7 letters read unlocks exactly two: got %d" % int(o3.call("unlocked_count")))

	# ---------- a threshold is the definition's own number, not a default of one ----------
	var near := empty.duplicate()
	near["completed"] = 14
	var o4 = _new(s, defs)
	o4.call("reconcile", near)
	t.check(bool(o4.call("is_unlocked", "first_project")), "14 projects gets the first project")
	t.check(not bool(o4.call("is_unlocked", "all_projects")), "14 projects does not get Every Spot Restored (needs 15)")
	t.check(not bool(o4.call("is_unlocked", "garden_whole")), "14 projects with no finished page does not get The Quiet Garden, Whole")

	var eight := empty.duplicate()
	eight["keepsakes"] = 7
	var o5 = _new(s, defs)
	o5.call("reconcile", eight)
	t.check(not bool(o5.call("is_unlocked", "all_keepsakes")), "7 keepsakes does not get Every Keepsake (needs 8)")
	eight["keepsakes"] = 8
	var o6 = _new(s, defs)
	o6.call("reconcile", eight)
	t.check(bool(o6.call("is_unlocked", "all_keepsakes")), "8 keepsakes gets Every Keepsake")

	# ---------- a missing fact means "not known", never "zero" ----------
	var o7 = _new(s, defs)
	t.check((o7.call("reconcile", {}) as Array).is_empty(), "an empty fact set unlocks nothing")

	# ---------- backfill is idempotent and does not disturb live play ----------
	var again: Array = o.call("reconcile", maxed)
	t.check(again.is_empty(), "reconciling twice unlocks nothing the second time: got %s" % str(again))
	t.check(int(o.call("unlocked_count")) == fresh.size(), "reconciling twice does not change the count")
	var after = o.call("observe", "puzzle_completed", {"clean": true})
	t.check(after is Array and after.has("clean_run"), "live play still unlocks after a backfill")
	var d = o.call("to_dict")
	var o8 = _new(s, defs)
	o8.call("from_dict", d)
	o8.call("reconcile", maxed)
	t.check(int(o8.call("unlocked_count")) == int(o.call("unlocked_count")), "a backfilled save reloads with the same achievements")

# --------------------------------------------------------------------------------------------------

func _new(s: GDScript, defs: Array):
	var o = U.make(s)
	o.call("setup", defs)
	return o

## Everything a save that finished the game can prove about itself, in exactly the shape
## Game.reconcile_props() produces (no "places"/"night": the caller does not supply them).
func _maxed(c: Content) -> Dictionary:
	var types: Array = []
	for ty in PuzzleDealer.TYPES:
		types.append(str(ty.id))
	return {
		"puzzles": 111, "types": types, "generated": 0, "clean": 0, "merges": 0,
		"chains_top": c.chains.size(), "completed": c.projects.size(), "pages_complete": c.page_order.duplicate(),
		"letters": c.letters.size(), "visitors": c.visitor_order.duplicate(), "residents": c.residents.keys(),
		"keepsakes": c.keepsakes.size(), "decorations": c.decorations.size(), "outfits": c.outfits.size(),
		"placed": c.decorations.size(), "named": [],
	}
