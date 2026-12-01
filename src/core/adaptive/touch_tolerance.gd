class_name TouchTolerance
extends RefCounted
## Grows the tap target slightly after taps that hit nothing, shrinks it back after hits.
const BASE := 10.0
const MAX_EXTRA := 26.0
var extra := 0.0
var miss_streak := 0

func on_miss() -> void:
	miss_streak += 1
	if miss_streak >= 2:
		extra = minf(MAX_EXTRA, extra + 6.0)

func on_hit() -> void:
	miss_streak = 0
	extra = maxf(0.0, extra - 3.0)

func grow() -> float:
	return BASE + extra
