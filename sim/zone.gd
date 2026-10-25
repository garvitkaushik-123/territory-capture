# A player's territory: union of outer polygons (holes are filled, enclosed regions count as captured).
class_name Zone
extends RefCounted
var polys: Array = []      # Array[PackedVector2Array], counter-clockwise outers

static func disc(c: Vector2, r: float, n: int) -> Zone:
	var z := Zone.new()
	var p := PackedVector2Array()
	for i in n:
		p.append(c + Vector2.from_angle(TAU * i / n) * r)
	z.polys.append(p)
	return z

func contains(pt: Vector2) -> bool:
	for p in polys:
		if Geometry2D.is_point_in_polygon(pt, p):
			return true
	return false

func area() -> float:
	var s := 0.0
	for p in polys:
		var a := 0.0
		for i in p.size():
			var u: Vector2 = p[i]
			var v: Vector2 = p[(i + 1) % p.size()]
			a += u.x * v.y - v.x * u.y
		s += absf(a) * 0.5
	return s

# Union with other polygons; holes of the result are dropped (filled).
func absorb(others: Array) -> void:
	for q in others:
		var cur: PackedVector2Array = q
		var keep: Array = []
		for p in polys:
			var r := Geometry2D.merge_polygons(p, cur)
			var outers: Array = r.filter(func(x): return not Geometry2D.is_polygon_clockwise(x))
			if outers.size() == 1:
				cur = outers[0]
			else:
				keep.append(p)
		keep.append(cur)
		polys = keep

func clip_to(arena_pts: PackedVector2Array) -> void:
	var out: Array = []
	for p in polys:
		for r in Geometry2D.intersect_polygons(p, arena_pts):
			if not Geometry2D.is_polygon_clockwise(r):
				out.append(r)
	polys = out

# Remove the given polygons' area from this zone (used when another player's capture grows over it).
func subtract(others: Array) -> void:
	for q in others:
		var out: Array = []
		for p in polys:
			var r := Geometry2D.clip_polygons(p, q)
			for x in r:
				if not Geometry2D.is_polygon_clockwise(x):
					out.append(x)
		polys = out

# a point guaranteed inside the zone (centroid of the largest outer polygon, else a vertex pulled toward it)
func interior_point() -> Vector2:
	var best: PackedVector2Array
	var ba := -1.0
	for p in polys:
		var a := 0.0
		for i in p.size():
			var u: Vector2 = p[i]
			var v: Vector2 = p[(i + 1) % p.size()]
			a += u.x * v.y - v.x * u.y
		if absf(a) > ba:
			ba = absf(a)
			best = p
	if best.is_empty():
		return Vector2.ZERO
	var c := Vector2.ZERO
	for v in best:
		c += v
	c /= best.size()
	if Geometry2D.is_point_in_polygon(c, best):
		return c
	for v in best:
		var q: Vector2 = c.lerp(v, 0.5)
		if Geometry2D.is_point_in_polygon(q, best):
			return q
	return best[0]

# Douglas-Peucker simplification of every polygon (keeps shape within `tol` units); used to keep big blob zones cheap to draw
func simplify(tol: float) -> void:
	var out: Array = []
	for p in polys:
		var s := _dp(p, tol)
		if s.size() >= 3:
			out.append(s)
	polys = out

static func _dp(p: PackedVector2Array, tol: float) -> PackedVector2Array:
	var n := p.size()
	if n <= 8:
		return p
	var keep := PackedByteArray()
	keep.resize(n)
	keep[0] = 1
	keep[n / 2] = 1
	_dp_rec(p, 0, n / 2, tol, keep)
	_dp_rec(p, n / 2, n, tol, keep)
	var out := PackedVector2Array()
	for i in n:
		if keep[i] == 1:
			out.append(p[i])
	return out

static func _dp_rec(p: PackedVector2Array, a: int, b: int, tol: float, keep: PackedByteArray) -> void:
	var n := p.size()
	var pa: Vector2 = p[a % n]
	var pb: Vector2 = p[b % n]
	var best := -1.0
	var bi := -1
	for i in range(a + 1, b):
		var d := _seg_dist(p[i], pa, pb)
		if d > best:
			best = d
			bi = i
	if best > tol and bi >= 0:
		keep[bi] = 1
		_dp_rec(p, a, bi, tol, keep)
		_dp_rec(p, bi, b, tol, keep)

static func _seg_dist(q: Vector2, a: Vector2, b: Vector2) -> float:
	return q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b))
