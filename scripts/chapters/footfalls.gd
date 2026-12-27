extends RefCounted
## Footsteps for people who walk: one about every 0.45 s, heard within 16 m.
## Somebody who sways, turns or is set down in a new place makes none.

const HEARD := 16.0
const PACE := .45


static func walk(game, rt: Dictionary, id: String, pos: Vector3, delta: float) -> void:
	if not rt.has("feet"):
		rt.feet = {}
	if delta <= 0.0 or game.player.global_position.distance_squared_to(pos) > HEARD * HEARD:
		rt.feet.erase(id)
		return
	var foot: Array = rt.feet.get(id, [])
	if foot.is_empty():
		rt.feet[id] = [pos, PACE * .5, 0]
		return
	var speed := Vector2(pos.x - foot[0].x, pos.z - foot[0].z).length() / delta
	foot[0] = pos
	if speed < .35 or speed > 12.0:
		return
	foot[1] += delta
	# Two people never put a foot down in the same frame.
	if foot[1] < PACE or rt.get("foot_frame", -1) == Engine.get_physics_frames():
		return
	foot[1] = 0.0
	foot[2] += 1
	rt.foot_frame = Engine.get_physics_frames()
	game._sound_at("step", pos, .8 + .05 * (foot[2] * 3 % 5))
