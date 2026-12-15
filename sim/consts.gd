# Constants recovered from the original. Source tags: GAME_SPEC.md addenda 1-3.
class_name C
const TICK_HZ := 30                     # SessionConfig UpdateFPS 30 (CONFIRMED)
const DT := 1.0 / 30.0
const PLAYER_SPEED := 10.0              # GameplayConfig PlayerBaseSpeed (CONFIRMED default)
const BOT_SPEED := 10.0
const SPEED_PER_KILL := 0.5             # PlayerSpeedIncrementPerKill (CONFIRMED default)
const START_RADIUS := 3.0               # MatchSettings.InitialZoneRadius (CONFIRMED)
const START_POINTS := 50                # MatchSettings.InitialZonePoints (CONFIRMED)
const COUNTDOWN_SECONDS := 4            # MatchSettings.CountdownSeconds (CONFIRMED)
const RESPAWN_TIME := 4.0               # World mode; unused while death ends match
const INVULN_TIME := 1.05               # 68813/65536 (CONFIRMED)
const PLAYER_RADIUS := 0.75             # PlayerCollisionResolve cctor (CONFIRMED)
const BODY_CONTACT := 1.5               # 2 * PLAYER_RADIUS
const HEAD_TO_HEAD := 0.75              # PlayerKillSystem static (CONFIRMED)
const TRAIL_POINT_SQ := 0.05            # TrailBuildSystem 0xccd/65536 (CONFIRMED)
const NEAR_OWN_ZONE := 0.2              # TrailSelfCollision +0x50 (CONFIRMED value, role INFERRED)
const SURVIVE_EDGE := 1.0               # TrailSelfCollision +0x58 (CONFIRMED value, role INFERRED)
const AT_EDGE := 0.5                    # IsAtEdgeSystem +0x40 (CONFIRMED value)
const TURN_RADIUS_FIT := 0.5            # golden H trail-corner fit (noisy; code says v/omega = 1.25 u, see DIFFS D01/D26)
const PX_PER_UNIT := 60.0               # screen scale at default zoom (INFERRED, golden)
const TURN_RATE := 8.0                  # rad/s: PlayerSpeedModel BaseAngularSpeed 4 x ConstantCharacterRotationSpeed multiplier 2 (CONFIRMED by Frida; Player.PlayerRotationSpeed const = 8)
const BOT_TURN_BOOST_MIN_D := 2.0       # bots: angular speed x1..x2 depending on distance to target, full boost at <= 2, none at >= 6 (CONFIRMED PlayerSpeedModel angular multiplier data)
const BOT_TURN_BOOST_MAX_D := 6.0
const BOT_TURN_BOOST_MAX := 2.0
const EDGE_EPS := 0.001                 # push-in distance after clamping to the arena boundary
const TRAIL_HALF_WIDTH := 0.45          # strip ~54 px wide at 60 px/u in golden frames (INFERRED)
const TRAIL_HIT_RADIUS := 0.5           # head circle vs trail edge (value 0.5 seen in TrailSelfCollision ctor, role INFERRED)
const SELF_SKIP_POINTS := 6             # own newest trail points ignored in self-collision (~2 u behind the head)
const STEAL_ZONE_ON_KILL := true        # MatchSettings.StealZoneOnKill, World mode (CONFIRMED)
const STEAL_NEAR_DIST := 5.0             # INFERRED (D41): killer this close to the victim zone takes all of it (measured: 4.4 u -> whole zone)
const REVIVE_ENABLED := true           # death offers a revive: respawn inside own zone keeping land (user answer, original has RevivePopupController)
const FULL_COVERAGE := 0.999            # match ends when the human covers the whole arena (Player.FullZoneThreshold 99.9 %)
const PERCENT_BASE := 15447.0           # arena area the HUD % is relative to (Frida: 5 killer zones fit pct = 0.5 + 100 * area / 15447 exactly, Mexico arena)
const PERCENT_OFFSET := 0.5             # constant added to the percent of any player holding land (start disc 28.27 u2 -> 0.683 %)
const ARENA_CORNER_RADIUS := 2.0        # country arena corner rounding radius in units (0 = sharp, as in the source data); ~120 px at 60 px/u
const ARENA_SMOOTH_MAX_AREA_CHANGE := 0.03   # safety net: smoothing that changes the arena area more than this is rejected
const ARENA_CORNER_STEP_DEG := 30.0     # max turning angle per segment along a rounded corner
const ARENA_CORNER_MIN_TURN_DEG := 6.0  # vertices turning less than this are already straight enough and are kept
const ARENA_CORNER_MIN_FILLET := 0.3    # fillets shorter than this (units, ~18 px) are a single bevel instead of an arc; keeps the vertex count down on dense outlines
const ZONE_SIMPLIFY_TOL := 0.02        # units (~1 px): zone outlines are simplified after every capture so their vertex count stays bounded (every per-tick test and every draw is linear in it)
const ZONE_CORNER_RADIUS := 0.5         # drawn player zones: concave corners (where a capture joins the old edge) are rounded to this radius in units, ~30 px; 0 = off. View only, the simulation keeps the exact polygon
const BOT_START_COUNT := 8              # bots at the start of a match (the original has 18; fewer keeps the sim and the draw light on phones)
const BOT_MIN_ALIVE := 8                # replacements are queued whenever fewer bots than this are alive, so a long match never empties out
const BOT_RESPAWN_DELAY_TICKS := 90     # a replacement pops in this long after it is queued (3 s)
const BOT_RESPAWN_CHECK_TICKS := 30     # at most one replacement is queued per this many ticks (1 s), so the spawn spot search stays cheap
