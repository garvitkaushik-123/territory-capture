# Trail-hit kills and capture side effects. User-confirmed rules: touching a trail kills its owner, own trail is harmless,
# players pass through each other, simultaneous mutual touches spare the real (human) player.
class_name Combat
extends RefCounted

static func step(sim: Sim) -> void:
	_trail_hits(sim)

static func _min_dist_to_polyline(pt: Vector2, pts: PackedVector2Array) -> float:
	var best := INF
	for i in range(pts.size() - 1):
		best = minf(best, Geometry2D.get_closest_point_to_segment(pt, pts[i], pts[i + 1]).distance_to(pt))
	if pts.size() == 1:
		best = pts[0].distance_to(pt)
	return best

static func _trail_hits(sim: Sim) -> void:
	var victims := {}                      # victim id -> killer id (first hit wins)
	# every possible victim once per tick (not once per hitter): its trail + head as one polyline and that polyline's bounding box
	var targets: Array = []
	for v in sim.players:
		if not v.alive or v.trail.size() < 2 or sim.tick < v.invuln_until:
			continue
		if v.zone.contains(v.pos):
			continue                                   # inside own zone: protected
		var all := v.trail.duplicate()
		all.append(v.pos)
		var lo := all[0]
		var hi := all[0]
		for q in all:
			lo = lo.min(q)
			hi = hi.max(q)
		targets.append([v, all, Rect2(lo, hi - lo).grow(C.TRAIL_HIT_RADIUS + 0.001)])
	for h in sim.players:
		if not h.alive or not h.started:
			continue
		for t in targets:
			var v: Player = t[0]
			if v == h or victims.has(v.id):
				continue
			var box: Rect2 = t[2]
			if not box.has_point(h.pos):
				continue                                   # too far from the whole trail to touch it
			if _min_dist_to_polyline(h.pos, t[1]) <= C.TRAIL_HIT_RADIUS:
				victims[v.id] = h.id
	# user rule: if the human and another player touch each other's trails in the same tick, the human survives
	var hid: int = sim.human_id
	if victims.has(hid) and victims.has(victims[hid]) and victims[victims[hid]] == hid:
		victims.erase(hid)
	for pid in victims:
		sim.kill(sim.players[pid], victims[pid])

# After a capture: others standing in the newly added area die (OnAddedZoneHit), overlapped zones are cut (CutOtherZones).
static func after_capture(sim: Sim, p: Player, before: Array) -> void:
	var old := Zone.new()
	old.polys = before
	for o in sim.players:
		if o == p or not o.alive:
			continue
		if p.zone.contains(o.pos) and not old.contains(o.pos):
			sim.kill(o, p.id, "area")
	for o in sim.players:
		if o != p:
			o.zone.subtract(p.zone.polys)
			if o.alive and o.zone.area() < 0.3:
				sim.kill(o, p.id, "zone")         # no land left: no original bot survives without a zone (Frida), the owner is out
