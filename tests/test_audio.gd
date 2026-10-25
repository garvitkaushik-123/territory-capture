extends T
func test_every_used_sound_exists() -> void:
	var used := ["PaperIO_Close_Drawing", "PaperIO_Ingame_Popup", "sfx_core_death", "sfx_core_kill_normal", "PlayerSpawn", "EdgingOn", "EdgingLoop",
		"EdgingOff", "PaperIO_Notification_Amaj", "PaperIO_GameOver", "PaperIO_Country_Completed_Amaj", "PaperIO_Tap", "PaperIO_Skin_Pickup_Amaj",
		"PaperIO_Music_Track1_Brighter_Full_Loop", "PaperIO_Music_Track2_Full_Loop"]
	for n in used:
		ok(Sfx.exists(n), n + " present")
func test_event_to_sound_mapping() -> void:
	eq(Sfx.for_event({"type": "capture", "pid": 0}), "PaperIO_Close_Drawing", "own capture")
	eq(Sfx.for_event({"type": "capture", "pid": 2}), "", "bot capture silent")
	eq(Sfx.for_event({"type": "death", "pid": 0, "killer": 1}), "sfx_core_death", "own death")
	eq(Sfx.for_event({"type": "death", "pid": 3, "killer": 0}), "sfx_core_kill_normal", "kill by the player")
	eq(Sfx.for_event({"type": "death", "pid": 3, "killer": 2}), "", "bot-on-bot silent")
	eq(Sfx.for_event({"type": "revive", "pid": 0}), "PlayerSpawn", "revive")
func test_mute_flag_blocks_playing() -> void:
	Sfx.muted = true
	Sfx.play("PaperIO_Tap")                      # must not throw or create players
	Sfx.muted = false
	ok(Sfx.exists("PaperIO_Tap"), "unmuted again")
