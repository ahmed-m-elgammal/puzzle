class_name ChangeLogic
extends RefCounted
## Rules for "Exact Change". Pay `target` using the coin kinds in `coins` (as many of each as you like) but use at most
## `limit` coins in all. Tap a coin kind to add one; tap the pile to take one back. Odd coin sets mean the biggest coin is not always right.
## level: {coins: [int], target, limit, opt (fewest coins possible), min_moves = opt}. State: [count per coin kind].

static func new_state(level: Dictionary) -> Array:
	var s := []
	for _c in level.coins:
		s.append(0)
	return s

static func total(level: Dictionary, st: Array) -> int:
	var n := 0
	for i in st.size():
		n += int(st[i]) * int(level.coins[i])
	return n

static func coin_count(st: Array) -> int:
	var n := 0
	for v in st:
		n += int(v)
	return n

static func is_solved(level: Dictionary, st: Array) -> bool:
	return total(level, st) == int(level.target) and coin_count(st) <= int(level.limit)

## {ok, state, reason}. reasons: change_over (too much money), change_full (the pouch is full).
static func add(level: Dictionary, st: Array, i: int) -> Dictionary:
	if total(level, st) + int(level.coins[i]) > int(level.target):
		return {"ok": false, "state": st, "reason": "change_over"}
	if coin_count(st) >= int(level.limit):
		return {"ok": false, "state": st, "reason": "change_full"}
	var s := st.duplicate()
	s[i] = int(s[i]) + 1
	return {"ok": true, "state": s, "reason": ""}

static func remove(st: Array, i: int) -> Dictionary:
	if int(st[i]) <= 0:
		return {"ok": false, "state": st, "reason": ""}
	var s := st.duplicate()
	s[i] = int(s[i]) - 1
	return {"ok": true, "state": s, "reason": ""}

## Fewest coins for every amount 0..max_amount (-1 when impossible).
static func min_coins(coins: Array, max_amount: int) -> Array:
	var m := [0]
	for a in range(1, max_amount + 1):
		var best := -1
		for c in coins:
			if int(c) <= a and int(m[a - int(c)]) >= 0:
				var v: int = int(m[a - int(c)]) + 1
				if best == -1 or v < best:
					best = v
		m.append(best)
	return m

static func greedy_count(coins: Array, amount: int) -> int:
	var left := amount
	var n := 0
	var sorted := coins.duplicate()
	sorted.sort()
	sorted.reverse()
	for c in sorted:
		n += left / int(c)
		left = left % int(c)
	return n if left == 0 else -1

## {add: coin index} when the pouch can still be finished, {remove: coin index} when it cannot. {} when solved.
static func hint(level: Dictionary, st: Array) -> Dictionary:
	if is_solved(level, st):
		return {}
	var m := min_coins(level.coins, int(level.target))
	var left: int = int(level.target) - total(level, st)
	var used := coin_count(st)
	if left >= 0 and int(m[left]) >= 0 and used + int(m[left]) <= int(level.limit):
		for i in level.coins.size():
			var c := int(level.coins[i])
			if c <= left and int(m[left - c]) == int(m[left]) - 1:
				return {"add": i}
	var worst := -1
	for i in st.size():
		if int(st[i]) > 0 and (worst == -1 or int(st[i]) > int(st[worst])):
			worst = i
	return {"remove": worst}

static func stamps_for(level: Dictionary, moves: int) -> int:
	var best := int(level.min_moves)
	if moves <= best + 1:
		return 3
	return 2 if moves <= best + 4 else 1

static func validate(level: Dictionary) -> Array:
	var errs := []
	var id: String = level.get("id", "?")
	var coins: Array = level.coins
	if coins.size() < 2 or int(coins[0]) != 1:
		errs.append("%s coins must start with 1 and have two kinds" % id)
		return errs
	for k in range(1, coins.size()):
		if int(coins[k]) <= int(coins[k - 1]):
			errs.append("%s coins must be ascending" % id)
	var m := min_coins(coins, int(level.target))
	if int(m[int(level.target)]) != int(level.opt):
		errs.append("%s opt is wrong" % id)
	if int(level.limit) < int(level.opt):
		errs.append("%s limit is below the fewest coins" % id)
	if int(level.min_moves) != int(level.opt):
		errs.append("%s min_moves must equal opt" % id)
	return errs
