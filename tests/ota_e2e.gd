extends SceneTree
## End-to-end OTA check against a local server (see docs/OTA.md). OTA_TEST_MANIFEST=http://127.0.0.1:8765/packs/manifest.json
func _initialize() -> void:
	var dir := "user://packs"
	var da := DirAccess.open("user://")
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir + "/" + f)
	var svc := PackService.new()
	root.add_child(svc)
	await process_frame
	var holder := {"n": -1}
	svc.checked.connect(func(k): holder.n = k)
	svc.check_for_updates()
	var guard := 0
	while holder.n < 0 and guard < 400:
		guard += 1
		await create_timer(0.05).timeout
	var n: int = holder.n
	print("E2E status=", svc.last_status, " downloaded=", n)
	var cached := PackService.read_cached_packs()
	print("E2E cached=", cached.map(func(p): return p.id))
	var built := ContentPack.build_content(cached)
	print("E2E applied=", built.applied.size(), " rejected=", built.rejected.size(), " validates=", built.content.validate().is_empty())
	quit()
