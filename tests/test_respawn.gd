extends T
func _sim(bots: int, respawn: bool) -> Sim:
	var s := Sim.new()
	s.arena = Arena.load_country("Mexico")
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	s.add_player(s.arena.deepest_point())
	Population.setup(s, rng, 21, bots)
	if respawn:
		s.enable_bot_respawn(bots, 77)
	s.run(s.go_tick + 1)
	return s
func _alive_bots(s: Sim) -> int:
	var n := 0
	for b in s.bots:
		if s.players[b.pid].alive:
			n += 1
	return n
func test_match_starts_with_fewer_bots() -> void:
	ok(C.BOT_START_COUNT >= 4 and C.BOT_START_COUNT < 18, "fewer bots than the original 18 at the start")
	var s := _sim(C.BOT_START_COUNT, false)
	eq(s.bots.size(), C.BOT_START_COUNT, "the match starts with the configured number of bots")
	var big := 0
	for i in range(1, s.players.size()):
		if s.percent(s.players[i]) > 3.0:
			big += 1
	ok(big <= C.BOT_START_COUNT / 3, "a small match has few pre-grown veteran zones (%d)" % big)
func test_dead_bots_are_replaced_when_respawn_is_on() -> void:
	var s := _sim(8, true)
	for i in range(1, 6):
		s.kill(s.players[i], -1)
	eq(_alive_bots(s), 3, "five bots were just killed")
	s.run(400)
	ok(_alive_bots(s) >= 6, "replacements keep the match busy (%d alive)" % _alive_bots(s))
	ok(s.bots.size() >= 13, "five replacement bots were created (%d bots in total)" % s.bots.size())
func test_nothing_respawns_by_default() -> void:
	var s := _sim(8, false)
	for i in range(1, 4):
		s.kill(s.players[i], -1)
	s.run(300)
	eq(s.bots.size(), 8, "no replacement bots unless enabled")
func test_respawn_is_deterministic() -> void:
	var a := _sim(8, true)
	var b := _sim(8, true)
	for i in range(1, 6):
		a.kill(a.players[i], -1)
		b.kill(b.players[i], -1)
	a.run(300)
	b.run(300)
	eq(a.state_hash(), b.state_hash(), "same seed, same match with respawns")
