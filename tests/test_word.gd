extends RefCounted
var t
func run() -> void:
	var c := Content.new()
	c.load_all()
	t.check(c.validate().is_empty(), "content validates with word garden: " + str(c.validate().slice(0, 3)))
	var ids: Array = c.job_order.get("word_garden", []).filter(func(i): return c.jobs[i].get("place", "") == "")
	t.check(ids.size() >= 6, "6+ word levels")
	var prev_len := 0
	for id in ids:
		var lv: Dictionary = c.jobs[id]
		for loc in ["en", "ar"]:
			var s: Dictionary = WordLogic.set_for(lv, loc)
			t.check(s.targets.size() >= 2, "%s %s has words" % [id, loc])
			var found := []
			var bonus := []
			for w in s.targets:
				var r := WordLogic.try_word(s, found, bonus, w)
				t.check(r.kind == "target", "%s %s accepts %s" % [id, loc, w])
				found.append(r.index)
				t.check(WordLogic.try_word(s, found, bonus, w).kind == "again", "%s %s repeat is not a miss" % [id, loc])
			t.check(WordLogic.is_solved(s, found), "%s %s solved when every word found" % [id, loc])
			t.check(WordLogic.next_target(s, found) == -1, "%s %s no hint target once solved" % [id, loc])
			for w in s.extras:
				t.check(WordLogic.try_word(s, [], [], w).kind == "extra", "%s %s extra %s accepted" % [id, loc, w])
			# The bank is the only dictionary this game has, so a word it lists that these letters can spell must be
			# accepted whether the level lists it or not. This is the check that would have caught HEAT in EARTH.
			var refused := []
			for w in WordLogic.bank(loc):
				if String(w).length() >= WordLogic.MIN_LEN and WordLogic.can_spell(s.letters, w) \
						and WordLogic.try_word(s, [], [], str(w)).kind == "miss":
					refused.append(w)
			t.check(refused.is_empty(), "%s %s accepts every bank word its letters spell: %s" % [id, loc, str(refused)])
			t.check(WordLogic.try_word(s, [], [], "ZZZ").kind == "miss" and WordLogic.try_word(s, [], [], "").kind == "short", "%s %s miss and short" % [id, loc])
		prev_len = max(prev_len, lv.sets.en.letters.size())
	t.check(c.jobs[ids[0]].sets.en.letters.size() < c.jobs[ids[ids.size() - 1]].sets.en.letters.size(), "levels grow")
	t.check(WordLogic.can_spell(["R", "A", "I", "N"], "RAIN") and not WordLogic.can_spell(["R", "A", "I", "N"], "RAINN"), "letters are used once")
	t.check(WordLogic.stamps_for(0) == 3 and WordLogic.stamps_for(3) == 3 and WordLogic.stamps_for(6) == 2 and WordLogic.stamps_for(20) == 1, "stamps")
	var bad: Dictionary = c.jobs["word_01"].duplicate(true)
	bad.sets.en.targets = ["RAIN", "ZEBRA"]
	t.check(not WordLogic.validate(bad).is_empty(), "word that cannot be spelled is rejected")
	var bad2: Dictionary = c.jobs["word_01"].duplicate(true)
	bad2.sets.erase(Locales.primary())
	t.check(not WordLogic.validate(bad2).is_empty(), "a level with no primary-language set is rejected")
	var other := ""
	for code in Locales.codes():
		if code != Locales.primary():
			other = code
			break
	var bad3: Dictionary = c.jobs["word_01"].duplicate(true)
	bad3.sets.erase(other)
	t.check(WordLogic.validate(bad3).is_empty(), "a missing non-primary set falls back instead of failing")

	# a generated board must be playable in every language the game ships, or not be offered at all
	var generated := 0
	var incomplete := 0
	for seed_value in [1, 7, 23, 101, 777, 4242]:
		for difficulty in [1, 2, 3, 4]:
			var glv: Dictionary = JobGenerator.generate("word_garden", seed_value, difficulty, 0)
			if glv.is_empty():
				continue
			generated += 1
			for code in Locales.codes():
				if not glv.sets.has(code):
					incomplete += 1
	t.check(generated > 0, "the generator still makes word boards")
	t.check(incomplete == 0, "every generated word board carries a set for every manifest language")
	var doc := FileAccess.get_file_as_string("res://docs/ARABIC_WORDS.md")
	for id in ids:
		for w in c.jobs[id].sets.ar.targets:
			t.check(doc.contains(w), "ARABIC_WORDS.md lists " + w)
	var found_type := false
	for ty in PuzzleDealer.TYPES:
		if ty.id == "word_garden":
			found_type = true
	t.check(found_type, "dealer has the word garden type")
	t.check(FileAccess.get_file_as_string("res://src/ui/jobs/job_screen.gd").contains("WordBoard.new()"), "JobScreen makes a WordBoard")
	# The word Ali typed on the phone and was told was wrong.
	var w2: Dictionary = WordLogic.set_for(c.jobs["word_02"], "en")
	t.check(WordLogic.try_word(w2, [], [], "BUS").kind == "extra", "word_02 accepts BUS")
	t.check(WordLogic.is_solved(w2, [0, 1, 2]) and not WordLogic.is_solved(w2, [0, 1]), "an accepted extra never finishes the board")
	t.check(not c.jobs["word_02"].sets.en.extras.has("BUS"), "expanding the accepted set leaves the level data alone")
	t.check(WordLogic.bank("en").size() > 200, "the English bank loads")
	t.check(WordLogic.bank("ar").size() >= 20, "the Arabic bank carries the words the levels ship")
	for id in ids:
		for w in c.jobs[id].sets.ar.targets + c.jobs[id].sets.ar.extras:
			t.check(WordLogic.bank("ar").has(str(w).to_upper()), "the Arabic bank lists " + str(w))
	var before := WordLogic.bank("ar").size()
	WordLogic.add_words("ar", ["بحر", "ززززززز"])
	t.check(WordLogic.bank("ar").size() == before + 1, "adding a shipped word twice adds it once")
