extends SceneTree
## Scripted playthrough that saves screenshots to /tmp/shots: xvfb-run godot --rendering-driver opengl3 --script tests/shoot.gd
var main
func shot(n: String, frames: int = 8) -> void:
	print("shot ", n)
	for i in frames:
		await process_frame
	root.get_texture().get_image().save_png(("/tmp/shots%s/%s.png" % [OS.get_environment("SHOT_DIR"), n]))
func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("/tmp/shots" + OS.get_environment("SHOT_DIR"))
	root.size = Vector2i(int(OS.get_environment("SHOT_W") if OS.get_environment("SHOT_W") != "" else "960"), int(OS.get_environment("SHOT_H") if OS.get_environment("SHOT_H") != "" else "540"))
	root.content_scale_size = Vector2i(1440, 810)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	var Game = root.get_node("Game")
	Game.set_setting("locale", "ar" if OS.get_environment("AR") == "1" else "en")
	var scene: PackedScene = load("res://src/app/main.tscn")
	main = scene.instantiate()
	root.add_child(main)
	if OS.get_environment("JOB") == "splash":
		await shot("s1_show", 2)
		await shot("s2_hold", 5)
		await shot("s3_after", 45)
		print("SPLASH done")
		quit()
		return
	await shot("j_boot", 12)
	Game.set_flag("tut_welcome")
	for ov in main.overlay.get_children():
		if ov is Control and ov != main.toast_label: ov.queue_free()
	var which: String = OS.get_environment("JOB") if OS.get_environment("JOB") != "" else "water_04"
	Game.set_setting("locale", "ar" if OS.get_environment("AR") == "1" else "en")
	main.go("page")
	await shot("j0_levels", 10)
	if which == "audio":
		var M = root.get_node("Music")
		print("AUDIO before tap started=", M.started)
		var ev := InputEventMouseButton.new()
		ev.pressed = true
		Input.parse_input_event(ev)
		await process_frame
		await process_frame
		print("AUDIO after tap started=", M.started, " music=", M.cur_music, " amb=", M.cur_amb)
		for i in 60: await process_frame
		print("AUDIO playing music_a=", M.music_a.playing, " music_b=", M.music_b.playing, " amb_a=", M.amb_a.playing, " amb_b=", M.amb_b.playing, " db=", M.music_a.volume_db, "/", M.music_b.volume_db)
		Game.settings["time_of_day"] = "night"
		Game.world.current_place = "lantern_books"
		M.refresh()
		print("AUDIO switch music=", M.cur_music, " amb=", M.cur_amb)
		Game.set_setting("music", false)
		M.refresh()
		print("AUDIO off target db=", M.target_music_db())
		Game.set_setting("music", true)
		Game.set_setting("music_vol", 0.0)
		print("AUDIO vol0 target db=", M.target_music_db())
		Game.set_setting("music_vol", 0.7)
		root.get_node("Sfx").play("restore")
		print("AUDIO sfx streams=", root.get_node("Sfx").streams.size(), " type=", root.get_node("Sfx").streams["restore"].get_class())
		main.open_settings()
		await shot("au_settings", 30)
		quit()
		return
	if which == "perf":
		main.go("page")
		for i in 20: await process_frame
		var out := []
		main.open_settings()
		for i in 10: await process_frame
		main.current.visible = false
		for i in 10: await process_frame
		var th := Time.get_ticks_usec()
		for i in 60: await process_frame
		print("PERF settings with garden hidden avg ms=", snappedf(float(Time.get_ticks_usec() - th) / 1000.0 / 60.0, 0.1))
		main.current.visible = true
		for ov in main.overlay.get_children():
			if ov is SettingsOverlay: ov.queue_free()
		for variant in ["old", "new"]:
			UI.scene_fps = 1000.0 if variant == "old" else 30.0
			UI.pause_enabled = variant != "old"
			main.open_settings()
			for i in 20: await process_frame
			var t0 := Time.get_ticks_usec()
			for i in 90: await process_frame
			var ms := float(Time.get_ticks_usec() - t0) / 1000.0 / 90.0
			print("PERF ", variant, " settings-open avg frame ms=", snappedf(ms, 0.1), " fps=", snappedf(1000.0 / ms, 0.1))
			for ov in main.overlay.get_children():
				if ov is SettingsOverlay: ov.queue_free()
			for i in 10: await process_frame
			var t1 := Time.get_ticks_usec()
			for i in 90: await process_frame
			var ms2 := float(Time.get_ticks_usec() - t1) / 1000.0 / 90.0
			print("PERF ", variant, " garden-only avg frame ms=", snappedf(ms2, 0.1))
		quit()
		return
	if which == "modals":
		Game.settings["music"] = true
		main.open_settings()
		await shot("m1_settings_top", 30)
		var sc: DragScroll = _find_scroll(main.overlay)
		print("MODAL scroll found=", sc != null, " max=", sc.get_v_scroll_bar().max_value, " page=", sc.get_v_scroll_bar().page, " rect=", sc.get_global_rect())
		# touch-drag starting on the first "On" button (a button, not empty space)
		var fsc := Vector2(root.size) / root.get_visible_rect().size
		var start := (sc.get_global_rect().position + Vector2(sc.size.x * 0.82, 120)) * fsc
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = true
		ev.position = start
		Input.parse_input_event(ev)
		await process_frame
		for i in 12:
			var mv := InputEventMouseMotion.new()
			mv.position = start + Vector2(0, -10 * (i + 1))
			mv.relative = Vector2(0, -10)
			Input.parse_input_event(mv)
			await process_frame
		var up := InputEventMouseButton.new()
		up.button_index = MOUSE_BUTTON_LEFT
		up.pressed = false
		up.position = start + Vector2(0, -120)
		Input.parse_input_event(up)
		await process_frame
		var s_at_release: int = sc.scroll_vertical
		for i in 20: await process_frame
		print("MODAL momentum: at release=", s_at_release, " 20 frames later=", sc.scroll_vertical)
		await shot("m2_settings_scrolled", 20)
		print("MODAL after drag scroll=", sc.scroll_vertical, " music still on=", Game.settings.music, " overlay settings open=", main.overlay.get_child_count())
		# is the Close button on screen?
		var close_btn = _find_text_button(main.overlay, root.get_node("Loc").t("ui.close"))
		print("MODAL close button rect=", close_btn.get_global_rect() if close_btn else "none", " viewport=", root.get_visible_rect().size)
		quit()
		return
	if which == "modals2":
		for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project"]: Game.world.completed[pid] = true
		main.open_project("shop_shelves_project")
		await shot("m3_project", 30)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.open_letter(Game.content.letters[1])
		await shot("m4_letter", 30)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.open_visitor("juniper")
		await shot("m5_visitor", 30)
		quit()
		return
	if which == "splash":
		await shot("s1_show", 5)
		await shot("s2_hold", 20)
		await shot("s3_after", 90)
		print("SPLASH done")
		quit()
		return
	if which == "splash":
		await shot("s1_show", 5)
		await shot("s2_hold", 20)
		await shot("s3_after", 90)
		print("SPLASH done")
		quit()
		return
	if which.begins_with("merge"):
		main.start_level(which)
		await shot("g1_start", 14)
		var mb = main.current.board
		mb._layout()
		var tap := func(pos: Vector2) -> void:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ev.position = pos
			mb._gui_input(ev)
			ev = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = false
			ev.position = pos
			mb._gui_input(ev)
		var drag := func(a: Vector2, b: Vector2) -> void:
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ev.position = a
			mb._gui_input(ev)
			var mv := InputEventMouseMotion.new()
			mv.position = b
			mb._gui_input(mv)
			ev = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = false
			ev.position = b
			mb._gui_input(ev)
		var center: Vector2 = mb._basket.get_center()
		# play greedily: deal when no pair, otherwise drag the hint pair together
		for step in 40:
			if mb.finished:
				break
			var h: Dictionary = MergeLogic.next_hint(mb.level, mb.board, mb.dealt)
			if h.kind == "pair":
				var pa: Vector2 = mb._cells[h.a].get_center()
				var pb: Vector2 = mb._cells[h.b].get_center()
				drag.call(pa, pb)
				if step == 2:
					await shot("g2_first_merge", 4)
			elif h.kind == "deal":
				tap.call(center)
				if step == 1:
					await shot("g3_dealt", 4)
			else:
				break
		await shot("g4_almost", 6)
		await shot("g5_done", 30)
		print("MERGE finished=", mb.finished, " steps=", mb.steps, " misses=", mb.misses)
		quit()
		return
	if which.begins_with("word"):
		main.start_level(which)
		await shot("w1_start", 14)
		var wb = main.current.board
		wb._layout()
		var ws: Dictionary = wb.wset
		var step := 0
		for wd in ws.targets:
			# spell the word by tapping tiles (find a tile slot per letter)
			var used := []
			for ch in String(wd):
				for slot in wb.order.size():
					if not used.has(slot) and String(ws.letters[wb.order[slot]]) == ch:
						used.append(slot)
						break
			for slot in used:
				var pos: Vector2 = wb._tiles[slot]
				var ev := InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = true
				ev.position = pos
				wb._gui_input(ev)
				ev = InputEventMouseButton.new()
				ev.button_index = MOUSE_BUTTON_LEFT
				ev.pressed = false
				ev.position = pos
				wb._gui_input(ev)
			if step == 0:
				await shot("w2_spelling", 4)
			wb._button("check")
			step += 1
			if step == 1:
				await shot("w3_first_found", 4)
				wb.hint(1)
				await shot("w4_hint", 4)
		await shot("w5_done", 30)
		print("WORD finished=", wb.finished, " found=", wb.found.size(), " misses=", wb.misses)
		quit()
		return
	if which.begins_with("nono"):
		main.start_level(which)
		await shot("n1_start", 14)
		var nb = main.current.board
		var lv: Dictionary = Game.content.jobs[which]
		var sol := NonoLogic.solution(lv)
		nb._layout()
		var clicks := 0
		var order := []
		for y in NonoLogic.h(lv):
			for x in NonoLogic.w(lv):
				if int(sol[y][x]) == 1: order.append(Vector2i(x, y))
		for i in order.size():
			var c: Vector2i = order[i]
			var pos: Vector2 = nb._grid.position + (Vector2(c) + Vector2(0.5, 0.5)) * nb._cell
			var ev := InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
			ev.position = pos
			nb._gui_input(ev)
			ev = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = false
			ev.position = pos
			nb._gui_input(ev)
			if i == order.size() / 2:
				await shot("n2_half", 6)
				var hh: Dictionary = nb.hint(1)
				await shot("n3_hint", 6)
		await shot("n4_done", 30)
		print("NONO finished=", nb.finished, " taps=", nb.taps, " wrong=", nb.wrong_fills)
		quit()
		return
	if which == "garden":
		Game.world.completed["garden_path_project"] = true
		main.go("page")
		await shot("g1_partial", 40)
		for pid in Game.content.projects: Game.world.completed[pid] = true
		main.go("page")
		await shot("g2_full", 60)
		quit()
		return
	if which.begins_with("route"):
		main.start_level(which)
		await shot("r1_start", 14)
		var rb = main.current.board
		var lv: Dictionary = Game.content.jobs[which]
		var cnt := 0
		for p in lv.pairs:
			if cnt >= lv.pairs.size() / 2:
				break
			var sol: Array = lv.solution[str(int(p.color))]
			rb.paths = RouteLogic.begin(lv, rb.paths, RouteLogic.idx(lv, int(sol[0][0]), int(sol[0][1]))).paths
			for k in range(1, sol.size()):
				rb.paths = RouteLogic.extend(lv, rb.paths, int(p.color), RouteLogic.idx(lv, int(sol[k][0]), int(sol[k][1]))).paths
			cnt += 1
		await shot("r2_mid", 10)
		main.current._hint()
		await shot("r3_hint", 6)
		for p in lv.pairs:
			var sol: Array = lv.solution[str(int(p.color))]
			rb.paths = RouteLogic.begin(lv, rb.paths, RouteLogic.idx(lv, int(sol[0][0]), int(sol[0][1]))).paths
			for k in range(1, sol.size()):
				rb.paths = RouteLogic.extend(lv, rb.paths, int(p.color), RouteLogic.idx(lv, int(sol[k][0]), int(sol[k][1]))).paths
		rb.strokes = lv.pairs.size()
		rb._end_stroke_for_test()
		await shot("r4_done", 70)
		quit()
		return
	if which.begins_with("spot"):
		main.start_level(which)
		await shot("s1_start", 14)
		var sb = main.current.board
		var lv2: Dictionary = Game.content.jobs[which]
		sb.found.append(0)
		sb.misses = 1
		sb.marks.append({"pos": sb._scene.position + sb._scene.size * 0.3, "age": 0.1})
		main.current._hint()
		await shot("s2_hint", 6)
		for i in lv2.targets.size():
			if not sb.found.has(i): sb.found.append(i)
		sb.finished = true
		sb.completed.emit(lv2.targets.size() + 1, 3)
		await shot("s3_done", 70)
		quit()
		return
	if which.begins_with("chime"):
		main.start_level(which)
		await shot("c1_watch", 70)
		var cb = main.current.board
		await shot("c2_ringing", 14)
		for i in 400:
			if cb.phase == "input": break
			await process_frame
		await shot("c3_input", 6)
		var lv3: Dictionary = Game.content.jobs[which]
		for k in 2:
			cb._tap(int(lv3.sequence[k]))
		await shot("c4_two_rung", 10)
		for k in range(2, lv3.sequence.size()):
			cb._tap(int(lv3.sequence[k]))
		await shot("c5_done", 70)
		quit()
		return
	if which == "outfit_gallery":
		for oid in Game.content.outfits: Game.world.owned_outfits[oid] = true
		var g := Control.new()
		g.set_script(load("res://tests/outfit_gallery_node.gd"))
		g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		main.overlay.add_child(g)
		await shot("g1", 10)
		quit()
		return
	if which == "reward":
		main._on_puzzle_finished("tool_06", {"stamps": 3, "granted": [{"type": "outfit", "id": "outfit_pip_raincoat"}, {"type": "decoration", "id": "floor_lamp"}, {"type": "keepsake", "id": "market_keepsake"}, {"type": "ink", "amount": 8}]})
		await shot("r1", 30)
		quit()
		return
	if which == "place_new":
		Game.settings["time_of_day"] = "day"
		for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project", "hedge_project"]: Game.world.completed[pid] = true
		for d in ["floor_lamp", "reading_bench", "herb_tub", "brass_can"]: Game.world.owned_decorations[d] = true
		print("PLACE ", Game.world.place_decoration("floor_lamp", "s1"), Game.world.place_decoration("herb_tub", "s2"), Game.world.place_decoration("brass_can", "s3"), Game.world.place_decoration("reading_bench", "s4"))
		Game.world.current_place = "quiet_garden"
		main.go("page")
		await shot("pl1", 30)
		quit()
		return
	if which == "outfits":
		Game.settings["time_of_day"] = "day"
		for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project", "hedge_project"]: Game.world.completed[pid] = true
		if OS.get_environment("OWN") != "0":
			for oid in Game.content.outfits: Game.world.owned_outfits[oid] = true
		Game.world.current_place = "quiet_garden"
		main.go("page")
		await shot("o1_garden", 30)
		Game.world.current_place = "lantern_books"
		main.go("page")
		await shot("o2_shop", 30)
		quit()
		return
	if which == "collection":
		Game.merge.discover("seed_packet")
		Game.merge.discover("sprout_pot")
		Game.merge.discover("golden_seed")
		Game.world.keepsakes["garden_keepsake"] = true
		Game.world.keepsakes["bookshop_keepsake"] = true
		for did in ["pinwheel", "lantern", "reading_bench", "floor_lamp"]: Game.world.owned_decorations[did] = true
		Game.world.owned_outfits["outfit_pip_raincoat"] = true
		main.go("collection")
		await shot("c1_collection", 25)
		var sc = _find_sc(main.current)
		if sc != null:
			var mx := int(sc.get_v_scroll_bar().max_value)
			sc.scroll_vertical = int(mx * 0.55)
			await shot("c2_mid", 6)
			sc.scroll_vertical = mx
			await shot("c3_end", 6)
		quit()
		return
	if which == "market":
		for c in main.get_children():
			if c is SplashOverlay: c.queue_free()
		for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project", "shop_shelves_project", "shop_window_project", "shop_counter_project"]: Game.world.completed[pid] = true
		Game.world.current_place = "buttonbrook_market"
		Game.settings["time_of_day"] = "day"
		main.go("page")
		await shot("m1_sketch_day", 30)
		for pid in ["mk_awning_project", "mk_crates_project"]: Game.world.completed[pid] = true
		main.go("page")
		await shot("m2_half_day", 40)
		for pid in ["mk_scales_project", "mk_buttons_project", "mk_lights_project"]: Game.world.completed[pid] = true
		for oid in ["outfit_tansy_scarf", "outfit_fig_ribbon"]: Game.world.owned_outfits[oid] = true
		main.go("page")
		await shot("m3_done_day", 40)
		Game.settings["time_of_day"] = "night"
		main.go("page")
		await shot("m4_done_night", 40)
		main.go("map")
		await shot("m5_map", 30)
		quit()
		return
	if which == "gtypes":
		Game.settings["time_of_day"] = "day"
		for c in main.get_children():
			if c is SplashOverlay: c.queue_free()
		var n := 0
		for id in ["vt_01", "vt_03", "sr_01", "sr_03"]:
			for ov in main.overlay.get_children():
				if ov is Control and ov != main.toast_label: ov.queue_free()
			main.start_level(id)
			for _w in 6: await process_frame
			var b = main.current.board
			n += 1
			await shot("t%d_%s_start" % [n, id], 12)
			if id.begins_with("vt"):
				var lv: Dictionary = b.level
				for k in range(1, int(lv.solution.size() * 0.6)):
					b.path.append(int(lv.solution[k]))
				b.hint(1)
			else:
				var g: Array = b.grid
				var cnt := 0
				for i in g.size():
					if int(g[i]) == 0 and cnt < int(b.level.min_moves) - 2:
						g[i] = int(b.level.solution[i])
						cnt += 1
				b.selected = 2
				b.hint(2)
			await shot("t%d_%s_mid" % [n, id], 12)
		quit()
		return
	if which == "ptypes":
		Game.settings["time_of_day"] = "day"
		for c in main.get_children():
			if c is SplashOverlay: c.queue_free()
		var n := 0
		for id in ["so_01", "so_03", "tp_02", "tp_03", "fs_02", "fs_03", "ec_02", "ec_03"]:
			for ov in main.overlay.get_children():
				if ov is Control and ov != main.toast_label: ov.queue_free()
			main.start_level(id)
			for _w in 6: await process_frame
			var b = main.current.board
			n += 1
			await shot("p%d_%s_start" % [n, id], 12)
			if id.begins_with("so"):
				var h := ShelfLogic.hint(b.level, b.order)
				b.order = ShelfLogic.swapped(b.order, int(h.slot), int(h.from))
			elif id.begins_with("tp"):
				for _k in 2:
					var h := TornLogic.hint(b.st)
					b.st = TornLogic.swapped(b.st, int(h.slot), int(h.other)) if h.kind == "swap" else TornLogic.turned(b.st, int(h.slot))
			elif id.begins_with("fs"):
				b.state = ScalesLogic.cycled(b.state, 0)
				b.state = ScalesLogic.cycled(b.state, 1)
				b.state = ScalesLogic.cycled(b.state, 1)
			else:
				b.state = ChangeLogic.add(b.level, b.state, 2).state
				b.state = ChangeLogic.add(b.level, b.state, 1).state
			b.hint(1)
			await shot("p%d_%s_mid" % [n, id], 12)
		quit()
		return
	if which == "perf2":
		Game.settings["time_of_day"] = "day"
		for c in main.get_children():
			if c is SplashOverlay: c.queue_free()
		Engine.max_fps = 60
		var mem0 := Performance.get_monitor(Performance.MEMORY_STATIC)
		var plan := [["garden", ""], ["vine", "vt_01"], ["shelf", "so_03"], ["scales", "fs_02"], ["water", "water_01"], ["merge", "merge_01"]]
		for row in plan:
			for ov in main.overlay.get_children():
				if ov is Control and ov != main.toast_label: ov.queue_free()
			if row[1] != "" and Game.content.jobs.has(row[1]):
				main.start_level(row[1])
			elif row[1] != "":
				continue
			for _w in 30: await process_frame
			var counts := {}
			var conns := []
			var stack := [root]
			while not stack.is_empty():
				var nd = stack.pop_back()
				if nd is CanvasItem:
					var cb := func(): counts[nd] = counts.get(nd, 0) + 1
					nd.draw.connect(cb)
					conns.append([nd, cb])
				for ch in nd.get_children():
					stack.append(ch)
			var f0 := Engine.get_frames_drawn()
			var c0 := _cpu()
			var t0 := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 4000:
				await process_frame
			var dt := (Time.get_ticks_msec() - t0) / 1000.0
			for cn in conns:
				if is_instance_valid(cn[0]): cn[0].draw.disconnect(cn[1])
			var top := []
			for k in counts:
				top.append([counts[k], str(k.get_class()) + ":" + str(k.get_script().resource_path.get_file() if k.get_script() else "")])
			top.sort_custom(func(a, b): return a[0] > b[0])
			print("PERF   top draws ", top.slice(0, 5))
			print("PERF ", row[0], " cpu_s_per_s=", snappedf((_cpu() - c0) / dt, 0.001), " drawn_frames_per_s=", snappedf((Engine.get_frames_drawn() - f0) / dt, 0.1),
				" draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
		print("PERF mem_static_MB=", snappedf(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0, 0.1), " objects=", Performance.get_monitor(Performance.OBJECT_COUNT),
			" nodes=", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " tex_MB=", snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.1), " boot_ms=", Time.get_ticks_msec())
		quit()
		return
	if which == "gen":
		Game.settings["time_of_day"] = "day"
		for c in main.get_children():
			if c is SplashOverlay: c.queue_free()
		var i := 0
		for type in JobGenerator.TYPES:
			var gid: String = Game.start_generated_job(type, 7, 3, 2)
			print("GEN ", type, " -> ", gid)
			for ov in main.overlay.get_children():
				if ov is Control and ov != main.toast_label: ov.queue_free()
			main.start_level(gid)
			for _w in 6: await process_frame
			i += 1
			await shot("g%d_%s" % [i, type], 12)
		quit()
		return
	if which == "store":
		Game.settings["time_of_day"] = "day"
		for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project", "hedge_project"]: Game.world.completed[pid] = true
		for c in main.get_children():
			if c is SplashOverlay: c.queue_free()
		main.go("page")
		await shot("01_home", 25)
		# merge: mid-play board (deal pieces, then merge a few matching pairs)
		main.start_level("merge_01")
		for _w in 6: await process_frame
		var mb = main.current.board
		for k in 7:
			mb._deal()
		for r in 1:
			var seen := {}
			var merged := false
			for ci in mb.board.size():
				var it: String = mb.board[ci]
				if it == "":
					continue
				if seen.has(it):
					mb._try_drop(seen[it], ci)
					merged = true
					break
				seen[it] = ci
			if not merged:
				break
		main.toast_label.modulate.a = 0.0
		await shot("02_merge", 25)
		# word: one word found
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.start_level("word_02")
		for _w in 6: await process_frame
		var wb = main.current.board
		if wb.wset.has("targets") and wb.wset.targets.size() > 0:
			wb.found.append(0)
			wb.changed.emit()
			wb.queue_redraw()
		await shot("03_word", 25)
		# nonogram: about 45% of the true cells filled
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.start_level("nono_02")
		for _w in 6: await process_frame
		var nb = main.current.board
		var nrows: Array = Game.content.jobs["nono_02"].rows
		var want := 0
		for rr in nrows: want += String(rr).count("#")
		want = int(want * 0.45)
		var cnt := 0
		for y in nrows.size():
			for x in String(nrows[y]).length():
				if String(nrows[y])[x] == "#" and cnt < want:
					nb.paint_value = 1
					nb._apply(Vector2i(x, y))
					cnt += 1
		nb.queue_redraw()
		await shot("04_nono", 25)
		# collection with a spread of owned things, scrolled to the keepsake/decoration area
		Game.merge.discover("seed_packet")
		Game.merge.discover("sprout_pot")
		Game.merge.discover("golden_seed")
		for kid in ["garden_keepsake", "bookshop_keepsake", "market_keepsake"]: Game.world.keepsakes[kid] = true
		for did in ["pinwheel", "lantern", "reading_bench", "floor_lamp", "herb_tub"]: Game.world.owned_decorations[did] = true
		for oid in ["outfit_pip_raincoat", "outfit_wren_apron"]: Game.world.owned_outfits[oid] = true
		main.go("collection")
		await shot("05_collection", 15)
		var sc = _find_sc(main.current)
		if sc != null:
			sc.scroll_vertical = int(sc.get_v_scroll_bar().max_value * 0.6)
		await shot("05_collection", 8)
		# reward drop
		main.go("page")
		main._on_puzzle_finished("tool_06", {"stamps": 3, "granted": [{"type": "outfit", "id": "outfit_pip_raincoat"}, {"type": "decoration", "id": "floor_lamp"}, {"type": "keepsake", "id": "market_keepsake"}, {"type": "ink", "amount": 8}]})
		await shot("06_reward", 20)
		quit()
		return
	if which == "screens":
		Game.settings["time_of_day"] = "day"
		for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project"]: Game.world.completed[pid] = true
		main.start_level("garden_001")
		await shot("s1_sort", 20)
		main.go("workbench")
		await shot("s2_workbench", 20)
		main.go("collection")
		await shot("s3_collection", 20)
		main.go("page")
		main.open_settings()
		await shot("s4_settings", 20)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.open_project("garden_bench_project")
		await shot("s5_project_modal", 20)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.start_level("tool_03")
		await shot("s6_tool", 20)
		main.start_level("route_03")
		await shot("s7_route", 20)
		main.start_level("spot_03")
		await shot("s8_spot", 20)
		main.start_level("chime_03")
		await shot("s9_chime", 20)
		quit()
		return
	if which == "place":
		Game.settings["time_of_day"] = "day"
		Game.world.completed.clear()
		Game.world.current_place = "quiet_garden"
		main.go("page")
		await shot("p0_garden_closed_gate", 20)
		main.open_map()
		await shot("p0_map_locked", 20)
		for ov in main.overlay.get_children():
			if ov.has_signal("chosen"): ov.queue_free()
		for pid in ["garden_path_project", "greenhouse_roof_project", "garden_bench_project"]: Game.world.completed[pid] = true
		main.go("page")
		await shot("p1_garden_gate_open", 20)
		main.open_map()
		await shot("p2_map", 20)
		for ov in main.overlay.get_children():
			if ov.has_signal("chosen"): ov.chosen.emit("lantern_books")
		await shot("p3_shop_new", 30)
		Game.world.completed["shop_shelves_project"] = true
		Game.world.completed["shop_window_project"] = true
		main.go("page")
		await shot("p4_shop_half", 20)
		Game.world.completed["shop_counter_project"] = true
		Game.world.completed["shop_nook_project"] = true
		main.go("page")
		await shot("p5_shop_done", 20)
		Game.settings["time_of_day"] = "night"
		main.go("page")
		await shot("p6_shop_night", 20)
		quit()
		return
	if which == "story":
		for pid in ["garden_path_project", "garden_bench_project", "flower_bed_project"]: Game.world.completed[pid] = true
		Game.world.letters_read["l_welcome"] = true
		Game.settings["time_of_day"] = "day"
		main.go("page")
		await shot("st1_visitor", 40)
		main.open_visitor("juniper")
		await shot("st2_ask_missing", 14)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		Game.inventory.add("folded_note", 1)
		main.open_visitor("juniper")
		await shot("st3_ask_have", 14)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main._give_visitor("juniper")
		await shot("st4_thanks", 20)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.open_letter(Game.content.letters[1])
		await shot("st5_letter", 14)
		for ov in main.overlay.get_children():
			if ov is Control and ov != main.toast_label: ov.queue_free()
		main.go("collection")
		await shot("st6_collection", 14)
		main.go("page")
		main.open_resident("wren")
		await shot("st7_talk", 14)
		quit()
		return
	if which == "light":
		for pid in Game.content.projects: Game.world.completed[pid] = true
		for m in ["dawn", "day", "dusk", "night"]:
			Game.settings["time_of_day"] = m
			main.go("page")
			await shot("l_" + m, 40)
		Game.settings["reduced_motion"] = true
		main.go("page")
		await shot("l_night_reduced", 20)
		quit()
		return
	if which == "deal":
		for i in 2: Game.progression.record(Game.content.level_order["quiet_garden"][i], 5, 1)
		main.go("page")
		await shot("d1_page_nohist", 20)
		var seq := []
		for i in 6:
			main._play_next()
			await shot("d_play_%d" % i, 12)
			seq.append(main.current_name + ":" + main.current.level_id)
		print("SEQ ", seq)
		var lid: String = main.current.level_id
		main.go("page")
		await shot("d2_page_hist", 20)
		main._play_previous()
		await shot("d3_previous", 12)
		print("PREV_SAME ", main.current.level_id == lid, " ", main.current.level_id, " ", lid)
		quit()
		return
	if which == "endow":
		for pid in Game.content.projects: Game.world.completed[pid] = true
		for d in Game.content.decorations.keys().slice(0, 3): Game.world.owned_decorations[d] = true
		var ds: Array = Game.world.owned_decorations.keys()
		Game.world.place_free(ds[0], Vector2(0.30, 0.80))
		Game.world.place_free(ds[1], Vector2(0.62, 0.86))
		Game.world.set_garden_name("Mossy Corner")
		Game.world.set_resident_name("pip", "Biscuit")
		main.go("page")
		await shot("e1_page", 40)
		var img: Image = await main.current.capture_garden()
		print("CAPTURE ", img.get_width(), "x", img.get_height(), " empty=", img.is_empty())
		img.save_png("/tmp/shots" + OS.get_environment("SHOT_DIR") + "/e2_share.png")
		main._rename("garden", "")
		await shot("e3_rename", 10)
		quit()
		return
	if which.begins_with("plant"):
		main.start_level(which)
		await shot("j1_start", 14)
		var pb = main.current.board
		var lv: Dictionary = Game.content.jobs[which]
		var tg := PlantLogic.target(lv)
		var placed := 0
		for ci in tg.size():
			if tg[ci] != 0 and placed < int(lv.min_moves) / 2:
				pb.selected = tg[ci]
				pb._apply(ci, true)
				placed += 1
		await shot("j2_mid", 10)
		main.current._hint()
		await shot("j3_hint", 6)
		for k in 20:
			var hh := PlantLogic.hint(lv, pb.bed)
			if hh.is_empty(): break
			pb.selected = hh.kind
			pb._apply(hh.cell, true)
		await shot("j4_done", 70)
		quit()
		return
	if which.begins_with("tool"):
		main.start_level(which)
		await shot("j1_start", 14)
		var tb = main.current.board
		var lv: Dictionary = Game.content.jobs[which]
		var st := []
		for v in lv.state: st.append(int(v))
		var sol := ToolLogic.solve(lv, st)
		for i in range(0, sol.size() / 2):
			tb._slide(sol[i])
			await process_frame
		await shot("j2_mid", 20)
		main.current._hint()
		await shot("j3_hint", 6)
		for i in range(sol.size() / 2, sol.size()):
			var s2 := ToolLogic.solve(lv, tb.state)
			tb._slide(s2[0])
			await process_frame
		await shot("j4_done", 70)
		quit()
		return
	main.start_level(which)
	await shot("j1_start", 14)
	var b = main.current.board
	var lv: Dictionary = Game.content.jobs[which]
	var sol := WaterLogic.solve(lv)
	for i in range(1, sol.size() / 2):
		b._try(sol[i])
	await shot("j2_mid", 6)
	main.current._hint()
	await shot("j3_hint", 6)
	b._reject(Vector2i(0, 0) + Vector2i(1, 0), "rock")
	for i in range(sol.size() / 2, sol.size()):
		b._try(sol[i])
	await shot("j4_done", 70)

func _find_scroll(n: Node) -> DragScroll:
	if n is DragScroll:
		return n
	for c in n.get_children():
		var r := _find_scroll(c)
		if r != null:
			return r
	return null

func _find_text_button(n: Node, text: String):
	if n is DButton and n.text == text:
		return n
	for c in n.get_children():
		var r = _find_text_button(c, text)
		if r != null:
			return r
	return null

func _find_sc(n: Node):
	if n is ScrollContainer:
		return n
	for c in n.get_children():
		var r = _find_sc(c)
		if r != null:
			return r
	return null

func _cpu() -> float:
	var out := []
	OS.execute("sh", ["-c", "cat /proc/%d/stat" % OS.get_process_id()], out)
	var txt: String = out[0] if out.size() > 0 else ""
	var parts := txt.substr(txt.rfind(")") + 2).split(" ")
	return (float(parts[11]) + float(parts[12])) / 100.0
