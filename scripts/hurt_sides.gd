extends Control

## Where the last blows came from: a smear of red round the middle of the view, on the
## side of whoever struck. It follows the turn of the head, so turning until it sits at
## the top means facing the enemy. Nothing is shown for a blow the player saw coming.

const LASTS := 1.3
const AHEAD := deg_to_rad(28)
const WIDE := deg_to_rad(34)
const STEPS := 14
const RED := Color("b3150c")

var game
var blows: Array[Dictionary] = []


func _init(g) -> void:
	game = g
	name = "hurt_sides"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)


func struck(from: Vector3, amount: int) -> void:
	var angle := side(from)
	if from == Vector3.ZERO or absf(angle) < AHEAD:
		return
	# Spikes and fire under the feet have no side.
	var away: Vector3 = from - game.player.global_position
	if Vector2(away.x, away.z).length() < .9:
		return
	# The same enemy again renews its mark instead of adding one.
	for blow in blows:
		if absf(angle_difference(side(blow.from), angle)) < .35:
			blow.merge({"from": from, "left": LASTS, "weight": _weight(amount)}, true)
			return
	blows.append({"from": from, "left": LASTS, "weight": _weight(amount)})
	if blows.size() > 4:
		blows.pop_front()
	set_process(true)


## Clockwise from straight ahead, as seen from above.
func side(from: Vector3) -> float:
	var to: Vector3 = game.player.global_position.direction_to(from)
	var local: Vector3 = game.player.global_basis.inverse() * Vector3(to.x, 0.0, to.z)
	return atan2(local.x, -local.z) if local.length() > .01 else 0.0


func clear() -> void:
	blows.clear()
	set_process(false)
	queue_redraw()


func _weight(amount: int) -> float:
	return clampf(remap(amount, 6.0, 26.0, .7, 1.25), .7, 1.25)


func _process(delta: float) -> void:
	for blow in blows:
		blow.left -= delta
	blows = blows.filter(func(blow: Dictionary) -> bool: return blow.left > 0.0)
	if blows.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var middle := size * .5
	var radius := size.y * .335
	for blow in blows:
		var at := side(blow.from)
		var strength: float = clampf(blow.left / (LASTS * .6), 0.0, 1.0)
		var thick: float = size.y * .05 * blow.weight
		var inner := PackedVector2Array()
		var outer := PackedVector2Array()
		for i in STEPS + 1:
			var t := float(i) / STEPS
			var ray := Vector2.UP.rotated(at + lerpf(-WIDE, WIDE, t))
			# Fullest in the middle, ragged towards the ends like a wiped cut.
			var body := pow(sin(t * PI), 1.4) * (1.0 - .22 * absf(sin(t * 23.0 + 1.0)))
			inner.append(middle + ray * radius)
			outer.append(middle + ray * (radius + thick * body))
		for i in STEPS:
			var quad := PackedVector2Array([inner[i], outer[i], outer[i + 1], inner[i + 1]])
			var near := Color(RED, .0)
			var far := Color(RED, .85 * strength)
			draw_polygon(quad, PackedColorArray([near, far, far, near]))
