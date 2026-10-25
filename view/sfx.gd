# Sound effects and music from the original's extracted audio (assets/audio/*.ogg). Static helper; players live under the scene root.
class_name Sfx
extends RefCounted
static var muted := false          # sound effects off
static var music_off := false     # music off (settings: SOUND and MUSIC are separate)
static var _music: AudioStreamPlayer
static var _music_name := ""
static var _loops := {}

static func path(name: String) -> String:
	return "res://assets/audio/%s.ogg" % name

static func exists(name: String) -> bool:
	return ResourceLoader.exists(path(name))

static func _root() -> Node:
	var ml := Engine.get_main_loop()
	return (ml as SceneTree).root if ml is SceneTree else null

static func play(name: String, volume_db := 0.0) -> void:
	var r := _root()
	if muted or r == null or not exists(name):
		return
	var p := AudioStreamPlayer.new()
	p.stream = load(path(name))
	p.volume_db = volume_db
	p.autoplay = true
	r.add_child.call_deferred(p)
	p.finished.connect(p.queue_free)

# looping music (ogg loop flag set at load); switching track replaces the old one
static func music(name: String, volume_db := -8.0) -> void:
	var r := _root()
	if r == null or not exists(name):
		return
	if _music != null and is_instance_valid(_music) and _music_name == name:
		_music.volume_db = -80.0 if music_off else volume_db
		return
	if _music != null and is_instance_valid(_music):
		_music.queue_free()
	_music = AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load(path(name))
	s.loop = true
	_music.stream = s
	_music.volume_db = -80.0 if music_off else volume_db
	_music.autoplay = true            # root may be busy in the caller's _ready: add deferred, play on enter
	r.add_child.call_deferred(_music)
	_music_name = name

static func loop_start(name: String, volume_db := -4.0) -> void:
	var r := _root()
	if muted or r == null or not exists(name) or (_loops.has(name) and is_instance_valid(_loops[name])):
		return
	var p := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load(path(name))
	s.loop = true
	p.stream = s
	p.volume_db = volume_db
	p.autoplay = true
	r.add_child.call_deferred(p)
	_loops[name] = p

static func loop_stop(name: String) -> void:
	if _loops.has(name) and is_instance_valid(_loops[name]):
		_loops[name].queue_free()
	_loops.erase(name)

static func set_music_off(m: bool) -> void:
	music_off = m
	if _music != null and is_instance_valid(_music):
		_music.volume_db = -80.0 if m else -8.0

static func set_muted(m: bool) -> void:
	muted = m
	if m:
		for k in _loops.keys():
			loop_stop(k)

# sound for a sim event (pure; the view plays it). Human = player 0.
static func for_event(e: Dictionary, human_id := 0) -> String:
	match e.type:
		"capture":
			return "PaperIO_Close_Drawing" if e.pid == human_id else ""
		"death":
			if e.pid == human_id:
				return "sfx_core_death"
			return "sfx_core_kill_normal" if e.killer == human_id else ""
		"revive":
			return "PlayerSpawn"
	return ""
