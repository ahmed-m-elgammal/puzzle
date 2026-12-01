extends SceneTree
## Authoring helper: bakes the hand-picked starter boards for the Books and Market puzzle types
## into data/levels/place_types.json. Boards come from JobGenerator with fixed seeds (verified by their solvers).
## Run: godot --headless --path . --script tests/bake_garden_types.gd
const PLAN := {
	"shelf_order": [[701, 1, "paper_scraps"], [702, 2, "seed_packet"], [703, 3, "twig_bundle"]],
	"torn_page": [[711, 1, "paper_scraps"], [712, 2, "seed_packet"], [713, 3, "twig_bundle"]],
	"fair_scales": [[721, 1, "paper_scraps"], [722, 2, "seed_packet"], [723, 3, "twig_bundle"]],
	"exact_change": [[731, 1, "paper_scraps"], [732, 2, "seed_packet"], [733, 3, "twig_bundle"]],
}
const PFX := {"shelf_order": "so", "torn_page": "tp", "fair_scales": "fs", "exact_change": "ec"}
const HK := {"shelf_order": "hint.shelf_first", "torn_page": "hint.torn_first", "fair_scales": "hint.scales_first", "exact_change": "hint.change_first"}
func _initialize() -> void:
	var out := {}
	for type in PLAN:
		out[type] = []
		var n := 0
		for row in PLAN[type]:
			var lv := JobGenerator.generate(type, row[0], row[1], 0)
			if lv.is_empty():
				push_error("could not bake %s seed %d" % [type, row[0]])
				quit(1)
				return
			n += 1
			lv["id"] = "%s_%02d" % [PFX[type], n]
			lv.erase("generated")
			lv["rewards"] = [{"type": "item", "id": row[2], "amount": 1}, {"type": "ink", "amount": 6 + 3 * n}]
			if n == 1:
				lv["hint_key"] = HK[type]
			out[type].append(lv)
	var f := FileAccess.open("res://data/levels/place_types.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("baked place starters")
	quit()
