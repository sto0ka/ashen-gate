extends RefCounted

## Caelen's survey. A column can contain several explored floors. Keys use
## integer metre coordinates; each bit records a three-metre band of height.
## Save only the ink, never physics objects or the in-progress sweep.
const RAYS := 48
const RANGE := 8
const BAND := 3.0
const OFFSET := 8
var _origin := Vector3.INF
var _next := RAYS
var _since := 0.0
var _level := 0


static func band(height: float) -> int:
	return clampi(roundi(height / BAND) + OFFSET, 0, 23)


static func cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x), roundi(p.z))


static func key(p: Vector2i) -> String:
	return "%d,%d" % [p.x, p.y]


static func nearest(mask: int, height: float) -> int:
	var index := band(height)
	for offset in 24:
		if index + offset < 24 and mask & (1 << (index + offset)):
			return index + offset
		if index - offset >= 0 and mask & (1 << (index - offset)):
			return index - offset
	return -1


static func pin(state: Dictionary) -> Variant:
	var p: Variant = state.get("survey_pin")
	if p is Array and p.size() == 3 and p.all(func(n): return (n is float or n is int) and is_finite(n)):
		return Vector3(p[0], p[1], p[2])
	return null


static func place_pin(state: Dictionary, target: Vector2i, height: float) -> bool:
	# Only previously surveyed ground can be marked. A click cannot scout
	# a hidden room, or disclose what waits at a lower elevation.
	var chart: Dictionary = state.get("survey", {})
	var index := nearest(int(chart.get(key(target), 0)), height)
	if index < 0:
		return false
	state.survey_pin = [target.x, (index - OFFSET) * BAND, target.y]
	return true


func advance(game, delta: float) -> void:
	var player: CharacterBody3D = game.player
	if not player.is_on_floor() or game.hp <= 0:
		return
	var state: Dictionary = game._state()
	var at := player.global_position
	var destination: Variant = pin(state)
	if destination != null and at.distance_squared_to(destination) < 4.0:
		state.erase("survey_pin")
	_since += delta
	var level: int = game.level_root.get_instance_id()
	if level != _level or _origin.distance_squared_to(at) >= 1.44 or _since >= 2.0:
		_level = level
		_origin = at
		_since = 0
		_next = 0
	if _next >= RAYS:
		return
	if not state.get("survey") is Dictionary:
		state.survey = {}
	var space := player.get_world_3d().direct_space_state
	# Interleave directions so fast travel still paints all four quadrants.
	for i in 6:
		var angle := TAU * ((_next * 17) % RAYS) / RAYS
		_cast(space, state.survey, _origin, Vector3(cos(angle), 0, sin(angle)))
		_next += 1


static func _cast(
	space: PhysicsDirectSpaceState3D, chart: Dictionary, pos: Vector3, direction: Vector3
) -> void:
	var start := pos + Vector3.UP * .93
	var ray := PhysicsRayQueryParameters3D.create(start, start + direction * RANGE, 1)
	var hit := space.intersect_ray(ray)
	var reach := float(RANGE) if hit.is_empty() else start.distance_to(hit.position) - .12
	var previous := Vector2i.MAX
	for i in range(ceili(reach / .65)):
		var at := start + direction * i * .65
		var tile := cell(at)
		if tile == previous:
			continue
		previous = tile
		var id := key(tile)
		var known := int(chart.get(id, 0))
		if known & (1 << band(pos.y)):
			continue
		ray.from = at
		ray.to = at + Vector3.DOWN * 2.25
		var floor_hit := space.intersect_ray(ray)
		if floor_hit.is_empty() or floor_hit.normal.y < .62:
			break
		chart[id] = known | (1 << band(floor_hit.position.y))
