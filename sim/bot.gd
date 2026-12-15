# Simple bot AI (S11): wander out on a square excursion, come home to close the loop (expand zone),
# steer around trails and the arena wall, sometimes chase an enemy trail. Real original is a BotSDK behaviour tree
# (assets DefaultBotBT, SetPathTargetToEnemyTrail, RequestPathToNextTarget); this is a stand-in. Decisions are issued
# through Sim.queue_input so replays from the input log reproduce bots without running this code.
class_name Bot
extends RefCounted
const LOOK := 3.0              # probe distance ahead
const CLEARANCE := 1.3         # min distance to a trail
const WALL_CLEARANCE := 1.5    # min distance to the arena boundary
const REACH := 0.9             # waypoint reached radius
const CHASE_RANGE := 12.0
const CHASE_CHANCE := 0.1      # tuned against the original's kill rate (0.7-1.5 trail kills per bot-minute)
const WIDTH_MEDIAN := 1.6       # loops are thin ribbons along the zone edge (original: ~0.4 % gained per ~2-3 s outside)
const WIDTH_MIN := 1.4
const WIDTH_MAX := 5.0
const LEN_MEDIAN := 11.0
const LEN_MIN := 3.0
const LEN_MAX := 45.0
const LEG_MEDIAN := 3.4        # excursion leg length: lognormal (tuned so the loop outside the zone has median path ~6 u, p90 ~28 u: Frida, 129 excursions of 12 bots)
const LEG_SIGMA := 1.06
const LEG_MIN := 1.2
const LEG_MAX := 9.0
const DWELL_P := 0.75          # chance to wander inside the own zone before the next excursion (original: ~60 % of the time inside)
const DWELL_MIN := 2.0
const DWELL_MAX := 7.0
var pid := 0
var rng := RandomNumberGenerator.new()
var waypoints: Array = []
var reach := REACH
var chasing := false            # while chasing a trail the bot may touch other trails; otherwise it steers around them
var wander_mult := 1.0          # MatchSettings.BotWanderDistanceMultiplier (CONFIRMED 1.0)
var _last_angle := NAN
var _last_mult := 1.0

func _init(id: int, seed_value: int) -> void:
	pid = id
	rng.seed = seed_value

func think(sim: Sim) -> void:
	var p := sim.players[pid]
	if not p.alive:
		return
	var inside := p.zone.contains(p.pos)
	if not waypoints.is_empty() and p.pos.distance_to(waypoints[0]) <= reach:
		waypoints.pop_front()
	if waypoints.is_empty():
		if inside:
			_plan_next(sim, p)
		else:
			waypoints.append(_nearest_zone_point(p))
			reach = REACH
	var want: float = (waypoints[0] - p.pos).angle() if not waypoints.is_empty() else p.heading
	var tgt_d: float = p.pos.distance_to(waypoints[0]) if not waypoints.is_empty() else C.BOT_TURN_BOOST_MAX_D
	var mult := snappedf(turn_boost(tgt_d), 0.05)
	var ang := _steer(sim, p, want)
	if is_nan(_last_angle) or absf(wrapf(ang - _last_angle, -PI, PI)) > 0.02 or mult != _last_mult:
		sim.queue_input(pid, sim.tick, ang, mult)      # multiplier travels with the input so replays reproduce it
		_last_angle = ang
		_last_mult = mult

# angular speed multiplier by distance to target: x2 at <= 2 u, x1 at >= 6 u, linear between (PlayerSpeedModel angular multiplier data)
static func turn_boost(d: float) -> float:
	var t := clampf((d - C.BOT_TURN_BOOST_MIN_D) / (C.BOT_TURN_BOOST_MAX_D - C.BOT_TURN_BOOST_MIN_D), 0.0, 1.0)
	return 1.0 + (C.BOT_TURN_BOOST_MAX - 1.0) * (1.0 - t)

func _home(p: Player) -> Vector2:
	var c := Vector2.ZERO
	var n := 0
	for poly in p.zone.polys:
		for v in poly:
			c += v
			n += 1
	return c / maxf(n, 1)

func _plan_next(sim: Sim, p: Player) -> void:
	if rng.randf() < DWELL_P and _plan_dwell(sim, p):
		return
	_plan_excursion(sim, p)

# short walk inside the own zone (the original's bots spend ~60 % of their time inside)
func _plan_dwell(sim: Sim, p: Player) -> bool:
	for attempt in 6:
		var pt := p.pos + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(DWELL_MIN, DWELL_MAX)
		if p.zone.contains(pt) and _inside_arena(sim, pt):
			waypoints = [pt]
			reach = REACH
			return true
	return false

func _nearest_zone_point(p: Player) -> Vector2:
	var centre := _home(p)
	var best := centre
	var bd := INF
	for poly in p.zone.polys:
		for v in poly:
			var d := p.pos.distance_squared_to(v)
			if d < bd:
				bd = d
				best = v
	return best + (centre - best).normalized() * 1.3          # a little inside the edge, so arriving counts as being home

func _leg_length() -> float:
	var z := rng.randfn(0.0, 1.0)
	return clampf(LEG_MEDIAN * exp(LEG_SIGMA * z), LEG_MIN, LEG_MAX) * wander_mult

func _plan_excursion(sim: Sim, p: Player) -> void:
	chasing = false
	var chase = pick_chase(sim, p)
	if chase != null and rng.randf() < CHASE_CHANCE:
		waypoints = [chase, _nearest_zone_point(p)]
		reach = REACH
		chasing = true
		return
	var centre := _home(p)
	for attempt in 8:
		var v := _boundary_point(p)
		var out := (v - centre).normalized()
		if out == Vector2.ZERO:
			out = Vector2.from_angle(rng.randf() * TAU)
		var w := clampf(WIDTH_MEDIAN * exp(0.5 * rng.randfn(0.0, 1.0)), WIDTH_MIN, WIDTH_MAX)
		var length := clampf(LEN_MEDIAN * exp(0.9 * rng.randfn(0.0, 1.0)), LEN_MIN, LEN_MAX) * wander_mult
		var perp := out.orthogonal() * (1.0 if rng.randf() < 0.5 else -1.0)
		var p1 := v + out * w
		var p2 := p1 + perp * length
		var p3 := p2 - out * w
		if _inside_arena(sim, p1) and _inside_arena(sim, p2) and _inside_arena(sim, p3):
			waypoints = [v, p1, p2, p3]            # walk to the zone edge, run out and along it and come back: a thin loop that re-enters the zone
			reach = clampf(w * 0.5, REACH, 1.6)
			return
	waypoints = [_nearest_zone_point(p)]
	reach = REACH

# a zone vertex among the few nearest to the bot (excursions start close to where the bot is)
func _boundary_point(p: Player) -> Vector2:
	var cand: Array = []            # the up to 6 nearest vertices, nearest first (kept while scanning: no copy and sort of every vertex)
	var dist: Array = []
	for poly in p.zone.polys:
		for v in poly:
			var d: float = v.distance_squared_to(p.pos)
			if cand.size() == 6 and d >= dist[5]:
				continue
			var at := dist.bsearch(d, false)
			dist.insert(at, d)
			cand.insert(at, v)
			if cand.size() > 6:
				dist.pop_back()
				cand.pop_back()
	if cand.is_empty():
		return p.pos
	return cand[rng.randi() % cand.size()]

func _inside_arena(sim: Sim, pt: Vector2) -> bool:
	return sim.arena == null or (sim.arena.contains(pt) and sim.arena.near_dist(pt) >= WALL_CLEARANCE)

# nearest point on another player's trail within CHASE_RANGE (bot must be safe inside its zone); null if none
func pick_chase(sim: Sim, p: Player):
	var best = null
	var bd := CHASE_RANGE
	for q in sim.players:
		if q == p or not q.alive or q.trail.size() < 2:
			continue
		for pt in q.trail:
			var d := pt.distance_to(p.pos)
			if d < bd:
				bd = d
				best = pt
	return best

# is heading `ang` free of the bot's own trail and the wall for LOOK units?
func is_safe(sim: Sim, p: Player, ang: float) -> bool:
	var dir := Vector2.from_angle(ang)
	var own := PackedVector2Array()          # own trail minus the newest points, built once (not once per probe)
	if p.trail.size() >= 2:
		own = p.trail.slice(0, maxi(0, p.trail.size() - C.SELF_SKIP_POINTS))
	for k in [1.0, 2.0, LOOK]:
		var pr: Vector2 = p.pos + dir * k
		if sim.arena != null and (not sim.arena.contains(pr) or sim.arena.near_dist(pr) < WALL_CLEARANCE * 0.6):
			return false
		# touching someone else's trail kills THEM; bots only do that on purpose (chasing), otherwise they keep clear of other trails
		if not chasing:
			for q in sim.players:
				if q != p and q.alive and q.trail.size() >= 2 and q.pos.distance_squared_to(pr) < 900.0:
					if Combat._min_dist_to_polyline(pr, q.trail) < CLEARANCE:
						return false
		if own.size() >= 2 and Combat._min_dist_to_polyline(pr, own) < CLEARANCE:
			return false
	return true

func _steer(sim: Sim, p: Player, want: float) -> float:
	if is_safe(sim, p, want):
		return want
	var sgn := 1.0 if rng.randf() < 0.5 else -1.0
	for off in [0.7, 1.4, 2.1, 2.8]:
		for s in [sgn, -sgn]:
			var a := wrapf(want + off * s, -PI, PI)
			if is_safe(sim, p, a):
				return a
	return want
