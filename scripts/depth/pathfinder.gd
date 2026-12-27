extends RefCounted
## A way round for an enemy that knows where Caelen is and cannot walk straight
## there: a low wall, a corner, the wrong side of a doorway. It looks at the real
## colliders on a small grid, a few cells a frame and for one enemy at a time.
## Routes stay on one connected floor. They climb ramps and never jump.

const Search = preload("res://scripts/depth/path_search.gd")
const CELLS_A_FRAME := 12
const LOOK_EVERY := .3
const FORGET_AFTER := 4.0
const REST := 2.5
const META := &"way"

static var _frame := -1
static var _left := 0


## The direction to walk in, or zero when the straight line will do.
static func lead(enemy: CharacterBody3D, goal: Vector3, delta: float) -> Vector3:
	if not enemy.has_meta(META):
		enemy.set_meta(META, {"look": 0.0, "clear": true, "route": [], "goal": goal, "age": 0.0, "rest": 0.0, "search": null})
	var way: Dictionary = enemy.get_meta(META)
	way.look -= delta
	way.rest -= delta
	way.age += delta
	var at := enemy.global_position
	if way.look <= 0.0:
		way.look = LOOK_EVERY
		way.clear = open(enemy, at, goal)
		if way.clear:
			way.route = []
			way.search = null
	if way.clear:
		return Vector3.ZERO
	if way.search == null and way.rest <= 0.0 and enemy.is_on_floor() \
			and (way.route.is_empty() or way.age > FORGET_AFTER or way.goal.distance_to(goal) > 2.5):
		way.search = Search.new(enemy, goal)
	if way.search != null and _turn(way.search):
		var found: Array = way.search.route
		way.search = null
		way.route = found
		way.goal = goal
		way.age = 0.0
		if found.is_empty():
			way.rest = REST
	while not way.route.is_empty() and Search.flat(way.route[0] - at).length() < .45:
		way.route.pop_front()
		if way.route.is_empty():
			way.look = 0.0
	return Vector3.ZERO if way.route.is_empty() else Search.flat(way.route[0] - at).normalized()


## Whether there is floor a short step ahead.
static func footing(enemy: CharacterBody3D, direction: Vector3) -> bool:
	var ahead := enemy.global_position + direction * .75
	return not Search.ray(enemy, ahead + Vector3.UP * .5, ahead + Vector3.DOWN * 1.1).is_empty()


## A body can walk the straight line: nothing at the shins, on either side.
static func open(enemy: CharacterBody3D, from: Vector3, to: Vector3) -> bool:
	var step := Search.flat(to - from)
	if step.length() < .9:
		return true
	var end := to - step.normalized() * .6
	var side := step.normalized().cross(Vector3.UP) * Search.radius(enemy) * .85
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		if not Search.ray(enemy, from + offset + Vector3.UP * .3, end + offset + Vector3.UP * .3).is_empty():
			return false
	return true


## Everybody shares one small budget a frame. True when this search is finished.
static func _turn(search: Search) -> bool:
	var now := Engine.get_physics_frames()
	if now != _frame:
		_frame = now
		_left = CELLS_A_FRAME
	while _left > 0:
		_left -= 1
		if search.step():
			return true
	return false
