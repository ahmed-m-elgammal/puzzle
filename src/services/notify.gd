extends Node
## Notify: local return nudges ("come back whenever you like"), never at launch and never more than two per absence.
##
## The decision is pure and lives in NudgePlan (dates, thresholds, quiet hours, the cap, which copy is true).
## This node owns the state in the save, renders the copy at schedule time in the player's language, and talks to the
## notification plugin through src/services/notify_bridge.gd, which is loaded only when that plugin is installed.
## With no plugin, no permission, or a denied permission, every call here is a quiet no-op and play is unaffected.

signal changed
signal permission_result(granted: bool)
signal opened(action: Dictionary)

var state: Dictionary = {}
var bridge: Node = null
var _pending: Dictionary = {}

func attach(s: Dictionary) -> void:
	state = s
	_setup_bridge()
	refresh_permission()
	if bridge != null and bridge.has_method("take_pending_id"):
		var id := int(bridge.call("take_pending_id"))
		if id > 0:
			_pending = action_for(id)
	if not Loc.locale_changed.is_connected(_on_locale_changed):
		Loc.locale_changed.connect(_on_locale_changed)

func available() -> bool:
	return bridge != null

## Whether asking the player is worth anything here. The bridge loads the plugin's script wherever the addon is,
## but only a phone has a system that can deliver a notification: on desktop and in the browser the ask would be
## a dead button, so the card does not offer it there.
func can_ask() -> bool:
	return bridge != null and (OS.has_feature("ios") or OS.has_feature("android"))

func permission() -> String:
	return str(state.get("permission", "unknown"))

## Settings row label.
func status_key() -> String:
	match permission():
		"granted": return "settings.nudges_on"
		"denied": return "settings.nudges_denied"
		"off": return "settings.off"
		_: return "settings.off"

func _setup_bridge() -> void:
	if bridge != null:
		return
	if not _plugin_present():
		return
	var script: Script = load("res://src/services/notify_bridge.gd")
	if script == null:
		return
	var b: Node = script.new()
	if not bool(b.start()):
		b.free()
		return
	add_child(b)
	b.permission_granted.connect(_on_permission.bind(true))
	b.permission_denied.connect(_on_permission.bind(false))
	b.opened_id.connect(_on_opened_id)
	bridge = b

## A notification plugin ships GDScript (a .gdip addon), so it lives in a directory of its own under addons/. The mere
## existence of res://addons is not a sign: a GDExtension such as Game Center lives there too.
const ADDON_HINTS := ["notification", "notify"]

func _plugin_present() -> bool:
	if not DirAccess.dir_exists_absolute("res://addons"):
		return false
	for d in DirAccess.get_directories_at("res://addons"):
		var n := d.to_lower()
		for hint in ADDON_HINTS:
			if n.contains(hint):
				return true
	return false

func refresh_permission() -> void:
	if bridge == null or not bridge.has_method("has_permission"):
		return
	var next := NudgePlan.next_permission(permission(), bool(bridge.call("has_permission")))
	if next != permission():
		state["permission"] = next
		changed.emit()

## Asks the system, once. The caller decides when that is: the card after the first restored project, or Settings.
func request() -> void:
	state["asked_at"] = int(Time.get_unix_time_from_system())
	if bridge == null:
		state["permission"] = "unavailable"
		Game.save_now()
		changed.emit()
		permission_result.emit(false)
		return
	Game.save_now()
	bridge.call("request")

func _on_permission(granted: bool) -> void:
	state["permission"] = "granted" if granted else "denied"
	Game.save_now()
	changed.emit()
	permission_result.emit(granted)

## The player turned nudges back on in Settings: only ask again if the system never said yes.
func enable() -> void:
	if bridge != null and bridge.has_method("has_permission") and bool(bridge.call("has_permission")):
		state["permission"] = "granted"
		Game.save_now()
		changed.emit()
		return
	request()

func disable() -> void:
	state["permission"] = "off"
	state["pending"] = {}
	cancel_all()
	Game.save_now()
	changed.emit()

func open_system_settings() -> void:
	if bridge != null and bridge.has_method("open_settings"):
		bridge.call("open_settings")

func cancel_all() -> void:
	if bridge != null and bridge.has_method("cancel_all"):
		bridge.call("cancel_all")

## Called on every pause (Game.on_pause). Returns the plan it scheduled, or {}.
func schedule() -> Dictionary:
	refresh_permission()
	if permission() != "granted" or bridge == null:
		return {}
	if int(state.get("nudge_count", 0)) >= NudgePlan.CAP:
		return {}
	var now := int(Time.get_unix_time_from_system())
	var bias := Game.tz_bias()
	var p := NudgePlan.plan(_facts(), now, bias)
	if p.is_empty():
		return {}
	if bool(p.get("rebase", false)):
		state["last_active_date"] = NudgePlan.local_date(now, bias)
		Game.save_now()
		return {}
	cancel_all()
	var pending := []
	var idx := 0
	for it in p.get("items", []):
		idx += 1
		var args := render_args(it.args)
		var ok := bool(bridge.call("schedule", idx, int(it.delay), Loc.t(str(it.title_key), args), Loc.t(str(it.body_key), args), it.action))
		if ok:
			pending.append({"id": idx, "copy": it.copy, "args": it.args, "action": it.action, "at": it.at})
	if pending.is_empty():
		return {}
	state["pending"] = pending
	state["last_nudge"] = now
	state["nudge_count"] = int(state.get("nudge_count", 0)) + pending.size()
	Game.save_now()
	changed.emit()
	return p

## A language switch must not leave an English banner on an Arabic phone: re-render the pending nudges in place.
func _on_locale_changed() -> void:
	var pending = state.get("pending", [])
	if not (pending is Array) or (pending as Array).is_empty() or bridge == null or permission() != "granted":
		return
	var now := int(Time.get_unix_time_from_system())
	cancel_all()
	for it in pending:
		var copy := str(it.get("copy", ""))
		var delay := int(it.get("at", 0)) - now
		if not NudgePlan.COPY.has(copy) or delay <= 0:
			continue
		var args := render_args(it.get("args", {}))
		bridge.call("schedule", int(it.get("id", 1)), delay, Loc.t(NudgePlan.COPY[copy].title, args),
			Loc.t(NudgePlan.COPY[copy].body, args), it.get("action", {}))

## Content ids -> the words the player will see, in the language they are using right now.
func render_args(args: Dictionary) -> Dictionary:
	var out := args.duplicate()
	if out.has("resident"):
		out["resident"] = _who(str(out.resident))
	if out.has("item"):
		out["item"] = UI.item_name(str(out.item))
	if out.has("place"):
		out["place"] = place_name(str(out.place))
	if out.has("project"):
		var pid := str(out.project)
		out["project"] = Loc.t(Game.content.projects[pid].title_key) if Game.content.projects.has(pid) else ""
	return out

func place_name(place_id: String) -> String:
	if place_id == "quiet_garden":
		return Game.garden_title()
	return Loc.t(Game.content.pages.get(place_id, {}).get("name_key", "page." + place_id))

func _who(who: String) -> String:
	if who.begins_with("visitor:"):
		var vid := who.substr(8)
		return Loc.t(Game.content.visitors.get(vid, {}).get("name_key", "visitor." + vid + ".name"))
	return Game.resident_name(who)

## Everything the planner is allowed to look at. Only facts that are actually true in this save go in here.
func _facts() -> Dictionary:
	var facts := {"permission": permission(), "nudge_count": int(state.get("nudge_count", 0)),
		"last_active_date": str(state.get("last_active_date", "")), "place": Game.world.current_place}
	var visitor := _waiting_visitor()
	if not visitor.is_empty():
		facts["visitor"] = visitor
	var unread := Story.unread_letters(Game.content, Game.world)
	if not unread.is_empty():
		var lt: Dictionary = unread[0]
		facts["letter"] = {"id": str(lt.id), "resident": str(lt.from), "place": _place_of_who(str(lt.from))}
	var project := _next_project()
	if not project.is_empty():
		facts["project"] = project
	return facts

## A visitor waiting in any place the player has open. One at a time, never expiring, so this is never a lie.
func _waiting_visitor() -> Dictionary:
	for place in Game.world.open_places():
		var v: Dictionary = Story.active_visitor(Game.content, Game.world, place)
		if not v.is_empty():
			return {"resident": "visitor:" + str(v.id), "item": str(v.wants.item_id), "place": str(v.get("place", place))}
	return {}

## The open project that is closest to being finished, with one item it still needs.
func _next_project() -> Dictionary:
	var best := {}
	var best_missing := 0x7fffffff
	for pid in Game.content.project_order:
		if Game.world.project_state(pid) != "available":
			continue
		var missing := 0
		var first_item := ""
		for r in Game.world.requirement_status(pid, Game.owned):
			if int(r.have) < int(r.need):
				missing += int(r.need) - int(r.have)
				if first_item == "":
					first_item = str(r.item_id)
		if missing < best_missing:
			best_missing = missing
			best = {"id": pid, "item": first_item, "place": str(Game.content.projects[pid].page_id)}
	return best

func _place_of_who(who: String) -> String:
	if who.begins_with("visitor:"):
		return str(Game.content.visitors.get(who.substr(8), {}).get("place", "quiet_garden"))
	for pid in Game.content.page_order:
		if (Game.content.pages[pid].get("residents", []) as Array).has(who):
			return pid
	return Game.world.current_place

## A tap on a nudge. The plugin hands back the notification's id, not its payload, so the action is the one this
## save stored next to that id when the nudge was scheduled: nothing travels in the notification itself.
func _on_opened_id(id: int) -> void:
	var a := action_for(id)
	if a.is_empty():
		return
	_pending = a
	opened.emit(a)

## id -> the action scheduled with it, from the pending list in the save. {} when that nudge is gone.
func action_for(id: int) -> Dictionary:
	for it in state.get("pending", []):
		if int(it.get("id", 0)) == id:
			return it.get("action", {})
	return {}

## A tap that launched the app. Main routes it once at boot; the payload never decides anything on its own.
func take_pending() -> Dictionary:
	var a := _pending
	_pending = {}
	return a
