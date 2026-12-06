extends RefCounted
## Notification copy in English and Arabic: both tables carry every string, the Arabic is real
## Arabic and not a copy, and the strings obey the rules that keep a banner from breaking in RTL.
## Spec: docs/game-center-notifications-plan.md §6.5.
var t
const U := preload("res://tests/gc_util.gd")

func run() -> void:
	print("SUITE test_gc_copy")
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	if typeof(en) != TYPE_DICTIONARY or typeof(ar) != TYPE_DICTIONARY:
		t.check(false, "i18n tables load")
		return

	# ---------- find the notification string family ----------
	var keys: Array = []
	for k in en:
		var lk: String = str(k).to_lower()
		if lk.begins_with("settings.") or lk.begins_with("ach."):
			continue
		if lk.contains("notif") or lk.contains("nudge"):
			keys.append(str(k))
	t.check(keys.size() >= 10, "at least 10 notification strings (5 uses x title and body, plan §6.5): found %d %s" % [keys.size(), str(keys)])
	if keys.is_empty():
		return

	for k in keys:
		t.check(ar.has(k), "notification string exists in Arabic: " + k)
		if not ar.has(k):
			continue
		var e := str(en[k])
		var a := str(ar[k])
		t.check(a != e, "Arabic is not a copy of the English: " + k)
		t.check(U.has_arabic(a), "Arabic string really is Arabic: %s -> %s" % [k, a])

		# length rules: a banner truncates
		var lk: String = str(k).to_lower()
		if lk.ends_with(".title") or lk.contains("title"):
			t.check(e.length() <= 40, "title under 40 characters: %s (%d) '%s'" % [k, e.length(), e])
			t.check(a.length() <= 40, "Arabic title under 40 characters: %s (%d) '%s'" % [k, a.length(), a])
		if lk.ends_with(".body") or lk.contains("body"):
			t.check(e.length() <= 110, "body under 110 characters: %s (%d)" % [k, e.length()])
			t.check(a.length() <= 110, "Arabic body under 110 characters: %s (%d)" % [k, a.length()])

		# characters that mirror or reorder badly in a banner
		for pair in [["en", e], ["ar", a]]:
			var s := str(pair[1])
			t.check(not U.has_emoji(s), "no emoji in %s copy: %s" % [pair[0], k])
			t.check(not s.contains("(") and not s.contains(")"), "no parentheses in %s copy (bidi mirrors them): %s -> %s" % [pair[0], k, s])
			t.check(not s.contains("\"") and not s.contains("'"), "no quotes in %s copy (plan §6.5): %s -> %s" % [pair[0], k, s])

		# a leading digit or Latin token reorders an Arabic banner
		if a.length() > 0:
			var first := a.substr(0, 1)
			t.check(not _is_digit(first) and not _is_latin(first), "Arabic copy does not start with a digit or Latin letter: %s -> %s" % [k, a])

		# every placeholder is one the scheduler can fill, in either language. (The plan's own copy
		# omits a placeholder in one language and keeps it in the other, e.g. the visitor title, so
		# strict parity across languages is not the rule; an unknown placeholder is.)
		var known := ["resident", "place", "item", "project", "days"]
		for ph in U.placeholders(e) + U.placeholders(a):
			t.check(known.has(ph), "placeholder {%s} is one the scheduler fills, in %s" % [ph, k])

	# ---------- the unlock toast and the two Settings rows ----------
	for k in ["toast.achievement"]:
		t.check(en.has(k) and ar.has(k), "unlock toast string exists in both languages: " + k)
		if en.has(k) and ar.has(k):
			t.check(str(en[k]) != str(ar[k]), "unlock toast is translated: " + k)

	var gc_keys: Array = []
	var nudge_keys: Array = []
	for k in en:
		var lk: String = str(k).to_lower()
		if lk.contains("game_center") or lk.contains("gamecenter") or lk.contains("game centre"):
			gc_keys.append(str(k))
		if lk.contains("nudge") and not keys.has(str(k)):
			nudge_keys.append(str(k))
	t.check(not gc_keys.is_empty(), "the Game Center settings row has strings in both languages: %s" % str(gc_keys))
	t.check(not nudge_keys.is_empty(), "the nudges settings row has strings: %s" % str(nudge_keys))
	for k in gc_keys + nudge_keys:
		t.check(ar.has(k), "settings string exists in Arabic: " + k)
		if ar.has(k) and not _proper_noun(str(en[k])):
			t.check(str(ar[k]) != str(en[k]), "settings string is translated: " + k)

	# ---------- achievement strings, if the definitions are in the tree ----------
	var raw = Content.read_json("res://data/achievements.json")
	if typeof(raw) == TYPE_DICTIONARY:
		var list: Array = raw.get("achievements", [])
		for d in list:
			if typeof(d) != TYPE_DICTIONARY:
				continue
			for f in ["name_key", "desc_key"]:
				var key := str(d.get(f, ""))
				if key == "":
					continue
				t.check(en.has(key) and ar.has(key), "achievement string in both languages: " + key)
				if en.has(key) and ar.has(key):
					t.check(str(ar[key]) != str(en[key]), "achievement string translated: " + key)
					t.check(U.has_arabic(str(ar[key])), "achievement Arabic string is Arabic: " + key)

	# ---------- parity of the whole tables (test_i18n covers this too; kept here so this suite stands alone) ----------
	t.check(en.size() == ar.size(), "en/ar tables have the same number of keys: %d vs %d" % [en.size(), ar.size()])

## "Game Center" stays "Game Center" in Arabic: a product name is not translated.
func _proper_noun(s: String) -> bool:
	var words := s.split(" ", false)
	if words.is_empty():
		return false
	for w in words:
		var first := str(w).substr(0, 1)
		if first == first.to_lower():
			return false
	return true

func _is_digit(s: String) -> bool:
	if s.length() == 0:
		return false
	var c := s.unicode_at(0)
	return c >= 48 and c <= 57

func _is_latin(s: String) -> bool:
	if s.length() == 0:
		return false
	var c := s.unicode_at(0)
	return (c >= 65 and c <= 90) or (c >= 97 and c <= 122)
