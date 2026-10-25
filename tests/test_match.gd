extends T
func test_match_ends_when_human_dies_and_declines_revive() -> void:
	var s := Sim.new()
	s.add_player(Vector2(0, 0))
	s.add_player(Vector2(5, 12))
	s.queue_input(0, 0, 0.0)
	s.queue_input(1, 0, -PI / 2)
	s.run(200)
	ok(s.awaiting_revive and not s.match_over, "revive offered first")
	s.decline_revive()
	ok(s.match_over, "over")
	eq(s.match_reason, "dead", "reason")
	var t := s.tick
	s.run(10)
	eq(s.tick, t, "sim frozen after match end")
	eq(s.result().killer, 1, "result names killer")
func test_human_without_land_cannot_revive() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.add_player(Vector2(20, 0))
	s.players[0].zone.polys = []
	s.kill(s.players[0], 1)
	s.step()
	ok(s.match_over and not s.awaiting_revive, "no land, no revive: match over")
func test_no_time_limit_by_default() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.run(3000)
	ok(not s.match_over, "100 s later still running (original has no timer)")
func test_match_ends_when_country_fully_covered() -> void:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	s.add_player(Vector2.ZERO)
	s.add_player(Vector2(20, 0))
	s.step()
	ok(not s.match_over, "not yet")
	s.players[0].zone.polys = [s.arena.points.duplicate()]
	s.step()
	ok(s.match_over and s.match_reason == "complete", "full coverage ends the match")
	near(s.result().coverage, 100.0, 0.1, "coverage reported")
func test_match_ends_on_time() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.match_ticks = 90
	s.run(200)
	ok(s.match_over and s.match_reason == "time", "time limit")
	eq(s.tick, 90, "stopped at limit")
func test_bot_death_does_not_end_match() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	var b := s.add_player(Vector2(20, 0))
	s.kill(b, 0)
	s.run(10)
	ok(not s.match_over, "human alive: match continues")
	eq(s.players[0].kills, 1, "human got the kill")
func test_leaderboard_sorted_and_result() -> void:
	var s := Sim.new()
	s.arena = Arena.load_named("circle_128")
	s.add_player(Vector2.ZERO)                 # id 0 human
	s.add_player(Vector2(15, 0))
	s.add_player(Vector2(-15, 0))
	s.players[1].zone.absorb(Zone.disc(Vector2(15, 4), 3.0, 50).polys)   # bigger zone
	s.players[2].zone.polys = []                                          # smallest
	var lb := s.leaderboard()
	eq(lb[0].pid, 1, "largest first")
	eq(lb[1].pid, 0, "human second")
	eq(lb[2].pid, 2, "empty last")
	eq(lb[1].rank, 2, "rank field")
	near(lb[1].percent, 28.2 / 2826.0 * 100.0 + C.PERCENT_OFFSET, 0.02, "percent label")
	var r := s.result()
	eq(r.rank, 2, "result rank of human")
func test_leaderboard_tie_breaks_by_id() -> void:
	var s := Sim.new()
	s.add_player(Vector2.ZERO)
	s.add_player(Vector2(20, 0))
	var lb := s.leaderboard()
	eq(lb[0].pid, 1, "equal areas: the human (id 0) ranks last")
