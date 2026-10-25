# Trail points: appended when squared distance to the last point >= 0.05 (TrailBuildSystem, CONFIRMED).
class_name Trail
extends RefCounted

static func maybe_add(trail: PackedVector2Array, p: Vector2) -> bool:
	if trail.is_empty() or p.distance_squared_to(trail[trail.size() - 1]) >= C.TRAIL_POINT_SQ:
		trail.append(p)
		return true
	return false

# Thickened centreline polygons (Solidify: SolidifyCenterline), round joins/caps.
static func strip(trail: PackedVector2Array) -> Array:
	if trail.size() < 2:
		return []
	return Geometry2D.offset_polyline(trail, C.TRAIL_HALF_WIDTH, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND)
