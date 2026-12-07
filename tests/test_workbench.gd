extends RefCounted
## Workbench: the board has to be able to draw anything the satchel can hand it, and the satchel must not be
## rebuilt from inside the press that caused it. The UI itself cannot run in this headless runner (it touches
## autoloads), so the screen-side rules are checked on the source the way test_perf and test_modals do.
var t

func run() -> void:
	var c := Content.new()
	c.load_all()
	var has_tier := c.has_method("tier")
	t.check(has_tier, "content exposes the tier rule the board draws its pips from")
	if has_tier:
		var sortable := 0
		var bad: Array = []
		for id in c.items:
			var it: Dictionary = c.items[id]
			if c.tier(it) < 1:
				bad.append(id)
			if it.get("kind", "") != "merge":
				sortable += 1
				if c.tier(it) != 1:
					bad.append(id + " tier=" + str(c.tier(it)))
		t.check(bad.is_empty(), "every item has a tier the board can draw, sortable included: " + str(bad.slice(0, 4)))
		t.check(sortable >= 20, "the satchel still holds sortable items that can reach the board (%d)" % sortable)
		t.check(c.tier(c.items["rake"]) == 1, "a rake (no merge chain) is tier 1")
		t.check(c.tier(c.items["sprout_pot"]) == 2, "a sprout pot is tier 2")
		t.check(c.tier({}) == 1, "an item the content does not know is still tier 1")
	var bv := FileAccess.get_file_as_string("res://src/ui/workbench/merge_board_view.gd")
	t.check(not bv.contains("int(it.merge_tier)"), "the board never reads merge_tier without a default")
	var ws := FileAccess.get_file_as_string("res://src/ui/workbench/workbench_screen.gd")
	t.check(ws.contains("_rebuild_satchel.call_deferred()"), "the satchel rebuilds after the press, not inside it")
	t.check(ws.contains("if _bringing:") and ws.contains("_bringing = true"), "a second To board press cannot consume a second item")
