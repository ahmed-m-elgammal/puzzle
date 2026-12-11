class_name PlaytestPlayers
extends RefCounted
## A bot's hands. One player per puzzle type: it plays a level to the end using only moves the game's
## own rules accept, and reports what it did. No scene tree, no UI, no input events.
##
## Each player returns {ok, moves, min, errors, softlocks, notes}. `moves` is counted in the unit the
## level's own min_moves uses, so a player that beats or misses min_moves is a data bug the bot can name.

const MOVE_CAP := 600

static func blank() -> Dictionary:
	return {"ok": false, "moves": 0, "min": 0, "errors": [], "softlocks": [], "notes": []}

static func _done(r: Dictionary) -> Dictionary:
	r.ok = (r.errors as Array).is_empty()
	return r

## Content validation for the level's own type, so a broken level is named before it is played.
static func validate_for(level: Dictionary) -> Array:
	match str(level.get("type", "")):
		"water_path": return WaterLogic.validate(level)
		"tool_repair": return ToolLogic.validate(level)
		"pattern_plant": return PlantLogic.validate(level)
		"route_connect": return RouteLogic.validate(level)
		"spot_find": return SpotLogic.validate(level)
		"memory_sequence": return ChimeLogic.validate(level)
		"nonogram": return NonoLogic.validate(level)
		"word_garden": return WordLogic.validate(level)
		"merge_board": return MergeLogic.validate(level)
		"vine_trail": return VineLogic.validate(level)
		"seed_rows": return SeedLogic.validate(level)
		"shelf_order": return ShelfLogic.validate(level)
		"torn_page": return TornLogic.validate(level)
		"fair_scales": return ScalesLogic.validate(level)
		"exact_change": return ChangeLogic.validate(level)
	return []

## The stamps the level's own rules give for the bot's line of play. A perfect line must earn three;
## anything less means the level's best play is out of reach of its own stamp thresholds.
static func best_stamps(level: Dictionary, moves: int) -> int:
	match str(level.get("type", "")):
		"water_path": return WaterLogic.stamps_for(level, moves)
		"tool_repair": return ToolLogic.stamps_for(level, moves)
		"pattern_plant": return PlantLogic.stamps_for(level, moves)
		"route_connect": return RouteLogic.stamps_for(level, moves)
		"spot_find": return SpotLogic.stamps_for(level, 0)
		"memory_sequence": return ChimeLogic.stamps_for(1)
		"nonogram": return NonoLogic.stamps_for(0)
		"word_garden": return WordLogic.stamps_for(0)
		"merge_board": return MergeLogic.stamps_for(0)
		"vine_trail": return VineLogic.stamps_for(level, 1)
		"seed_rows": return SeedLogic.stamps_for(level, moves)
		"shelf_order": return ShelfLogic.stamps_for(level, moves)
		"torn_page": return TornLogic.stamps_for(level, moves)
		"fair_scales": return ScalesLogic.stamps_for(level, moves)
		"exact_change": return ChangeLogic.stamps_for(level, moves)
	return -1

## Every player, dispatched on the level's own type field.
static func play(level: Dictionary, content: Content) -> Dictionary:
	match str(level.get("type", "")):
		"basic_sort", "stack_sort", "limited_tray":
			return sort_board(level, content)
		"water_path": return water(level)
		"tool_repair": return tool(level)
		"pattern_plant": return plant(level)
		"route_connect": return route(level)
		"spot_find": return spot(level)
		"memory_sequence": return chime(level)
		"nonogram": return nono(level)
		"word_garden": return word(level)
		"merge_board": return merge(level)
		"vine_trail": return vine(level)
		"seed_rows": return seed_rows(level)
		"shelf_order": return shelf(level)
		"torn_page": return torn(level)
		"fair_scales": return scales(level)
		"exact_change": return change(level)
	var r := blank()
	r.errors.append("no player for type %s" % str(level.get("type", "?")))
	return _done(r)

# ---------------------------------------------------------------- sorting boards
## The main puzzle: objects sit in piles, the player moves them into containers that accept their tags.
## Played with the shipped breadth-first solver, then every move is replayed through the runtime to prove
## the rules accept the winning line and that no move on it strands the board.
static func sort_board(level: Dictionary, content: Content) -> Dictionary:
	var r := blank()
	var lookup := func(id): return content.tags_of(id)
	var rt := PuzzleRuntime.new().setup(level, lookup)
	if rt.completed:
		r.errors.append("%s starts complete" % str(level.id))
		return _done(r)
	var solver := PuzzleSolver.new()
	var path: Array = solver.solve(rt)
	if path.is_empty():
		r.errors.append("%s: the solver found no way to finish this board" % str(level.id))
		return _done(r)
	for mv in path:
		var chk: Dictionary = rt.check_tray(mv.obj) if mv.to == "@tray" else rt.check_place(mv.obj, mv.to)
		if not chk.ok:
			r.errors.append("%s: solver used an illegal move %s -> %s (%s)" % [str(level.id), str(mv.obj), str(mv.to), str(chk.reason)])
			return _done(r)
		var res: Dictionary = rt.to_tray(mv.obj) if mv.to == "@tray" else rt.place(mv.obj, mv.to)
		if not res.ok:
			r.errors.append("%s: the runtime refused a move the checker allowed" % str(level.id))
			return _done(r)
		r.moves += 1
		if res.completed_now and r.moves != path.size():
			r.errors.append("%s: completed at move %d of %d" % [str(level.id), r.moves, path.size()])
		if r.moves < path.size():
			var probe := PuzzleSolver.new()
			var rest: Array = probe.solve(rt.clone())
			if rest.is_empty():
				r.softlocks.append("%s: move %d (%s -> %s) leaves a board that cannot be finished" % [str(level.id), r.moves, str(mv.obj), str(mv.to)])
	if not rt.completed:
		r.errors.append("%s: every move was played and the board is not complete" % str(level.id))
	r.min = path.size()
	return _done(r)

# ---------------------------------------------------------------- watering paths
static func water(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var full: Array = WaterLogic.solve(level)
	if full.is_empty():
		r.errors.append("%s: no route waters every plant" % id)
		return _done(r)
	var path := [WaterLogic.spring(level)]
	for k in range(1, full.size()):
		var c: Vector2i = full[k]
		var why: String = WaterLogic.step_reason(level, path, c)
		if why != "":
			r.errors.append("%s: step %d refused (%s)" % [id, k, why])
			return _done(r)
		path.append(c)
		r.moves += 1
		if WaterLogic.is_complete(level, path) and k < full.size() - 1:
			r.errors.append("%s: complete at step %d of %d" % [id, k, full.size() - 1])
		if k < full.size() - 1 and WaterLogic.solve(level, path).is_empty():
			r.softlocks.append("%s: step %d is a dead end" % [id, k])
	if not WaterLogic.is_complete(level, path):
		r.errors.append("%s: route ran out without watering every plant" % id)
	var stored: Array = level.get("solution", [])
	if stored.is_empty():
		r.errors.append("%s: no stored route" % id)
	else:
		var p2 := [WaterLogic.cell(stored[0])]
		if p2[0] != WaterLogic.spring(level):
			r.errors.append("%s: stored route does not begin at the spring" % id)
		for k in range(1, stored.size()):
			var c2 := WaterLogic.cell(stored[k])
			if WaterLogic.step_reason(level, p2, c2) != "":
				r.errors.append("%s: stored route step %d is illegal" % [id, k])
				break
			p2.append(c2)
		if not WaterLogic.is_complete(level, p2):
			r.errors.append("%s: stored route misses a plant" % id)
		if int(level.min_steps) != stored.size() - 1:
			r.errors.append("%s: min_steps %d but the stored route takes %d" % [id, int(level.min_steps), stored.size() - 1])
	r.min = int(level.min_steps)
	if r.moves < r.min:
		r.errors.append("%s: played in %d steps, min_steps claims %d" % [id, r.moves, r.min])
	return _done(r)

# ---------------------------------------------------------------- tool repair (sliding pieces)
static func tool(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var st: Array = []
	for v in level.state:
		st.append(int(v))
	var moves: Array = ToolLogic.solve(level, st)
	if moves.is_empty():
		r.errors.append("%s: the pieces cannot be slid into order" % id)
		return _done(r)
	for idx in moves:
		if not ToolLogic.movable(level, st).has(int(idx)):
			r.errors.append("%s: piece %d is not beside the gap" % [id, int(idx)])
			return _done(r)
		st = ToolLogic.apply(level, st, int(idx))
		if st.is_empty():
			r.errors.append("%s: the rules refused a legal slide" % id)
			return _done(r)
		r.moves += 1
		if ToolLogic.is_solved(level, st) and r.moves != moves.size():
			r.errors.append("%s: solved at slide %d of %d" % [id, r.moves, moves.size()])
		if r.moves < moves.size() and ToolLogic.solve(level, st).is_empty():
			r.softlocks.append("%s: slide %d makes the board unsolvable" % [id, r.moves])
	if not ToolLogic.is_solved(level, st):
		r.errors.append("%s: not in order after every slide" % id)
	r.min = int(level.min_moves)
	if r.moves != r.min:
		r.errors.append("%s: fewest slides is %d but min_moves says %d" % [id, r.moves, r.min])
	return _done(r)

# ---------------------------------------------------------------- pattern planting
static func plant(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var t: Array = PlantLogic.target(level)
	var want := 0
	for v in t:
		if int(v) != 0:
			want += 1
	var bed: Array = PlantLogic.blank_bed(level)
	var planted := 0
	for i in t.size():
		if int(t[i]) == 0:
			continue
		bed = PlantLogic.plant(bed, i, int(t[i]))
		planted += 1
		if PlantLogic.is_solved(level, bed) and planted != want:
			r.errors.append("%s: solved after %d of %d flowers" % [id, planted, want])
	r.moves = planted
	r.min = int(level.min_moves)
	if not PlantLogic.is_solved(level, bed):
		r.errors.append("%s: the bed does not match the sketch's %s rule" % [id, str(level.get("rule", "copy"))])
	if planted != r.min:
		r.errors.append("%s: %d flowers to plant, min_moves says %d" % [id, planted, r.min])
	return _done(r)

# ---------------------------------------------------------------- route connect
static func route(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var paths := RouteLogic.blank(level)
	var strokes := 0
	for p in level.pairs:
		var c := int(p.color)
		var sol: Array = level.solution.get(str(c), [])
		if sol.size() < 2:
			r.errors.append("%s: colour %d has no stored path" % [id, c])
			continue
		var first := RouteLogic.idx(level, int(sol[0][0]), int(sol[0][1]))
		var began: Dictionary = RouteLogic.begin(level, paths, first)
		if began.is_empty():
			r.errors.append("%s: could not begin colour %d at its flower" % [id, c])
			continue
		paths = began.paths
		strokes += 1
		for k in range(1, sol.size()):
			var cell := RouteLogic.idx(level, int(sol[k][0]), int(sol[k][1]))
			var ext: Dictionary = RouteLogic.extend(level, paths, c, cell)
			if not ext.ok:
				r.errors.append("%s: colour %d step %d refused (%s)" % [id, c, k, str(ext.reason)])
				break
			paths = ext.paths
		if not RouteLogic.pair_linked(level, paths, c):
			r.errors.append("%s: colour %d never joined its two flowers" % [id, c])
	r.moves = strokes
	r.min = int(level.min_moves)
	if not RouteLogic.is_solved(level, paths):
		r.errors.append("%s: not every colour is joined" % id)
	if strokes != r.min:
		r.errors.append("%s: %d strokes drawn, min_moves says %d" % [id, strokes, r.min])
	return _done(r)

# ---------------------------------------------------------------- spot and find
static func spot(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var found := []
	for i in level.targets.size():
		var pos: Array = level.targets[i].pos
		var h := SpotLogic.hit(level, found, Vector2(float(pos[0]), float(pos[1])))
		if h != i:
			r.errors.append("%s: a tap on target %d registered as %d" % [id, i, h])
		found.append(i)
		r.moves += 1
		if SpotLogic.is_solved(level, found) and i != level.targets.size() - 1:
			r.errors.append("%s: solved after %d of %d taps" % [id, i + 1, level.targets.size()])
	if not SpotLogic.is_solved(level, found):
		r.errors.append("%s: every target tapped and the scene is not solved" % id)
	var near := 0
	for c in level.clutter:
		var p: Array = c.pos
		if SpotLogic.hit(level, [], Vector2(float(p[0]), float(p[1]))) >= 0:
			near += 1
	if near > 0:
		r.notes.append("%s: %d clutter pieces sit inside a target's tap radius (a tap on them counts as the target)" % [id, near])
	for corner in [Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0), Vector2(1.0, 0.0)]:
		if SpotLogic.hit(level, [], corner) >= 0:
			r.errors.append("%s: a tap in the corner %s counts as a target" % [id, str(corner)])
	r.min = int(level.min_moves)
	if r.moves != r.min:
		r.errors.append("%s: %d targets, min_moves says %d" % [id, r.moves, r.min])
	return _done(r)

# ---------------------------------------------------------------- memory sequence
static func chime(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var pos := 0
	var seq: Array = level.sequence
	for pad in seq:
		var res: Dictionary = ChimeLogic.press(level, pos, int(pad))
		if not res.ok:
			r.errors.append("%s: chime %d was refused at position %d" % [id, int(pad), pos])
			return _done(r)
		pos += 1
		r.moves += 1
		if res.done and pos != seq.size():
			r.errors.append("%s: marked done at chime %d of %d" % [id, pos, seq.size()])
		if not res.done and pos == seq.size():
			r.errors.append("%s: not marked done after the last chime" % id)
	var wrong := (int(seq[0]) + 1) % int(level.pads)
	if ChimeLogic.press(level, 0, wrong).ok:
		r.errors.append("%s: a wrong chime was accepted" % id)
	if ChimeLogic.press(level, seq.size(), 0).done == false:
		r.errors.append("%s: pressing past the end is not reported as done" % id)
	r.min = int(level.min_moves)
	if r.moves != r.min:
		r.errors.append("%s: %d chimes, min_moves says %d" % [id, r.moves, r.min])
	return _done(r)

# ---------------------------------------------------------------- nonogram
static func nono(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var g: Array = NonoLogic.solve_by_lines(level)
	var sol: Array = NonoLogic.solution(level)
	var unknown := 0
	for y in g.size():
		for x in (g[y] as Array).size():
			if int(g[y][x]) == -1:
				unknown += 1
	if unknown > 0:
		r.errors.append("%s: line logic leaves %d cells unknown, so the picture needs guessing" % [id, unknown])
	var cells: Array = NonoLogic.new_cells(level)
	var filled := 0
	var total: int = NonoLogic.filled_count(level)
	for y in sol.size():
		for x in (sol[y] as Array).size():
			if int(sol[y][x]) != 1:
				continue
			cells[y][x] = 1
			filled += 1
			r.moves += 1
			if NonoLogic.is_solved(level, cells) and filled != total:
				r.errors.append("%s: solved after %d of %d cells" % [id, filled, total])
	if not NonoLogic.is_solved(level, cells):
		r.errors.append("%s: every cell filled in and the picture is wrong" % id)
	r.min = int(level.min_moves)
	if filled != r.min:
		r.errors.append("%s: %d filled cells, min_moves says %d" % [id, filled, r.min])
	# a wrong fill is free to undo and never solves the picture
	var spare := -1
	for y in sol.size():
		for x in (sol[y] as Array).size():
			if int(sol[y][x]) == 0 and spare < 0:
				spare = y * (sol[y] as Array).size() + x
	if spare >= 0:
		var cells2: Array = NonoLogic.new_cells(level)
		var sy := spare / (sol[0] as Array).size()
		var sx := spare % (sol[0] as Array).size()
		cells2[sy][sx] = 1
		if NonoLogic.is_solved(level, cells2):
			r.errors.append("%s: one wrong cell solves the picture" % id)
		cells2[sy][sx] = 0
		if not NonoLogic.is_solved(level, cells2) == false:
			pass
	return _done(r)

# ---------------------------------------------------------------- word garden, both languages
static func word(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	for loc in ["en", "ar"]:
		if not level.get("sets", {}).has(loc):
			r.errors.append("%s has no %s word set" % [id, loc])
			continue
		var wset: Dictionary = WordLogic.set_for(level, loc)
		var letters: Array = wset.letters
		var targets: Array = wset.targets
		if targets.size() < 2:
			r.errors.append("%s %s has %d garden words" % [id, loc, targets.size()])
		var found := []
		var bonus := []
		for w in targets:
			if not WordLogic.can_spell(letters, str(w)):
				r.errors.append("%s %s: %s cannot be spelled from the letters" % [id, loc, str(w)])
			var res: Dictionary = WordLogic.try_word(wset, found, bonus, str(w))
			if res.kind != "target":
				r.errors.append("%s %s: the garden word %s was refused (%s)" % [id, loc, str(w), str(res.kind)])
			else:
				found.append(res.index)
			if WordLogic.is_solved(wset, found) and found.size() != targets.size():
				r.errors.append("%s %s: solved after %d of %d words" % [id, loc, found.size(), targets.size()])
		if not WordLogic.is_solved(wset, found):
			r.errors.append("%s %s: every garden word spelled and the board is not solved" % [id, loc])
		r.moves += targets.size()
		# The bank is the only dictionary this game has: every word in it that these letters can spell
		# must be accepted, whether the level lists it or not.
		var refused := []
		for w in WordLogic.bank(loc):
			var up := str(w).to_upper()
			if up.length() < WordLogic.MIN_LEN or not WordLogic.can_spell(letters, up):
				continue
			if WordLogic.try_word(wset, [], [], up).kind == "miss":
				refused.append(up)
		if not refused.is_empty():
			r.errors.append("%s %s: refuses %d of its own bank words: %s" % [id, loc, refused.size(), ", ".join(refused)])
		for w in wset.get("extras", []):
			if WordLogic.try_word(wset, [], [], str(w)).kind == "miss":
				r.errors.append("%s %s: listed extra %s was refused" % [id, loc, str(w)])
		if WordLogic.try_word(wset, [], [], "ZZZZ").kind != "miss":
			r.errors.append("%s %s: nonsense is accepted as a word" % [id, loc])
		if WordLogic.try_word(wset, [], [], "AB").kind != "short":
			r.errors.append("%s %s: a two-letter try is not reported as short" % [id, loc])
		if loc == "ar" and WordLogic.bank("ar").is_empty():
			r.notes.append("%s: the Arabic bank is empty, so this level accepts only the words it lists" % id)
	r.min = int(level.min_moves)
	if int(level.sets.en.targets.size()) != r.min:
		r.errors.append("%s: %d English words, min_moves says %d" % [id, int(level.sets.en.targets.size()), r.min])
	return _done(r)

# ---------------------------------------------------------------- merge basket
static func merge(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var board: Array = MergeLogic.new_board(level)
	var dealt := 0
	for step in MOVE_CAP:
		if MergeLogic.is_solved(level, board):
			break
		var hint: Dictionary = MergeLogic.next_hint(level, board, dealt)
		match str(hint.kind):
			"pair":
				if MergeLogic.merge(level, board, int(hint.a), int(hint.b)) == "":
					r.errors.append("%s: the rules refused a merge the hint offered" % id)
					break
				r.moves += 1
			"deal":
				if MergeLogic.deal(level, board, dealt) < 0:
					r.errors.append("%s: the basket had nothing to deal and the board had no room" % id)
					break
				dealt += 1
				r.moves += 1
			"stuck":
				r.softlocks.append("%s: stuck at move %d with %s on the board and the basket %s" % [id, r.moves, str(MergeLogic.counts(board)), "empty" if MergeLogic.peek(level, dealt) == "" else "full"])
			_:
				break
		if not (r.softlocks as Array).is_empty() or not (r.errors as Array).is_empty():
			break
	if not MergeLogic.is_solved(level, board):
		if (r.errors as Array).is_empty() and (r.softlocks as Array).is_empty():
			r.errors.append("%s: ran out of moves before the goals were met" % id)
	r.min = int(level.min_moves)
	if MergeLogic.is_solved(level, board) and r.moves != r.min:
		r.notes.append("%s: the bot finished in %d moves, min_moves says %d" % [id, r.moves, r.min])
	return _done(r)

## The same board played badly: deal whenever there is room, merge only when the board is full.
## A full board with nothing to merge and an empty basket is a board no player can leave.
static func merge_clumsy(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var board: Array = MergeLogic.new_board(level)
	var dealt := 0
	for step in MOVE_CAP:
		if MergeLogic.is_solved(level, board):
			break
		if MergeLogic.peek(level, dealt) != "" and board.find("") >= 0:
			MergeLogic.deal(level, board, dealt)
			dealt += 1
			continue
		var pair: Array = MergeLogic.find_pair(level, board)
		if pair.is_empty():
			r.softlocks.append("%s: a board full of %s with the basket empty has no move left" % [id, str(MergeLogic.counts(board))])
			break
		MergeLogic.merge(level, board, int(pair[0]), int(pair[1]))
	return r

# ---------------------------------------------------------------- vine trail
static func vine(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var full: Array = VineLogic.complete(level, VineLogic.new_path(level))
	if full.is_empty():
		r.errors.append("%s: no trail visits every open tile" % id)
		return _done(r)
	var path: Array = VineLogic.new_path(level)
	for k in range(1, full.size()):
		var res: Dictionary = VineLogic.step(level, path, int(full[k]))
		if not res.ok:
			r.errors.append("%s: step %d onto tile %d refused (%s)" % [id, k, int(full[k]), str(res.reason)])
			return _done(r)
		path = res.path
		r.moves += 1
		if VineLogic.is_solved(level, path) and k < full.size() - 1:
			r.errors.append("%s: solved at step %d of %d" % [id, k, full.size() - 1])
		if k < full.size() - 1 and VineLogic.complete(level, path).is_empty():
			r.softlocks.append("%s: step %d is a dead end" % [id, k])
	if not VineLogic.is_solved(level, path):
		r.errors.append("%s: the trail does not cover every open tile" % id)
	var stored: Array = level.get("solution", [])
	if stored.size() != VineLogic.open_count(level):
		r.errors.append("%s: stored trail has %d tiles, the board has %d open" % [id, stored.size(), VineLogic.open_count(level)])
	r.min = int(level.min_moves)
	if r.min != 1:
		r.errors.append("%s: min_moves counts strokes and one trail is one stroke, but it says %d" % [id, r.min])
	r.notes.append("%s: one stroke of %d tiles" % [id, r.moves])
	return _done(r)

# ---------------------------------------------------------------- seed rows
static func seed_rows(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var n := int(level.n)
	var solved_grid: Array = SeedLogic.solve(level.given, n)
	if solved_grid.is_empty():
		r.errors.append("%s: the bed cannot be filled under the rule" % id)
		return _done(r)
	var empties := 0
	for v in level.given:
		if int(v) == 0:
			empties += 1
	var grid: Array = SeedLogic.new_grid(level)
	for i in n * n:
		if int(level.given[i]) != 0:
			continue
		grid[i] = int(solved_grid[i])
		r.moves += 1
		if SeedLogic.is_solved(level, grid) and r.moves != empties:
			r.errors.append("%s: solved after %d of %d flowers" % [id, r.moves, empties])
	if not SeedLogic.is_solved(level, grid):
		r.errors.append("%s: every cell filled and the bed is not solved" % id)
	if SeedLogic.count_solutions(level.given, n, 2) != 1:
		r.errors.append("%s: the clues admit more than one answer" % id)
	r.min = int(level.min_moves)
	if empties != r.min:
		r.errors.append("%s: %d empty cells, min_moves says %d" % [id, empties, r.min])
	return _done(r)

# ---------------------------------------------------------------- shelf order
static func shelf(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var n := int(level.n)
	var orders: Array = []
	_perm_orders([], n, level.clues, orders, 2)
	if orders.size() != 1:
		r.errors.append("%s: the clues admit %d orders, not one" % [id, orders.size()])
		if orders.is_empty():
			return _done(r)
	var goal: Array = orders[0]
	var order: Array = []
	for b in level.start:
		order.append(int(b))
	var guard := 0
	while not ShelfLogic.is_solved(level, order) and guard < 40:
		guard += 1
		var i := -1
		for k in order.size():
			if int(order[k]) != int(goal[k]):
				i = k
				break
		if i < 0:
			break
		var j := order.find(int(goal[i]))
		if j < 0:
			r.errors.append("%s: the goal order lost a book" % id)
			break
		order = ShelfLogic.swapped(order, i, j)
		r.moves += 1
		if ShelfLogic.is_solved(level, order) and ShelfLogic.swaps_needed(level.start, goal) != r.moves:
			r.errors.append("%s: solved in %d swaps, the shortest is %d" % [id, r.moves, ShelfLogic.swaps_needed(level.start, goal)])
	if not ShelfLogic.is_solved(level, order):
		r.errors.append("%s: the shelf never reached a legal order" % id)
	r.min = int(level.min_moves)
	if ShelfLogic.swaps_needed(level.start, goal) != r.min:
		r.errors.append("%s: fewest swaps is %d, min_moves says %d" % [id, ShelfLogic.swaps_needed(level.start, goal), r.min])
	return _done(r)

static func _perm_orders(cur: Array, n: int, clues: Array, out: Array, limit: int) -> void:
	if out.size() >= limit:
		return
	if cur.size() == n:
		for c in clues:
			if not ShelfLogic.clue_ok(cur, c):
				return
		out.append(cur.duplicate())
		return
	for b in range(1, n + 1):
		if cur.has(b):
			continue
		cur.append(b)
		_perm_orders(cur, n, clues, out, limit)
		cur.pop_back()

# ---------------------------------------------------------------- torn page
static func torn(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var st: Dictionary = TornLogic.new_state(level)
	var best := TornLogic.min_moves_of(st)
	for step in MOVE_CAP:
		if TornLogic.is_solved(st):
			break
		var h: Dictionary = TornLogic.hint(st)
		if h.is_empty():
			r.errors.append("%s: no hint offered but the page is not whole" % id)
			break
		if str(h.kind) == "swap":
			st = TornLogic.swapped(st, int(h.slot), int(h.other))
			r.moves += 1
		else:
			var need := (4 - int((st.rots as Array)[int(h.slot)])) % 4
			for k in need:
				st = TornLogic.turned(st, int(h.slot))
				r.moves += 1
		if TornLogic.is_solved(st) and r.moves != best:
			r.errors.append("%s: whole at move %d of %d" % [id, r.moves, best])
	if not TornLogic.is_solved(st):
		r.errors.append("%s: the pieces never landed home" % id)
	r.min = int(level.min_moves)
	if best != r.min:
		r.errors.append("%s: fewest moves is %d, min_moves says %d" % [id, best, r.min])
	return _done(r)

# ---------------------------------------------------------------- fair scales
static func scales(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var st: Array = ScalesLogic.new_state(level)
	var want: Array = level.solution
	var answer_cost := ScalesLogic.cost_of(want)
	var taps := 0
	for i in st.size():
		var turns := 0
		while int(st[i]) != int(want[i]) and turns < 3:
			st = ScalesLogic.cycled(st, i)
			r.moves += 1
			taps += 1
			turns += 1
			# The stored answer is the cheapest balance, so nothing shorter may already balance.
			if ScalesLogic.is_solved(level, st) and taps != answer_cost:
				r.errors.append("%s: balanced after %d taps, its answer takes %d" % [id, taps, answer_cost])
		if int(st[i]) != int(want[i]):
			r.errors.append("%s: weight %d cannot reach its pan" % [id, i])
	if not ScalesLogic.is_solved(level, st):
		r.errors.append("%s: the pans never balance" % id)
	r.min = int(level.min_moves)
	if ScalesLogic.cost_of(want) != r.min:
		r.errors.append("%s: the answer costs %d taps, min_moves says %d" % [id, ScalesLogic.cost_of(want), r.min])
	if r.moves != r.min:
		r.errors.append("%s: the bot spent %d taps, the answer costs %d" % [id, r.moves, r.min])
	return _done(r)

# ---------------------------------------------------------------- exact change
static func change(level: Dictionary) -> Dictionary:
	var r := blank()
	var id := str(level.id)
	var coins: Array = level.coins
	var target := int(level.target)
	var m: Array = ChangeLogic.min_coins(coins, target)
	if int(m[target]) < 0:
		r.errors.append("%s: no combination of the coins makes %d" % [id, target])
		return _done(r)
	var st: Array = ChangeLogic.new_state(level)
	var guard := 0
	while not ChangeLogic.is_solved(level, st) and guard < MOVE_CAP:
		guard += 1
		var left := target - ChangeLogic.total(level, st)
		var pick := -1
		for i in coins.size():
			var c := int(coins[i])
			if c <= left and int(m[left - c]) == int(m[left]) - 1:
				pick = i
				break
		if pick < 0:
			r.errors.append("%s: the bot got stuck with %d still to pay" % [id, left])
			break
		var res: Dictionary = ChangeLogic.add(level, st, pick)
		if not res.ok:
			r.errors.append("%s: a coin the maths asked for was refused (%s)" % [id, str(res.reason)])
			break
		st = res.state
		r.moves += 1
		if ChangeLogic.is_solved(level, st) and r.moves != int(m[target]):
			r.errors.append("%s: paid at %d coins, the fewest is %d" % [id, r.moves, int(m[target])])
	if not ChangeLogic.is_solved(level, st):
		r.errors.append("%s: the pouch never paid the exact amount" % id)
	# overpaying and overfilling must both be refused
	var over := ChangeLogic.add(level, st, 0) if ChangeLogic.total(level, st) + int(coins[0]) > target else {}
	if not over.is_empty() and over.ok:
		r.errors.append("%s: overpaying was allowed" % id)
	r.min = int(level.min_moves)
	if int(m[target]) != r.min:
		r.errors.append("%s: fewest coins is %d, min_moves says %d" % [id, int(m[target]), r.min])
	if ChangeLogic.coin_count(st) > int(level.limit):
		r.errors.append("%s: paid with %d coins, the limit is %d" % [id, ChangeLogic.coin_count(st), int(level.limit)])
	return _done(r)
