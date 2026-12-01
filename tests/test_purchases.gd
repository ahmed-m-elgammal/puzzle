extends RefCounted
var t

class FakeBackend extends Purchases.Backend:
	var bought: Array = []
	var restores := 0
	func name() -> String: return "fake"
	func available() -> bool: return true
	func buy(pid: String) -> void: bought.append(pid)
	func restore() -> void: restores += 1

func run() -> void:
	# default: off, no-op backend, nothing owned
	var p := Purchases.new()
	p.cache_path = "user://purchases_test_a.json"
	DirAccess.remove_absolute(p.cache_path)
	p.setup()
	t.check(p.backend_name() == "noop", "default backend is no-op")
	t.check(not p.is_active(), "purchases inactive by default")
	t.check(not p.is_full_garden(), "full garden not owned by default")
	var got := []
	p.purchase_finished.connect(func(ok, msg): got.append([ok, msg]))
	p.buy_full_garden()
	t.check(got.size() == 1 and got[0][0] == false and got[0][1] == "purchases_unavailable", "no-op buy fails cleanly")
	var rr := []
	p.restore_finished.connect(func(ok, restored, msg): rr.append([ok, restored]))
	p.restore_purchases()
	t.check(rr.size() == 1 and rr[0][0] == false, "no-op restore fails cleanly")
	# template ships with no keys and disabled
	var tpl = Content.read_json("res://data/purchases_config.template.json")
	t.check(tpl.enabled == false and tpl.ios_api_key == "" and tpl.android_api_key == "", "template has no keys and is off")
	# entitlement flow with a fake backend
	var fb := FakeBackend.new()
	var p2 := Purchases.new()
	p2.cache_path = "user://purchases_test_b.json"
	DirAccess.remove_absolute(p2.cache_path)
	p2.setup(fb)
	var changes := [0]
	p2.entitlements_changed.connect(func(): changes[0] += 1)
	p2.buy_full_garden()
	t.check(fb.bought == ["full_garden"], "buy uses the configured product id")
	fb.customer_changed.emit(["full_garden"])
	t.check(p2.is_full_garden() and changes[0] == 1, "entitlement active after customer update")
	fb.customer_changed.emit([])
	t.check(p2.is_full_garden(), "empty refresh never takes away an owned entitlement")
	p2.restore_purchases()
	t.check(fb.restores == 1, "restore reaches backend")
	# cache survives restart (offline)
	var p3 := Purchases.new()
	p3.cache_path = p2.cache_path
	p3.setup(FakeBackend.new())
	t.check(p3.is_full_garden(), "owned state cached for offline start")
	DirAccess.remove_absolute(p2.cache_path)
	# plugin payload parsing
	t.check(Purchases.RevenueCatBackend._active_from({"active_entitlements": [{"identifier": "full_garden"}]}) == ["full_garden"], "parse entitlement dicts")
	t.check(Purchases.RevenueCatBackend._active_from(null).is_empty(), "parse junk safely")
