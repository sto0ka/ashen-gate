class_name AIBlackboard
extends RefCounted

## Per-enemy transient tactical memory for the depth-slice autonomy.
##
## Created fresh on every spawn (never persisted to save state), stored in enemy
## meta "blackboard". It carries only what the Watch stalker needs to deepen its
## behaviour without duplicating movement ownership: the mode, the last place a
## target was seen, how long that sighting is still trusted, and the threat
## position. Timers tick here so callers stay free of extra bookkeeping.

const MODE_PATROL := "patrol"
const MODE_INVESTIGATE := "investigate"
const MODE_ENGAGE := "engage"
const MODE_FLANK := "flank"
const MODE_SEARCH := "search"
const MODE_RETREAT := "retreat"

var mode: String = MODE_PATROL
var last_known: Vector3 = Vector3.ZERO
var threat: Vector3 = Vector3.ZERO
var threat_is_player: bool = false

# Sighting memory: seconds a recent sighting is still trusted after LOS breaks.
var sighting_memory: float = 0.0
var last_sighted: float = -999.0

var flank_cooldown: float = 0.0
var flank_sign: float = 1.0
var flank_telegraph: float = 0.0

var maneuver_time := 0.0
var maneuver_goal := Vector3.ZERO
var stuck_time: float = 0.0
var last_position: Vector3 = Vector3.ZERO
var alerted: bool = false


func tick(delta: float) -> void:
	maneuver_time = maxf(0.0, maneuver_time - delta)
	sighting_memory = maxf(0.0, sighting_memory - delta)
	flank_cooldown = maxf(0.0, flank_cooldown - delta)
	flank_telegraph = maxf(0.0, flank_telegraph - delta)
