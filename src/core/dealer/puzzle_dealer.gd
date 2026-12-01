class_name PuzzleDealer
extends RefCounted
## Deals the next puzzle from every puzzle type, at random but fairly.
##
## PUZZLE TYPES ARE REGISTERED IN ONE PLACE: PuzzleDealer.TYPES.
## To add a type: add a row here, add its levels to data/levels, and add its board class to JobScreen.make_board.
## "sort" is the original sorting puzzle (hand-made levels, then endless generated ones). The others are garden jobs.
##
## Rules:
##  - never the same type three times in a row (unless it is the only type available);
##  - the first EARLY_SORT puzzles are sorting, so the tutorial and the merge loop come first;
##  - types whose reward the garden is short of are dealt more often;
##  - a high recent frustration score leans toward types the player has finished more of (familiar ground)
##    and lowers the generated puzzle's difficulty; a low score leans toward types with fresh levels;
##  - a type with no fresh level left replays a finished one (jobs) or an endless generated one (sort).

const TYPES := [
	{"id": "sort", "kind": "sort"},
	{"id": "water_path", "kind": "job"},
	{"id": "tool_repair", "kind": "job"},
	{"id": "pattern_plant", "kind": "job"},
	{"id": "route_connect", "kind": "job"},
	{"id": "spot_find", "kind": "job"},
	{"id": "memory_sequence", "kind": "job"},
	{"id": "nonogram", "kind": "job"},
	{"id": "word_garden", "kind": "job"},
	{"id": "merge_board", "kind": "job"},
	{"id": "vine_trail", "kind": "job", "after": "greenhouse_roof_project"},   # garden types appear as the garden grows
	{"id": "seed_rows", "kind": "job", "after": "garden_bench_project"},
	{"id": "shelf_order", "kind": "job", "after": "shop_shelves_project"},   # Books and Market types arrive with their place
	{"id": "torn_page", "kind": "job", "after": "shop_window_project"},
	{"id": "fair_scales", "kind": "job", "after": "mk_awning_project"},
	{"id": "exact_change", "kind": "job", "after": "mk_crates_project"},
]
const PAGE := "quiet_garden"
const EARLY_SORT := 2
const NEED_BOOST := 0.8
const MAX_STREAK := 2

var content: Content
var progression: Progression
var world: WorldState
var history: Array = []       # [{type, level_id, seed, difficulty}] oldest first
var frustration := 0.0        # score of the most recent puzzle, 0..1

func setup(c: Content, p: Progression, w: WorldState) -> PuzzleDealer:
	content = c
	progression = p
	world = w
	return self

func note_frustration(score: float) -> void:
	frustration = clampf(score, 0.0, 1.0)

func last() -> Dictionary:
	return {} if history.is_empty() else history.back()

## Items the open, unlocked commissions still lack.
func needed_items(owned: Callable) -> Dictionary:
	var out := {}
	for pid in content.projects:
		if world.completed.has(pid) or world.project_state(pid) == "locked":
			continue
		for r in content.projects[pid].requirements:
			if owned.call(r.item_id) < int(r.amount):
				out[r.item_id] = true
	return out

func _fresh(type: Dictionary) -> String:
	if type.kind == "sort":
		return progression.next_level(PAGE)
	return progression.next_job(type.id, world.open_places())

func _fresh_level(id: String, type: Dictionary) -> Dictionary:
	return content.levels.get(id, {}) if type.kind == "sort" else content.jobs.get(id, {})

func _sort_done() -> int:
	return progression.completed_count(PAGE)

func _weight(type: Dictionary, owned: Callable) -> float:
	var w := 1.0
	var fresh := _fresh(type)
	if fresh != "":
		var lv := _fresh_level(fresh, type)
		var need := needed_items(owned)
		for r in lv.get("rewards", []):
			if r.get("flex", false) and not need.is_empty():
				w += NEED_BOOST * 0.6          # flexible drops get steered to what is missing
			elif r.get("type", "") == "item" and need.has(str(r.get("id", ""))):
				w += NEED_BOOST
		if frustration < 0.2:
			w += 0.3                            # calm: offer something new
	else:
		w *= 0.6                                # only replays left: less often
	if frustration >= 0.5:
		var done := _sort_done() if type.kind == "sort" else progression.job_done_count(type.id)
		w *= 1.0 + minf(done, 6.0) * 0.15      # struggling: lean on what they know
	return w

func available_types() -> Array:
	var out := []
	for t in TYPES:
		if t.kind == "job" and (not content.job_order.has(t.id) or content.job_order[t.id].is_empty()):
			continue
		if t.get("after", "") != "" and not world.completed.has(t.after):
			continue
		out.append(t)
	return out

## Picks the next puzzle. Returns {type, level_id, seed, difficulty}. For sort replays the level is generated from the seed.
func deal(rng: RandomNumberGenerator, owned: Callable) -> Dictionary:
	var types := available_types()
	if _sort_done() < EARLY_SORT:
		var fresh := progression.next_level(PAGE)
		if fresh != "":
			return _record({"type": "sort", "level_id": fresh, "seed": 0, "difficulty": 0})
	var streak_type := ""
	if history.size() >= MAX_STREAK:
		var a: String = history[history.size() - 1].type
		var same := true
		for i in MAX_STREAK:
			same = same and history[history.size() - 1 - i].type == a
		if same:
			streak_type = a
	var pool := []
	var last_id: String = str(last().get("level_id", ""))
	for t in types:
		if t.id != streak_type and not (last_id != "" and _fresh(t) == last_id):
			pool.append(t)   # also skips a type whose next level is the one just dealt (abandoned, not finished)
	if pool.is_empty():
		pool = types
	var total := 0.0
	var ws := []
	for t in pool:
		var w := _weight(t, owned)
		ws.append(w)
		total += w
	var r := rng.randf() * total
	var chosen: Dictionary = pool[pool.size() - 1]
	for i in pool.size():
		r -= ws[i]
		if r <= 0.0:
			chosen = pool[i]
			break
	return _record(_pick_level(chosen, rng))

func _pick_level(type: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var fresh := _fresh(type)
	if fresh != "":
		return {"type": type.id, "level_id": fresh, "seed": 0, "difficulty": 0}
	if type.kind == "sort":
		var diff := clampi(1 + _sort_done() / 3 - (1 if frustration >= 0.5 else 0), 1, 4)
		return {"type": "sort", "level_id": "", "seed": rng.randi() % 1000000, "difficulty": diff}
	# hand-made levels are used up: deal a fresh generated board (seeded, solvable, verified)
	var played := progression.job_done_count(type.id)
	for h in history:
		if h.type == type.id and h.level_id == "":
			played += 1
	var diff := clampi(1 + played / 4 - (1 if frustration >= 0.5 else 0), 1, 4)
	return {"type": type.id, "level_id": "", "seed": 1 + rng.randi() % 1000000, "difficulty": diff, "twist": twist_level()}

## Mild extra rules unlock with progress: one step per 10 puzzles finished across all job types, up to 3.
func twist_level() -> int:
	var total := 0
	for t in TYPES:
		if t.kind == "job":
			total += progression.job_done_count(t.id)
	return clampi(total / 10, 0, 3)

func _record(d: Dictionary) -> Dictionary:
	history.append(d)
	if history.size() > 30:
		history.pop_front()
	return d

## The most recent puzzle again, same level and seed. {} when nothing has been played yet.
func previous() -> Dictionary:
	return last().duplicate()
