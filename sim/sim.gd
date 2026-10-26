# Fixed-step (30 Hz) simulation with a replayable input log. No rendering, no nodes.
class_name Sim
extends RefCounted
var tick := 0
var arena: Arena
var players: Array[Player] = []
var bots: Array[Bot] = []
var percent_base := 0.0              # >0: HUD percent is area / percent_base (golden label scale); else arena area
var human_id := 0
var match_over := false
var match_reason := ""
var match_ticks := 0                 # optional time limit in ticks (0 = none; the original has none, matches end by death or full coverage)
var revives_used := 0
var awaiting_revive := false        # human died with land left: sim is frozen until accept_revive()/decline_revive()
var events: Array = []              # {tick, type, pid, ...} for the view/tests
var input_log: Array = []           # [tick, player_id, angle] in the order applied
var spawn_queue: Array = []         # [{tick, pos, seed, polys}]: bots that appear later (original: bots pop in ~0.07 s apart, then everyone starts)
var go_tick := 0                    # bots do not think before this tick
var min_bots_alive := 0             # >0: queue a replacement bot whenever fewer than this many are alive (off by default, the game enables it)
var _respawn_rng := RandomNumberGenerator.new()
var _respawn_ready_tick := 0
var _pending := {}                  # tick -> Array of [player_id, angle]

func add_player(pos: Vector2, heading := 0.0) -> Player:
	var p := Player.new()
	p.id = players.size()
	p.pos = pos
	p.heading = heading
	p.target = heading
	p.zone = Zone.disc(pos, C.START_RADIUS, C.START_POINTS)
	if arena != null:
		p.zone.clip_to(arena.points)
	players.append(p)
	return p

func add_bot(pos: Vector2, seed_value: int) -> Player:
	var p := add_player(pos)
	bots.append(Bot.new(p.id, seed_value))
	return p

# keeps at least `min_alive` bots in the match: dead ones are replaced by fresh start-disc bots through spawn_queue
func enable_bot_respawn(min_alive: int, seed_value: int) -> void:
	min_bots_alive = min_alive
	_respawn_rng.seed = seed_value

func _maintain_bots() -> void:
	if min_bots_alive <= 0 or arena == null or tick < go_tick or tick < _respawn_ready_tick:
		return
	var alive := 0
	for b in bots:
		if players[b.pid].alive:
			alive += 1
	if alive + spawn_queue.size() >= min_bots_alive:
		return
	_respawn_ready_tick = tick + C.BOT_RESPAWN_CHECK_TICKS
	var q = _free_spawn_point()
	if q != null:
		spawn_queue.append({"tick": tick + C.BOT_RESPAWN_DELAY_TICKS, "pos": q, "seed": _respawn_rng.randi(), "polys": []})

# an interior point away from every living player and pending spawn, and clear of every zone (null if none found this time)
func _free_spawn_point() -> Variant:
	var avoid: Array = []
	for p in players:
		if p.alive:
			avoid.append(p.pos)
	for e in spawn_queue:
		avoid.append(e.pos)
	for attempt in 8:
		var q := arena.random_interior(_respawn_rng, 4.0, avoid, 9.0)
		var free := true
		for p in players:
			if p.alive and _dist_to_zone(q, p.zone) < C.START_RADIUS + 1.0:
				free = false
				break
		if free:
			return q
	return null

# angle in world radians (y up); applied at the start of step number `at_tick`
func queue_input(pid: int, at_tick: int, angle: float, mult := 1.0) -> void:
	if not _pending.has(at_tick):
		_pending[at_tick] = []
	_pending[at_tick].append([pid, angle, mult])

func step() -> void:
	if match_over or awaiting_revive:
		return
	_maintain_bots()
	while not spawn_queue.is_empty() and spawn_queue[0].tick <= tick:
		var e: Dictionary = spawn_queue.pop_front()
		var sp := add_bot(e.pos, e.seed)
		if not e.polys.is_empty():
			sp.zone.polys = e.polys
		events.append({"tick": tick, "type": "spawn", "pid": sp.id})
	if tick >= go_tick:
		for b in bots:
			b.think(self)
	for inp in _pending.get(tick, []):
		var p := players[inp[0]]
		p.target = inp[1]
		p.turn_mult = inp[2]
		if not p.started:
			p.invuln_until = tick + ceili(C.INVULN_TIME * C.TICK_HZ)
		p.started = true
		input_log.append([tick, inp[0], inp[1], inp[2]])
	_pending.erase(tick)
	for p in players:
		Movement.step(p, arena)
		var before: Array = p.zone.polys
		var gain := Capture.step(p, arena)
		if gain > 0.0:
			events.append({"tick": tick, "type": "capture", "pid": p.id, "gain": gain, "added": _added_area(p, before) if p.id == human_id else []})
			Combat.after_capture(self, p, before)
	Combat.step(self)
	tick += 1
	_check_match_end()

func run(ticks: int) -> void:
	for i in ticks:
		step()

func state_hash() -> int:
	var s := "t%d" % tick
	for p in players:
		s += "|%d,%d,%d,%d" % [roundi(p.pos.x * 65536.0), roundi(p.pos.y * 65536.0), roundi(p.heading * 65536.0), int(p.alive)]
		s += ",%d" % roundi(p.zone.area() * 256.0)
	return s.hash()

# Rebuild a sim from a recorded input log (replay).
static func replay(log: Array, arena: Arena, start_positions: Array) -> Sim:
	var s := Sim.new()
	s.arena = arena
	for sp in start_positions:
		s.add_player(sp)
	for e in log:
		s.queue_input(e[1], e[0], e[2], e[3])
	return s

func percent(p: Player) -> float:
	var base := percent_base if percent_base > 0.0 else (arena.area() if arena != null else 0.0)
	var a := p.zone.area()
	return (a / base * 100.0 + C.PERCENT_OFFSET) if (base > 0.0 and a > 0.001) else 0.0      # the original adds a constant 0.5 % to any player holding land

func kill(victim: Player, killer_id: int, why := "trail") -> void:
	if not victim.alive:
		return
	victim.alive = false
	victim.killer = killer_id
	victim.trail = PackedVector2Array()
	var revivable := C.REVIVE_ENABLED and victim.id == human_id and victim.zone.area() > 0.0
	if killer_id >= 0:
		var k := players[killer_id]
		k.kills += 1
		k.speed += C.SPEED_PER_KILL
		if C.STEAL_ZONE_ON_KILL and k.alive and not revivable:
			k.zone.absorb(stolen_part(victim, k))
	if revivable:
		awaiting_revive = true            # land is kept for a possible revive
	else:
		victim.zone.polys = []
	events.append({"tick": tick, "type": "death", "pid": victim.id, "killer": killer_id, "why": why})

# Frida + Ghidra (D41): the victim zone is unioned into the killer's zone (ShouldTakeTerritory true for bot victims). A victim zone next to the
# killer (4.4 u away) was taken whole (+95 %); spawn-size zones far from the killer gave 40-72 % (mean ~0.5, cause not decoded).
# INFERRED: whole zone when the killer is within STEAL_NEAR_DIST of it, else the half facing the killer.
static func area_of(polys: Array) -> float:
	var z := Zone.new()
	z.polys = polys
	return z.area()

func stolen_part(victim: Player, killer: Player) -> Array:
	if _dist_to_zone(killer.pos, victim.zone) <= C.STEAL_NEAR_DIST:
		return victim.zone.polys
	var c := victim.zone.interior_point()
	var d := (killer.pos - c).normalized()
	if d == Vector2.ZERO:
		d = Vector2.RIGHT
	var n := Vector2(-d.y, d.x)
	var half := PackedVector2Array([c + n * 1000.0, c + n * 1000.0 + d * 1000.0, c - n * 1000.0 + d * 1000.0, c - n * 1000.0])
	var out: Array = []
	for p in victim.zone.polys:
		for r in Geometry2D.intersect_polygons(p, half):
			if not Geometry2D.is_polygon_clockwise(r):
				out.append(r)
	return out

static func _dist_to_zone(pt: Vector2, z: Zone) -> float:
	if z.contains(pt):
		return 0.0
	var best := INF
	for poly in z.polys:
		for i in poly.size():
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(pt, poly[i], poly[(i + 1) % poly.size()])
			best = minf(best, pt.distance_to(q))
	return best

# polygons of the newly captured land (current zone minus the previous zone): used for the capture animation
func _added_area(p: Player, before: Array) -> Array:
	var pieces: Array = p.zone.polys.duplicate()
	for old in before:
		var next: Array = []
		for pc in pieces:
			for r in Geometry2D.clip_polygons(pc, old):
				if not Geometry2D.is_polygon_clockwise(r):
					next.append(r)
		pieces = next
	return pieces

# revive: respawn inside the remaining zone keeping land, short invulnerability (user answer)
func accept_revive() -> void:
	if not awaiting_revive:
		return
	var p := players[human_id]
	p.alive = true
	p.killer = -1
	p.pos = p.zone.interior_point()
	p.prev_pos = p.pos
	p.trail = PackedVector2Array()
	p.was_inside = true
	p.invuln_until = tick + ceili(C.INVULN_TIME * C.TICK_HZ)
	awaiting_revive = false
	revives_used += 1
	events.append({"tick": tick, "type": "revive", "pid": human_id})

func decline_revive() -> void:
	if not awaiting_revive:
		return
	awaiting_revive = false
	match_over = true
	match_reason = "dead"

# share of the arena covered (0..1); the match ends at FULL_COVERAGE
func coverage(p: Player) -> float:
	return p.zone.area() / arena.area() if arena != null else 0.0

func _check_match_end() -> void:
	if match_over or awaiting_revive:
		return
	if not players[human_id].alive:
		match_over = true
		match_reason = "dead"
	elif arena != null and coverage(players[human_id]) >= C.FULL_COVERAGE:
		match_over = true
		match_reason = "complete"
	elif match_ticks > 0 and tick >= match_ticks:
		match_over = true
		match_reason = "time"

# S09: sorted by territory, descending. percent needs an arena.
func leaderboard() -> Array:
	var rows: Array = []
	for p in players:
		rows.append({"pid": p.id, "area": p.zone.area(), "percent": percent(p), "kills": p.kills, "alive": p.alive})
	rows.sort_custom(func(a, b):
		var ai := roundi(a.area * 1000.0)
		var bi := roundi(b.area * 1000.0)
		if ai != bi:
			return ai > bi
		if (a.pid == human_id) != (b.pid == human_id):
			return b.pid == human_id            # ties: the human ranks last (original: rank 18 of 19 at the start)
		return a.pid < b.pid)
	for i in rows.size():
		rows[i]["rank"] = i + 1
	return rows

func result() -> Dictionary:
	var lb := leaderboard()
	var me := players[human_id]
	var row: Dictionary = lb.filter(func(r): return r.pid == human_id)[0]
	return {"over": match_over, "reason": match_reason, "rank": row.rank, "percent": row.percent, "kills": me.kills, "killer": me.killer, "coverage": coverage(me) * 100.0, "tick": tick, "seconds": tick / float(C.TICK_HZ)}
