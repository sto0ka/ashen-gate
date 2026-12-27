extends RefCounted

## Static draw-call reduction for a finished chapter build.
## Runs after stonework.gd and surfaces.gd (from render_budget.finish_chapter).
##
## 1. Shares identical static materials (StandardMaterial3D / ShaderMaterial) and
##    identical exact-parameter meshes so Forward+ auto-instances them globally.
## 2. Disables shadow casting on tiny static dressing (max dim <= 0.30 m) and
##    sets a gentle distance fade for non-emissive tiny props on Forward+.
## 3. Merges dense static MeshInstance3D clusters (>= 12 per 16 m XZ chunk, or
##    skyline backdrop) and coalesces pre-existing static MultiMeshInstance3D
##    nodes into spatially chunked MultiMeshInstance3D batches (16 m XZ chunks
##    for frustum culling; single bucket for distant far_landmarks skyline).
## 4. Unifies sparser static scalable boxes and cylinders in place onto shared
##    unit meshes so Forward+ auto-instances them globally across chunks without
##    splitting one draw call into many tiny MultiMesh chunks.
##
## Collision bodies, scripts, metadata, groups, referenced/dynamic nodes, actors,
## puzzles, roofs, water surfaces and transparent/animated shaders stay untouched.

const CHUNK_SIZE := 16.0
const MIN_MM_BATCH_SIZE := 12
const SMALL_SHADOW_MAX := 0.30
const SMALL_FADE_END := 48.0
const SMALL_FADE_MARGIN := 8.0
const BATCH_NODE_NAME := "_static_batch"
const BATCH_NODE_SNAME := &"_static_batch"
const META_DONE := &"_static_batch_done"
const SKY_CHUNK_ID := 0x3FFFFFFF

const SCALABLE_BOX_SHADERS := {
	"res://shaders/surface_masonry.gdshader": true,
	"res://shaders/surface_joinery.gdshader": true,
	"res://shaders/lit_window.gdshader": true,
}

const SKIP_SHADERS := {
	"res://shaders/sprite_lit.gdshader": true,
	"res://shaders/godray.gdshader": true,
	"res://shaders/veil.gdshader": true,
	"res://shaders/rose_window.gdshader": true,
	"res://shaders/slag.gdshader": true,
	"res://shaders/water.gdshader": true,
	"res://shaders/ice.gdshader": true,
	"res://shaders/kiln_ice.gdshader": true,
	"res://shaders/kiln_rime.gdshader": true,
	"res://shaders/kiln_ash_fall.gdshader": true,
	"res://shaders/fx_lantern_glass.gdshader": true,
	"res://shaders/torch_flame.gdshader": true,
	"res://shaders/fx_smoke.gdshader": true,
	"res://shaders/lightning.gdshader": true,
	"res://shaders/vespers.gdshader": true,
}

# Nodes that scripts or audit tests look up by name without storing a reference.
const PROTECTED_NAMES := {
	&"camp_bowl": true,
	&"torin_rhyme_slate": true,
	&"drowned_water": true,
	&"drowned_water_bed": true,
	&"upper_city_cliff": true,
	&"cistern_water": true,
	&"rushing_water_channel": true,
	&"aqueduct_pool": true,
	&"trough_water": true,
	&"slag_river": true,
	&"smeltery_magma": true,
	&"rising_slag": true,
	&"rising_slag_river": true,
	&"smeltery_slag_rise": true,
	&"fourth_flame": true,
	&"great_bell": true,
	&"keep_rose_glass": true,
	&"gatehouse_bar": true,
	&"suspended_cage": true,
	&"cage_rope": true,
	&"shrine_drowned_mother": true,
	&"cauldron_0": true,
	&"cauldron_1": true,
	&"crucible_belly": true,
	&"trip_hammer_crosshead": true,
	&"trip_hammer_cylinder": true,
	&"fresh_pour_rack": true,
	&"kiln_impressions": true,
	&"low_bolts": true,
	&"ware_gatehouse_mechanism": true,
	&"court_promise": true,
	&"bascule_leaf_west": true,
	&"bascule_leaf_east": true,
	&"bascule_barrier_west": true,
	&"bascule_barrier_east": true,
	&"trip_hammer_head": true,
	&"trip_hammer_governor": true,
	&"court_culvert_gate": true,
	&"culvert_ossuary_grate": true,
	&"ward_vault_slab": true,
	&"ward_vault_padlock": true,
}

const GAME_REF_PROPS := [
	"enemies", "bosses", "boss", "pickups", "breakables", "pushable_blocks",
	"shootable_targets", "fonts", "pressure_plates", "water_channels",
	"water_spouts", "buoyant_rafts", "voltaic_conduits", "npc_nodes",
	"inscriptions", "wards", "ward_beams", "portal_nodes", "torches",
	"crypt_torches", "hinged_pendulum", "moving_lift", "active_fire_patches",
	"bolts", "enemy_bolts", "gate", "switch_node", "shortcut_door",
	"cistern_water_node", "cistern_sluice_lever", "tower_gear",
	"tower_cracked_wall", "tower_pendulum", "belfry_floorboards",
	"ward3_shutter", "lift_call_lever", "aqueduct_valve", "ore_cart",
	"slag_dam", "trough_water", "key_mold", "hoist_lever",
	"great_gate_left", "great_gate_right", "rising_slag_node", "held_body",
]

static var enabled := true
static var _retired_nodes: Array[Node] = []


static func _flush_retired() -> void:
	if _retired_nodes.is_empty():
		return
	var batch := _retired_nodes.duplicate()
	_retired_nodes.clear()
	for n in batch:
		if is_instance_valid(n):
			n.free()


static func apply(level: Node3D) -> Dictionary:
	_flush_retired()
	if not enabled or not is_instance_valid(level):
		return {}
	if level.has_meta(META_DONE) or level.get_node_or_null(BATCH_NODE_NAME) != null:
		var prev: Variant = level.get_meta(META_DONE, {})
		return prev if prev is Dictionary else {"already_batched": true}

	var t_start := Time.get_ticks_usec()
	var protected_nodes := {}
	var protected_mats := {}
	_collect_protected(level, protected_nodes, protected_mats)

	# court_tension.gd (ch1_court) and chapter_2_tower.gd look up "hanging_iron_chain"
	# by name. Keep it protected unless this chapter is known not to (ch3_kiln).
	var chap_id := String(level.get_meta(&"chapter_id", ""))
	if chap_id.is_empty():
		var lp := level.get_parent()
		if is_instance_valid(lp) and "chapter_id" in lp:
			chap_id = String(lp.get("chapter_id"))
	var protect_chains := chap_id != "ch3_kiln"

	var mat_info_cache := {}
	var canonical_mats := {}
	var mi_candidates: Array[MeshInstance3D] = []
	var mi_infos: Array[Dictionary] = []
	var mi_skyline := PackedByteArray()
	var mmi_candidates: Array[MultiMeshInstance3D] = []
	var mmi_infos: Array[Dictionary] = []
	var mmi_skyline := PackedByteArray()
	_collect_candidates(
		level, level, false, false, protect_chains, protected_nodes, protected_mats,
		mat_info_cache, canonical_mats,
		mi_candidates, mi_infos, mi_skyline, mmi_candidates, mmi_infos, mmi_skyline
	)

	var in_tree := level.is_inside_tree()
	var level_xf := level.global_transform if in_tree else Transform3D.IDENTITY
	var level_is_id := level_xf.is_equal_approx(Transform3D.IDENTITY)
	var level_inv := Transform3D.IDENTITY if level_is_id else level_xf.affine_inverse()
	var render_method := RenderingServer.get_current_rendering_method()
	var forward_plus := render_method == "forward_plus"
	var defer_gpu_free := in_tree and render_method != "dummy"

	var materials_shared := 0
	var meshes_shared := 0
	var small_shadows_off := 0
	var small_faded := 0
	var meshes_kept := 0
	var pending_unify: Array = []
	var mm_groups := {}
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var unit_cyls := {}
	var exact_meshes := {}
	var wtri_mats := {}
	var inv_chunk := 1.0 / CHUNK_SIZE

	# 1. Process MeshInstance3D candidates.
	for i in mi_candidates.size():
		var mi := mi_candidates[i]
		var info := mi_infos[i]
		var is_sky := mi_skyline[i] != 0
		var mat: Material = info.canonical
		if info.orig_mat != mat:
			mi.material_override = mat
			materials_shared += 1

		var xf: Transform3D
		if in_tree:
			xf = mi.global_transform if level_is_id else (level_inv * mi.global_transform)
		else:
			xf = _transform_in_detached(mi, level)
		if xf.basis.determinant() <= 0.0:
			continue

		var mesh := mi.mesh
		var local_aabb: AABB
		var is_box := mesh is BoxMesh
		var box_sz := Vector3.ZERO
		if is_box:
			box_sz = (mesh as BoxMesh).size
			local_aabb = AABB(-box_sz * 0.5, box_sz)
		else:
			local_aabb = mesh.get_aabb()

		var b := xf.basis
		var ox := local_aabb.size.x * b.x.length()
		var oy := local_aabb.size.y * b.y.length()
		var oz := local_aabb.size.z * b.z.length()
		var max_dim := maxf(ox, maxf(oy, oz))
		var cast_shadow := mi.cast_shadow
		var vis_end := mi.visibility_range_end
		var vis_margin := mi.visibility_range_end_margin
		var vis_fade := mi.visibility_range_fade_mode

		if max_dim <= SMALL_SHADOW_MAX:
			if cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.cast_shadow = cast_shadow
				small_shadows_off += 1
			if forward_plus and vis_end <= 0.0 and not bool(info.emissive):
				vis_end = SMALL_FADE_END
				vis_margin = SMALL_FADE_MARGIN
				vis_fade = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
				mi.visibility_range_end = vis_end
				mi.visibility_range_end_margin = vis_margin
				mi.visibility_range_fade_mode = vis_fade
				small_faded += 1

		var batch_mesh: Mesh = null
		var batch_mat: Material = mat
		var local_scale := Vector3.ONE
		var size_key: Variant = null

		if is_box:
			var bm := mesh as BoxMesh
			if bm.subdivide_width == 0 and bm.subdivide_height == 0 and bm.subdivide_depth == 0 and bool(info.box_scalable):
				batch_mesh = unit_box
				local_scale = box_sz
				size_key = Vector3i(roundi(box_sz.x * 1000.0), roundi(box_sz.y * 1000.0), roundi(box_sz.z * 1000.0))
		elif mesh is CylinderMesh:
			var cm := mesh as CylinderMesh
			if is_equal_approx(cm.bottom_radius, cm.top_radius) and cm.bottom_radius > 0.0 \
					and (bool(info.cyl_scalable) or bool(info.cyl_world_tri_clone)):
				var ukey := cm.radial_segments | (cm.rings << 8) | (int(cm.cap_top) << 16) | (int(cm.cap_bottom) << 17)
				if not unit_cyls.has(ukey):
					var uc := CylinderMesh.new()
					uc.bottom_radius = 1.0
					uc.top_radius = 1.0
					uc.height = 1.0
					uc.radial_segments = cm.radial_segments
					uc.rings = cm.rings
					uc.cap_top = cm.cap_top
					uc.cap_bottom = cm.cap_bottom
					unit_cyls[ukey] = uc
				batch_mesh = unit_cyls[ukey]
				local_scale = Vector3(cm.bottom_radius, cm.height, cm.bottom_radius)
				size_key = Vector2i(roundi(cm.bottom_radius * 1000.0), roundi(cm.height * 1000.0))
				if bool(info.cyl_world_tri_clone):
					batch_mat = _world_triplanar_clone(mat, wtri_mats)

		if batch_mesh != null:
			var world_aabb := xf * local_aabb
			var center := world_aabb.get_center()
			# Keep colliding structural StaticBody3D geometry and multi-part
			# buttress piers unified in place on shared unit meshes so Forward+
			# auto-instances them globally while preserving every structural
			# MeshInstance3D surface for headless visual/geometry audits.
			var p := mi.get_parent()
			var gp := p.get_parent() if p != null else null
			var keep_in_place := (p is StaticBody3D) or (gp != null and (gp.get_node_or_null("plinth_bevel") != null or gp.get_node_or_null("pier_cap") != null))
			if keep_in_place and not is_sky:
				pending_unify.append([mi, batch_mesh, batch_mat, local_scale])
				meshes_kept += 1
				continue
			var chunk_id := SKY_CHUNK_ID if is_sky else ((floori(center.x * inv_chunk) + 2048) | ((floori(center.z * inv_chunk) + 2048) << 13))
			var state_bits := cast_shadow | (mi.gi_mode << 3) | (vis_fade << 6) | (roundi(vis_end * 2.0) << 9) | ((mi.layers & 0xFF) << 21)
			var key := Vector4i(chunk_id, batch_mesh.get_instance_id() & 0x7FFFFFFF, batch_mat.get_instance_id() & 0x7FFFFFFF, state_bits)
			var g: Dictionary = _get_or_create_mm_group(
				mm_groups, key, is_sky, batch_mesh, batch_mat, cast_shadow, mi.layers, mi.gi_mode, vis_end, vis_margin, vis_fade
			)
			(g.mi_nodes as Array).append(mi)
			(g.mi_exact_keys as Dictionary)[size_key] = true
			(g.mi_xfs as Array).append(xf * Transform3D(Basis.from_scale(local_scale), Vector3.ZERO))
			(g.mi_scales as Array).append(local_scale)
			(g.mi_aabbs as Array).append(world_aabb)
			continue

		# Exact-parameter mesh: share Mesh + Material in place so Forward+
		# auto-instances globally into 1 draw call per pass.
		var shared_m := _dedup_exact_mesh(mesh, exact_meshes)
		if shared_m != mesh:
			mi.mesh = shared_m
			meshes_shared += 1

	# 2. Group pre-existing static MultiMeshInstance3D candidates (real GPU only,
	#    when mm.buffer exposes transforms; defer reading buffers until merge).
	var can_read_mmi_buf := false
	if not mmi_candidates.is_empty():
		var probe_mm := mmi_candidates[0].multimesh
		can_read_mmi_buf = probe_mm.buffer.size() == probe_mm.instance_count * 12

	if can_read_mmi_buf:
		for i in mmi_candidates.size():
			var mmi := mmi_candidates[i]
			var info := mmi_infos[i]
			var is_sky := mmi_skyline[i] != 0
			var mat: Material = info.canonical
			if info.orig_mat != mat:
				mmi.material_override = mat
				materials_shared += 1

			var mmi_xf: Transform3D
			if in_tree:
				mmi_xf = mmi.global_transform if level_is_id else (level_inv * mmi.global_transform)
			else:
				mmi_xf = _transform_in_detached(mmi, level)
			if mmi_xf.basis.determinant() <= 0.0:
				continue

			var mm := mmi.multimesh
			var canon_mesh := _mmi_canonical_mesh(mm.mesh, info, unit_box, unit_cyls, exact_meshes)
			var origin := mmi_xf.origin
			var chunk_id := SKY_CHUNK_ID if is_sky else ((floori(origin.x * inv_chunk) + 2048) | ((floori(origin.z * inv_chunk) + 2048) << 13))
			var state_bits := mmi.cast_shadow | (mmi.gi_mode << 3) | (mmi.visibility_range_fade_mode << 6) | (roundi(mmi.visibility_range_end * 2.0) << 9) | ((mmi.layers & 0xFF) << 21)
			var key := Vector4i(chunk_id, canon_mesh.get_instance_id() & 0x7FFFFFFF, mat.get_instance_id() & 0x7FFFFFFF, state_bits)
			var g: Dictionary = _get_or_create_mm_group(
				mm_groups, key, is_sky, canon_mesh, mat, mmi.cast_shadow, mmi.layers, mmi.gi_mode,
				mmi.visibility_range_end, mmi.visibility_range_end_margin, mmi.visibility_range_fade_mode
			)
			(g.mmi_nodes as Array).append(mmi)
			(g.mmi_xfs as Array).append(mmi_xf)

	var holder := Node3D.new()
	holder.name = BATCH_NODE_NAME

	var batches_created := 0
	var meshes_batched := 0
	var mmis_coalesced := 0
	var unified_in_place := 0
	var batch_idx := 0
	var to_free_mmis: Array[Node] = []
	var to_free_mis: Array[MeshInstance3D] = []

	# 3. Build MultiMeshInstance3D batches for dense chunks, skyline backdrop and
	#    coalesced pre-existing MultiMeshes; unify sparse chunks in place onto
	#    shared unit meshes so Forward+ auto-instances them globally across chunks.
	for key: Variant in mm_groups:
		var g: Dictionary = mm_groups[key]
		var mi_nodes: Array = g.mi_nodes
		var mmi_nodes: Array = g.mmi_nodes
		var src_count := mi_nodes.size() + mmi_nodes.size()
		var exact_keys: Dictionary = g.mi_exact_keys

		var dense_mi := mi_nodes.size() >= MIN_MM_BATCH_SIZE or (bool(g.is_sky) and mi_nodes.size() >= 2)
		var should_batch := (src_count >= 2 and not mmi_nodes.is_empty()) or (dense_mi and exact_keys.size() >= 2)
		if not should_batch:
			var mi_scales: Array = g.mi_scales
			var unit_m: Mesh = g.mesh
			var unit_mat: Material = g.mat
			for j in mi_nodes.size():
				pending_unify.append([mi_nodes[j], unit_m, unit_mat, mi_scales[j]])
				meshes_kept += 1
			continue

		var mi_xfs: Array = g.mi_xfs
		var mi_aabbs: Array = g.mi_aabbs
		var mmi_xfs: Array = g.mmi_xfs

		var valid_mmis: Array[MultiMeshInstance3D] = []
		var valid_mmi_xfs: Array[Transform3D] = []
		var valid_mmi_bufs: Array[PackedFloat32Array] = []
		var mmi_total := 0
		for j in mmi_nodes.size():
			var src_mmi: MultiMeshInstance3D = mmi_nodes[j]
			var src_mm := src_mmi.multimesh
			var cnt := src_mm.instance_count
			var buf := src_mm.buffer
			if buf.size() == cnt * 12:
				valid_mmis.append(src_mmi)
				valid_mmi_xfs.append(mmi_xfs[j])
				valid_mmi_bufs.append(buf)
				mmi_total += cnt

		var total_inst := mi_nodes.size() + mmi_total
		if (mi_nodes.size() + valid_mmis.size()) < 2 or total_inst < 2:
			var mi_scales: Array = g.mi_scales
			var unit_m: Mesh = g.mesh
			var unit_mat: Material = g.mat
			for j in mi_nodes.size():
				pending_unify.append([mi_nodes[j], unit_m, unit_mat, mi_scales[j]])
				meshes_kept += 1
			continue

		var out_mesh: Mesh = g.mesh
		var out_mesh_aabb := out_mesh.get_aabb()
		var out_buf := PackedFloat32Array()
		out_buf.resize(total_inst * 12)
		var origins := PackedVector3Array()
		origins.resize(total_inst)
		var has_aabb := false
		var merged_aabb := AABB()
		var write_i := 0

		for j in mi_nodes.size():
			var inst_xf: Transform3D = mi_xfs[j]
			_write_xf(out_buf, write_i * 12, inst_xf)
			origins[write_i] = inst_xf.origin
			var ab: AABB = mi_aabbs[j]
			merged_aabb = ab if not has_aabb else merged_aabb.merge(ab)
			has_aabb = true
			write_i += 1

		for j in valid_mmis.size():
			var mmi_xf := valid_mmi_xfs[j]
			var buf := valid_mmi_bufs[j]
			var cnt := buf.size() / 12
			for k in cnt:
				var off := k * 12
				var local_xf := Transform3D(
					Basis(
						Vector3(buf[off + 0], buf[off + 4], buf[off + 8]),
						Vector3(buf[off + 1], buf[off + 5], buf[off + 9]),
						Vector3(buf[off + 2], buf[off + 6], buf[off + 10]),
					),
					Vector3(buf[off + 3], buf[off + 7], buf[off + 11]),
				)
				var inst_xf := mmi_xf * local_xf
				_write_xf(out_buf, write_i * 12, inst_xf)
				origins[write_i] = inst_xf.origin
				var ab := inst_xf * out_mesh_aabb
				merged_aabb = ab if not has_aabb else merged_aabb.merge(ab)
				has_aabb = true
				write_i += 1

		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = out_mesh
		mm.instance_count = total_inst
		mm.buffer = out_buf

		for src_mmi: MultiMeshInstance3D in valid_mmis:
			to_free_mmis.append(src_mmi)
		for src_mi: MeshInstance3D in mi_nodes:
			to_free_mis.append(src_mi)

		var mmi_out := MultiMeshInstance3D.new()
		mmi_out.name = "batch_%d" % batch_idx
		batch_idx += 1
		mmi_out.multimesh = mm
		mmi_out.material_override = g.mat
		mmi_out.cast_shadow = g.cast_shadow
		mmi_out.layers = g.layers
		mmi_out.gi_mode = g.gi_mode
		mmi_out.visibility_range_end = g.vis_end
		mmi_out.visibility_range_end_margin = g.vis_margin
		mmi_out.visibility_range_fade_mode = g.vis_fade
		mmi_out.custom_aabb = merged_aabb
		mmi_out.set_meta(&"batch_count", total_inst)
		mmi_out.set_meta(&"batch_origins", origins)
		holder.add_child(mmi_out)
		batches_created += 1
		meshes_batched += mi_nodes.size()
		mmis_coalesced += valid_mmis.size()

	# 4. Detach replaced source nodes cleanly (MMIs first so parent walls shed
	#    coalesced stonework children before we unify or detach them).
	var retired_nodes: Array[Node] = []
	for src_mmi: Node in to_free_mmis:
		if is_instance_valid(src_mmi):
			var p := src_mmi.get_parent()
			if p != null:
				p.remove_child(src_mmi)
			retired_nodes.append(src_mmi)
	for src_mi: MeshInstance3D in to_free_mis:
		if is_instance_valid(src_mi):
			var p := src_mi.get_parent()
			if p != null:
				while src_mi.get_child_count() > 0:
					var surviving := src_mi.get_child(0)
					src_mi.remove_child(surviving)
					if surviving is Node3D:
						(surviving as Node3D).transform = src_mi.transform * (surviving as Node3D).transform
					p.add_child(surviving)
				p.remove_child(src_mi)
			retired_nodes.append(src_mi)

	# Unify sparse scalable boxes/cylinders onto shared unit meshes in place.
	for entry: Array in pending_unify:
		var mi: MeshInstance3D = entry[0]
		if not is_instance_valid(mi):
			continue
		if mi.get_child_count() == 0:
			mi.mesh = entry[1]
			mi.material_override = entry[2]
			mi.transform = mi.transform * Transform3D(Basis.from_scale(entry[3]), Vector3.ZERO)
			unified_in_place += 1
		else:
			var shared_m := _dedup_exact_mesh(mi.mesh, exact_meshes)
			if shared_m != mi.mesh:
				mi.mesh = shared_m
				meshes_shared += 1

	level.add_child(holder)

	# Release detached VisualInstance3D nodes after one rendered frame on real GPU
	# so freeing newly-uploaded Vulkan buffers does not stall the initial build,
	# with a tree_exiting fallback so unloading or exiting early never leaks nodes.
	# Uses a static method (no lambda captures) so freeing holder/level never logs
	# freed-capture errors across chapter transitions.
	if defer_gpu_free and not retired_nodes.is_empty():
		_retired_nodes.append_array(retired_nodes)
		var flush_cb: Callable = _flush_retired
		if not holder.tree_exiting.is_connected(flush_cb):
			holder.tree_exiting.connect(flush_cb, Object.CONNECT_ONE_SHOT)
		var tree := level.get_tree()
		if tree != null and not tree.process_frame.is_connected(flush_cb):
			tree.process_frame.connect(flush_cb, Object.CONNECT_ONE_SHOT)
	else:
		for n in retired_nodes:
			if is_instance_valid(n):
				n.free()
		retired_nodes.clear()

	var elapsed_ms := float(Time.get_ticks_usec() - t_start) / 1000.0
	var summary := {
		"candidates": mi_candidates.size(),
		"mmi_candidates": mmi_candidates.size(),
		"batches": batches_created,
		"meshes_batched": meshes_batched,
		"mmis_coalesced": mmis_coalesced,
		"meshes_kept": meshes_kept,
		"unified_in_place": unified_in_place,
		"meshes_shared": meshes_shared,
		"materials_shared": materials_shared,
		"small_shadows_off": small_shadows_off,
		"small_faded": small_faded,
		"apply_ms": elapsed_ms,
	}
	level.set_meta(META_DONE, summary)
	return summary


static func _write_xf(buf: PackedFloat32Array, off: int, xf: Transform3D) -> void:
	var b := xf.basis
	var o := xf.origin
	buf[off + 0] = b.x.x
	buf[off + 1] = b.y.x
	buf[off + 2] = b.z.x
	buf[off + 3] = o.x
	buf[off + 4] = b.x.y
	buf[off + 5] = b.y.y
	buf[off + 6] = b.z.y
	buf[off + 7] = o.y
	buf[off + 8] = b.x.z
	buf[off + 9] = b.y.z
	buf[off + 10] = b.z.z
	buf[off + 11] = o.z


static func _get_or_create_mm_group(
	groups: Dictionary, key: Vector4i, is_sky: bool, mesh: Mesh, mat: Material,
	cast_shadow: int, layers: int, gi_mode: int,
	vis_end: float, vis_margin: float, vis_fade: int
) -> Dictionary:
	if groups.has(key):
		return groups[key]
	var g := {
		"is_sky": is_sky,
		"mesh": mesh,
		"mat": mat,
		"cast_shadow": cast_shadow,
		"layers": layers,
		"gi_mode": gi_mode,
		"vis_end": vis_end,
		"vis_margin": vis_margin,
		"vis_fade": vis_fade,
		"mi_nodes": [],
		"mmi_nodes": [],
		"mi_exact_keys": {},
		"mi_xfs": [],
		"mi_scales": [],
		"mi_aabbs": [],
		"mmi_xfs": [],
	}
	groups[key] = g
	return g


# =============================================================================
# Protection discovery
# =============================================================================

static func _collect_protected(level: Node3D, nodes: Dictionary, mats: Dictionary) -> void:
	var seen_dicts: Array = []
	for meta_name: StringName in level.get_meta_list():
		_harvest_refs(level.get_meta(meta_name), level, nodes, mats, seen_dicts, 0)

	var parent := level.get_parent()
	if is_instance_valid(parent) and parent.get("level_root") == level:
		for prop: String in GAME_REF_PROPS:
			if prop in parent:
				_harvest_refs(parent.get(prop), level, nodes, mats, seen_dicts, 0)
		var game_mats: Variant = parent.get("mats")
		if game_mats is Dictionary:
			for dynamic_key: String in ["water", "slag", "portal", "ice"]:
				var dm: Variant = (game_mats as Dictionary).get(dynamic_key)
				if dm is Material:
					mats[(dm as Material).get_instance_id()] = true
		var sd: Variant = parent.get("story_director")
		if is_instance_valid(sd) and sd is Object:
			for sd_prop: String in ["_targets", "_actors", "_tubes"]:
				if sd_prop in sd:
					_harvest_refs((sd as Object).get(sd_prop), level, nodes, mats, seen_dicts, 0)


static func _harvest_refs(value: Variant, level: Node3D, nodes: Dictionary, mats: Dictionary, seen: Array, depth: int) -> void:
	if value == null or depth > 6:
		return
	if value is Node:
		var n := value as Node
		if not is_instance_valid(n) or n == level:
			return
		nodes[n.get_instance_id()] = true
		return
	if value is Material:
		mats[(value as Material).get_instance_id()] = true
		return
	if value is Dictionary:
		for prev: Variant in seen:
			if is_same(prev, value):
				return
		seen.append(value)
		for v: Variant in (value as Dictionary).values():
			if v is Node or v is Material or v is Dictionary or v is Array:
				_harvest_refs(v, level, nodes, mats, seen, depth + 1)
	elif value is Array:
		for v: Variant in (value as Array):
			if v is Node or v is Material or v is Dictionary or v is Array:
				_harvest_refs(v, level, nodes, mats, seen, depth + 1)


# Transparent static containers: the container node itself (and every child or
# material referenced by its metadata, plus colliders/lights/labels) stays intact,
# while unreferenced static structural/backdrop leaves inside may be batched.
static func _check_transparent_container(
	child: Node3D, cname: StringName, mlist: Array[StringName],
	protected_nodes: Dictionary, protected_mats: Dictionary, level: Node3D
) -> int:
	# Returns: 0 = not transparent, 1 = transparent regular, 2 = transparent skyline
	if mlist.is_empty():
		return 0
	if cname == &"far_landmarks":
		var seen: Array = []
		for mkey: StringName in mlist:
			if mkey == &"keep":
				continue
			_harvest_refs(child.get_meta(mkey), level, protected_nodes, protected_mats, seen, 0)
		return 2
	if cname != &"fresh_pour_rack" and child.has_meta(&"vessels") and child.has_meta(&"vessel_mat"):
		var seen: Array = []
		for mkey: StringName in mlist:
			_harvest_refs(child.get_meta(mkey), level, protected_nodes, protected_mats, seen, 0)
		return 1
	if mlist.size() == 1 and mlist[0] == &"tableau" and not protected_nodes.has(child.get_instance_id()):
		var kind: Variant = child.get_meta(&"tableau")
		if kind == "masonry_pile" or kind == "supply_scatter":
			return 1
	return 0


static func _collect_candidates(
	node: Node,
	level: Node3D,
	in_skyline: bool,
	parent_is_roof: bool,
	protect_chains: bool,
	protected_nodes: Dictionary,
	protected_mats: Dictionary,
	mat_info_cache: Dictionary,
	canonical_mats: Dictionary,
	out_mi: Array[MeshInstance3D],
	out_mi_infos: Array[Dictionary],
	out_mi_sky: PackedByteArray,
	out_mmi: Array[MultiMeshInstance3D],
	out_mmi_infos: Array[Dictionary],
	out_mmi_sky: PackedByteArray
) -> void:
	var n_children := node.get_child_count()
	for i in n_children:
		var child := node.get_child(i)
		if not (child is Node3D):
			continue
		if not (child as Node3D).visible:
			continue
		if child.get_script() != null:
			continue
		var cname := child.name
		if cname == BATCH_NODE_SNAME or PROTECTED_NAMES.has(cname):
			continue
		if protect_chains and cname == &"hanging_iron_chain":
			continue

		if child is MeshInstance3D:
			if parent_is_roof:
				continue
			if protected_nodes.has(child.get_instance_id()):
				continue
			if not child.get_meta_list().is_empty() or not child.get_groups().is_empty():
				continue
			var mi := child as MeshInstance3D
			var mi_c_count := mi.get_child_count()
			var safe_children := true
			if mi_c_count > 0:
				for j in mi_c_count:
					var mc := mi.get_child(j)
					if not (mc is MeshInstance3D or mc is MultiMeshInstance3D):
						safe_children = false
						break
					if protected_nodes.has(mc.get_instance_id()) or PROTECTED_NAMES.has(mc.name) \
							or (protect_chains and mc.name == &"hanging_iron_chain") \
							or mc.get_script() != null or not mc.get_meta_list().is_empty() \
							or not mc.get_groups().is_empty():
						safe_children = false
						break
				if safe_children:
					_collect_candidates(
						mi, level, in_skyline, false, protect_chains, protected_nodes, protected_mats,
						mat_info_cache, canonical_mats,
						out_mi, out_mi_infos, out_mi_sky, out_mmi, out_mmi_infos, out_mmi_sky
					)
			if not safe_children or mi.mesh == null or mi.mesh.get_surface_count() != 1 \
					or mi.mesh is ImmediateMesh or mi.material_overlay != null \
					or mi.skin != null or mi.skeleton != NodePath() or mi.transparency > 0.0:
				continue
			var mat := _effective_material(mi)
			if mat == null:
				continue
			var info := _get_material_info(mat, protected_mats, mat_info_cache, canonical_mats)
			if bool(info.eligible):
				out_mi.append(mi)
				out_mi_infos.append(info)
				out_mi_sky.append(1 if in_skyline else 0)
			continue

		if child is MultiMeshInstance3D:
			if parent_is_roof:
				continue
			if protected_nodes.has(child.get_instance_id()):
				continue
			if not child.get_meta_list().is_empty() or not child.get_groups().is_empty():
				continue
			var mmi := child as MultiMeshInstance3D
			var mm := mmi.multimesh
			if mmi.get_child_count() > 0 or mm == null or mm.mesh == null \
					or mm.mesh.get_surface_count() != 1 \
					or mm.transform_format != MultiMesh.TRANSFORM_3D \
					or mm.use_colors or mm.use_custom_data \
					or mm.instance_count <= 0 \
					or (mm.visible_instance_count >= 0 and mm.visible_instance_count != mm.instance_count) \
					or mmi.material_overlay != null or mmi.transparency > 0.0:
				continue
			var mmat := _effective_mmi_material(mmi)
			if mmat == null:
				continue
			var minfo := _get_material_info(mmat, protected_mats, mat_info_cache, canonical_mats)
			if bool(minfo.eligible):
				out_mmi.append(mmi)
				out_mmi_infos.append(minfo)
				out_mmi_sky.append(1 if in_skyline else 0)
			continue

		if child is RigidBody3D or child is CharacterBody3D or child is AnimatableBody3D \
				or child is Area3D or child is GPUParticles3D or child is Light3D \
				or child is Camera3D or child is Sprite3D or child is Label3D \
				or child is Decal:
			continue

		var c_count := child.get_child_count()
		if c_count == 0:
			continue
		if not child.get_groups().is_empty():
			continue

		var mlist := child.get_meta_list()
		var tkind := _check_transparent_container(child as Node3D, cname, mlist, protected_nodes, protected_mats, level)
		var child_sky := in_skyline or (tkind == 2)
		if tkind == 0:
			if protected_nodes.has(child.get_instance_id()) or not mlist.is_empty():
				continue
			var sname := String(cname)
			if sname.begins_with("chain_lantern"):
				continue
			var child_is_roof := sname.ends_with("_roof") or sname.ends_with("_ceiling") or sname.ends_with("_vault")
			var has_driver := false
			for j in c_count:
				var gc := child.get_child(j)
				if gc is Timer or gc is AnimationPlayer:
					has_driver = true
					break
			if has_driver:
				continue
			_collect_candidates(
				child, level, child_sky, child_is_roof, protect_chains, protected_nodes, protected_mats,
				mat_info_cache, canonical_mats,
				out_mi, out_mi_infos, out_mi_sky, out_mmi, out_mmi_infos, out_mmi_sky
			)
		else:
			_collect_candidates(
				child, level, child_sky, false, protect_chains, protected_nodes, protected_mats,
				mat_info_cache, canonical_mats,
				out_mi, out_mi_infos, out_mi_sky, out_mmi, out_mmi_infos, out_mmi_sky
			)


# =============================================================================
# Materials & canonical meshes
# =============================================================================

static func _effective_material(mi: MeshInstance3D) -> Material:
	if mi.material_override != null:
		return mi.material_override
	var surf_ov := mi.get_surface_override_material(0)
	if surf_ov != null:
		return surf_ov
	return mi.mesh.surface_get_material(0)


static func _effective_mmi_material(mmi: MultiMeshInstance3D) -> Material:
	if mmi.material_override != null:
		return mmi.material_override
	if mmi.multimesh != null and mmi.multimesh.mesh != null and mmi.multimesh.mesh.get_surface_count() > 0:
		return mmi.multimesh.mesh.surface_get_material(0)
	return null


static func _get_material_info(mat: Material, protected_mats: Dictionary, cache: Dictionary, canonical_mats: Dictionary) -> Dictionary:
	var mid := mat.get_instance_id()
	if cache.has(mid):
		return cache[mid]
	var info := {
		"eligible": false,
		"orig_mat": mat,
		"canonical": mat,
		"canonical_id": mid,
		"box_scalable": false,
		"cyl_scalable": false,
		"cyl_world_tri_clone": false,
		"emissive": false,
	}
	if protected_mats.has(mid) or mat.next_pass != null:
		cache[mid] = info
		return info
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED \
				or sm.blend_mode != BaseMaterial3D.BLEND_MODE_MIX \
				or sm.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
			cache[mid] = info
			return info
		info.eligible = true
		info.box_scalable = (not sm.uv1_triplanar) or sm.uv1_world_triplanar
		info.cyl_scalable = sm.uv1_world_triplanar or (not sm.uv1_triplanar and sm.albedo_texture == null and sm.normal_texture == null)
		info.cyl_world_tri_clone = sm.uv1_triplanar and not sm.uv1_world_triplanar
		info.emissive = sm.emission_enabled
	elif mat is ShaderMaterial:
		var shm := mat as ShaderMaterial
		if shm.shader == null or shm.shader.resource_path.is_empty():
			cache[mid] = info
			return info
		var spath := shm.shader.resource_path
		if SKIP_SHADERS.has(spath):
			cache[mid] = info
			return info
		info.eligible = true
		info.box_scalable = SCALABLE_BOX_SHADERS.has(spath)
		info.emissive = spath == "res://shaders/lit_window.gdshader"
	else:
		cache[mid] = info
		return info

	var sig := _material_signature(mat)
	if not sig.is_empty():
		if canonical_mats.has(sig):
			var shared: Material = canonical_mats[sig]
			info.canonical = shared
			info.canonical_id = shared.get_instance_id()
		else:
			canonical_mats[sig] = mat
	cache[mid] = info
	return info


static func _world_triplanar_clone(canonical: Material, wtri_mats: Dictionary) -> Material:
	var cid := canonical.get_instance_id()
	if wtri_mats.has(cid):
		return wtri_mats[cid]
	var dup := (canonical as StandardMaterial3D).duplicate() as StandardMaterial3D
	dup.uv1_world_triplanar = true
	wtri_mats[cid] = dup
	return dup


static func _material_signature(mat: Material) -> String:
	if mat is StandardMaterial3D:
		var m := mat as StandardMaterial3D
		return "Std|%s|%d|%d|%.4f|%.4f|%.4f|%d|%d|%.4f|%d|%d|%s|%.4f|%d|%d|%d|%d|%d|%d|%d|%d|%d|%s|%s|%d|%d|%d|%d|%d|%d|%d|%d" % [
			m.albedo_color.to_html(true),
			m.albedo_texture.get_rid().get_id() if m.albedo_texture else 0,
			m.normal_texture.get_rid().get_id() if m.normal_texture else 0,
			m.metallic, m.metallic_specular, m.roughness,
			m.metallic_texture.get_rid().get_id() if m.metallic_texture else 0,
			m.roughness_texture.get_rid().get_id() if m.roughness_texture else 0,
			m.normal_scale, int(m.normal_enabled),
			int(m.emission_enabled), m.emission.to_html(false), m.emission_energy_multiplier,
			m.emission_texture.get_rid().get_id() if m.emission_texture else 0,
			m.cull_mode, m.shading_mode, m.transparency, m.blend_mode, m.depth_draw_mode,
			int(m.no_depth_test), int(m.uv1_triplanar), int(m.uv1_world_triplanar),
			str(m.uv1_scale), str(m.uv1_offset),
			int(m.vertex_color_use_as_albedo), int(m.vertex_color_is_srgb),
			int(m.rim_enabled), int(m.clearcoat_enabled), int(m.ao_enabled),
			m.render_priority, m.texture_filter, int(m.disable_receive_shadows),
		]
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		var parts: Array[String] = []
		for u: Dictionary in sm.shader.get_shader_uniform_list():
			var uname: String = u.name
			var v: Variant = sm.get_shader_parameter(uname)
			if v is Resource:
				parts.append("%s=R%d" % [uname, (v as Resource).get_rid().get_id()])
			else:
				parts.append("%s=%s" % [uname, str(v)])
		parts.sort()
		return "Shd|%s|%d|%s" % [sm.shader.resource_path, sm.render_priority, ",".join(parts)]
	return ""


static func _mmi_canonical_mesh(mesh: Mesh, info: Dictionary, unit_box: BoxMesh, unit_cyls: Dictionary, exact_meshes: Dictionary) -> Mesh:
	if mesh is BoxMesh:
		var bm := mesh as BoxMesh
		if bm.subdivide_width == 0 and bm.subdivide_height == 0 and bm.subdivide_depth == 0 \
				and bm.size.is_equal_approx(Vector3.ONE):
			return unit_box
	elif mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		if is_equal_approx(cm.bottom_radius, 1.0) and is_equal_approx(cm.top_radius, 1.0) \
				and is_equal_approx(cm.height, 1.0) and bool(info.cyl_scalable):
			var ukey := cm.radial_segments | (cm.rings << 8) | (int(cm.cap_top) << 16) | (int(cm.cap_bottom) << 17)
			if not unit_cyls.has(ukey):
				unit_cyls[ukey] = cm
			return unit_cyls[ukey]
	return _dedup_exact_mesh(mesh, exact_meshes)


static func _dedup_exact_mesh(mesh: Mesh, exact_meshes: Dictionary) -> Mesh:
	if mesh is BoxMesh:
		var bm := mesh as BoxMesh
		var bkey := Vector4i(
			roundi(bm.size.x * 1000.0), roundi(bm.size.y * 1000.0), roundi(bm.size.z * 1000.0),
			bm.subdivide_width | (bm.subdivide_height << 8) | (bm.subdivide_depth << 16),
		)
		if not exact_meshes.has(bkey):
			exact_meshes[bkey] = bm
		return exact_meshes[bkey]

	if mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		var ckey := Vector4i(
			roundi(cm.bottom_radius * 1000.0), roundi(cm.top_radius * 1000.0), roundi(cm.height * 1000.0),
			(1 << 28) | cm.radial_segments | (cm.rings << 8) | (int(cm.cap_top) << 16) | (int(cm.cap_bottom) << 17),
		)
		if not exact_meshes.has(ckey):
			exact_meshes[ckey] = cm
		return exact_meshes[ckey]

	if mesh is TorusMesh:
		var tm := mesh as TorusMesh
		var tkey := Vector4i(
			roundi(tm.inner_radius * 1000.0), roundi(tm.outer_radius * 1000.0),
			tm.rings, (2 << 28) | tm.ring_segments,
		)
		if not exact_meshes.has(tkey):
			exact_meshes[tkey] = tm
		return exact_meshes[tkey]

	if mesh is QuadMesh:
		var qm := mesh as QuadMesh
		var qkey := Vector4i(
			roundi(qm.size.x * 1000.0), roundi(qm.size.y * 1000.0),
			qm.subdivide_width | (qm.subdivide_depth << 8), (3 << 28) | qm.orientation,
		)
		if not exact_meshes.has(qkey):
			exact_meshes[qkey] = qm
		return exact_meshes[qkey]

	if mesh is SphereMesh:
		var sp := mesh as SphereMesh
		var skey := Vector4i(
			roundi(sp.radius * 1000.0), roundi(sp.height * 1000.0),
			sp.radial_segments | (sp.rings << 8), (4 << 28) | int(sp.is_hemisphere),
		)
		if not exact_meshes.has(skey):
			exact_meshes[skey] = sp
		return exact_meshes[skey]

	if mesh is PrismMesh:
		var pm := mesh as PrismMesh
		var pkey := Vector4i(
			roundi(pm.size.x * 1000.0), roundi(pm.size.y * 1000.0), roundi(pm.size.z * 1000.0),
			(5 << 28) | (roundi(pm.left_to_right * 1000.0) & 0xFFFF),
		)
		if not exact_meshes.has(pkey):
			exact_meshes[pkey] = pm
		return exact_meshes[pkey]

	return mesh


static func _transform_in_detached(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf
