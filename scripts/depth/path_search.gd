extends RefCounted
## One search for `pathfinder.gd`: A* on the real colliders, a cell a step.

const CELL := .7
const MOST_CELLS := 1300
const FAR := 24.0
const MASK := 1 | 4 # The world and whatever can be pushed about in it.
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
var enemy: CharacterBody3D
var goal: Vector3
var route: Array = []
var origin: Vector3
var points := {}
var cost := {}
var from := {}
var done := {}
var heap: Array = []
var body := PhysicsShapeQueryParameters3D.new()
var nearest: Vector3i
var nearest_gap := INF
var first_gap := 0.0
var wedged := false # Not even the first cell has a way out.


func _init(who: CharacterBody3D, to: Vector3) -> void:
	enemy = who
	goal = to
	origin = who.global_position
	var shape := CylinderShape3D.new()
	shape.radius = radius(who) + .04
	shape.height = 1.0
	body.shape = shape
	body.collision_mask = MASK
	first_gap = flat(goal - origin).length() + absf(goal.y - origin.y) * 2.0
	_reach(Vector3i.ZERO, origin, 0.0, Vector3i.ZERO)


## Looks at one more cell. True once there is an answer in `route`.
func step() -> bool:
	if heap.is_empty() or done.size() >= MOST_CELLS:
		# Not all the way. Closer is still better than leaning on a wall.
		if nearest_gap < first_gap - 1.5:
			_trace(nearest)
		wedged = done.size() < 2
		return true
	var key: Vector3i = _pop()
	if done.has(key):
		return false
	done[key] = true
	var at: Vector3 = points[key]
	var gap := flat(goal - at).length()
	# Standing underneath somebody is not near them.
	var short := gap + absf(goal.y - at.y) * 2.0
	if short < nearest_gap:
		nearest_gap = short
		nearest = key
	if gap < CELL * 1.2 and absf(goal.y - at.y) < 1.2:
		_trace(key)
		return true
	for side in SIDES:
		var x := key.x + side.x
		var z := key.z + side.y
		var there := Vector3(origin.x + x * CELL, at.y, origin.z + z * CELL)
		if flat(there - origin).length() > FAR:
			continue
		var floor_hit := ray(enemy, there + Vector3.UP * .8, there + Vector3.DOWN * .8)
		if floor_hit.is_empty() or floor_hit.normal.y < .72:
			continue
		there.y = floor_hit.position.y
		var next := Vector3i(x, roundi(there.y / 1.2), z)
		var price: float = cost[key] + CELL
		if done.has(next) or price >= float(cost.get(next, INF)):
			continue
		# A step higher than an ankle stops a body that slides along the floor.
		if not ray(enemy, at + Vector3.UP * .1, there + Vector3.UP * .1).is_empty():
			continue
		body.transform = Transform3D(Basis(), there + Vector3.UP * 1.0)
		if not enemy.get_world_3d().direct_space_state.intersect_shape(body, 1).is_empty():
			continue
		_reach(next, there, price, key)
	return false


func _reach(key: Vector3i, at: Vector3, price: float, before: Vector3i) -> void:
	points[key] = at
	cost[key] = price
	from[key] = before
	_push(price + flat(goal - at).length() * 1.3 + absf(goal.y - at.y), key)


func _trace(key: Vector3i) -> void:
	var line: Array = [points[key]]
	while key != Vector3i.ZERO:
		key = from[key]
		line.push_front(points[key])
	# Cut the corners the grid put in.
	var i := 0
	while i < line.size() - 1:
		var j := mini(i + 9, line.size() - 1)
		while j > i + 1 and not _straight(line[i], line[j]):
			j -= 1
		route.append(line[j])
		i = j


func _straight(a: Vector3, b: Vector3) -> bool:
	var length := flat(b - a).length()
	var side := flat(b - a).normalized().cross(Vector3.UP) * (radius(enemy) + .04)
	for offset: Vector3 in [Vector3.ZERO, side, -side]:
		if not ray(enemy, a + offset + Vector3.UP * .25, b + offset + Vector3.UP * .25).is_empty():
			return false
	for k in range(1, int(length / .6) + 1):
		var p := a.lerp(b, k * .6 / length)
		if ray(enemy, p + Vector3.UP * .3, p + Vector3.DOWN * .3).is_empty():
			return false
	return true


func _push(value: float, key: Vector3i) -> void:
	heap.append([value, key])
	var i := heap.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if heap[up][0] <= heap[i][0]:
			break
		var swap: Array = heap[up]
		heap[up] = heap[i]
		heap[i] = swap
		i = up


func _pop() -> Vector3i:
	var top: Vector3i = heap[0][1]
	var last: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var i := 0
	while true:
		var low := i * 2 + 1
		if low >= heap.size():
			break
		if low + 1 < heap.size() and heap[low + 1][0] < heap[low][0]:
			low += 1
		if heap[i][0] <= heap[low][0]:
			break
		var swap: Array = heap[low]
		heap[low] = heap[i]
		heap[i] = swap
		i = low
	return top


static func radius(enemy: CharacterBody3D) -> float:
	for child in enemy.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:
			return child.shape.radius
	return .46


static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z)


static func ray(enemy: CharacterBody3D, from: Vector3, to: Vector3) -> Dictionary:
	return enemy.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, MASK))
