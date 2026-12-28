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
	var coat := Cloth.coat(root3, "coat", Vector3(0, 1.8, 0), 1.0, Color.SADDLE_BROWN)
	check(holds(coat.get_child(0).mesh) > .01 and coat.get_child_count() == 4, "a coat has a body, two sleeves and a collar: %.3f" % holds(coat.get_child(0).mesh))
	for shaft: float in [0.0, .25]:
		var shoe := SmallThings.shoe(root3, "shoe", Vector3.ZERO, Vector3(.1, .09, .27), Color.SADDLE_BROWN, shaft)
		var box := shoe.get_aabb()
		check(absf(box.position.y) < .002, "a shoe stands on the floor")
		check(absf(box.size.z - .27) < .01, "a shoe keeps its length")
		check(box.end.y > shaft, "a boot has a shaft")
	var hand := SmallThings.hand(root3, "hand", Vector3.ZERO, .4, StandardMaterial3D.new())
	check(hand.get_aabb().size.y > .3 and hand.get_aabb().size.y < .42, "a hand keeps its size: %s" % hand.get_aabb().size)
	for bend: Array in [[-.24, .12], [0.0, .3]]:
		var sword := SmallThings.blade(root3, "blade", Vector3.ZERO, 2.3, .15, StandardMaterial3D.new(), bend[0], bend[1])
		check(absf(sword.get_aabb().size.y - 2.3) < .01 and holds(sword.mesh) > .001, "a blade is whole and not inside out: %.4f" % holds(sword.mesh))
	var fox: Node3D = load("res://scripts/fox.gd").new()
	root3.add_child(fox)
	check(fox.legs.size() == 4 and fox.tail != null, "a fox has four legs and a tail")
	var low := 9.0
	for part: MeshInstance3D in fox.find_children("*", "MeshInstance3D", true, false):
		if part.get_parent() in fox.legs:
			low = minf(low, part.get_parent().position.y + part.get_aabb().position.y)
		if part.mesh is ArrayMesh and part.mesh.get_faces().size() > 30:
			check(holds(part.mesh) > 0.0, "%s is not inside out" % part.name)
	check(absf(low) < .02, "it stands on the floor: %.3f" % low)
	for i in 6:
		fox.position.z += .05
		fox._process(.016)
	check(absf(fox.legs[0].rotation.x - fox.legs[1].rotation.x) > .02, "its legs move when it does")
	# The painted champion: the sword stands in the fist and follows the painting.
	var boss := Node3D.new()
	root3.add_child(boss)
	var rig: Node3D = load("res://scripts/fighter.gd").make("champion", 3.0, [["watch_guard", Vector2(.2, .4)], ["watch_guard", Vector2(.2, .7)]], Node3D.new())
	boss.add_child(rig)
	boss.set_meta("rig", rig)
	var fist: Vector3 = rig.hand.position
	check(fist.x > .3 and fist.y > 1.4 and fist.y < 2.2, "the fist is on the sword side: %s" % fist)
	rig.change(boss, 1)
	check(rig.looks[1].visible and not rig.looks[0].visible, "one painting at a time")
	for i in 40:
		rig._process(.05)
	check(rig.hand.position.y < fist.y - .5, "the sword goes down with the fist")
	check(root3.find_children("*", "CollisionObject3D", true, false).is_empty(), "nothing here is solid")
	print("SOFT THINGS %s: %d checks, %d failed" % ["FAIL" if failed else "PASS", checks, failed])
	quit(1 if failed else 0)
