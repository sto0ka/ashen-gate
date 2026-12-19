extends SceneTree

## Fast Chapter X geometry & z-fighting audit:
## - Verifies 0 void edges and 0 indoor sky leaks under both initial and progressed states
##   using the same 0.5m flood-fill + capsule edge-block check as tests/geometry_audit.gd.
## - Verifies 0 coplanar AABB overlaps across authored floor/wall/arch/vent/rail meshes.

const Game = preload("res://scripts/main.gd")
const GRID := 0.5
const MAX_STEP := 0.52
const NEIGHBORS: Array[Vector3] = [
	Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK,
	Vector3(-1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(1, 0, 1),
]
const SEEDS: Array[Vector3] = [
	Vector3(0, 0, 53.5), Vector3(0, 0, 40), Vector3(0, 0, 25),
	Vector3(-8, 0, 20), Vector3(8, 0, 20), Vector3(0, 0, 10),
	Vector3(0, 0, -4), Vector3(0, 0, -12), Vector3(0, 0, -18),
	Vector3(0, 0, -28), Vector3(0, 0, -36), Vector3(0, 0, -44),
]

var game
var space: PhysicsDirectSpaceState3D
var world_ray := PhysicsRayQueryParameters3D.new()
var clearance := PhysicsShapeQueryParameters3D.new()
var edge_motion := PhysicsTestMotionParameters3D.new()
var roof_bounds: Array[AABB] = []
var failures := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: %s" % msg)


func _initialize() -> void:
	create_timer(90.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	game.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	game.player.collision_layer = 0
	game.player.collision_mask = Game.LAYER_WORLD
	world_ray.collision_mask = Game.LAYER_WORLD
	clearance.collision_mask = Game.LAYER_WORLD
	var capsule := game.player.get_child(0) as CollisionShape3D
	clearance.shape = capsule.shape
	space = game.get_world_3d().direct_space_state

	for progressed: bool in [false, true]:
		game._init_level_states()
		if progressed:
			game.level_states["ch10_breach"].merge({
				"gate_flooded": true, "portcullis_settled": true,
				"foundry_done": true, "lord_dead": true,
				"lord_kill_kind": "capstone", "rampart_done": true,
				"capstone_dropped": true, "capstone_settled": true,
			}, true)
		game._load_chapter("ch10_breach", true, false)
		for i in 3:
			await physics_frame
		_audit_walkable("progressed" if progressed else "initial")
		if not progressed:
			_audit_coplanar()

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures == 0:
		print("BREACH GEOMETRY PASS: 0 void edges, 0 sky leaks, 0 coplanar overlaps")
	quit(failures)


func _audit_walkable(tag: String) -> void:
	roof_bounds.clear()
	for mesh: MeshInstance3D in game.level_root.find_children("*", "MeshInstance3D", true, false):
		var pname := String(mesh.get_parent().name)
		if mesh.is_visible_in_tree() and (pname.ends_with("_roof") or pname.ends_with("_ceiling") or pname.ends_with("_vault")):
			roof_bounds.append(mesh.global_transform * mesh.get_aabb())

	var cells: Array[Vector3] = []
	var visited: Dictionary = {}
	var void_edges: Array[String] = []
	var sky_leaks: Array[String] = []
	var indoor := 0
	var bounds: Rect2 = game.map_bounds.grow(8.0)

	_seed_cell(game.player.global_position, cells, visited)
	for s: Vector3 in SEEDS:
		_seed_cell(s, cells, visited)

	var idx := 0
	while idx < cells.size():
		var cell := cells[idx]
		idx += 1
		for dir: Vector3 in NEIGHBORS:
			var neighbor := cell + dir * GRID
			var step_h := MAX_STEP * dir.length()
			var hit := _support(neighbor, step_h, game._chapter_kill_y())
			if hit.is_empty():
				if not _edge_blocked(cell, neighbor):
					if void_edges.size() < 8:
						void_edges.append("%s -> %s" % [cell, neighbor])
				continue
			var next: Vector3 = hit.position
			if next.y < cell.y - step_h:
				continue
			if not bounds.has_point(Vector2(next.x, next.z)) or visited.has(_cell_key(next)):
				continue
			if _has_clearance(next) and not _wall_between(cell, next):
				_add_cell(next, cells, visited)
		var ceil_y := _ceiling_height(cell)
		if ceil_y < INF:
			indoor += 1
			_audit_sky(cell, ceil_y, sky_leaks)

	print("ch10_breach %s: %d walkable cells (%d indoor), %d void edges, %d sky leaks" % [
		tag, cells.size(), indoor, void_edges.size(), sky_leaks.size()
	])
	_check(indoor > 0, "Expected indoor walkable cells in %s" % tag)
	_check(void_edges.is_empty(), "Unexpected void edges in %s: %s" % [tag, ", ".join(void_edges)])
	_check(sky_leaks.is_empty(), "Unexpected sky leaks in %s: %s" % [tag, ", ".join(sky_leaks)])


func _audit_coplanar() -> void:
	var boxes: Array[Dictionary] = []
	for mesh: MeshInstance3D in game.level_root.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree() or not (mesh.mesh is BoxMesh):
			continue
		var pname := String(mesh.get_parent().name)
		var gpname := String(mesh.get_parent().get_parent().name) if mesh.get_parent().get_parent() != null else ""
		if gpname.begins_with("far_") or pname.begins_with("far_") or gpname.begins_with("torch") or pname.begins_with("flame") or gpname.begins_with("lever") or pname.begins_with("lever") or gpname == "capstone_target_zone" or pname.begins_with("target_"):
			continue
		if mesh.get_parent() is CharacterBody3D or gpname.begins_with("rig") or gpname.begins_with("weighted_block"):
			continue
		# Skip enemy rigs / pickups / torch brackets
		var skip := false
		var cur: Node = mesh
		while cur != null and cur != game.level_root:
			if cur is CharacterBody3D or cur is RigidBody3D or String(cur.name).begins_with("far_") or String(cur.name).begins_with("torch"):
				skip = true
				break
			cur = cur.get_parent()
		if skip:
			continue
		var aabb: AABB = mesh.global_transform * mesh.get_aabb()
		boxes.append({"name": "%s/%s" % [gpname, pname], "aabb": aabb})

	var overlaps: Array[String] = []
	for i in boxes.size():
		var a: AABB = boxes[i].aabb
		for j in range(i + 1, boxes.size()):
			var b: AABB = boxes[j].aabb
			var ox := minf(a.end.x, b.end.x) - maxf(a.position.x, b.position.x)
			var oy := minf(a.end.y, b.end.y) - maxf(a.position.y, b.position.y)
			var oz := minf(a.end.z, b.end.z) - maxf(a.position.z, b.position.z)
			if ox <= 0.01 or oy <= 0.01 or oz <= 0.01:
				continue
			var coplanar := (
				is_equal_approx(a.position.x, b.position.x) or is_equal_approx(a.end.x, b.end.x)
				or is_equal_approx(a.position.y, b.position.y) or is_equal_approx(a.end.y, b.end.y)
				or is_equal_approx(a.position.z, b.position.z) or is_equal_approx(a.end.z, b.end.z)
			)
			if coplanar:
				overlaps.append("%s <-> %s (%.2fx%.2fx%.2f)" % [boxes[i].name, boxes[j].name, ox, oy, oz])
	_check(overlaps.is_empty(), "Found %d coplanar box overlaps: %s" % [overlaps.size(), ", ".join(overlaps.slice(0, 8))])


func _seed_cell(seed: Vector3, cells: Array[Vector3], visited: Dictionary) -> void:
	seed.x = snappedf(seed.x, GRID)
	seed.z = snappedf(seed.z, GRID)
	var hit := _support(seed, MAX_STEP, seed.y - MAX_STEP)
	if not hit.is_empty() and _has_clearance(hit.position):
		_add_cell(hit.position, cells, visited)


func _add_cell(cell: Vector3, cells: Array[Vector3], visited: Dictionary) -> void:
	var key := _cell_key(cell)
	if not visited.has(key):
		visited[key] = true
		cells.append(cell)


func _cell_key(cell: Vector3) -> Vector3i:
	return Vector3i(roundi(cell.x / GRID), roundi(cell.y * 8.0), roundi(cell.z / GRID))


func _support(at: Vector3, rise: float, bottom_y: float) -> Dictionary:
	var from := at + Vector3.UP * rise
	var to := Vector3(at.x, bottom_y, at.z)
	var floor_normal := cos(game.player.floor_max_angle)
	var excluded: Array[RID] = []
	var hit := _ray(from, to)
	while not hit.is_empty() and (hit.normal as Vector3).y < floor_normal:
		excluded.append(hit.rid)
		world_ray.exclude = excluded
		hit = _ray(from, to)
	if not excluded.is_empty():
		world_ray.exclude = []
	return hit


func _ray(origin: Vector3, end: Vector3) -> Dictionary:
	world_ray.from = origin
	world_ray.to = end
	return space.intersect_ray(world_ray)


func _has_clearance(feet: Vector3) -> bool:
	clearance.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * 1.01)
	return space.intersect_shape(clearance, 1).is_empty()


func _wall_between(cell: Vector3, next: Vector3) -> bool:
	var y := maxf(cell.y, next.y)
	for h: float in [0.55, 1.5]:
		if not _ray(Vector3(cell.x, y + h, cell.z), Vector3(next.x, y + h, next.z)).is_empty():
			return true
	return false


func _edge_blocked(cell: Vector3, next: Vector3) -> bool:
	edge_motion.from = Transform3D(Basis.IDENTITY, cell + Vector3.UP * 0.105)
	edge_motion.motion = next - cell
	return PhysicsServer3D.body_test_motion(game.player.get_rid(), edge_motion)


func _ceiling_height(cell: Vector3) -> float:
	var height := INF
	var above := cell + Vector3.UP * 1.8
	var hit := _ray(above, cell + Vector3.UP * 24.0)
	if not hit.is_empty() and (hit.normal as Vector3).y < -0.5:
		height = (hit.position as Vector3).y
	for b: AABB in roof_bounds:
		if b.position.y >= above.y and cell.x >= b.position.x and cell.x <= b.end.x and cell.z >= b.position.z and cell.z <= b.end.z:
			height = minf(height, b.position.y)
	return height


func _audit_sky(cell: Vector3, ceil_y: float, leaks: Array[String]) -> void:
	for h: float in [0.6, 1.5, 2.6]:
		var origin := cell + Vector3.UP * h
		if origin.y >= ceil_y:
			continue
		for i in 16:
			var ang := TAU * float(i) / 16.0
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			if not _ray(origin, origin + dir * 180.0).is_empty():
				continue
			for step in range(1, ceili(180.0 / GRID) + 1):
				var next := cell + dir * (step * GRID)
				if _ceiling_height(next) < INF:
					continue
				if _support(next, MAX_STEP, next.y - 3.5).is_empty():
					if leaks.size() < 8:
						leaks.append("%s -> %s at h=%.1f" % [cell, next, h])
				break
