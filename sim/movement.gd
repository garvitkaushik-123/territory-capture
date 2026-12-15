# Steering + move, order as in the original: PlayerMovementSystem then MoveSystem (GAME_SPEC addendum 1).
class_name Movement
extends RefCounted

static func turn_toward(h: float, t: float, max_step: float) -> float:
	var d := wrapf(t - h, -PI, PI)
	if absf(d) <= max_step:
		return wrapf(t, -PI, PI)
	return wrapf(h + signf(d) * max_step, -PI, PI)

static func step(p: Player, arena: Arena) -> void:
	if not p.alive or not p.started:
		return
	p.prev_pos = p.pos
	p.heading = turn_toward(p.heading, p.target, C.TURN_RATE * p.turn_mult * C.DT)
	var np := p.pos + Vector2.from_angle(p.heading) * (p.speed * C.DT)
	if arena != null and not arena.contains(np):
		var c := arena.near_closest_point(np)        # np is one step (<0.5 u) outside the wall: only the nearby edges matter
		var inward := (p.pos - c)
		np = c + (inward.normalized() * C.EDGE_EPS if inward.length_squared() > 1e-12 else Vector2.ZERO)
	p.pos = np
	p.at_edge = arena != null and arena.near_dist(np) <= C.AT_EDGE
