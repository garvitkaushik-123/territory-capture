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

# Rounds every corner of a polygon (Paper.io 2 look). Each vertex is replaced by a quadratic Bezier fillet that starts
# and ends `radius` along the adjoining edges, or at the edge midpoints when an edge is shorter than 2 * radius, so
# nothing is ever deleted (thin peninsulas keep their length, only their tips soften) and neighbouring fillets never
# overlap. Vertices that are already almost straight are kept as they are. A uniform rescale about the centroid then
# restores the area, so the HUD percent is unchanged. Falls back to the input when the result is not usable.
static func smoothed(pts: PackedVector2Array, radius: float) -> PackedVector2Array:
	var ring := PackedVector2Array()
	for p in pts:
		if ring.is_empty() or p.distance_to(ring[ring.size() - 1]) > 1e-4:
			ring.append(p)
	if ring.size() > 1 and ring[0].distance_to(ring[ring.size() - 1]) <= 1e-4:
		ring.remove_at(ring.size() - 1)
	var n := ring.size()
	if n < 3:
		return pts
	var step := deg_to_rad(C.ARENA_CORNER_STEP_DEG)
	var q := PackedVector2Array()
	for i in n:
		var v := ring[i]
		var prev := ring[(i + n - 1) % n]
		var next := ring[(i + 1) % n]
		var len_in := v.distance_to(prev)
		var len_out := v.distance_to(next)
		var d_in := (v - prev) / len_in
		var d_out := (next - v) / len_out
		var turn := absf(d_in.angle_to(d_out))
		if turn < deg_to_rad(C.ARENA_CORNER_MIN_TURN_DEG):
			q.append(v)
			continue
		var t := minf(radius, minf(len_in, len_out) * 0.5)
		var a := v - d_in * t
		var b := v + d_out * t
		var seg := 1 if t < C.ARENA_CORNER_MIN_FILLET else clampi(ceili(turn / step), 1, 12)    # a sub-pixel fillet needs no arc
		for k in seg + 1:
			var s := float(k) / seg
			q.append(a * ((1.0 - s) * (1.0 - s)) + v * (2.0 * s * (1.0 - s)) + b * (s * s))
	var a0 := _polygon_area(ring)
	var a1 := _polygon_area(q)
	if a1 <= 0.0 or absf(a1 / a0 - 1.0) > C.ARENA_SMOOTH_MAX_AREA_CHANGE:
		push_warning("Arena.smoothed: radius %.2f gave area change %.1f %%, keeping the original" % [radius, (a1 / a0 - 1.0) * 100.0])
		return pts
	var c := _centroid(q)
	var k := sqrt(a0 / a1)
	for i in q.size():
		q[i] = c + (q[i] - c) * k
	return q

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

# Distance to the boundary, exact up to NEAR_CAP and NEAR_CAP beyond that. Same answer as minf(dist_to_boundary(p), NEAR_CAP) but
# only looks at the few edges near p (uniform grid built on first use), so per-tick checks stay cheap on outlines with thousands
# of edges. Use dist_to_boundary() when the real distance is needed (spawn search, deepest point).
const NEAR_CAP := 4.0
const _CELL := 2.0
var _grid_lo := Vector2.ZERO
var _grid_w := 0
var _grid_h := 0
var _cells: Array = []        # per cell: Array[int] of the edges whose bounding box, grown by NEAR_CAP, covers the cell

func near_dist(p: Vector2) -> float:
	if _cells.is_empty():
		_build_grid()
	var gx := int(floor((p.x - _grid_lo.x) / _CELL))
	var gy := int(floor((p.y - _grid_lo.y) / _CELL))
	if gx < 0 or gy < 0 or gx >= _grid_w or gy >= _grid_h:
		return NEAR_CAP
	var edges = _cells[gy * _grid_w + gx]
	if edges == null:
		return NEAR_CAP
	var n := points.size()
	var best := NEAR_CAP
	for i in edges:
		best = minf(best, Geometry2D.get_closest_point_to_segment(p, points[i], points[(i + 1) % n]).distance_to(p))
	return best

# Closest boundary point, same answer as closest_point(p) but only scanning the edges near p when p is within NEAR_CAP of
# the outline (the per-tick wall clamp of every player riding the edge); falls back to the full scan otherwise.
func near_closest_point(p: Vector2) -> Vector2:
	if _cells.is_empty():
		_build_grid()
	var gx := int(floor((p.x - _grid_lo.x) / _CELL))
	var gy := int(floor((p.y - _grid_lo.y) / _CELL))
	if gx < 0 or gy < 0 or gx >= _grid_w or gy >= _grid_h:
		return closest_point(p)
	var edges = _cells[gy * _grid_w + gx]
	if edges == null:
		return closest_point(p)
	var n := points.size()
	var best := p
	var bd := INF
	for i in edges:
		var c := Geometry2D.get_closest_point_to_segment(p, points[i], points[(i + 1) % n])
		var d := c.distance_squared_to(p)
		if d < bd:
			bd = d
			best = c
	if bd > NEAR_CAP * NEAR_CAP:
		return closest_point(p)          # the true closest edge may not be listed in this cell
	return best

func _build_grid() -> void:
	var lo := points[0]
	var hi := points[0]
	for p in points:
		lo = lo.min(p)
		hi = hi.max(p)
	_grid_lo = lo - Vector2.ONE * NEAR_CAP        # anything outside the grid is at least NEAR_CAP from the outline
	_grid_w = int(ceil((hi.x + NEAR_CAP - _grid_lo.x) / _CELL)) + 1
	_grid_h = int(ceil((hi.y + NEAR_CAP - _grid_lo.y) / _CELL)) + 1
	_cells = []
	_cells.resize(_grid_w * _grid_h)
	var n := points.size()
	for i in n:
		var a := points[i]
		var b := points[(i + 1) % n]
		var e0 := a.min(b) - Vector2.ONE * NEAR_CAP
		var e1 := a.max(b) + Vector2.ONE * NEAR_CAP
		var x0 := clampi(int(floor((e0.x - _grid_lo.x) / _CELL)), 0, _grid_w - 1)
		var x1 := clampi(int(floor((e1.x - _grid_lo.x) / _CELL)), 0, _grid_w - 1)
		var y0 := clampi(int(floor((e0.y - _grid_lo.y) / _CELL)), 0, _grid_h - 1)
		var y1 := clampi(int(floor((e1.y - _grid_lo.y) / _CELL)), 0, _grid_h - 1)
		for gy in range(y0, y1 + 1):
			for gx in range(x0, x1 + 1):
				var k := gy * _grid_w + gx
				if _cells[k] == null:
					_cells[k] = []
				_cells[k].append(i)
