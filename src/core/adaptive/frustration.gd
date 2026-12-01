class_name Frustration
extends RefCounted
## Gentle frustration score for one puzzle attempt (0..1). It only ever OFFERS help:
## nothing here changes the puzzle or forces a hint.

const OFFER_AT := 0.5
const STRONG_AT := 0.8
var score := 0.0
var idle := 0.0

func on_rejected() -> void: _add(0.08)
func on_undo() -> void: _add(0.12)
func on_restart() -> void: _add(0.25)
func on_success() -> void:
	idle = 0.0
	_add(-0.15)
func on_hint_taken() -> void: _add(-0.2)

## Call every frame with delta while the puzzle is waiting for input.
func tick(dt: float) -> void:
	idle += dt
	if idle >= 15.0:
		idle = 0.0
		_add(0.1)

func _add(v: float) -> void:
	score = clampf(score + v, 0.0, 1.0)

func offer_hint() -> bool:
	return score >= OFFER_AT

## 0 = gentle (name the drawer family), 1 = specific (name the object and drawer).
func hint_tier() -> int:
	return 1 if score >= STRONG_AT else 0
