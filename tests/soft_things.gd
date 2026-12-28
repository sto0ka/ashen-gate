extends SceneTree
## Cloth, shoes and glass hands: the right size, closed the right way round, and never solid.
const Cloth = preload("res://scripts/cloth.gd")
const SmallThings = preload("res://scripts/small_things.gd")
var checks := 0
var failed := 0


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("FAIL " + what)


## How much space a closed shape holds. An inside-out one holds less than none.
func holds(mesh: Mesh) -> float:
	var faces := mesh.get_faces()
	var sum := 0.0
	for i in range(0, faces.size(), 3):
		sum -= faces[i].dot(faces[i + 1].cross(faces[i + 2])) / 6.0
	return sum


func _initialize() -> void:
	var root3 := Node3D.new()
	root.add_child(root3)
	for opts: Dictionary in [{}, {"layers": 3}, {"square": .4, "lumps": .09}]:
		var size := Vector3(.9, .3, .6)
		var bag := Cloth.soft(root3, "bag", Vector3(1, 2, 3), size, Color.WHITE, opts)
		var box := bag.get_aabb()
		check(bag.position == Vector3(1, 2, 3), "a bag lies where it is put")
		check(box.size.x < 1.1 and box.size.x > .7 and box.size.y < .42 and box.size.y > .22, "a bag keeps its size: %s" % box.size)
		check(holds(bag.mesh) > .04, "a bag is not inside out: %.3f" % holds(bag.mesh))
	var flag := Cloth.hang(root3, "flag", Vector3.ZERO, Vector2(.5, 1.5), Color.RED, {"wind": .1, "torn": .05})
	check(flag.get_aabb().size.is_equal_approx(Vector3(.5, 1.5, 0)), "a flag keeps its size")
	check(flag.material_override.get_shader_parameter("hung") == true, "a flag hangs")
	for shaft: float in [0.0, .25]:
		var shoe := SmallThings.shoe(root3, "shoe", Vector3.ZERO, Vector3(.1, .09, .27), Color.SADDLE_BROWN, shaft)
		var box := shoe.get_aabb()
		check(absf(box.position.y) < .002, "a shoe stands on the floor")
		check(absf(box.size.z - .27) < .01, "a shoe keeps its length")
		check(box.end.y > shaft, "a boot has a shaft")
	var hand := SmallThings.hand(root3, "hand", Vector3.ZERO, .4, StandardMaterial3D.new())
	check(hand.get_aabb().size.y > .3 and hand.get_aabb().size.y < .42, "a hand keeps its size: %s" % hand.get_aabb().size)
	check(root3.find_children("*", "CollisionObject3D", true, false).is_empty(), "nothing here is solid")
	print("SOFT THINGS %s: %d checks, %d failed" % ["FAIL" if failed else "PASS", checks, failed])
	quit(1 if failed else 0)
