extends RefCounted
var t
func run() -> void:
	var en = Content.read_json("res://data/i18n/en.json")
	var ar = Content.read_json("res://data/i18n/ar.json")
	t.check(en.size() == ar.size() and en.size() > 100, "en/ar key parity")
	for k in en:
		t.check(ar.has(k), "ar has " + k)
	# every static Loc.t("key") in code exists
	var re := RegEx.new()
	re.compile("Loc\\.t\\(\"([a-z_.]*[a-z0-9])\"")
	var missing := []
	for dir in ["res://src/ui", "res://src/app"]:
		_scan(dir, re, en, missing)
	for m in missing:
		print("  missing i18n key: ", m)
	t.check(missing.is_empty(), "all static keys in code exist")
	# dynamic key families
	var c := Content.new(); c.load_all()
	for id in c.items:
		t.check(en.has(c.items[id].name_key), "item name " + id)
	for id in c.projects:
		t.check(en.has(c.projects[id].title_key) and en.has(c.projects[id].desc_key) and en.has(c.projects[id].reaction_key), "project keys " + id)
	for id in c.levels:
		for cc in c.levels[id].containers:
			t.check(en.has(cc.label_key), "container label " + cc.label_key)
		t.check(en.has(c.levels[id].hint_key), "hint " + c.levels[id].hint_key)
	for id in c.chains:
		t.check(en.has(c.chains[id].name_key), "chain name " + id)
	for id in c.decorations:
		t.check(en.has(c.decorations[id].name_key), "deco " + id)
	for id in c.residents:
		t.check(en.has(c.residents[id].name_key), "resident name " + id)
		for l in c.residents[id].lines:
			t.check(en.has(l), "resident line " + l)
func _scan(dir: String, re: RegEx, en: Dictionary, missing: Array) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var txt := FileAccess.get_file_as_string(dir + "/" + f)
			for m in re.search_all(txt):
				if not en.has(m.get_string(1)):
					missing.append(m.get_string(1))
	for d in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d, re, en, missing)
