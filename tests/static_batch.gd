extends SceneTree

## Headless verification suite for scripts/static_batch.gd.
## Checks:
## 1. Collision bodies and CollisionShape3D counts stay identical before and after.
## 2. Script-dependent, meta/group/name-protected, dynamic, and roof/water nodes
##    survive intact.
## 3. Every batched instance sits where its original MeshInstance3D sat.
## 4. Dynamic state-change audit: loads Chapters I and III unbatched, drives big
##    chapter state transitions (gates, dam, bascule, trip-hammer, cistern, cage,
##    culvert/vault doors, bell toll, vessel dimming), records every visual node
##    that moves/hides/recolours/frees, and verifies NONE of them are batched.
## 5. Multi-chapter transitions (ch1 -> ch3 -> ch1 -> ch2, waited & rapid),
##    reload/restart parity, no double-batching, and isolation of other chapters.

const L = preload("res://scripts/level_builder.gd")
const Surfaces = preload("res://scripts/surfaces.gd")
const StaticBatch = preload("res://scripts/static_batch.gd")
const ChapterCourt = preload("res://scripts/chapters/chapter_1_court.gd")
const ChapterKiln = preload("res://scripts/chapters/chapter_3_kiln.gd")
const KilnWorks = preload("res://scripts/chapters/kiln_works.gd")

var failures: Array[String] = []


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("STATIC BATCH TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _count_collision(level: Node3D) -> Dictionary:
	var counts := {
		"static_body": 0,
		"rigid_body": 0,
		"char_body": 0,
		"anim_body": 0,
		"area": 0,
		"shapes": 0,
	}
	for n: Node in level.find_children("*", "", true, false):
		if n is StaticBody3D:
			counts.static_body += 1
		elif n is RigidBody3D:
			counts.rigid_body += 1
		elif n is CharacterBody3D:
			counts.char_body += 1
		elif n is AnimatableBody3D:
			counts.anim_body += 1
		elif n is Area3D:
			counts.area += 1
		elif n is CollisionShape3D:
			counts.shapes += 1
	return counts


func _collect_batch_origins(level: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	var holder := level.get_node_or_null(StaticBatch.BATCH_NODE_NAME)
	if holder == null:
		return out
	for c: Node in holder.get_children():
		var origins: Variant = c.get_meta(&"batch_origins", PackedVector3Array())
		if origins is PackedVector3Array:
			for p: Vector3 in origins:
				out.append(p)
	return out


func _origins_match_pool(batched: PackedVector3Array, pool: Array[Vector3], eps: float = 0.005) -> int:
	var used := PackedByteArray()
	used.resize(pool.size())
	var eps_sq := eps * eps
	var unmatched := 0
	for p: Vector3 in batched:
		var found := false
		for i in pool.size():
			if used[i] == 0 and pool[i].distance_squared_to(p) <= eps_sq:
				used[i] = 1
				found = true
				break
		if not found:
			unmatched += 1
	return unmatched


func _node_sig(level: Node3D, gi: GeometryInstance3D) -> String:
	var anc: Node = gi
	while anc != null and anc != level and String(anc.name).begins_with("@"):
		anc = anc.get_parent()
	var aname := "" if (anc == null or anc == level) else String(anc.name)
	var p := gi.global_position
	var mcls: String = (gi as MeshInstance3D).mesh.get_class() if (gi is MeshInstance3D and (gi as MeshInstance3D).mesh != null) else gi.get_class()
	return "%s|%s|%d,%d,%d" % [aname, mcls, roundi(p.x * 100.0), roundi(p.y * 100.0), roundi(p.z * 100.0)]


func _visual_state(level: Node3D) -> Array[Dictionary]:
	var snap: Array[Dictionary] = []
	var holder := level.get_node_or_null(StaticBatch.BATCH_NODE_NAME)
	for n: Node in level.find_children("*", "", true, false):
		if holder != null and (n == holder or holder.is_ancestor_of(n)):
			continue
		if not (n is MeshInstance3D or n is MultiMeshInstance3D):
			continue
		var gi := n as GeometryInstance3D
		var mat := gi.material_override
		var em := -1.0
		var col := Color.BLACK
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			em = sm.emission_energy_multiplier if sm.emission_enabled else 0.0
			col = sm.albedo_color
		snap.append({
			"node": gi,
			"sig": _node_sig(level, gi),
			"xf": gi.global_transform,
			"vis": gi.is_visible_in_tree(),
			"mat_id": mat.get_instance_id() if mat != null else 0,
			"em": em,
			"col": col,
		})
	return snap


func _diff_visual_state(before: Array[Dictionary]) -> Array[String]:
	var changed: Array[String] = []
	for rec: Dictionary in before:
		var gi: Variant = rec.node
		var sig: String = rec.sig
		if not is_instance_valid(gi) or not (gi as Node).is_inside_tree():
			changed.append(sig)
			continue
		var node := gi as GeometryInstance3D
		if node.is_visible_in_tree() != bool(rec.vis):
			changed.append(sig)
			continue
		if not node.global_transform.is_equal_approx(rec.xf):
			changed.append(sig)
			continue
		var mat := node.material_override
		var mid := mat.get_instance_id() if mat != null else 0
		if mid != int(rec.mat_id):
			changed.append(sig)
			continue
		if mat is StandardMaterial3D:
			var sm := mat as StandardMaterial3D
			var em := sm.emission_energy_multiplier if sm.emission_enabled else 0.0
			if not is_equal_approx(em, float(rec.em)) or not sm.albedo_color.is_equal_approx(rec.col):
				changed.append(sig)
	return changed


func _drive_chapter_state_changes(game, chap: String) -> void:
	var lr: Node3D = game.level_root
	var st: Dictionary = game._state()
	if chap == "ch1_court":
		st["gatehouse_open"] = true
		st["outer_arch_collapsed"] = true
		st["cistern_raised"] = true
		st["cage_dropped"] = true
		st["shortcut_open"] = true
		st["ward_vault_open"] = true
		st["culvert_gate_open"] = true
		st["culvert_ossuary_open"] = true
		st["gate_open"] = true
		st["keep_doors_open"] = true
		for _s in 8:
			ChapterCourt.step(game, 0.5)
		var ctx: Variant = lr.get_meta(&"court_ctx", {})
		if ctx is Dictionary:
			ChapterCourt._open_portcullis(game, st, ctx)
			ChapterCourt._sync_ward_vault(game, st, ctx, false)
			for key: String in ["bar", "outer_arch", "keep_door_l", "keep_door_r", "culvert_gate", "culvert_ossuary_grate"]:
				var n: Variant = (ctx as Dictionary).get(key)
				if n is Node3D and is_instance_valid(n):
					(n as Node3D).position.y += 1.5
		if is_instance_valid(game.gate):
			game.gate.position.y += 4.0
		if is_instance_valid(game.cistern_water_node):
			game.cistern_water_node.position.y = 1.45
		var cage := lr.find_child("suspended_cage", true, false) as Node3D
		if cage != null:
			cage.position.y -= 2.0
		var lm := lr.get_node_or_null("far_landmarks") as Node3D
		if lm != null:
			L.pulse_landmark_bell(lm, Color("ffd36a"), 6.5, 1.0)
	elif chap == "ch3_kiln":
		st["trough_flooded"] = true
		st["aqueduct_powered"] = true
		st["dam_broken"] = true
		st["key_forged"] = true
		st["gauntlet_triggered"] = true
		st["colossus_dead"] = true
		st["great_gate_open"] = true
		for _s in 8:
			KilnWorks.step(game, lr, st, 0.5)
		ChapterKiln._vessels_dark(lr)
		if is_instance_valid(game.great_gate_left):
			game.great_gate_left.rotation.y = -1.2
		if is_instance_valid(game.great_gate_right):
			game.great_gate_right.rotation.y = 1.2
		if is_instance_valid(game.slag_dam):
			game.slag_dam.visible = false
		if is_instance_valid(game.rising_slag_node):
			game.rising_slag_node.position.y = -0.14
		if is_instance_valid(game.ore_cart):
			game.ore_cart.position.z = -9.4


func _test_dynamic_state_audit(game, chap: String) -> void:
	# 1. Load fresh default state unbatched and discover every visual node that
	#    moves, hides/shows, recolours, or frees under the big state transitions.
	game.level_states.erase(chap)
	StaticBatch.enabled = false
	game._load_chapter(chap, true, false)
	await process_frame
	var snap_before := _visual_state(game.level_root)
	_drive_chapter_state_changes(game, chap)
	var dynamic_sigs := _diff_visual_state(snap_before)
	_check(dynamic_sigs.size() >= 25, "%s dynamic audit: expected >= 25 changed visuals, got %d" % [chap, dynamic_sigs.size()])

	# Count multiplicity of each signature among dynamic visuals.
	var want_counts := {}
	for sig: String in dynamic_sigs:
		want_counts[sig] = int(want_counts.get(sig, 0)) + 1

	# 2. Load fresh default state WITH StaticBatch enabled and verify NONE of
	#    those dynamic visual nodes were batched or removed.
	game.level_states.erase(chap)
	StaticBatch.enabled = true
	game._load_chapter(chap, true, false)
	await process_frame
	var lr: Node3D = game.level_root
	var snap_batched := _visual_state(lr)
	var have_counts := {}
	for rec: Dictionary in snap_batched:
		var sig: String = rec.sig
		have_counts[sig] = int(have_counts.get(sig, 0)) + 1
	var missing: Array[String] = []
	for sig: String in want_counts:
		if int(have_counts.get(sig, 0)) < int(want_counts[sig]):
			missing.append("%s (%d<%d)" % [sig, int(have_counts.get(sig, 0)), int(want_counts[sig])])
	_check(missing.is_empty(), "%s dynamic audit: %d moved/hidden/recoloured visuals were batched: %s" % [chap, missing.size(), str(missing.slice(0, 8))])

	# 3. Drive the exact same state changes after batching and verify every
	#    dynamic visual still moves/hides/recolours/frees identically.
	_drive_chapter_state_changes(game, chap)
	var changed_after := _diff_visual_state(snap_batched)
	var after_counts := {}
	for sig: String in changed_after:
		after_counts[sig] = int(after_counts.get(sig, 0)) + 1
	var unmoved := 0
	for sig: String in want_counts:
		if int(after_counts.get(sig, 0)) < int(want_counts[sig]):
			unmoved += int(want_counts[sig]) - int(after_counts.get(sig, 0))
	_check(unmoved == 0, "%s dynamic audit: all %d dynamic visuals still respond after batching (unmoved=%d)" % [chap, dynamic_sigs.size(), unmoved])
	game.level_states.erase(chap)


func _test_synthetic_unit() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var mats := {}
	Surfaces.setup(mats, rng)

	var level := Node3D.new()
	level.name = "SyntheticBatchLevel"
	root.add_child(level)

	# 16 varied-size non-colliding static dressing boxes in one 16 m chunk -> triggers MultiMesh batching.
	var expected_dense_origins: Array[Vector3] = []
	var expected_dense_aabbs: Array[AABB] = []
	for i in 16:
		var pos := Vector3(1.0 + float(i % 4) * 2.5, 1.5 + float(i / 4) * 0.2, 1.0 + float(i / 4) * 2.5)
		var sz := Vector3(1.2 + float(i) * 0.07, 2.2 + float(i % 3) * 0.3, 0.8)
		var prop := L.box(level, "dressing_%d" % i, pos, sz, mats.stone, false)
		var mi := prop.get_child(0) as MeshInstance3D
		expected_dense_origins.append(pos)
		expected_dense_aabbs.append(mi.global_transform * mi.get_aabb())

	# 3 colliding structural StaticBody3D walls -> unified in place, collision & bounds preserved.
	var sparse_mis: Array[MeshInstance3D] = []
	var sparse_aabbs: Array[AABB] = []
	for i in 3:
		var pos := Vector3(52.0 + float(i) * 3.0, 2.0, 4.0)
		var sz := Vector3(1.5 + float(i) * 0.4, 3.0, 0.6)
		var body := L.box(level, "wall_%d" % i, pos, sz, mats.stone, true)
		var mi := body.get_child(0) as MeshInstance3D
		sparse_mis.append(mi)
		sparse_aabbs.append(mi.global_transform * mi.get_aabb())

	# 4 tiny props (<= 0.30 m) with identical duplicate materials.
	var tiny_mis: Array[MeshInstance3D] = []
	for i in 4:
		var dup_mat := StandardMaterial3D.new()
		dup_mat.albedo_color = Color(0.5, 0.4, 0.3)
		dup_mat.roughness = 0.8
		var mi := MeshInstance3D.new()
		mi.name = "pebble_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 0.14, 0.16)
		mi.mesh = bm
		mi.material_override = dup_mat
		mi.position = Vector3(2.0 + float(i) * 0.5, 0.1, 2.0)
		level.add_child(mi)
		tiny_mis.append(mi)

	# Protected nodes that must never be merged or hidden.
	var meta_ref_body := L.box(level, "meta_referenced_pillar", Vector3(3, 1, 3), Vector3(1, 2, 1), mats.stone, true)
	level.set_meta(&"pillar_ref", meta_ref_body)

	var grouped_body := L.box(level, "grouped_block", Vector3(4, 1, 3), Vector3(1, 2, 1), mats.stone, true)
	grouped_body.add_to_group(&"puzzle_pieces")

	var named_bowl := L.box(level, "camp_bowl", Vector3(5, 1, 3), Vector3(0.5, 0.5, 0.5), mats.iron, false)
	var roof_body := L.box(level, "hall_roof", Vector3(6, 5, 3), Vector3(4, 0.5, 4), mats.dark, true)
	var dyn_body := RigidBody3D.new()
	dyn_body.name = "loose_crate"
	var dyn_mi := MeshInstance3D.new()
	dyn_mi.mesh = BoxMesh.new()
	dyn_mi.material_override = mats.timber
	dyn_body.add_child(dyn_mi)
	var dyn_col := CollisionShape3D.new()
	dyn_col.shape = BoxShape3D.new()
	dyn_body.add_child(dyn_col)
	level.add_child(dyn_body)

	var glass_mat := StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.7, 0.9, 1.0, 0.35)
	var glass_mi := MeshInstance3D.new()
	glass_mi.name = "window_pane"
	glass_mi.mesh = BoxMesh.new()
	glass_mi.material_override = glass_mat
	glass_mi.position = Vector3(2, 2, 2)
	level.add_child(glass_mi)

	Surfaces.dress_boxes(level)
	await process_frame

	var col_before := _count_collision(level)
	var sum1 := StaticBatch.apply(level)
	var col_after := _count_collision(level)

	_check(col_after == col_before, "synthetic: collision counts unchanged (%s vs %s)" % [col_after, col_before])
	_check(int(sum1.get("batches", 0)) >= 1, "synthetic: created >= 1 MultiMesh batch (got %s)" % str(sum1))
	_check(int(sum1.get("meshes_batched", 0)) == 16, "synthetic: batched all 16 dense walls (got %d)" % int(sum1.get("meshes_batched", 0)))
	_check(int(sum1.get("materials_shared", 0)) >= 3, "synthetic: shared duplicate materials (got %d)" % int(sum1.get("materials_shared", 0)))
	_check(int(sum1.get("small_shadows_off", 0)) >= 4, "synthetic: disabled shadows on tiny props (got %d)" % int(sum1.get("small_shadows_off", 0)))

	var holder := level.get_node_or_null(StaticBatch.BATCH_NODE_NAME)
	_check(holder != null and holder.get_child_count() >= 1, "synthetic: _static_batch holder created")
	var batched_origins := _collect_batch_origins(level)
	_check(batched_origins.size() == 16, "synthetic: 16 batched origins recorded (got %d)" % batched_origins.size())
	_check(_origins_match_pool(batched_origins, expected_dense_origins, 0.001) == 0, "synthetic: every batched instance matches an original position")
	if holder != null and holder.get_child_count() == 1:
		var mmi := holder.get_child(0) as MultiMeshInstance3D
		_check(mmi != null, "synthetic: batch child is MultiMeshInstance3D")
		if mmi != null:
			var caabb := mmi.custom_aabb.grow(0.01)
			for ab in expected_dense_aabbs:
				_check(caabb.encloses(ab), "synthetic: batch custom_aabb encloses original AABB")

	for i in sparse_mis.size():
		var mi := sparse_mis[i]
		_check(is_instance_valid(mi), "synthetic: sparse mesh %d still valid" % i)
		if is_instance_valid(mi):
			var ab := mi.global_transform * mi.get_aabb()
			_check(ab.position.is_equal_approx(sparse_aabbs[i].position) and ab.size.is_equal_approx(sparse_aabbs[i].size),
				"synthetic: sparse unified mesh %d kept exact world bounds" % i)

	var shared_tiny_mat: Material = tiny_mis[0].material_override
	for i in tiny_mis.size():
		_check(tiny_mis[i].cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "synthetic: tiny prop %d shadow off" % i)
		_check(tiny_mis[i].material_override == shared_tiny_mat, "synthetic: tiny prop %d shares canonical material" % i)

	_check(meta_ref_body.find_children("*", "MeshInstance3D", true, false).size() == 1, "synthetic: meta-referenced node untouched")
	_check(grouped_body.find_children("*", "MeshInstance3D", true, false).size() == 1, "synthetic: grouped node untouched")
	_check(named_bowl.find_children("*", "MeshInstance3D", true, false).size() == 1, "synthetic: protected-name node untouched")
	_check(roof_body.find_children("*", "MeshInstance3D", true, false).size() == 1, "synthetic: _roof node untouched")
	_check(dyn_body.find_children("*", "MeshInstance3D", true, false).size() == 1, "synthetic: RigidBody3D untouched")
	_check(is_instance_valid(glass_mi) and glass_mi.get_parent() == level, "synthetic: transparent mesh untouched")

	var nodes_before_2nd := level.find_children("*", "", true, false).size()
	var batches_before_2nd := holder.get_child_count() if holder else 0
	var sum2 := StaticBatch.apply(level)
	var nodes_after_2nd := level.find_children("*", "", true, false).size()
	var batches_after_2nd := holder.get_child_count() if holder else 0
	_check(nodes_after_2nd == nodes_before_2nd, "synthetic: second apply did not change node count (%d vs %d)" % [nodes_after_2nd, nodes_before_2nd])
	_check(batches_after_2nd == batches_before_2nd, "synthetic: second apply did not add batches (%d vs %d)" % [batches_after_2nd, batches_before_2nd])
	_check(int(sum2.get("meshes_batched", -1)) == int(sum1.get("meshes_batched", -2)), "synthetic: second apply returned cached summary")

	level.free()


func _verify_chapter_before_after(game, chap: String) -> Dictionary:
	StaticBatch.enabled = false
	game._load_chapter(chap, true, false)
	await process_frame
	var lr: Node3D = game.level_root
	_check(lr.get_node_or_null(StaticBatch.BATCH_NODE_NAME) == null, "%s: no _static_batch when disabled" % chap)

	var col_before := _count_collision(lr)
	var pre_mi_positions: Array[Vector3] = []
	var level_inv := lr.global_transform.affine_inverse()
	for n: Node in lr.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null:
			pre_mi_positions.append((level_inv * mi.global_transform).origin)

	StaticBatch.enabled = true
	var sum := StaticBatch.apply(lr)
	var col_after := _count_collision(lr)
	_check(col_after == col_before, "%s: collision counts identical before/after (%s vs %s)" % [chap, col_after, col_before])
	_check(int(sum.get("batches", 0)) >= 10, "%s: created real batches (got %d)" % [chap, int(sum.get("batches", 0))])
	_check(int(sum.get("meshes_batched", 0)) >= 200, "%s: batched >= 200 static meshes (got %d)" % [chap, int(sum.get("meshes_batched", 0))])

	var batched_origins := _collect_batch_origins(lr)
	_check(batched_origins.size() == int(sum.get("meshes_batched", 0)),
		"%s: headless batch origins count matches meshes_batched (%d vs %d)" % [chap, batched_origins.size(), int(sum.get("meshes_batched", 0))])
	var unmatched := _origins_match_pool(batched_origins, pre_mi_positions, 0.005)
	_check(unmatched == 0, "%s: all %d batched instances sit where original meshes sat (unmatched=%d)" % [chap, batched_origins.size(), unmatched])

	var holder := lr.get_node_or_null(StaticBatch.BATCH_NODE_NAME)
	var bcount_1 := holder.get_child_count() if holder else 0
	var all_nodes_1 := lr.find_children("*", "", true, false).size()
	var sum_again := StaticBatch.apply(lr)
	var bcount_2 := holder.get_child_count() if holder else 0
	var all_nodes_2 := lr.find_children("*", "", true, false).size()
	_check(bcount_2 == bcount_1 and all_nodes_2 == all_nodes_1,
		"%s: applying StaticBatch twice leaves tree untouched (%d->%d batches, %d->%d nodes)" % [chap, bcount_1, bcount_2, all_nodes_1, all_nodes_2])
	_check(int(sum_again.get("meshes_batched", -1)) == int(sum.get("meshes_batched", -2)), "%s: second apply returns same summary" % chap)

	if chap == "ch1_court":
		for path: String in [
			"camp_bowl", "torin_rhyme_slate", "torin_rhyme_slate/slate_board",
			"torin_rhyme_slate/chalk_stub", "far_landmarks",
			"far_landmarks/upper_city/upper_city_cliff",
			"far_landmarks/drowned_lower_ward/drowned_water",
			"far_landmarks/drowned_lower_ward/drowned_water_bed",
		]:
			_check(lr.get_node_or_null(path) != null, "ch1_court: script-dependent path exists: %s" % path)
		for name_id: String in [
			"gatehouse_bar", "cistern_water", "rushing_water_channel",
			"court_culvert_gate", "culvert_ossuary_grate", "ward_vault_slab",
			"ward_vault_padlock", "hanging_iron_chain",
		]:
			_check(lr.find_child(name_id, true, false) != null, "ch1_court: script-dependent node exists: %s" % name_id)
		_check(is_instance_valid(game.gate), "ch1_court: game.gate valid")
		_check(not game.enemies.is_empty(), "ch1_court: enemies present")
		for e in game.enemies:
			_check(is_instance_valid(e), "ch1_court: enemy valid")
	elif chap == "ch3_kiln":
		for name_id: String in [
			"fresh_pour_rack", "rack_w0", "rack_w1", "rack_w2", "rack_w3",
			"rack_e0", "rack_e1", "rack_e2", "rack_e3",
			"bascule_leaf_west", "bascule_leaf_east",
			"trip_hammer_head", "trip_hammer_governor",
			"kiln_impressions", "cauldron_0", "cauldron_1", "far_landmarks",
		]:
			_check(lr.find_child(name_id, true, false) != null, "ch3_kiln: script-dependent node exists: %s" % name_id)
		var racks: Variant = lr.get_meta(&"kiln_racks", [])
		_check(racks is Array and (racks as Array).size() == 9, "ch3_kiln: all 9 kiln_racks valid")
		for r: Variant in racks:
			_check(is_instance_valid(r), "ch3_kiln: rack node valid")
			var rn := r as Node3D
			if rn != null:
				_check(rn.get_node_or_null("rack_collider") != null, "ch3_kiln: %s collider intact" % rn.name)
				_check(rn.get_node_or_null("name_vessels") != null, "ch3_kiln: %s name_vessels intact" % rn.name)
				_check(rn.get_node_or_null("rack_glow") != null, "ch3_kiln: %s rack_glow intact" % rn.name)
		var rw0 := lr.find_child("rack_w0", true, false)
		_check(rw0 != null and rw0.get_node_or_null("register") != null and rw0.get_node_or_null("family") != null,
			"ch3_kiln: hesk_vigil register/family labels intact on rack_w0")
		_check(is_instance_valid(game.great_gate_left) and is_instance_valid(game.great_gate_right), "ch3_kiln: great gate leaves valid")

	return {
		"col": col_after,
		"batches": int(sum.get("batches", 0)),
		"meshes_batched": int(sum.get("meshes_batched", 0)),
		"unified_in_place": int(sum.get("unified_in_place", 0)),
	}


func _snapshot_loaded(game, chap: String) -> Dictionary:
	game._load_chapter(chap, true, false)
	var lr: Node3D = game.level_root
	var sum: Dictionary = lr.get_meta(StaticBatch.META_DONE, {})
	return {
		"col": _count_collision(lr),
		"batches": int(sum.get("batches", 0)),
		"meshes_batched": int(sum.get("meshes_batched", 0)),
		"unified_in_place": int(sum.get("unified_in_place", 0)),
	}


func _run() -> void:
	await _test_synthetic_unit()

	var game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	for _i in 4:
		await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	if is_instance_valid(game.pause_menu):
		game.pause_menu.close_menu()

	var ch1_base := await _verify_chapter_before_after(game, "ch1_court")
	var ch3_base := await _verify_chapter_before_after(game, "ch3_kiln")

	# Dynamic state-change audit: nothing that moves, hides, recolours or frees is batched.
	await _test_dynamic_state_audit(game, "ch1_court")
	await _test_dynamic_state_audit(game, "ch3_kiln")

	# Multi-chapter reload/restart transitions: ch1 -> ch3 -> ch1 -> ch2 (waited & rapid).
	var ch1_t := _snapshot_loaded(game, "ch1_court")
	await process_frame
	_check(ch1_t == ch1_base, "ch1_court: reload rebuilt identically (%s vs %s)" % [ch1_t, ch1_base])

	var ch3_t := _snapshot_loaded(game, "ch3_kiln")
	await process_frame
	_check(ch3_t == ch3_base, "ch3_kiln: transition rebuilt identically (%s vs %s)" % [ch3_t, ch3_base])

	var ch1_restart := _snapshot_loaded(game, "ch1_court")
	await process_frame
	_check(ch1_restart == ch1_base, "ch1_court: restart rebuilt identically (%s vs %s)" % [ch1_restart, ch1_base])

	game._load_chapter("ch2_tower", true, false)
	await process_frame
	_check(game.level_root.get_node_or_null(StaticBatch.BATCH_NODE_NAME) == null, "ch2_tower: other chapters stay unbatched")

	# Rapid back-to-back transitions without awaiting a frame between loads.
	for chap: String in ["ch1_court", "ch3_kiln", "ch1_court", "ch2_tower"]:
		game._load_chapter(chap, true, false)
	await process_frame
	_check(game.level_root.get_node_or_null(StaticBatch.BATCH_NODE_NAME) == null, "rapid transition ends cleanly on ch2_tower")

	# Final ch1 load immediately followed by shutdown (verifies clean retired-node flush).
	game._load_chapter("ch1_court", true, false)
	if is_instance_valid(game.audio_3d):
		game.audio_3d.stop_all()
	for _i in 2:
		await process_frame
	game.free()
	_check(StaticBatch._retired_nodes.is_empty(), "shutdown: no retired nodes left pending")
	for _i in 2:
		await process_frame

	if not failures.is_empty():
		printerr("STATIC BATCH FAILED (%d): %s" % [failures.size(), str(failures)])
		quit(1)
		return
	print("STATIC BATCH PASS: synthetic + ch1_court (%s) + ch3_kiln (%s) + dynamic state audit + ch1->ch3->ch1->ch2 waited/rapid + idempotency + isolation" % [ch1_base, ch3_base])
	quit(0)
