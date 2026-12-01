extends Node
## Game: wires the independent services together and owns the single player profile.
## It holds no puzzle/merge/quest rules itself; those live in src/core.

signal inventory_changed
signal toast(key: String, args: Dictionary)
signal settings_changed

var content: Content
var inventory := Inventory.new()
var merge: MergeRuntime
var world: WorldState
var progression: Progression
var rewards: RewardService
var dealer: PuzzleDealer
var deal_rng := RandomNumberGenerator.new()
var saver := SaveService.new()
var settings := {"music": true, "sfx": true, "haptics": true, "reduced_motion": false, "music_vol": 0.5, "audio_v": 2, "sfx_vol": 0.9, "locale": "en", "time_of_day": "auto"}
var tutorial: Dictionary = {}
var puzzle_in_progress: Dictionary = {}
var analytics_log: Array = []   # local only, never transmitted
var save_notice := ""
var pack_report: Dictionary = {}   # OTA packs applied/rejected at boot

func boot(save_path: String = "") -> void:
	var built := ContentPack.build_content(PackService.read_cached_packs() if save_path == "" else [])
	content = built.content
	pack_report = {"applied": built.applied.map(func(p): return str(p.get("id", "?"))), "rejected": built.rejected}
	for l in built.strings:
		Loc.add_strings(l, built.strings[l])
	Doodle.setup(content.theme)
	Sfx.configure(content.audio_events)
	if save_path != "":
		saver.path = save_path
	_build_services()
	var p := saver.read()
	save_notice = saver.last_error
	if not p.is_empty():
		_apply_profile(p)
	apply_settings()

var pack_service: PackService
var purchases: Purchases

## Background OTA check. Safe to call once after boot; failures leave built-in content untouched.
func start_pack_check() -> void:
	if pack_service != null:
		return
	pack_service = PackService.new()
	add_child(pack_service)
	pack_service.check_for_updates()

func start_purchases() -> void:
	if purchases == null:
		purchases = Purchases.new().setup()

func _build_services() -> void:
	inventory = Inventory.new()
	merge = MergeRuntime.new().setup(content, inventory)
	world = WorldState.new().setup(content)
	progression = Progression.new().setup(content)
	rewards = RewardService.new().setup(inventory, world, merge, content)
	dealer = PuzzleDealer.new().setup(content, progression, world)

func new_game() -> void:
	_build_services()
	tutorial = {}
	puzzle_in_progress = {}
	save_now()

func reset_progress() -> void:
	saver.delete_all()
	var keep := settings.duplicate()
	new_game()
	settings = keep
	save_now()

func profile() -> Dictionary:
	return {"settings": settings, "tutorial": tutorial, "inventory": inventory.to_dict(), "merge": merge.to_dict(),
		"world": world.to_dict(), "progress": progression.to_dict(), "puzzle_in_progress": puzzle_in_progress, "events": events_for_profile()}

func _apply_profile(p: Dictionary) -> void:
	for k in p.get("settings", {}):
		settings[k] = p.settings[k]
	if int(settings.get("audio_v", 1)) < 2:   # one-time: the retuned audio starts at the new, lower default
		settings["music_vol"] = 0.5
		settings["audio_v"] = 2
	tutorial = p.get("tutorial", {})
	inventory.from_dict(p.get("inventory", {}))
	merge.from_dict(p.get("merge", {}))
	world.from_dict(p.get("world", {}))
	progression.from_dict(p.get("progress", {}))
	puzzle_in_progress = p.get("puzzle_in_progress", {})
	analytics_log = p.get("events", [])

func has_progress() -> bool:
	return saver.has_save() and (not progression.levels.is_empty() or not tutorial.is_empty())

func save_now() -> void:
	if not saver.write(profile()):
		toast.emit("toast.save_failed", {})
		track("save_failed", {"error_category": saver.last_error, "save_version": SaveService.CURRENT_VERSION})

func track(event: String, props: Dictionary = {}) -> void:
	analytics_log.append({"event": event, "props": props})
	if analytics_log.size() > 200:
		analytics_log.pop_front()

func apply_settings() -> void:
	Sfx.sfx_on = settings.sfx
	Sfx.volume = float(settings.get("sfx_vol", 0.9))
	Music.refresh()
	Loc.set_locale(settings.locale)
	settings_changed.emit()

func set_setting(key: String, value: Variant) -> void:
	settings[key] = value
	apply_settings()
	save_now()

func buzz(ms: int = 20) -> void:
	if settings.haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

func flag(name: String) -> bool:
	return tutorial.get(name, false)

func set_flag(name: String) -> void:
	if not tutorial.get(name, false):
		tutorial[name] = true
		track("tutorial_step_completed", {"step_id": name})
		save_now()

# --- item ownership across satchel + workbench board ---
func owned(item_id: String) -> int:
	return inventory.count(item_id) + merge.on_board(item_id)

func consume(item_id: String, amount: int) -> bool:
	var left := amount
	var from_sat: int = min(inventory.count(item_id), left)
	if from_sat > 0:
		inventory.take(item_id, from_sat)
		left -= from_sat
	for i in merge.board.size():
		if left > 0 and merge.board[i] == item_id:
			merge.board[i] = ""
			left -= 1
	return left == 0

# --- puzzle ---
func make_runtime(level_id: String) -> PuzzleRuntime:
	var lookup := func(id): return content.tags_of(id)
	return PuzzleRuntime.new().setup(content.levels[level_id], lookup)

func start_puzzle(level_id: String) -> PuzzleRuntime:
	var rt := make_runtime(level_id)
	if puzzle_in_progress.get("level_id", "") == level_id:
		rt.load_snapshot(puzzle_in_progress.snapshot)
	track("puzzle_started", {"level_id": level_id})
	return rt

func save_puzzle(level_id: String, rt: PuzzleRuntime) -> void:
	if rt.completed or rt.moves == 0 or content.levels[level_id].get("generated", false):
		puzzle_in_progress = {}
	else:
		puzzle_in_progress = {"level_id": level_id, "snapshot": rt.snapshot()}
	save_now()

## Applies a finished puzzle exactly once. Returns {first_time, stamps, new_stamps, granted}.
func finish_puzzle(level_id: String, rt: PuzzleRuntime) -> Dictionary:
	if content.levels[level_id].get("generated", false):
		return _finish_generated(level_id, rt)
	var stamps := rt.stamps_for(rt.moves)
	var rec := progression.record(level_id, rt.moves, stamps)
	var granted := []
	if rec.first_time:
		granted = rewards.grant(_apply_need_drops(level_id, content.levels[level_id].rewards))
	if rec.new_stamps > 0:
		inventory.stickers += rec.new_stamps
		granted.append({"type": "stickers", "amount": rec.new_stamps})
	puzzle_in_progress = {}
	track("puzzle_completed", {"level_id": level_id, "moves": rt.moves, "stamps": stamps})
	save_now()
	inventory_changed.emit()
	return {"first_time": rec.first_time, "stamps": stamps, "new_stamps": rec.new_stamps, "granted": granted}

# --- player-chosen names (endowment) ---
func garden_title() -> String:
	return world.garden_name if world.garden_name != "" else Loc.t("page.quiet_garden")

func resident_name(rid: String) -> String:
	return world.names.get(rid, Loc.t("resident." + rid + ".name"))

## Saves the garden picture. Web: starts a browser download. Elsewhere: writes user://my_garden.png. Returns "" or an error key.
func save_garden_image(img: Image) -> String:
	if img == null or img.is_empty():
		return "share.failed"
	var png := img.save_png_to_buffer()
	if OS.has_feature("web"):
		var b64 := Marshalls.raw_to_base64(png)
		JavaScriptBridge.eval("(function(){var a=document.createElement('a');a.href='data:image/png;base64,%s';a.download='my-garden.png';document.body.appendChild(a);a.click();a.remove();})()" % b64)
		return ""
	return "" if img.save_png("user://my_garden.png") == OK else "share.failed"

# --- garden jobs (water paths, tool repair, pattern planting) ---
func is_job(id: String) -> bool:
	return content.jobs.has(id)

## Next job id to play after `id` within its type, or "" when the type is finished.
func next_after(id: String) -> String:
	if not is_job(id):
		return progression.next_level("quiet_garden")
	var order: Array = content.job_order[content.jobs[id].type]
	var i := order.find(id)
	if i >= 0 and i + 1 < order.size():
		return order[i + 1]
	return progression.next_job(content.jobs[id].type)

## Applies a finished job once. Same result shape as finish_puzzle.
func finish_job(job_id: String, step_count: int, stamps: int) -> Dictionary:
	if content.jobs[job_id].get("generated", false):
		var gr := rewards.grant(content.jobs[job_id].rewards)   # small ink only; never recorded as a first-time level
		track("puzzle_completed", {"level_id": job_id, "moves": step_count, "stamps": stamps, "job_type": content.jobs[job_id].type, "generated": true})
		save_now()
		inventory_changed.emit()
		return {"first_time": true, "stamps": stamps, "new_stamps": 0, "granted": gr}
	var rec := progression.record(job_id, step_count, stamps)
	var granted := []
	if rec.first_time:
		granted = rewards.grant(content.jobs[job_id].rewards)
	if rec.new_stamps > 0:
		inventory.stickers += rec.new_stamps
		granted.append({"type": "stickers", "amount": rec.new_stamps})
	track("puzzle_completed", {"level_id": job_id, "moves": step_count, "stamps": stamps, "job_type": content.jobs[job_id].type})
	save_now()
	inventory_changed.emit()
	return {"first_time": rec.first_time, "stamps": stamps, "new_stamps": rec.new_stamps, "granted": granted}

# --- random puzzle dealer ---
## Deals the next puzzle from all types and returns its level id ("" only if nothing could be dealt).
func deal_next() -> String:
	deal_rng.randomize()
	var d := dealer.deal(deal_rng, owned)
	var id := _level_for(d)
	if id == "":
		var fb := progression.next_level("quiet_garden")
		return fb if fb != "" else content.level_order["quiet_garden"][0]
	track("puzzle_dealt", {"type": d.type, "level_id": id, "difficulty": d.difficulty, "frustration": snappedf(dealer.frustration, 0.01)})
	return id

## Replays the most recent puzzle, same level and seed. "" when none has been played.
func previous_puzzle() -> String:
	var d := dealer.previous()
	return "" if d.is_empty() else _level_for(d)

func _level_for(d: Dictionary) -> String:
	if d.level_id != "":
		return d.level_id
	if d.type != "sort":
		var gid := start_generated_job(str(d.type), int(d.seed), int(d.difficulty), int(d.get("twist", 0)))
		if gid != "":
			return gid
		var order: Array = content.job_order.get(d.type, [])   # generator gave up: replay a hand-made level
		return "" if order.is_empty() else order[int(d.seed) % order.size()]
	return start_generated(int(d.seed), int(d.difficulty))

var _ar_bank: Array = []

func start_generated_job(type: String, seed_value: int, difficulty: int, twist: int) -> String:
	if _ar_bank.is_empty():
		for jid in content.jobs:
			if content.jobs[jid].type == "word_garden" and not content.jobs[jid].get("generated", false):
				var ar: Dictionary = content.jobs[jid].sets.ar
				for w in ar.targets + ar.extras:
					if not _ar_bank.has(w):
						_ar_bank.append(w)
	var lvl := JobGenerator.generate(type, seed_value, difficulty, twist, _ar_bank)
	if lvl.is_empty():
		return ""
	content.jobs[lvl.id] = lvl
	track("generated_puzzle_created", {"type": type, "seed": seed_value, "difficulty": difficulty, "twist": twist})
	return lvl.id

# --- story ---
func give_visitor(vid: String) -> Dictionary:
	var res := Story.give(content, world, vid, owned, consume)
	if res.ok:
		res["granted"] = rewards.grant(res.rewards)
		track("visitor_helped", {"visitor_id": vid})
		save_now()
		inventory_changed.emit()
	return res

func mark_letter_read(id: String) -> void:
	if not world.letters_read.has(id):
		world.letters_read[id] = true
		save_now()

# --- commissions ---
func deliver(pid: String) -> Dictionary:
	var res := world.deliver(pid, owned, consume)
	if res.ok:
		res["granted"] = rewards.grant(res.rewards)
		track("commission_completed", {"project_id": pid, "page_id": content.projects[pid].page_id})
		save_now()
		inventory_changed.emit()
	return res

## Rewards flagged "flex" keep their amount but may swap to the base item the player's open commissions lack most.
func _apply_need_drops(level_id: String, rws: Array) -> Array:
	var out := []
	var w := NeedDrops.weights(content, world, func(id): return owned(id))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id) + progression.levels.size() * 7919
	for r in rws:
		var c: Dictionary = r.duplicate()
		if c.get("flex", false) and c.type == "item":
			var pick := NeedDrops.pick(w, rng)
			if pick != c.id:
				track("need_drop_swapped", {"level_id": level_id, "from": c.id, "to": pick})
			c.id = pick
		out.append(c)
	return out

# --- endless (generated) puzzles ---
func start_generated(seed_value: int, difficulty: int) -> String:
	var lvl := LevelGenerator.generate(content, seed_value, difficulty)
	if lvl.is_empty():
		return ""
	content.levels[lvl.id] = lvl
	track("generated_puzzle_created", {"seed": seed_value, "difficulty": difficulty, "min_moves": lvl.min_moves})
	return lvl.id

func _finish_generated(level_id: String, rt: PuzzleRuntime) -> Dictionary:
	var lvl: Dictionary = content.levels[level_id]
	var stamps := rt.stamps_for(rt.moves)
	var granted := rewards.grant(lvl.rewards)
	puzzle_in_progress = {}
	track("puzzle_completed", {"level_id": level_id, "moves": rt.moves, "stamps": stamps, "generated": true})
	save_now()
	inventory_changed.emit()
	return {"first_time": true, "stamps": stamps, "new_stamps": 0, "granted": granted}

# --- adaptive event log (local only; feeds a future rating system) ---
func events_for_profile() -> Array:
	return analytics_log.slice(max(0, analytics_log.size() - 150))
