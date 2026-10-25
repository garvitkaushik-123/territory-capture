extends T
func test_start_disc() -> void:
	var z := Zone.disc(Vector2.ZERO, C.START_RADIUS, C.START_POINTS)
	near(z.area(), 28.27, 0.15, "50-gon of r=3 ~ pi*9")
	ok(z.contains(Vector2(2.9, 0)) and not z.contains(Vector2(3.2, 0)), "contains at radius 3")
func test_union_overlapping() -> void:
	var a := Zone.disc(Vector2.ZERO, 3.0, 50)
	var b := Zone.disc(Vector2(4, 0), 3.0, 50)
	var single := a.area()
	a.absorb(b.polys)
	ok(a.area() > single * 1.5 and a.area() < single * 2.0, "overlap merges: %.1f" % a.area())
	eq(a.polys.size(), 1, "one merged outer polygon")
func test_union_disjoint_keeps_both() -> void:
	var a := Zone.disc(Vector2.ZERO, 3.0, 50)
	var b := Zone.disc(Vector2(20, 0), 3.0, 50)
	var s := a.area() + b.area()
	a.absorb(b.polys)
	near(a.area(), s, 0.01, "disjoint areas add")
	eq(a.polys.size(), 2, "two outers")
func test_clip_to_arena() -> void:
	var ar := Arena.load_named("circle_128")
	var z := Zone.disc(Vector2(29, 0), 3.0, 50)
	z.clip_to(ar.points)
	ok(z.area() < 28.0 and z.area() > 10.0, "disc at the wall is clipped: %.1f" % z.area())
	for p in z.polys:
		for pt in p:
			ok(pt.length() <= 30.02, "clipped point inside")
