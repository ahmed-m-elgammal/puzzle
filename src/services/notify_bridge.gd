extends Node
## Adapter over GMP godot-notification-scheduler, pinned at v5.0: the last line of that plugin whose iOS build
## still supports Godot 4.3 (v5.0 lists 4.1-4.5 in ios/config/config.properties; v5.1 needs 4.5 and v5.2 needs
## 4.6 because of Apple-side changes). Loaded at runtime by Notify, and only when the addon is installed, so no
## other build carries a reference to a class it does not have.
##
## v5.0's actual surface, which is what this file is written against:
##   NotificationScheduler: initialize(), has_post_notifications_permission(), request_post_notifications_permission(),
##     create_notification_channel(NotificationChannel), schedule(NotificationData) -> Error, cancel(id),
##     get_notification_id(default), open_app_info_settings()
##     signals: permission_granted(name), permission_denied(name), notification_opened(id: int),
##              notification_dismissed(id: int), initialization_completed
##   NotificationData: set_id, set_channel_id, set_title, set_content, set_delay, set_deeplink, ...
##   NotificationChannel: set_id, set_name, set_description, set_importance
##
## The four things the previous bridge got wrong, all fatal on their own:
##   1. it set the id with set_notification_id, which v5.0 does not have, so every notification kept the plugin's
##      default id and cancel(1)/cancel(2) cancelled nothing;
##   2. it passed the tap payload as CustomData, which v5.0 does not have either; v5.0's open signal returns the
##      notification id, so the action is looked up by id in Notify's own pending list instead of travelling in
##      the payload;
##   3. it read schedule() as "int 0 means accepted" only, so a void or boolean answer read as failure;
##   4. it listened for post_notifications_permission_granted, which v5.0 calls permission_granted, so the game
##      never learned the player said yes.
## Plus one the plan did not list: the channel was named but never created, and Android 8+ drops a notification
## whose channel does not exist. The channel is created once, here, before the first schedule.

signal permission_granted
signal permission_denied
signal opened_id(id: int)

const CHANNEL_ID := "come_back"
const MAX_IDS := 2      # two nudges per absence, ids 1 and 2
const ADDON_HINTS := ["notification", "notify"]

var scheduler: Node = null
var data_script: Script = null
var channel_script: Script = null
var _pending_id := 0
var _channel_ready := false

static var _found := {}

func start() -> bool:
	var found := _find()
	if found.is_empty():
		return false
	var s: Script = load(str(found.get("scheduler", "")))
	if s == null:
		return false
	scheduler = s.new()
	if scheduler == null:
		return false
	add_child(scheduler)
	if found.has("data"):
		data_script = load(str(found.data))
	if found.has("channel"):
		channel_script = load(str(found.channel))
	# v5.0 names these permission_granted / permission_denied; newer lines of the plugin renamed them. Connect
	# whichever the installed version actually declares, so a future bump does not silently go quiet again.
	for pair in [["permission_granted", true], ["permission_denied", false],
			["post_notifications_permission_granted", true], ["post_notifications_permission_denied", false]]:
		if scheduler.has_signal(str(pair[0])):
			var granted: bool = pair[1]
			scheduler.connect(str(pair[0]), func(_n = ""): _emit_permission(granted))
	if scheduler.has_signal("notification_opened"):
		scheduler.connect("notification_opened", _on_opened)
	if scheduler.has_method("initialize"):
		scheduler.call("initialize")
	return true

## Walks res://addons for the plugin's scripts: the scheduler is the one that declares the permission method,
## NotificationData and NotificationChannel are the plain data classes beside it. Scanned once per session.
func _find() -> Dictionary:
	if not _found.is_empty():
		return _found
	var files := []
	if DirAccess.dir_exists_absolute("res://addons"):
		for d in DirAccess.get_directories_at("res://addons"):
			var n := d.to_lower()
			for hint in ADDON_HINTS:
				if n.contains(hint):
					files.append_array(_scan("res://addons/" + d, 0))
					break
	var out := {}
	for f in files:
		var txt := FileAccess.get_file_as_string(f)
		if txt == "":
			continue
		if not out.has("scheduler") and txt.contains("has_post_notifications_permission"):
			out["scheduler"] = f
		elif not out.has("data") and (txt.contains("class_name NotificationData") or f.get_file().begins_with("notification_data")):
			out["data"] = f
		elif not out.has("channel") and (txt.contains("class_name NotificationChannel") or f.get_file().begins_with("notification_channel")):
			out["channel"] = f
	if not out.is_empty():
		_found = out
	return _found

func _scan(dir: String, depth: int) -> Array:
	var out := []
	if depth > 3 or not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_scan(dir + "/" + d, depth + 1))
	return out

func _emit_permission(granted: bool) -> void:
	if granted:
		permission_granted.emit()
	else:
		permission_denied.emit()

func has_permission() -> bool:
	if scheduler == null or not scheduler.has_method("has_post_notifications_permission"):
		return false
	return bool(scheduler.call("has_post_notifications_permission"))

func request() -> void:
	if scheduler != null and scheduler.has_method("request_post_notifications_permission"):
		scheduler.call("request_post_notifications_permission")

func open_settings() -> void:
	if scheduler != null and scheduler.has_method("open_app_info_settings"):
		scheduler.call("open_app_info_settings")

func cancel_all() -> void:
	if scheduler == null or not scheduler.has_method("cancel"):
		return
	for i in range(1, MAX_IDS + 1):
		scheduler.call("cancel", i)

## Android 8+ drops a notification whose channel does not exist, so the channel is created before the first
## schedule. Names come from the string tables and are fixed for the life of the install.
func _ensure_channel() -> void:
	if _channel_ready or scheduler == null or channel_script == null:
		return
	if not scheduler.has_method("create_notification_channel"):
		return
	var c = channel_script.new()
	if c == null:
		return
	_put(c, "set_id", CHANNEL_ID)
	_put(c, "set_name", Loc.t("nudge.channel_name"))
	_put(c, "set_description", Loc.t("nudge.channel_desc"))
	_put(c, "set_importance", 3)      # NotificationChannel.Importance.DEFAULT
	scheduler.call("create_notification_channel", c)
	_channel_ready = true

## delay in seconds from now. True when the plugin took the notification.
func schedule(notification_id: int, delay_seconds: int, title: String, body: String, _action: Dictionary) -> bool:
	if scheduler == null or data_script == null:
		return false
	_ensure_channel()
	var d = data_script.new()
	if d == null:
		return false
	_put(d, "set_id", clampi(notification_id, 1, MAX_IDS))
	_put(d, "set_channel_id", CHANNEL_ID)
	_put(d, "set_title", title)
	_put(d, "set_content", body)
	_put(d, "set_delay", maxi(1, delay_seconds))
	var res = scheduler.call("schedule", d)
	return _accepted(res)

## v5.0 returns Error; a void return (later lines of the plugin, and the shape the old bridge assumed) means the
## call itself did not fail; a boolean is taken at its word.
func _accepted(res: Variant) -> bool:
	if res == null:
		return true
	if res is bool:
		return bool(res)
	if res is int:
		return int(res) == OK
	return true

func _put(target: Object, method: String, value: Variant) -> void:
	if target.has_method(method):
		target.call(method, value)

func _on_opened(id: int) -> void:
	_pending_id = int(id)
	opened_id.emit(_pending_id)

## The id of the notification that launched the app, once. 0 when the launch was not a tap on a nudge.
## v5.0's open signal carries the id; get_notification_id() is the fallback for a launch where the signal
## arrived before this node was listening.
func take_pending_id() -> int:
	var id := _pending_id
	_pending_id = 0
	if id <= 0 and scheduler != null and scheduler.has_method("get_notification_id"):
		id = int(scheduler.call("get_notification_id", 0))
	return id
