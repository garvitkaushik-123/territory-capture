# Skin unlock slots of the original's Classic grid (data/skin_locks.json, transcribed from golden captures): 4 free skins, 22 challenge cards
# and 42 plain "Locked" cards. Which skin sits behind a locked card is not recoverable (silhouettes only), so the remaining skins fill the
# slots in the clone's alphabetical order (INFERRED).
class_name SkinLocks
extends RefCounted
static var _slots: Array = []

static func slots() -> Array:
	if _slots.is_empty():
		_slots = JSON.parse_string(FileAccess.get_file_as_string("res://data/skin_locks.json"))
	return _slots

# skins in grid order: free skins first, then the rest in list order
static func ordered(all_skins: Array) -> Array:
	var free: Array = []
	for s in slots():
		if s.type == "free":
			free.append(s.skin)
	var out: Array = []
	for n in free:
		for sk in all_skins:
			if sk.name == n:
				out.append(sk)
	for sk in all_skins:
		if not free.has(sk.name):
			out.append(sk)
	return out

static func slot_index(name: String, all_skins: Array) -> int:
	var o := ordered(all_skins)
	for i in o.size():
		if o[i].name == name:
			return i
	return -1

static func metric_value(d: Dictionary, metric: String) -> int:
	match metric:
		"games":
			return int(d.games)
		"kills":
			return int(d.get("kills_total", 0))
		"days":
			return int(d.get("streak", 0))
		"revives":
			return int(d.get("revives", 0))
		"countries":
			var n := 0
			for k in d.countries:
				if float(d.countries[k]) >= 100.0:
					n += 1
			return n
	return 0            # chests, orbs, powerups: no such mechanics in the clone

# {unlocked, type, text, cur, target}
static func status(d: Dictionary, name: String, all_skins: Array) -> Dictionary:
	var i := slot_index(name, all_skins)
	var s: Dictionary = slots()[i]
	if s.type == "free" or d.get("unlocked", []).has(name):
		return {"unlocked": true, "type": s.type}
	if s.type == "challenge":
		var cur := mini(metric_value(d, s.metric), int(s.target))
		return {"unlocked": cur >= int(s.target), "type": "challenge", "text": s.text, "cur": cur, "target": int(s.target)}
	return {"unlocked": false, "type": "locked"}

static func unlocked_count(d: Dictionary, all_skins: Array) -> int:
	var n := 0
	for sk in all_skins:
		if status(d, sk.name, all_skins).unlocked:
			n += 1
	return n

# names of skins whose challenge is met but not yet recorded in d.unlocked
static func newly_unlocked(d: Dictionary, all_skins: Array) -> Array:
	var out: Array = []
	for sk in all_skins:
		var st := status(d, sk.name, all_skins)
		if st.unlocked and st.type == "challenge" and not d.get("unlocked", []).has(sk.name):
			out.append(sk.name)
	return out
