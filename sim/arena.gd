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

static func load_country(id: String) -> Arena:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/countries/%s.json" % id))
	var a := Arena.new()
	for p in d.arena:
		a.points.append(Vector2(p[0], p[1]))
	return a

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
	var s := 0.0
	for i in points.size():
		var a := points[i]
		var b := points[(i + 1) % points.size()]
		s += a.x * b.y - b.x * a.y
	return absf(s) * 0.5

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
