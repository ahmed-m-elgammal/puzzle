extends RefCounted
## Return nudges as pure decisions: when a nudge is due, which copy it uses, quiet hours, the
## two-nudge cap, and the reset when the player comes back.
## Spec: docs/game-center-notifications-plan.md §6.3 to §6.7.
##
## The OS delivery is out of scope here (plan §9: that is device-only). What is tested is the planner:
## given a save and a timestamp, what would be scheduled.
var t
const U := preload("res://tests/gc_util.gd")

const AT_KEYS := ["at", "when", "fire_at", "time", "scheduled_at", "date"]

func run() -> void:
	print("SUITE test_gc_nudges")
	var c := Content.new()
	c.load_all()
	var fn := _find_planner()
	if fn.is_empty():
		t.check(false, "a pure nudge planner exists (plan §4.1 src/core/meta/nudge_plan.gd, §6.3): none found that is callable headless")
		return
	print("  planner: ", fn.path, "::", fn.name, " (", fn.variant, ")")

	var today := U.today_string()
	var now := U.day_ts(today) + 6 * 3600
	var empty_world := _world(c, [], [], [])

	# ---------- permission and switches ----------
	for perm in ["unknown", "denied", "off"]:
		var prof := _profile(c, empty_world, {"permission": perm, "last_active_date": U.add_days(today, -4)})
		t.check(_pick(fn, prof, now).is_empty(), "nothing is scheduled when permission is '%s' (plan §6.7)" % perm)

	# ---------- the lapse trigger: 3 then 10 local calendar days ----------
	for d in [0, 1, 2]:
		var prof := _profile(c, empty_world, {"last_active_date": U.add_days(today, -d)})
		t.check(_pick(fn, prof, now).is_empty(), "%d day(s) away is too soon to nudge (first is at 3)" % d)

	var day3 := _pick(fn, _profile(c, empty_world, {"last_active_date": U.add_days(today, -3)}), now)
	t.check(not day3.is_empty(), "3 days away schedules the first nudge (plan §6.3)")
	var day9 := _pick(fn, _profile(c, empty_world, {"last_active_date": U.add_days(today, -9), "nudge_count": 1}), now)
	t.check(day9.is_empty(), "9 days away with one nudge sent does not schedule the second (that is at 10)")
	var day10 := _pick(fn, _profile(c, empty_world, {"last_active_date": U.add_days(today, -10), "nudge_count": 1}), now)
	t.check(not day10.is_empty(), "10 days away schedules the second and last nudge (plan §6.3)")
	t.check(JSON.stringify(day10) != JSON.stringify(day3), "the second nudge uses its own copy, not the first's (plan §6.5)")

	# ---------- clock guards ----------
	var future := _profile(c, empty_world, {"last_active_date": U.add_days(today, 3)})
	t.check(_pick(fn, future, now).is_empty(), "a last-active date in the future schedules nothing (clock moved back, plan §6.3)")
	var ancient := _profile(c, empty_world, {"last_active_date": U.add_days(today, -200)})
	t.check(_pick(fn, ancient, now).is_empty(), "a save 200 days old schedules nothing (no burst of stale nudges, plan §6.3)")

	# ---------- the cap ----------
	var capped := _profile(c, empty_world, {"last_active_date": U.add_days(today, -30), "nudge_count": 2})
	t.check(_pick(fn, capped, now).is_empty(), "after two nudges nothing is scheduled until the player returns (plan §6.7)")

	# ---------- quiet hours 09:00 to 20:30 ----------
	if not day3.is_empty():
		var at := _at_of(day3)
		if at <= 0:
			t.check(false, "the plan carries the time to fire at; keys were %s" % str(day3.keys()))
		else:
			var clk := U.clock_of(at)
			var ok := _in_quiet(int(clk.utc_h), int(clk.utc_m)) or _in_quiet(int(clk.local_h), int(clk.local_m))
			t.check(ok, "the nudge fires inside 09:00..20:30 (plan §6.6): utc %02d:%02d local %02d:%02d" % [int(clk.utc_h), int(clk.utc_m), int(clk.local_h), int(clk.local_m)])
			t.check(at > now - 3600, "the nudge fires in the future, not in the past")

	# ---------- copy is chosen from what is true in the save (plan §6.4) ----------
	# a visitor waiting: juniper appears once garden_path_project is restored
	var visitor_world := _world(c, ["garden_path_project"], [], [])
	# an unread letter and no visitor: complete a project that unlocks a letter but no visitor
	var letter_project := _letter_only_project(c)
	var letter_world := _world(c, [letter_project], [], []) if letter_project != "" else _world(c, [], [], [])
	# neither: nothing restored, and the letters that unlock on their own are already read
	var always_unread: Array = []
	for lt in c.letters:
		if str(lt.get("after", "")) == "" and str(lt.get("after_visitor", "")) == "":
			always_unread.append(str(lt.id))
	var plain_world := _world(c, [], always_unread, [])

	var p_visitor := _pick(fn, _profile(c, visitor_world, {"last_active_date": U.add_days(today, -4)}), now)
	var p_letter := _pick(fn, _profile(c, letter_world, {"last_active_date": U.add_days(today, -4)}), now)
	var p_plain := _pick(fn, _profile(c, plain_world, {"last_active_date": U.add_days(today, -4)}), now)
	t.check(not p_visitor.is_empty() and not p_letter.is_empty() and not p_plain.is_empty(), "a nudge is produced for a waiting visitor, an unread letter and a bare save")
	t.check(JSON.stringify(p_visitor) != JSON.stringify(p_plain), "a waiting visitor changes the nudge copy (plan §6.4 priority 1)")
	t.check(JSON.stringify(p_letter) != JSON.stringify(p_plain), "an unread letter changes the nudge copy (plan §6.4 priority 2)")
	t.check(JSON.stringify(p_visitor) != JSON.stringify(p_letter), "a waiting visitor wins over an unread letter (plan §6.4 priority 1 over 2)")

	# a nudge only ever points at something that exists
	if not p_visitor.is_empty():
		var txt := JSON.stringify(p_visitor)
		t.check(not txt.contains("null"), "the visitor nudge resolves its facts, no null in the copy: " + txt.substr(0, 160))

	# ---------- the reset when the player comes back ----------
	_reset_check(fn, c, empty_world, today, now)

# --------------------------------------------------------------------------------------------------

func _reset_check(fn: Dictionary, c: Content, world: Dictionary, today: String, now: int) -> void:
	var name := U.pick_method(fn.script, ["on_return", "note_return", "mark_return", "returned", "reset_on_return", "reset_return", "on_focus"])
	if name == "":
		t.check(false, "the planner owns the return reset as a testable function (plan §6.7, §9); methods: %s" % str(U.method_names(fn.script)))
		return
	var prof := _profile(c, world, {"last_active_date": U.add_days(today, -6), "nudge_count": 2, "last_nudge": now - 86400})
	var args: Array = [prof]
	if U.arity(fn.script, name) == 2:
		args.append(now)
	var res = fn.obj.callv(name, args)
	var out: Dictionary = res if typeof(res) == TYPE_DICTIONARY else prof
	var notify: Dictionary = out.get("notify", {})
	t.check(int(notify.get("nudge_count", -1)) == 0, "returning resets nudge_count to 0 (plan §6.7): got %s" % str(notify.get("nudge_count", "missing")))
	t.check(str(notify.get("last_active_date", "")) == today, "returning sets last_active_date to today: got %s" % str(notify.get("last_active_date", "")))

func _in_quiet(h: int, m: int) -> bool:
	var mins := h * 60 + m
	return mins >= 9 * 60 and mins <= 20 * 60 + 30

## The unix timestamp the plan says to fire at, from whichever key carries it.
func _at_of(plan: Dictionary) -> int:
	for k in AT_KEYS:
		if plan.has(k):
			var v = plan[k]
			if typeof(v) in [TYPE_INT, TYPE_FLOAT] and int(v) > 1000000000:
				return int(v)
	for k in plan:
		var v = plan[k]
		if typeof(v) in [TYPE_INT, TYPE_FLOAT] and int(v) > 1000000000:
			return int(v)
	return 0

func _world(c: Content, completed: Array, letters_read: Array, visitors_done: Array) -> Dictionary:
	var w := WorldState.new().setup(c)
	for p in completed:
		w.completed[str(p)] = true
	for l in letters_read:
		w.letters_read[str(l)] = true
	for v in visitors_done:
		w.visitors_done[str(v)] = true
	return w.to_dict()

func _profile(c: Content, world: Dictionary, notify_over: Dictionary) -> Dictionary:
	var today := U.today_string()
	var notify := {"permission": "granted", "last_active": U.day_ts(today), "last_active_date": today,
		"nudge_count": 0, "last_nudge": 0, "asked_at": 0, "pending_action": {}}
	for k in notify_over:
		notify[k] = notify_over[k]
	return {
		"settings": {"time_of_day": "auto", "locale": "en"},
		"tutorial": {},
		"inventory": {"items": {}, "ink": 0, "stickers": 0},
		"merge": {"board": [], "discovered": []},
		"world": world,
		"progress": {"levels": {}},
		"puzzle_in_progress": {},
		"events": [],
		"meta": {"counters": {}, "unlocked": {}},
		"notify": notify,
		"platform": {"gc_enabled": false, "gc_authenticated": false, "best_score": 0, "submitted_score": 0, "pending_unlocks": [], "pending_score": 0},
	}

## A project whose restoration unlocks a letter but does not make a visitor wait.
func _letter_only_project(c: Content) -> String:
	var visitor_afters := {}
	for vid in c.visitors:
		visitor_afters[str(c.visitors[vid].get("after", ""))] = true
	for lt in c.letters:
		var a := str(lt.get("after", ""))
		if a != "" and not visitor_afters.has(a) and c.projects.has(a):
			return a
	return ""

func _find_planner() -> Dictionary:
	var files := U.find_files([
		"res://src/core/meta/nudge_plan.gd", "res://src/core/meta/nudge.gd", "res://src/core/meta/nudges.gd",
		"res://src/core/notify/nudge_plan.gd",
	], ["nudge_count", "days_away"])
	var variants := [
		["profile", "now"],
		["profile", "now", "content"],
		["content", "profile", "now"],
	]
	for path in files:
		var s := U.script_at(path)
		if s == null:
			continue
		var o = U.make(s)
		if o == null:
			continue
		for m in U.methods(s):
			if not ["pick", "plan", "next", "choose", "decide", "plan_for"].has(str(m.name)):
				continue
			for v in variants:
				if int(m.args) != v.size():
					continue
				var cand := {"path": path, "script": s, "name": m.name, "variant": v, "obj": o, "content": null}
				var today := U.today_string()
				var now := U.day_ts(today) + 6 * 3600
				var due := _pick(cand, _profile(null, _world(Content.new(), [], [], []), {"last_active_date": U.add_days(today, -4)}), now)
				var not_due := _pick(cand, _profile(null, _world(Content.new(), [], [], []), {"last_active_date": today}), now)
				if not due.is_empty() and not_due.is_empty():
					return cand
	return {}

func _pick(fn: Dictionary, profile: Dictionary, now: int) -> Dictionary:
	var args: Array = []
	for kind in fn.variant:
		match str(kind):
			"profile": args.append(profile)
			"now": args.append(now)
			"content":
				if fn.get("content", null) == null:
					var c := Content.new()
					c.load_all()
					fn["content"] = c
				args.append(fn["content"])
			_: args.append(null)
	var out = fn.obj.callv(fn.name, args)
	return out if typeof(out) == TYPE_DICTIONARY else {}
