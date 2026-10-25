class_name Player
extends RefCounted
var id := 0
var pos := Vector2.ZERO
var heading := 0.0          # radians, world y up
var target := 0.0           # heading requested by the last swipe
var speed := C.PLAYER_SPEED
var started := false        # original: player does not move before the first touch
var at_edge := false
var alive := true
var prev_pos := Vector2.ZERO
var zone: Zone
var trail := PackedVector2Array()
var was_inside := true
var kills := 0
var killer := -1            # id of the killer, -1 none/self
var invuln_until := 0       # tick before which trail hits do not kill (spawn protection)
var turn_mult := 1.0       # bots get x1..x2 angular speed near their target (PlayerSpeedModel angular multiplier)
