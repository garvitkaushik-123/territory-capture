extends T
func _sim(seed_value: int) -> Sim:
	var s := Sim.new()
	s.arena = Arena.load_country("Mexico")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	s.add_player(s.arena.deepest_point())
	Population.setup(s, rng, seed_value, 18)
	return s
func test_population_and_staggered_spawn() -> void:
	var s := _sim(5)
	s.run(1)
	ok(s.players.size() >= 4 and s.players.size() <= 6, "veterans appear first: %d players after tick 0" % s.players.size())
	s.run(60)
	eq(s.players.size(), 19, "19 players after the stagger (1 human + 18 bots)")
	eq(s.bots.size(), 18, "18 bots")
func test_veterans_hold_bigger_zones_and_fresh_bots_one_disc() -> void:
	var s := _sim(9)
	s.run(60)
	var big := 0
	for i in range(1, s.players.size()):
		var pc := s.percent(s.players[i])
		if pc > 3.0:
			big += 1
	ok(big >= 3 and big <= 5, "3-5 veterans above 3 %%: %d" % big)
	var fresh := s.players.filter(func(p): return p.id > 0 and s.percent(p) < 1.0)
	ok(fresh.size() >= 13, "the rest hold a start disc: %d" % fresh.size())
	for p in fresh:
		near(s.percent(p), 0.66, 0.2, "fresh bot start disc ~0.66 %")
func test_spawn_spacing_and_no_overlap() -> void:
	var s := _sim(3)
	s.run(s.go_tick - 1)          # before the bots start moving
	for i in s.players.size():
		for j in range(i + 1, s.players.size()):
			ok(s.players[i].pos.distance_to(s.players[j].pos) >= 5.0, "spawn points apart %d-%d" % [i, j])
func test_bots_wait_for_go_and_run_fast_enough() -> void:
	var s := _sim(11)
	s.run(s.go_tick - 1)
	for i in range(1, s.players.size()):
		ok(not s.players[i].started, "bot %d has not started before go" % i)
	var t0 := Time.get_ticks_msec()
	s.run(300)
	var ms := (Time.get_ticks_msec() - t0) / 300.0
	print("  perf: %.2f ms per tick with %d players" % [ms, s.players.size()])
	ok(ms < 25.0, "19-player tick under 25 ms on the host (%.2f)" % ms)
func test_human_ranks_last_on_equal_area() -> void:
	var s := _sim(7)
	s.run(60)
	var lb := s.leaderboard()
	var me: Dictionary = lb.filter(func(r): return r.pid == 0)[0]
	for r in lb:
		if r.pid != 0 and roundi(r.area * 1000.0) == roundi(me.area * 1000.0):
			ok(r.rank < me.rank, "bot %d with the same area ranks above the human" % r.pid)
