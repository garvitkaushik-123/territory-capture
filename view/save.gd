# Tiny persistent profile (clone replacement for the original's cloud profile): selected skin, country progress, stats.
class_name Save
extends RefCounted
static var path := "user://save.json"

static func defaults() -> Dictionary:
	return {"skin": "Donut", "country": "UnitedStatesOfAmerica", "countries": {}, "games": 0, "best": 0.0, "mute": false,
		"kills_total": 0, "revives": 0, "streak": 0, "last_day": "", "unlocked": [], "music_off": false, "vibration": true, "minimap_left": true}

static func read() -> Dictionary:
	var d := defaults()
	if FileAccess.file_exists(path):
		var j = JSON.parse_string(FileAccess.get_file_as_string(path))
		if j is Dictionary:
			d.merge(j, true)
	return d

static func write(d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))

# user rule: the share of the arena held when the match ended is added to that country's cumulative progress (100 clears it)
static func add_match(country: String, coverage_percent: float, kills := 0, revives := 0) -> Dictionary:
	var d := read()
	var c: Dictionary = d.countries
	c[country] = minf(100.0, float(c.get(country, 0.0)) + coverage_percent)
	d.countries = c
	d.games += 1
	d.best = maxf(d.best, coverage_percent)
	d.kills_total = int(d.kills_total) + kills
	d.revives = int(d.revives) + revives
	var today := Time.get_date_string_from_system()
	d.streak = streak_after(str(d.last_day), today, int(d.streak))
	d.last_day = today
	var unl: Array = d.unlocked
	unl.append_array(SkinLocks.newly_unlocked(d, Skins.list()))
	d.unlocked = unl
	write(d)
	return d

# consecutive-days counter: same day keeps it, the next day adds one, a gap restarts at 1
static func streak_after(last_day: String, today: String, streak: int) -> int:
	if last_day == "":
		return 1
	var dd := int((Time.get_unix_time_from_datetime_string(today + "T00:00:00") - Time.get_unix_time_from_datetime_string(last_day + "T00:00:00")) / 86400.0)
	if dd == 0:
		return maxi(streak, 1)
	return streak + 1 if dd == 1 else 1

static func progress(d: Dictionary, country: String) -> float:
	return float(d.countries.get(country, 0.0))

# stand-in for the original's rewarded-ad "+10%" button (no ad network in the clone): adds points to a country's progress
static func add_bonus(country: String, points: float) -> void:
	var d := read()
	var c: Dictionary = d.countries
	c[country] = minf(100.0, float(c.get(country, 0.0)) + points)
	d.countries = c
	write(d)
