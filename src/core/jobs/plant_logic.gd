class_name PlantLogic
extends RefCounted
## Rules for "Pattern planting". A resident sketches a flower bed (level.sketch, row-major, 0 = empty, 1..types = flower kind).
## The player must plant the bed so it matches target(level): the sketch as-is (copy), flipped left to right (mirror),
## or turned a quarter turn clockwise (rotate, square beds only).

const KINDS := [
	{"shape": "flower", "color": "rose"},
	{"shape": "flower", "color": "sun"},
	{"shape": "flower", "color": "sky"},
	{"shape": "leaf", "color": "leaf"},
]

static func sketch(level: Dictionary) -> Array:
	var out := []
	for v in level.sketch:
		out.append(int(v))
	return out

static func target(level: Dictionary) -> Array:
	var s := sketch(level)
	var cols: int = int(level.cols)
	var rows: int = int(level.rows)
	var out := []
	out.resize(cols * rows)
	match str(level.get("rule", "copy")):
		"mirror":
			for y in rows:
				for x in cols:
					out[y * cols + x] = s[y * cols + (cols - 1 - x)]
		"rotate":
			for y in rows:
				for x in cols:
					out[y * cols + x] = s[(cols - 1 - x) * cols + y]
		_:
			return s
	return out

static func is_solved(level: Dictionary, bed: Array) -> bool:
	return bed == target(level)

static func wrong_cells(level: Dictionary, bed: Array) -> Array:
	var t := target(level)
	var out := []
	for i in t.size():
		if int(bed[i]) != int(t[i]):
			out.append(i)
	return out

static func blank_bed(level: Dictionary) -> Array:
	var b := []
	b.resize(int(level.cols) * int(level.rows))
	b.fill(0)
	return b

## Sets cell i to `kind` (0 clears). Planting the same kind again clears the cell. Returns the new bed.
static func plant(bed: Array, i: int, kind: int) -> Array:
	var b := bed.duplicate()
	b[i] = 0 if (b[i] == kind and kind != 0) else kind
	return b

## Hint: {cell, kind, clear}. Prefers a missing flower, then a wrong one, then a stray one to clear. {} when solved.
static func hint(level: Dictionary, bed: Array) -> Dictionary:
	var t := target(level)
	var wrong := wrong_cells(level, bed)
	if wrong.is_empty():
		return {}
	for i in wrong:
		if t[i] != 0 and bed[i] == 0:
			return {"cell": i, "kind": t[i], "clear": false}
	for i in wrong:
		if t[i] != 0:
			return {"cell": i, "kind": t[i], "clear": false}
	return {"cell": wrong[0], "kind": 0, "clear": true}

## 3 stamps with at most one extra action, 2 with up to four, otherwise 1.
static func stamps_for(level: Dictionary, actions: int) -> int:
	var best := int(level.min_moves)
	if actions <= best + 1:
		return 3
	if actions <= best + 4:
		return 2
	return 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var cols: int = int(level.cols)
	var rows: int = int(level.rows)
	if level.sketch.size() != cols * rows:
		errs.append("%s sketch size does not match %dx%d" % [id, cols, rows])
		return errs
	var filled := 0
	for v in level.sketch:
		if int(v) < 0 or int(v) > int(level.types):
			errs.append("%s sketch uses an unknown flower kind %d" % [id, int(v)])
		if int(v) != 0:
			filled += 1
	if int(level.types) > KINDS.size():
		errs.append("%s uses more kinds than exist" % id)
	if str(level.get("rule", "copy")) == "rotate" and cols != rows:
		errs.append("%s rotate needs a square bed" % id)
	if filled != int(level.min_moves):
		errs.append("%s min_moves %d does not equal the %d flowers in the target" % [id, int(level.min_moves), filled])
	return errs
