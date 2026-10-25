# "Veteran" bot territory. The original keeps a background simulation running behind the menu, so a new match starts with 3-5 bots that
# already hold 5-25 % of the arena (Frida: first leaderboard rows 12.4/12.2/7.5 %, 8.1/5.0/4.5 %, 24.8/13.8/11.6/10.8/6.0 %, ...). The clone does not
# run a background world; it grows a blob around the bot's spawn point instead: overlapping discs unioned until the target area is reached.
class_name Veteran
extends RefCounted

# polygons of a blob around `center` with about `target_area` u2, inside the arena and outside `taken` (other players' polygons)
static func zone(arena: Arena, rng: RandomNumberGenerator, center: Vector2, target_area: float, taken: Array) -> Array:
	# smooth, almost convex outline (radius modulated by two low harmonics): deep pockets would let one loop of the owner swallow the discs of neighbours
	var base := sqrt(target_area / PI)
	var f1 := rng.randf() * TAU
	var f2 := rng.randf() * TAU
	var a1 := rng.randf_range(0.05, 0.22)
	var a2 := rng.randf_range(0.03, 0.12)
	var pts := PackedVector2Array()
	for i in 28:
		var th := TAU * i / 28.0
		var r := base * (1.0 + a1 * sin(2.0 * th + f1) + a2 * sin(3.0 * th + f2))
		pts.append(center + Vector2.from_angle(th) * maxf(r, C.START_RADIUS))
	var z := Zone.new()
	z.polys = [pts]
	z.clip_to(arena.points)
	z.subtract(taken)
	z.simplify(0.1)
	if z.polys.is_empty():
		z = Zone.disc(center, C.START_RADIUS, C.START_POINTS)
	return z.polys
