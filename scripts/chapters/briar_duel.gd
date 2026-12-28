extends RefCounted

## Chapter XVII, The Crown of Briars — boss district.
##
## Owns the circular open-sky arena north of the Thorn Gate (x -21..21,
## z -68..-18, floor y0) and the duel with the Rust-Crowned Knight, a giant in
## rusted plate with grass growing through the links of his mail and a crown of
## briar. The knight is dormant and untouchable while the player is outside the
## ring; stepping inside wakes him. He fights with a readable telegraphed sweep,
## a delayed slam, a charge, and — in phase two — a rust volley, all of which
## open him to parry, spell and dodge answers. Defeat sets st.duel_done; the
## story layer (briar_oath) owns the aftermath and the crown site at (0,0,-54).
##
## Standard-AI suppression: the knight carries meta briar_duelist=true (the
## parent guards enemy_ai.gd on it) and meta dormant=true, so the stock AI never
## drives him even before that guard lands. All of his motion, telegraphs and
## attacks live in step().

const L = preload("res://scripts/level_builder.gd")
const Combat = preload("res://scripts/combat_systems.gd")
const Cast = preload("res://scripts/cast.gd")
const Fighter = preload("res://scripts/fighter.gd")
const Small = preload("res://scripts/small_things.gd")

# --- Owned district ------------------------------------------------------
const ARENA_MIN_X := -21.0
const ARENA_MAX_X := 21.0
const ARENA_MIN_Z := -68.0
const ARENA_MAX_Z := -18.0
const ARENA_CENTER := Vector3(0.0, 0.0, -43.0)
const SOUTH_WALL_Z := -18.0
const GATE_HALF := 3.5              # open south passage, x ±3.5 at z -18
const CROWN_SITE := Vector3(0.0, 0.0, -54.0)   # left clear for briar_oath

# --- Boss ----------------------------------------------------------------
const BOSS_ID := "duel_rust_knight"
const BOSS_NAME := "THE RUST-CROWNED KNIGHT"
const BOSS_MAX_HP := 720
const BOSS_PHASE2_HP := 360
const BOSS_HOME := Vector3(0.0, 0.0, -46.0)    # clear of the crown site

# --- Attack tuning -------------------------------------------------------
const SWEEP_WINDUP := 0.70
const SWEEP_RECOVER := 1.30
const SWEEP_DRAG := 1.00              # Iron Thorn lesson: the blade drags, recovery stretches
const SWEEP_REACH := 4.6
const SWEEP_DAMAGE := 26
const SLAM_WINDUP := 0.50
const SLAM_HOLD := 0.90
const SLAM_RECOVER := 1.85
const SLAM_REACH := 3.0
const SLAM_REACH_THORN := 2.1         # Silver Thorn lesson: short reach, no shockwave follow-up
const SLAM_DAMAGE := 30
const LUNGE_WINDUP := 0.55
const LUNGE_RECOVER := 1.15
const LUNGE_TIME := 0.34
const LUNGE_SPEED := 10.5
const LUNGE_DAMAGE := 22
## The run and the point of the sword together.
const LUNGE_REACH := 5.1
const VOLLEY_WINDUP := 0.70
const VOLLEY_RECOVER := 1.55
const STAGGER_PAUSE := 0.35         # >= this stagger meta counts as a real stagger
const ENGAGE_DIST := 4.0            # ideal melee range

const RUST := Color("8a4a2a")
const GRASS := Color("4a6a3a")
const BLOOD_TINT := Color("b04a2a")
const PHASE2_TINT := Color("ff9c40")

# Deterministic attack rotation (indexed by duel_sequence) so the fight reads
# the same every visit and the headless test can drive it precisely.
const PHASE1_ATTACKS := ["sweep", "slam", "sweep", "lunge"]
const PHASE2_ATTACKS := ["sweep", "slam", "volley", "sweep", "lunge"]


# --------------------------------------------------------------------------
# State
# --------------------------------------------------------------------------

static func default_state() -> Dictionary:
	return {
		"duel_hp": BOSS_MAX_HP,
		"duel_phase": 0,
		"duel_active": false,
	}


static func _repair_state(st: Dictionary) -> void:
	for key in default_state():
		if not st.has(key):
			st[key] = default_state()[key]
	if st.get("duel_done",false):
		st.duel_hp = 0
	elif int(st.get("duel_hp", BOSS_MAX_HP)) <= 0:
		st["duel_hp"] = BOSS_MAX_HP


# --------------------------------------------------------------------------
# Briar lesson hooks (briar_lesson.gd)
# --------------------------------------------------------------------------
# A thorn only changes its move when it was taken AND the knight was watched
# showing that changed move from behind the hedge. Without the lesson every
# move keeps its original timing and reach.

static func thorn_taken(st: Dictionary, move: String) -> bool:
	var taken: Variant = st.get("thorn_moves", [])
	return taken is Array and (taken as Array).has(move)


static func lesson_active(st: Dictionary, move: String) -> bool:
	var seen: Variant = st.get("lesson_seen", [])
	return seen is Array and (seen as Array).has(move) and thorn_taken(st, move)


static func phase_scale(phase: int) -> float:
	return 0.7 if phase >= 1 else 1.0


static func sweep_recover(changed: bool, phase: int) -> float:
	return (SWEEP_RECOVER + (SWEEP_DRAG if changed else 0.0)) * phase_scale(phase)


static func slam_reach(changed: bool) -> float:
	return SLAM_REACH_THORN if changed else SLAM_REACH


# --------------------------------------------------------------------------
# Build
# --------------------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	_repair_state(st)
	var m: Dictionary = game.mats.duplicate()
	_make_materials(game, m)
	_build_floor(game, root, m)
	_build_perimeter(game, root, m)
	_build_cover(game, root, m)
	_build_overgrowth(game, root, m)
	_spawn_boss(game, root, st, m)


static func _make_materials(game, m: Dictionary) -> void:
	m.rust = game._material(Color("8a4a2a"))
	m.rust.metallic = 0.55
	m.rust.roughness = 0.85
	m.rust_dark = preload("res://scripts/surfaces.gd").grain(game._material(Color("57331f")), "iron")
	m.rust_dark.metallic = 0.5
	m.rust_dark.roughness = 0.9
	m.rust_iron = game._material(Color("6a4a35"))
	m.rust_iron.metallic = 0.7
	m.rust_iron.roughness = 0.5
	m.grass = game._material(Color("4a6a3a"))
	m.grass_dark = game._material(Color("35502a"))
	m.briar = preload("res://scripts/surfaces.gd").grain(game._material(Color("3a2620")), "timber")
	m.leaf = game._material(Color("55704a"))
	m.soil = game._material(Color("4a3a30"))
	m.warn = game._material(Color(1.0, 0.30, 0.12, 0.55), true)
	m.warn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.slamwarn = game._material(Color(1.0, 0.44, 0.14, 0.6), true)
	m.slamwarn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.phase2 = game._material(Color("ff9c40"), true)


static func _build_floor(game, root: Node3D, m: Dictionary) -> void:
	# Owned rectangular floor at y0 under the whole district. The circular
	# arena is drawn as a raised rim of stone on top of it.
	L.slab(root, "duel_floor", Rect2(ARENA_MIN_X, ARENA_MIN_Z, ARENA_MAX_X - ARENA_MIN_X, ARENA_MAX_Z - ARENA_MIN_Z), 0.0, m.floor)
	var rim := _ring(root, ARENA_CENTER + Vector3.UP * 0.03, 19.0, m.rust_dark, 0.34)
	rim.scale = Vector3(1.0, 1.0, 0.12)
	# Broken inner ring of worn stone marks the fighting circle.
	for i in 34:
		var a := TAU * float(i) / 34.0
		if i % 5 == 0:
			continue
		var p := ARENA_CENTER + Vector3(cos(a), 0.0, sin(a)) * 17.4
		L.box(root, "duel_ring_stone", p + Vector3.UP * 0.02, Vector3(0.5, 0.04, 0.34), m.stone, false).rotation.y = -a
	game._light(ARENA_CENTER + Vector3(0.0, 8.0, 0.0), Color("ffcf9a"), 0.0, 30.0)


static func _build_perimeter(game, root: Node3D, m: Dictionary) -> void:
	# Rough ruined perimeter wall with the one open south passage. Open sky above.
	var wall_h := 6.0
	var th := 0.7
	# North wall.
	L.box(root, "duel_wall_n", Vector3(0.0, wall_h * 0.5, ARENA_MIN_Z + 0.35), Vector3(ARENA_MAX_X - ARENA_MIN_X + th, wall_h, th), m.basalt, true)
	# East / west walls.
	for side in [-1, 1]:
		L.box(root, "duel_wall_ew", Vector3(side * (ARENA_MAX_X + 0.35), wall_h * 0.5, ARENA_CENTER.z), Vector3(th, wall_h, ARENA_MAX_Z - ARENA_MIN_Z + th), m.basalt, true)
	# South wall split around the passage x in [-3.5, 3.5].
	var south_span := (ARENA_MAX_X - GATE_HALF) * 0.5
	for side in [-1, 1]:
		var cx: float = float(side) * (GATE_HALF + south_span)
		L.box(root, "duel_wall_s", Vector3(cx, wall_h * 0.5, SOUTH_WALL_Z), Vector3(south_span * 2.0, wall_h, th), m.basalt, true)
	# Broken crenellation along the top for the overgrown look.
	for side in [-1, 1]:
		for i in 7:
			var z := ARENA_MIN_Z + 2.0 + float(i) * 8.0
			L.box(root, "duel_cren", Vector3(side * (ARENA_MAX_X + 0.35), wall_h + 0.55, z), Vector3(th + 0.2, 1.1, 1.3), m.stone, true)
	for i in 9:
		L.box(root, "duel_cren_n", Vector3(-18.0 + float(i) * 4.5, wall_h + 0.55, ARENA_MIN_Z + 0.35), Vector3(1.3, 1.1, th + 0.2), m.stone, true)


static func _build_cover(game, root: Node3D, m: Dictionary) -> void:
	# Ruined stone pillars and a fallen lintel provide cover to break line of
	# sight and dodge around. Kept clear of the centre, the boss home and the
	# crown site.
	var spots: Array[Vector3] = [
		Vector3(-8.0, 0.0, -26.0), Vector3(8.0, 0.0, -26.0),
		Vector3(-12.0, 0.0, -38.0), Vector3(12.0, 0.0, -38.0),
		Vector3(-7.0, 0.0, -52.0), Vector3(7.0, 0.0, -52.0),
		Vector3(-15.0, 0.0, -56.0), Vector3(15.0, 0.0, -56.0),
		Vector3(-11.0, 0.0, -62.0), Vector3(11.0, 0.0, -62.0),
	]
	for i in spots.size():
		var p: Vector3 = spots[i]
		var h := 3.4 + 0.4 * float(i % 3)
		L.cylinder(root, "duel_pillar", p + Vector3.UP * h * 0.5, 0.7, h, m.stone, true, 9)
		L.box(root, "duel_pillar_base", p + Vector3.UP * 0.12, Vector3(1.8, 0.24, 1.8), m.rust_dark, true)
		L.box(root, "duel_pillar_cap", p + Vector3.UP * (h + 0.2), Vector3(1.9, 0.4, 1.9), m.stone, true)
	# A few low broken walls as additional cover.
	for p in [Vector3(-4.5, 0.0, -30.0), Vector3(4.5, 0.0, -48.0), Vector3(-4.0, 0.0, -62.0)]:
		L.box(root, "duel_lowwall", p + Vector3.UP * 1.1, Vector3(2.8, 2.2, 0.6), m.stone, true)


static func _build_overgrowth(game, root: Node3D, m: Dictionary) -> void:
	# Briar coils and grass tufts so the ring reads as overgrown.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1741
	for i in 42:
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(4.0, 16.0)
		var p := ARENA_CENTER + Vector3(cos(a), 0.0, sin(a)) * r
		if p.distance_to(CROWN_SITE) < 3.6 or p.distance_to(BOSS_HOME) < 2.4:
			continue
		if rng.randf() < 0.5:
			_briar_coil(root, p, rng.randf_range(0.4, 0.9), m, int(rng.randi_range(5, 9)), int(rng.randi()))
		else:
			_grass_tuft(root, p, m, rng)
	for i in 26:
		var p := Vector3(rng.randf_range(-19.5, 19.5), 0.0, rng.randf_range(-66.0, -20.0))
		if p.distance_to(CROWN_SITE) < 3.6 or p.distance_to(BOSS_HOME) < 2.4:
			continue
		_grass_tuft(root, p, m, rng)


# --------------------------------------------------------------------------
# Boss spawn + custom rig
# --------------------------------------------------------------------------

static func _spawn_boss(game, root: Node3D, st: Dictionary, m: Dictionary) -> void:
	if bool(st.get("duel_done", false)) or st.get("dead", []).has(BOSS_ID):
		st["duel_done"] = true
		return
	# briar_knight is a purpose-made kind: it never matches warden/colossus death
	# handlers nor the flask-drop list, so defeat uses the generic handler.
	game._enemy(BOSS_HOME, true, BOSS_ID, true, "briar_knight")
	var boss: CharacterBody3D = game.boss
	if not is_instance_valid(boss):
		return
	boss.set_meta("display_name", BOSS_NAME)
	boss.set_meta("max_hp", BOSS_MAX_HP)
	boss.set_meta("hp", int(st.get("duel_hp", BOSS_MAX_HP)))
	boss.set_meta("briar_duelist", true)     # parent enemy_ai.gd guard signal
	boss.set_meta("dormant", true)           # suppress stock AI now
	boss.set_meta("home_pos", BOSS_HOME)
	boss.set_meta("duel_phase", int(st.get("duel_phase", 0)))
	boss.set_meta("duel_state", "awaken" if bool(st.get("duel_active", false)) else "dormant")
	boss.set_meta("duel_timer", 0.0)
	boss.set_meta("duel_attack", "")
	boss.set_meta("duel_sequence", 0)
	boss.set_meta("duel_lunge_dir", Vector3.ZERO)
	boss.set_meta("duel_slam_pos", BOSS_HOME)
	boss.set_meta("duel_phase_mat", m.phase2)
	boss.rotation.y = PI

	# Swap the stock sprite rig for the original rusted knight.
	var old_rig: Node3D = boss.get_meta("rig")
	if is_instance_valid(old_rig):
		old_rig.queue_free()
	var rig := _build_knight_rig(m)
	boss.add_child(rig)
	boss.set_meta("rig", rig)
	boss.set_meta("sword_pivot", rig.get_meta("sword_pivot"))
	boss.set_meta("duel_warn", _ring(boss, Vector3.UP * 0.06, 2.3, m.warn, 0.09))
	# Keep the impact marker in world space but free it with the knight.
	var slam := _ring(boss, Vector3.ZERO, SLAM_REACH, m.slamwarn, 0.1)
	slam.top_level = true
	slam.visible = false
	boss.set_meta("duel_slam", slam)
	_set_slam_radius(boss, slam_reach(lesson_active(st, "slam")))
	if int(st.get("duel_phase", 0)) > 0:
		_show_aura(game, boss)

	# Keep the stock warning cylinder hidden; the duel uses its own rings.
	var warning: Node3D = boss.get_meta("warning")
	if is_instance_valid(warning):
		warning.visible = false

	root.set_meta("briar_duel_boss", boss)
	_set_combat_active(game, boss, false)


static func _build_knight_rig(m: Dictionary) -> Node3D:
	if Cast.has("rust_knight"):
		return Fighter.make("rust_knight_rig", 4.35, [["rust_knight", Vector2(.2, .42)], ["rust_knight_hail", Vector2(.2, .42)]], _build_sword(m))
	var rig := Node3D.new()
	rig.name = "rust_knight_rig"
	# No "sprite_mat" meta, so stock rig animators no-op on this custom rig.
	var body := Node3D.new()
	body.name = "body_pivot"
	rig.add_child(body)

	# Legs / greaves / sabatons.
	for side in [-1, 1]:
		L.box(body, "greave", Vector3(side * 0.42, 0.72, 0.0), Vector3(0.55, 1.5, 0.55), m.rust_dark, false)
		L.box(body, "sabaton", Vector3(side * 0.42, 0.12, 0.06), Vector3(0.6, 0.24, 0.78), m.rust, false)
	# A tapered cuirass over the mail, with overlapping tassets and brass ribs.
	L.box(body, "torso", Vector3(0, 2.41, 0), Vector3(1.55, 1.52, .87), m.rust, false)
	L.cone(body, "breastplate", Vector3(0, 2.54, -.04), .7, .99, 1.22, m.rust_dark, 10).scale.z = .77
	for i in 3:
		var y := 1.52 + .17*i
		L.cone(body, "fauld", Vector3(0, y, 0), .96-.06*i, .87-.06*i, .2, m.rust_iron, 10).scale.z = .71
	L.cylinder(body, "waist_band", Vector3(0, 1.98, 0), .8, .09, m.brass, false, 10).scale.z = .74
	for side in [-1,1]:
		L.box(body, "chased_rib", Vector3(.34*side, 2.78, -.705), Vector3(.065,.86,.075), m.brass, false).rotation.z = -.94*side
		L.cylinder(body, "knee", Vector3(.42*side,1.04,0), .38,.25,m.rust_iron,false,8)
		L.cylinder(body, "knee_edge", Vector3(.42*side,1.14,0), .39,.052,m.brass,false,8)
	L.box(body, "thorn_badge", Vector3(0,2.53,-.76), Vector3(.24,.24,.09), m.brass, false).rotation.z = PI/4
	L.box(body, "thorn_jewel", Vector3(0,2.53,-.82), Vector3(.12,.12,.055), m.phase2, false).rotation.z = PI/4
	# The stacked gorget overlaps the base of the helm through every pose.
	L.cylinder(body, "mail_neck", Vector3(0,3.41,0), .325,.69,m.rust_dark,false,10)
	L.cone(body, "gorget", Vector3(0,3.26,0), .67,.4,.36,m.rust_iron,10)
	_ring(body,Vector3(0,3.42,0),.43,m.brass,.045)
	_ring(body,Vector3(0,3.55,0),.36,m.rust,.05)
	# Pauldrons + grass through the mail.
	for side in [-1, 1]:
		L.box(body, "pauldron", Vector3(side * 1.06, 3.02, 0.0), Vector3(0.62, 0.6, 0.8), m.rust_dark, false)
	for i in 8:
		var gx := -0.7 + 0.2 * float(i)
		L.cone(body, "grass", Vector3(gx, 3.35, 0.15 + 0.2 * fmod(float(i), 2.0)), 0.04, 0.01, 0.34 + 0.08 * float(i % 3), m.grass, 4).rotation = Vector3(0.2, 0.0, (i % 2) * 0.5 - 0.25)
	# Left arm (shield-less, resting).
	var arm_l := Node3D.new()
	arm_l.name = "arm_l"
	body.add_child(arm_l)
	arm_l.position = Vector3(-0.95, 2.9, 0.0)
	L.box(arm_l, "upper_arm", Vector3(0.0, -0.4, 0.0), Vector3(0.5, 0.85, 0.5), m.rust, false)
	L.box(arm_l, "gauntlet", Vector3(0.0, -1.0, 0.05), Vector3(0.42, 0.4, 0.42), m.rust_dark, false)
	# Head, helm and crown of briars.
	var head := Node3D.new()
	head.name = "head_node"
	body.add_child(head)
	head.position = Vector3(0.0, 3.7, 0.0)
	L.cylinder(head, "helm", Vector3(0.0, 0.16, 0.0), 0.42, 0.5, m.rust_dark, false, 8)
	L.box(head, "visor", Vector3(0,.135,-.395), Vector3(.69,.35,.175), m.rust, false)
	L.box(head, "brow", Vector3(0,.31,-.46), Vector3(.76,.055,.115),m.brass,false)
	L.box(head, "visor_recess", Vector3(0,.201,-.49), Vector3(.635,.12,.04),m.dark,false)
	L.box(head, "eye_slit", Vector3(0,.20,-.52), Vector3(.55,.037,.028),m.phase2,false)
	L.box(head, "nasal", Vector3(0,.128,-.543), Vector3(.056,.33,.055),m.rust_iron,false)
	for i in [-3,-2,-1,1,2,3]:
		L.box(head, "vent", Vector3(.087*i,.045,-.49),Vector3(.035,.105,.025),m.dark,false)
	L.cylinder(head,"crown_band",Vector3(0,.43,0),.445,.115,m.brass,false,10)
	_build_crown(head, m)
	# Sword arm with a pivot for windup / sweep / slam animation.
	var sword_pivot := Node3D.new()
	sword_pivot.name = "sword_pivot"
	body.add_child(sword_pivot)
	sword_pivot.position = Vector3(0.9, 2.9, 0.1)
	L.box(sword_pivot, "upper_arm", Vector3(0.0, -0.4, 0.0), Vector3(0.5, 0.85, 0.5), m.rust, false)
	sword_pivot.add_child(_build_sword(m))

	rig.set_meta("body_pivot", body)
	rig.set_meta("sword_pivot", sword_pivot)
	return rig


static func _build_crown(head: Node3D, m: Dictionary) -> void:
	_ring(head, Vector3(0.0, 0.5, 0.0), 0.46, m.rust, 0.05)
	for i in 7:
		var a := TAU * float(i) / 7.0
		L.cone(head, "crown_thorn", Vector3(cos(a) * 0.46, 0.72, sin(a) * 0.46), 0.045, 0.0, 0.34 + 0.06 * float(i % 2), m.briar, 4)
		L.cone(head, "crown_grass", Vector3(cos(a) * 0.4, 0.6, sin(a) * 0.4), 0.02, 0.0, 0.4, m.grass_dark, 3).rotation.z = 0.3 * cos(a)


static func _build_sword(m: Dictionary) -> Node3D:
	var sword := Node3D.new()
	sword.name = "rust_sword"
	# A two-handed grip bound in wire, bent quillons, and an edge the rust has eaten.
	L.cylinder(sword, "grip", Vector3(0.0, 0.0, 0.0), 0.062, 0.72, m.timber, false, 10)
	for i in 6:
		L.cylinder(sword, "wire", Vector3(0.0, -0.28 + 0.11 * i, 0.0), 0.069, 0.022, m.brass, false, 10)
	Small.ball(sword, "pommel", Vector3(0.0, -0.42, 0.0), 0.11, m.rust_iron)
	for side in [-1, 1]:
		L.cylinder(sword, "crossguard", Vector3(side * 0.22, 0.41, 0.0), 0.045, 0.46, m.brass, false, 8).rotation.z = PI / 2 - side * 0.22
		Small.ball(sword, "quillon", Vector3(side * 0.45, 0.46, 0.0), 0.07, m.brass)
	Small.blade(sword, "blade", Vector3(0.0, 0.4, 0.0), 2.7, 0.3, m.rust_iron, 0.0, 0.3)
	return sword


# --------------------------------------------------------------------------
# Small geometry helpers
# --------------------------------------------------------------------------

static func _ring(parent: Node3D, pos: Vector3, radius: float, mat: Material, width: float) -> Node3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = maxf(0.02, radius - width)
	mesh.outer_radius = radius + width
	mesh.rings = 40
	mesh.ring_segments = 6
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	node.position = pos
	return node


# Resize the slam's ground warning ring to match the reach it will actually hit.
static func _set_slam_radius(boss: CharacterBody3D, radius: float) -> void:
	var slam: Variant = boss.get_meta("duel_slam") if boss.has_meta("duel_slam") else null
	if not is_instance_valid(slam) or not (slam is MeshInstance3D):
		return
	var mesh: Mesh = (slam as MeshInstance3D).mesh
	if mesh is TorusMesh:
		var torus := mesh as TorusMesh
		torus.inner_radius = maxf(0.02, radius - 0.1)
		torus.outer_radius = radius + 0.1


static func _briar_coil(parent: Node3D, p: Vector3, radius: float, m: Dictionary, thorns: int, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var coil := _ring(parent, p, radius, m.briar, 0.045)
	coil.rotation = Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0.0, TAU), rng.randf_range(-0.4, 0.4))
	for i in thorns:
		var a := TAU * float(i) / float(thorns) + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a), 0.0, sin(a))
		var t := L.cone(coil, "thorn", out * radius, 0.05, 0.0, 0.2, m.briar, 4)
		t.rotation = Vector3(PI * 0.5, -a + PI * 0.5, 0.0)
		if i % 3 == 0:
			L.box(coil, "leaf", out * radius + Vector3.UP * 0.04, Vector3(0.14, 0.02, 0.08), m.leaf, false).rotation.y = -a


static func _grass_tuft(parent: Node3D, p: Vector3, m: Dictionary, rng: RandomNumberGenerator) -> void:
	for i in rng.randi_range(3, 6):
		var blade := L.cone(parent, "blade", p + Vector3.UP * 0.05, 0.03, 0.0, rng.randf_range(0.25, 0.6), m.grass if rng.randf() < 0.7 else m.grass_dark, 3)
		blade.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3))


# --------------------------------------------------------------------------
# Combat-active / dormant management
# --------------------------------------------------------------------------

# The knight is only damageable while in game.enemies. Outside the arena he is
# removed so melee, bolts and AoE all no-op on him (no free ranged kill), and
# his stock AI is suppressed via dormant=true.
static func _set_combat_active(game, boss: CharacterBody3D, active: bool) -> void:
	if not is_instance_valid(boss):
		return
	boss.set_meta("dormant", true)
	if active:
		boss.collision_layer = Combat.LAYER_ENEMY
		boss.collision_mask = Combat.LAYER_WORLD | Combat.LAYER_ENEMY | Combat.LAYER_PUSHABLE | Combat.LAYER_PLAYER
		if not game.enemies.has(boss):
			game.enemies.append(boss)
		if not game.bosses.has(boss):
			game.bosses.append(boss)
		game.boss = boss
	else:
		boss.velocity = Vector3.ZERO
		boss.collision_layer = 0
		boss.collision_mask = 0
		if game.enemies.has(boss):
			game.enemies.erase(boss)
		if game.bosses.has(boss):
			game.bosses.erase(boss)
		if game.boss == boss:
			game.boss = null


# --------------------------------------------------------------------------
# Step
# --------------------------------------------------------------------------

static func step(game, st: Dictionary, delta: float) -> void:
	if delta <= 0.0:
		return
	var ref: Variant = game.level_root.get_meta("briar_duel_boss") if game.level_root.has_meta("briar_duel_boss") else null
	var boss: CharacterBody3D = ref if is_instance_valid(ref) else null

	# Persist live boss hp/phase back into state every frame while he is up.
	if is_instance_valid(boss) and game.enemies.has(boss):
		st["duel_hp"] = int(boss.get_meta("hp", BOSS_MAX_HP))
		st["duel_phase"] = int(boss.get_meta("duel_phase", 0))

	if bool(st.get("duel_done", false)):
		_cleanup_defeated(game, boss)
		return

	if st.get("dead",[]).has(BOSS_ID):
		_complete_duel(game, st, boss)
		return
	if not is_instance_valid(boss) or boss.is_queued_for_deletion():
		return

	var inside := bool(st.get("keep_done",false)) and bool(st.get("barrow_done",false)) and _player_inside_arena(game.player.global_position)
	if inside:
		if not game.enemies.has(boss):
			# A lesson may have drawn the knight out. He goes home as soon as both
			# thorns are taken, so nobody sees him jump: only a load or a leap that
			# finds him still at the hedge puts him back. Otherwise he fights where
			# he stands.
			if boss.get_meta("lesson_hold", false) or boss.get_meta("lesson_away", false):
				boss.set_meta("lesson_hold", false)
				boss.set_meta("lesson_away", false)
				if boss.global_position.z > SOUTH_WALL_Z - 8.0:
					boss.global_position = BOSS_HOME
				boss.velocity = Vector3.ZERO
				boss.rotation.y = PI
				boss.set_meta("duel_state", "dormant")
				boss.set_meta("duel_attack", "")
				boss.set_meta("duel_timer", 0.0)
				boss.set_meta("duel_sequence", 0)
				_telegraphs(boss, false, Vector3.ZERO)
				_pose_rest(boss, 1.0)
			_set_combat_active(game, boss, true)
			if not bool(st.get("duel_active", false)):
				# Kept just before he stands: a second try starts at the hedge.
				game._on_checkpoint_reached("briar_duel_gate", "The Hedge Gate")
				st["duel_active"] = true
				_awaken(game, boss, st)
		_run_ai(game, boss, st, delta)
	else:
		if game.enemies.has(boss):
			_set_combat_active(game, boss, false)
		_run_dormant(game, boss, st, delta)


static func _player_inside_arena(p: Vector3) -> bool:
	return absf(p.x) <= 20.9 and p.z <= SOUTH_WALL_Z - 0.5 and p.z >= ARENA_MIN_Z + 0.5


static func _complete_duel(game, st: Dictionary, boss: CharacterBody3D) -> void:
	if bool(st.get("duel_done", false)):
		return
	st["duel_done"] = true
	st["duel_hp"] = 0
	if is_instance_valid(boss) and not boss.is_queued_for_deletion():
		game.enemies.erase(boss)
		game.bosses.erase(boss)
		boss.queue_free()
	game.boss = null
	if game.level_root.has_meta("briar_duel_boss"):
		game.level_root.remove_meta("briar_duel_boss")
	# The story layer (briar_oath) owns the aftermath; here just a quiet rust note.
	if game.has_method("_sound_at"):
		game._sound_at("iron_release", CROWN_SITE + Vector3.UP, 0.6)


static func _cleanup_defeated(game, boss: CharacterBody3D) -> void:
	if is_instance_valid(boss) and not boss.is_queued_for_deletion():
		game.enemies.erase(boss)
		game.bosses.erase(boss)
		boss.queue_free()
	if game.boss != null and not is_instance_valid(game.boss):
		game.boss = null
	if game.boss == boss:
		game.boss = null
	if game.level_root.has_meta("briar_duel_boss"):
		game.level_root.remove_meta("briar_duel_boss")


static func _awaken(game, boss: CharacterBody3D, st: Dictionary) -> void:
	boss.set_meta("duel_state", "awaken")
	boss.set_meta("duel_timer", 1.0)
	if is_instance_valid(game.narrative):
		game.narrative.show_style_banner(BOSS_NAME, PHASE2_TINT)
	if game.has_method("_message"):
		game._message("THE KNIGHT STANDS  •  MIND THE SWEEP, PARRY THE SLAM", 3.2)
	if game.has_method("_sound_at"):
		game._sound_at("iron_release", boss.global_position, 0.7)


static func _phase_two(game, boss: CharacterBody3D, st: Dictionary) -> void:
	st["duel_phase"] = 1
	boss.set_meta("duel_phase", 1)
	boss.set_meta("duel_sequence", 0)
	if is_instance_valid(game.narrative):
		game.narrative.show_style_banner("PHASE II — THE CROWN OF BRIARS BURNS", PHASE2_TINT)
	if game.has_method("_sound_at"):
		game._sound_at("bell", boss.global_position, 0.8)
	_show_aura(game, boss)


static func _show_aura(game, boss: CharacterBody3D) -> void:
	var aura: Node3D = boss.get_meta("duel_aura") if boss.has_meta("duel_aura") else null
	if not is_instance_valid(aura):
		var mat: Material = boss.get_meta("duel_phase_mat")
		if not is_instance_valid(mat):
			mat = game._material(PHASE2_TINT, true)
		aura = _ring(boss, Vector3(0.0, 2.0, 0.0), 1.5, mat, 0.08)
		boss.set_meta("duel_aura", aura)


static func _run_dormant(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	# While the briar lesson holds him behind the hedge it owns his pose.
	if boss.get_meta("lesson_hold", false):
		return
	boss.set_meta("duel_state", "dormant")
	boss.set_meta("duel_timer", 0.0)
	boss.set_meta("duel_attack", "")
	boss.set_meta("duel_sequence", 0)
	_telegraphs(boss, false, Vector3.ZERO)
	_pose_rest(boss, delta)
	# Ease back toward home (position only — hp is preserved, so no tether reset).
	var home: Vector3 = boss.get_meta("home_pos", BOSS_HOME)
	var flat := Vector3(boss.global_position.x - home.x, 0.0, boss.global_position.z - home.z)
	if flat.length() > 0.4:
		var back := flat.normalized() * minf(flat.length(), 6.0 * delta)
		boss.global_position = Vector3(boss.global_position.x - back.x, home.y, boss.global_position.z - back.z)
		boss.rotation.y = lerp_angle(boss.rotation.y, PI, minf(1.0, delta * 4.0))
	else:
		boss.global_position = Vector3(home.x, home.y, home.z)


# --------------------------------------------------------------------------
# Boss AI state machine
# --------------------------------------------------------------------------

static func _run_ai(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	if not is_instance_valid(player) or game.hp <= 0:
		return

	# Stock AI never ticks these for a dormant enemy; tick them here.
	_tick_meta(boss, "stagger", delta)
	_tick_meta(boss, "interrupt_recovery", delta)
	_tick_meta(boss, "hit_flash", delta * 6.0)

	# Elemental status: the stock-AI guard skips its tick, so run it here. A
	# solid-frozen knight is a spell opening — immobilised and primed to shatter.
	var elemental = boss.get_meta("elemental") if boss.has_meta("elemental") else null
	var frozen := false
	if is_instance_valid(elemental):
		if elemental.tick(delta).burn_tick:
			game._damage_enemy(boss, int(10.0 * game.damage_mult), false)
			if not is_instance_valid(boss) or not game.enemies.has(boss):
				return
		frozen = elemental.is_solid_frozen()

	# Phase transition.
	if int(boss.get_meta("duel_phase", 0)) == 0 and int(boss.get_meta("hp", BOSS_MAX_HP)) <= BOSS_PHASE2_HP:
		_phase_two(game, boss, st)
		boss.set_meta("stagger", maxf(float(boss.get_meta("stagger", 0.0)), 1.4))

	# Solid freeze and real stagger (parry / reflected / shock) both open him up.
	if frozen:
		boss.set_meta("duel_state", "frozen")
		boss.set_meta("duel_attack", "")
		_telegraphs(boss, false, Vector3.ZERO)
		_move_boss(boss, Vector3.ZERO, delta, 14.0)
		_pose_rest(boss, delta)
		return

	if float(boss.get_meta("stagger", 0.0)) >= STAGGER_PAUSE:
		boss.set_meta("duel_state", "stagger")
		boss.set_meta("duel_attack", "")
		_telegraphs(boss, false, Vector3.ZERO)
		_move_boss(boss, Vector3.ZERO, delta, 14.0)
		_pose_rest(boss, delta)
		return

	var state := str(boss.get_meta("duel_state", "idle"))
	var timer := maxf(0.0, float(boss.get_meta("duel_timer", 0.0)) - delta)
	boss.set_meta("duel_timer", timer)

	match state:
		"awaken":
			_pose_awaken(boss, delta)
			_move_boss(boss, Vector3.ZERO, delta, 14.0)
			if timer <= 0.0:
				boss.set_meta("duel_state", "idle")
				boss.set_meta("duel_timer", 0.6)
		"idle":
			_idle(game, boss, st, delta)
		"windup":
			_windup(game, boss, st, delta)
		"slam_hold":
			_slam_hold(game, boss, st, delta)
		"slam":
			_slam(game, boss, st, delta)
		"lunge":
			_lunge(game, boss, st, delta)
		"recover":
			_recover(game, boss, st, delta)
		"stagger", "frozen":
			# The status checks above held him still until this frame.
			boss.set_meta("duel_state", "idle")
			boss.set_meta("duel_timer", 0.0)
		_:
			boss.set_meta("duel_state", "idle")


static func _idle(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	var dist := _flat_dist(boss.global_position, player.global_position)
	_face_toward(boss, player.global_position, delta)
	_telegraphs(boss, false, Vector3.ZERO)

	var toward := _flat_dir(boss.global_position, player.global_position)
	var desired := Vector3.ZERO
	if dist > ENGAGE_DIST:
		desired = toward * 3.4
	_move_boss(boss, desired, delta, 10.0)
	_pose_rest(boss, delta)

	var phase := int(boss.get_meta("duel_phase", 0))
	var attacks: Array = PHASE2_ATTACKS if phase >= 1 else PHASE1_ATTACKS
	var attack := str(attacks[int(boss.get_meta("duel_sequence", 0)) % attacks.size()])
	# At range the knight closes ground rather than whiffing a melee swing.
	if dist > 6.0:
		attack = "volley" if phase >= 1 else "lunge"
	if float(boss.get_meta("duel_timer", 0.0)) <= 0.0:
		boss.set_meta("duel_sequence", int(boss.get_meta("duel_sequence", 0)) + 1)
		_begin_attack(boss, attack, dist, toward)


static func _begin_attack(boss: CharacterBody3D, attack: String, dist: float, toward: Vector3) -> void:
	boss.set_meta("duel_state", "windup")
	boss.set_meta("duel_attack", attack)
	match attack:
		"slam":
			boss.set_meta("duel_timer", SLAM_WINDUP)
		"sweep":
			boss.set_meta("duel_timer", SWEEP_WINDUP)
		"lunge":
			boss.set_meta("duel_timer", LUNGE_WINDUP)
			boss.set_meta("duel_lunge_dir", toward)
		"volley":
			boss.set_meta("duel_timer", VOLLEY_WINDUP)
		_:
			boss.set_meta("duel_timer", SWEEP_WINDUP)


static func _windup(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	var attack := str(boss.get_meta("duel_attack", "sweep"))
	_face_toward(boss, player.global_position, delta)
	_move_boss(boss, Vector3.ZERO, delta, 16.0)

	match attack:
		"slam":
			var toward := _flat_dir(boss.global_position, player.global_position)
			var target := boss.global_position + toward * 3.0
			boss.set_meta("duel_slam_pos", target)
			_set_slam_radius(boss, slam_reach(lesson_active(st, "slam")))
			_telegraphs(boss, true, target)
			_pose_raise(boss, delta)
		"lunge":
			_telegraphs(boss, true, Vector3.ZERO)
			_pose_lunge(boss, delta)
		"volley":
			_telegraphs(boss, true, Vector3.ZERO)
			_pose_raise(boss, delta)
		_:
			_telegraphs(boss, true, Vector3.ZERO)
			_pose_raise(boss, delta)

	if float(boss.get_meta("duel_timer", 0.0)) <= 0.0:
		match attack:
			"slam":
				boss.set_meta("duel_state", "slam_hold")
				boss.set_meta("duel_timer", SLAM_HOLD)
			"sweep":
				_do_sweep(game, boss, st)
			"lunge":
				boss.set_meta("duel_state", "lunge")
				boss.set_meta("duel_timer", LUNGE_TIME)
			"volley":
				_do_volley(game, boss)
			_:
				_do_sweep(game, boss, st)


static func _do_sweep(game, boss: CharacterBody3D, st: Dictionary) -> void:
	_pose_sweep(boss)
	_slash_visual(game, boss)
	if game.has_method("_sound_at"):
		game._sound_at("axe", boss.global_position + Vector3.UP * 1.8, 0.8)
	var player: CharacterBody3D = game.player
	if _in_front_arc(boss, player.global_position, SWEEP_REACH, 0.2):
		game._hurt(SWEEP_DAMAGE, boss.global_position, BLOOD_TINT, boss)
	boss.set_meta("duel_state", "recover")
	boss.set_meta("duel_timer", sweep_recover(lesson_active(st, "sweep"), int(boss.get_meta("duel_phase", 0))))


static func _slam_hold(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	_face_toward(boss, player.global_position, delta)
	_move_boss(boss, Vector3.ZERO, delta, 16.0)
	var target: Vector3 = boss.get_meta("duel_slam_pos", BOSS_HOME)
	_set_slam_radius(boss, slam_reach(lesson_active(st, "slam")))
	_telegraphs(boss, true, target)
	_pose_hold(boss, delta)
	if float(boss.get_meta("duel_timer", 0.0)) <= 0.0:
		boss.set_meta("duel_state", "slam")
		boss.set_meta("duel_timer", 0.1)
		_do_slam_impact(game, boss, st)


static func _slam(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	_move_boss(boss, Vector3.ZERO, delta, 16.0)
	_pose_slam(boss, delta)
	_telegraphs(boss, false, Vector3.ZERO)
	if float(boss.get_meta("duel_timer", 0.0)) <= 0.0:
		boss.set_meta("duel_state", "recover")
		boss.set_meta("duel_timer", SLAM_RECOVER * _phase_recover(boss))


static func _do_slam_impact(game, boss: CharacterBody3D, st: Dictionary) -> void:
	var target: Vector3 = boss.get_meta("duel_slam_pos", BOSS_HOME)
	var changed := lesson_active(st, "slam")
	_pose_slam(boss, 1.0)
	if game.has_method("_sound_at"):
		game._sound_at("maul", target, 0.9)
	if not changed and game.has_method("_shockwave"):
		game._shockwave(target + Vector3.UP * 0.15, PHASE2_TINT, 3.2)
	if game.has_method("_spell_impact"):
		game._spell_impact(target + Vector3.UP * 0.15, PHASE2_TINT)
	var player: CharacterBody3D = game.player
	var flat := Vector3(player.global_position.x - target.x, 0.0, player.global_position.z - target.z)
	if flat.length() <= slam_reach(changed) and player.global_position.y < 1.5:
		game._hurt(SLAM_DAMAGE, target, BLOOD_TINT, boss)


static func _lunge(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var dir: Vector3 = boss.get_meta("duel_lunge_dir", Vector3.ZERO)
	_move_boss(boss, dir * LUNGE_SPEED, delta, 60.0)
	_pose_lunge(boss, delta)
	_telegraphs(boss, false, Vector3.ZERO)
	var player: CharacterBody3D = game.player
	if _in_front_arc(boss, player.global_position, 2.2, 0.0):
		game._hurt(LUNGE_DAMAGE, boss.global_position, BLOOD_TINT, boss)
		boss.set_meta("duel_state", "recover")
		boss.set_meta("duel_timer", LUNGE_RECOVER * _phase_recover(boss))
	elif float(boss.get_meta("duel_timer", 0.0)) <= 0.0 or boss.is_on_wall():
		boss.set_meta("duel_state", "recover")
		boss.set_meta("duel_timer", LUNGE_RECOVER * _phase_recover(boss))


static func _do_volley(game, boss: CharacterBody3D) -> void:
	if game.has_method("_sound_at"):
		game._sound_at("cast", boss.global_position + Vector3.UP * 2.2, 0.8)
	var origin: Vector3 = boss.global_position + Vector3.UP * 2.6
	var camera: Camera3D = game.camera
	var target: Vector3 = camera.global_position if is_instance_valid(camera) else game.player.global_position + Vector3.UP
	for angle: float in [-0.22, 0.0, 0.22]:
		var dir := (target - origin).normalized().rotated(Vector3.UP, angle)
		var orb: Node3D = game._spell_orb(origin, "cinder", true)
		game.enemy_bolts.append({"node": orb, "source": boss, "direction": dir, "life": 4.2, "speed": 10.5, "damage": 16, "homing": false})
	boss.set_meta("duel_state", "recover")
	boss.set_meta("duel_timer", VOLLEY_RECOVER * _phase_recover(boss))


static func _recover(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	_face_toward(boss, player.global_position, delta)
	_move_boss(boss, Vector3.ZERO, delta, 12.0)
	if str(boss.get_meta("duel_attack", "")) == "sweep" and lesson_active(st, "sweep"):
		_pose_drag(boss, delta)
	else:
		_pose_rest(boss, delta)
	_telegraphs(boss, false, Vector3.ZERO)
	if float(boss.get_meta("duel_timer", 0.0)) <= 0.0:
		boss.set_meta("duel_state", "idle")
		boss.set_meta("duel_timer", _phase_interval(boss))


static func _phase_recover(boss: CharacterBody3D) -> float:
	return phase_scale(int(boss.get_meta("duel_phase", 0)))


static func _phase_interval(boss: CharacterBody3D) -> float:
	return 0.25 if int(boss.get_meta("duel_phase", 0)) >= 1 else 0.5


# --------------------------------------------------------------------------
# Movement, facing, hit checks
# --------------------------------------------------------------------------

static func _move_boss(boss: CharacterBody3D, desired: Vector3, delta: float, accel: float) -> void:
	var horiz := Vector3(boss.velocity.x, 0.0, boss.velocity.z).move_toward(desired, delta * accel)
	boss.velocity.x = horiz.x
	boss.velocity.z = horiz.z
	if not boss.is_on_floor():
		boss.velocity.y -= 18.0 * delta
	elif boss.velocity.y < 0.0:
		boss.velocity.y = 0.0
	boss.move_and_slide()


static func _face_toward(boss: CharacterBody3D, target: Vector3, delta: float) -> void:
	var dir := Vector3(target.x - boss.global_position.x, 0.0, target.z - boss.global_position.z)
	if dir.length_squared() > 0.0001:
		boss.rotation.y = lerp_angle(boss.rotation.y, atan2(-dir.x, -dir.z), minf(1.0, delta * 9.0))


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _flat_dir(a: Vector3, b: Vector3) -> Vector3:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	return d.normalized() if d.length_squared() > 0.0001 else Vector3.FORWARD


static func _in_front_arc(boss: CharacterBody3D, target: Vector3, reach: float, min_dot: float) -> bool:
	var offset := target - boss.global_position
	var flat := Vector2(offset.x, offset.z)
	if flat.length() > reach or absf(offset.y) > 2.4:
		return false
	var forward := Vector3(-boss.global_transform.basis.z.x, 0.0, -boss.global_transform.basis.z.z).normalized()
	return forward.dot(Vector3(flat.x, 0.0, flat.y).normalized()) >= min_dot


static func _tick_meta(node: Node, key: StringName, delta: float) -> void:
	node.set_meta(key, maxf(0.0, float(node.get_meta(key, 0.0)) - delta))


# --------------------------------------------------------------------------
# Telegraphs and pose
# --------------------------------------------------------------------------

static func _telegraphs(boss: CharacterBody3D, on: bool, slam_target: Vector3) -> void:
	var warn: MeshInstance3D = boss.get_meta("duel_warn")
	if is_instance_valid(warn):
		warn.visible = on
		if on:
			# As wide as the coming blow reaches; the slam and the volley land elsewhere.
			var reach: float = {"sweep": SWEEP_REACH, "lunge": LUNGE_REACH}.get(str(boss.get_meta("duel_attack", "")), 1.3)
			(warn.mesh as TorusMesh).inner_radius = reach - 0.09
			(warn.mesh as TorusMesh).outer_radius = reach + 0.09
	var slam: Node3D = boss.get_meta("duel_slam")
	if is_instance_valid(slam):
		if on and not slam_target.is_zero_approx():
			slam.global_position = slam_target + Vector3.UP * 0.05
		slam.visible = on and not slam_target.is_zero_approx()


# The sword goes back behind the shoulder before a blow and comes down in front.
static func _pose_rest(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(0.0, 0.0, 0.15), delta)
	_body_lift(boss, 0.0, delta)


static func _pose_awaken(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(0.0, 0.0, -0.4), delta)
	_body_lift(boss, 0.0, delta)


static func _pose_raise(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(0.6, 0.0, -0.35), delta)
	_body_lift(boss, 0.05, delta)


static func _pose_hold(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(1.0, 0.0, -0.2), delta)
	_body_lift(boss, 0.06, delta)


static func _pose_sweep(boss: CharacterBody3D) -> void:
	_sword_to(boss, Vector3(-1.2, 0.0, 1.0), 1.0)
	_body_lift(boss, 0.0, 1.0)


static func _pose_slam(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(-1.75, 0.0, 0.1), delta)
	_body_lift(boss, -0.03, delta)


static func _pose_lunge(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(-1.35, 0.0, 0.0), delta)
	_body_lift(boss, -0.04, delta)


# Iron Thorn recovery: the arm gives out and the blade hangs down to the ground.
static func _pose_drag(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(-2.55, 0.0, 0.25), delta)
	_body_lift(boss, -0.12, delta)


static func _sword_to(boss: CharacterBody3D, target: Vector3, delta: float) -> void:
	var pivot: Node3D = boss.get_meta("sword_pivot")
	if is_instance_valid(pivot):
		pivot.rotation = pivot.rotation.lerp(target, minf(1.0, delta * 14.0))


static func _body_lift(boss: CharacterBody3D, amount: float, delta: float) -> void:
	var rig: Node3D = boss.get_meta("rig")
	if is_instance_valid(rig):
		var body: Node3D = rig.get_meta("body_pivot")
		if is_instance_valid(body):
			body.position.y = lerpf(body.position.y, amount, minf(1.0, delta * 12.0))


static func _slash_visual(game, boss: CharacterBody3D) -> void:
	if game.has_method("_spell_impact"):
		var fwd := -boss.global_transform.basis.z
		game._spell_impact(boss.global_position + Vector3.UP * 1.7 + fwd * 1.0, PHASE2_TINT, fwd)


# --------------------------------------------------------------------------
# Interaction and guide
# --------------------------------------------------------------------------

static func interact(_game, _use: bool = false) -> String:
	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("duel_done", false)):
		return {"text": "THE KNIGHT HAS FALLEN  •  THE CROWN WAITS", "target": CROWN_SITE}
	return {"text": "FACE THE RUST-CROWNED KNIGHT", "target": BOSS_HOME}
