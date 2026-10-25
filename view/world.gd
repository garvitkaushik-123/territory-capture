# World model: all 139 country levels (outlines and map layout extracted from the original world scene by tools/make_world.py).
# Rules (user answers): cumulative progress per country, 100 % clears it, clearing unlocks its neighbours, the start country is open.
class_name World
extends RefCounted
static var _all := {}
static var _order: Array = []
static var start := ""

static func load_all() -> void:
	if not _all.is_empty():
		return
	var c = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	start = c.start
	_order = c.countries
	for id in _order:
		_all[id] = JSON.parse_string(FileAccess.get_file_as_string("res://data/countries/%s.json" % id))

static func ids() -> Array:
	load_all()
	return _order

static func country(id: String) -> Dictionary:
	load_all()
	return _all[id]

static func is_cleared(d: Dictionary, id: String) -> bool:
	return Save.progress(d, id) >= 100.0 - 1e-6

# Continents (INFERRED from the map pin: x ~ 4.66 * longitude - 41, y ~ 6 * (latitude - 41)). The original shows "Unlock SOUTH AMERICA 1/8"
# on its world map: the next continent opens after 8 countries of the current one are cleared; the order after South America is a guess.
const CONTINENTS := ["North America", "South America", "Europe", "Africa", "Asia", "Oceania"]
const CONTINENT_NEED := 8
static var _cont := {}

static func continent_of(id: String) -> String:
	if _cont.has(id):
		return _cont[id]
	var p: Array = country(id).map_pin
	var x: float = p[0]
	var y: float = p[1]
	var c := "Asia"
	if x < -150.0:
		c = "North America" if (y > -188.0 or y > 250.0) else "South America"
	elif x > 400.0 and y < -250.0:
		c = "Oceania"
	elif x >= -130.0 and x <= 215.0 and y < -35.0 and (x < 125.0 or y < -170.0):
		c = "Africa"
	elif x >= -150.0 and x <= 140.0 and y >= -35.0:
		c = "Europe"
	_cont[id] = c
	return c

static func continent_total(cont: String) -> int:
	load_all()
	var n := 0
	for id in _order:
		if continent_of(id) == cont:
			n += 1
	return n

static func cleared_in(d: Dictionary, cont: String) -> int:
	var n := 0
	for id in ids():
		if continent_of(id) == cont and is_cleared(d, id):
			n += 1
	return n

static func continent_need(cont: String) -> int:
	return mini(CONTINENT_NEED, continent_total(cont))

static func continent_unlocked(d: Dictionary, cont: String) -> bool:
	var i := CONTINENTS.find(cont)
	for k in range(1, i + 1):
		var prev: String = CONTINENTS[k - 1]
		if cleared_in(d, prev) < continent_need(prev):
			return false
	return true

# the next continent to unlock and the progress towards it ({} when everything is open)
static func next_continent(d: Dictionary) -> Dictionary:
	for k in range(1, CONTINENTS.size()):
		if not continent_unlocked(d, CONTINENTS[k]):
			var prev: String = CONTINENTS[k - 1]
			return {"name": CONTINENTS[k], "cleared": cleared_in(d, prev), "need": continent_need(prev)}
	return {}

static func is_unlocked(d: Dictionary, id: String) -> bool:
	load_all()
	if id == start:
		return true
	if not continent_unlocked(d, continent_of(id)):
		return false
	for n in country(id).neighbors:
		if is_cleared(d, n):
			return true
	return false

# countries the player may start now: unlocked and not cleared yet
static func playable(d: Dictionary) -> Array:
	return ids().filter(func(id): return is_unlocked(d, id) and not is_cleared(d, id))

# country to play when the menu's Play is pressed: the selected one if still playable, else the first playable
static func current(d: Dictionary) -> String:
	var p := playable(d)
	if p.is_empty():
		return d.country
	return d.country if d.country in p else p[0]
