# Zone exit starts a trail, re-entry solidifies it into the zone (INFERRED flow from SolidifyTrail/PlayerZoneInteraction).
class_name Capture
extends RefCounted

# returns captured area gain (>0) when a capture happened, else 0.0
static func step(p: Player, arena: Arena) -> float:
	if not p.alive or not p.started:
		return 0.0
	var inside := p.zone.contains(p.pos)
	var gain := 0.0
	if p.was_inside and not inside:
		p.trail = PackedVector2Array([p.prev_pos])
		Trail.maybe_add(p.trail, p.pos)
	elif not inside:
		Trail.maybe_add(p.trail, p.pos)
	elif not p.was_inside and inside and p.trail.size() > 0:
		Trail.maybe_add(p.trail, p.pos)
		var before := p.zone.area()
		p.zone.absorb(Trail.strip(p.trail))
		if arena != null:
			p.zone.clip_to(arena.points)
		p.zone.simplify(C.ZONE_SIMPLIFY_TOL)        # each round-capped trail strip adds dozens of near-collinear vertices; without this zones grow to thousands
		gain = p.zone.area() - before
		p.trail = PackedVector2Array()
	p.was_inside = inside
	return gain
