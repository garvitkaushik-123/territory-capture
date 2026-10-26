# Match population: the original has 19 players (the human + 18 bots); the game starts with C.BOT_START_COUNT bots and Sim.enable_bot_respawn keeps them topped up. 3-5 "veteran" bots appear at once holding 4.5-22 % of the arena,
# the others pop in 2 ticks (~0.07 s) apart on a 1-disc zone, then every bot starts at go_tick. Spawn points are spread over the arena
# with >= 9 u between discs (Frida: closest spawn pairs 8.4-10 u). Bots exist only through sim.spawn_queue, so the sim stays replayable.
class_name Population
extends RefCounted
const FULL_MATCH_BOTS := 18

static func setup(sim: Sim, rng: RandomNumberGenerator, seed_value: int, bot_count: int) -> void:
	var human: Player = sim.players[0]
	var used: Array = [human.pos]
	var taken: Array = human.zone.polys.duplicate()
	var vets := 3 + rng.randi() % 3
	if bot_count < FULL_MATCH_BOTS:
		vets = mini(vets, bot_count / 3)         # a small match has fewer pre-grown zones too
	var area := sim.arena.area()
	for i in bot_count:
		var q := sim.arena.random_interior(rng, 4.0, used, 9.0)
		if q == Vector2.ZERO:
			q = sim.arena.random_interior(rng, 3.0, used, 6.0)
		used.append(q)
		var polys: Array = []
		if i < vets:
			polys = Veteran.zone(sim.arena, rng, q, rng.randf_range(4.5, 22.0) / 100.0 * area, taken)
			taken.append_array(polys)
		else:
			taken.append(Zone.disc(q, C.START_RADIUS, C.START_POINTS).polys[0])
		sim.spawn_queue.append({"tick": 0 if i < vets else 3 + (i - vets) * 2, "pos": q, "seed": seed_value + 1 + i, "polys": polys})
	sim.go_tick = 3 + (bot_count - vets) * 2 + 6
