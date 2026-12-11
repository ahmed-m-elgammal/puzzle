extends SceneTree
## Headless test runner: godot --headless --script tests/run_tests.gd
var passed := 0
var failed := 0

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		print("FAIL: ", msg)

func _init() -> void:
	var suites := [
		preload("res://tests/test_content.gd"),
		preload("res://tests/test_puzzle.gd"),
		preload("res://tests/test_loop.gd"),
		preload("res://tests/test_i18n.gd"),
		preload("res://tests/test_ui_strings.gd"),
		preload("res://tests/test_adaptive.gd"),
		preload("res://tests/test_jobs.gd"),
		preload("res://tests/test_world.gd"),
		preload("res://tests/test_dealer.gd"),
		preload("res://tests/test_lighting.gd"),
		preload("res://tests/test_jobs2.gd"),
		preload("res://tests/test_items_batch.gd"),
		preload("res://tests/test_story.gd"),
		preload("res://tests/test_places.gd"),
		preload("res://tests/test_market.gd"),
		preload("res://tests/test_garden_types.gd"),
		preload("res://tests/test_place_types.gd"),
		preload("res://tests/test_perf.gd"),
		preload("res://tests/test_audio.gd"),
		preload("res://tests/test_nono.gd"),
		preload("res://tests/test_modals.gd"),
		preload("res://tests/test_word.gd"),
		preload("res://tests/test_merge.gd"),
		preload("res://tests/test_workbench.gd"),
		preload("res://tests/test_packs.gd"),
		preload("res://tests/test_purchases.gd"),
		preload("res://tests/test_generators.gd"),
		preload("res://tests/test_achievements.gd"),
		preload("res://tests/test_nudge.gd"),
		preload("res://tests/test_score.gd"),
		preload("res://tests/test_gc_achievements.gd"),
		preload("res://tests/test_gc_save_migration.gd"),
		preload("res://tests/test_gc_score.gd"),
		preload("res://tests/test_gc_nudges.gd"),
		preload("res://tests/test_gc_copy.gd"),
		preload("res://tests/test_gc_backfill.gd"),
	]
	for s in suites:
		var inst = s.new()
		inst.t = self
		inst.run()
	print("TESTS: %d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 else 0)
