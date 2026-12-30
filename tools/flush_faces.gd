extends SceneTree
## Drawn faces of two different materials lying in one plane, facing the same way, that a player can see.
## They flicker as the camera moves. No graphics card needed: LEVELS=ch4_hollow ./run.sh --headless --script tools/flush_faces.gd
## Grouped meshes and see-through surfaces are left out. Rows from about 0.03 up are worth a fix of a centimetre.
const ROUTES := {
	"ch1_court": [[0,6,61],[0,0,48.5],[0,0,16],[4,0,8],[4,0,-4],[0,0,-14],[0,0,-45]],
	"ch2_tower": [[0,0,33],[0,0,17],[-11,0,8],[-11,3.5,-1.6],[-11,3.5,-4.4],[-11,6,-10],[0,6,-20],[0,6,-22.5],[0,9.5,-30],[0,9.5,-39]],
	"ch3_kiln": [[0,6,24.6],[-15,6,24.6],[-15,6,23],[-15,0,12.6],[-15,0,6],[-3,0,3],[-3,0,-10],[0,0,-22],[0,0,-39]],
	"bonaval": [[0,0,24],[0,0,6],[3,0,1],[3,0,-9],[0,0,-14],[0,0,-24]],
	"ch4_hollow": [[0,0,34],[0,0,9],[-3,0,4],[-3,0,-5],[0,0,-10],[0,0,-42]],
	"ch5_orchard": [[0,0,34],[0,0,13],[3,0,5],[3,0,-5],[0,0,-12],[0,0,-40]],
	"ch6_register": [[0,12,54],[0,12,35],[0,0,35],[0,0,10],[3,0,0],[0,0,-12],[0,0,-55]],
	"ch7_relay": [[0,0,80],[0,0,-22],[52,0,-22],[52,0,51]],
	"ch8_reach": [[0,0,47],[0,0,10],[-3,0,0],[0,0,-12],[0,0,-48]],
	"ch9_glass": [[0,0,42],[0,0,10],[3,0,1],[0,0,-15],[0,0,-45]],
	"ch10_breach": [[0,0,46],[0,0,15],[-2,0,3],[-2,0,-9],[0,0,-22],[0,0,-49]],
	"ch11_cathedral": [[0,0,45],[0,0,12],[4,0,3],[4,0,-4],[0,0,-15],[0,0,-45]],
	"ch12_house": [[0,0,38],[0,0,14],[4,0,6],[4,0,-5],[0,0,-14],[0,0,-35]],
	"ch13_iron": [[0,0,29],[0,0,7],[1,0,-4],[1,0,-22],[0,0,-32],[0,0,-58]],
	"ch14_flesh": [[0,0,32],[0,0,10],[-3,0,2],[-3,0,-4],[0,0,-13],[0,0,-49]],
	"ch15_watch": [[0,0,32],[0,0,14],[3,0,6],[3,0,-6],[0,0,-14],[0,0,-35]],
	"ch16_expedition": [[0,0,35],[0,0,6],[-3,0,-8],[-3,0,-20],[0,0,-29],[0,0,-59]],
	"ch17_briars": [[0,0,37],[0,0,12],[-3,0,0],[0,0,-12],[0,0,-62]],
	"ch18_isle": [[0,0,55],[0,0,34],[-3,0,17],[2,0,-8],[0,0,-29],[0,0,-56]],
}



func _initialize(): call_deferred("_run")
func _run():
	var game = load("res://main.tscn").instantiate(); root.add_child(game); await process_frame
	game.set_physics_process(false); game.player.set_physics_process(false)
	var id := OS.get_environment("LEVELS")
	game._load_chapter(id, true, false)
	for i in 4: await physics_frame
	var path := Curve3D.new()
	for p in ROUTES[id]: path.add_point(Vector3(p[0], p[1]+1.55, p[2]))
	var step := 2.2; var len := path.get_baked_length(); var n := 0
	var space: PhysicsDirectSpaceState3D = game.level_root.get_world_3d().direct_space_state
	var eyes := []
	while n*step <= len:
		var on := path.sample_baked(n*step); var fw := path.sample_baked(minf(len,n*step+3)) - path.sample_baked(maxf(0,n*step-3)); fw.y = 0
		var sidev := fw.normalized().cross(Vector3.UP)
		for off in ([0.0, 5.0] if n%2 else [0.0, -5.0]):
			var e: Vector3 = on + sidev*off
			var floor_hit := {}
			for up in [.3, 2.5, 4.5]:
				var pq := PhysicsPointQueryParameters3D.new(); pq.position = e + Vector3.UP*up
				if not space.intersect_point(pq,1).is_empty(): continue
				floor_hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(e+Vector3.UP*up, e+Vector3.DOWN*3.0))
				if not floor_hit.is_empty(): break
			if floor_hit.is_empty() or floor_hit.normal.y < .7: continue
			var stand: Vector3 = floor_hit.position + Vector3.UP*1.62
			var ball := PhysicsShapeQueryParameters3D.new(); var sp := SphereShape3D.new(); sp.radius = .4; ball.shape = sp; ball.transform.origin = stand
			if space.intersect_shape(ball,1).is_empty(): eyes.append(stand)
		n += 1

	var planes := {}; var count := 0
	var all: Array = game.level_root.find_children("*", "GeometryInstance3D", true, false)
	for v in all:
		if not v.is_visible_in_tree() or v.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mesh: Mesh = v.mesh if v is MeshInstance3D else null
		if mesh == null: continue
		var places := [v.global_transform]
		if v is MultiMeshInstance3D:
			places = []
			for i in mini(v.multimesh.instance_count, 400): places.append(v.global_transform * v.multimesh.get_instance_transform(i))
		for s in mesh.get_surface_count():
			if mesh is ArrayMesh and mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES: continue
			var m: Material = v.material_override if v.material_override else (v.get_active_material(s) if v is MeshInstance3D else mesh.surface_get_material(s))
			if m is BaseMaterial3D and (m.transparency != 0 or m.no_depth_test): continue
			if m is ShaderMaterial and m.shader and m.shader.code.contains("ALPHA"): continue
			var both: bool = not (mesh is PrimitiveMesh) and ((m is BaseMaterial3D and m.cull_mode == BaseMaterial3D.CULL_DISABLED) or (m is ShaderMaterial and m.shader and m.shader.code.contains("cull_disabled")))
			var ar: Array = mesh.surface_get_arrays(s); var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var ix = ar[Mesh.ARRAY_INDEX]
			var n2: int = ix.size() if ix else vs.size()
			for t: Transform3D in places:
				var flip := -1.0 if t.basis.determinant() < 0.0 else 1.0
				for k in range(0, n2 - 2, 3):
					var A: Vector3 = t * vs[ix[k] if ix else k]; var B: Vector3 = t * vs[ix[k+1] if ix else k+1]; var C: Vector3 = t * vs[ix[k+2] if ix else k+2]
					var cr := (C - A).cross(B - A); var ar2 := cr.length()
					if ar2 < .03: continue
					var nn := cr / ar2 * flip
					count += 1
					for side in ([1.0, -1.0] if both else [1.0]):
						var nx: Vector3 = nn * side; var off := nx.dot(A)
						var key := Vector4i(roundi(nx.x*200), roundi(nx.y*200), roundi(nx.z*200), roundi(off*500))
						if not planes.has(key): planes[key] = []
						planes[key].append([v, s, m, A, B, C, nx])
	var found := {}
	for key in planes:
		var l: Array = planes[key]
		if l.size() < 2: continue
		var mats := {}
		for f in l: mats[f[2]] = true
		if mats.size() < 2: continue
		if l.size() > 9000: print("PART  skipped big plane ", key, " ", l.size()); continue
		var nx: Vector3 = l[0][6]; var ux := nx.cross(Vector3.UP if absf(nx.y) < .9 else Vector3.RIGHT).normalized(); var uy := nx.cross(ux)
		var flat := []
		for f in l:
			var pg := PackedVector2Array([Vector2(ux.dot(f[3]),uy.dot(f[3])),Vector2(ux.dot(f[4]),uy.dot(f[4])),Vector2(ux.dot(f[5]),uy.dot(f[5]))])
			if Geometry2D.is_polygon_clockwise(pg): pg.reverse()
			flat.append([pg, Rect2(pg[0], Vector2.ZERO).expand(pg[1]).expand(pg[2])])
		for i in l.size():
			for j in range(i+1, l.size()):
				if l[i][2] == l[j][2] or not flat[i][1].intersects(flat[j][1]): continue
				for piece in Geometry2D.intersect_polygons(flat[i][0], flat[j][0]):
					var ar3 := 0.0; var mid := Vector2.ZERO
					for c in piece.size(): ar3 += piece[c].cross(piece[(c+1)%piece.size()])*.5; mid += piece[c]/piece.size()
					if absf(ar3) < .005: continue
					var names := [str(game.level_root.get_path_to(l[i][0]))+"#"+str(l[i][1]), str(game.level_root.get_path_to(l[j][0]))+"#"+str(l[j][1])]; names.sort()
					var fk: String = "n%s=%.3f  %s  |  %s" % [nx.snapped(Vector3.ONE*.01), nx.dot(l[i][3]), names[0], names[1]]
					if not found.has(fk): found[fk] = [0.0, []]
					found[fk][0] += absf(ar3); found[fk][1].append(ux*mid.x + uy*mid.y + nx*nx.dot(l[i][3]) + nx*.03)
	var shown := []
	for fk in found:
		var best := 0.0; var where := Vector3.ZERO
		var pts: Array = found[fk][1]
		for p in pts.slice(0, 40):
			for e in eyes:
				var dist: float = p.distance_to(e)
				if dist > 22.0: continue
				if 1.0/dist > best and space.intersect_ray(PhysicsRayQueryParameters3D.create(e, p)).is_empty(): best = 1.0/dist; where = p
		if best > 0.0: shown.append([found[fk][0]*best*best, found[fk][0], 1.0/best, where, fk])
	shown.sort_custom(func(a,b): return a[0] > b[0])
	print("PART ", id, " faces ", count, " pairs ", found.size(), " seen ", shown.size(), " eyes ", eyes.size())
	for f in shown.slice(0, 60): print("PART  %.4f area %.2f from %.1f m at %s  %s" % [f[0], f[1], f[2], f[3].snapped(Vector3.ONE*.01), f[4]])
	print("ENDED"); OS.kill(OS.get_process_id())
