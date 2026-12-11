class_name JobGenerator
extends RefCounted
## Seeded, deterministic puzzle generators for every garden job type. Same (type, seed, difficulty, twist) gives
## the same board. Every result is checked by the type's own validator and a solver or proof before it is returned;
## an unsolvable or invalid attempt is thrown away and the next attempt (derived from the same seed) is used.
## difficulty: 1..4. twist: 0..3 = mild extra rules that unlock with progress (see docs/GENERATORS.md).
## Generated boards carry generated=true and pay a small ink reward only; hand-made levels stay the early curriculum.

const TYPES := ["water_path", "tool_repair", "pattern_plant", "route_connect", "spot_find", "memory_sequence", "nonogram", "word_garden", "merge_board", "vine_trail", "seed_rows", "shelf_order", "torn_page", "fair_scales", "exact_change"]
const ATTEMPTS := 40
const TOOLS := ["rake", "trowel", "watering_can", "garden_gloves", "clay_pot", "feather_duster", "paste_pot", "letter_opener"]
const RESIDENTS := ["pip", "marmalade", "bramble", "wren", "quill"]
const COLORS := ["ink", "clay", "leaf", "sky", "sun"]
const SPOT_SHAPES := [["lantern", "sun"], ["blade", "pencil"], ["heart", "rose"], ["pencil", "sun"], ["gloves", "rose"], ["card", "sky"],
	["key", "sun"], ["can", "sky"], ["stamp", "rose"], ["book", "leaf"], ["frame", "wood"], ["bird", "clay"]]
const CLUTTER := [["flower", "rose"], ["mushroom", "clay"], ["flower", "sky"], ["leaf", "leaf"], ["flower", "sun"], ["twigs", "wood"], ["scraps", "pencil"]]
const MERGE_CHAIN := {"seed_packet": "sprout_pot", "sprout_pot": "flower_pot", "flower_pot": "garden_basket", "twig_bundle": "plank_stack",
	"plank_stack": "small_stool", "small_stool": "garden_bench", "paper_scraps": "folded_note", "folded_note": "sketch_map", "sketch_map": "illustrated_sign"}
const MERGE_ROOTS := ["seed_packet", "twig_bundle", "paper_scraps"]
const HINTS := {"water_path": "hint.water_plain", "tool_repair": "hint.tool_plain", "pattern_plant": "hint.plant_copy", "route_connect": "hint.route_plain", "vine_trail": "hint.vine_plain", "seed_rows": "hint.seed_plain", "shelf_order": "hint.shelf_plain", "torn_page": "hint.torn_plain", "fair_scales": "hint.scales_plain", "exact_change": "hint.change_plain",
	"spot_find": "hint.spot_plain", "memory_sequence": "hint.chime_plain", "nonogram": "hint.nono_plain", "word_garden": "hint.word_plain", "merge_board": "hint.merge_plain"}


static func level_id(type: String, seed_value: int, difficulty: int, twist: int) -> String:
	return "gen_%s_%d_%d_%d" % [type, seed_value, difficulty, twist]

## Returns a valid level dictionary, or {} if no attempt validated (callers fall back to a hand-made replay).
static func generate(type: String, seed_value: int, difficulty: int = 1, twist: int = 0, extra_ar_words: Array = []) -> Dictionary:
	var d := clampi(difficulty, 1, 4)
	var tw := clampi(twist, 0, 3)
	for attempt in ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value * 7919 + attempt * 104729 + hash(type)
		var lv: Dictionary = {}
		match type:
			"water_path": lv = _water(rng, d, tw)
			"tool_repair": lv = _tool(rng, d, tw)
			"pattern_plant": lv = _plant(rng, d, tw)
			"route_connect": lv = _route(rng, d, tw)
			"spot_find": lv = _spot(rng, d, tw)
			"memory_sequence": lv = _chime(rng, d, tw)
			"nonogram": lv = _nono(rng, d, tw)
			"word_garden": lv = _word(rng, d, tw, extra_ar_words)
			"merge_board": lv = _merge(rng, d, tw)
			"vine_trail": lv = _vine(rng, d, tw)
			"seed_rows": lv = _seed(rng, d, tw)
			"shelf_order": lv = _shelf(rng, d, tw)
			"torn_page": lv = _torn(rng, d, tw)
			"fair_scales": lv = _scales(rng, d, tw)
			"exact_change": lv = _change(rng, d, tw)
		if lv.is_empty():
			continue
		lv["id"] = level_id(type, seed_value, d, tw)
		lv["type"] = type
		lv["difficulty"] = d
		lv["twist"] = tw
		lv["generated"] = true
		lv["rewards"] = [{"type": "ink", "amount": 3}]
		lv["hint_key"] = lv.get("hint_key", HINTS[type])
		if verify(lv):
			return lv
	return {}

## Validator plus an independent solvability check for the type.
static func verify(lv: Dictionary) -> bool:
	match lv.type:
		"water_path":
			return WaterLogic.validate(lv).is_empty() and not WaterLogic.solve(lv).is_empty()
		"tool_repair":
			return ToolLogic.validate(lv).is_empty() and not ToolLogic.solve(lv, lv.state).is_empty()
		"pattern_plant":
			return PlantLogic.validate(lv).is_empty()
		"route_connect":
			return RouteLogic.validate(lv).is_empty()
		"spot_find":
			return SpotLogic.validate(lv).is_empty()
		"memory_sequence":
			return ChimeLogic.validate(lv).is_empty()
		"nonogram":
			return NonoLogic.validate(lv).is_empty()
		"word_garden":
			return WordLogic.validate(lv).is_empty()
		"merge_board":
			return MergeLogic.validate(lv).is_empty()
		"vine_trail":
			return VineLogic.validate(lv).is_empty() and not VineLogic.complete(lv, VineLogic.new_path(lv)).is_empty()
		"seed_rows":
			return SeedLogic.validate(lv).is_empty() and not SeedLogic.solve(lv.given, int(lv.n)).is_empty()
		"shelf_order":
			return ShelfLogic.validate(lv).is_empty()
		"torn_page":
			return TornLogic.validate(lv).is_empty()
		"fair_scales":
			return ScalesLogic.validate(lv).is_empty()
		"exact_change":
			return ChangeLogic.validate(lv).is_empty()
	return false

static func _pick(rng: RandomNumberGenerator, arr: Array):
	return arr[rng.randi() % arr.size()]

static func _shuffle(rng: RandomNumberGenerator, arr: Array) -> Array:
	var a := arr.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
	return a

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

## Random self-avoiding walk of up to `length` cells from `start` over free cells.
static func _walk(rng: RandomNumberGenerator, cols: int, rows: int, start: Vector2i, length: int, blocked: Dictionary) -> Array:
	var path := [start]
	var seen := {start: true}
	while path.size() < length:
		var head: Vector2i = path[path.size() - 1]
		var opts := []
		for dd in DIRS:
			var c: Vector2i = head + dd
			if c.x >= 0 and c.y >= 0 and c.x < cols and c.y < rows and not seen.has(c) and not blocked.has(c):
				opts.append(c)
		if opts.is_empty():
			break
		var nx: Vector2i = _pick(rng, opts)
		path.append(nx)
		seen[nx] = true
	return path

# ---------------------------------------------------------------- water
static func _water(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var cols := 5 + d
	var rows := 4 + (d + 1) / 2
	var want := 6 + 3 * d
	var start := Vector2i(rng.randi() % cols, rng.randi() % rows)
	var path := _walk(rng, cols, rows, start, want, {})
	if path.size() < want - 2:
		return {}
	var inner := path.slice(1)
	inner = _shuffle(rng, inner)
	var n_plants := mini(inner.size(), 1 + d + (1 if tw >= 2 else 0))
	var plants := []
	for i in n_plants:
		plants.append([inner[i].x, inner[i].y])
	var on_path := {}
	for c in path:
		on_path[c] = true
	var free := []
	for y in rows:
		for x in cols:
			if not on_path.has(Vector2i(x, y)):
				free.append(Vector2i(x, y))
	free = _shuffle(rng, free)
	var n_rocks := mini(free.size(), int(cols * rows * (0.12 + 0.05 * tw)) + d)
	var rocks := []
	for i in n_rocks:
		rocks.append([free[i].x, free[i].y])
	var lv := {"cols": cols, "rows": rows, "spring": [start.x, start.y], "plants": plants, "rocks": rocks}
	var sol := WaterLogic.solve(lv)
	if sol.is_empty():
		return {}
	lv["min_steps"] = sol.size() - 1
	var sp := []
	for c in sol:
		sp.append([c.x, c.y])
	lv["solution"] = sp
	return lv

# ---------------------------------------------------------------- tool repair
static func _tool(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var size := 2 if d == 1 and tw == 0 else 3
	var lv := {"cols": size, "rows": size, "tool": _pick(rng, TOOLS)}
	var state := ToolLogic.goal(lv)
	var moves := 6 + 5 * d + 3 * tw if size == 3 else 8
	var last := -1
	for i in moves:
		var opts: Array = ToolLogic.movable(lv, state).filter(func(m): return m != last)
		var m: int = _pick(rng, opts)
		var z: int = state.find(0)
		state = ToolLogic.apply(lv, state, m)
		last = z
	lv["state"] = state
	var sol := ToolLogic.solve(lv, state)
	var floor_moves: int = 3 if size == 2 else int([0, 6, 10, 14, 18][d])
	if sol.size() < floor_moves:
		return {}
	lv["min_moves"] = sol.size()
	return lv

# ---------------------------------------------------------------- pattern planting
static func _plant(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var dims: Array = [[3, 3], [3, 3], [4, 3], [4, 4]][d - 1]
	var cols: int = dims[0]
	var rows: int = dims[1]
	var types := mini(2 + d / 2 + (1 if tw >= 1 else 0), 4)
	var rules := ["copy"]
	if d >= 3 or tw >= 1:
		rules.append("mirror")
	if (d >= 4 or tw >= 2) and cols == rows:
		rules.append("rotate")
	var rule: String = _pick(rng, rules)
	var sketch := []
	var kinds_used := {}
	for i in cols * rows:
		if rng.randf() < 0.6:
			var k := 1 + rng.randi() % types
			sketch.append(k)
			kinds_used[k] = true
		else:
			sketch.append(0)
	if kinds_used.size() < mini(types, 2) or sketch.count(0) == sketch.size():
		return {}
	var filled := cols * rows - sketch.count(0)
	if filled < 3:
		return {}
	var lv := {"cols": cols, "rows": rows, "rule": rule, "types": types, "sketch": sketch, "memory": (d >= 4 or tw >= 3), "min_moves": filled}
	lv["hint_key"] = "hint.plant_" + rule
	return lv

# ---------------------------------------------------------------- route connect
static func _route(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var n: int = [5, 5, 6, 7][d - 1]
	var cols := n
	var rows: int = n if d < 4 else n - 1
	var pairs_n := mini(2 + d + (1 if tw >= 1 else 0), RouteLogic.KINDS.size())
	var used := {}
	var pairs := []
	var solution := {}
	var cells := []
	for y in rows:
		for x in cols:
			cells.append(Vector2i(x, y))
	for color in range(1, pairs_n + 1):
		var done := false
		for _try in 30:
			var s: Vector2i = _pick(rng, cells)
			if used.has(s):
				continue
			var path := _walk(rng, cols, rows, s, 4 + rng.randi() % (3 + d), used)
			if path.size() < 4:
				continue
			for c in path:
				used[c] = true
			pairs.append({"color": color, "a": [path[0].x, path[0].y], "b": [path[path.size() - 1].x, path[path.size() - 1].y]})
			var sp := []
			for c in path:
				sp.append([c.x, c.y])
			solution[str(color)] = sp
			done = true
			break
		if not done:
			return {}
	return {"cols": cols, "rows": rows, "pairs": pairs, "solution": solution, "min_moves": pairs.size()}

# ---------------------------------------------------------------- spot and find
static func _spot(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var asp := 2.2
	var n_t := mini(2 + d + (1 if tw >= 2 else 0), 6)
	var shapes := _shuffle(rng, SPOT_SHAPES)
	var targets := []
	var tpos := []
	for i in n_t:
		var ok := false
		for _try in 60:
			var p := Vector2(rng.randf_range(0.08, 0.92), rng.randf_range(0.12, 0.88))
			var far := true
			for q in tpos:
				if Vector2((p.x - q.x) * asp, p.y - q.y).length() < SpotLogic.HIT_RADIUS * 2.6:
					far = false
			if far:
				tpos.append(p)
				ok = true
				break
		if not ok:
			return {}
		targets.append({"shape": shapes[i][0], "color": shapes[i][1], "pos": [snappedf(tpos[i].x, 0.001), snappedf(tpos[i].y, 0.001)]})
	var tshapes := {}
	for t in targets:
		tshapes[t.shape] = true
	var clutter := []
	var n_c := 34 + 14 * d + 8 * tw
	var tries := 0
	while clutter.size() < n_c and tries < n_c * 20:
		tries += 1
		var p := Vector2(rng.randf_range(0.04, 0.96), rng.randf_range(0.06, 0.94))
		var bad := false
		for q in tpos:
			if Vector2((p.x - q.x) * asp, p.y - q.y).length() < 0.09:
				bad = true
		if bad:
			continue
		var c: Array = _pick(rng, CLUTTER)
		clutter.append({"shape": c[0], "color": c[1], "pos": [snappedf(p.x, 0.001), snappedf(p.y, 0.001)], "z": 1})
	return {"targets": targets, "clutter": clutter, "aspect": asp, "min_moves": n_t}

# ---------------------------------------------------------------- wind chimes
static func _chime(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var pads := mini(3 + d / 2 + (1 if tw >= 1 else 0), 6)
	var length := pads + d + tw
	var seq := []
	for i in length:
		var opts := []
		for p in pads:
			if seq.size() >= 2 and seq[seq.size() - 1] == p and seq[seq.size() - 2] == p:
				continue
			opts.append(p)
		seq.append(_pick(rng, opts))
	return {"pads": pads, "sequence": seq, "min_moves": seq.size()}

# ---------------------------------------------------------------- nonogram
static func _nono(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var dims: Array = [[5, 5], [6, 6], [7, 7], [8, 7]][d - 1]
	var w: int = dims[0] + (1 if tw >= 3 and dims[0] < 9 else 0)
	var h: int = dims[1]
	var rows := []
	for y in h:
		var half := []
		for x in (w + 1) / 2:
			half.append(rng.randf() < 0.58)
		var s := ""
		for x in w:
			var src: int = x if x < (w + 1) / 2 else w - 1 - x
			s += "#" if half[src] else "."
		rows.append(s)
	var filled := 0
	for r in rows:
		filled += String(r).count("#")
	if filled < w * h / 3:
		return {}
	var lv := {"rows": rows, "resident": _pick(rng, RESIDENTS), "color": _pick(rng, COLORS), "min_moves": filled}
	return lv

# ---------------------------------------------------------------- word garden
static func _bank_words(locale: String, extra: Array) -> Array:
	var out: Array = WordLogic.bank(locale).duplicate()
	for w in extra:
		if not out.has(w):
			out.append(w)
	return out

static func _spellable(letters: Array, w: String) -> bool:
	return WordLogic.can_spell(letters, w)

static func _word_set(rng: RandomNumberGenerator, words: Array, d: int, tw: int) -> Dictionary:
	var min_base := 3 + d / 2
	var bases := words.filter(func(w): return w.length() >= min_base and w.length() <= 3 + d + 1 and w.length() <= 7)
	if bases.is_empty():
		return {}
	# a small dictionary can pick a base whose letters spell almost nothing: try a few before giving up, so a
	# language with a modest word list still gets boards at every difficulty
	var base := ""
	var letters := []
	var sub := []
	var n_t := mini(2 + d, 6)
	for attempt in mini(bases.size(), 12):
		var cand: String = _pick(rng, bases)
		var cl := []
		for i in cand.length():
			cl.append(cand[i])
		cl = _shuffle(rng, cl)
		var csub := words.filter(func(w): return w.length() >= WordLogic.MIN_LEN and _spellable(cl, w) and w != cand)
		if 1 + csub.size() < 3:
			continue
		base = cand
		letters = cl
		sub = _shuffle(rng, csub)
		if 1 + sub.size() >= n_t:
			break
	if base == "":
		return {}
	var targets := [base]
	for w in sub:
		if targets.size() >= n_t:
			break
		targets.append(w)
	if targets.size() < 3:
		return {}
	var extras := []
	var cap := maxi(0, 3 - tw)
	for w in sub:
		if extras.size() >= cap:
			break
		if not targets.has(w):
			extras.append(w)
	targets.sort_custom(func(a, b): return a.length() > b.length())
	return {"letters": letters, "targets": targets, "extras": extras}

static func _word(rng: RandomNumberGenerator, d: int, tw: int, extra: Array) -> Dictionary:
	# one set per language in the manifest. A board must be playable in every language the game ships: if one
	# language's dictionary cannot make a board, the generator gives up and the caller replays a hand-made level,
	# rather than handing an Arabic player a board of Latin letters
	var sets := {}
	for code in Locales.codes():
		var s := _word_set(rng, _bank_words(code, extra), d, tw)
		if s.is_empty():
			return {}
		sets[code] = s
	var first: Dictionary = sets[Locales.primary()]
	return {"sets": sets, "min_moves": first.targets.size()}

# ---------------------------------------------------------------- merge basket
static func _merge(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var roots := _shuffle(rng, MERGE_ROOTS)
	var n_goals := 1 if (d <= 2 and tw == 0) else 2
	var goals := {}
	var queue := []
	for g in n_goals:
		var depth := 2 if (d <= 2 or g == 1) else 3
		if d == 4 and g == 0:
			depth = 3
		var item: String = roots[g]
		for k in depth:
			item = MERGE_CHAIN[item]
		goals[item] = 1
		for k in int(pow(2, depth)):
			queue.append(roots[g])
	if tw >= 2 and n_goals == 1:
		goals[MERGE_CHAIN[roots[1]]] = 1
		for k in 2:
			queue.append(roots[1])
	for k in rng.randi() % 3:
		queue.append(_pick(rng, roots))   # spare pieces
	queue = _shuffle(rng, queue)
	var lv := {"cols": 4 + (rng.randi() % 2), "rows": 3, "next": MERGE_CHAIN.duplicate(), "queue": queue, "goals": goals}
	lv["min_moves"] = _greedy_steps(lv)
	if lv.min_moves <= 0:
		return {}
	return lv

static func _greedy_steps(level: Dictionary) -> int:
	var board := MergeLogic.new_board(level)
	var dealt := 0
	var steps := 0
	for i in 400:
		if MergeLogic.is_solved(level, board):
			return steps
		var pair := MergeLogic.find_pair(level, board)
		if not pair.is_empty():
			MergeLogic.merge(level, board, pair[0], pair[1])
			steps += 1
			continue
		if MergeLogic.peek(level, dealt) != "" and board.find("") >= 0:
			MergeLogic.deal(level, board, dealt)
			dealt += 1
			steps += 1
			continue
		return -1
	return -1


# ---------------------------------------------------------------- vine trail
const VINE_SIZES := [[4, 4, 11], [5, 5, 16], [5, 6, 21], [6, 6, 26]]
static func _vine(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var sz: Array = VINE_SIZES[d - 1]
	var cols: int = sz[0]
	var rows: int = sz[1]
	var target: int = mini(sz[2] + 2 * tw, cols * rows)
	var best: Array = []
	for _try in 80:
		var start := Vector2i(rng.randi() % cols, rng.randi() % rows)
		var path := _walk(rng, cols, rows, start, target, {})
		if path.size() > best.size():
			best = path
		if best.size() >= target:
			break
	if best.size() < target - 1:
		return {}
	var open := {}
	var sol := []
	for c in best:
		open[c.y * cols + c.x] = true
		sol.append(c.y * cols + c.x)
	var blocked := []
	for i in cols * rows:
		if not open.has(i):
			blocked.append(i)
	return {"cols": cols, "rows": rows, "blocked": blocked, "start": sol[0], "solution": sol, "min_moves": 1}

# ---------------------------------------------------------------- seed rows
const SEED_PLAN := [[3, 5], [4, 8], [4, 10], [5, 14]]   # size, empty cells wanted
static func _seed(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var plan: Array = SEED_PLAN[d - 1]
	var n: int = plan[0]
	var want: int = plan[1] + (1 if tw >= 1 else 0)
	var rows := _shuffle(rng, range(n))
	var cols := _shuffle(rng, range(n))
	var syms := _shuffle(rng, range(1, n + 1))
	var sol := []
	for y in n:
		for x in n:
			sol.append(syms[(rows[y] + cols[x]) % n])
	var given := sol.duplicate()
	var order := _shuffle(rng, range(n * n))
	var empties := 0
	for i in order:
		if empties >= want:
			break
		var keep: int = given[i]
		given[i] = 0
		if SeedLogic.count_solutions(given, n, 2) == 1:
			empties += 1
		else:
			given[i] = keep
	if empties < want - 2:
		return {}
	return {"n": n, "given": given, "solution": sol, "min_moves": empties}


# ---------------------------------------------------------------- shelf order
static func _shelf(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var n: int = [3, 4, 5, 6][d - 1]
	var sol := _shuffle(rng, range(1, n + 1))
	var start := sol.duplicate()
	for _try in 20:
		start = _shuffle(rng, sol)
		if start != sol:
			break
	if start == sol:
		return {}
	var pool := []
	for i in n:
		for j in range(i + 1, n):
			pool.append({"t": "left", "a": sol[i], "b": sol[j]})
			if j == i + 1:
				pool.append({"t": "next", "a": sol[i], "b": sol[j]} if rng.randi() % 2 == 0 else {"t": "next", "a": sol[j], "b": sol[i]})
	if tw < 2:
		pool.append({"t": "first", "a": sol[0]})
		pool.append({"t": "last", "a": sol[n - 1]})
	pool = _shuffle(rng, pool)
	var clues := []
	for c in pool:
		clues.append(c)
		if ShelfLogic.count_solutions(n, clues, 2) == 1:
			break
	if ShelfLogic.count_solutions(n, clues, 2) != 1:
		return {}
	# drop clues that turned out to be redundant
	var k := 0
	while k < clues.size():
		var without := clues.duplicate()
		without.remove_at(k)
		if clues.size() > 2 and ShelfLogic.count_solutions(n, without, 2) == 1:
			clues = without
		else:
			k += 1
	var colors := []
	var cols := _shuffle(rng, ShelfLogic.COLORS)
	for i in n:
		colors.append(cols[i])
	return {"n": n, "colors": colors, "clues": clues, "start": start, "solution": sol, "min_moves": ShelfLogic.swaps_needed(start, sol)}

# ---------------------------------------------------------------- torn page
const TORN_SIZES := [[2, 2], [3, 2], [3, 3], [4, 3]]
static func _torn(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var sz: Array = TORN_SIZES[d - 1]
	var n: int = sz[0] * sz[1]
	var shapes := _shuffle(rng, TornLogic.SHAPES).slice(0, n)
	var slots := range(n)
	if d >= 2:
		slots = _shuffle(rng, range(n))
	var rots := []
	var turned_n := maxi(2, n / 2 + tw)
	var order := _shuffle(rng, range(n))
	for i in n:
		rots.append(0)
	for k in mini(turned_n, n):
		rots[order[k]] = 1 + rng.randi() % 3
	var st := {"slots": slots, "rots": rots}
	if TornLogic.is_solved(st):
		return {}
	return {"cols": sz[0], "rows": sz[1], "shapes": shapes, "slots": slots, "rots": rots, "min_moves": TornLogic.min_moves_of(st)}

# ---------------------------------------------------------------- fair scales
static func _scales(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var n: int = [4, 5, 6, 7][d - 1]
	var mx: int = [6, 9, 12, 15][d - 1]
	var weights := []
	for i in n:
		weights.append(1 + rng.randi() % mx)
	var sol := []
	var right := 0
	var left := 0
	var used_right := 0
	for i in n:
		var r := rng.randi() % 3
		if d == 1 and r == 2:
			r = 1
		if tw == 0 and d == 2 and r == 2 and left > 0:
			r = 1
		sol.append(r)
		if r == 1:
			right += weights[i]
			used_right += 1
		elif r == 2:
			left += weights[i]
	var fixed := right - left
	if used_right == 0 or fixed < 1 or fixed > 40 or sol.count(0) == 0:
		return {}
	if d >= 3 and sol.count(2) == 0:
		return {}
	var lv := {"fixed": fixed, "weights": weights, "solution": sol, "min_moves": ScalesLogic.cost_of(sol)}
	# The board is only the puzzle it claims to be if its stored answer is the cheapest balance, so store that
	# balance rather than the one the dice happened to draw. A pan that balances in a tap or two is not a puzzle.
	var cheap := ScalesLogic.cheapest(lv)
	if int(cheap.cost) < 3:
		return {}
	if int(cheap.cost) != ScalesLogic.cost_of(sol):
		lv["solution"] = cheap.state
		lv["min_moves"] = int(cheap.cost)
	return lv

# ---------------------------------------------------------------- exact change
const CHANGE_SETS := [
	[[1, 2, 5], [1, 2, 4], [1, 3, 5], [1, 2, 3]],
	[[1, 3, 4], [1, 3, 5], [1, 4, 5], [1, 2, 5]],
	[[1, 4, 6], [1, 3, 7], [1, 5, 6], [1, 4, 7]],
	[[1, 3, 5, 9], [1, 4, 6, 9], [1, 3, 6, 10], [1, 5, 8, 9]],
]
static func _change(rng: RandomNumberGenerator, d: int, tw: int) -> Dictionary:
	var coins: Array = _pick(rng, CHANGE_SETS[d - 1])
	var hi: int = 18 + 8 * d + 4 * tw
	var m := ChangeLogic.min_coins(coins, hi)
	var pick := -1
	for _try in 200:
		var tgt: int = 7 + rng.randi() % (hi - 6)
		if d >= 2 and ChangeLogic.greedy_count(coins, tgt) <= int(m[tgt]):
			continue
		pick = tgt
		break
	if pick < 0:
		return {}
	var opt: int = m[pick]
	var slack: int = [2, 1, 1, 0][d - 1]
	return {"coins": coins, "target": pick, "limit": opt + slack, "opt": opt, "min_moves": opt}
