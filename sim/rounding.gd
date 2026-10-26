# Visual corner rounding for player zones. The simulation keeps the exact zone polygons (areas, hit tests, replays);
# the view draws the result of this, so the notches left where a new capture joins the old zone edge look rounded.
class_name Rounding
extends RefCounted

# Morphological closing (grow by `radius`, shrink back, round joins): fills sharp concave corners with arcs of that
# radius and never removes anything, so thin strips (a fresh capture is only 0.9 u wide) survive. Done in pixel space
# (C.PX_PER_UNIT) because the offset arc tolerance is fixed and would otherwise make the arcs coarse.
# Returns an Array of outer polygons; the input itself when nothing usable comes back.
static func close_corners(poly: PackedVector2Array, radius: float) -> Array:
	if poly.size() < 3 or radius <= 0.0:
		return [poly]
	var k := C.PX_PER_UNIT
	var big := PackedVector2Array()
	for v in poly:
		big.append(v * k)
	var out: Array = []
	for g in Geometry2D.offset_polygon(big, radius * k, Geometry2D.JOIN_ROUND):
		if Geometry2D.is_polygon_clockwise(g):
			continue          # holes: zones are solid, enclosed regions count as captured
		for s in Geometry2D.offset_polygon(g, -radius * k, Geometry2D.JOIN_ROUND):
			if Geometry2D.is_polygon_clockwise(s):
				continue
			var r := PackedVector2Array()
			for v in s:
				r.append(v / k)
			out.append(r)
	return out if not out.is_empty() else [poly]
