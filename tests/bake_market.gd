extends SceneTree
## Authoring helper: bakes Buttonbrook Market's hand-picked puzzle set into data/levels/market_jobs.json.
## Each board comes from JobGenerator (seeded, verified by the type's solver) with a fixed seed, so the file is reproducible.
## Run: godot --headless --path . --script tests/bake_market.gd
const PLAN := [  # type, seed, difficulty, twist, item rewards
	["tool_repair", 501, 2, 0, {"twine_spool": 1}],
	["pattern_plant", 502, 2, 0, {"awning_cloth": 1}],
	["water_path", 503, 2, 0, {"awning_cloth": 1}],
	["route_connect", 504, 2, 0, {"market_crate": 1}],
	["spot_find", 505, 2, 0, {"market_crate": 1}],
	["memory_sequence", 506, 2, 0, {"paper_bag": 1}],
	["nonogram", 507, 2, 0, {"paper_bag": 1}],
	["word_garden", 508, 2, 0, {"chalk_sign": 1}],
	["merge_board", 509, 2, 0, {"twine_spool": 1}],
	["tool_repair", 510, 3, 1, {"brass_scale": 1}],
	["water_path", 511, 3, 1, {"button_jar": 1}],
	["pattern_plant", 512, 3, 1, {"button_jar": 1}],
	["route_connect", 513, 3, 0, {"ribbon_bolt": 1}],
	["spot_find", 514, 3, 1, {"copper_bell": 1}],
	["memory_sequence", 515, 3, 0, {"paper_bag": 1}],
	["nonogram", 516, 3, 0, {"chalk_sign": 1}],
	["word_garden", 517, 3, 1, {"paper_bag": 1}],
	["merge_board", 518, 3, 1, {"twine_spool": 1}],
]
func _initialize() -> void:
	var out := {}
	var n := 0
	var ar_bank: Array = []
	var jf: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/levels/jobs.json"))
	for lv in jf.get("word_garden", []):
		for w in lv.sets.ar.targets + lv.sets.ar.extras:
			if not ar_bank.has(w):
				ar_bank.append(w)
	for row in PLAN:
		var lv := JobGenerator.generate(row[0], row[1], row[2], row[3], ar_bank)
		if lv.is_empty():
			push_error("could not bake %s seed %d" % [row[0], row[1]])
			quit(1)
			return
		n += 1
		lv["id"] = "mk_%02d_%s" % [n, row[0]]
		lv.erase("generated")
		lv["place"] = "buttonbrook_market"
		var rw := []
		for iid in row[4]:
			rw.append({"type": "item", "id": iid, "amount": row[4][iid]})
		rw.append({"type": "ink", "amount": 6 + 2 * int(row[2])})
		lv["rewards"] = rw
		if not out.has(row[0]):
			out[row[0]] = []
		out[row[0]].append(lv)
	var f := FileAccess.open("res://data/levels/market_jobs.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	f.close()
	print("baked ", n, " market puzzles")
	quit()
