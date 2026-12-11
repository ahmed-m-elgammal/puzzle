extends Node
## Game: wires the independent services together and owns the single player profile.
## It holds no puzzle/merge/quest rules itself; those live in src/core.

signal inventory_changed
signal toast(key: String, args: Dictionary)
signal settings_changed
signal achievement_unlocked(id: String)
signal achievements_backfilled(count: int)   # a save's existing progress unlocked these at boot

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
var meta: Achievements                # in-game achievements: the source of truth, no store needed
var notify_state: Dictionary = {}     # save section "notify": return nudges
var platform_state: Dictionary = {}   # save section "platform": the Game Center mirror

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
	var earned := []
	if not p.is_empty():
		_apply_profile(p)
		earned = reconcile_achievements()
	apply_settings()
	Platform.attach(platform_state)
	Notify.attach(notify_state)
	if not earned.is_empty():
		_announce_backfill.call_deferred(earned)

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
	if notify_state.is_empty():
		notify_state = SaveService.default_notify()
	if platform_state.is_empty():
		platform_state = SaveService.default_platform()
	meta = Achievements.new().setup(content.achievements)
	inventory = Inventory.new()
	merge = MergeRuntime.new().setup(content, inventory)
	world = WorldState.new().setup(content)
	progression = Progression.new().setup(content)
	rewards = RewardService.new().setup(inventory, world, merge, content)
	dealer = PuzzleDealer.new().setup(content, progression, world)

func new_game() -> void:
	notify_state = SaveService.default_notify()
	platform_state = SaveService.default_platform()
	_build_services()
	tutorial = {}
	puzzle_in_progress = {}
	# The services hold a reference to the section they write into: after a reset they must point at the new ones.
	Platform.attach(platform_state)
	Notify.attach(notify_state)
	save_now()

func reset_progress() -> void:
	saver.delete_all()
	var keep := settings.duplicate()
	new_game()
	settings = keep
	save_now()

func profile() -> Dictionary:
	return {"settings": settings, "tutorial": tutorial, "inventory": inventory.to_dict(), "merge": merge.to_dict(),
		"world": world.to_dict(), "progress": progression.to_dict(), "puzzle_in_progress": puzzle_in_progress, "events": events_for_profile(),
		"meta": meta.to_dict() if meta != null else {}, "notify": notify_state, "platform": platform_state}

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
	if meta != null:
		meta.from_dict(p.get("meta", {}))
	notify_state = SaveService.with_defaults(SaveService.default_notify(), p.get("notify", {}))
	platform_state = SaveService.with_defaults(SaveService.default_platform(), p.get("platform", {}))

func has_progress() -> bool:
	return saver.has_save() and (not progression.levels.is_empty() or not tutorial.is_empty())

func save_now() -> void:
	if meta != null:
		meta.dirty = false      # this write already carries the achievement state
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

# --- achievements (in-game first; Game Center only mirrors) ---
## Feeds one event to the achievement rules, saves what changed and announces any unlock.
## Every call site passes only facts it actually knows; the rules live in data/achievements.json.
func meta_event(name: String, props: Dictionary = {}) -> void:
	if meta == null:
		return
	var fresh := meta.observe(name, props)
	if meta.dirty:
		_queue_meta_save()
	for id in fresh:
		achievement_unlocked.emit(id)

## One save per frame at most: a completed puzzle fires several events (rewards, puzzle, deco) and each used to write.
## The caller's own save_now() at the end of the action usually clears this before it runs.
var _meta_save_queued := false

func _queue_meta_save() -> void:
	if _meta_save_queued:
		return
	_meta_save_queued = true
	_flush_meta_save.call_deferred()

func _flush_meta_save() -> void:
	_meta_save_queued = false
	if meta != null and meta.dirty:
		save_now()

## Achievements the loaded save already earned, fed from what the save actually holds. The decision is pure
## (Achievements.reconcile); this only supplies the facts. Returns the ids that unlocked.
func reconcile_achievements() -> Array:
	if meta == null:
		return []
	var fresh := meta.reconcile(reconcile_props())
	if meta.dirty:
		_queue_meta_save()
	return fresh

## What a save can prove about progress. Facts that a save does not record (hints used, merges, places visited) are
## left out on purpose: reconcile treats a missing fact as unknown rather than as zero.
func reconcile_props() -> Dictionary:
	var types := {}
	var done := 0
	var stamps3 := false
	for id in progression.levels:
		if not bool((progression.levels[id] as Dictionary).get("done", false)):
			continue
		done += 1
		# three_stamps is defined on a hand-made sort level, and job boards award three stamps too, so a job level
		# must not backfill it. This reads the best stamps recorded on a sort level, which is a 3-stamp run there.
		if content.levels.has(id) and int((progression.levels[id] as Dictionary).get("stamps", 0)) >= 3:
			stamps3 = true
		# progression.levels holds job levels as well as sorts, and a job carries its own type. A hand-made sort level
		# counts as "sort", exactly as the live path records it.
		var t := Achievements.type_for("sort" if content.levels.has(id) else "job",
			content.levels.get(id, content.jobs.get(id, {})))
		if t != "":
			types[t] = true
	var chains_top := 0
	for cid in content.chains:
		var tiers: Array = content.chains[cid].tiers
		if not tiers.is_empty() and merge.discovered.has(str(tiers[tiers.size() - 1].item_id)):
			chains_top += 1
	var pages := []
	for pid in content.page_order:
		var any := false
		var all := true
		for proj in content.project_order:
			if str((content.projects[proj] as Dictionary).get("page_id", "")) != pid:
				continue
			any = true
			if not world.completed.has(proj):
				all = false
		if any and all:
			pages.append(pid)
	var residents := []
	for rid in world.talk_count:
		if int(world.talk_count[rid]) > 0:
			residents.append(str(rid))
	var named := []
	if world.garden_name != "":
		named.append("garden")
	if not world.names.is_empty():
		named.append("resident")
	return {"puzzles": done, "types": types.keys(), "stamps3": stamps3, "chains_top": chains_top,
		"completed": world.completed.size(), "pages_complete": pages, "letters": world.letters_read.size(),
		"visitors": world.visitors_done.keys(), "residents": residents,
		"keepsakes": world.keepsakes.size(), "decorations": world.owned_decorations.size(),
		"outfits": world.owned_outfits.size(), "placed": world.placed.size() + world.free_placed.size(),
		"named": named}

## Boot unlocks are announced one idle frame later: Main connects the signals right after boot() returns. They mirror
## to Game Center silently and arrive as one summary line, not one toast per achievement: a save that finished the
## content would otherwise open with twenty of them, on the build where the player should be noticing the Collection.
func _announce_backfill(ids: Array) -> void:
	for id in ids:
		Platform.mirror_unlock(str((meta.by_id.get(id, {}) as Dictionary).get("gc_id", "")))
	achievements_backfilled.emit(ids.size())

func is_clean_run(stats: Dictionary) -> bool:
	return int(stats.get("hints", 0)) + int(stats.get("undos", 0)) + int(stats.get("restarts", 0)) == 0

## Facts every puzzle completion carries, whichever board it came from.
func _puzzle_props(level_id: String, moves: int, stats: Dictionary, kind: String, first_time: bool, stamps: int, new_stamps: int) -> Dictionary:
	var lvl: Dictionary = content.jobs.get(level_id, content.levels.get(level_id, {}))
	return {"level_id": level_id, "kind": kind, "type": Achievements.type_for(kind, lvl),
		"first_time": first_time, "generated": bool(lvl.get("generated", false)), "stamps": stamps, "new_stamps": new_stamps,
		"moves": moves, "clean": is_clean_run(stats), "keepsakes": world.keepsakes.size(),
		"decorations": world.owned_decorations.size(), "outfits": world.owned_outfits.size()}

## One merge happened on the workbench: record it, and whether it topped a chain.
func note_merge(item_id: String, new_discovery: bool) -> void:
	var top := false
	var topped := 0
	for cid in content.chains:
		var tiers: Array = content.chains[cid].tiers
		if tiers.is_empty():
			continue
		var last_id := str(tiers[tiers.size() - 1].item_id)
		if item_id == last_id:
			top = true
		if merge.discovered.has(last_id):
			topped += 1
	meta_event("merge", {"item": item_id, "new_discovery": new_discovery, "top": top, "chains_top": topped})

## A decoration was just put somewhere on the page (slot or free placement).
func note_deco_placed() -> void:
	meta_event("deco_placed", {"placed": world.placed.size() + world.free_placed.size(), "owned": world.owned_decorations.size()})

## Grants rewards and tells the achievement rules what the player now owns. Returns what was actually granted.
func _grant(rws: Array) -> Array:
	var granted := rewards.grant(rws)
	meta_event("rewards_granted", {"keepsakes": world.keepsakes.size(), "decorations": world.owned_decorations.size(),
		"outfits": world.owned_outfits.size()})
	return granted

# --- app lifecycle for return nudges ---
static func tz_bias() -> int:
	return int(Time.get_time_zone_from_system().get("bias", 0))

## On every pause: remember the local calendar date and plan the one nudge that fits.
func on_pause() -> void:
	var now := int(Time.get_unix_time_from_system())
	notify_state["last_active"] = now
	notify_state["last_active_date"] = NudgePlan.local_date(now, tz_bias())
	Notify.schedule()
	save_now()

## On return: a nudge that was delivered is spent, and the next absence starts over.
func on_return() -> void:
	if int(notify_state.get("nudge_count", 0)) > 0:
		notify_state["nudge_count"] = 0
		notify_state["pending"] = {}
		Notify.cancel_all()
	var now := int(Time.get_unix_time_from_system())
	notify_state["last_active"] = now
	notify_state["last_active_date"] = NudgePlan.local_date(now, tz_bias())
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
		if not rt.load_snapshot(puzzle_in_progress.get("snapshot", {})):
			puzzle_in_progress = {}      # written for an older shape of this level: start fresh, not half-restored
	track("puzzle_started", {"level_id": level_id})
	return rt

func save_puzzle(level_id: String, rt: PuzzleRuntime) -> void:
	if rt.completed or rt.moves == 0 or content.levels[level_id].get("generated", false):
		puzzle_in_progress = {}
	else:
		puzzle_in_progress = {"level_id": level_id, "snapshot": rt.save_state()}
	save_now()

## Applies a finished puzzle exactly once. Returns {first_time, stamps, new_stamps, granted}.
func finish_puzzle(level_id: String, rt: PuzzleRuntime, stats: Dictionary = {}) -> Dictionary:
	if not rt.completed:
		# The only caller is the puzzle screen, on the move that completes the board, but this is the one call that
		# records a level and pays for it: it refuses a board nobody finished rather than trusting its caller.
		push_warning("finish_puzzle: %s was never completed" % level_id)
		return {"first_time": false, "stamps": 0, "new_stamps": 0, "granted": []}
	if content.levels[level_id].get("generated", false):
		return _finish_generated(level_id, rt, stats)
	var stamps := rt.stamps_for(rt.moves)
	var rec := progression.record(level_id, rt.moves, stamps)
	var granted := []
	if rec.first_time:
		granted = _grant(_apply_need_drops(level_id, content.levels[level_id].rewards))
	if rec.new_stamps > 0:
		inventory.stickers += rec.new_stamps
		granted.append({"type": "stickers", "amount": rec.new_stamps})
	puzzle_in_progress = {}
	track("puzzle_completed", {"level_id": level_id, "moves": rt.moves, "stamps": stamps})
	meta_event("puzzle_completed", _puzzle_props(level_id, rt.moves, stats, "sort", rec.first_time, stamps, rec.new_stamps))
	save_now()
	inventory_changed.emit()
	return {"first_time": rec.first_time, "stamps": stamps, "new_stamps": rec.new_stamps, "granted": granted}

# --- player-chosen names (endowment) ---
func garden_title() -> String:
	return world.garden_name if world.garden_name != "" else Loc.t("page.quiet_garden")

func resident_name(rid: String) -> String:
	return world.names.get(rid, Loc.t("resident." + rid + ".name"))

## Saves the garden picture. Web: a real browser download, returns "". Elsewhere: writes user://my_garden.png and
## returns "share.saved_app", because that file is inside the app's own storage and no gallery can see it.
func save_garden_image(img: Image) -> String:
	if img == null or img.is_empty():
		return "share.failed"
	var png := img.save_png_to_buffer()
	if OS.has_feature("web"):
		var b64 := Marshalls.raw_to_base64(png)
		JavaScriptBridge.eval("(function(){var a=document.createElement('a');a.href='data:image/png;base64,%s';a.download='my-garden.png';document.body.appendChild(a);a.click();a.remove();})()" % b64)
		return ""
	if img.save_png("user://my_garden.png") != OK:
		return "share.failed"
	return "share.saved_app"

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
func finish_job(job_id: String, step_count: int, stamps: int, stats: Dictionary = {}) -> Dictionary:
	if content.jobs[job_id].get("generated", false):
		var gr := _grant(content.jobs[job_id].rewards)   # small ink only; never recorded as a first-time level
		track("puzzle_completed", {"level_id": job_id, "moves": step_count, "stamps": stamps, "job_type": content.jobs[job_id].type, "generated": true})
		meta_event("puzzle_completed", _puzzle_props(job_id, step_count, stats, "generated_job", true, stamps, 0))
		save_now()
		inventory_changed.emit()
		return {"first_time": true, "stamps": stamps, "new_stamps": 0, "granted": gr}
	var rec := progression.record(job_id, step_count, stamps)
	var granted := []
	if rec.first_time:
		granted = _grant(content.jobs[job_id].rewards)
	if rec.new_stamps > 0:
		inventory.stickers += rec.new_stamps
		granted.append({"type": "stickers", "amount": rec.new_stamps})
	track("puzzle_completed", {"level_id": job_id, "moves": step_count, "stamps": stamps, "job_type": content.jobs[job_id].type})
	meta_event("puzzle_completed", _puzzle_props(job_id, step_count, stats, "job", rec.first_time, stamps, rec.new_stamps))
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
		_ar_bank = WordLogic.bank("ar")   # the dictionary Content completed with every word the levels ship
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
		res["granted"] = _grant(res.rewards)
		track("visitor_helped", {"visitor_id": vid})
		meta_event("visitor_helped", {"visitor": vid, "keepsakes": world.keepsakes.size(),
			"decorations": world.owned_decorations.size(), "outfits": world.owned_outfits.size()})
		save_now()
		inventory_changed.emit()
	return res

func mark_letter_read(id: String) -> void:
	if not world.letters_read.has(id):
		world.letters_read[id] = true
		meta_event("letter_read", {"letter": id, "read": world.letters_read.size()})
		save_now()

# --- commissions ---
func deliver(pid: String) -> Dictionary:
	var res := world.deliver(pid, owned, consume)
	if res.ok:
		res["granted"] = _grant(res.rewards)
		track("commission_completed", {"project_id": pid, "page_id": content.projects[pid].page_id})
		var page: String = content.projects[pid].page_id
		meta_event("commission_completed", {"project": pid, "page": page, "completed": world.completed.size(),
			"page_complete": world.is_page_complete(page), "keepsakes": world.keepsakes.size(),
			"decorations": world.owned_decorations.size(), "outfits": world.owned_outfits.size()})
		save_now()
		inventory_changed.emit()
	return res

## Rewards flagged "flex" keep their amount but may swap to the base item the player's open commissions lack most.
func _apply_need_drops(level_id: String, rws: Array) -> Array:
	var out := []
	var w := NeedDrops.weights(content, world, func(id): return owned(id))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(level_id) + progression.levels.size() * 7919
	out = NeedDrops.apply(w, rws, rng)
	for i in out.size():
		var c: Dictionary = out[i]
		if c.get("flex", false) and c.type == "item" and i < rws.size() and str(c.id) != str(rws[i].get("id", "")):
			track("need_drop_swapped", {"level_id": level_id, "from": rws[i].id, "to": c.id})
	return out

# --- endless (generated) puzzles ---
func start_generated(seed_value: int, difficulty: int) -> String:
	var lvl := LevelGenerator.generate(content, seed_value, difficulty)
	if lvl.is_empty():
		return ""
	content.levels[lvl.id] = lvl
	track("generated_puzzle_created", {"seed": seed_value, "difficulty": difficulty, "min_moves": lvl.min_moves})
	return lvl.id

func _finish_generated(level_id: String, rt: PuzzleRuntime, stats: Dictionary = {}) -> Dictionary:
	var lvl: Dictionary = content.levels[level_id]
	var stamps := rt.stamps_for(rt.moves)
	var granted := _grant(lvl.rewards)
	puzzle_in_progress = {}
	track("puzzle_completed", {"level_id": level_id, "moves": rt.moves, "stamps": stamps, "generated": true})
	meta_event("puzzle_completed", _puzzle_props(level_id, rt.moves, stats, "generated_sort", true, stamps, 0))
	var score := SortScore.compute(lvl, rt.moves, stats)
	if score > 0:
		Platform.submit_score(score, level_id)
	save_now()
	inventory_changed.emit()
	return {"first_time": true, "stamps": stamps, "new_stamps": 0, "granted": granted, "score": score}

# --- adaptive event log (local only; feeds a future rating system) ---
func events_for_profile() -> Array:
	return analytics_log.slice(max(0, analytics_log.size() - 150))
