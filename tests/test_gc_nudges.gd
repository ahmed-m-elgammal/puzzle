extends RefCounted
## Return nudges as pure decisions: when a nudge is due, which copy it uses, quiet hours, the two-nudge
## cap, the clock guards, and the keys the banner will render.
## Spec: docs/game-center-notifications-plan.md §6.3 to §6.7.
##
## Contract the game uses (src/core/meta/nudge_plan.gd): plan(facts, now, bias_min) returns
##   {}                      nothing to do
##   {"rebase": true}        reset last_active_date, schedule nothing
##   {"items": [...]}        1 or 2 notifications, each {at, delay, copy, title_key, body_key, args, action}
## The planner schedules AHEAD at pause (the player is in the app, so days_away is always 0 there and
## iOS cannot run the game later to schedule). That is the builder's documented correction to §6.3; the
## numbers it keeps are the plan's: first at 3 days, second at 10, 18:30, cap 2.
var t
const U := preload("res://tests/gc_util.gd")

func run() -> void:
	print("SUITE test_gc_nudges")
	var c := Content.new()
	c.load_all()
	var s := U.script_at(U.find_file(["res://src/core/meta/nudge_plan.gd"], ["nudge_count", "days_away"]))
	if s == null:
		t.check(false, "a pure nudge planner exists (plan §4.1, §6.3): none found")
		return
	var o = U.make(s)
	if o == null or not o.has_method("plan"):
		t.check(false, "NudgePlan has plan(facts, now, bias_min); methods: %s" % str(U.method_names(s)))
		return
	if U.arity(s, "plan") != 3:
		t.check(false, "NudgePlan.plan takes (facts, now, bias_min): arity %d" % U.arity(s, "plan"))
		return
	print("  planner: NudgePlan.plan(facts, now, bias_min)")

	var today := U.today_string()
	var now := U.day_ts(today) + 4 * 3600     # 16:00 UTC today
	var bias := 0

	# ---------- permission and the cap ----------
	for perm in ["unknown", "denied", "off", "unavailable", ""]:
		t.check(_plan(o, _facts({"permission": perm, "last_active_date": today}), now, bias).is_empty(),
			"nothing is scheduled when permission is '%s' (plan §6.7)" % perm)

	var capped := _plan(o, _facts({"permission": "granted", "last_active_date": today, "nudge_count": 2}), now, bias)
	t.check(capped.is_empty(), "after two nudges nothing is scheduled until the player returns (plan §6.7)")

	# ---------- scheduling ahead: first at +3 days, second at +10, both 18:30 local ----------
	var p0 := _plan(o, _facts({"permission": "granted", "last_active_date": today}), now, bias)
	var items: Array = p0.get("items", [])
	t.check(items.size() == 2, "a fresh absence schedules exactly two nudges (plan §6.7 cap): got %d" % items.size())
	if items.size() == 2:
		t.check(int(items[0].at) == _at(today, 3), "the first nudge is 3 days after the last active day (plan §6.3): %s vs %s" % [U.date_of(int(items[0].at)), U.date_of(_at(today, 3))])
		t.check(int(items[1].at) == _at(today, 10), "the second nudge is 10 days after it (plan §6.3)")
		for it in items:
			var clk := U.clock_of(int(it.at))
			t.check(int(clk.utc_h) == 18 and int(clk.utc_m) == 30, "the nudge fires at 18:30 local (plan §6.3): got %02d:%02d" % [int(clk.utc_h), int(clk.utc_m)])
			t.check(_in_quiet(int(clk.utc_h), int(clk.utc_m)), "18:30 is inside the 09:00..20:30 quiet window (plan §6.6)")
			t.check(int(it.at) > now, "a scheduled nudge is never in the past")
			t.check(int(it.delay) == int(it.at) - now, "delay matches the fire time")

	# ---------- the cap is per absence: one already scheduled means only the second ----------
	var p1 := _plan(o, _facts({"permission": "granted", "last_active_date": today, "nudge_count": 1}), now, bias)
	var items1: Array = p1.get("items", [])
	t.check(items1.size() == 1, "with one nudge already sent, only the second is scheduled: got %d" % items1.size())
	if items1.size() == 1:
		t.check(str(items1[0].copy) == "second", "the remaining nudge uses the second-nudge copy (plan §6.5)")

	# ---------- a day that has gone by is dropped, not fired late ----------
	var p5 := _plan(o, _facts({"permission": "granted", "last_active_date": U.add_days(today, -5)}), now, bias)
	var items5: Array = p5.get("items", [])
	t.check(items5.size() == 1, "5 days into an absence the stale first nudge is dropped and only the second remains: got %d" % items5.size())
	var p11 := _plan(o, _facts({"permission": "granted", "last_active_date": U.add_days(today, -11)}), now, bias)
	t.check(p11.is_empty(), "11 days into an absence both days have gone by, so nothing is scheduled")

	# ---------- clock guards ----------
	var rebase_future := _plan(o, _facts({"permission": "granted", "last_active_date": U.add_days(today, 3)}), now, bias)
	t.check(bool(rebase_future.get("rebase", false)), "a last-active date in the future rebases and schedules nothing (plan §6.3)")
	var rebase_old := _plan(o, _facts({"permission": "granted", "last_active_date": U.add_days(today, -200)}), now, bias)
	t.check(bool(rebase_old.get("rebase", false)), "a save 200 days old rebases instead of firing stale nudges (plan §6.3)")
	var rebase_none := _plan(o, _facts({"permission": "granted", "last_active_date": ""}), now, bias)
	t.check(bool(rebase_none.get("rebase", false)), "a save with no last-active date rebases")

	# ---------- quiet hours, as a function ----------
	if U.arity(s, "clamp_hour") == 1:
		var early: Dictionary = o.call("clamp_hour", 7.0)
		t.check(is_equal_approx(float(early.hour), 10.0) and int(early.day_offset) == 0, "07:00 moves to 10:00 the same day (plan §6.6)")
		var late: Dictionary = o.call("clamp_hour", 21.5)
		t.check(is_equal_approx(float(late.hour), 10.0) and int(late.day_offset) == 1, "21:30 moves to 10:00 the next day (plan §6.6)")
		var inside: Dictionary = o.call("clamp_hour", 12.0)
		t.check(is_equal_approx(float(inside.hour), 12.0) and int(inside.day_offset) == 0, "a time inside the window is left alone")
	else:
		t.check(false, "NudgePlan has clamp_hour(hour) so the quiet-hours rule is testable on its own (plan §6.6)")

	# ---------- the copy is chosen from what is true in this save (plan §6.4) ----------
	var base := {"permission": "granted", "last_active_date": today}
	var p_visitor := _plan(o, _facts(_merge(base, {"visitor": {"resident": "visitor:juniper", "item": "twig_bundle", "place": "quiet_garden"}})), now, bias)
	var p_letter := _plan(o, _facts(_merge(base, {"letter": {"id": "l_path", "resident": "wren", "place": "quiet_garden"}})), now, bias)
	var p_project := _plan(o, _facts(_merge(base, {"project": {"id": "garden_path_project", "item": "twig_bundle", "place": "quiet_garden"}})), now, bias)
	var p_plain := _plan(o, _facts(base), now, bias)
	for pair in [["visitor", p_visitor], ["letter", p_letter], ["project", p_project], ["fallback", p_plain]]:
		var it := _first_item(pair[1])
		t.check(not it.is_empty(), "a nudge is produced for the %s case" % pair[0])
		if not it.is_empty():
			t.check(str(it.copy) == str(pair[0]), "the %s case uses the %s copy (plan §6.4 priority order): got %s" % [pair[0], pair[0], str(it.copy)])
	t.check(str(_first_item(p_visitor).get("copy", "")) != str(_first_item(p_plain).get("copy", "")), "a waiting visitor changes the copy, it is not the generic one")

	# the second nudge always uses its own gentle copy
	var second: Dictionary = items[1] if items.size() > 1 else {}
	if not second.is_empty():
		t.check(str(second.copy) == "second", "the second nudge uses the second-nudge copy (plan §6.5): got %s" % str(second.copy))

	# ---------- the keys the banner renders really exist, in both languages ----------
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	for it in items + items1 + [_first_item(p_visitor), _first_item(p_letter), _first_item(p_project), _first_item(p_plain)]:
		if it.is_empty():
			continue
		for f in ["title_key", "body_key"]:
			var k := str(it.get(f, ""))
			t.check(k != "", "each scheduled nudge carries a %s" % f)
			if k != "":
				t.check(en.has(k), "%s exists in English: %s" % [f, k])
				t.check(ar.has(k), "%s exists in Arabic: %s" % [f, k])

	# ---------- a tap goes somewhere real ----------
	var vit := _first_item(p_visitor)
	if not vit.is_empty():
		t.check(str(vit.get("action", {}).get("action", "")) == "page", "a visitor nudge opens the place")
		t.check(c.pages.has(str(vit.get("action", {}).get("place", ""))), "the place it opens exists: %s" % str(vit.get("action", {}).get("place", "")))
	var lit := _first_item(p_letter)
	if not lit.is_empty():
		t.check(str(lit.get("action", {}).get("action", "")) == "letter", "a letter nudge opens the letter")

	# ---------- determinism ----------
	t.check(JSON.stringify(_plan(o, _facts(base), now, bias)) == JSON.stringify(p_plain), "the same facts and clock give the same plan")

# --------------------------------------------------------------------------------------------------

## Unix time for 18:30 local, `days` after `date`, with a zero UTC bias.
func _at(date: String, days: int) -> int:
	return (int(U.day_ts(date) / 86400) + days) * 86400 + 18 * 3600 + 30 * 60

func _in_quiet(h: int, m: int) -> bool:
	var mins := h * 60 + m
	return mins >= 9 * 60 and mins <= 20 * 60 + 30

func _facts(over: Dictionary) -> Dictionary:
	var f := {"permission": "granted", "nudge_count": 0, "last_active_date": U.today_string(), "place": "quiet_garden"}
	for k in over:
		f[k] = over[k]
	return f

func _merge(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := a.duplicate()
	for k in b:
		out[k] = b[k]
	return out

func _plan(o, facts: Dictionary, now: int, bias: int) -> Dictionary:
	var out = o.call("plan", facts, now, bias)
	return out if typeof(out) == TYPE_DICTIONARY else {}

func _first_item(plan: Dictionary) -> Dictionary:
	var items: Array = plan.get("items", [])
	return items[0] if not items.is_empty() else {}
