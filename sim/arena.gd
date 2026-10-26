# Arena polygon (units). Loaded from clone/data/arenas/*.json (converted Quantum PolygonArena assets).
class_name Arena
extends RefCounted
var points: PackedVector2Array

static func load_named(n: String) -> Arena:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/arenas/%s.json" % n))
	var a := Arena.new()
	for p in d.points:
		a.points.append(Vector2(p[0], p[1]))
	return a

static func load_country(id: String, corner_radius: float = C.ARENA_CORNER_RADIUS) -> Arena:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/countries/%s.json" % id))
	var a := Arena.new()
	for p in d.arena:
		a.points.append(Vector2(p[0], p[1]))
	if corner_radius > 0.0:
		a.points = smoothed(a.points, corner_radius)
	return a

# Rounds every corner of a polygon (Paper.io 2 look): morphological open (rounds convex corners) then close (rounds
# concave ones) with round joins, one Chaikin pass to soften the arc facets, then a uniform rescale about the centroid
# so the area (and so the HUD percent) is unchanged. Falls back to the input when smoothing would change the shape
# too much (features thinner than 2 * radius vanish) or fails.
static func smoothed(pts: PackedVector2Array, radius: float) -> PackedVector2Array:
	var a0 := _polygon_area(pts)
	var q := _offset_outer(pts, -radius)
	q = _offset_outer(q, radius)
	q = _offset_outer(q, radius)
	q = _offset_outer(q, -radius)
	if q.size() < 3:
		push_warning("Arena.smoothed: radius %.2f collapsed the polygon, keeping the original" % radius)
		return pts
	q = _chaikin(q)
	var a1 := _polygon_area(q)
	if absf(a1 / a0 - 1.0) > C.ARENA_SMOOTH_MAX_AREA_CHANGE:
		push_warning("Arena.smoothed: radius %.2f changed the area by %.1f %%, keeping the original" % [radius, (a1 / a0 - 1.0) * 100.0])
		return pts
	var c := _centroid(q)
	var k := sqrt(a0 / a1)
	for i in q.size():
		q[i] = c + (q[i] - c) * k
	return q

# offsets by delta (round joins) and returns the largest outer ring (empty when nothing is left)
static func _offset_outer(pts: PackedVector2Array, delta: float) -> PackedVector2Array:
	var best := PackedVector2Array()
	var ba := 0.0
	for r in Geometry2D.offset_polygon(pts, delta, Geometry2D.JOIN_ROUND):
		if Geometry2D.is_polygon_clockwise(r):
			continue
		var ra := _polygon_area(r)
		if ra > ba:
			ba = ra
			best = r
	return best

# one round of corner cutting on a closed ring
static func _chaikin(pts: PackedVector2Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		o.append(a.lerp(b, 0.25))
		o.append(a.lerp(b, 0.75))
	return o

static func _polygon_area(pts: PackedVector2Array) -> float:
	var s := 0.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5

static func _centroid(pts: PackedVector2Array) -> Vector2:
	var s := 0.0
	var c := Vector2.ZERO
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		var w := a.x * b.y - b.x * a.y
		s += w
		c += (a + b) * w
	return c / (3.0 * s)

# point deepest inside the arena (grid search, 1.5 u step): used as the human spawn
func deepest_point() -> Vector2:
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	var best := points[0]
	var bd := -1.0
	var y := lo.y
	while y <= hi.y:
		var x := lo.x
		while x <= hi.x:
			var q := Vector2(x, y)
			if contains(q):
				var d := dist_to_boundary(q)
				if d > bd:
					bd = d
					best = q
			x += 1.5
		y += 1.5
	return best

# deterministic random interior point at least `margin` from the wall and `min_sep` from the given points (retries, then relaxes)
func random_interior(rng: RandomNumberGenerator, margin: float, avoid: Array, min_sep: float) -> Vector2:
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	for attempt in 400:
		var q := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
		if not contains(q) or dist_to_boundary(q) < margin:
			continue
		var ok := true
		for a in avoid:
			if q.distance_to(a) < min_sep:
				ok = false
				break
		if ok or attempt > 300:
			return q
	return deepest_point()

func contains(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, points)

func area() -> float:
	return _polygon_area(points)

func closest_point(p: Vector2) -> Vector2:
	var best := points[0]
	var bd := INF
	for i in points.size():
		var c := Geometry2D.get_closest_point_to_segment(p, points[i], points[(i + 1) % points.size()])
		var d := c.distance_squared_to(p)
		if d < bd:
			bd = d
			best = c
	return best

func dist_to_boundary(p: Vector2) -> float:
	return closest_point(p).distance_to(p)
