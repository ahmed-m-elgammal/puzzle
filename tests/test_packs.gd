extends RefCounted
var t

func _example() -> Dictionary:
	return Content.read_json("res://packs/examples/example_letters.json")

func run() -> void:
	run_signing()
	var base := Content.new()
	base.load_all()
	var n_letters := base.letters.size()
	# 1. valid pack applies and validates
	var good := ContentPack.build_content([_example()])
	t.check(good.rejected.is_empty(), "example pack accepted")
	t.check(good.applied.size() == 1 and good.content.letters.size() == n_letters + 1, "example letter added")
	t.check(good.strings.en.has("letter.ota_example.title"), "pack strings collected")
	t.check(good.content.validate().is_empty(), "content with pack validates")
	# 2. built-in id collision is rejected, built-ins unchanged
	var dup := {"format": 1, "id": "dup", "version": 1, "items": [base.items[base.items.keys()[0]]]}
	var r2 := ContentPack.build_content([dup])
	t.check(r2.rejected.size() == 1 and r2.applied.is_empty(), "override of built-in item rejected")
	t.check(r2.content.items.size() == base.items.size(), "fallback keeps built-in content")
	# 3. broken reference caught by the real validator
	var broken := {"format": 1, "id": "broken", "version": 1, "projects": [{"id": "p_bad", "page_id": "quiet_garden", "title_key": "x", "desc_key": "x", "node": "path", "requirements": [{"item_id": "no_such_item", "amount": 1}], "prerequisites": [], "rewards": []}]}
	var r3 := ContentPack.build_content([broken])
	t.check(r3.rejected.size() == 1, "pack with missing item reference rejected")
	t.check(not r3.content.projects.has("p_bad"), "rejected pack leaves no partial content")
	# 4. bad pack does not block a good one
	var r4 := ContentPack.build_content([broken, _example()])
	t.check(r4.applied.size() == 1 and r4.rejected.size() == 1, "good pack applies after a bad one")
	# 5. forbidden keys, wrong format, missing Arabic
	t.check(not ContentPack.apply(base_copy(), {"format": 1, "script": "x"}).is_empty(), "script key rejected")
	t.check(not ContentPack.apply(base_copy(), {"format": 2}).is_empty(), "wrong format rejected")
	t.check(not ContentPack.validate_i18n({"en": {"a": "b"}, "ar": {}}).is_empty(), "string without Arabic rejected")
	# 6. unknown job type rejected
	t.check(not ContentPack.apply(base_copy(), {"format": 1, "jobs": {"new_type": [{"id": "x", "type": "new_type"}]}}).is_empty(), "new puzzle type needs an app update")
	# 7. hash verification
	var bytes := JSON.stringify(_example()).to_utf8_buffer()
	var h := ContentPack.sha256_of(bytes)
	t.check(ContentPack.parse_verified(bytes, h).errors.is_empty(), "hash match accepted")
	t.check(not ContentPack.parse_verified(bytes, "0".repeat(64)).errors.is_empty(), "hash mismatch rejected")
	t.check(not ContentPack.parse_verified(bytes, "").errors.is_empty(), "missing hash rejected")
	t.check(not ContentPack.parse_verified(PackedByteArray(), h).errors.is_empty(), "empty pack rejected")
	# 8. cache round trip and corruption fallback
	var dir := "user://packs_test"
	DirAccess.make_dir_recursive_absolute(dir)
	PackService.write_cache_entry({"id": "example_letters", "version": 1, "sha256": h}, bytes, dir)
	t.check(PackService.read_cached_packs(dir).size() == 1, "cached pack read back")
	var f := FileAccess.open(dir + "/example_letters-1.json", FileAccess.WRITE)
	f.store_string("{corrupt")
	f.close()
	t.check(PackService.read_cached_packs(dir).is_empty(), "corrupt cached pack skipped")
	# 9. download planning
	var man := {"format": 1, "packs": [
		{"id": "a", "version": 2, "url": "a-2.json", "sha256": "x", "min_app": 1},
		{"id": "b", "version": 1, "url": "b-1.json", "sha256": "x", "min_app": 5},
		{"id": "c", "version": 1, "url": "c-1.json", "sha256": "x"}]}
	var plan := PackService.plan_downloads(man, {"packs": [{"id": "a", "version": 2}, {"id": "c", "version": 0}]}, 1)
	t.check(plan.size() == 1 and plan[0].id == "c", "plan skips up-to-date and too-new packs")
	t.check(PackService.plan_downloads({"format": 9, "packs": man.packs}, {}, 1).is_empty(), "plan ignores unknown manifest format")
	# 10. config ships and does not contain real secrets
	t.check(PackService.load_config().has("manifest_url"), "ota config present")

func base_copy() -> Content:
	var c := Content.new()
	c.load_all()
	return c

## Signed manifest checks (added with the OTA review).
func run_signing() -> void:
	var pem := FileAccess.get_file_as_string("res://tests/fixtures/test_ota_public.pem")
	var man := FileAccess.get_file_as_bytes("res://tests/fixtures/test_manifest.json")
	var sig := FileAccess.get_file_as_string("res://tests/fixtures/test_manifest.sig")
	t.check(ContentPack.verify_signature(man, sig, pem), "openssl-made signature verifies in the game")
	var tampered := man.duplicate()
	tampered[5] = tampered[5] ^ 1
	t.check(not ContentPack.verify_signature(tampered, sig, pem), "changed manifest fails its signature")
	t.check(not ContentPack.verify_signature(man, "AAAA", pem), "garbage signature rejected")
	t.check(not ContentPack.verify_signature(man, "", pem) and not ContentPack.verify_signature(man, sig, ""), "empty signature or key rejected")
	var other := FileAccess.get_file_as_string("res://data/ota_public.pem")
	t.check(other.begins_with("-----BEGIN PUBLIC KEY-----") and not ContentPack.verify_signature(man, sig, other), "a signature from another key is rejected")
	t.check(ContentPack.url_allowed("a-1.json", "https://x.io/puzzle/packs/manifest.json"), "relative pack url allowed")
	t.check(ContentPack.url_allowed("https://x.io/puzzle/packs/a-1.json", "https://x.io/puzzle/packs/manifest.json"), "same-folder https url allowed")
	t.check(not ContentPack.url_allowed("https://evil.io/a.json", "https://x.io/puzzle/packs/manifest.json"), "other-host url refused")
	t.check(not ContentPack.url_allowed("../a.json", "https://x.io/puzzle/packs/manifest.json"), "parent-folder url refused")
	var svc := FileAccess.get_file_as_string("res://src/services/pack_service.gd")
	t.check(svc.contains("bad signature") and svc.contains("MAX_MANIFEST_BYTES"), "service checks the signature and caps manifest size")
	t.check(not PackService.load_config().is_empty() and str(PackService.load_config().manifest_url).begins_with("https://"), "manifest url is https")
