class_name Purchases
extends RefCounted
## Purchases service. OFF by default. Generic plumbing only: no paywall UI, nothing is gated yet.
## Backends: NoopBackend (web, desktop, no keys, or disabled) and RevenueCatBackend (iOS/Android with the
## community godot-x/revenuecat plugin installed). Gameplay asks the service, never the plugin.
## Gentle rule: a last known "owned" state is cached on the device and is never dropped while offline.

signal entitlements_changed
signal purchase_finished(ok: bool, message: String)
signal restore_finished(ok: bool, restored: bool, message: String)

const CONFIG_PATH := "res://data/purchases_config.json"
const TEMPLATE_PATH := "res://data/purchases_config.template.json"
const CACHE_PATH := "user://purchases_cache.json"

var config: Dictionary = {}
var backend
var cache_path: String = CACHE_PATH
var _owned: Dictionary = {}   # entitlement id -> true (last known from the store)

class Backend extends RefCounted:
	signal customer_changed(active_entitlements: Array)
	signal purchase_result(ok: bool, message: String)
	signal restore_result(ok: bool, restored: bool, message: String)
	func name() -> String: return "none"
	func available() -> bool: return false
	func start(_api_key: String, _debug: bool) -> void: pass
	func refresh() -> void: pass
	func buy(_product_id: String) -> void: purchase_result.emit(false, "purchases_unavailable")
	func restore() -> void: restore_result.emit(false, false, "purchases_unavailable")

class NoopBackend extends Backend:
	func name() -> String: return "noop"

## Adapter for https://github.com/godot-x/revenuecat (singleton "GodotxRevenueCat"). Plugin payload shapes are
## taken from its README and NOT verified on a device; every access is defensive.
class RevenueCatBackend extends Backend:
	var rc
	func name() -> String: return "revenuecat"
	func available() -> bool: return rc != null
	func start(api_key: String, debug: bool) -> void:
		if not Engine.has_singleton("GodotxRevenueCat"):
			return
		rc = Engine.get_singleton("GodotxRevenueCat")
		rc.customer_info_changed.connect(_on_customer)
		rc.purchase_result.connect(_on_purchase)
		rc.restore_finished.connect(_on_restore)
		rc.initialize(api_key, "", debug)
	func refresh() -> void:
		if rc != null:
			rc.get_customer_info()
	func buy(product_id: String) -> void:
		if rc == null:
			purchase_result.emit(false, "purchases_unavailable")
		else:
			rc.purchase(product_id)
	func restore() -> void:
		if rc == null:
			restore_result.emit(false, false, "purchases_unavailable")
		else:
			rc.restore_purchases()
	func _on_customer(data) -> void:
		customer_changed.emit(_active_from(data))
	func _on_purchase(data) -> void:
		var d: Dictionary = data if data is Dictionary else {}
		var err := str(d.get("error", ""))
		purchase_result.emit(err == "" and d.get("success", true) != false, err)
	func _on_restore(data) -> void:
		var d: Dictionary = data if data is Dictionary else {}
		restore_result.emit(bool(d.get("success", false)), bool(d.get("restored", false)), str(d.get("error", "")))
	static func _active_from(data) -> Array:
		var out: Array = []
		if data is Dictionary:
			var ent = data.get("active_entitlements", data.get("entitlements", []))
			if ent is Array:
				for e in ent:
					out.append(str(e.get("identifier", "")) if e is Dictionary else str(e))
		return out

## Loads config (real file if present, else the template, else everything off) and picks a backend.
func setup(force_backend = null) -> Purchases:
	config = _read_config()
	_load_cache()
	if force_backend != null:
		backend = force_backend
	else:
		backend = _pick_backend()
	backend.customer_changed.connect(_on_customer)
	backend.purchase_result.connect(_on_purchase)
	backend.restore_result.connect(_on_restore)
	if config.get("enabled", false):
		backend.start(_api_key(), bool(config.get("debug_logging", false)))
		backend.refresh()
	return self

func _read_config() -> Dictionary:
	for p in [CONFIG_PATH, TEMPLATE_PATH]:
		if FileAccess.file_exists(p):
			var d = Content.read_json(p)
			if d is Dictionary:
				return d
	return {"enabled": false}

func _api_key() -> String:
	match OS.get_name():
		"iOS": return str(config.get("ios_api_key", ""))
		"Android": return str(config.get("android_api_key", ""))
	return ""

func _pick_backend():
	var on_mobile := OS.get_name() == "iOS" or OS.get_name() == "Android"
	if config.get("enabled", false) and on_mobile and _api_key() != "" and Engine.has_singleton("GodotxRevenueCat"):
		return RevenueCatBackend.new()
	return NoopBackend.new()

func is_active() -> bool:
	return config.get("enabled", false) and backend != null and backend.available()

func backend_name() -> String:
	return backend.name() if backend != null else "none"

func entitlement_id() -> String:
	return str(config.get("entitlement_id", "full_garden"))

func has_entitlement(id: String) -> bool:
	return _owned.has(id)

## The "Full Garden" unlock stub. Nothing in the game checks this yet.
func is_full_garden() -> bool:
	return has_entitlement(entitlement_id())

func buy_full_garden() -> void:
	backend.buy(str(config.get("full_garden_product_id", "full_garden")))

func restore_purchases() -> void:
	backend.restore()

func _on_customer(active: Array) -> void:
	var changed := false
	for e in active:
		if e != "" and not _owned.has(e):
			_owned[e] = true
			changed = true
	# Gentle: an empty or failed refresh never removes what was already known to be owned.
	if changed:
		_save_cache()
		entitlements_changed.emit()

func _on_purchase(ok: bool, message: String) -> void:
	if ok:
		backend.refresh()
	purchase_finished.emit(ok, message)

func _on_restore(ok: bool, restored: bool, message: String) -> void:
	if ok and restored:
		backend.refresh()
	restore_finished.emit(ok, restored, message)

func _load_cache() -> void:
	_owned = {}
	if FileAccess.file_exists(cache_path):
		var d = Content.read_json(cache_path)
		if d is Dictionary:
			for e in d.get("owned", []):
				_owned[str(e)] = true

func _save_cache() -> void:
	var f := FileAccess.open(cache_path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"owned": _owned.keys()}))
		f.close()
