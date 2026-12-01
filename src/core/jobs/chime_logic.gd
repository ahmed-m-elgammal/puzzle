class_name ChimeLogic
extends RefCounted
## Rules for "Memory sequence" (wind chimes). Watch level.sequence ring, then ring the same chimes in the same order.
## A wrong chime replays the sequence from the start. Nothing is lost.

## {ok: bool, done: bool}. `pos` is how many chimes were already rung correctly.
static func press(level: Dictionary, pos: int, pad: int) -> Dictionary:
	if pos >= level.sequence.size():
		return {"ok": false, "done": true}
	var ok: bool = int(level.sequence[pos]) == pad
	return {"ok": ok, "done": ok and pos + 1 == level.sequence.size()}

## 3 stamps for a clean first try (one attempt), 2 for up to three attempts, otherwise 1. Hints replaying the sequence are free.
static func stamps_for(attempts: int) -> int:
	if attempts <= 1:
		return 3
	if attempts <= 3:
		return 2
	return 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var k := int(level.pads)
	if k < 2 or k > 6:
		errs.append("%s needs 2 to 6 chimes" % id)
	var seen := {}
	for i in level.sequence.size():
		var v := int(level.sequence[i])
		if v < 0 or v >= k:
			errs.append("%s sequence uses chime %d of %d" % [id, v, k])
		seen[v] = true
		if i >= 2 and v == int(level.sequence[i - 1]) and v == int(level.sequence[i - 2]):
			errs.append("%s rings one chime three times in a row" % id)
	if seen.size() != k:
		errs.append("%s does not use every chime" % id)
	if int(level.min_moves) != level.sequence.size():
		errs.append("%s min_moves must equal the sequence length" % id)
	return errs
