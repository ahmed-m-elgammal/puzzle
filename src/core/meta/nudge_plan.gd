class_name NudgePlan
extends RefCounted
## Pure planner for return nudges. Takes facts and a clock, returns the notifications to schedule (or {}).
## No scene tree, no plugin, no Loc: the copy keys and content ids come back here and Notify renders them at
## schedule time, in whatever language the player is using then.
##
## The rules, and one deliberate correction to docs/game-center-notifications-plan.md section 6.3:
##  - the plan says "compute days_away on every pause and schedule when it is >= 3". A pause happens while the
##    player is in the app, so days_away is always 0 there and nothing would ever be scheduled. iOS cannot run
##    the game to schedule a nudge later, so the nudge has to be handed to the system before the app closes.
##    This planner therefore schedules AHEAD, at pause: the first nudge for three days after the last day the
##    player was here, the second for ten days after it. Same numbers, same copy, same cap, and it actually fires.
##  - local calendar dates, not elapsed seconds, so DST and timezone moves cannot stretch or shorten the gap;
##  - 18:30 local, always inside the 09:00-20:30 quiet window;
##  - at most two pending, and a nudge whose day has already gone by is dropped rather than fired late;
##  - a clock moved back (days_away < 0) or jumped forward (days_away > 60) rebases and schedules nothing.

const FIRST_DAYS := 3
const SECOND_DAYS := 10
const CAP := 2
const QUIET_START := 9.0
const QUIET_END := 20.5
const PREFERRED_HOUR := 18.5
const EARLY_HOUR := 10.0
const MAX_DAYS := 60

## copy -> the two string keys Notify renders.
const COPY := {
	"visitor": {"title": "nudge.visitor.title", "body": "nudge.visitor.body"},
	"letter": {"title": "nudge.letter.title", "body": "nudge.letter.body"},
	"project": {"title": "nudge.project.title", "body": "nudge.project.body"},
	"fallback": {"title": "nudge.fallback.title", "body": "nudge.fallback.body"},
	"second": {"title": "nudge.second.title", "body": "nudge.second.body"},
}

## "YYYY-MM-DD" -> whole days since the epoch, or -1 when the string is not a date.
## Time.get_unix_time_from_datetime_dict treats both ends as UTC, so the difference is a clean day count.
static func date_days(d: String) -> int:
	var p := d.split("-")
	if p.size() != 3:
		return -1
	if not p[0].is_valid_int() or not p[1].is_valid_int() or not p[2].is_valid_int():
		return -1
	var t := Time.get_unix_time_from_datetime_dict({"year": int(p[0]), "month": int(p[1]), "day": int(p[2]), "hour": 0, "minute": 0, "second": 0})
	return int(t / 86400)

## Local wall-clock date for a unix time, given the system's UTC bias in minutes.
static func local_date(now: int, bias_min: int) -> String:
	var d := Time.get_datetime_dict_from_unix_time(now + bias_min * 60)
	return "%04d-%02d-%02d" % [int(d.year), int(d.month), int(d.day)]

## Local wall-clock hour (0..23.99) for a unix time.
static func local_hour(now: int, bias_min: int) -> float:
	var d := Time.get_datetime_dict_from_unix_time(now + bias_min * 60)
	return float(d.hour) + float(d.minute) / 60.0

## Moves a delivery hour into the quiet-hours window: too early waits for 10:00 the same day,
## too late waits for 10:00 the next day. Returns {hour, day_offset}.
static func clamp_hour(hour: float) -> Dictionary:
	if hour < QUIET_START:
		return {"hour": EARLY_HOUR, "day_offset": 0}
	if hour > QUIET_END:
		return {"hour": EARLY_HOUR, "day_offset": 1}
	return {"hour": hour, "day_offset": 0}

## What the stored permission becomes once the system answers. The player's own "off" always wins: the OS can have
## granted permission and the player still not want nudges, and that choice must survive every launch and pause.
static func next_permission(prev: String, os_granted: bool) -> String:
	if os_granted:
		if prev == "off" or prev == "granted":
			return prev
		return "granted"
	if prev == "granted":
		return "denied"
	return prev

## Unix time for `hour` local on the day `offset` days after `date`.
static func at_local(date: String, day_offset: int, hour: float, bias_min: int) -> int:
	var days := date_days(date) + day_offset
	return days * 86400 + int(round(hour * 3600.0)) - bias_min * 60

## facts: {permission, nudge_count, last_active_date, place,
##         visitor:{resident,item,place}, letter:{resident,place,id}, project:{id,item,place}}
## Returns {} (nothing to do), {"rebase": true} (reset last_active_date, schedule nothing),
## or {"items": [{at, delay, copy, title_key, body_key, args, action}, ...]} with 1 or 2 entries.
static func plan(facts: Dictionary, now: int, bias_min: int) -> Dictionary:
	if str(facts.get("permission", "")) != "granted":
		return {}
	var n := int(facts.get("nudge_count", 0))
	if n >= CAP:
		return {}
	var last := str(facts.get("last_active_date", ""))
	if last == "" or date_days(last) < 0:
		return {"rebase": true}
	var today := local_date(now, bias_min)
	var days_away := date_days(today) - date_days(last)
	if days_away < 0 or days_away > MAX_DAYS:
		return {"rebase": true}
	var items := []
	for i in 2:
		if i < n:
			continue                       # already scheduled or delivered in this absence
		var after := FIRST_DAYS if i == 0 else SECOND_DAYS
		var when := clamp_hour(PREFERRED_HOUR)
		var at := at_local(last, after + int(when.day_offset), float(when.hour), bias_min)
		if at <= now:
			continue                       # that day has gone by: drop it rather than fire a stale nudge
		var pick := _copy(facts, i, maxi(days_away, FIRST_DAYS))
		items.append({"at": at, "delay": at - now, "copy": pick.copy, "title_key": COPY[pick.copy].title,
			"body_key": COPY[pick.copy].body, "args": pick.args, "action": pick.action})
	if items.is_empty():
		return {}
	return {"items": items}

## The first nudge says something true about this save; the second is the gentle generic one.
static func _copy(facts: Dictionary, index: int, days: int) -> Dictionary:
	var place := str(facts.get("place", "quiet_garden"))
	if index >= 1:
		return {"copy": "second", "args": {"place": place}, "action": {"action": "page", "place": place}}
	var v: Dictionary = facts.get("visitor", {})
	if not v.is_empty():
		var vp := str(v.get("place", place))
		return {"copy": "visitor", "args": {"resident": str(v.get("resident", "")), "item": str(v.get("item", "")), "place": vp},
			"action": {"action": "page", "place": vp}}
	var lt: Dictionary = facts.get("letter", {})
	if not lt.is_empty():
		var lp := str(lt.get("place", place))
		return {"copy": "letter", "args": {"resident": str(lt.get("resident", "")), "place": lp},
			"action": {"action": "letter", "id": str(lt.get("id", "")), "place": lp}}
	var pj: Dictionary = facts.get("project", {})
	if not pj.is_empty():
		var pp := str(pj.get("place", place))
		return {"copy": "project", "args": {"project": str(pj.get("id", "")), "item": str(pj.get("item", "")), "place": pp},
			"action": {"action": "page", "place": pp}}
	return {"copy": "fallback", "args": {"days": days, "place": place}, "action": {"action": "page", "place": place}}
