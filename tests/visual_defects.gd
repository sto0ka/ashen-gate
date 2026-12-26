extends SceneTree
## Headless visual-defect scan of every chapter in its default state.
## Measures: coplanar overlapping faces (z-fighting), floating static props,
## buried / wall-facing / oversized / x-ray labels, bare emissive boxes, big
## plain walls, and lights that reach nothing or duplicate each other.
##
## Run: ./run.sh --headless --script tests/visual_defects.gd
## env CHAPTERS="all" or "ch1_court,ch9_glass": chapters to scan (default: the three below)
## env SCAN_MODE="report": print findings without checking the ceilings

const Game = preload("res://scripts/main.gd")
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")

const DEFAULT_CHAPTERS: Array[String] = ["ch1_court", "ch9_glass", "ch18_isle"]
const MAX_SECONDS := 60.0

# Baseline counts measured 2026-12-26 13:12 UTC. Ceilings: counts may only go down.
# Update a number only after the change that lowers it.
const CEILINGS := {
	"ch1_court": {"flicker": 0, "floating": 0, "label": 5, "label_inside": 0, "label_facing": 0,
		"label_tall": 5, "label_nodepth": 0, "emisbox": 48, "wall": 12, "light_empty": 0,
		"light_char": 3, "light_shadow": 0, "light_pair": 0, "light": 0},
	"ch9_glass": {"flicker": 0, "floating": 0, "label": 18, "label_inside": 0, "label_facing": 0,
		"label_tall": 18, "label_nodepth": 0, "emisbox": 543, "wall": 37, "light_empty": 0,
		"light_char": 1, "light_shadow": 0, "light_pair": 0, "light": 0},
	"ch18_isle": {"flicker": 0, "floating": 0, "label": 3, "label_inside": 0, "label_facing": 0,
		"label_tall": 3, "label_nodepth": 0, "emisbox": 30, "wall": 17, "light_empty": 0,
		"light_char": 4, "light_shadow": 0, "light_pair": 0, "light": 0},
}

const FLAT_TOL := 0.004          # coplanar distance tolerance, metres
const FLAT_MIN_AREA := 0.05      # minimum overlapping area, square metres
const FLAT_NORMAL_DOT := 0.9998  # faces must point the same way (about 1 degree)
const FLAT_OCCLUDER_DEPTH := 15.0
const FLOAT_GAP := 0.06          # gap under a prop that reads as floating
const CONTACT_GAP := 0.03        # AABB distance that counts as touching / held
const LABEL_MAX_HEIGHT := 0.6
const LABEL_WALL_REACH := 0.3
const WALL_MIN_AREA := 60.0      # plain wall face, square metres
const WALL_DRESS_DEPTH := 3.0    # dressing in front of a wall that hides it
const WALL_FLOOR_REACH := 14.0
const WALL_NORMAL_MAX_Y := 0.35  # wall faces are roughly vertical
const EMISBOX_MIN_SIZE := 0.25
const LIGHT_PAIR_DIST := 0.5

const FLOOR_SPACING := 1.5
const FLOOR_STEP_DY := 1.0
const FLOOR_LINK_XZ := 2.3
const EYE_HEIGHT := 1.55
const VIEW_MAX_DIST := 32.0
const VIEW_GRID := 4.0
const FLOAT_MAX_DIM := 5.0
const FLOAT_MAX_FOOTPRINT := 25.0

const ROOM_SEEDS := {
	"ch9_glass": [Vector3(0,0,42),Vector3(-19,0,0),Vector3(19,0,0),Vector3(0,0,-29)],
	"ch8_reach": [Vector3(0,0,47),Vector3(-25,0,0),Vector3(19,0,0),Vector3(0,0,-33)],
	"ch7_relay": [Vector3(0,0,52),Vector3(0,0,21),Vector3(0,0,-15),Vector3(50,0,-20),Vector3(52,0,51)],
	"ch6_register": [Vector3.ZERO,Vector3(31,0,0),Vector3(72,0,0),Vector3(0,0,-37),Vector3(0,0,-80)],
	"ch5_orchard": [Vector3(0,0,10),Vector3(0,3,4),Vector3(0,0,32)],
	"ch4_hollow": [Vector3(-56, 0, 29), Vector3(-24, 0, 29), Vector3(-12, 0, 0), Vector3(12, 0, 0), Vector3(0, 0, -12)],
	"bonaval": [Vector3.ZERO, Vector3(-14,0,-15), Vector3(0,0,-19), Vector3(7,0,-12)],
	"ch1_court": [
		Vector3(0, 0, 43), Vector3(0, 0, 32), Vector3(0, 0, 24),
		Vector3(-21, -0.8, 5), Vector3(-25, 2.42, -12), Vector3(-21, 2.42, -16),
		Vector3(23, -0.7, -3), Vector3(0, 0, -9), Vector3(0, 0, -31),
		Vector3(0, 0, -46), Vector3(-9.5, 0, 32), Vector3(-20, 4, 19.5),
	],
	"ch2_tower": [
		Vector3(0, 0, 16), Vector3(-24.5, 0, 1), Vector3(-31, 0, 6),
		Vector3(23, 0, 6), Vector3(23, 3.5, -5), Vector3(0, 6, -19),
		Vector3(0, 9.5, -35), Vector3(0, 7, -42), Vector3(-23, 0, 24),
		Vector3(26, 0, 23.5), Vector3(41, 4, 16), Vector3(40, 4, 32),
	],
	"ch3_kiln": [
		Vector3(0, 0, 21), Vector3(-15, 6, 25), Vector3(15, 6, 25),
		Vector3(-24, 0, 5), Vector3(-24, 3.02, -9), Vector3(0, 0, 5),
		Vector3(21, 0, 5), Vector3(27, -0.65, 5), Vector3(0, 0, -30),
		Vector3(0, 0, -40), Vector3(7.4, 7.8, 32), Vector3(-25, 0, 28), Vector3(-10, 0, 30),
	],
	"ch18_isle": [Vector3(0,0,55),Vector3(-18,0,30),Vector3(18,0,-8),Vector3(0,0,-42)],
	"ch17_briars": [Vector3(0,0,37),Vector3(-18,0,0),Vector3(-54,7.2,-14),Vector3(18,0,0),Vector3(36,3.6,-16),Vector3(35,-3.2,17.5),Vector3(46,0,0),Vector3(0,0,-25)],
	"ch16_expedition": [Vector3(0,0,35),Vector3(-21,3.2,16),Vector3(0,0,-35)],
	"ch15_watch": [Vector3(0,0,32),Vector3.ZERO,Vector3(-14,0,0),Vector3(14,0,0),Vector3(0,0,-18),Vector3(-10,-3.2,16),Vector3(9,4,16)],
	"ch14_flesh": [Vector3(0,0,32),Vector3.ZERO,Vector3(-14,0,0),Vector3(14,0,0),Vector3(0,0,-18)],
	"ch13_iron": [Vector3(0,0,29),Vector3(0,0,-6),Vector3(0,0,-35)],
	"ch12_house": [Vector3(0,0,38),Vector3.ZERO,Vector3(-18,0,0),Vector3(18,0,0),Vector3(0,0,-19)],
	"ch11_cathedral": [Vector3(0,14,45),Vector3(0,0,45),Vector3(0,0,20),Vector3.ZERO,
		Vector3(-18,0,0),Vector3(18,0,0),Vector3(0,0,-18)],
	"ch10_breach": [
		Vector3(0, 0, 40), Vector3(0, 0, 25), Vector3(-8, 0, 20), Vector3(8, 0, 20), Vector3(0, 0, 10),
		Vector3(0, 0, -4), Vector3(0, 0, -12), Vector3(0, 0, -18),
		Vector3(0, 0, -28), Vector3(0, 0, -36), Vector3(0, 0, -44),
	],
}

# Shaders that draw with blending / no depth write: never opaque surfaces.
const TRANSPARENT_SHADERS := {
	"briar_atmosphere.gdshader": true, "briar_eclipse.gdshader": true, "briar_leaves.gdshader": true,
	"cathedral_motes.gdshader": true, "cathedral_shafts.gdshader": true, "combat_cues.gdshader": true,
	"flesh_floor_signal.gdshader": true, "flesh_motes.gdshader": true, "flesh_shafts.gdshader": true,
	"glass_vista_holo.gdshader": true, "godray.gdshader": true, "iron_aurora.gdshader": true,
	"iron_snow.gdshader": true, "isle_particles.gdshader": true, "isle_sky_atmos.gdshader": true,
	"lightning.gdshader": true, "orchard_canopy.gdshader": true, "orchard_resonance.gdshader": true,
	"portal.gdshader": true, "reach_fold.gdshader": true, "relay_pressure.gdshader": true,
	"resonance_pulse.gdshader": true, "sounding_glass.gdshader": true, "sprite_lit.gdshader": true,
	"stores_brine.gdshader": true, "thorax_floor.gdshader": true, "torch_flame.gdshader": true,
	"watch_ash.gdshader": true, "watch_beams.gdshader": true, "watch_smoke.gdshader": true,
	"water.gdshader": true,
}

class TestAudio extends "res://scripts/audio_3d.gd":
	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass
	func play_2d(_cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		pass
	func play_at(_parent: Node3D, _cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		pass
	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass

class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)

class MeshRec:
	var node: Node3D
	var path := ""
	var aabb := AABB()
	var xform := Transform3D.IDENTITY
	var is_box := false
	var is_flat_mesh := false   # QuadMesh / PlaneMesh / CylinderMesh: one-faced or cap-only
	var box_size := Vector3.ZERO
	var mat_sig := ""
	var opaque := true
	var emissive := false
	var dynamic := false
	var is_multimesh := false
	var block: int = 0          # "same fixture" block id for label wall tests
	var alias := ""             # intended name of an auto-renamed duplicate
	var mesh: Mesh

class Face:
	var n := Vector3.UP
	var u := Vector3.RIGHT
	var v := Vector3.BACK
	var c := Vector3.ZERO
	var d := 0.0
	var verts := PackedVector3Array()
	var area := 0.0
	var aabb := AABB()
	var sig := ""
	var rec := -1
	var path := ""
	var emissive := false
	var is_multimesh := false

class FloatObj:
	var path := ""
	var name := ""
	var aabb := AABB()
	var emissive := false
	var opaque := true
	var is_multimesh := false
	var is_label := false
	var is_pickup := false
	var names := PackedStringArray()

class LightRec:
	var node: Light3D
	var path := ""
	var cls := ""
	var pos := Vector3.ZERO
	var dir := Vector3.FORWARD
	var color := Color.WHITE
	var energy := 0.0
	var reach := 0.0
	var angle := 0.0
	var shadow := false
	var visible := true

var game: Game
var space: PhysicsDirectSpaceState3D
var world_ray := PhysicsRayQueryParameters3D.new()
var clearance := PhysicsShapeQueryParameters3D.new()
var sphere_query := PhysicsShapeQueryParameters3D.new()
var point_query := PhysicsPointQueryParameters3D.new()
var level_root: Node3D
var chapter := ""
var recs: Array[MeshRec] = []
var faces: Array[Face] = []
var faces_by_rec: Dictionary = {}
var floor_pts: Array[Vector3] = []
var occ_cache: Dictionary = {}
var floor_grid: Dictionary = {}
var output: Array[String] = []
var skipped_multimesh := 0
var skipped_multimesh_emissive_boxes := 0
var mat_cache: Dictionary = {}
var dbg_path := ""
var dbg_buf := ""

func _dbg(s: String) -> void:
	if dbg_path == "":
		return
	dbg_buf += s + "\n"
	var f := FileAccess.open(dbg_path, FileAccess.WRITE)
	if f != null:
		f.store_string(dbg_buf)
		f.close()

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var started := Time.get_ticks_msec()
	dbg_path = OS.get_environment("VDEBUG")
	dbg_buf = ""
	game = TestGame.new()
	root.add_child(game)
	game.set_physics_process(false)
	game.player.collision_layer = 0
	game.player.collision_mask = Game.LAYER_WORLD
	world_ray.collision_mask = Game.LAYER_WORLD
	clearance.collision_mask = Game.LAYER_WORLD
	sphere_query.collision_mask = Game.LAYER_WORLD
	point_query.collision_mask = Game.LAYER_WORLD
	var capsule := game.player.get_child(0) as CollisionShape3D
	clearance.shape = capsule.shape
	space = game.get_world_3d().direct_space_state

	var env_ch := OS.get_environment("CHAPTERS").strip_edges()
	var chapters: Array[String] = []
	if env_ch == "all":
		chapters.assign(Chapters.get_chapter_ids())
	elif env_ch != "":
		for c: String in env_ch.split(","):
			chapters.append(c.strip_edges())
	chapters.assign(DEFAULT_CHAPTERS if chapters.is_empty() else chapters)

	var report_only := OS.get_environment("SCAN_MODE").strip_edges() == "report"
	var failures: Array[String] = []
	var totals := {}
	for ch: String in chapters:
		var t0 := Time.get_ticks_msec()
		game.level_states[ch] = Chapters.default_state(ch)
		game._load_chapter(ch, true, false)
		await _physics_frames(3)
		var counts := _scan_chapter(ch)
		for k: String in counts:
			totals[k] = int(totals.get(k, 0)) + int(counts[k])
		print("VDSUM\t%s\t%s\tms=%d" % [ch, _counts_text(counts), Time.get_ticks_msec() - t0])
		if not report_only and CEILINGS.has(ch):
			var ceiling: Dictionary = CEILINGS[ch]
			for k: String in ceiling:
				var got := int(counts.get(k, 0))
				var cap := int(ceiling[k])
				if got > cap:
					failures.append("%s %s %d > ceiling %d" % [ch, k, got, cap])
		# Let the old level root leave the tree before the next chapter builds.
		await _physics_frames(1)
		level_root = null
		faces.clear()
		recs.clear()
		faces_by_rec.clear()
		floor_pts.clear()
		occ_cache.clear()

	game.audio_3d.stop_all()
	await _physics_frames(2)
	root.remove_child(game)
	game.free()
	game = null
	await _physics_frames(2)

	var elapsed := float(Time.get_ticks_msec() - started) / 1000.0
	print("VDTOTAL\t%s\tseconds=%.1f" % [_counts_text(totals), elapsed])
	if env_ch == "" and elapsed > MAX_SECONDS:
		failures.append("scan took %.1f s (limit %.0f s)" % [elapsed, MAX_SECONDS])
	if failures.is_empty():
		print("VISUAL DEFECTS PASS (%d chapters, %.1f s)" % [chapters.size(), elapsed])
		quit(0)
	else:
		printerr("VISUAL DEFECTS FAIL: " + "; ".join(failures))
		quit(1)

func _counts_text(counts: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k: String in ["flicker", "floating", "label_inside", "label_facing", "label_tall", "label_nodepth", "label", "emisbox", "wall", "light_empty", "light_char", "light_shadow", "light_pair", "light"]:
		if counts.has(k):
			parts.append("%s=%d" % [k, int(counts[k])])
	return " ".join(parts)

func _emit(kind: String, line: String) -> void:
	print("VD\t%s\t%s\t%s" % [chapter, kind, line])
	output.append(line)

func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame

# ---------------------------------------------------------------- materials

func _val_key(v: Variant) -> String:
	if v is Color:
		var c: Color = v
		return "c#%02x%02x%02x%.2f" % [int(c.r * 255.0), int(c.g * 255.0), int(c.b * 255.0), c.a]
	if v is Vector3:
		var v3: Vector3 = v
		return "v%.2f,%.2f,%.2f" % [v3.x, v3.y, v3.z]
	if v is Vector2:
		var v2: Vector2 = v
		return "v%.2f,%.2f" % [v2.x, v2.y]
	if v is float or v is int or v is bool:
		return str(v)
	if v is Texture2D:
		var t: Texture2D = v
		return "tex:" + (t.resource_path if t.resource_path != "" else str(t.get_instance_id()))
	if v == null:
		return "null"
	return str(v)

func _mat_info(m: Material) -> Dictionary:
	if m == null:
		return {"sig": "default", "opaque": true, "em": false}
	var cached: Variant = mat_cache.get(m.get_instance_id())
	if cached != null:
		return cached
	var info := _mat_info_uncached(m)
	mat_cache[m.get_instance_id()] = info
	return info

func _mat_info_uncached(m: Material) -> Dictionary:
	if m is ShaderMaterial:
		var sm: ShaderMaterial = m
		var sh := sm.shader
		if sh == null:
			return {"sig": "shader:none", "opaque": true, "em": false}
		var p := sh.resource_path
		var code := sh.code
		var f := p.get_file() if p != "" else "inline#" + str(code.hash())
		var opaque := not TRANSPARENT_SHADERS.has(f) and not (code.contains("blend_add") or code.contains("blend_mix") or code.contains("depth_draw_never"))
		# Same shader with different palette/look parameters is a different material.
		var parts: PackedStringArray = []
		for u in sh.get_shader_uniform_list():
			var uname: String = str(u.get("name", ""))
			var val: Variant = sm.get_shader_parameter(uname)
			if val != null:
				parts.append(uname + "=" + _val_key(val))
		parts.sort()
		var ps := ",".join(parts)
		if ps.length() > 160:
			ps = str(ps.hash())
		return {"sig": "shader:" + f + "[" + ps + "]", "opaque": opaque, "em": false}
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		var c := s.albedo_color
		var e := s.emission
		var opaque: bool = s.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and c.a >= 0.999
		var em: bool = s.emission_enabled and s.emission_energy_multiplier > 0.0 and (e.r > 0.0 or e.g > 0.0 or e.b > 0.0)
		var sig := "std:#%02x%02x%02x/%s/em=%s%.2f,%.2f,%.2f@%.2f/tr=%d/sh=%d/m=%.2f/r=%.2f/%s" % [
			int(c.r * 255.0), int(c.g * 255.0), int(c.b * 255.0), ("a%.2f" % c.a),
			("1" if em else "0"), e.r, e.g, e.b, s.emission_energy_multiplier,
			s.transparency, s.shading_mode, s.metallic, s.roughness,
			("tex" if s.albedo_texture != null else "flat"),
		]
		return {"sig": sig, "opaque": opaque, "em": em}
	return {"sig": "other:" + m.get_class(), "opaque": true, "em": false}

func _effective_material(node: GeometryInstance3D, mesh: Mesh) -> Material:
	if node.material_override != null:
		return node.material_override
	if mesh != null and mesh.get_surface_count() > 0:
		return mesh.surface_get_material(0)
	return null

func _under_body(n: Node, stop: Node) -> bool:
	var p: Node = n.get_parent()
	while p != null and p != stop:
		if p is RigidBody3D or p is CharacterBody3D:
			return true
		p = p.get_parent()
	return false

func _rel(n: Node) -> String:
	return String(level_root.get_path_to(n))

func _rec_path(rec_idx: int) -> String:
	var r: MeshRec = recs[rec_idx]
	if r.alias != "":
		return r.path + "{alias=" + r.alias + "}"
	return r.path

# ---------------------------------------------------------------- collection

func _scan_chapter(ch: String) -> Dictionary:
	chapter = ch
	level_root = game.level_root
	recs.clear()
	faces.clear()
	faces_by_rec.clear()
	occ_cache.clear()
	var t0 := Time.get_ticks_msec()
	_dbg("collect start")
	_collect_meshes()
	var t1 := Time.get_ticks_msec()
	_dbg("collect done ms=%d recs=%d faces=%d" % [t1 - t0, recs.size(), faces.size()])
	_collect_floors()
	var t2 := Time.get_ticks_msec()
	_dbg("floors done ms=%d pts=%d" % [t2 - t1, floor_pts.size()])
	var counts := {}
	for k: String in ["flicker", "floating", "label_inside", "label_facing", "label_tall", "label_nodepth", "label", "emisbox", "wall", "light_empty", "light_char", "light_shadow", "light_pair", "light"]:
		counts[k] = 0
	var hidden_pairs := _scan_flicker(counts)
	var t3 := Time.get_ticks_msec()
	_dbg("flicker done ms=%d pairs=%d" % [t3 - t2, hidden_pairs])
	_scan_floating(counts)
	_dbg("floating done ms=%d" % (Time.get_ticks_msec() - t3))
	_scan_labels(counts)
	_scan_emissive_boxes(counts)
	_scan_big_walls(counts)
	_dbg("walls done ms=%d" % (Time.get_ticks_msec() - t3))
	_scan_lights(counts)
	var t4 := Time.get_ticks_msec()
	_dbg("rest done ms=%d" % (t4 - t3))
	print("VDSTEP\t%s\tcollect=%d floors=%d flicker=%d rest=%d" % [ch, t1 - t0, t2 - t1, t3 - t2, t4 - t3])
	print("VDNOTE\t%s\tmeshes=%d\tfaces=%d\tfloor_pts=%d\thidden_coplanar_pairs=%d\tmultimesh_skipped=%d\tmultimesh_emissive_boxes_skipped=%d" % [ch, recs.size(), faces.size(), floor_pts.size(), hidden_pairs, skipped_multimesh, skipped_multimesh_emissive_boxes])
	return counts

func _mesh_sig_of(mi: MeshInstance3D) -> String:
	if mi == null or mi.mesh == null:
		return ""
	var info := _mat_info(_effective_material(mi, mi.mesh))
	if mi.mesh is BoxMesh:
		var bm: BoxMesh = mi.mesh
		return "b%.3f,%.3f,%.3f|%s" % [bm.size.x, bm.size.y, bm.size.z, info.sig]
	var a := mi.get_aabb()
	return "%s%.3f,%.3f,%.3f|%s" % [mi.mesh.get_class(), a.size.x, a.size.y, a.size.z, info.sig]

func _shape_sig_of(mi: MeshInstance3D) -> String:
	if mi == null or mi.mesh == null:
		return ""
	if mi.mesh is BoxMesh:
		var bm: BoxMesh = mi.mesh
		return "b%.3f,%.3f,%.3f" % [bm.size.x, bm.size.y, bm.size.z]
	var a := mi.get_aabb()
	return "%s%.3f,%.3f,%.3f" % [mi.mesh.get_class(), a.size.x, a.size.y, a.size.z]

func _node_mesh_sig(n: Node, shape_only: bool = false) -> String:
	if n is MeshInstance3D:
		return _shape_sig_of(n) if shape_only else _mesh_sig_of(n)
	var count := 0
	var found := ""
	for c in n.get_children():
		if c is MeshInstance3D:
			count += 1
			found = _shape_sig_of(c) if shape_only else _mesh_sig_of(c)
	return found if count == 1 else ""

var sib_index: Dictionary = {}

func _sib_map(parent: Node) -> Dictionary:
	var pid := parent.get_instance_id()
	if sib_index.has(pid):
		return sib_index[pid]
	var full := {}
	var shape := {}
	for sib in parent.get_children():
		if String(sib.name).begins_with("@"):
			continue
		var fs := _node_mesh_sig(sib, false)
		if fs != "" and not full.has(fs):
			full[fs] = String(sib.name)
		var ss := _node_mesh_sig(sib, true)
		if ss != "" and not shape.has(ss):
			shape[ss] = String(sib.name)
	var m := {"full": full, "shape": shape}
	sib_index[pid] = m
	return m

func _alias_for(node: Node3D, mesh_sig: String, shape_sig: String) -> String:
	if mesh_sig == "":
		return ""
	if String(node.name).begins_with("@"):
		var p := node.get_parent()
		if p != null:
			var m := _sib_map(p)
			if (m.full as Dictionary).has(mesh_sig):
				return str((m.full as Dictionary)[mesh_sig])
			if (m.shape as Dictionary).has(shape_sig):
				return str((m.shape as Dictionary)[shape_sig])
			var gp := p.get_parent()
			if String(p.name).begins_with("@") and gp != null:
				var m2 := _sib_map(gp)
				if (m2.full as Dictionary).has(mesh_sig):
					return str((m2.full as Dictionary)[mesh_sig])
				if (m2.shape as Dictionary).has(shape_sig):
					return str((m2.shape as Dictionary)[shape_sig])
	return ""

func _collect_meshes() -> void:
	for mi in level_root.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		if m.mesh == null or not m.is_visible_in_tree():
			continue
		var mat := _effective_material(m, m.mesh)
		var info := _mat_info(mat)
		var rec := MeshRec.new()
		rec.node = m
		rec.mesh = m.mesh
		rec.path = _rel(m)
		rec.xform = m.global_transform
		rec.dynamic = _under_body(m, level_root)
		rec.block = _block_id(m)
		if String(m.name).begins_with("@") or String(m.get_parent().name).begins_with("@"):
			rec.alias = _alias_for(m, _mesh_sig_of(m), _shape_sig_of(m))
		rec.mat_sig = String(info.sig)
		rec.opaque = bool(info.opaque)
		rec.emissive = bool(info.em)
		if m.mesh is BoxMesh:
			var bm: BoxMesh = m.mesh
			rec.is_box = true
			rec.box_size = bm.size
			rec.aabb = rec.xform * AABB(-bm.size * 0.5, bm.size)
		else:
			if m.mesh is QuadMesh or m.mesh is PlaneMesh or m.mesh is CylinderMesh:
				rec.is_flat_mesh = true
			rec.aabb = rec.xform * m.get_aabb()
		var idx := recs.size()
		recs.append(rec)
		if m.mesh is BoxMesh or m.mesh is QuadMesh or m.mesh is PlaneMesh or m.mesh is CylinderMesh:
			_build_faces(idx)
	# Headless Godot's dummy renderer discards MultiMesh instance buffers, so
	# batched instances cannot be measured here; count them and note it.
	skipped_multimesh = 0
	skipped_multimesh_emissive_boxes = 0
	for mmi in level_root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm_node: MultiMeshInstance3D = mmi
		if mm_node.multimesh == null or mm_node.multimesh.mesh == null or not mm_node.is_visible_in_tree():
			continue
		skipped_multimesh += 1
		var mesh2: Mesh = mm_node.multimesh.mesh
		if mesh2 is BoxMesh and mm_node.multimesh.instance_count > 0:
			var info2 := _mat_info(_effective_material(mm_node, mesh2))
			if bool(info2.em):
				skipped_multimesh_emissive_boxes += 1

func _block_id(n: Node) -> int:
	# Fixtures sharing a holder (label + plaque) are not obstacles to each other.
	var p: Node = n
	while p != null and p.get_parent() != level_root:
		p = p.get_parent()
	return p.get_instance_id() if p != null else 0

func _build_faces(rec_idx: int) -> void:
	var rec: MeshRec = recs[rec_idx]
	if not rec.opaque or rec.emissive:
		# Emissive panels still z-fight, but a glowing panel over a wall is a fixture;
		# keep them; only fully transparent faces are skipped below.
		pass
	if not rec.opaque:
		return
	var mesh: Mesh = rec.mesh
	var list: Array = []
	if mesh is BoxMesh:
		var bm: BoxMesh = mesh
		var h := bm.size * 0.5
		# corner order gives outward normals via cross(edge_a, edge_b)
		_add_box_face(rec, rec_idx, list, Vector3(h.x, -h.y, -h.z), Vector3(0, 2.0 * h.y, 0), Vector3(0, 0, 2.0 * h.z))
		_add_box_face(rec, rec_idx, list, Vector3(-h.x, -h.y, -h.z), Vector3(0, 0, 2.0 * h.z), Vector3(0, 2.0 * h.y, 0))
		_add_box_face(rec, rec_idx, list, Vector3(-h.x, h.y, -h.z), Vector3(0, 0, 2.0 * h.z), Vector3(2.0 * h.x, 0, 0))
		_add_box_face(rec, rec_idx, list, Vector3(-h.x, -h.y, -h.z), Vector3(2.0 * h.x, 0, 0), Vector3(0, 0, 2.0 * h.z))
		_add_box_face(rec, rec_idx, list, Vector3(-h.x, -h.y, h.z), Vector3(2.0 * h.x, 0, 0), Vector3(0, 2.0 * h.y, 0))
		_add_box_face(rec, rec_idx, list, Vector3(-h.x, -h.y, -h.z), Vector3(0, 2.0 * h.y, 0), Vector3(2.0 * h.x, 0, 0))
	elif mesh is QuadMesh:
		var q: QuadMesh = mesh
		var hq := q.size * 0.5
		_add_poly_face(rec, rec_idx, list, [
			Vector3(-hq.x, -hq.y, 0), Vector3(hq.x, -hq.y, 0), Vector3(hq.x, hq.y, 0), Vector3(-hq.x, hq.y, 0),
		], Vector3(0, 0, 1))
	elif mesh is PlaneMesh:
		var pm: PlaneMesh = mesh
		var hp := pm.size * 0.5
		_add_poly_face(rec, rec_idx, list, [
			Vector3(-hp.x, 0, -hp.y), Vector3(hp.x, 0, -hp.y), Vector3(hp.x, 0, hp.y), Vector3(-hp.x, 0, hp.y),
		], Vector3(0, 1, 0))
	elif mesh is CylinderMesh:
		var cm: CylinderMesh = mesh
		if cm.radial_segments >= 3:
			for sgn: float in [-1.0, 1.0]:
				if sgn > 0.0 and not cm.cap_top:
					continue
				if sgn < 0.0 and not cm.cap_bottom:
					continue
				var r: float = cm.top_radius if sgn > 0.0 else cm.bottom_radius
				if r <= 0.0001:
					continue
				var ring: Array = []
				for k in cm.radial_segments:
					var a := TAU * float(k) / float(cm.radial_segments)
					ring.append(Vector3(cos(a) * r, sgn * cm.height * 0.5, sin(a) * r))
				_add_poly_face(rec, rec_idx, list, ring, Vector3(0, sgn, 0))
	if list.is_empty():
		return
	for f: Face in list:
		faces.append(f)
		if not faces_by_rec.has(rec_idx):
			faces_by_rec[rec_idx] = []
		(faces_by_rec[rec_idx] as Array).append(faces.size() - 1)

func _add_box_face(rec: MeshRec, rec_idx: int, list: Array, c0: Vector3, ea: Vector3, eb: Vector3) -> void:
	var xf: Transform3D = rec.xform
	var p0: Vector3 = xf * c0
	var va: Vector3 = xf.basis * ea
	var vb: Vector3 = xf.basis * eb
	var verts := PackedVector3Array([p0, p0 + va, p0 + va + vb, p0 + vb])
	_push_face(rec, rec_idx, list, verts)

func _add_poly_face(rec: MeshRec, rec_idx: int, list: Array, local_pts: Array, local_normal: Vector3) -> void:
	var xf: Transform3D = rec.xform
	var verts := PackedVector3Array()
	for lp: Vector3 in local_pts:
		verts.append(xf * lp)
	var expected: Vector3 = (xf.basis * local_normal).normalized()
	var n := _newell(verts)
	if n.dot(expected) < 0.0:
		verts.reverse()
	_push_face(rec, rec_idx, list, verts)

func _push_face(rec: MeshRec, rec_idx: int, list: Array, verts: PackedVector3Array) -> void:
	var f := Face.new()
	f.verts = verts
	var n := _newell(verts)
	if n.length() < 1e-9:
		return
	f.n = n
	var area := 0.0
	for i in range(1, verts.size() - 1):
		area += (verts[i] - verts[0]).cross(verts[i + 1] - verts[0]).length() * 0.5
	if area < 1e-6:
		return
	f.area = area
	var cen := Vector3.ZERO
	for p: Vector3 in verts:
		cen += p
	f.c = cen / float(verts.size())
	f.d = f.n.dot(f.c)
	if absf(f.n.y) < 0.9:
		f.u = f.n.cross(Vector3.UP).normalized()
	else:
		f.u = f.n.cross(Vector3.RIGHT).normalized()
	f.v = f.n.cross(f.u)
	var bb := AABB(verts[0], Vector3.ZERO)
	for p: Vector3 in verts:
		bb = bb.expand(p)
	f.aabb = bb
	f.sig = rec.mat_sig
	f.rec = rec_idx
	f.path = rec.path
	f.emissive = rec.emissive
	f.is_multimesh = rec.is_multimesh
	list.append(f)

func _newell(verts: PackedVector3Array) -> Vector3:
	var n := Vector3.ZERO
	var count := verts.size()
	for i in count:
		var a := verts[i]
		var b := verts[(i + 1) % count]
		n.x += (a.y - b.y) * (a.z + b.z)
		n.y += (a.z - b.z) * (a.x + b.x)
		n.z += (a.x - b.x) * (a.y + b.y)
	return n.normalized()

# ---------------------------------------------------------------- floors

func _collect_floors() -> void:
	floor_pts.clear()
	var raw: Array[Vector3] = []
	var seen := {}
	for cs in level_root.find_children("*", "CollisionShape3D", true, false):
		var col: CollisionShape3D = cs
		var body: Node = col.get_parent()
		if not (body is StaticBody3D) or col.disabled:
			continue
		if ((body as StaticBody3D).collision_layer & Game.LAYER_WORLD) == 0:
			continue
		if not (body as Node3D).is_visible_in_tree():
			continue
		var t: Transform3D = col.global_transform
		if col.shape is BoxShape3D:
			var sz: Vector3 = (col.shape as BoxShape3D).size
			var up: Vector3 = (t.basis * Vector3.UP).normalized()
			if up.y < 0.7:
				continue
			var nx: int = maxi(1, int(round(sz.x / FLOOR_SPACING)))
			var nz: int = maxi(1, int(round(sz.z / FLOOR_SPACING)))
			if sz.x < 0.05 or sz.z < 0.05:
				continue
			for ix in nx:
				for iz in nz:
					var lx: float = -sz.x * 0.5 + (float(ix) + 0.5) * sz.x / float(nx)
					var lz: float = -sz.z * 0.5 + (float(iz) + 0.5) * sz.z / float(nz)
					var p: Vector3 = t * Vector3(lx, sz.y * 0.5, lz)
					_add_floor_candidate(p, raw, seen)
		elif col.shape is CylinderShape3D:
			var cyl: CylinderShape3D = col.shape
			var up2: Vector3 = (t.basis * Vector3.UP).normalized()
			if up2.y < 0.7:
				continue
			_add_floor_candidate(t * Vector3(0, cyl.height * 0.5, 0), raw, seen)
	# Keep only points reachable on foot from the spawn and the room seeds.
	floor_pts = _reachable(raw, game.player.global_position)
	floor_grid.clear()
	for i in floor_pts.size():
		var p2: Vector3 = floor_pts[i]
		var k := Vector2i(int(floor(p2.x / VIEW_GRID)), int(floor(p2.z / VIEW_GRID)))
		if not floor_grid.has(k):
			floor_grid[k] = []
		(floor_grid[k] as Array).append(i)

func _add_floor_candidate(p: Vector3, raw: Array[Vector3], seen: Dictionary) -> void:
	if p.y < game._chapter_kill_y() + 0.5:
		return
	var key := Vector3i(roundi(p.x * 2.0), roundi(p.y * 2.0), roundi(p.z * 2.0))
	if seen.has(key):
		return
	seen[key] = true
	var hit := _ray(p + Vector3.UP * 0.3, p - Vector3.UP * 0.3)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return
	if absf((hit.position as Vector3).y - p.y) > 0.3:
		return
	clearance.transform = Transform3D(Basis.IDENTITY, p + Vector3.UP * 1.01)
	if not space.intersect_shape(clearance, 1).is_empty():
		return
	raw.append(p)

func _reachable(raw: Array[Vector3], spawn: Vector3) -> Array[Vector3]:
	var result: Array[Vector3] = []
	if raw.is_empty():
		return result
	# Spatial hash on XZ so the BFS only looks at nearby samples.
	var cell := FLOOR_LINK_XZ
	var grid := {}
	for i in raw.size():
		var p := raw[i]
		var k := Vector2i(int(floor(p.x / cell)), int(floor(p.z / cell)))
		if not grid.has(k):
			grid[k] = []
		(grid[k] as Array).append(i)
	var visited := PackedByteArray()
	visited.resize(raw.size())
	var queue: Array[int] = []
	var seeds: Array = [spawn]
	if ROOM_SEEDS.has(chapter):
		seeds.append_array(ROOM_SEEDS[chapter])
	for s: Vector3 in seeds:
		var k2 := Vector2i(int(floor(s.x / cell)), int(floor(s.z / cell)))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var kk := Vector2i(k2.x + dx, k2.y + dz)
				if not grid.has(kk):
					continue
				for idx: int in grid[kk]:
					if visited[idx] == 0:
						var q: Vector3 = raw[idx]
						if absf(q.x - s.x) <= cell and absf(q.z - s.z) <= cell and absf(q.y - s.y) <= 2.2:
							visited[idx] = 1
							queue.append(idx)
	var head := 0
	while head < queue.size():
		var cur_i := queue[head]
		head += 1
		var cur: Vector3 = raw[cur_i]
		result.append(cur)
		var kc := Vector2i(int(floor(cur.x / cell)), int(floor(cur.z / cell)))
		for dx in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var kk2 := Vector2i(kc.x + dx, kc.y + dz)
				if not grid.has(kk2):
					continue
				for idx2: int in grid[kk2]:
					if visited[idx2] != 0:
						continue
					var q2: Vector3 = raw[idx2]
					if absf(q2.y - cur.y) > FLOOR_STEP_DY:
						continue
					var dxz := Vector2(q2.x - cur.x, q2.z - cur.z).length()
					if dxz <= FLOOR_LINK_XZ:
						visited[idx2] = 1
						queue.append(idx2)
	return result

func _ray(from: Vector3, to: Vector3, exclude: Array[RID] = []) -> Dictionary:
	world_ray.from = from
	world_ray.to = to
	world_ray.exclude = exclude
	return space.intersect_ray(world_ray)

func _nearest_floor_dist(p: Vector3) -> float:
	var best := 9999.0
	for q: Vector3 in floor_pts:
		var d := p.distance_to(q)
		if d < best:
			best = d
	return best

func _nearest_viewer(p: Vector3, n: Vector3) -> float:
	# Distance to the nearest walkable eye position with a clear view of the
	# front side of a surface point; 9999 when no player can see it.
	var pc := Vector2i(int(floor(p.x / VIEW_GRID)), int(floor(p.z / VIEW_GRID)))
	var reach := int(ceil(VIEW_MAX_DIST / VIEW_GRID))
	var max_d2 := VIEW_MAX_DIST * VIEW_MAX_DIST
	for ring in range(0, reach + 1):
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var k := Vector2i(pc.x + dx, pc.y + dz)
				if not floor_grid.has(k):
					continue
				for idx: int in floor_grid[k]:
					var q: Vector3 = floor_pts[idx]
					if q.distance_squared_to(p) > max_d2:
						continue
					var eye := q + Vector3.UP * EYE_HEIGHT
					var to_surface := p - eye
					var dist := to_surface.length()
					if dist < 0.3:
						continue
					if -to_surface.dot(n) / dist < 0.08:
						continue
					var hit := _ray(eye, p - n * 0.03)
					if hit.is_empty():
						return dist
					if eye.distance_to(hit.position as Vector3) >= dist - 0.3:
						return dist
	return 9999.0

# ---------------------------------------------------------------- flicker

func _scan_flicker(counts: Dictionary) -> int:
	# Bucket faces by quantised normal + plane offset; 3x3x3x3 neighbours cover tolerance.
	var buckets := {}
	for i in faces.size():
		var f := faces[i]
		# skip faces hanging entirely inside solids? handled by occlusion later.
		var qn := Vector3i(roundi(f.n.x * 50.0), roundi(f.n.y * 50.0), roundi(f.n.z * 50.0))
		var qd := roundi(f.d / FLAT_TOL)
		var key := Vector4i(qn.x, qn.y, qn.z, qd)
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(i)
	var pairs: Array = []
	var seen_pair := {}
	var tested := 0
	var passed := 0
	var skip_occ := OS.get_environment("VD_SKIP_OCC") != ""
	var max_bucket := 0
	for bkey: Vector4i in buckets:
		max_bucket = maxi(max_bucket, (buckets[bkey] as Array).size())
	for i in faces.size():
		var f1 := faces[i]
		var qn2 := Vector3i(roundi(f1.n.x * 50.0), roundi(f1.n.y * 50.0), roundi(f1.n.z * 50.0))
		var qd2 := roundi(f1.d / FLAT_TOL)
		for ox in [-1, 0, 1]:
			for oy in [-1, 0, 1]:
				for oz in [-1, 0, 1]:
					for od in [-1, 0, 1]:
						var key2 := Vector4i(qn2.x + ox, qn2.y + oy, qn2.z + oz, qd2 + od)
						if not buckets.has(key2):
							continue
						for j: int in buckets[key2]:
							if j <= i:
								continue
							var pk := i * 1000003 + j
							if seen_pair.has(pk):
								continue
							seen_pair[pk] = true
							tested += 1
							var f2 := faces[j]
							if f1.sig == f2.sig:
								continue
							if f1.n.dot(f2.n) < FLAT_NORMAL_DOT:
								continue
							if absf(f1.n.dot(f2.c - f1.c)) > FLAT_TOL:
								continue
							if not f1.aabb.grow(0.005).intersects(f2.aabb):
								continue
							if f1.rec == f2.rec:
								continue
							var ov := _poly_overlap(f1, f2)
							var area := float(ov.get("area", 0.0))
							if area <= FLAT_MIN_AREA:
								continue
							passed += 1
							var world_c: Vector3 = (f1.c + f1.u * float(ov.cx) + f1.v * float(ov.cy))
							var poly2d: Array = ov.poly
							# sample points: centroid + a few trimmed vertices
							var samples: Array[Vector3] = [world_c]
							if poly2d.size() >= 3:
								var step: int = maxi(1, int(ceil(float(poly2d.size()) / 4.0)))
								var k := 0
								while k < poly2d.size() and samples.size() < 5:
									var pv: Vector2 = poly2d[k]
									var sp: Vector2 = Vector2(float(ov.cx), float(ov.cy)).lerp(pv, 0.7)
									samples.append(f1.c + f1.u * sp.x + f1.v * sp.y)
									k += step
							var visible_samples := 0
							if skip_occ:
								visible_samples = samples.size()
							else:
								for sp3: Vector3 in samples:
									if _is_occluded(sp3, f1.n, i, j, f1.rec, f2.rec):
										continue
									if _nearest_viewer(sp3, f1.n) >= 9999.0:
										continue
									visible_samples += 1
							if visible_samples == 0:
								continue
							pairs.append({
								"area": area, "pos": world_c, "n": f1.n,
								"floor": _nearest_floor_dist(world_c),
								"a": f1, "b": f2, "rec_a": f1.rec, "rec_b": f2.rec,
								"vis": visible_samples, "samples": samples.size(),
							})
	_dbg("flicker buckets=%d max_bucket=%d tested=%d passed=%d reported=%d" % [buckets.size(), max_bucket, tested, passed, pairs.size()])
	# Merge fragments: group by (pair of recs, normal, quantised centroid 0.05) is overkill;
	# report each overlap polygon; a large box-on-box overlap is a single polygon.
	pairs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var da := float(a.floor); var db := float(b.floor)
		var sa := float(a.area) / (1.0 + da / 6.0)
		var sb := float(b.area) / (1.0 + db / 6.0)
		if not is_equal_approx(sa, sb):
			return sa > sb
		return float(a.area) > float(b.area))
	counts.flicker = pairs.size()
	for pr: Dictionary in pairs:
		var fa: Face = pr.a
		var fb: Face = pr.b
		var pa: Vector3 = pr.pos
		var na: Vector3 = pr.n
		_emit("FLICKER", "score=%.3f area=%.3f floor=%.1f pos=(%.2f,%.2f,%.2f) n=(%.2f,%.2f,%.2f) vis=%d/%d A=[%s|%s|%s] B=[%s|%s|%s]" % [
			float(pr.area) / (1.0 + float(pr.floor) / 6.0), float(pr.area), float(pr.floor),
			pa.x, pa.y, pa.z, na.x, na.y, na.z, int(pr.vis), int(pr.samples),
			_rec_path(fa.rec), fa.sig, _fmt_size(_rec_size(fa.rec)),
			_rec_path(fb.rec), fb.sig, _fmt_size(_rec_size(fb.rec)),
		])
	return pairs.size()

func _rec_size(rec_idx: int) -> Vector3:
	var r: MeshRec = recs[rec_idx]
	if r.is_box:
		return r.box_size
	return r.aabb.size

func _fmt_size(v: Vector3) -> String:
	return "%.2fx%.2fx%.2f" % [v.x, v.y, v.z]

func _poly_overlap(f1: Face, f2: Face) -> Dictionary:
	var a: Array[Vector2] = []
	for p: Vector3 in f1.verts:
		a.append(Vector2((p - f1.c).dot(f1.u), (p - f1.c).dot(f1.v)))
	var b: Array[Vector2] = []
	for p: Vector3 in f2.verts:
		b.append(Vector2((p - f1.c).dot(f1.u), (p - f1.c).dot(f1.v)))
	if _signed_area(b) < 0.0:
		b.reverse()
	var out := a
	var bn := b.size()
	for i in bn:
		if out.is_empty():
			break
		var p0: Vector2 = b[i]
		var p1: Vector2 = b[(i + 1) % bn]
		var edge := p1 - p0
		var inp := out
		out = []
		var n_in := inp.size()
		for j in n_in:
			var cur: Vector2 = inp[j]
			var prev: Vector2 = inp[(j - 1 + n_in) % n_in]
			var cur_in := edge.cross(cur - p0) >= -1e-7
			var prev_in := edge.cross(prev - p0) >= -1e-7
			if cur_in:
				if not prev_in:
					out.append(_seg_isect(prev, cur, p0, p1))
				out.append(cur)
			elif prev_in:
				out.append(_seg_isect(prev, cur, p0, p1))
	if out.size() < 3:
		return {"area": 0.0, "cx": 0.0, "cy": 0.0, "poly": out}
	var area := absf(_signed_area(out))
	# polygon centroid
	var cx := 0.0
	var cy := 0.0
	var c2 := 0.0
	for i in out.size():
		var p: Vector2 = out[i]
		var q: Vector2 = out[(i + 1) % out.size()]
		var cr := p.x * q.y - q.x * p.y
		c2 += cr
		cx += (p.x + q.x) * cr
		cy += (p.y + q.y) * cr
	if absf(c2) < 1e-12:
		var avg := Vector2.ZERO
		for p2: Vector2 in out:
			avg += p2
		avg /= float(out.size())
		cx = avg.x
		cy = avg.y
	else:
		cx /= 3.0 * c2
		cy /= 3.0 * c2
	return {"area": area, "cx": cx, "cy": cy, "poly": out}

func _signed_area(poly: Array[Vector2]) -> float:
	var s := 0.0
	var n := poly.size()
	for i in n:
		var p := poly[i]
		var q := poly[(i + 1) % n]
		s += p.x * q.y - q.x * p.y
	return s * 0.5

func _seg_isect(a: Vector2, b: Vector2, p: Vector2, q: Vector2) -> Vector2:
	var r := b - a
	var s := q - p
	var denom := r.cross(s)
	if absf(denom) < 1e-9:
		return b
	var t := (p - a).cross(s) / denom
	return a + r * t

func _is_occluded(p: Vector3, n: Vector3, fi: int, fj: int, rec_a: int, rec_b: int) -> bool:
	var origin := p + n * 0.012
	var box_aabb_a := faces[fi].aabb
	var box_aabb_b := faces[fj].aabb
	var lo: Vector3 = (box_aabb_a.position if n.x >= 0.0 else box_aabb_a.end)
	# Use a generous ray AABB from both faces' bounds extended along the normal.
	var base := box_aabb_a.merge(box_aabb_b)
	var ext_min := base.position + Vector3(minf(n.x, 0.0), minf(n.y, 0.0), minf(n.z, 0.0)) * FLAT_OCCLUDER_DEPTH
	var ext_max := base.end + Vector3(maxf(n.x, 0.0), maxf(n.y, 0.0), maxf(n.z, 0.0)) * FLAT_OCCLUDER_DEPTH
	var sweep := AABB(ext_min, ext_max - ext_min)
	for idx in recs.size():
		if idx == rec_a or idx == rec_b:
			continue
		var r: MeshRec = recs[idx]
		if not r.opaque:
			continue
		if not r.aabb.intersects(sweep):
			continue
		if r.is_box:
			if _ray_box(origin, n, r.xform, r.box_size * 0.5, FLAT_OCCLUDER_DEPTH) >= 0.0:
				return true
		else:
			if _ray_aabb(origin, n, r.aabb, FLAT_OCCLUDER_DEPTH) >= 0.0:
				return true
	return false

func _ray_aabb(o: Vector3, d: Vector3, box: AABB, max_t: float) -> float:
	var org := o - (box.position + box.size * 0.5)
	var half := box.size * 0.5
	return _ray_half_box(org, d, half, max_t)

func _ray_box(o: Vector3, d: Vector3, xform: Transform3D, half: Vector3, max_t: float) -> float:
	var inv := xform.affine_inverse()
	var lo: Vector3 = inv * o
	var ld: Vector3 = inv.basis * d
	return _ray_half_box(lo, ld, half, max_t)

func _ray_half_box(o: Vector3, d: Vector3, half: Vector3, max_t: float) -> float:
	var tmin := 0.0
	var tmax := max_t
	for axis in 3:
		var oa: float = o[axis]
		var da: float = d[axis]
		var ha: float = half[axis]
		if absf(da) < 1e-9:
			if oa < -ha or oa > ha:
				return -1.0
		else:
			var t1: float = (-ha - oa) / da
			var t2: float = (ha - oa) / da
			if t1 > t2:
				var tmp := t1
				t1 = t2
				t2 = tmp
			tmin = maxf(tmin, t1)
			tmax = minf(tmax, t2)
			if tmin > tmax:
				return -1.0
	return tmin if tmax >= 0.0 else -1.0

# ---------------------------------------------------------------- floating

func _aabb_gap(a: AABB, b: AABB) -> float:
	var dx := maxf(0.0, maxf(a.position.x - b.end.x, b.position.x - a.end.x))
	var dy := maxf(0.0, maxf(a.position.y - b.end.y, b.position.y - a.end.y))
	var dz := maxf(0.0, maxf(a.position.z - b.end.z, b.position.z - a.end.z))
	return Vector3(dx, dy, dz).length()

func _aabb_overlap_xz(a: AABB, b: AABB) -> bool:
	return a.position.x < b.end.x and b.position.x < a.end.x and a.position.z < b.end.z and b.position.z < a.end.z

const HANG_WORDS := ["hang", "chain", "anchor", "lantern", "suspended", "rope", "cord", "sling",
	"cable", "chandelier", "pendant", "pennant", "banner", "censer", "thurible", "pendulum",
	"pulley", "vault_boss", "vaulted_rib", "drapery", "tassel", "votive", "processional",
	"festoon", "garland", "wreath", "curtain", "bell", "wire"]
const GLOW_WORDS := ["glow", "wisp", "mote", "flame", "rune", "sigil", "crystal", "shard", "spark",
	"orb", "halo", "lamp", "drifting", "drift", "hover", "floating", "orbit", "float", "bob", "slip"]
const SIGN_WORDS := ["sign", "plaque", "label", "banner", "notice", "poster", "tablet", "inscription", "chalk"]

func _has_word(text_value: String, words: Array) -> bool:
	var low := text_value.to_lower()
	for w: String in words:
		if low.contains(w):
			return true
	return false

func _scan_floating(counts: Dictionary) -> void:
	# Pickups (flasks, orbs, keys) hover and bob on purpose.
	var pickup_nodes: Array[Node] = []
	for pk: Dictionary in game.pickups:
		var pn: Node = pk.get("node") as Node
		if pn != null:
			pickup_nodes.append(pn)
	var light_positions: Array[Vector3] = []
	for lt in level_root.find_children("*", "Light3D", true, false):
		light_positions.append((lt as Node3D).global_position)
	# Objects: every visible mesh (dynamic bodies are kept as supports).
	var objs: Array[FloatObj] = []
	var rec_to_obj := {}
	for idx in recs.size():
		var r: MeshRec = recs[idx]
		var o := FloatObj.new()
		o.path = r.path
		o.name = String(r.node.name)
		o.aabb = r.aabb
		o.emissive = r.emissive
		o.opaque = r.opaque
		o.is_multimesh = r.is_multimesh
		o.names.append(String(r.node.name))
		for pn2 in pickup_nodes:
			if pn2 == r.node or pn2.is_ancestor_of(r.node):
				o.is_pickup = true
				break
		rec_to_obj[idx] = objs.size()
		objs.append(o)
	var n := objs.size()
	var parent := PackedInt32Array()
	parent.resize(n)
	for i in n:
		parent[i] = i
	# Sweep-and-prune along X on AABBs grown by CONTACT_GAP.
	var order: Array = []
	for i in n:
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool:
		return objs[a].aabb.position.x < objs[b].aabb.position.x)
	var active: Array[int] = []
	for ii in n:
		var i: int = order[ii]
		var bi: AABB = objs[i].aabb
		var keep: Array[int] = []
		for j: int in active:
			if objs[j].aabb.end.x + CONTACT_GAP >= bi.position.x:
				keep.append(j)
		active = keep
		for j: int in active:
			if _aabb_gap(bi, objs[j].aabb) <= CONTACT_GAP:
				_uf_union(parent, i, j)
		active.append(i)
	# Components.
	var root_of := PackedInt32Array()
	root_of.resize(n)
	var comps := {}
	for i in n:
		var root := _uf_find(parent, i)
		root_of[i] = root
		if not comps.has(root):
			comps[root] = []
		(comps[root] as Array).append(i)
	# Gather labels for the sign exclusion.
	var label_aabbs: Array[AABB] = []
	for li in level_root.find_children("*", "Label3D", true, false):
		var l: Label3D = li
		if l.is_visible_in_tree():
			label_aabbs.append(l.global_transform * l.get_aabb())
	# Holders of batched MultiMesh geometry (chains, ribs): contact with those
	# cannot be measured headless, so their sibling fixtures are skipped.
	var mm_holders := {}
	for mmi in level_root.find_children("*", "MultiMeshInstance3D", true, false):
		var p: Node = (mmi as Node).get_parent()
		while p != null and p != level_root:
			mm_holders[p.get_instance_id()] = true
			p = p.get_parent()
	var found: Array = []
	var skipped := {"arch": 0, "glow": 0, "sign": 0, "hang": 0, "dynamic": 0, "pickup": 0, "no_support": 0, "batched": 0, "twin": 0}
	var skipped_sigs := {}
	for root: int in comps:
		var members: Array = comps[root]
		var combined := objs[int(members[0])].aabb
		var any_dynamic := false
		var any_emissive := false
		var any_opaque := false
		var any_pickup := false
		var paths_low := ""
		var sig_parts: PackedStringArray = []
		var batched := false
		for mi2: int in members:
			var o2: FloatObj = objs[mi2]
			combined = combined.merge(o2.aabb)
			if o2.emissive:
				any_emissive = true
			if o2.opaque:
				any_opaque = true
			if o2.is_pickup:
				any_pickup = true
			if recs[mi2].dynamic:
				any_dynamic = true
			paths_low += o2.path.to_lower() + "|" + recs[mi2].alias.to_lower() + "|"
			sig_parts.append(recs[mi2].mat_sig)
			if not batched:
				var anc: Node = recs[mi2].node.get_parent()
				while anc != null and anc != level_root:
					if mm_holders.has(anc.get_instance_id()):
						batched = true
						break
					anc = anc.get_parent()
		sig_parts.sort()
		var cs := combined.size
		var comp_sig := "%.2f,%.2f,%.2f|%s" % [cs.x, cs.y, cs.z, ",".join(sig_parts)]
		if any_dynamic:
			skipped.dynamic += 1
			continue
		if any_pickup:
			skipped.pickup += 1
			continue
		if any_emissive:
			skipped.glow += 1
			skipped_sigs[comp_sig] = true
			_dbg("FSKIP emissive %s %s" % [str(combined), paths_low.left(120)])
			continue
		if not any_opaque:
			skipped.glow += 1
			continue
		var sz := combined.size
		var max_dim := maxf(sz.x, maxf(sz.y, sz.z))
		var footprint := maxf(0.0, sz.x) * maxf(0.0, sz.z)
		if max_dim > FLOAT_MAX_DIM or footprint > FLOAT_MAX_FOOTPRINT or sz.y > FLOAT_MAX_DIM:
			skipped.arch += 1
			_dbg("FSKIP arch %s %s" % [str(combined), paths_low.left(120)])
			continue
		if _has_word(paths_low, HANG_WORDS):
			skipped.hang += 1
			skipped_sigs[comp_sig] = true
			_dbg("FSKIP hang %s %s" % [str(combined), paths_low.left(120)])
			continue
		if _has_word(paths_low, GLOW_WORDS):
			skipped.glow += 1
			skipped_sigs[comp_sig] = true
			_dbg("FSKIP glow %s %s" % [str(combined), paths_low.left(120)])
			continue
		if batched:
			skipped.batched += 1
			skipped_sigs[comp_sig] = true
			_dbg("FSKIP batched %s %s" % [str(combined), paths_low.left(120)])
			continue
		if skipped_sigs.has(comp_sig):
			skipped.twin += 1
			_dbg("FSKIP twin %s %s" % [str(combined), paths_low.left(120)])
			continue
		# A light inside the prop: it is a lamp fixture ("glow").
		var lamp := false
		var grown_l := combined.grow(0.15)
		for lp: Vector3 in light_positions:
			if grown_l.has_point(lp):
				lamp = true
				break
		if lamp:
			skipped.glow += 1
			skipped_sigs[comp_sig] = true
			_dbg("FSKIP lamp %s %s" % [str(combined), paths_low.left(120)])
			continue
		# Sign: a visible label sits on or inside the prop's bounds.
		var is_sign := _has_word(paths_low, SIGN_WORDS)
		if not is_sign:
			var grown := combined.grow(0.25)
			for la: AABB in label_aabbs:
				if grown.intersects(la):
					is_sign = true
					break
		if is_sign:
			skipped.sign += 1
			skipped_sigs[comp_sig] = true
			_dbg("FSKIP sign %s %s" % [str(combined), paths_low.left(120)])
			continue
		# Support below and holder above.
		var gap_below := 9999.0
		var held_above := 0.0
		var has_support := false
		for j2 in n:
			if root_of[j2] == root:
				continue
			var oj: AABB = objs[j2].aabb
			if not _aabb_overlap_xz(combined, oj):
				continue
			if oj.end.y <= combined.position.y + 0.02:
				var g := combined.position.y - oj.end.y
				if g < gap_below:
					gap_below = g
					has_support = true
			if oj.position.y >= combined.end.y - 0.02:
				var g2 := oj.position.y - combined.end.y
				if g2 < held_above or held_above == 0.0:
					held_above = g2
		if not has_support:
			skipped.no_support += 1
			continue
		if gap_below <= FLOAT_GAP:
			continue
		if held_above > 0.0 and held_above <= 0.35 and held_above <= gap_below:
			skipped.hang += 1
			continue
		var member_info: PackedStringArray = []
		var alias_out := ""
		for mi4: int in members:
			var ap := objs[mi4].path
			var al := recs[mi4].alias
			if al != "" and alias_out == "":
				alias_out = al
				ap += "{alias=" + al + "}"
			member_info.append(ap)
		found.append({
			"gap": gap_below, "aabb": combined, "members": member_info, "above": held_above, "alias": alias_out,
		})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.gap) > float(b.gap))
	counts.floating = found.size()
	for f: Dictionary in found:
		var bb: AABB = f.aabb
		var center := bb.position + bb.size * 0.5
		var sample: PackedStringArray = []
		var mem: PackedStringArray = f.members
		for k in mini(mem.size(), 6):
			sample.append(mem[k])
		_emit("FLOAT", "gap=%.2f pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) above=%.2f parts=%d alias=%s [%s]" % [
			float(f.gap), center.x, center.y, center.z, bb.size.x, bb.size.y, bb.size.z,
			float(f.above), mem.size(), str(f.alias), ", ".join(sample),
		])
	print("VDNOTE\t%s\tfloat_comps=%d skipped=%s" % [chapter, comps.size(), str(skipped)])

func _uf_find(parent: PackedInt32Array, i: int) -> int:
	var r := i
	while parent[r] != r:
		r = parent[r]
	while parent[i] != r:
		var nxt := parent[i]
		parent[i] = r
		i = nxt
	return r

func _uf_union(parent: PackedInt32Array, a: int, b: int) -> void:
	var ra := _uf_find(parent, a)
	var rb := _uf_find(parent, b)
	if ra != rb:
		parent[rb] = ra

# ---------------------------------------------------------------- labels

func _ancestor_rids(n: Node, stop: Node) -> Array[RID]:
	var out: Array[RID] = []
	var p: Node = n
	while p != null and p != stop:
		if p is CollisionObject3D:
			out.append((p as CollisionObject3D).get_rid())
		p = p.get_parent()
	return out

func _point_in_box(p: Vector3, rec: MeshRec) -> bool:
	var local: Vector3 = rec.xform.affine_inverse() * p
	var h := rec.box_size * 0.5
	return absf(local.x) < h.x - 0.005 and absf(local.y) < h.y - 0.005 and absf(local.z) < h.z - 0.005

func _rec_max_dim(r: MeshRec) -> float:
	var s := r.aabb.size
	return maxf(s.x, maxf(s.y, s.z))

# Point inside a visible opaque mesh (box OBB, other meshes by AABB shrunk 2 cm).
# Meshes under any exclude node (the label's own fixture bodies) are skipped.
const NONBOX_INSIDE_MAX_DIM := 4.0

const FIXTURE_WORDS := ["splice", "lamp", "lantern", "cage", "glow", "bulb", "shade", "lens", "sconce", "candle", "brazier", "torch"]

func _point_in_solid_mesh(p: Vector3, min_size: float, exclude_nodes: Array[Node] = [], boxes_only: bool = false, min_volume: float = 0.0) -> String:
	for ri in recs.size():
		var r: MeshRec = recs[ri]
		if not r.opaque or r.emissive or r.dynamic:
			continue
		if boxes_only and _has_word(r.path, FIXTURE_WORDS):
			continue
		var a := r.aabb
		if p.x <= a.position.x or p.x >= a.end.x or p.y <= a.position.y or p.y >= a.end.y or p.z <= a.position.z or p.z >= a.end.z:
			continue
		if min_volume > 0.0 or min_size > 0.0:
			var dims := a.size
			if r.is_box:
				var bb := r.xform.basis
				dims = Vector3(bb.x.length() * r.box_size.x, bb.y.length() * r.box_size.y, bb.z.length() * r.box_size.z)
			if min_volume > 0.0 and dims.x * dims.y * dims.z < min_volume:
				continue
			if maxf(dims.x, maxf(dims.y, dims.z)) < min_size:
				continue
		if r.is_box:
			if _point_in_box(p, r):
				return _rec_path(ri)
		elif not boxes_only and _rec_max_dim(r) <= NONBOX_INSIDE_MAX_DIM:
			var lo := a.position + Vector3(0.02, 0.02, 0.02)
			var hi := a.end - Vector3(0.02, 0.02, 0.02)
			if p.x > lo.x and p.y > lo.y and p.z > lo.z and p.x < hi.x and p.y < hi.y and p.z < hi.z:
				return _rec_path(ri)
	return ""

func _scan_labels(counts: Dictionary) -> void:
	var found: Array = []
	var hidden_flagged := 0
	for li in level_root.find_children("*", "Label3D", true, false):
		var l: Label3D = li
		var visible := l.is_visible_in_tree()
		var text := l.text.replace("\n", " / ")
		if text.length() > 72:
			text = text.left(72) + "..."
		var pos := l.global_position
		var local_aabb := l.get_aabb()
		var world_aabb: AABB = l.global_transform * local_aabb
		var height := world_aabb.size.y
		var width := maxf(world_aabb.size.x, world_aabb.size.z)
		var issues: Array[String] = []
		var own_rids := _ancestor_rids(l, level_root)
		var block := _block_id(l)
		var center := world_aabb.position + world_aabb.size * 0.5
		# inside a visible opaque mesh (not an invisible collider volume)
		var own_bodies: Array[Node] = []
		var pnode: Node = l
		while pnode != null and pnode != level_root:
			if pnode is CollisionObject3D:
				own_bodies.append(pnode)
			pnode = pnode.get_parent()
		var inside_mesh := _point_in_solid_mesh(center, 0.0, own_bodies)
		var inside := inside_mesh != ""
		if inside:
			issues.append("inside")
		# facing a visible wall within 0.3 m (ray forward along the label normal)
		var facing_dist := -1.0
		var facing_hit := ""
		if l.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			var front: Vector3 = (l.global_transform.basis * Vector3(0, 0, 1)).normalized()
			var from := pos + front * 0.005
			var best := 999.0
			for ri2 in recs.size():
				var r2: MeshRec = recs[ri2]
				if not r2.opaque or r2.emissive or r2.dynamic:
					continue
				if not r2.is_box and _rec_max_dim(r2) > NONBOX_INSIDE_MAX_DIM:
					continue
				if l.is_ancestor_of(r2.node):
					continue
				if _ray_aabb(from, front, r2.aabb, LABEL_WALL_REACH) < 0.0:
					continue
				var t: float = _ray_box(from, front, r2.xform, r2.box_size * 0.5, LABEL_WALL_REACH) if r2.is_box else _ray_aabb(from, front, r2.aabb, LABEL_WALL_REACH)
				if t >= 0.0 and t + 0.005 < best:
					best = t + 0.005
					facing_hit = _rec_path(ri2)
			if best < 999.0:
				facing_dist = best
			if facing_dist >= 0.0 and facing_dist <= LABEL_WALL_REACH + 0.001:
				issues.append("facing_wall")
		var tall := height > LABEL_MAX_HEIGHT
		if tall:
			issues.append("tall")
		var nodepth := l.no_depth_test
		if nodepth:
			issues.append("nodepth")
		if issues.is_empty():
			continue
		if not visible:
			hidden_flagged += 1
			continue
		for iss: String in issues:
			var ikey := "label_" + ({"facing_wall": "facing", "nodepth": "nodepth"}.get(iss, iss) as String)
			counts[ikey] = int(counts.get(ikey, 0)) + 1
		found.append({"issues": issues, "text": text, "pos": pos, "h": height, "w": width,
			"facing": facing_dist, "facing_hit": facing_hit, "inside_mesh": inside_mesh,
			"px": l.pixel_size, "fs": l.font_size, "path": _rel(l), "block": block})
	counts.label = found.size()
	for f: Dictionary in found:
		_emit("LABEL", "issues=%s h=%.3f w=%.3f pos=(%.2f,%.2f,%.2f) px=%.4f fs=%d facing=%.2f facing_hit=%s inside=%s text=\"%s\" path=%s" % [
			",".join(f.issues as Array[String]), float(f.h), float(f.w), (f.pos as Vector3).x, (f.pos as Vector3).y, (f.pos as Vector3).z,
			float(f.px), int(f.fs), float(f.facing), str(f.facing_hit), str(f.inside_mesh), str(f.text), str(f.path),
		])
	if hidden_flagged > 0:
		print("VDNOTE\t%s\thidden_labels_flagged=%d" % [chapter, hidden_flagged])

# ---------------------------------------------------------------- emissive boxes

func _scan_emissive_boxes(counts: Dictionary) -> void:
	var found: Array = []
	var small := 0
	for ri in recs.size():
		var r: MeshRec = recs[ri]
		if not r.is_box or not r.emissive or r.is_multimesh:
			continue
		var b := r.xform.basis
		var ws := Vector3(b.x.length() * r.box_size.x, b.y.length() * r.box_size.y, b.z.length() * r.box_size.z)
		var largest := maxf(ws.x, maxf(ws.y, ws.z))
		if largest <= EMISBOX_MIN_SIZE:
			small += 1
			continue
		var center := r.xform * Vector3.ZERO
		var e_only := not r.opaque
		found.append({"path": _rec_path(ri), "pos": center, "size": ws, "sig": r.mat_sig, "alpha": e_only,
			"parent": String(r.node.get_parent().name)})
	counts.emisbox = found.size()
	for f: Dictionary in found:
		var p: Vector3 = f.pos
		var s: Vector3 = f.size
		_emit("EMISBOX", "pos=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) alpha=%s sig=%s parent=%s path=%s" % [
			p.x, p.y, p.z, s.x, s.y, s.z, str(f.alpha), str(f.sig), str(f.parent), str(f.path),
		])
	print("VDNOTE\t%s\temissive_boxes_small=%d" % [chapter, small])

# ---------------------------------------------------------------- big walls

func _scan_big_walls(counts: Dictionary) -> void:
	var found: Array = []
	# A headless run has no instance transforms, but a batch marked as dressing states its own box.
	var batches: Array[AABB] = []
	for mmi: MultiMeshInstance3D in level_root.find_children("*", "MultiMeshInstance3D", true, false):
		if mmi.has_meta("dresses_walls"):
			batches.append(mmi.global_transform * mmi.custom_aabb)
	for fi in faces.size():
		var f: Face = faces[fi]
		if f.area <= WALL_MIN_AREA:
			continue
		if absf(f.n.y) > WALL_NORMAL_MAX_Y:
			continue
		var rec: MeshRec = recs[f.rec]
		if not rec.opaque or rec.emissive or rec.dynamic:
			continue
		# bounds of the face in its own (u, v) plane coordinates
		var umin := 9999.0
		var umax := -9999.0
		var vmin := 9999.0
		var vmax := -9999.0
		for vtx: Vector3 in f.verts:
			var rel := vtx - f.c
			var lu := rel.dot(f.u)
			var lv := rel.dot(f.v)
			umin = minf(umin, lu)
			umax = maxf(umax, lu)
			vmin = minf(vmin, lv)
			vmax = maxf(vmax, lv)
		# The face must be seen from walkable floor within reach.
		var near_floor := 9999.0
		for su: float in [0.25, 0.5, 0.75]:
			for sv: float in [0.3, 0.7]:
				var spt: Vector3 = f.c + f.u * (umin + (umax - umin) * su) + f.v * (vmin + (vmax - vmin) * sv)
				var vd := _nearest_viewer(spt, f.n)
				if vd < near_floor:
					near_floor = vd
		if near_floor > WALL_FLOOR_REACH:
			continue
		var floor_depth := near_floor
		# dress coverage: project opaque meshes that stand in front of the face
		var cells_u := maxi(1, int(ceil((umax - umin) / 1.0)))
		var cells_v := maxi(1, int(ceil((vmax - vmin) / 1.0)))
		var cu := (umax - umin) / float(cells_u)
		var cv := (vmax - vmin) / float(cells_v)
		var covered := PackedByteArray()
		covered.resize(cells_u * cells_v)
		for ri in recs.size() + batches.size():
			if ri == f.rec:
				continue
			var ba: AABB
			if ri < recs.size():
				var r: MeshRec = recs[ri]
				if not r.opaque or r.dynamic:
					continue
				ba = r.aabb
			else:
				ba = batches[ri - recs.size()]
			# depth interval of the occluder AABB along the face normal
			var dlo := 9999.0
			var dhi := -9999.0
			var ou0 := 9999.0
			var ou1 := -9999.0
			var ov0 := 9999.0
			var ov1 := -9999.0
			for cx in 8:
				var corner := Vector3(
					ba.end.x if (cx & 1) != 0 else ba.position.x,
					ba.end.y if (cx & 2) != 0 else ba.position.y,
					ba.end.z if (cx & 4) != 0 else ba.position.z,
				)
				var relc := corner - f.c
				var dc := relc.dot(f.n)
				dlo = minf(dlo, dc)
				dhi = maxf(dhi, dc)
				var uc := relc.dot(f.u)
				var vc := relc.dot(f.v)
				ou0 = minf(ou0, uc)
				ou1 = maxf(ou1, uc)
				ov0 = minf(ov0, vc)
				ov1 = maxf(ov1, vc)
			if dhi <= 0.03 or dlo >= WALL_DRESS_DEPTH:
				continue
			var iu0 := clampi(int(floor((ou0 - umin) / cu)), 0, cells_u - 1)
			var iu1 := clampi(int(floor((ou1 - umin) / cu)), 0, cells_u - 1)
			var iv0 := clampi(int(floor((ov0 - vmin) / cv)), 0, cells_v - 1)
			var iv1 := clampi(int(floor((ov1 - vmin) / cv)), 0, cells_v - 1)
			if ou1 < umin or ou0 > umax or ov1 < vmin or ov0 > vmax:
				continue
			for iu in range(iu0, iu1 + 1):
				var centre_u := umin + (float(iu) + 0.5) * cu
				if centre_u < ou0 or centre_u > ou1:
					continue
				for iv in range(iv0, iv1 + 1):
					var centre_v := vmin + (float(iv) + 0.5) * cv
					if centre_v < ov0 or centre_v > ov1:
						continue
					covered[iv * cells_u + iu] = 1
		var free_cells := 0
		for c in covered.size():
			if covered[c] == 0:
				free_cells += 1
		var undressed := f.area * float(free_cells) / float(covered.size())
		if undressed <= WALL_MIN_AREA:
			continue
		found.append({"area": f.area, "undressed": undressed, "pos": f.c, "n": f.n,
			"floor_depth": floor_depth, "path": _rec_path(f.rec), "size": _rec_size(f.rec), "sig": f.sig})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a.undressed) > float(b.undressed))
	counts.wall = found.size()
	for w: Dictionary in found:
		var p: Vector3 = w.pos
		var nn: Vector3 = w.n
		_emit("WALL", "face=%.1f undressed=%.1f floor_depth=%.1f pos=(%.2f,%.2f,%.2f) n=(%.2f,%.2f,%.2f) size=%s sig=%s path=%s" % [
			float(w.area), float(w.undressed), float(w.floor_depth), p.x, p.y, p.z, nn.x, nn.y, nn.z,
			_fmt_size(w.size), str(w.sig), str(w.path),
		])

# ---------------------------------------------------------------- lights

func _light_reaches_mesh(lr: LightRec) -> bool:
	var reach := lr.reach
	var cand: Array[int] = []
	for ri in recs.size():
		var r: MeshRec = recs[ri]
		if not r.opaque:
			continue
		var a := r.aabb
		var nearest := Vector3(clampf(lr.pos.x, a.position.x, a.end.x), clampf(lr.pos.y, a.position.y, a.end.y), clampf(lr.pos.z, a.position.z, a.end.z))
		if nearest.distance_to(lr.pos) <= reach:
			cand.append(ri)
	if cand.is_empty():
		return false
	if lr.cls == "omni":
		return true
	var d := lr.dir
	var right := d.cross(Vector3.UP)
	if right.length() < 0.01:
		right = d.cross(Vector3.RIGHT)
	right = right.normalized()
	var up2 := right.cross(d).normalized()
	var half := deg_to_rad(lr.angle)
	for frac: float in [0.0, 0.45, 0.9]:
		var az_n := 1 if frac == 0.0 else 8
		for az in az_n:
			var ang := TAU * float(az) / float(az_n)
			var axis := (right * cos(ang) + up2 * sin(ang)).normalized()
			var rd := d.rotated(axis, half * frac)
			for ri2: int in cand:
				var r2: MeshRec = recs[ri2]
				if r2.is_box:
					if _ray_box(lr.pos, rd, r2.xform, r2.box_size * 0.5, reach) >= 0.0:
						return true
				elif _ray_aabb(lr.pos, rd, r2.aabb, reach) >= 0.0:
					return true
	return false

func _scan_lights(counts: Dictionary) -> void:
	var lights: Array[LightRec] = []
	var hidden_lights := 0
	for li in level_root.find_children("*", "Light3D", true, false):
		var l: Light3D = li
		if l is DirectionalLight3D:
			continue
		if not (l is OmniLight3D or l is SpotLight3D):
			continue
		var lr := LightRec.new()
		lr.node = l
		lr.path = _rel(l)
		lr.pos = l.global_position
		lr.color = l.light_color
		lr.energy = l.light_energy
		lr.shadow = l.shadow_enabled
		lr.visible = l.is_visible_in_tree()
		if l is OmniLight3D:
			lr.cls = "omni"
			lr.reach = (l as OmniLight3D).omni_range
			lr.dir = Vector3.DOWN
		else:
			lr.cls = "spot"
			lr.reach = (l as SpotLight3D).spot_range
			lr.angle = (l as SpotLight3D).spot_angle
			lr.dir = -(l.global_transform.basis.z).normalized()
		if not lr.visible:
			hidden_lights += 1
			continue
		lights.append(lr)
	# reach nothing / buried
	var empty_found: Array = []
	for lr2 in lights:
		var buried_in := _point_in_solid_mesh(lr2.pos, 1.05, [], true, 0.5)
		var buried := buried_in != ""
		var reaches := false
		if lr2.cls == "omni":
			var sph := SphereShape3D.new()
			sph.radius = maxf(0.05, lr2.reach * 0.98)
			sphere_query.shape = sph
			sphere_query.transform = Transform3D(Basis.IDENTITY, lr2.pos)
			reaches = not space.intersect_shape(sphere_query, 4).is_empty()
		else:
			var d := lr2.dir
			var right := d.cross(Vector3.UP)
			if right.length() < 0.01:
				right = d.cross(Vector3.RIGHT)
			right = right.normalized()
			var up2 := right.cross(d).normalized()
			var half := deg_to_rad(lr2.angle)
			for frac: float in [0.0, 0.45, 0.9]:
				var az_n := 1 if frac == 0.0 else 8
				for az in az_n:
					var ang := TAU * float(az) / float(az_n)
					var axis := (right * cos(ang) + up2 * sin(ang)).normalized()
					var rd := d.rotated(axis, half * frac)
					var hit2 := _ray(lr2.pos + rd * 0.03, lr2.pos + rd * lr2.reach)
					if not hit2.is_empty():
						reaches = true
						break
				if reaches:
					break
		# Decorative meshes without colliders (murals, sprites) still catch light.
		if not reaches and not buried:
			reaches = _light_reaches_mesh(lr2)
		var is_char := _under_body(lr2.node, level_root)
		if buried or not reaches:
			empty_found.append({"lr": lr2, "why": ("buried" if buried else "no_geometry"), "char": is_char, "in": buried_in})
	for e: Dictionary in empty_found:
		var lr3: LightRec = e.lr
		if bool(e.char):
			counts.light_char = int(counts.get("light_char", 0)) + 1
		else:
			counts.light_empty = int(counts.get("light_empty", 0)) + 1
		_emit("LIGHT_EMPTY", "why=%s char=%s type=%s range=%.1f energy=%.2f color=#%s pos=(%.2f,%.2f,%.2f) path=%s in=%s" % [
			str(e.why), str(e.char), lr3.cls, lr3.reach, lr3.energy, lr3.color.to_html(false), lr3.pos.x, lr3.pos.y, lr3.pos.z, lr3.path, str(e.in),
		])
	# shadows no walkable position can see
	var shadow_found: Array = []
	for lr4 in lights:
		if not lr4.shadow:
			continue
		var seen := false
		for q2: Vector3 in floor_pts:
			var eye := q2 + Vector3.UP * EYE_HEIGHT
			var to_l := lr4.pos - eye
			var dist := to_l.length()
			if dist > lr4.reach or dist < 0.05:
				continue
			if lr4.cls == "spot":
				if to_l.dot(lr4.dir) / dist < cos(deg_to_rad(lr4.angle)):
					continue
			var hit3 := _ray(eye, lr4.pos)
			if hit3.is_empty() or eye.distance_to(hit3.position as Vector3) >= dist - 0.25:
				seen = true
				break
		if not seen:
			shadow_found.append(lr4)
	counts.light_shadow = shadow_found.size()
	for lr5: LightRec in shadow_found:
		_emit("LIGHT_SHADOW", "type=%s range=%.1f energy=%.2f color=#%s pos=(%.2f,%.2f,%.2f) path=%s" % [
			lr5.cls, lr5.reach, lr5.energy, lr5.color.to_html(false), lr5.pos.x, lr5.pos.y, lr5.pos.z, lr5.path,
		])
	# pairs closer than 0.5 m
	var pair_found: Array = []
	for i in lights.size():
		for j in range(i + 1, lights.size()):
			var a := lights[i]
			var b := lights[j]
			var d2 := a.pos.distance_to(b.pos)
			if d2 < LIGHT_PAIR_DIST:
				pair_found.append({"a": a, "b": b, "d": d2})
	counts.light_pair = pair_found.size()
	counts.light = int(counts.light_empty) + int(counts.light_shadow) + int(counts.light_pair)
	for pr: Dictionary in pair_found:
		var la: LightRec = pr.a
		var lb: LightRec = pr.b
		_emit("LIGHT_PAIR", "d=%.2f A=[%s %s range=%.1f e=%.2f #%s pos=(%.2f,%.2f,%.2f) %s] B=[%s %s range=%.1f e=%.2f #%s pos=(%.2f,%.2f,%.2f) %s]" % [
			float(pr.d), la.cls, la.path, la.reach, la.energy, la.color.to_html(false), la.pos.x, la.pos.y, la.pos.z, la.path,
			lb.cls, lb.path, lb.reach, lb.energy, lb.color.to_html(false), lb.pos.x, lb.pos.y, lb.pos.z, lb.path,
		])
	var per_type := {"omni": 0, "spot": 0}
	for lr6 in lights:
		per_type[lr6.cls] = int(per_type.get(lr6.cls, 0)) + 1
	print("VDNOTE\t%s\tlights omni=%d spot=%d hidden=%d" % [chapter, int(per_type.omni), int(per_type.spot), hidden_lights])
