# Dev tool (not a test): godot --headless --path clone -s tests/tool_bot_trace.gd -- OUT.jsonl TICKS SEED [COUNTRY]
# Writes Frida-style rows (t:'u', gt, id, ai, pos, pct, trailN) for every bot and die events, so tools/bot_stats.py can compare the clone with the original.
extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var out := FileAccess.open(a[0], FileAccess.WRITE)
	var ticks := int(a[1])
	var seed_value := int(a[2])
	var s := Sim.new()
	s.arena = Arena.load_country(a[3] if a.size() > 3 else "Mexico")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	s.add_player(s.arena.random_interior(rng, 6.0, [], 0.0))
	Population.setup(s, rng, seed_value, 18)
	s.players[0].invuln_until = 1 << 30   # the idle human stays out of the statistics and cannot end the match
	var seen := 0
	for t in ticks:
		s.step()
		if s.match_over or s.awaiting_revive or not s.players[0].alive:
			# the idle human is only a placeholder: bring it back so the bots keep playing
			s.match_over = false
			s.match_reason = ""
			s.awaiting_revive = false
			s.players[0].alive = true
			s.players[0].zone = Zone.disc(s.players[0].pos, C.START_RADIUS, C.START_POINTS)
		var gt := t / 30.0
		for p in s.players:
			if p.id == 0 or not p.alive:
				continue
			out.store_line(JSON.stringify({"t": "u", "gt": gt, "id": p.id, "ai": 1, "pos": [p.pos.x, p.pos.y], "pct": s.percent(p), "trailN": p.trail.size()}))
		while seen < s.events.size():
			var e: Dictionary = s.events[seen]
			seen += 1
			if e.type == "death" and e.killer >= 0 and e.pid != 0:
				out.store_line(JSON.stringify({"t": "die", "gt": gt, "reason": 3, "why": e.get("why", ""), "this": {"id": e.pid}, "killer": {"id": e.killer}}))
	out.close()
	quit()
