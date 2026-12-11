class_name PlaytestLoop
extends RefCounted
## Plays the game's own loop, not just the puzzle rules: unlocks, rewards, save and restart.
## Every check here goes through the real Game service, so it tests what a player's phone does.

const SAVE := "user://playtest_save.json"

var content: Content
var check: Callable

func run(c: Content, check_fn: Callable) -> Dictionary:
	content = c
	check = check_fn
	var out := {"jobs": 0, "sorts": 0}
	_gating()
	_rewards_once(out)
	_sorts(out)
	_restart()
	return out

# --- nothing can be skipped: a level in a queue is locked until the one before it is done
func _gating() -> void:
	for t in content.job_order:
		var order: Array = content.job_order[t]
		for i in order.size():
			var id: String = order[i]
			var place := str(content.jobs[id].get("place", ""))
			var expect := true if place != "" else (i == 0 or Game.progression.is_done(order[i - 1]))
			check.call(Game.progression.job_unlocked(id) == expect,
				"unlock: %s is %s but its place in the %s queue says %s" % [id, "open" if Game.progression.job_unlocked(id) else "locked", t, "open" if expect else "locked"])
	for pid in content.page_order:
		var order: Array = content.level_order.get(pid, [])
		for i in order.size():
			var expect := i == 0 or Game.progression.is_done(order[i - 1])
			check.call(Game.progression.is_unlocked(pid, order[i]) == expect,
				"unlock: %s on page %s is out of step with the queue" % [order[i], pid])
			if not expect:
				continue

# --- every reward fires once, and a replay pays nothing again
func _rewards_once(out: Dictionary) -> void:
	for t in content.job_order:
		for id in content.job_order[t]:
			var lv: Dictionary = content.jobs[id]
			var ink0 := Game.inventory.ink
			var stickers0 := Game.inventory.stickers
			var keeps0 := Game.world.keepsakes.size()
			var deco0 := Game.world.owned_decorations.size()
			var outfits0 := Game.world.owned_outfits.size()
			var steps := int(lv.get("min_moves", lv.get("min_steps", 1)))
			var r1: Dictionary = Game.finish_job(id, steps, 3)
			var ink1 := Game.inventory.ink
			var stickers1 := Game.inventory.stickers
			var r2: Dictionary = Game.finish_job(id, steps, 3)
			check.call(bool(r1.first_time), "reward: %s first finish was not recorded as a first time" % id)
			check.call(not bool(r2.first_time), "reward: %s replay was recorded as a first time" % id)
			check.call(Game.inventory.ink == ink1, "reward: %s replay paid ink again (%d -> %d)" % [id, ink1, Game.inventory.ink])
			check.call(Game.inventory.stickers == stickers1, "reward: %s replay paid stickers again" % id)
			var want_ink := 0
			for rw in lv.get("rewards", []):
				if str(rw.type) == "ink":
					want_ink += int(rw.get("amount", 0))
			check.call(ink1 - ink0 == want_ink, "reward: %s paid %d ink, its rewards say %d" % [id, ink1 - ink0, want_ink])
			check.call(stickers1 - stickers0 == 3, "reward: %s paid %d stickers for a first three-stamp finish" % [id, stickers1 - stickers0])
			check.call(Game.world.keepsakes.size() - keeps0 <= _count_kind(lv, "keepsake"),
				"reward: %s handed out more keepsakes than it lists" % id)
			check.call(Game.world.owned_decorations.size() - deco0 <= _count_kind(lv, "decoration"),
				"reward: %s handed out more decorations than it lists" % id)
			check.call(Game.world.owned_outfits.size() - outfits0 <= _count_kind(lv, "outfit"),
				"reward: %s handed out more outfits than it lists" % id)
			out.jobs += 1
	for t in content.job_order:
		check.call(Game.progression.next_job(t) == "",
			"unlock: %s still deals a job after every level in it is done" % t)

func _count_kind(lv: Dictionary, kind: String) -> int:
	var n := 0
	for rw in lv.get("rewards", []):
		if str(rw.type) == kind:
			n += 1
	return n

# --- the main sorting boards, played through Game exactly as the puzzle screen does
func _sorts(out: Dictionary) -> void:
	for id in content.level_order.get("quiet_garden", []):
		var rt: PuzzleRuntime = Game.start_puzzle(id)
		var path: Array = PuzzleSolver.new().solve(rt)
		check.call(not path.is_empty(), "sort: %s could not be finished through Game" % id)
		for mv in path:
			var res: Dictionary = rt.to_tray(mv.obj) if mv.to == "@tray" else rt.place(mv.obj, mv.to)
			check.call(res.ok, "sort: %s refused a move the solver made (%s -> %s)" % [id, str(mv.obj), str(mv.to)])
		check.call(rt.completed, "sort: %s is not complete after every move" % id)
		var ink0 := Game.inventory.ink
		var f1: Dictionary = Game.finish_puzzle(id, rt, {})
		var ink1 := Game.inventory.ink
		var f2: Dictionary = Game.finish_puzzle(id, rt, {})
		check.call(bool(f1.first_time), "reward: %s first finish was not recorded" % id)
		check.call(not bool(f2.first_time), "reward: %s replay was recorded as a first time" % id)
		check.call(Game.inventory.ink == ink1, "reward: %s sort replay paid ink again" % id)
		check.call(ink1 - ink0 > 0 or _count_kind(content.levels[id], "ink") == 0,
			"reward: %s paid no ink for a first finish" % id)
		check.call(Game.puzzle_in_progress.is_empty(), "restart: %s left a half-played puzzle behind after finishing" % id)
		out.sorts += 1

# --- a save written now must come back the same, and nothing that should not survive may
func _restart() -> void:
	Game.save_now()
	var g2 = load("res://src/services/game.gd").new()
	g2.boot(SAVE)
	check.call(g2.inventory.ink == Game.inventory.ink, "restart: ink came back as %d, not %d" % [g2.inventory.ink, Game.inventory.ink])
	check.call(g2.inventory.stickers == Game.inventory.stickers, "restart: stickers came back as %d, not %d" % [g2.inventory.stickers, Game.inventory.stickers])
	check.call(g2.progression.levels.size() == Game.progression.levels.size(),
		"restart: %d levels came back, %d were saved" % [g2.progression.levels.size(), Game.progression.levels.size()])
	var drifted := []
	for k in Game.progression.levels:
		var a: Dictionary = Game.progression.levels[k]
		var b: Dictionary = g2.progression.levels.get(k, {})
		if bool(b.get("done", false)) != bool(a.get("done", false)) or int(b.get("stamps", 0)) != int(a.get("stamps", 0)) \
				or int(b.get("best_moves", 0)) != int(a.get("best_moves", 0)):
			drifted.append(str(k))
	check.call(drifted.is_empty(), "restart: %d levels came back with different progress: %s" % [drifted.size(), ", ".join(drifted.slice(0, 5))])
	check.call(g2.world.keepsakes.size() == Game.world.keepsakes.size(), "restart: keepsakes came back as %d, not %d" % [g2.world.keepsakes.size(), Game.world.keepsakes.size()])
	check.call(g2.world.owned_decorations.size() == Game.world.owned_decorations.size(), "restart: decorations came back as %d, not %d" % [g2.world.owned_decorations.size(), Game.world.owned_decorations.size()])
	check.call(str(g2.settings.locale) == str(Game.settings.locale), "restart: language came back as %s, not %s" % [str(g2.settings.locale), str(Game.settings.locale)])

	# a half-played board must survive a restart, and must not survive being finished
	var id := str(content.level_order.get("quiet_garden", [""])[0])
	var rt: PuzzleRuntime = g2.start_puzzle(id)
	var path: Array = PuzzleSolver.new().solve(rt)
	if not path.is_empty():
		var mv: Dictionary = path[0]
		if mv.to == "@tray":
			rt.to_tray(mv.obj)
		else:
			rt.place(mv.obj, mv.to)
		g2.save_puzzle(id, rt)
		g2.save_now()
		var g3 = load("res://src/services/game.gd").new()
		g3.boot(SAVE)
		check.call(str(g3.puzzle_in_progress.get("level_id", "")) == id, "restart: the half-played board on %s was not saved" % id)
		var rt2: PuzzleRuntime = g3.start_puzzle(id)
		check.call(rt2.moves == rt.moves, "restart: the resumed board has %d moves, the saved one had %d" % [rt2.moves, rt.moves])
		for mv2 in path.slice(1):
			var res: Dictionary = rt2.to_tray(mv2.obj) if mv2.to == "@tray" else rt2.place(mv2.obj, mv2.to)
			if not res.ok:
				break
		check.call(rt2.completed, "restart: the resumed board could not be finished")
		g3.finish_puzzle(id, rt2, {})
		check.call(g3.puzzle_in_progress.is_empty(), "restart: finishing a resumed board left its snapshot in the save")
		var saved: Dictionary = g3.profile()
		check.call(not saved.has("tray") and not saved.has("piles"), "restart: the save carries a raw puzzle board")

	# a board nobody finished must not count as a level done
	var g4 = load("res://src/services/game.gd").new()
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_probe.json"))
	g4.boot("user://playtest_probe.json")
	g4.new_game()
	var untouched: PuzzleRuntime = g4.make_runtime(id)
	var claimed: Dictionary = g4.finish_puzzle(id, untouched, {})
	check.call(not bool(claimed.get("first_time", false)),
		"reward: finish_puzzle recorded %s as done without the board ever being completed" % id)
