extends RefCounted

## Chapter V echo. The menders' red cord hangs off the north walk of the
## orchard, under the Mother Tree. Two knots. It is the first mark on the road
## that runs on through the drowned city and ends at the briar shelter.

const L = preload("res://scripts/level_builder.gd")

const CORD_ID := "echo/orchard_cord"
const CENTER := Vector3(-5.4, 0.0, -12.0)
const HALF_SPAN := 1.4
const HEIGHT := 1.15
const KNOTS := 2
const REACH := 2.2
const TITLE := "THE RED CORD"
const BODY := (
	"A red cord is strung between two posts at the edge of the orchard, off the "
	+ "walk that leads north to the Mother Tree. It is the first of the menders' "
	+ "marks I have met past the Tithe. Knots are tied along it, one beside the "
	+ "next. I left them as I found them."
)
const SHORT := "THE MENDERS' CORD  •  KNOTS BY THE MOTHER TREE"


static func build(game, root: Node3D, _st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var cord: Material = game._material(Color("b43936"))
	_knot_cord(root, CENTER, HALF_SPAN, HEIGHT, KNOTS, cord, m)
	game._light(CENTER + Vector3.UP * 0.9, Color("ffc87a"), 1.4, 4.0)


static func step(_game, _st: Dictionary, _delta: float) -> void:
	pass


static func interact(game, use: bool = false) -> String:
	if game.player.position.distance_to(CENTER) > REACH:
		return ""
	if use:
		game._sound("page", 1.0, -17.0)
		game._story_event(CORD_ID, TITLE, BODY, SHORT)
	return "[ E ] READ THE KNOTS"


## Two short posts carry a red cord with `count` knots tied along it. The
## knots are physical lumps the player counts by eye.
static func _knot_cord(root: Node3D, center: Vector3, half_span: float, height: float, count: int, cord: Material, m: Dictionary) -> void:
	for side in [-1.0, 1.0]:
		L.cylinder(root, "cord_post", center + Vector3(side * half_span, height * 0.5, 0.0), 0.05, height, m.timber, true, 6)
	var line: Node3D = L.cylinder(root, "cord_line", center + Vector3.UP * height, 0.02, half_span * 2.0, cord, false, 6)
	line.rotation.z = PI * 0.5
	for i in count:
		var t: float = (float(i) + 1.0) / float(count + 1)
		var x: float = center.x + lerpf(-half_span, half_span, t)
		_knot(root, Vector3(x, height, center.z), cord, i)


static func _knot(root: Node3D, pos: Vector3, cord: Material, i: int) -> void:
	var knot := MeshInstance3D.new()
	knot.name = "cord_knot_%d" % i
	var sphere := SphereMesh.new()
	sphere.radius = 0.07
	sphere.height = 0.14
	sphere.radial_segments = 8
	sphere.rings = 4
	knot.mesh = sphere
	knot.material_override = cord
	knot.position = pos
	root.add_child(knot)
