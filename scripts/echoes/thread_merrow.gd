extends RefCounted

## Chapter XI echo. A second red cord hangs off the crossing in Merrow, by the
## split pipe the divers marked. Three knots. The count has gone up since the
## orchard, which is the whole point of the road.

const Orchard = preload("res://scripts/echoes/thread_orchard.gd")

const CORD_ID := "echo/merrow_cord"
const CENTER := Vector3(-7.0, 0.0, -10.5)
const HALF_SPAN := 1.4
const HEIGHT := 1.15
const KNOTS := 3
const REACH := 2.2
const TITLE := "A SECOND CORD"
const BODY := (
	"A second red cord hangs by the crossing in Merrow, near the split pipe the "
	+ "divers marked. The same red thread as the orchard, but more knots. Whoever "
	+ "ties them is counting something, and the count has gone up. The sea is "
	+ "all around it and the knots are dry."
)
const SHORT := "THE MENDERS' CORD  •  MORE KNOTS THAN THE ORCHARD"


static func build(game, root: Node3D, _st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var cord: Material = game._material(Color("b43936"))
	Orchard._knot_cord(root, CENTER, HALF_SPAN, HEIGHT, KNOTS, cord, m)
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
