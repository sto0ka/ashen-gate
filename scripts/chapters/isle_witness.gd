extends RefCounted

## Chapter XVIII, The Isle of Two Blades — the Last Witness duel district.
##
## Owns the windswept duel meadow north of the parent's pass (x -22..22,
## z -76..-32, floor y0, open south passage x ±4 at z -32) and the duel with
## the Last Witness: the island's sword champion, a woman in original lamellar
## armour with a conical reed hat, from Ash House, who has held the north ring
## since the knight broke the two-handed blade. She does NOT die — she yields.
##
## The duel is a tense timing test, deliberately distinct from briar_duel's HP
## chip-down: her stance can only be broken by a parry/counter (the existing
## X parry logic — parry her telegraphed strike, which staggers her). Three
## stance breaks make her yield. The wind matters: a gale (st.gust >= .65, the
## parent owns the 12-second clock) makes her commit to a longer, louder
## whirlwind that is easier to read and to punish. There is also an alternative
## solution: step within arm's reach and OFFER THE TWO HALVES (E) instead of
## striking, and she yields at once.
##
## Standard-AI suppression: the champion carries meta dormant=true (the parent
## guards enemy_ai.gd on it), so the stock AI never drives her. All of her
## motion, stances and attacks live in step(). She is never registered as a
## boss and her hp meta is pinned to a sentinel, so the generic death path in
## _damage_enemy can never fire — defeat is a yield, not a kill.
##
## On victory this sets st.witness_done and leaves (0,0,-66) clear: the story
## layer (isle_story) owns the cliff stone and the aftermath. The parent owns
## the gate at z -31, travel, story, checkpoints and music.

const L = preload("res://scripts/level_builder.gd")
const Combat = preload("res://scripts/combat_systems.gd")
const Cast = preload("res://scripts/cast.gd")
const Fighter = preload("res://scripts/fighter.gd")
const Small = preload("res://scripts/small_things.gd")

# --- Owned district ------------------------------------------------------
const MEADOW_MIN_X := -22.0
const MEADOW_MAX_X := 22.0
const MEADOW_MIN_Z := -76.0
const MEADOW_MAX_Z := -32.0
const SOUTH_WALL_Z := -32.0
const GATE_HALF := 4.0              # open south passage, x ±4 at z -32
const ARENA_CENTER := Vector3(0.0, 0.0, -48.0)
const SITE := Vector3(0.0, 0.0, -66.0)   # left clear for isle_story's cliff stone
const MEMORIAL := Vector3(0.0, 0.0, -72.0)  # decorative broken blade, clear of SITE

# --- Champion ------------------------------------------------------------
const BOSS_ID := "isle_last_witness"
const BOSS_NAME := "THE LAST WITNESS"
const BOSS_HOME := Vector3(0.0, 0.0, -50.0)   # clear of the cliff stone
const SENTINEL_HP := 99999           # hp meta is decorative; the yield never dies
const MAX_STANCE := 3                # three parries to break her
const ENGAGE_DIST := 2.6             # ideal melee range
const OFFER_RANGE := 2.7             # reach to offer the two halves
const GUST_THRESHOLD := 0.65         # st.gust >= this is a gale

# --- Attack tuning -------------------------------------------------------
const SWEEP_WINDUP := 0.55
const SWEEP_REACH := 3.4
const SWEEP_DAMAGE := 20
const SWEEP_RECOVER := 1.1
const THRUST_WINDUP := 0.45
const THRUST_REACH := 3.2
const THRUST_DAMAGE := 16
const THRUST_RECOVER := 1.0
const OVERHEAD_WINDUP := 0.5
const OVERHEAD_HOLD := 0.7
const OVERHEAD_REACH := 2.8
const OVERHEAD_DAMAGE := 26
const OVERHEAD_RECOVER := 1.6
const WHIRL_WINDUP := 0.8
const WHIRL_REACH := 3.4
const WHIRL_DAMAGE := 22
const WHIRL_RECOVER := 1.5
const STAGGER_PAUSE := 0.15
const PARRY_STAGGER := 1.8           # >= this stagger is a fresh parry (evaluate_parry)
const YIELD_TIME := 1.2
# A blade lowered on purpose: eyes on the ground, nothing swung, close enough to
# be hit. She answers by lowering hers for as long as he keeps his there.
const LOWER_PITCH := -0.75
const RAISE_PITCH := -0.35
const LOWER_TIME := 1.2
const LOWER_RANGE := 8.0

# Deterministic rotation (indexed by witness_sequence) so the duel reads the
# same every visit and the headless test can drive it precisely.
const PHASE1_ATTACKS := ["sweep", "thrust", "overhead"]
const PHASE2_ATTACKS := ["sweep", "whirlwind", "overhead", "thrust"]

const ASH := Color("a4a09c")
const REED := Color("8fae7a")
const LACQUER := Color("aa3320")
const STEEL := Color("c9d2d8")
const SCARLET := Color("b3271f")
const GALE_TINT := Color("cfe8e6")
const BLOOD_TINT := Color("b04a2a")


# --------------------------------------------------------------------------
# State
# --------------------------------------------------------------------------

static func default_state() -> Dictionary:
	return {
		"witness_stance": MAX_STANCE,
		"witness_phase": 0,
		"witness_active": false,
		"witness_yielded": false,
	}


static func _repair_state(st: Dictionary) -> void:
	for key in default_state():
		if not st.has(key):
			st[key] = default_state()[key]
	if bool(st.get("witness_done", false)):
		st["witness_stance"] = 0
		st["witness_yielded"] = true
	else:
		st["witness_stance"] = clampi(int(st.get("witness_stance", MAX_STANCE)), 0, MAX_STANCE)


# --------------------------------------------------------------------------
# Build
# --------------------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary) -> void:
	_repair_state(st)
	var m: Dictionary = game.mats.duplicate()
	_make_materials(game, m)
	_build_floor(game, root, m)
	_build_perimeter(game, root, m)
	_build_swords(game, root, m)
	_build_banners(game, root, m)
	_build_flowers(game, root, m)
	_spawn_champion(game, root, st, m)


static func _make_materials(game, m: Dictionary) -> void:
	m.ash = game._material(ASH)
	m.ash.metallic = 0.5
	m.ash.roughness = 0.7
	m.ash_dark = game._material(Color("6a665f"))
	m.ash_dark.metallic = 0.55
	m.ash_dark.roughness = 0.8
	m.reed = game._material(REED)
	m.reed_dark = game._material(Color("5c7447"))
	m.lacquer = preload("res://scripts/surfaces.gd").grain(game._material(LACQUER), "timber")
	m.lacquer.metallic = 0.4
	m.lacquer.roughness = 0.6
	m.steel = game._material(STEEL)
	m.steel.metallic = 0.85
	m.steel.roughness = 0.35
	m.iron = game._material(Color("6f7c88"))
	m.iron.metallic = 0.8
	m.iron.roughness = 0.45
	m.skin = game._material(Color("b2967e"))
	m.grass = game._material(Color("55704a"))
	m.sand = ShaderMaterial.new()
	m.sand.shader = preload("res://shaders/isle_sand.gdshader")
	m.sand.set_shader_parameter("low", Color("4a4c30"))
	m.sand.set_shader_parameter("high", Color("948a60"))
	m.scarlet = game._material(SCARLET)
	m.warn = game._material(Color(1.0, 0.36, 0.12, 0.55), true)
	m.warn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.slamwarn = game._material(Color(1.0, 0.5, 0.16, 0.6), true)
	m.slamwarn.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


static func _build_floor(game, root: Node3D, m: Dictionary) -> void:
	# Owned meadow at y0 under the whole district; the ocean face is the north edge.
	L.slab(root, "witness_meadow", Rect2(MEADOW_MIN_X, MEADOW_MIN_Z, MEADOW_MAX_X - MEADOW_MIN_X, MEADOW_MAX_Z - MEADOW_MIN_Z), 0.0, m.sand)
	# A worn fighting circle of stone, like the north ring she has kept.
	var rim := _ring(root, ARENA_CENTER + Vector3.UP * 0.03, 12.0, m.ash_dark, 0.3)
	rim.scale = Vector3(1.0, 0.1, 1.0)
	for i in 30:
		var a := TAU * float(i) / 30.0
		if i % 4 == 0:
			continue
		var p := ARENA_CENTER + Vector3(cos(a), 0.0, sin(a)) * 10.6
		L.box(root, "witness_ring", p + Vector3.UP * 0.02, Vector3(0.46, 0.04, 0.3), m.ash, false).rotation.y = -a
	game._light(ARENA_CENTER + Vector3(0.0, 8.0, 0.0), Color("ffe9c4"), 0.0, 30.0)


static func _build_perimeter(game, root: Node3D, m: Dictionary) -> void:
	# Windswept perimeter walls. East and west full height; a low, broken ocean
	# parapet to the north; the south wall split around the one open passage.
	var wall_h := 4.6
	var th := 0.6
	for side in [-1, 1]:
		L.box(root, "witness_wall_ew", Vector3(side * (MEADOW_MAX_X - th * .5), wall_h * .5, (MEADOW_MIN_Z + MEADOW_MAX_Z) * .5), Vector3(th, wall_h, MEADOW_MAX_Z - MEADOW_MIN_Z), m.dark, true)
	# Keep the sea visible through the gaps without leaving the cliff edge open.
	L.box(root, "witness_sea_wall", Vector3(0, .72, MEADOW_MIN_Z + .3), Vector3(2 * MEADOW_MAX_X, 1.44, th), m.basalt)
	for i in 7:
		L.box(root, "witness_parapet", Vector3(-18.0 + float(i) * 6.0, 1.82, MEADOW_MIN_Z + 0.3), Vector3(3.2, .76, th), m.stone, true)
	# South wall split around x ±4.
	var south_span := (MEADOW_MAX_X - GATE_HALF) * 0.5
	for side in [-1, 1]:
		var cx: float = float(side) * (GATE_HALF + south_span)
		L.box(root, "witness_wall_s", Vector3(cx, wall_h * 0.5, SOUTH_WALL_Z - th * .5), Vector3(south_span * 2.0, wall_h, th), m.dark, true)
	for side in [-1, 1]:
		L.box(root, "witness_gate_post", Vector3(side * (GATE_HALF + 0.3), 1.5, SOUTH_WALL_Z), Vector3(0.7, 3.0, 0.9), m.stone, true)


static func _build_swords(game, root: Node3D, m: Dictionary) -> void:
	# The ocean-facing field of swords: the blades of challengers who came to
	# join the halves, planted point-down so only hilts and guards remain.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1837
	for i in 26:
		var p := Vector3(rng.randf_range(-20.0, 20.0), 0.0, rng.randf_range(-74.5, -34.0))
		if p.distance_to(SITE) < 4.4 or p.distance_to(BOSS_HOME) < 3.0 or p.distance_to(ARENA_CENTER) < 4.5:
			continue
		_planted_sword(root, p, m, rng)
	# One broken half-blade at the memorial wind-stone, north of the ring.
	_memorial_blade(root, MEMORIAL, m)


static func _planted_sword(parent: Node3D, p: Vector3, m: Dictionary, rng: RandomNumberGenerator) -> void:
	var s := Node3D.new()
	s.name = "witness_field_sword"
	parent.add_child(s)
	s.position = p
	s.rotation = Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.0, TAU), rng.randf_range(-0.12, 0.12))
	L.cylinder(s, "grip", Vector3(0.0, 0.63, 0.0), 0.042, 0.64, m.dark, false)
	L.cylinder(s, "guard", Vector3(0.0, 0.29, 0.0), 0.13, 0.03, m.iron, false, 14)
	L.box(s, "blade_stub", Vector3(0.0, 0.14, 0.0), Vector3(0.09, 0.32, 0.018), m.steel, false)
	L.cylinder(s, "collar", Vector3(0.0, 0.33, 0.0), 0.056, 0.06, m.brass, false)
	L.cylinder(s, "pommel", Vector3(0.0, 0.96, 0.0), 0.057, 0.05, m.iron, false)


static func _memorial_blade(parent: Node3D, p: Vector3, m: Dictionary) -> void:
	# A wind-stone with a broken half-blade laid across it.
	var mem := Node3D.new()
	mem.name = "witness_memorial"
	parent.add_child(mem)
	mem.position = p
	L.box(mem, "stone", Vector3(0.0, 0.34, 0.0), Vector3(1.3, 0.68, 0.9), m.stone, false)
	L.box(mem, "half_blade", Vector3(0.0, 0.72, 0.0), Vector3(0.5, 0.03, 0.08), m.steel, false).rotation.z = 0.35
	L.box(mem, "guard", Vector3(-0.22, 0.72, 0.0), Vector3(0.03, 0.06, 0.2), m.brass, false)
	L.cylinder(mem, "grip", Vector3(-0.36, 0.72, 0.0), 0.04, 0.34, m.timber, false).rotation.z = PI * 0.5


## Tall war flags: a painted wheel over three bars, a torn hem, and wind in the cloth.
const BANNER_SHADER := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform vec4 cloth : source_color;
uniform vec4 mark : source_color;
varying vec2 at;
void vertex() {
	at = UV;
	float free = UV.y * UV.y;
	float gust = TIME * 2.6 + MODEL_MATRIX[3].x * 1.7 + MODEL_MATRIX[3].z;
	VERTEX.z += (sin(gust - UV.y * 6.0) * 0.16 + sin(gust * 1.7 + UV.x * 5.0) * 0.05) * free;
	VERTEX.x += sin(gust * 0.6) * 0.10 * free;
	NORMAL = normalize(NORMAL + vec3(0.0, cos(gust - UV.y * 6.0) * 0.45 * UV.y, 0.0));
}
float grain(vec2 p) { return fract(sin(dot(floor(p), vec2(12.99, 78.23))) * 43758.55); }
void fragment() {
	float hem = 0.93 + 0.05 * sin(at.x * 19.0) * sin(at.x * 7.0 + 1.0) - 0.05 * step(0.62, fract(at.x * 3.3));
	if (at.y > hem) discard;
	vec2 p = (at - vec2(0.5, 0.24)) * vec2(1.12, 2.8);
	float r = length(p);
	float turn = abs(fract(atan(p.y, p.x) / 6.28318 * 6.0) - 0.5);
	float ink = step(0.27, r) * step(r, 0.34) + step(r, 0.27) * step(0.36, turn) + step(r, 0.08);
	for (int i = 0; i < 3; i++) {
		float y = 0.50 + float(i) * 0.085;
		ink += step(abs(at.y - y), 0.022) * step(abs(at.x - 0.5), 0.27);
	}
	ink = clamp(ink, 0.0, 1.0) * (0.72 + 0.28 * grain(at * vec2(60.0, 150.0)));
	vec3 c = mix(cloth.rgb, mark.rgb, ink);
	c *= 0.86 + 0.14 * grain(at * vec2(110.0, 270.0));
	c *= mix(1.0, 0.62, smoothstep(0.55, 1.0, at.y));
	ALBEDO = c;
	ROUGHNESS = 0.95;
	BACKLIGHT = c * 0.35;
}
"""


static func _build_banners(game, root: Node3D, m: Dictionary) -> void:
	# Tattered challenger banners around the ring, snapping in the wind.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1838
	var spots: Array[Vector3] = [
		Vector3(-16.0, 0.0, -40.0), Vector3(16.0, 0.0, -40.0),
		Vector3(-19.0, 0.0, -58.0), Vector3(19.0, 0.0, -58.0),
		Vector3(-8.0, 0.0, -73.0), Vector3(8.0, 0.0, -73.0),
		Vector3(-21.0, 0.0, -48.0), Vector3(21.0, 0.0, -48.0),
	]
	var weave := PlaneMesh.new()
	weave.orientation = PlaneMesh.FACE_Z
	weave.size = Vector2(1.12, 2.8)
	weave.subdivide_width = 6
	weave.subdivide_depth = 14
	var shader := Shader.new()
	shader.code = BANNER_SHADER
	var dyes: Array[ShaderMaterial] = []
	for dye: Array in [[Color("7d1d1a"), Color("e6d6b4")], [Color("d8ccae"), Color("7d1d1a")]]:
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("cloth", dye[0])
		mat.set_shader_parameter("mark", dye[1])
		dyes.append(mat)
	for p in spots:
		var b := Node3D.new()
		b.name = "witness_banner"
		root.add_child(b)
		b.position = p
		L.cylinder(b, "pole", Vector3(0.0, 2.2, 0.0), 0.07, 4.4, m.iron, true, 6)
		var cloth := MeshInstance3D.new()
		cloth.name = "cloth"
		cloth.mesh = weave
		cloth.material_override = dyes[0 if rng.randf() < 0.5 else 1]
		var arm := Node3D.new()
		b.add_child(arm)
		arm.position.y = 4.25
		arm.rotation.y = rng.randf_range(-0.3, 0.3)
		arm.rotation.z = rng.randf_range(-0.06, 0.06)
		L.cylinder(arm, "yard", Vector3(0.6, 0.0, 0.0), 0.035, 1.36, m.timber, false, 6).rotation.z = PI * 0.5
		arm.add_child(cloth)
		cloth.position = Vector3(0.64, -1.42, 0.0)


static func _build_flowers(game, root: Node3D, m: Dictionary) -> void:
	# Scarlet wildflowers bowing in the sea wind.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1839
	var petals: Array[Transform3D] = []
	var stems: Array[Transform3D] = []
	for i in 160:
		var p := Vector3(rng.randf_range(-21.0, 21.0), 0.0, rng.randf_range(-75.0, -33.0))
		if p.distance_to(SITE) < 3.6 or p.distance_to(BOSS_HOME) < 2.4 or p.distance_to(ARENA_CENTER) < 4.0:
			continue
		var lean := Basis(Vector3.FORWARD, rng.randf_range(-0.5, 0.5)) * Basis(Vector3.RIGHT, rng.randf_range(-0.3, 0.3))
		var h := rng.randf_range(0.22, 0.5)
		stems.append(Transform3D(lean.scaled_local(Vector3(0.02, h, 0.02)), p + Vector3.UP * h * 0.5))
		petals.append(Transform3D(lean.rotated(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3.ONE * rng.randf_range(0.13, 0.19)), p + lean.y * h * 0.5 + Vector3.UP * h * 0.5))
	_batch(root, stems, m.grass, "witness_flower_stems")
	var red := StandardMaterial3D.new()
	red.vertex_color_use_as_albedo = true
	red.vertex_color_is_srgb = true
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	red.roughness = 0.8
	_batch(root, petals, red, "witness_flower_petals", _blossom())


## Five cupped petals round a dark eye.
static func _blossom() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deep := Color("5c0d0a")
	var lit := Color("d8301c")
	for i in 5:
		var a := TAU * i / 5.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-sin(a), 0.0, cos(a))
		var foot := Vector3.ZERO
		var left := out * 0.55 + side * 0.42 + Vector3.UP * 0.30
		var right := out * 0.55 - side * 0.42 + Vector3.UP * 0.30
		var tip := out * 0.98 + Vector3.UP * 0.46
		for v: Array in [[foot, deep], [left, lit], [right, lit], [left, lit], [tip, lit.lightened(.18)], [right, lit]]:
			st.set_color(v[1])
			st.add_vertex(v[0])
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		for v: Vector3 in [Vector3(0, .26, 0), Vector3(cos(b) * .17, .12, sin(b) * .17), Vector3(cos(a) * .17, .12, sin(a) * .17)]:
			st.set_color(Color("1c0f08"))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _batch(root: Node3D, poses: Array[Transform3D], mat: Material, title: String, shape: Mesh = null) -> void:
	if poses.is_empty():
		return
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = shape if shape else BoxMesh.new()
	batch.instance_count = poses.size()
	for i in poses.size():
		batch.set_instance_transform(i, poses[i])
	var node := MultiMeshInstance3D.new()
	node.name = title
	node.multimesh = batch
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


# --------------------------------------------------------------------------
# Champion spawn + custom rig
# --------------------------------------------------------------------------

static func _spawn_champion(game, root: Node3D, st: Dictionary, m: Dictionary) -> void:
	if bool(st.get("witness_done", false)):
		return
	# isle_witness is a purpose-made kind: no stock death handlers, no flask
	# drops, no boss HUD. Dormancy + the pinned sentinel hp keep her alive.
	game._enemy(BOSS_HOME, true, BOSS_ID, false, "isle_witness")
	var boss: CharacterBody3D = null
	for e in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")) == BOSS_ID:
			boss = e
			break
	if not is_instance_valid(boss):
		return
	root.set_meta("isle_witness_boss", boss)
	boss.set_meta("display_name", BOSS_NAME)
	boss.set_meta("max_hp", SENTINEL_HP)
	boss.set_meta("hp", SENTINEL_HP)
	boss.set_meta("dormant", true)           # suppress stock AI now and always
	boss.set_meta("home_pos", BOSS_HOME)
	boss.set_meta("witness_state", "awaken" if bool(st.get("witness_active", false)) else "dormant")
	boss.set_meta("witness_timer", 0.0)
	boss.set_meta("witness_attack", "")
	boss.set_meta("witness_sequence", 0)
	boss.set_meta("witness_phase", int(st.get("witness_phase", 0)))
	boss.set_meta("witness_prev_stagger", 0.0)
	boss.set_meta("witness_yield_timer", YIELD_TIME)
	boss.rotation.y = PI

	_resize_collider(boss)

	# Swap the stock sprite rig for the original champion.
	var old_rig: Node3D = boss.get_meta("rig")
	if is_instance_valid(old_rig):
		old_rig.queue_free()
	var rig := _build_witness_rig(m)
	boss.add_child(rig)
	boss.set_meta("rig", rig)
	boss.set_meta("sword_pivot", rig.get_meta("sword_pivot"))
	boss.set_meta("witness_warn", _ring(boss, Vector3.UP * 0.06, 2.3, m.warn, 0.09))
	var slam := _ring(boss, Vector3.ZERO, OVERHEAD_REACH, m.slamwarn, 0.1)
	slam.top_level = true
	slam.visible = false
	boss.set_meta("witness_slam", slam)
	boss.set_meta("witness_slam_pos", BOSS_HOME)

	var warning: Node3D = boss.get_meta("warning")
	if is_instance_valid(warning):
		warning.visible = false

	_set_combat_active(game, boss, false)


static func _resize_collider(boss: CharacterBody3D) -> void:
	for child in boss.get_children():
		if child is CollisionShape3D and child.shape is CapsuleShape3D:
			var capsule: CapsuleShape3D = child.shape
			capsule.radius = 0.62
			capsule.height = 2.3
			child.position.y = 1.15
			break


static func _build_witness_rig(m: Dictionary) -> Node3D:
	if Cast.has("witness_guard"):
		return Fighter.make("witness_rig", 3.5, [["witness_guard", Vector2(.2, .42)], ["witness_rest", Vector2(.24, .6)]], _build_katana(m))
	var rig := Node3D.new()
	rig.name = "witness_rig"
	var body := Node3D.new()
	body.name = "body_pivot"
	rig.add_child(body)

	# Greaves and sandals.
	for side in [-1, 1]:
		L.box(body, "greave", Vector3(side * 0.36, 0.62, 0.0), Vector3(0.44, 1.25, 0.46), m.ash_dark, false)
		L.box(body, "sandal", Vector3(side * 0.36, 0.1, 0.05), Vector3(0.5, 0.18, 0.66), m.reed_dark, false)
		L.cylinder(body, "knee", Vector3(side * 0.36, 0.9, 0.0), 0.3, 0.16, m.iron, false, 8)
	# Lamellar skirt (overlapping ash plates), tied with a reed cord.
	for i in 3:
		var y := 1.3 + 0.16 * i
		L.cone(body, "lamellar", Vector3(0.0, y, 0.0), 0.72 - 0.07 * i, 0.62 - 0.07 * i, 0.16, m.ash, 10).scale.z = 0.66
	L.cylinder(body, "waist_cord", Vector3(0.0, 1.3, 0.0), 0.66, 0.1, m.reed, false, 10)
	# Torso: chest plate, side ties, a lacquered gorget and shoulder guards.
	L.box(body, "torso", Vector3(0.0, 2.05, 0.0), Vector3(1.32, 1.28, 0.72), m.ash, false)
	L.cone(body, "breastplate", Vector3(0.0, 2.18, -0.05), 0.6, 0.85, 1.0, m.ash_dark, 10).scale.z = 0.72
	L.box(body, "breast_lacquer", Vector3(0.0, 2.05, -0.44), Vector3(0.3, 0.86, 0.04), m.lacquer, false)
	for side in [-1, 1]:
		L.box(body, "sode", Vector3(side * 1.04, 2.42, 0.0), Vector3(0.46, 0.82, 0.66), m.ash_dark, false).rotation.z = side * 0.12
		L.box(body, "sode_trim", Vector3(side * 1.1, 2.42, 0.0), Vector3(0.14, 0.7, 0.6), m.reed, false)
	# Gorget and throat.
	L.cylinder(body, "neck", Vector3(0.0, 2.85, 0.0), 0.26, 0.4, m.skin, false, 10)
	L.cone(body, "gorget", Vector3(0.0, 2.7, 0.0), 0.52, 0.34, 0.32, m.iron, 10)
	_ring(body, Vector3(0.0, 2.72, 0.0), 0.4, m.lacquer, 0.045)

	# Arms.
	var arm_l := Node3D.new()
	arm_l.name = "arm_l"
	body.add_child(arm_l)
	arm_l.position = Vector3(-0.82, 2.3, 0.0)
	L.box(arm_l, "upper_arm", Vector3(0.0, -0.34, 0.0), Vector3(0.4, 0.72, 0.4), m.ash, false)
	L.box(arm_l, "gauntlet", Vector3(0.0, -0.86, 0.03), Vector3(0.34, 0.34, 0.34), m.iron, false)

	# Head and the conical reed hat.
	var head := Node3D.new()
	head.name = "head_node"
	body.add_child(head)
	head.position = Vector3(0.0, 3.1, 0.0)
	L.cylinder(head, "face", Vector3(0.0, 0.0, 0.02), 0.26, 0.4, m.skin, false, 10)
	L.box(head, "hair_band", Vector3(0.0, 0.17, -0.02), Vector3(0.52, 0.1, 0.5), m.dark, false)
	_build_kasa(head, m)

	# Sword arm with a pivot for stance and attack animation.
	var sword_pivot := Node3D.new()
	sword_pivot.name = "sword_pivot"
	body.add_child(sword_pivot)
	sword_pivot.position = Vector3(0.82, 2.3, 0.05)
	L.box(sword_pivot, "upper_arm", Vector3(0.0, -0.34, 0.0), Vector3(0.4, 0.72, 0.4), m.ash, false)
	L.box(sword_pivot, "gauntlet", Vector3(0.0, -0.86, 0.03), Vector3(0.34, 0.34, 0.34), m.iron, false)
	sword_pivot.add_child(_build_katana(m))

	rig.set_meta("body_pivot", body)
	rig.set_meta("sword_pivot", sword_pivot)
	return rig


static func _build_kasa(head: Node3D, m: Dictionary) -> void:
	# A conical reed hat: wide woven brim over a small lacquered crown.
	var hat := Node3D.new()
	hat.name = "kasa"
	head.add_child(hat)
	hat.position = Vector3(0.0, 0.22, 0.0)
	L.cone(hat, "brim", Vector3(0.0, -0.05, 0.0), 0.9, 0.34, 0.34, m.reed, 10)
	L.cone(hat, "crown", Vector3(0.0, 0.18, 0.0), 0.32, 0.24, 0.3, m.lacquer, 8)
	L.cone(hat, "band", Vector3(0.0, 0.04, 0.0), 0.56, 0.5, 0.09, m.reed_dark, 10)


static func _build_katana(m: Dictionary) -> Node3D:
	var sword := Node3D.new()
	sword.name = "witness_katana"
	# Cord crossed over the grip, an iron cap, a round guard and one curved edge.
	L.cylinder(sword, "grip", Vector3(0.0, 0.02, 0.0), 0.052, 0.62, m.dark, false, 10)
	for i in 7:
		L.cylinder(sword, "cord", Vector3(0.0, -0.22 + 0.085 * i, 0.0), 0.06, 0.03, m.lacquer, false, 10).rotation.z = 0.3 if i % 2 else -0.3
	L.cylinder(sword, "cap", Vector3(0.0, -0.31, 0.0), 0.062, 0.05, m.iron, false, 10)
	L.cylinder(sword, "crossguard", Vector3(0.0, 0.345, 0.0), 0.17, 0.035, m.iron, false, 18)
	L.cylinder(sword, "collar", Vector3(0.0, 0.39, 0.0), 0.062, 0.07, m.lacquer, false, 10)
	Small.blade(sword, "blade", Vector3(0.0, 0.38, 0.0), 2.3, 0.15, m.steel, -0.24, 0.12)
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


static func _boss(game) -> CharacterBody3D:
	if not is_instance_valid(game.level_root) or not game.level_root.has_meta("isle_witness_boss"):
		return null
	var ref: Variant = game.level_root.get_meta("isle_witness_boss")
	return ref if is_instance_valid(ref) else null


# --------------------------------------------------------------------------
# Combat-active / dormant management
# --------------------------------------------------------------------------

# Only active (damageable, targetable) while the player is inside the meadow.
# Outside it she is removed so melee, bolts and AoE all no-op on her, and her
# stock AI stays suppressed via dormant=true.
static func _set_combat_active(game, boss: CharacterBody3D, active: bool) -> void:
	if not is_instance_valid(boss):
		return
	boss.set_meta("dormant", true)
	if active:
		boss.collision_layer = Combat.LAYER_ENEMY
		boss.collision_mask = Combat.LAYER_WORLD | Combat.LAYER_ENEMY | Combat.LAYER_PUSHABLE | Combat.LAYER_PLAYER
		if not game.enemies.has(boss):
			game.enemies.append(boss)
	else:
		boss.velocity = Vector3.ZERO
		boss.collision_layer = 0
		boss.collision_mask = 0
		if game.enemies.has(boss):
			game.enemies.erase(boss)


# --------------------------------------------------------------------------
# Step
# --------------------------------------------------------------------------

static func step(game, st: Dictionary, delta: float) -> void:
	if delta <= 0.0:
		return
	var boss: CharacterBody3D = _boss(game)

	if bool(st.get("witness_done", false)):
		if is_instance_valid(boss) and not boss.is_queued_for_deletion():
			_run_yield(game, boss, delta)
		return
	if not is_instance_valid(boss) or boss.is_queued_for_deletion():
		return

	_detect_stance_break(game, st, boss)
	if bool(st.get("witness_done", false)):
		return

	var inside := bool(st.get("village_done", false)) and bool(st.get("forge_done", false)) and _player_inside_meadow(game.player.global_position)
	if inside:
		if not game.enemies.has(boss):
			_set_combat_active(game, boss, true)
			if not bool(st.get("witness_active", false)):
				st["witness_active"] = true
				_awaken(game, boss, st)
		_run_ai(game, boss, st, delta)
	else:
		if game.enemies.has(boss):
			_set_combat_active(game, boss, false)
		_run_dormant(game, boss, st, delta)


static func _player_inside_meadow(p: Vector3) -> bool:
	return absf(p.x) <= MEADOW_MAX_X - 0.5 and p.z <= SOUTH_WALL_Z - 0.5 and p.z >= MEADOW_MIN_Z + 0.5


# A parry (evaluate_parry) staggers her to exactly PARRY_STAGGER; detect that
# edge once and break one stance level. Damage knockback only reaches 0.3, so
# the 1.8 threshold is unambiguous.
static func _detect_stance_break(game, st: Dictionary, boss: CharacterBody3D) -> void:
	var prev := float(boss.get_meta("witness_prev_stagger", 0.0))
	var cur := float(boss.get_meta("stagger", 0.0))
	boss.set_meta("witness_prev_stagger", cur)
	if cur >= PARRY_STAGGER and prev < PARRY_STAGGER:
		_break_stance(game, st, boss)


static func _break_stance(game, st: Dictionary, boss: CharacterBody3D) -> void:
	var stance := clampi(int(st.get("witness_stance", MAX_STANCE)) - 1, 0, MAX_STANCE)
	st["witness_stance"] = stance
	if stance >= 2:
		game._message("HER STANCE BREAKS  •  %d LEFT" % stance, 2.0)
		if game.has_method("_sound_at"):
			game._sound_at("parry", boss.global_position + Vector3.UP, 1.1)
	elif stance == 1:
		game._message("HER STANCE WAVERS  •  ONE LEFT", 2.2)
		_phase_two(game, boss, st)
	else:
		_yield(game, st, boss, false)


static func _phase_two(game, boss: CharacterBody3D, st: Dictionary) -> void:
	st["witness_phase"] = 1
	boss.set_meta("witness_phase", 1)
	boss.set_meta("witness_sequence", 0)
	if is_instance_valid(game.narrative):
		game.narrative.show_style_banner("PHASE II — SHE SETS HER FEET", GALE_TINT)
	if game.has_method("_sound_at"):
		game._sound_at("bell", boss.global_position, 0.8)


static func _yield(game, st: Dictionary, boss: CharacterBody3D, peaceful: bool) -> void:
	if bool(st.get("witness_done", false)):
		return
	st["witness_done"] = true
	boss.collision_layer = 0
	boss.collision_mask = Combat.LAYER_WORLD
	st["witness_yielded"] = true
	st["witness_stance"] = 0
	boss.set_meta("witness_state", "yield")
	boss.set_meta("witness_yield_timer", YIELD_TIME)
	if is_instance_valid(game.narrative):
		game.narrative.show_style_banner("THE LAST WITNESS YIELDS", GALE_TINT)
	if game.has_method("_sound_at"):
		game._sound_at("iron_release", boss.global_position + Vector3.UP, 0.8)
	if game.has_method("_message"):
		game._message("SHE YIELDS  •  THE CLIFF STONE WAITS", 3.0)


static func _awaken(game, boss: CharacterBody3D, st: Dictionary) -> void:
	boss.set_meta("witness_state", "awaken")
	boss.set_meta("witness_timer", 1.0)
	if is_instance_valid(game.narrative):
		game.narrative.show_style_banner(BOSS_NAME, GALE_TINT)
	if game.has_method("_message"):
		game._message("PARRY HER STRIKES [X]  •  OR OFFER THE HALVES [E]", 4.0)
	if game.has_method("_sound_at"):
		game._sound_at("iron_release", boss.global_position, 0.7)


static func _run_yield(game, boss: CharacterBody3D, delta: float) -> void:
	boss.set_meta("witness_state", "yield")
	_telegraphs(boss, false, Vector3.ZERO)
	_move_boss(boss, Vector3.ZERO, delta, 14.0)
	_pose_yield(boss, delta)
	var t := float(boss.get_meta("witness_yield_timer", 0.0)) - delta
	boss.set_meta("witness_yield_timer", t)
	if t <= 0.0:
		if game.enemies.has(boss):
			game.enemies.erase(boss)
		if game.bosses.has(boss):
			game.bosses.erase(boss)
		boss.queue_free()
		if game.level_root.has_meta("isle_witness_boss"):
			game.level_root.remove_meta("isle_witness_boss")


static func _run_dormant(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	boss.set_meta("witness_state", "dormant")
	boss.set_meta("witness_timer", 0.0)
	boss.set_meta("witness_attack", "")
	boss.set_meta("witness_sequence", 0)
	boss.set_meta("stagger", 0.0)
	_telegraphs(boss, false, Vector3.ZERO)
	_pose_rest(boss, delta)
	var home: Vector3 = boss.get_meta("home_pos", BOSS_HOME)
	var flat := Vector3(boss.global_position.x - home.x, 0.0, boss.global_position.z - home.z)
	if flat.length() > 0.4:
		var back := flat.normalized() * minf(flat.length(), 6.0 * delta)
		boss.global_position = Vector3(boss.global_position.x - back.x, home.y, boss.global_position.z - back.z)
		boss.rotation.y = lerp_angle(boss.rotation.y, PI, minf(1.0, delta * 4.0))
	else:
		boss.global_position = Vector3(home.x, home.y, home.z)


# --------------------------------------------------------------------------
# Champion AI state machine
# --------------------------------------------------------------------------

static func _run_ai(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	if not is_instance_valid(player) or game.hp <= 0:
		return

	_tick_meta(boss, "stagger", delta)
	_tick_meta(boss, "interrupt_recovery", delta)
	_tick_meta(boss, "hit_flash", delta * 6.0)

	var elemental = boss.get_meta("elemental") if boss.has_meta("elemental") else null
	var frozen := false
	if is_instance_valid(elemental):
		if elemental.tick(delta).burn_tick:
			game._damage_enemy(boss, int(10.0 * game.damage_mult), false)
			if not is_instance_valid(boss) or not game.enemies.has(boss):
				return
		frozen = elemental.is_solid_frozen()

	if frozen:
		boss.set_meta("witness_state", "frozen")
		boss.set_meta("witness_attack", "")
		_telegraphs(boss, false, Vector3.ZERO)
		_move_boss(boss, Vector3.ZERO, delta, 14.0)
		_pose_rest(boss, delta)
		return

	if float(boss.get_meta("stagger", 0.0)) >= STAGGER_PAUSE:
		boss.set_meta("witness_state", "stagger")
		boss.set_meta("witness_attack", "")
		_telegraphs(boss, false, Vector3.ZERO)
		_move_boss(boss, Vector3.ZERO, delta, 14.0)
		_pose_rest(boss, delta)
		return

	if _regard(game, boss, delta):
		return

	var state := str(boss.get_meta("witness_state", "idle"))
	var timer := maxf(0.0, float(boss.get_meta("witness_timer", 0.0)) - delta)
	boss.set_meta("witness_timer", timer)

	match state:
		"awaken":
			_pose_awaken(boss, delta)
			_move_boss(boss, Vector3.ZERO, delta, 14.0)
			if timer <= 0.0:
				boss.set_meta("witness_state", "idle")
				boss.set_meta("witness_timer", 0.6)
		"idle":
			_idle(game, boss, st, delta)
		"windup":
			_windup(game, boss, st, delta)
		"hold":
			_hold(game, boss, st, delta)
		"recover":
			_recover(game, boss, st, delta)
		"stagger", "frozen":
			boss.set_meta("witness_state", "idle")
			boss.set_meta("witness_timer", 0.0)
		_:
			boss.set_meta("witness_state", "idle")


## True while she is standing with her own blade down because he lowered his.
## Only from idle: a strike already coming still comes.
static func _regard(game, boss: CharacterBody3D, delta: float) -> bool:
	var state := str(boss.get_meta("witness_state", "idle"))
	var swinging: bool = game.swing_time > 0.0
	if state == "regard":
		if swinging or game.pitch > RAISE_PITCH or _flat_dist(boss.global_position, game.player.global_position) > LOWER_RANGE + 2.0:
			boss.set_meta("witness_state", "idle")
			boss.set_meta("witness_timer", 0.8)
			boss.set_meta("witness_lowered", 0.0)
			Fighter.change(boss, 0)
			return false
		_telegraphs(boss, false, Vector3.ZERO)
		_face_toward(boss, game.player.global_position, delta)
		_move_boss(boss, Vector3.ZERO, delta, 14.0)
		Fighter.change(boss, 1)
		_sword_to(boss, Vector3(-2.3, 0.0, 0.3), delta * 0.4)
		return true
	var held := 0.0
	if state == "idle" and not swinging and game.pitch < LOWER_PITCH and _flat_dist(boss.global_position, game.player.global_position) < LOWER_RANGE:
		held = float(boss.get_meta("witness_lowered", 0.0)) + delta
	elif state in ["windup", "hold", "recover"] and not swinging and game.pitch < LOWER_PITCH:
		held = float(boss.get_meta("witness_lowered", 0.0))
	boss.set_meta("witness_lowered", held)
	if held < LOWER_TIME:
		return false
	boss.set_meta("witness_state", "regard")
	boss.set_meta("witness_attack", "")
	game._message("SHE LOWERS HERS", 2.6)
	if is_instance_valid(game.narrative) and not bool(boss.get_meta("witness_spoke", false)):
		boss.set_meta("witness_spoke", true)
		game.narrative.say(BOSS_NAME, "You're looking at the ground. The others watched my hands. ...Come here, then. Bring them.", 4.6, ASH)
	return true


static func _idle(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	var dist := _flat_dist(boss.global_position, player.global_position)
	_face_toward(boss, player.global_position, delta)
	_telegraphs(boss, false, Vector3.ZERO)

	var toward := _flat_dir(boss.global_position, player.global_position)
	var desired := Vector3.ZERO
	if dist > ENGAGE_DIST:
		desired = toward * 3.2
	_move_boss(boss, desired, delta, 10.0)
	_pose_rest(boss, delta)

	var phase := int(boss.get_meta("witness_phase", 0))
	var attacks: Array = PHASE2_ATTACKS if phase >= 1 else PHASE1_ATTACKS
	var attack := str(attacks[int(boss.get_meta("witness_sequence", 0)) % attacks.size()])
	if dist > 7.0:
		attack = "thrust"   # close ground rather than whiffing
	# Read the wind: a gale turns a sweep into the committed whirlwind.
	if float(st.get("gust", 0.0)) >= GUST_THRESHOLD and attack == "sweep":
		attack = "whirlwind"
	if float(boss.get_meta("witness_timer", 0.0)) <= 0.0:
		boss.set_meta("witness_sequence", int(boss.get_meta("witness_sequence", 0)) + 1)
		_begin_attack(boss, attack, toward, float(st.get("gust", 0.0)))


static func _begin_attack(boss: CharacterBody3D, attack: String, toward: Vector3, gust: float) -> void:
	boss.set_meta("witness_state", "windup")
	boss.set_meta("witness_attack", attack)
	var gale := gust >= GUST_THRESHOLD
	match attack:
		"overhead":
			boss.set_meta("witness_timer", OVERHEAD_WINDUP * (1.3 if gale else 1.0))
		"thrust":
			boss.set_meta("witness_timer", THRUST_WINDUP * (1.3 if gale else 1.0))
			boss.set_meta("witness_lunge_dir", toward)
		"whirlwind":
			boss.set_meta("witness_timer", WHIRL_WINDUP)
		_:
			boss.set_meta("witness_timer", SWEEP_WINDUP * (1.3 if gale else 1.0))


static func _windup(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	var attack := str(boss.get_meta("witness_attack", "sweep"))
	_face_toward(boss, player.global_position, delta)
	_move_boss(boss, Vector3.ZERO, delta, 16.0)

	match attack:
		"overhead":
			var toward := _flat_dir(boss.global_position, player.global_position)
			var target := boss.global_position + toward * 2.6
			boss.set_meta("witness_slam_pos", target)
			_telegraphs(boss, true, target)
			_pose_raise(boss, delta)
		"thrust":
			_telegraphs(boss, true, Vector3.ZERO)
			_pose_thrust_windup(boss, delta)
		"whirlwind":
			_telegraphs(boss, true, Vector3.ZERO)
			_pose_wide(boss, delta)
		_:
			_telegraphs(boss, true, Vector3.ZERO)
			_pose_raise(boss, delta)

	if float(boss.get_meta("witness_timer", 0.0)) <= 0.0:
		if attack == "overhead":
			boss.set_meta("witness_state", "hold")
			boss.set_meta("witness_timer", OVERHEAD_HOLD)
		else:
			_release_attack(game, boss, attack)


static func _hold(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	_face_toward(boss, player.global_position, delta)
	_move_boss(boss, Vector3.ZERO, delta, 16.0)
	var target: Vector3 = boss.get_meta("witness_slam_pos", BOSS_HOME)
	_telegraphs(boss, true, target)
	_pose_hold(boss, delta)
	if float(boss.get_meta("witness_timer", 0.0)) <= 0.0:
		_do_overhead(game, boss)


static func _release_attack(game, boss: CharacterBody3D, attack: String) -> void:
	match attack:
		"sweep":
			_do_sweep(game, boss)
		"thrust":
			_do_thrust(game, boss)
		"whirlwind":
			_do_whirlwind(game, boss)
		_:
			_do_sweep(game, boss)


static func _do_sweep(game, boss: CharacterBody3D) -> void:
	_pose_sweep(boss)
	if game.has_method("_sound_at"):
		game._sound_at("axe", boss.global_position + Vector3.UP * 1.8, 0.8)
	var player: CharacterBody3D = game.player
	if _in_front_arc(boss, player.global_position, SWEEP_REACH, 0.1):
		game._hurt(SWEEP_DAMAGE, boss.global_position, BLOOD_TINT, boss)
	boss.set_meta("witness_state", "recover")
	boss.set_meta("witness_timer", SWEEP_RECOVER * _phase_recover(boss))


static func _do_whirlwind(game, boss: CharacterBody3D) -> void:
	_pose_sweep(boss)
	if game.has_method("_sound_at"):
		game._sound_at("axe", boss.global_position + Vector3.UP * 1.6, 1.0)
	if game.has_method("_spell_impact"):
		game._spell_impact(boss.global_position + Vector3.UP * 1.4, GALE_TINT)
	var player: CharacterBody3D = game.player
	if _flat_dist(boss.global_position, player.global_position) <= WHIRL_REACH and absf(player.global_position.y - boss.global_position.y) < 2.4:
		game._hurt(WHIRL_DAMAGE, boss.global_position, GALE_TINT, boss)
	boss.set_meta("witness_state", "recover")
	boss.set_meta("witness_timer", WHIRL_RECOVER * _phase_recover(boss))


static func _do_thrust(game, boss: CharacterBody3D) -> void:
	_pose_thrust(boss)
	if game.has_method("_sound_at"):
		game._sound_at("axe", boss.global_position + Vector3.UP * 1.7, 0.9)
	var player: CharacterBody3D = game.player
	if _in_front_arc(boss, player.global_position, THRUST_REACH, 0.45):
		game._hurt(THRUST_DAMAGE, boss.global_position, BLOOD_TINT, boss)
	boss.set_meta("witness_state", "recover")
	boss.set_meta("witness_timer", THRUST_RECOVER * _phase_recover(boss))


static func _do_overhead(game, boss: CharacterBody3D) -> void:
	var target: Vector3 = boss.get_meta("witness_slam_pos", BOSS_HOME)
	_pose_slam(boss, 1.0)
	if game.has_method("_sound_at"):
		game._sound_at("maul", target, 0.9)
	if game.has_method("_shockwave"):
		game._shockwave(target + Vector3.UP * 0.15, GALE_TINT, 2.9)
	if game.has_method("_spell_impact"):
		game._spell_impact(target + Vector3.UP * 0.15, GALE_TINT)
	var player: CharacterBody3D = game.player
	var flat := Vector3(player.global_position.x - target.x, 0.0, player.global_position.z - target.z)
	if flat.length() <= OVERHEAD_REACH and player.global_position.y < 1.5:
		game._hurt(OVERHEAD_DAMAGE, target, BLOOD_TINT, boss)
	boss.set_meta("witness_state", "recover")
	boss.set_meta("witness_timer", OVERHEAD_RECOVER * _phase_recover(boss))


static func _recover(game, boss: CharacterBody3D, st: Dictionary, delta: float) -> void:
	var player: CharacterBody3D = game.player
	_face_toward(boss, player.global_position, delta)
	_move_boss(boss, Vector3.ZERO, delta, 12.0)
	_pose_rest(boss, delta)
	_telegraphs(boss, false, Vector3.ZERO)
	if float(boss.get_meta("witness_timer", 0.0)) <= 0.0:
		boss.set_meta("witness_state", "idle")
		boss.set_meta("witness_timer", 0.4 if int(boss.get_meta("witness_phase", 0)) >= 1 else 0.6)


static func _phase_recover(boss: CharacterBody3D) -> float:
	return 0.75 if int(boss.get_meta("witness_phase", 0)) >= 1 else 1.0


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
# Telegraphs and poses
# --------------------------------------------------------------------------

static func _telegraphs(boss: CharacterBody3D, on: bool, slam_target: Vector3) -> void:
	var warn: MeshInstance3D = boss.get_meta("witness_warn")
	if is_instance_valid(warn):
		warn.visible = on
		if on:
			# As wide as the coming blow reaches; the overhead has its own ring.
			var reach: float = {"sweep": SWEEP_REACH, "thrust": THRUST_REACH, "whirlwind": WHIRL_REACH}.get(str(boss.get_meta("witness_attack", "")), 1.3)
			(warn.mesh as TorusMesh).inner_radius = reach - 0.09
			(warn.mesh as TorusMesh).outer_radius = reach + 0.09
	var slam: Node3D = boss.get_meta("witness_slam")
	if is_instance_valid(slam):
		if on and not slam_target.is_zero_approx():
			slam.global_position = slam_target + Vector3.UP * 0.05
		slam.visible = on and not slam_target.is_zero_approx()


# The sword goes back or out before a cut; only a thrust points at you first.
static func _pose_rest(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(0.0, 0.0, 0.2), delta)
	_body_lift(boss, 0.0, delta)


static func _pose_awaken(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(-0.3, 0.0, -0.3), delta)
	_body_lift(boss, 0.0, delta)


static func _pose_raise(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(0.6, 0.0, -0.35), delta)
	_body_lift(boss, 0.04, delta)


static func _pose_thrust_windup(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(-1.15, 0.0, 0.1), delta)
	_body_lift(boss, -0.03, delta)


static func _pose_wide(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(0.2, 0.0, -1.2), delta)
	_body_lift(boss, -0.05, delta)


static func _pose_hold(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(1.0, 0.0, -0.2), delta)
	_body_lift(boss, 0.05, delta)


static func _pose_sweep(boss: CharacterBody3D) -> void:
	_sword_to(boss, Vector3(-1.2, 0.0, 1.0), 1.0)
	_body_lift(boss, 0.0, 1.0)


static func _pose_thrust(boss: CharacterBody3D) -> void:
	_sword_to(boss, Vector3(-1.5, 0.0, 0.0), 1.0)
	_body_lift(boss, -0.04, 1.0)


static func _pose_slam(boss: CharacterBody3D, delta: float) -> void:
	_sword_to(boss, Vector3(-1.75, 0.0, 0.1), delta)
	_body_lift(boss, -0.03, delta)


static func _pose_yield(boss: CharacterBody3D, delta: float) -> void:
	Fighter.change(boss, 1)
	_sword_to(boss, Vector3(-2.3, 0.0, 0.3), delta)
	_body_lift(boss, 0.0, delta)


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


# --------------------------------------------------------------------------
# Interaction and guide
# --------------------------------------------------------------------------

static func interact(game, use: bool = false) -> String:
	var st: Dictionary = game._state()
	if bool(st.get("witness_done", false)) or bool(st.get("witness_yielded", false)):
		return ""
	var boss: CharacterBody3D = _boss(game)
	if not is_instance_valid(boss):
		return ""
	if not bool(st.get("witness_active", false)):
		return ""
	if _flat_dist(game.player.global_position, boss.global_position) > OFFER_RANGE:
		return ""
	if use:
		_yield(game, st, boss, true)
	return "[ E ] OFFER THE TWO HALVES"


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("witness_done", false)):
		return {"text": "THE WITNESS YIELDS  •  THE CLIFF STONE", "target": SITE}
	return {"text": "FACE THE LAST WITNESS", "target": BOSS_HOME}
