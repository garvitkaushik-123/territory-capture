extends T
func _fresh() -> Dictionary:
	return Save.defaults()
func test_country_arenas_are_equal_area_and_fit_the_start_disc() -> void:
	for id in World.ids():
		var a := Arena.load_country(id)
		ok(a.area() > 13900.0 and a.area() < 21100.0, id + " arena area %.0f in the clamp 14-21k" % a.area())
		var sp := a.deepest_point()
		ok(a.contains(sp), id + " spawn inside")
		ok(a.dist_to_boundary(sp) >= C.START_RADIUS - 0.5, "%s start disc fits (wall %.2f u away)" % [id, a.dist_to_boundary(sp)])
func test_random_interior_respects_margin_and_separation() -> void:
	var a := Arena.load_country("UnitedStatesofAmerica")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var used: Array = [a.deepest_point()]
	for i in 3:
		var q := a.random_interior(rng, 4.0, used, 15.0)
		ok(a.contains(q) and a.dist_to_boundary(q) >= 3.99, "inside with margin")
		for u in used:
			ok(q.distance_to(u) >= 14.99, "separated")
		used.append(q)
func test_start_country_is_open_and_neighbours_unlock_on_clear() -> void:
	var d := _fresh()
	ok(World.is_unlocked(d, World.start), "start country open")
	var nbs: Array = World.country(World.start).neighbors
	eq(nbs.size(), 3, "USA pins three neighbours like the original (Canada, Cuba, Mexico): %s" % str(nbs))
	for n in nbs:
		ok(not World.is_unlocked(d, n), n + " locked at first")
	d.countries[World.start] = 100.0
	ok(World.is_cleared(d, World.start), "cleared at 100 %")
	for n in nbs:
		ok(World.is_unlocked(d, n), n + " unlocked after clearing the start country")
	ok(not World.is_unlocked(d, "Australia"), "far country still locked")
	ok(not (World.start in World.playable(d)), "cleared country is no longer playable")
func test_neighbour_links_are_symmetric_and_graph_is_connected() -> void:
	for id in World.ids():
		ok(World.country(id).neighbors.size() >= 1, id + " has a link")
		for n in World.country(id).neighbors:
			ok(id in World.country(n).neighbors, "%s <-> %s" % [id, n])
	var seen := {World.start: true}
	var q: Array = [World.start]
	while not q.is_empty():
		var c: String = q.pop_back()
		for n in World.country(c).neighbors:
			if not seen.has(n):
				seen[n] = true
				q.append(n)
	eq(seen.size(), World.ids().size(), "every country is reachable from the start")
func test_current_country_logic() -> void:
	var d := _fresh()
	eq(World.current(d), World.start, "default is the start country")
	d.countries[World.start] = 100.0
	var cur := World.current(d)
	ok(cur != World.start and World.is_unlocked(d, cur), "after clearing, the first playable neighbour")
	d.country = "Mexico"
	eq(World.current(d), "Mexico", "selected playable country is kept")
func test_original_layout_geography() -> void:
	# positions come from the original world scene: Canada is north of the USA, Mexico south, Australia far south-east
	var usa: Array = World.country(World.start).map_pin
	ok(World.country("Canada").map_pin[1] > usa[1], "Canada north of the USA")
	ok(World.country("Mexico").map_pin[1] < usa[1], "Mexico south of the USA")
	ok(World.country("Australia").map_pin[0] > usa[0] + 200.0, "Australia far east")
	ok(World.ids().size() >= 139, "all extracted countries present (%d)" % World.ids().size())
func test_map_hit_testing() -> void:
	var m := WorldMap.new()
	m.data = _fresh()
	m.size = Vector2(1080, 2424)
	m._focus(World.start)
	eq(m.country_at(m._pin_pos(World.start)), World.start, "pin centre hits the start country")
	eq(m.country_at(m.to_screen(Vector2(-3000, 0))), "", "far off the map hits nothing")
	m.free()
func test_continents_and_gate() -> void:
	var want := {"UnitedStatesofAmerica": "North America", "Canada": "North America", "Mexico": "North America", "Panama": "North America", "Cuba": "North America", "Greenland": "North America",
		"Brazil": "South America", "Colombia": "South America", "Argentina": "South America", "France": "Europe", "Germany": "Europe", "Iceland": "Europe",
		"Egypt": "Africa", "Nigeria": "Africa", "SouthAfrica": "Africa", "Mongolia": "Asia", "Indonesia": "Asia", "Japan": "Asia", "Russia": "Asia", "SaudiArabia": "Asia", "Kazakhstan": "Asia",
		"Australia": "Oceania", "NewZealand": "Oceania"}
	for k in want:
		eq(World.continent_of(k), want[k], k + " continent")
	var d := Save.defaults()
	ok(World.continent_unlocked(d, "North America"), "start continent open")
	ok(not World.continent_unlocked(d, "South America"), "South America locked at first")
	var nx := World.next_continent(d)
	eq([nx.name, nx.cleared, nx.need], ["South America", 0, 8], "panel starts at 0/8")
	var na: Array = World.ids().filter(func(i): return World.continent_of(i) == "North America")
	ok(na.size() >= 8, "enough North American countries: %d" % na.size())
	for i in 8:
		d.countries[na[i]] = 100.0
	ok(World.continent_unlocked(d, "South America"), "8 cleared opens South America")
	eq(World.next_continent(d).name, "Europe", "next after South America")
	ok(not World.is_unlocked(d, "Brazil") or World.is_unlocked(d, "Brazil"), "gate does not crash")
func test_arena_area_matches_the_measured_countries() -> void:
	near(Arena.load_country("Mexico").area(), 15447.0, 30.0, "Mexico: Frida fit pct = 0.5 + 100 * area / 15447")
	near(Arena.load_country("UnitedStatesofAmerica").area(), 17700.0, 700.0, "USA: start label 0.66 % => about 17,700")

func test_smoothed_arenas_keep_area_and_shape() -> void:
	for id in ["Mexico", "Albania", "Brazil", "Alaska", "UnitedStatesofAmerica"]:
		var raw := Arena.load_country(id, 0.0)
		var sm := Arena.load_country(id)
		near(sm.area(), raw.area(), 0.01 * raw.area(), "%s: smoothing keeps the area" % id)
		ok(sm.points.size() >= 3 and sm.points.size() < 4000, "%s: vertex count stays bounded (%d)" % [id, sm.points.size()])
		ok(Geometry2D.triangulate_polygon(sm.points).size() >= 3, "%s: smoothed arena triangulates (simple polygon)" % id)
		var inside := 0
		for p in raw.points:
			if sm.contains(p) or sm.dist_to_boundary(p) < 2.0 * C.ARENA_CORNER_RADIUS:
				inside += 1
		ok(inside == raw.points.size(), "%s: every original vertex lies within two radii of the smoothed arena" % id)
		eq(Arena.load_country(id).points, sm.points, "%s: smoothing is deterministic" % id)
func test_smoothing_rounds_a_square() -> void:
	var sq := PackedVector2Array([Vector2(0, 0), Vector2(20, 0), Vector2(20, 20), Vector2(0, 20)])
	var sm := Arena.smoothed(sq, 3.0)
	near(Arena._polygon_area(sm), 400.0, 0.5, "square keeps its area")
	ok(not sm.has(Vector2(0, 0)), "the sharp corner is gone")
	ok(sm.size() > 8, "corners became arcs")
func test_smoothing_keeps_thin_shapes() -> void:
	var sliver := PackedVector2Array([Vector2(0, 0), Vector2(40, 0), Vector2(40, 1), Vector2(0, 1)])
	var sm := Arena.smoothed(sliver, 3.0)
	near(Arena._polygon_area(sm), 40.0, 0.01, "a thin polygon keeps its area")
	var hi := sm[0]
	for p in sm:
		hi = hi.max(p)
	ok(hi.x > 38.0, "a thin polygon keeps its length (nothing deleted)")

func test_closing_rounds_a_concave_corner_and_keeps_thin_strips() -> void:
	var l_shape := PackedVector2Array([Vector2(0, 0), Vector2(10, 0), Vector2(10, 4), Vector2(4, 4), Vector2(4, 10), Vector2(0, 10)])
	var r := Rounding.close_corners(l_shape, 1.0)
	eq(r.size(), 1, "an L shape stays one polygon")
	var raw_area := Arena._polygon_area(l_shape)
	var gained: float = Arena._polygon_area(r[0]) - raw_area
	ok(gained > 0.05 and gained < 0.3, "the concave corner fills by about r^2 * (1 - pi/4) = 0.21 (got %f)" % gained)
	ok(not Geometry2D.is_point_in_polygon(Vector2(4.1, 4.1), l_shape), "sanity: the notch is empty before")
	ok(Geometry2D.is_point_in_polygon(Vector2(4.1, 4.1), r[0]), "the notch is rounded off after")
	ok(Geometry2D.is_point_in_polygon(Vector2(8, 2), r[0]) and Geometry2D.is_point_in_polygon(Vector2(2, 8), r[0]), "the arms are kept")
	var strip := PackedVector2Array([Vector2(0, 0), Vector2(12, 0), Vector2(12, 0.9), Vector2(0, 0.9)])
	var rs := Rounding.close_corners(strip, 0.5)
	eq(rs.size(), 1, "a thin strip survives")
	near(Arena._polygon_area(rs[0]), 10.8, 0.1, "a thin strip keeps its area")
	eq(Rounding.close_corners(l_shape, 1.0), r, "closing is deterministic")
	eq(Rounding.close_corners(l_shape, 0.0), [l_shape], "radius 0 is a no-op")

func test_near_dist_matches_the_exact_distance_up_to_the_cap() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for id in ["Mexico", "Albania", "Brazil", "Alaska"]:
		var a := Arena.load_country(id)
		var lo := a.points[0]
		var hi := a.points[0]
		for p in a.points:
			lo = lo.min(p)
			hi = hi.max(p)
		var bad := 0
		for i in 400:
			var q := Vector2(rng.randf_range(lo.x - 6.0, hi.x + 6.0), rng.randf_range(lo.y - 6.0, hi.y + 6.0))
			if absf(a.near_dist(q) - minf(a.dist_to_boundary(q), Arena.NEAR_CAP)) > 1e-4:
				bad += 1
		eq(bad, 0, "%s: near_dist == min(dist_to_boundary, cap) at 400 random points" % id)


func test_near_closest_point_matches_the_full_scan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for id in ["Mexico", "Albania", "Russia", "Alaska"]:
		var a := Arena.load_country(id)
		var bad := 0
		for i in 300:
			var q := a.points[rng.randi() % a.points.size()] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 6.0)
			if a.near_closest_point(q).distance_to(a.closest_point(q)) > 1e-4:
				bad += 1
		eq(bad, 0, "%s: near_closest_point == closest_point at 300 points around the outline" % id)
