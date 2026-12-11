class_name WordLogic
extends RefCounted
## Rules for "Word garden". A ring of letters, a few garden words to spell with them. Works per language:
## level.sets.en and level.sets.ar each hold {letters, targets, extras}. Extras are real words that are accepted but not needed.
## Each letter tile can be used once per word. Wrong tries cost nothing but a stamp.

const MIN_LEN := 3
const BANK_PATH := "res://data/word_bank.json"
static var _bank: Dictionary = {}

## The project's own word list for a language: what the generator draws from, and the only dictionary this game has.
static func bank(locale: String) -> Array:
	if _bank.is_empty():
		var d = Content.read_json(BANK_PATH)
		_bank = d if d is Dictionary else {}
	return _bank.get(locale, [])

## Widens the bank with words the game itself ships. The JSON is the authored source; this only completes the
## dictionary at run time, so a word one level teaches is accepted in every level whose letters can spell it.
static func add_words(locale: String, words: Array) -> void:
	var list := bank(locale)
	var added := false
	for w in words:
		var up := str(w).to_upper()
		if up.length() < MIN_LEN or list.has(up):
			continue
		list.append(up)
		added = true
	if added or not _bank.has(locale):
		_bank[locale] = list

## The accepted set for a level: what the author listed, plus every bank word the letters can spell. Authors should
## not have to list every real word: BUS is a word whether or not word_02 says so, and the player has no way to tell
## a listed extra from an unlisted one. Returns a copy, so the level data itself is never touched.
static func set_for(level: Dictionary, locale: String) -> Dictionary:
	var out: Dictionary = level.sets.get(locale, level.sets.get(Locales.primary(), {})).duplicate(true)
	var targets: Array = out.get("targets", [])
	var extras: Array = (out.get("extras", []) as Array).duplicate()
	var letters: Array = out.get("letters", [])
	for w in bank(locale):
		var word := str(w).to_upper()
		if word.length() < MIN_LEN or targets.has(word) or extras.has(word):
			continue
		if can_spell(letters, word):
			extras.append(word)
	out["extras"] = extras
	return out

static func can_spell(letters: Array, word: String) -> bool:
	var pool := {}
	for l in letters:
		pool[l] = int(pool.get(l, 0)) + 1
	for i in word.length():
		var ch := word.substr(i, 1)
		if int(pool.get(ch, 0)) <= 0:
			return false
		pool[ch] = int(pool[ch]) - 1
	return true

## Result of trying a spelled word: {kind: "target"|"extra"|"again"|"short"|"miss", index}
static func try_word(set: Dictionary, found: Array, bonus: Array, word: String) -> Dictionary:
	if word.length() < MIN_LEN:
		return {"kind": "short", "index": -1}
	var ti: int = set.targets.find(word)
	if ti >= 0:
		return {"kind": "again" if found.has(ti) else "target", "index": ti}
	if set.extras.has(word):
		return {"kind": "again" if bonus.has(word) else "extra", "index": -1}
	return {"kind": "miss", "index": -1}

static func is_solved(set: Dictionary, found: Array) -> bool:
	return found.size() == set.targets.size()

static func next_target(set: Dictionary, found: Array) -> int:
	for i in set.targets.size():
		if not found.has(i):
			return i
	return -1

## 3 stamps with up to 3 misses, 2 with up to 8, otherwise 1.
static func stamps_for(misses: int) -> int:
	if misses <= 3:
		return 3
	if misses <= 8:
		return 2
	return 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	# the primary language must be playable; any other language may be missing and falls back to it
	for loc in level.get("sets", {}).keys():
		if not Locales.has(loc):
			errs.append("%s has a word set for unknown locale %s" % [id, loc])
	if not level.get("sets", {}).has(Locales.primary()):
		errs.append("%s has no %s word set" % [id, Locales.primary()])
	for loc in level.get("sets", {}).keys():
		var s: Dictionary = level.sets[loc]
		if s.letters.size() < 3 or s.letters.size() > 7:
			errs.append("%s %s needs 3 to 7 letters" % [id, loc])
		if s.targets.size() < 2:
			errs.append("%s %s needs at least 2 words" % [id, loc])
		var seen := {}
		for w in s.targets + s.extras:
			if w.length() < MIN_LEN:
				errs.append("%s %s word %s is shorter than %d letters" % [id, loc, w, MIN_LEN])
			if not can_spell(s.letters, w):
				errs.append("%s %s word %s cannot be spelled from the letters" % [id, loc, w])
			if seen.has(w):
				errs.append("%s %s word %s is listed twice" % [id, loc, w])
			seen[w] = true
		for l in s.letters:
			if String(l).length() != 1:
				errs.append("%s %s letter %s must be one character" % [id, loc, l])
	return errs
