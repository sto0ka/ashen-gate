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
const SQUEEZE := .6
const CLEAR_OF_IT := 3.0
const META := &"way"

static var _frame := -1
static var _left := 0


## The direction to walk in, or zero when the straight line will do.
static func lead(enemy: CharacterBody3D, goal: Vector3, delta: float) -> Vector3:
	if not enemy.has_meta(META):
		enemy.set_meta(META, {"look": 0.0, "clear": true, "route": [], "goal": goal, "age": 0.0, "rest": 0.0, "search": null, "out": Vector3.ZERO, "jam": Vector3.INF})
	var way: Dictionary = enemy.get_meta(META)
	way.look -= delta
	way.rest -= delta
	way.age += delta
	var at := enemy.global_position
	if way.out != Vector3.ZERO and way.rest > 0.0:
		return way.out
	if way.look <= 0.0:
		way.look = LOOK_EVERY
		way.clear = open(enemy, at, goal)
		if way.clear:
			way.route = []
			way.search = null
	if way.clear:
		way.out = Vector3.ZERO
		return Vector3.ZERO
	if way.search == null and way.rest <= 0.0 and enemy.is_on_floor() \
			and (way.route.is_empty() or way.age > FORGET_AFTER or way.goal.distance_to(goal) > 2.5):
		way.search = Search.new(enemy, goal)
	if way.search != null and _turn(way.search):
		var found: Array = way.search.route
		var wedged: bool = way.search.wedged
		way.search = null
		way.out = Vector3.ZERO
		way.route = found
		way.goal = goal
		way.age = 0.0
		if found.is_empty():
			way.rest = REST
			if wedged or at.distance_to(way.jam) < CLEAR_OF_IT:
				return _loosen(enemy, way, goal)
		way.jam = Vector3.INF
	# Squeezed hard enough, a body no longer counts as standing on the floor.
	elif way.search == null and way.route.is_empty() and way.rest < -1.0 and not enemy.is_on_floor():
		return _loosen(enemy, way, goal)
	# Just out of a gap: stand until there is a route, or it walks back in.
	if way.search != null and way.out != Vector3.ZERO:
		return way.out * .01
	while not way.route.is_empty() and Search.flat(way.route[0] - at).length() < .45:
		way.route.pop_front()
		if way.route.is_empty():
			way.look = 0.0
	return Vector3.ZERO if way.route.is_empty() else Search.flat(way.route[0] - at).normalized()


## Jammed between two things, too tight for the grid. First it tries to walk
## out. Still in the same place the next time, it is set down beside the gap.
static func _loosen(enemy: CharacterBody3D, way: Dictionary, goal: Vector3) -> Vector3:
	var at := enemy.global_position
	var from: float = at.distance_to(way.jam)
	var again := from < .15
	# On from the gap while it is near, not back through it.
	var toward: Vector3 = goal - at if again or from > CLEAR_OF_IT else at - way.jam
	if again or from > CLEAR_OF_IT:
		way.jam = at
	way.rest = SQUEEZE
	way.out = _room(enemy, Search.flat(toward).normalized())
	if again and way.out != Vector3.ZERO:
		enemy.global_position += way.out * .4
		enemy.velocity = Vector3.ZERO
	return way.out


## The nearest direction in which the body fits a short step away.
static func _room(enemy: CharacterBody3D, toward: Vector3) -> Vector3:
	var fits := PhysicsShapeQueryParameters3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = Search.radius(enemy)
	shape.height = 1.0
	fits.shape = shape
	fits.collision_mask = Search.MASK
	var middle := enemy.global_position + Vector3.UP
	for i in 16:
		var way := toward.rotated(Vector3.UP, (i + 1) / 2 * (TAU / 16.0) * (1 if i % 2 == 0 else -1))
		fits.transform = Transform3D(Basis(), middle + way * .4)
		if enemy.get_world_3d().direct_space_state.intersect_shape(fits, 1).is_empty() \
				and Search.ray(enemy, middle, middle + way * .4).is_empty() and footing(enemy, way):
			return way
	return Vector3.ZERO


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
