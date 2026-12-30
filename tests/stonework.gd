extends SceneTree

const L = preload("res://scripts/level_builder.gd")
const Stonework = preload("res://scripts/stonework.gd")
var failures := 0


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", description)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var stone := StandardMaterial3D.new()
	stone.set_meta(&"surface_kind", "stone")
	var mats := {"stone": stone}
	var level := Node3D.new()
	root.add_child(level)
	var wall := L.box(level, "north_wall", Vector3(0, 4, 0), Vector3(20, 8, 1), stone)
	var signed := L.box(level, "signed_wall", Vector3(0, 4, 20), Vector3(20, 8, 1), stone)
	var plaque := L.box(level, "plaque", Vector3(0, 4, 19.4), Vector3(3, 1.2, .1), StandardMaterial3D.new(), false)
	var way_out := L.box(level, "end_wall", Vector3(0, 4, 40), Vector3(20, 8, 1), stone)
	L.add_transition_zone(level, Transform3D(Basis(), Vector3(0, 1.5, 38.8)), Vector3(4, 3, 1), "route")
	var gate := L.box(level, "castle_door", Vector3(0, 4, 60), Vector3(20, 8, 1), stone)
	var low := L.box(level, "bench", Vector3(0, .5, 80), Vector3(20, 1, 1), stone)
	await process_frame
	check(Stonework.dress(level, "ch6_register", mats) == 0, "chapters with their own masonry stay as they are")
	check(Stonework.dress(level, "ch1_court", mats) > 0, "bare walls get trim")
	# The headless renderer keeps no instance transforms, so ask the planner directly.
	var none: Array[AABB] = []
	var plain := Stonework._pieces(wall.get_child(0), none)
	check(plain.size() > 20, "a long wall gets bays")
	var top := 0.0
	for piece in plain:
		var span := wall.get_child(0).global_transform * piece * AABB(Vector3.ONE * -.5, Vector3.ONE) as AABB
		top = maxf(top, span.end.y)
	check(top < 7.995, "trim stops short of the wall's top, so the two never flicker")
	for piece in plain:
		var box := wall.get_child(0).global_transform * piece * AABB(Vector3.ONE * -.5, Vector3.ONE) as AABB
		check(absf(box.get_center().z) + box.size.z * .5 < .5 + .24, "trim stays close to the wall")
		check(box.position.y > -.001 and box.end.y < 8.001, "trim keeps to the wall's height")
	var sign_box := plaque.get_child(0).global_transform * (plaque.get_child(0) as MeshInstance3D).get_aabb() as AABB
	for piece in Stonework._pieces(signed.get_child(0), [sign_box] as Array[AABB]):
		check(not (signed.get_child(0).global_transform * piece * AABB(Vector3.ONE * -.5, Vector3.ONE) as AABB).intersects(sign_box), "a sign stays uncovered")
	check(_count(way_out) > 0 and _count(way_out) < _count(wall), "the way out stays clear")
	check(_count(gate) == 0 and _count(low) == 0, "doors and low walls are left alone")
	level.free()
	if failures == 0:
		print("STONEWORK PASS")
	quit(mini(failures, 1))


func _count(body: Node3D) -> int:
	var trims := body.find_children("stonework*", "MultiMeshInstance3D", true, false)
	return 0 if trims.is_empty() else (trims[0] as MultiMeshInstance3D).multimesh.instance_count
