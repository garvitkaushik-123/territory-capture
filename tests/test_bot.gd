extends T
const SPOTS := [Vector2.ZERO, Vector2(-14, 10), Vector2(15, -9), Vector2(2, 20), Vector2(-10, -18)]

func _arena_sim(n_bots: int, seed_base := 100) -> Sim:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	s.add_player(SPOTS[0])                           # idle human (never started)
	for i in n_bots:
		s.add_bot(SPOTS[i + 1], seed_base + i)
	return s

func test_bot_leaves_expands_and_stays_inside() -> void:
	var s := _arena_sim(1)
	var bot := s.players[1]
	var start := bot.zone.area()
	var best := start
	for i in 900:                                    # 30 s
		s.step()
		ok(s.arena.contains(bot.pos), "bot inside arena at tick %d" % i)
		best = maxf(best, bot.zone.area())
	ok(bot.alive, "lone bot survives 30 s")
	ok(best > start * 1.5, "bot expanded its zone: %.1f -> %.1f" % [start, best])

func test_bots_are_deterministic_per_seed() -> void:
	var a := _arena_sim(3)
	var b := _arena_sim(3)
	var c := _arena_sim(3, 777)
	a.run(300)
	b.run(300)
	c.run(300)
	eq(a.state_hash(), b.state_hash(), "same seed => same state")
	ok(a.state_hash() != c.state_hash(), "different seed => different state")

func test_replay_reproduces_bots_without_ai() -> void:
	var a := _arena_sim(3)
	a.run(400)
	var starts: Array = []
	for p in a.players:
		starts.append(SPOTS[p.id])
	var r := Sim.replay(a.input_log, a.arena, starts)
	r.run(400)
	eq(r.state_hash(), a.state_hash(), "replay from input log == live bot run")

func test_is_safe_vs_own_trail_and_wall() -> void:
	var s := _arena_sim(1)
	var p := s.players[1]
	var bot: Bot = s.bots[0]
	p.pos = Vector2(6, 0)
	var tr := PackedVector2Array()
	for y in range(-14, 15, 2):          # 15 points; the newest 6 are ignored, y up to ~0 remains
		tr.append(Vector2(10, y))
	p.trail = tr
	ok(not bot.is_safe(s, p, 0.0), "heading into own trail wall is unsafe")
	ok(bot.is_safe(s, p, PI), "heading away is safe")
	p.trail = PackedVector2Array()
	p.pos = Vector2(28, 0)
	ok(not bot.is_safe(s, p, 0.0), "heading into the arena wall is unsafe")
	ok(bot.is_safe(s, p, PI), "heading inward is safe")

func test_steer_avoids_unsafe_heading() -> void:
	var s := _arena_sim(1)
	var p := s.players[1]
	var bot: Bot = s.bots[0]
	p.pos = Vector2(27.5, 0)
	var a := bot._steer(s, p, 0.0)
	ok(bot.is_safe(s, p, a) and absf(a) > 0.5, "turned away from the wall (%.2f rad)" % a)

func test_other_trails_block_wanderers_but_not_chasers() -> void:
	var s := _arena_sim(1)
	var p := s.players[1]
	var bot: Bot = s.bots[0]
	p.pos = Vector2(6, 0)
	s.players[0].trail = PackedVector2Array([Vector2(10, -10), Vector2(10, 0), Vector2(10, 10)])
	bot.chasing = true
	ok(bot.is_safe(s, p, 0.0), "a chasing bot may touch an enemy trail (it kills the owner)")
	bot.chasing = false
	p.pos = Vector2(8.0, 0)
	ok(not bot.is_safe(s, p, 0.0), "a wandering bot steers around an enemy trail")

func test_pick_chase_finds_nearby_enemy_trail() -> void:
	var s := _arena_sim(1)
	var p := s.players[1]
	var bot: Bot = s.bots[0]
	p.pos = Vector2(0, 0)
	ok(bot.pick_chase(s, p) == null, "no trail, no target")
	s.players[0].trail = PackedVector2Array([Vector2(8, 0), Vector2(8, 1), Vector2(8, 2)])
	var t = bot.pick_chase(s, p)
	ok(t != null and t.distance_to(Vector2(8, 0)) < 0.01, "nearest trail point chosen")
	s.players[0].trail = PackedVector2Array([Vector2(40, 0), Vector2(40, 1)])
	ok(bot.pick_chase(s, p) == null, "out of range ignored")

func test_full_match_runs_and_bots_score() -> void:
	var s := _arena_sim(3)
	var t0 := Time.get_ticks_msec()
	s.run(1200)                                      # 40 s
	var ms := Time.get_ticks_msec() - t0
	ok(ms < 20000, "1200 ticks with 3 bots in %d ms" % ms)
	var grew := 0
	for i in range(1, 4):
		if s.players[i].zone.area() > 28.5 * 1.3 or not s.players[i].alive:
			grew += 1
	ok(grew >= 2, "at least two bots expanded or fought (%d)" % grew)
	eq(s.leaderboard().size(), 4, "leaderboard rows")
