extends Node
## Automated playtester. godot --headless --path . res://tests/playtest.tscn
##
## Plays every hand-made puzzle in the game, then a spread of generated ones, with the bot in
## tests/playtest_players.gd, and plays the loop itself (unlocks, rewards, save, restart) through the
## real Game service in tests/playtest_loop.gd. Prints one line per failure and a summary, and writes
## the whole result to /tmp/playtest_report.json.

const SAVE := "user://playtest_save.json"
const GEN_SEEDS := [1, 7, 23, 101, 777]
const GEN_DIFFICULTY := [1, 2, 3, 4]

var passed := 0
var failed := 0
var findings: Array = []
var per_type := {}

func check(cond: bool, msg: String) -> void:
	if cond:
		passed += 1
	else:
		failed += 1
		if msg != "":
			findings.append(msg)
			print("FAIL: ", msg)

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	Game.boot(SAVE)
	var c: Content = Game.content
	var handmade: int = c.jobs.size() + (c.level_order.get("quiet_garden", []) as Array).size()
	print("PLAYTEST: %d hand-made puzzles, %d generated to sample" % [handmade, c.job_order.size() * GEN_SEEDS.size() * GEN_DIFFICULTY.size()])
	check(c.validate().is_empty(), "content does not validate: " + str(c.validate().slice(0, 3)))
	_play_handmade(c)
	_play_generated(c)
	_word_bank_audit(c)
	_i18n_audit(c)
	var loop := PlaytestLoop.new()
	var loop_out: Dictionary = loop.run(c, check)
	var ms := Time.get_ticks_msec() - t0
	print("PLAYTEST: loop played %d jobs and %d sorting boards" % [int(loop_out.jobs), int(loop_out.sorts)])
	print("PLAYTEST: %d checks passed, %d failed in %.1fs" % [passed, failed, ms / 1000.0])
	_write_report(ms)
	get_tree().quit(1 if failed > 0 else 0)

# ---------------------------------------------------------------- hand-made puzzles
func _play_handmade(c: Content) -> void:
	var ids: Array = []
	for t in c.job_order:
		for id in c.job_order[t]:
			ids.append(id)
	for id in c.level_order.get("quiet_garden", []):
		ids.append(id)
	for id in ids:
		var lv: Dictionary = c.jobs[id] if c.jobs.has(id) else c.levels[id]
		var ty := str(lv.get("type", "?"))
		var errs: Array = PlaytestPlayers.validate_for(lv)
		check(errs.is_empty(), "%s (%s) fails its own validation: %s" % [id, ty, str(errs.slice(0, 2))])
		var r: Dictionary = PlaytestPlayers.play(lv, c)
		_tally(ty, r)
		check(r.ok, "%s (%s): %s" % [id, ty, "; ".join((r.errors as Array).slice(0, 3))])
		for sl in r.softlocks:
			check(false, "soft-lock in %s (%s): %s" % [id, ty, str(sl)])
		if r.ok:
			var st := PlaytestPlayers.best_stamps(lv, r.moves)
			if st >= 0:
				check(st == 3, "%s (%s): a perfect line earns %d stamps, not 3" % [id, ty, st])
			if ty in ["basic_sort", "stack_sort", "limited_tray"]:
				var three := int(lv.get("stamps", {}).get("three", 0))
				check(three >= r.moves, "%s (%s): the fewest moves is %d but three stamps need %d" % [id, ty, r.moves, three])
			if ty == "merge_board":
				var clumsy: Dictionary = PlaytestPlayers.merge_clumsy(lv)
				for sl in clumsy.softlocks:
					check(false, "soft-lock in %s (%s) from clumsy play: %s" % [id, ty, str(sl)])

# ---------------------------------------------------------------- generated puzzles, as the dealer deals them
func _play_generated(c: Content) -> void:
	var ar_words := []
	for jid in c.jobs:
		if str(c.jobs[jid].get("type", "")) != "word_garden":
			continue
		var ar: Dictionary = c.jobs[jid].get("sets", {}).get("ar", {})
		for w in ar.get("targets", []) + ar.get("extras", []):
			if not ar_words.has(w):
				ar_words.append(w)
	var gave_up := {}
	for ty in JobGenerator.TYPES:
		gave_up[ty] = 0
		for seed_value in GEN_SEEDS:
			for d in GEN_DIFFICULTY:
				var lv: Dictionary = JobGenerator.generate(ty, seed_value, d, seed_value % 4, ar_words)
				if lv.is_empty():
					gave_up[ty] = int(gave_up[ty]) + 1
					continue
				var r: Dictionary = PlaytestPlayers.play(lv, c)
				_tally("gen:" + ty, r)
				check(r.ok, "%s (%s, seed %d, difficulty %d): %s" % [str(lv.id), ty, seed_value, d, "; ".join((r.errors as Array).slice(0, 3))])
				for sl in r.softlocks:
					check(false, "soft-lock in %s (%s): %s" % [str(lv.id), ty, str(sl)])
	for ty in gave_up:
		if int(gave_up[ty]) > 0:
			print("NOTE: the generator gave up on %d of %d %s seeds" % [int(gave_up[ty]), GEN_SEEDS.size() * GEN_DIFFICULTY.size(), ty])

# ---------------------------------------------------------------- the word bank, both languages
func _word_bank_audit(c: Content) -> void:
	for loc in ["en", "ar"]:
		var bank: Array = WordLogic.bank(loc)
		check(not bank.is_empty(), "the %s word bank is empty: every %s word level accepts only the words it lists" % [loc, loc])
		var seen := {}
		var dups := []
		for w in bank:
			var up := str(w).to_upper()
			if seen.has(up):
				dups.append(up)
			seen[up] = true
			if up.length() < WordLogic.MIN_LEN:
				check(false, "the %s bank lists %s, shorter than %d letters" % [loc, up, WordLogic.MIN_LEN])
		check(dups.is_empty(), "the %s bank lists the same word twice: %s" % [loc, ", ".join(dups.slice(0, 5))])
	# every word a hand-made Arabic level uses should be in the Arabic bank, so a later level can accept it
	var ar_words := {}
	for jid in c.jobs:
		if str(c.jobs[jid].get("type", "")) != "word_garden":
			continue
		var ar: Dictionary = c.jobs[jid].get("sets", {}).get("ar", {})
		for w in ar.get("targets", []) + ar.get("extras", []):
			ar_words[str(w)] = true
	var missing := []
	for w in ar_words:
		if not WordLogic.bank("ar").has(w):
			missing.append(str(w))
	check(missing.is_empty(), "the Arabic bank is missing %d words the hand-made levels already use: %s" % [missing.size(), ", ".join(missing.slice(0, 8))])

# ---------------------------------------------------------------- both languages on screen
func _i18n_audit(c: Content) -> void:
	var en: Dictionary = Content.read_json("res://data/i18n/en.json")
	var ar: Dictionary = Content.read_json("res://data/i18n/ar.json")
	check(en.size() == ar.size(), "English has %d strings and Arabic has %d" % [en.size(), ar.size()])
	for k in en:
		check(ar.has(k), "the Arabic strings are missing %s" % str(k))
	for k in ar:
		check(en.has(k), "the English strings are missing %s" % str(k))
	var missing := []
	for id in c.jobs:
		var key := str(c.jobs[id].get("hint_key", ""))
		if key == "":
			missing.append("%s has no hint" % str(id))
			continue
		if not en.has(key) or not ar.has(key):
			missing.append("%s (%s)" % [str(id), key])
	for id in c.levels:
		var key := str(c.levels[id].get("hint_key", ""))
		if key != "" and (not en.has(key) or not ar.has(key)):
			missing.append("%s (%s)" % [str(id), key])
	check(missing.is_empty(), "%d levels have a hint that is not written in both languages: %s" % [missing.size(), ", ".join(missing.slice(0, 6))])

# ---------------------------------------------------------------- report
func _tally(ty: String, r: Dictionary) -> void:
	if not per_type.has(ty):
		per_type[ty] = {"played": 0, "failed": 0, "softlocks": 0, "notes": 0}
	per_type[ty].played = int(per_type[ty].played) + 1
	if not r.ok:
		per_type[ty].failed = int(per_type[ty].failed) + 1
	per_type[ty].softlocks = int(per_type[ty].softlocks) + (r.softlocks as Array).size()
	per_type[ty].notes = int(per_type[ty].notes) + (r.notes as Array).size()

func _write_report(ms: int) -> void:
	var f := FileAccess.open("/tmp/playtest_report.json", FileAccess.WRITE)
	if f == null:
		print("NOTE: could not write /tmp/playtest_report.json")
		return
	f.store_string(JSON.stringify({
		"passed": passed, "failed": failed, "seconds": ms / 1000.0,
		"by_type": per_type, "findings": findings,
	}, "  "))
	f.close()
