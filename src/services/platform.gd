extends Node
## Platform: the store side of achievements and the endless-sorting leaderboard.
##
## The in-game layer (data/achievements.json + Game.meta) is the source of truth. This only MIRRORS unlocks and the
## best endless-sorting score to Game Center, and only after the player turns Game Center on in Settings. It never
## authenticates at launch, never blocks play, and works exactly the same (silently) when the plugin is absent, the
## player is signed out, or the device is offline: unlocks and scores queue in the save and flush on the next sign-in.
##
## The native calls live in src/services/gc_bridge.gd, which is loaded at runtime only when the Godot Apple Plugins
## Game Center module is actually present. That keeps every other build (web, desktop, headless tests) free of any
## reference to a native class it does not have.

const LEADERBOARD_ID := "com.littleline.game.endless_sort"
const GC_ENTITLEMENT := "com.apple.developer.game-center"
## Classes the Game Center module registers. Checking them is how we tell "plugin not installed" from "signed out".
const GC_CLASSES := ["GKAchievement", "GKAchievementDescription", "GKLeaderboard", "GameCenterManager"]
const GC_EXTENSION_PATHS := [
	"res://addons/GodotApplePlugins/godot_apple_plugins.gdextension",
	"res://addons/godot_apple_plugins/godot_apple_plugins.gdextension",
]

signal changed
signal status_changed(status: String)

var state: Dictionary = {}
var status := "off"          # off | unavailable | not_asked | signed_out | signed_in | error
var bridge: RefCounted = null
var _reported: Dictionary = {}    # achievement ids reported this session
var _asked := false               # this session already asked Apple who the player is
var _save_queued := false
var _in_flight_score := 0

## Never authenticates here: attach() runs during boot, and putting Apple's sign-in sheet over the game before the
## first frame is exactly what this mirror must not do. Sign-in starts on the toggle or when the player asks for the
## board (open_panels).
func attach(s: Dictionary) -> void:
	state = s
	_reported = {}      # a new profile (Reset progress) must be able to mirror everything it unlocks again
	_setup_bridge()
	if bridge == null:
		_set_status("unavailable")
	elif bool(state.get("gc_enabled", false)):
		# Enabled, but nobody has asked Apple who the player is this launch. That is "on", not "signed out".
		_set_status("not_asked")
	else:
		_set_status("off")

func available() -> bool:
	return bridge != null

func is_enabled() -> bool:
	return bool(state.get("gc_enabled", false))

func is_signed_in() -> bool:
	return status == "signed_in"

func best_score() -> int:
	return int(state.get("best_score", 0))

## Translation key for the Settings row and the Collection panel.
func status_key() -> String:
	match status:
		"signed_in": return "gc.signed_in"
		"not_asked": return "gc.on"
		"signed_out": return "gc.signed_out"
		"unavailable": return "gc.unavailable"
		"error": return "gc.error"
		_: return "gc.off"

func _setup_bridge() -> void:
	if bridge != null:
		return
	if not _plugin_present():
		return
	var script: Script = load("res://src/services/gc_bridge.gd")
	if script == null:
		return
	var b = script.new()
	if not bool(b.start()):
		return
	b.auth_changed.connect(_on_auth)
	b.score_sent.connect(_on_score_sent)
	b.achievement_sent.connect(_on_achievement_sent)
	bridge = b

func _plugin_present() -> bool:
	for c in GC_CLASSES:
		if ClassDB.class_exists(c):
			return true
	for p in GC_EXTENSION_PATHS:
		if ResourceLoader.exists(p):
			return true
	return false

func _set_status(s: String) -> void:
	if status == s:
		return
	status = s
	status_changed.emit(status)

func _authenticate() -> void:
	_setup_bridge()
	if bridge == null:
		_set_status("unavailable")
		return
	_set_status("signed_out")
	bridge.start_auth()

## Turning the toggle on is the only thing that ever asks Apple who the player is.
func set_enabled(on: bool) -> void:
	state["gc_enabled"] = on
	if on:
		_authenticate()
	else:
		state["gc_authenticated"] = false
		_set_status("unavailable" if bridge == null else "off")
	Game.save_now()
	changed.emit()

## The player opened the Collection, which holds the board. Plan 3.3 allows the ask here, so an enabled mirror that
## has not asked Apple yet this launch signs in now instead of waiting for the player to find the Settings row.
func note_panel_opened() -> void:
	if bridge == null or not is_enabled() or _asked:
		return
	if status == "signed_in":
		return
	_asked = true
	_authenticate()

func _on_auth(ok: bool, err: String) -> void:
	state["gc_authenticated"] = ok
	if ok:
		_set_status("signed_in")
		flush()
	else:
		_set_status("signed_out" if err == "" else "error")
	Game.save_now()
	changed.emit()

## Mirrors one unlock. Signed out or unavailable: it waits in the save instead. Signed in but offline, GameKit keeps
## the player "authenticated" and the report fails, so a failure puts the id back in the queue rather than losing it.
func mirror_unlock(gc_id: String) -> void:
	if gc_id == "" or _reported.has(gc_id):
		return
	if status == "signed_in" and bridge != null:
		_reported[gc_id] = true
		bridge.report(gc_id)
		return
	_queue_unlock(gc_id)

func _queue_unlock(gc_id: String) -> void:
	var pending: Array = state.get("pending_unlocks", [])
	if pending.has(gc_id):
		return
	pending.append(gc_id)
	state["pending_unlocks"] = pending
	_queue_save()

## One write per burst, not one per achievement: the boot backfill queues up to 23 ids in a single deferred frame and
## the first sign-in reports up to 25, and each of those used to be its own full save.
func _queue_save() -> void:
	if _save_queued:
		return
	_save_queued = true
	_save_deferred.call_deferred()

func _save_deferred() -> void:
	_save_queued = false
	Game.save_now()

func _on_achievement_sent(id: String, ok: bool, error: String) -> void:
	if ok:
		# Remember it in the save: a relaunch must not report it again, and must report whatever is missing.
		var done: Array = state.get("reported_unlocks", [])
		if not done.has(id):
			done.append(id)
			state["reported_unlocks"] = done
		var pending: Array = state.get("pending_unlocks", [])
		if pending.has(id):
			pending.erase(id)
			state["pending_unlocks"] = pending
		_queue_save()
		return
	_reported.erase(id)
	_queue_unlock(id)

## Every Game Center id this save has unlocked, from the in-game state that is the source of truth.
func _unlocked_gc_ids() -> Array:
	var out := []
	if Game.meta == null:
		return out
	for id in Game.meta.unlocked:
		var g := str((Game.meta.by_id.get(str(id), {}) as Dictionary).get("gc_id", ""))
		if g != "" and not out.has(g):
			out.append(g)
	return out

## A clean endless sort finished. The local best is kept either way; submission waits if we are not signed in.
func submit_score(score: int, level_id: String) -> void:
	if score <= 0:
		return
	if int(state.get("best_score", 0)) < score:
		state["best_score"] = score
	var levels: Array = state.get("scored_levels", [])
	if not levels.has(level_id):
		if status != "signed_in" or bridge == null:
			state["pending_score"] = maxi(int(state.get("pending_score", 0)), score)
		elif score > int(state.get("submitted_score", 0)):
			levels.append(level_id)
			state["scored_levels"] = levels
			_in_flight_score = score
			bridge.submit(score)
	Game.save_now()
	changed.emit()

func _on_score_sent(ok: bool, err: String) -> void:
	if not ok:
		state["pending_score"] = maxi(int(state.get("pending_score", 0)), _in_flight_score)
		Game.save_now()
		return
	if _in_flight_score > int(state.get("submitted_score", 0)):
		state["submitted_score"] = _in_flight_score
	if int(state.get("pending_score", 0)) <= _in_flight_score:
		state["pending_score"] = 0
	Game.save_now()
	changed.emit()

## Flushes everything that queued while signed out. Best-score boards only accept improvements, so a late submit is safe.
func flush() -> void:
	if status != "signed_in" or bridge == null:
		return
	# From the achievement state, not from the queue: the queue is cleared and saved before the callbacks return, so
	# an app kill in that window used to drop ids for good, and a callback that never fires dropped them too.
	var reported: Array = state.get("reported_unlocks", [])
	for gc_id in _unlocked_gc_ids():
		if reported.has(gc_id) or _reported.has(gc_id):
			continue
		_reported[gc_id] = true
		bridge.report(gc_id)
	state["pending_unlocks"] = []
	var pending := int(state.get("pending_score", 0))
	if pending > 0 and pending > int(state.get("submitted_score", 0)):
		_in_flight_score = pending
		bridge.submit(pending)
	Game.save_now()
	changed.emit()

## The achievements/leaderboard panel. Signed out: this is the one place that asks, and only because the player asked.
## It must never be a dead button, so every state does something the player can see.
func open_panels() -> void:
	if status == "signed_in" and bridge != null:
		bridge.show_dashboard()
		return
	if bridge == null:
		_set_status("unavailable")
		changed.emit()
	elif not is_enabled():
		set_enabled(true)      # turning it on is what asks Apple
	else:
		_authenticate()        # on, but signed out: ask again instead of doing nothing
