# Swipe steering: heading = direction of finger motion between samples (golden K). Screen y is down, world y is up.
class_name Steer
extends RefCounted
const MIN_MOVE := 12.0      # viewport px of finger travel before a new direction is taken
var _anchor := Vector2.ZERO
var _down := false

func press(pos: Vector2) -> void:
	_down = true
	_anchor = pos

func release() -> void:
	_down = false

# returns NAN when there is no new direction yet
func move(pos: Vector2) -> float:
	if not _down:
		return NAN
	var d := pos - _anchor
	if d.length() < MIN_MOVE:
		return NAN
	_anchor = pos
	return atan2(-d.y, d.x)
