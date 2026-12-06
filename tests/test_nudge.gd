extends RefCounted
## Return nudges: calendar days, the 3/10 day schedule, the two-nudge cap, quiet hours, the rebase guards and the copy.
var t

func run() -> void:
	_dates()
	_gates()
	_schedule()
	_quiet_hours()
	_copy()
	_locale()
	_permission()

func _dates() -> void:
	t.check(NudgePlan.date_days("2026-12-06") - NudgePlan.date_days("2026-12-03") == 3, "calendar days differ by three")
	t.check(NudgePlan.date_days("2026-03-01") - NudgePlan.date_days("2026-02-28") == 1, "a short month counts as one day")
	t.check(NudgePlan.date_days("2026-12-06") - NudgePlan.date_days("2025-12-06") == 365, "a year is 365 days")
	t.check(NudgePlan.date_days("nope") == -1, "a malformed date is rejected")
	t.check(NudgePlan.local_date(NudgePlan.at_local("2026-12-06", 0, 12.0, 0), 0) == "2026-12-06", "local date round trips")
	t.check(NudgePlan.local_date(NudgePlan.at_local("2026-12-06", 0, 12.0, 120), 120) == "2026-12-06", "the timezone bias is applied once")
	t.check(is_equal_approx(NudgePlan.local_hour(NudgePlan.at_local("2026-12-06", 0, 18.5, 0), 0), 18.5), "local hour round trips")

func _gates() -> void:
	var now := NudgePlan.at_local("2026-12-10", 0, 12.0, 0)
	var facts := {"permission": "granted", "nudge_count": 0, "last_active_date": "2026-12-10"}
	for p in ["unknown", "denied", "off", ""]:
		var f := facts.duplicate()
		f["permission"] = p
		t.check(NudgePlan.plan(f, now, 0).is_empty(), "no nudge when the permission is %s" % p)
	var capped := facts.duplicate()
	capped["nudge_count"] = NudgePlan.CAP
	t.check(NudgePlan.plan(capped, now, 0).is_empty(), "no third nudge")
	for last in ["2026-12-11", "2026-10-01", ""]:
		var f2 := facts.duplicate()
		f2["last_active_date"] = last
		t.check(bool(NudgePlan.plan(f2, now, 0).get("rebase", false)), "a %s last-active date rebases instead of firing" % last)
	var edge := facts.duplicate()
	edge["last_active_date"] = "2026-10-11"
	t.check(not bool(NudgePlan.plan(edge, now, 0).get("rebase", false)), "60 days away is still in range")

func _schedule() -> void:
	var now := NudgePlan.at_local("2026-12-10", 0, 12.0, 0)
	var facts := {"permission": "granted", "nudge_count": 0, "last_active_date": "2026-12-10"}
	var items: Array = NudgePlan.plan(facts, now, 0).get("items", [])
	t.check(items.size() == 2, "a pause schedules both nudges ahead")
	t.check(int(items[0].at) == NudgePlan.at_local("2026-12-10", 3, 18.5, 0), "the first lands three days later at 18:30")
	t.check(int(items[1].at) == NudgePlan.at_local("2026-12-10", 10, 18.5, 0), "the second lands ten days later at 18:30")
	t.check(int(items[0].delay) == 3 * 86400 + 6 * 3600 + 1800, "the delay is measured from the pause")
	t.check(int(items[1].delay) == 10 * 86400 + 6 * 3600 + 1800, "the second delay is measured the same way")
	# one already pending: only the second is left
	var one := facts.duplicate()
	one["nudge_count"] = 1
	var left: Array = NudgePlan.plan(one, now, 0).get("items", [])
	t.check(left.size() == 1, "one nudge left when one is already pending")
	t.check(int(left[0].at) == NudgePlan.at_local("2026-12-10", 10, 18.5, 0), "the one left is the ten-day nudge")
	t.check(str(left[0].copy) == "second", "the ten-day nudge uses the gentle copy")
	# a day that has already gone by is dropped, never fired late
	var stale := facts.duplicate()
	stale["last_active_date"] = "2026-12-06"
	var late: Array = NudgePlan.plan(stale, now, 0).get("items", [])
	t.check(late.size() == 1, "a nudge whose day has gone is dropped")
	t.check(int(late[0].at) == NudgePlan.at_local("2026-12-06", 10, 18.5, 0), "the ten-day one is still ahead")
	# both gone: nothing at all
	var older := facts.duplicate()
	older["last_active_date"] = "2026-11-01"
	t.check(NudgePlan.plan(older, now, 0).is_empty(), "nothing is scheduled when both days have gone")

func _quiet_hours() -> void:
	t.check(is_equal_approx(float(NudgePlan.clamp_hour(7.0).hour), NudgePlan.EARLY_HOUR), "a 7:00 nudge waits for 10:00")
	t.check(int(NudgePlan.clamp_hour(7.0).day_offset) == 0, "an early nudge stays on the same day")
	t.check(is_equal_approx(float(NudgePlan.clamp_hour(22.0).hour), NudgePlan.EARLY_HOUR), "a 22:00 nudge moves to 10:00")
	t.check(int(NudgePlan.clamp_hour(22.0).day_offset) == 1, "a late nudge moves to the next day")
	t.check(is_equal_approx(float(NudgePlan.clamp_hour(12.0).hour), 12.0), "midday is left alone")
	t.check(NudgePlan.PREFERRED_HOUR >= NudgePlan.QUIET_START and NudgePlan.PREFERRED_HOUR <= NudgePlan.QUIET_END, "18:30 is inside the quiet window")
	# a pause late at night still schedules for 18:30, never inside the player's night
	var now := NudgePlan.at_local("2026-12-10", 0, 23.0, 0)
	var items: Array = NudgePlan.plan({"permission": "granted", "nudge_count": 0, "last_active_date": "2026-12-10"}, now, 0).get("items", [])
	t.check(items.size() == 2, "a midnight pause still plans both")
	for it in items:
		t.check(is_equal_approx(NudgePlan.local_hour(int(it.at), 0), NudgePlan.PREFERRED_HOUR), "every scheduled nudge lands at 18:30 local")

func _copy() -> void:
	var now := NudgePlan.at_local("2026-12-10", 0, 12.0, 0)
	var facts := {"permission": "granted", "nudge_count": 0, "last_active_date": "2026-12-10", "place": "quiet_garden"}
	var fallback: Array = NudgePlan.plan(facts, now, 0).get("items", [])
	t.check(str(fallback[0].copy) == "fallback", "with nothing true in the save, the fallback copy is used")
	t.check(str(fallback[0].title_key) == "nudge.fallback.title", "the fallback title key is the planner's")
	t.check(int(fallback[0].args.days) == NudgePlan.FIRST_DAYS, "the fallback says how many days it will have been")
	# a waiting visitor wins
	var with_visitor := facts.duplicate()
	with_visitor["visitor"] = {"resident": "visitor:juniper", "item": "folded_note", "place": "quiet_garden"}
	var pv: Array = NudgePlan.plan(with_visitor, now, 0).get("items", [])
	t.check(str(pv[0].copy) == "visitor", "a waiting visitor outranks everything")
	t.check(str(pv[0].args.resident) == "visitor:juniper", "the visitor copy carries the visitor id")
	t.check(str(pv[0].action.place) == "quiet_garden", "tapping it opens the place the visitor is in")
	# then a letter
	var with_letter := facts.duplicate()
	with_letter["letter"] = {"id": "l_path", "resident": "wren", "place": "quiet_garden"}
	var pl: Array = NudgePlan.plan(with_letter, now, 0).get("items", [])
	t.check(str(pl[0].copy) == "letter", "an unread letter outranks a project")
	t.check(str(pl[0].action.action) == "letter" and str(pl[0].action.id) == "l_path", "a letter nudge opens that letter")
	# then a project
	var with_project := facts.duplicate()
	with_project["project"] = {"id": "garden_path_project", "item": "flat_stone", "place": "quiet_garden"}
	var pp: Array = NudgePlan.plan(with_project, now, 0).get("items", [])
	t.check(str(pp[0].copy) == "project", "an unfinished project is used when nothing better is true")
	t.check(str(pp[0].args.project) == "garden_path_project", "the project copy carries the project id")
	# the second nudge ignores all of that on purpose
	var second := facts.duplicate()
	second["visitor"] = {"resident": "visitor:juniper", "item": "folded_note", "place": "quiet_garden"}
	var both: Array = NudgePlan.plan(second, now, 0).get("items", [])
	t.check(str(both[1].copy) == "second", "the second nudge is the gentle generic one")

func _locale() -> void:
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	for copy in NudgePlan.COPY:
		for k in [NudgePlan.COPY[copy].title, NudgePlan.COPY[copy].body]:
			t.check(en.has(k), "en has " + k)
			t.check(ar.has(k), "ar has " + k)
	for k in ["nudge.ask_title", "nudge.ask_yes", "nudge.ask_no"]:
		t.check(en.has(k) and ar.has(k), "both locales have " + k)

## The permission state machine: the player's own "off" outranks the system permission, at every launch and pause.
func _permission() -> void:
	t.check(NudgePlan.next_permission("unknown", true) == "granted", "an unknown permission becomes granted")
	t.check(NudgePlan.next_permission("unavailable", true) == "granted", "a late install becomes granted")
	t.check(NudgePlan.next_permission("off", true) == "off", "an explicit off is never overwritten by the system")
	t.check(NudgePlan.next_permission("off", false) == "off", "an explicit off stays off")
	t.check(NudgePlan.next_permission("granted", true) == "granted", "granted is stable")
	t.check(NudgePlan.next_permission("granted", false) == "denied", "revoking in iOS settings is picked up")
	t.check(NudgePlan.next_permission("denied", false) == "denied", "denied stays denied")
	t.check(NudgePlan.next_permission("denied", true) == "granted", "granting it in iOS settings is picked up")
