extends SceneTree
## Keeps the writing in the world readable.
## 1. Nothing solid-looking covers the letters of a sign from the front.
## 2. No sign can be read backwards from behind.
## 3. The trim stonework.gd adds counts as solid.
## 4. Every speaking tube and every sign plate hangs on something.
## CLEAR_ONLY=ch4_hollow,ch5_orchard checks a few chapters while working on them.

const CHAPTERS := [
	"bonaval", "ch1_court", "ch2_tower", "ch3_kiln", "ch4_hollow", "ch5_orchard", "ch6_register",
	"ch7_relay", "ch8_reach", "ch9_glass", "ch10_breach", "ch11_cathedral", "ch12_house", "ch13_iron",
	"ch14_flesh", "ch15_watch", "ch16_expedition", "ch17_briars", "ch18_isle",
]
## Words that are meant to be out of sight, or that loose things may stand on.
const ALLOWED := {
	"PNEUMATIC EXCHANGE": "the far side of a shut door",
	"THE LAST LINE": "the far side of a shut door",
	"7TH BELL  •  GAS": "only seen from the roof",
}
const FRONT := 0.5
const BEHIND := 0.6

var failures := 0
var _shapes := {}


func _initialize() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		printerr("CLEAR WORDS TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _fail(message: String) -> void:
	failures += 1
	printerr("FAIL: ", message)


func _solid(node: MeshInstance3D) -> bool:
	var mat: Material = node.material_override
	if mat == null and node.mesh.get_surface_count() > 0:
		mat = node.get_active_material(0)
	if mat is BaseMaterial3D:
		return (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
		# Light, haze and water do not hide a word.
		var code := (mat as ShaderMaterial).shader.code
		return not ("blend_add" in code or "ALPHA" in code)
	return true


func _hit(node: Node3D, from: Vector3, to: Vector3) -> bool:
	if node.has_meta(&"pieces"):
		# Trim from stonework.gd: unit boxes that sit on their wall.
		for piece: Transform3D in node.get_meta(&"pieces"):
			var inside := (node.global_transform * piece).affine_inverse()
			if AABB(Vector3.ONE * -0.5, Vector3.ONE).intersects_segment(inside * from, inside * to):
				return true
		return false
	var mesh: Mesh = (node as MeshInstance3D).mesh
	var id := mesh.get_instance_id()
	if not _shapes.has(id):
		_shapes[id] = mesh.generate_triangle_mesh()
	var shape: TriangleMesh = _shapes[id]
	if shape == null:
		return false
	var inverse := node.global_transform.affine_inverse()
	return not shape.intersect_segment(inverse * from, inverse * to).is_empty()


## What hides a third of the words from everyone standing 3, 5 and 8 metres away.
func _hidden(game: Node, label: Label3D, points: Array[Vector3], normal: Vector3, meshes: Array) -> String:
	var flat := Vector3(normal.x, 0, normal.z)
	if flat.length() < 0.5:
		return ""
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var by := {}
	var looks := 0
	for away: float in [3.0, 5.0, 8.0]:
		var spot := label.global_position + flat.normalized() * away
		var query := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.3, spot + Vector3.DOWN * 9.0)
		var floor_hit := space.intersect_ray(query)
		if floor_hit.is_empty():
			continue
		var eye: Vector3 = floor_hit.position + Vector3.UP * 1.65
		looks += 1
		var lost := 0
		for point in points:
			for entry: Array in meshes:
				if (entry[1] as AABB).intersects_segment(eye, point) and _hit(entry[0], eye, point + normal * 0.002):
					lost += 1
					by[str(entry[0].name)] = true
					break
		if lost < 5:
			return ""
	return ", ".join(by.keys()) if looks > 0 else ""


func _run() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for i in 3:
		await process_frame
	var only := OS.get_environment("CLEAR_ONLY")
	var signs := 0
	for chapter: String in (only.split(",") if only != "" else CHAPTERS):
		game._load_chapter(chapter, true, false)
		for i in 3:
			await physics_frame
		game.set_physics_process(false)
		_shapes.clear()
		var meshes: Array = []
		for node: MeshInstance3D in game.level_root.find_children("*", "MeshInstance3D", true, false):
			if node.mesh == null or not node.is_visible_in_tree() or not _solid(node):
				continue
			if absf(node.global_basis.determinant()) < 1e-9:
				continue
			meshes.append([node, node.global_transform * node.get_aabb()])
		for node: Node3D in game.level_root.find_children("stonework*", "MultiMeshInstance3D", true, false):
			var wall := node.get_parent() as MeshInstance3D
			if node.has_meta(&"pieces") and wall != null and wall.is_visible_in_tree():
				meshes.append([node, (wall.global_transform * wall.get_aabb()).grow(0.4)])
		for plate: Node3D in game.get_tree().get_nodes_in_group(&"hung_plates"):
			if not game.level_root.is_ancestor_of(plate) or not plate.is_visible_in_tree():
				continue
			var reach := (plate.global_transform * (plate.get_child(0) as MeshInstance3D).get_aabb()).grow(0.1)
			if not meshes.any(func(entry: Array) -> bool:
				return not plate.is_ancestor_of(entry[0]) and entry[1].size.length() < 90.0 and reach.intersects(entry[1])):
				_fail("%s: sign plate at %s hangs on nothing" % [chapter, plate.global_position.snapped(Vector3.ONE * 0.01)])
			if OS.get_environment("CLEAR_LOOK") != "":
				for entry: Array in meshes:
					var holder: Node = entry[0].get_parent()
					if holder.has_meta(&"plate") and str(holder.get_meta(&"plate")) == "post" \
							and entry[1].size.y > 2.6 and reach.intersects(entry[1]):
						print("LOOK: %s long post %.1f m at %s" % [chapter, entry[1].size.y, entry[1].get_center().snapped(Vector3.ONE * 0.1)])
		for tube: Node3D in game.get_tree().get_nodes_in_group("speaking_tubes"):
			if not game.level_root.is_ancestor_of(tube) or not tube.is_visible_in_tree():
				continue
			var held := 0
			for y: float in [-0.1, 0.35, 0.8]:
				var at := tube.global_transform * Vector3(0, y, 0.02)
				var into := tube.global_transform * Vector3(0, y, -0.35)
				for entry: Array in meshes:
					if not tube.is_ancestor_of(entry[0]) and (entry[1] as AABB).intersects_segment(at, into) \
							and (_hit(entry[0], at, into) or _hit(entry[0], into, at)):
						held += 1
						break
			# torch_mounts.gd gives the others stays or a post.
			if held < 2 and tube.find_children("tube_stay*", "", false, false).is_empty() \
					and tube.find_children("tube_post*", "", false, false).is_empty():
				_fail("%s: %s at %s hangs on nothing" % [chapter, tube.name, tube.global_position.snapped(Vector3.ONE * 0.01)])
		for label: Label3D in game.level_root.find_children("*", "Label3D", true, false):
			if label.billboard != BaseMaterial3D.BILLBOARD_DISABLED or label.text.strip_edges().is_empty():
				continue
			if not label.is_visible_in_tree() or label.no_depth_test:
				continue
			signs += 1
			var box := label.get_aabb()
			var normal := label.global_basis.z.normalized()
			var points: Array[Vector3] = []
			for y: float in [-0.35, 0.0, 0.35]:
				for x: float in [-0.46, -0.25, 0.0, 0.25, 0.46]:
					points.append(label.global_transform * (box.get_center() + Vector3(box.size.x * x, box.size.y * y, 0)))
			var reach := (label.global_transform * box).grow(BEHIND + 0.1)
			var near := meshes.filter(func(entry: Array) -> bool: return reach.intersects(entry[1]))
			var covered := 0
			var backed := 0
			var by := {}
			for point in points:
				for entry: Array in near:
					if _hit(entry[0], point + normal * FRONT, point + normal * 0.002):
						covered += 1
						by[str(entry[0].name)] = true
						break
				for entry: Array in near:
					if _hit(entry[0], point - normal * BEHIND, point + normal * 0.002) \
							or _hit(entry[0], point + normal * 0.002, point - normal * BEHIND):
						backed += 1
						break
			var what := "%s: \"%s\" at %s (%s)" % [chapter, label.text.replace("\n", " / "),
				label.global_position.snapped(Vector3.ONE * 0.01), game.level_root.get_path_to(label)]
			var underfoot := normal.y > 0.9
			if covered >= 6 and not underfoot and not ALLOWED.has(label.text):
				_fail("%s is covered at %d of 15 points by %s" % [what, covered, ", ".join(by.keys())])
			# CLEAR_LOOK=1 also lists words that are hard to see from the floor in front.
			if OS.get_environment("CLEAR_LOOK") != "":
				var hidden := _hidden(game, label, points, normal, meshes)
				if hidden != "":
					print("LOOK: %s is hidden from eye height by %s" % [what, hidden])
			if label.double_sided and backed < 8:
				_fail("%s can be read backwards from behind" % what)
	print("CLEAR WORDS: %d signs, %d failures" % [signs, failures])
	quit(1 if failures else 0)
