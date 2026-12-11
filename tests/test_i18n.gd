extends RefCounted
## Strings and languages. The manifest (data/i18n/locales.json) is the only place a language is declared; every
## language listed there must have a string file with the primary language's keys and placeholders, and every
## static Loc.t("key") in the UI must exist.
var t

func run() -> void:
	var primary_code := Locales.primary()
	# ---- the manifest itself
	Locales.reload()
	var codes: Array = Locales.codes()
	t.check(Content.read_json(Locales.PATH) is Dictionary, "the locale manifest loads")
	t.check(codes.size() >= 2, "the manifest lists more than one language")
	t.check(codes.has(primary_code), "the primary language is one of them")
	var seen := {}
	var orders := []
	for e in Locales.entries():
		var code: String = e.code
		t.check(not seen.has(code), "locale %s is listed once" % code)
		seen[code] = true
		t.check(str(e.name) != "", "locale %s has its own name for the picker" % code)
		t.check(str(e.direction) in ["ltr", "rtl"], "locale %s has a direction" % code)
		var fp := Locales.font_path(code)
		t.check(fp == "" or load(fp) != null, "locale %s font %s loads" % [code, fp])
		var d = Content.read_json("res://data/i18n/%s.json" % code)
		t.check(d is Dictionary and (d as Dictionary).size() > 100, "locale %s has a string file" % code)
		orders.append(int(e.order))
	var sorted_orders := orders.duplicate()
	sorted_orders.sort()
	t.check(orders == sorted_orders, "the picker shows languages in manifest order")

	# ---- every language has the primary language's keys and placeholders
	var primary: Dictionary = Content.read_json("res://data/i18n/%s.json" % primary_code)
	for code in codes:
		if code == primary_code:
			continue
		var d: Dictionary = Content.read_json("res://data/i18n/%s.json" % code)
		var missing := []
		var unknown := []
		for k in primary:
			if not d.has(k):
				missing.append(k)
		for k in d:
			if not primary.has(k):
				unknown.append(k)
		for k in missing:
			print("  %s is missing key: %s" % [code, k])
		for k in unknown:
			print("  %s has a key %s does not: %s" % [code, primary_code, k])
		t.check(missing.is_empty() and unknown.is_empty(), "%s has exactly the keys of %s" % [code, primary_code])
		var bad := []
		for k in primary:
			var want := _placeholders(str(primary[k]))
			var got := _placeholders(str(d.get(k, "")))
			if want != got:
				bad.append("%s wants %s, has %s" % [k, str(want), str(got)])
		for b in bad:
			print("  %s placeholder mismatch: %s" % [code, b])
		t.check(bad.is_empty(), "%s keeps every placeholder of %s" % [code, primary_code])

	# ---- every static Loc.t("key") in code exists
	var re := RegEx.new()
	re.compile("Loc\\.t\\(\"([a-z_.]*[a-z0-9])\"")
	var missing_keys := []
	for dir in ["res://src/ui", "res://src/app"]:
		_scan(dir, re, primary, missing_keys)
	for m in missing_keys:
		print("  missing i18n key: ", m)
	t.check(missing_keys.is_empty(), "all static keys in code exist")

	# ---- dynamic key families
	var c := Content.new(); c.load_all()
	for id in c.items:
		t.check(primary.has(c.items[id].name_key), "item name " + id)
	for id in c.projects:
		t.check(primary.has(c.projects[id].title_key) and primary.has(c.projects[id].desc_key) and primary.has(c.projects[id].reaction_key), "project keys " + id)
	for id in c.levels:
		for cc in c.levels[id].containers:
			t.check(primary.has(cc.label_key), "container label " + cc.label_key)
		t.check(primary.has(c.levels[id].hint_key), "hint " + c.levels[id].hint_key)
	for id in c.chains:
		t.check(primary.has(c.chains[id].name_key), "chain name " + id)
	for id in c.decorations:
		t.check(primary.has(c.decorations[id].name_key), "deco " + id)
	for id in c.residents:
		t.check(primary.has(c.residents[id].name_key), "resident name " + id)
		for l in c.residents[id].lines:
			t.check(primary.has(l), "resident line " + l)

func _placeholders(s: String) -> Array:
	var out := []
	var re := RegEx.new()
	re.compile("\\{([a-z_]+)\\}")
	for m in re.search_all(s):
		out.append(m.get_string(1))
	out.sort()
	return out

func _scan(dir: String, re: RegEx, en: Dictionary, missing: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var txt := FileAccess.get_file_as_string(dir + "/" + f)
			for m in re.search_all(txt):
				if not en.has(m.get_string(1)):
					missing.append(m.get_string(1))
	for d in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d, re, en, missing)
