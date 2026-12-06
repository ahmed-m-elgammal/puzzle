extends Node
## Adapter over godot-notification-scheduler (GMP plugin, Android + iOS local notifications).
##
## Loaded at runtime by Notify, and only when the addon is actually installed, because the addon's classes do not exist
## in any other build. It finds the addon's own scripts under res://addons instead of relying on class_name registration,
## so a plugin that registers nothing globally still works.
##
## Interface used (plugin docs, v5/v6 line):
##   <scheduler>.initialize(), has_post_notifications_permission(), request_post_notifications_permission(),
##   schedule(NotificationData) -> int, cancel(id), open_app_info_settings()
##   signals: post_notifications_permission_granted, post_notifications_permission_denied, notification_opened
##   NotificationData: set_notification_id, set_channel_id, set_title, set_content, set_delay(seconds),
##   set_custom_data(CustomData)
##
## Everything here is unproven until it runs on a device: see docs/GAME_CENTER.md.

signal permission_granted
signal permission_denied
signal opened(action: Dictionary)

const CHANNEL_ID := "come_back"
const MAX_IDS := 2      # two nudges per absence, ids 1 and 2

var scheduler: Node = null
var data_script: Script = null
var custom_script: Script = null
var _pending: Dictionary = {}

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
	if found.has("custom"):
		custom_script = load(str(found.custom))
	if scheduler.has_signal("post_notifications_permission_granted"):
		scheduler.connect("post_notifications_permission_granted", func(_n = ""): permission_granted.emit())
	if scheduler.has_signal("post_notifications_permission_denied"):
		scheduler.connect("post_notifications_permission_denied", func(_n = ""): permission_denied.emit())
	if scheduler.has_signal("notification_opened"):
		scheduler.connect("notification_opened", _on_opened)
	if scheduler.has_method("initialize"):
		scheduler.call("initialize")
	return true

## Walks res://addons looking for the plugin's scripts: the scheduler is the one that declares the permission method,
## NotificationData/CustomData are the plain data classes next to it.
## Scanned once per session: the plugin's files do not move, and reading every .gd under addons/ at every launch is
## work the main thread pays for. Only addon directories that look like a notification plugin are searched.
static var _found := {}

func _find() -> Dictionary:
	if not _found.is_empty():
		return _found
	var files := []
	if DirAccess.dir_exists_absolute("res://addons"):
		for d in DirAccess.get_directories_at("res://addons"):
			var n := d.to_lower()
			if n.contains("notification") or n.contains("notify"):
				files.append_array(_scan("res://addons/" + d, 0))
	var out := {}
	for f in files:
		var txt := FileAccess.get_file_as_string(f)
		if txt == "":
			continue
		if out.is_empty() and txt.contains("has_post_notifications_permission"):
			out["scheduler"] = f
		elif txt.contains("class_name NotificationData") or f.get_file().begins_with("notification_data"):
			if not out.has("data"):
				out["data"] = f
		elif txt.contains("class_name CustomData") or f.get_file().begins_with("custom_data"):
			if not out.has("custom"):
				out["custom"] = f
	if not out.is_empty():
		_found = out
	return out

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

## delay in seconds from now. Returns true when the plugin accepted the notification.
func schedule(notification_id: int, delay_seconds: int, title: String, body: String, action: Dictionary) -> bool:
	if scheduler == null or data_script == null:
		return false
	var d = data_script.new()
	if d == null:
		return false
	_put(d, "set_notification_id", clampi(notification_id, 1, MAX_IDS))
	_put(d, "set_channel_id", CHANNEL_ID)
	_put(d, "set_title", title)
	_put(d, "set_content", body)
	_put(d, "set_delay", maxi(1, delay_seconds))
	if custom_script != null and d.has_method("set_custom_data"):
		var c = custom_script.new()
		if c != null:
			for k in action:
				if c.has_method("set"):
					c.call("set", str(k), action[k])
			d.call("set_custom_data", c)
	var res = scheduler.call("schedule", d)
	return res is int and int(res) == 0

func _put(target: Object, method: String, value: Variant) -> void:
	if target.has_method(method):
		target.call(method, value)

func _on_opened(data: Variant) -> void:
	_pending = _action_from(data)
	opened.emit(_pending)

## The payload comes back as the plugin's CustomData; fall back to the deeplink string, then to the current place.
func _action_from(data: Variant) -> Dictionary:
	if data == null:
		return {}
	var cd = null
	if data is Object and "custom_data" in data:
		cd = data.custom_data
	if cd is Dictionary:
		return (cd as Dictionary).duplicate()
	if cd is Object and cd.has_method("get_all"):
		return cd.call("get_all")
	if data is Object and "deeplink" in data:
		var link := str(data.deeplink)
		if link != "":
			return {"action": "page", "place": link}
	return {}

func take_pending() -> Dictionary:
	var a := _pending
	_pending = {}
	return a
