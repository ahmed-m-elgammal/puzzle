class_name LevelGenerator
extends RefCounted
## Reverse-scramble level generator. It starts from a solved state (every object in its drawer),
## orders the objects as a valid solution, then stacks them into piles in reverse so the first
## object to place sits on top. Every result is checked with PuzzleSolver before it is returned.

const SYMBOLS := {"category:plant": "leaf", "category:tool": "cross", "category:keepsake": "star", "category:stationery": "line",
	"material:wood": "rings", "material:paper": "line", "material:clay": "dots", "material:metal": "cross"}
const LABELS := {"category:plant": "container.plants", "category:tool": "container.tools", "category:keepsake": "container.keepsakes",
	"category:stationery": "container.stationery", "material:wood": "container.wood", "material:paper": "container.paper", "material:clay": "container.clay"}

## difficulty 1..4: more drawers, more objects, deeper piles.
static func generate(content: Content, seed_value: int, difficulty: int = 2, page_id: String = "quiet_garden") -> Dictionary:
	for attempt in 12:
		var lvl := _attempt(content, seed_value * 31 + attempt, difficulty, page_id)
		if lvl.is_empty():
			continue
		var rt := PuzzleRuntime.new().setup(lvl, func(id): return content.tags_of(id))
		var solver := PuzzleSolver.new()
		var path := solver.solve(rt)
		if solver.last_solved and not path.is_empty():
			lvl["min_moves"] = path.size()
			lvl["stamps"] = {"two": path.size() + 3, "three": path.size()}
			return lvl
	return {}

static func _attempt(content: Content, seed_value: int, difficulty: int, page_id: String) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var d: int = clampi(difficulty, 1, 4)
	var use_material := rng.randf() < 0.35
	var rules := LABELS.keys().filter(func(r): return r.begins_with("material:") == use_material)
	# group sortable items by rule
	var groups := {}
	for id in content.items:
		var it: Dictionary = content.items[id]
		if it.get("kind", "") != "sortable":
			continue
		for r in rules:
			if it.tags.has(r):
				if not groups.has(r):
					groups[r] = []
				groups[r].append(id)
	var usable := groups.keys().filter(func(r): return groups[r].size() >= 2)
	if usable.size() < 2:
		return {}
	_shuffle(usable, rng)
	var k: int = min(usable.size(), 2 + (d + 1) / 2)
	var containers := []
	var solution := []   # item ids in solution order, grouped later
	var n := 0
	for ci in k:
		var rule: String = usable[ci]
		var pool: Array = groups[rule].duplicate()
		_shuffle(pool, rng)
		var cnt: int = min(pool.size(), 2 + (1 if d >= 2 else 0))
		containers.append({"id": "c%d" % ci, "accepts": [rule], "capacity": cnt, "label_key": LABELS[rule], "symbol": SYMBOLS.get(rule, "line")})
		for j in cnt:
			n += 1
			solution.append({"iid": "o%02d" % n, "item": pool[j]})
	_shuffle(solution, rng)   # the order the player will place them
	var depth: int = clampi(1 + d / 3, 1, 2)
	var pile_count: int = max(2, int(ceil(float(solution.size()) / depth)))
	var piles := []
	for i in pile_count:
		piles.append([])
	# push in reverse solution order so earlier solution steps end up on top
	var idx := solution.size() - 1
	var p := 0
	while idx >= 0:
		piles[p % pile_count].append(solution[idx].iid)
		p += 1
		idx -= 1
	var objects := []
	for s in solution:
		objects.append({"instance_id": s.iid, "item_id": s.item})
	return {"id": "gen_%d" % seed_value, "page_id": page_id, "type": "stack_sort" if depth > 1 else "basic_sort", "difficulty": d,
		"containers": containers, "objects": objects, "tray": 0, "rewards": [{"type": "ink", "amount": 3 + d}], "hint_key": "hint.generic",
		"piles": piles, "generated": true}

static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
