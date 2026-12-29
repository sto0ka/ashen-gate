extends RefCounted

## Chapter XVI — The Expedition: Eda's palm, the survey sight, and the long way.
##
## "What does a usable road cost?"
## Once the Listening Wall opens and Caelen has spoken with Eda, he can align
## the First Column's brass survey alidade with her palm (hold E). While held,
## a shelter appears on the survey slate, on the automap, and in the east hollow
## beyond the buried towers — while a dark street-plan line advances up her
## wrist. Breaking alignment at any time stops the line where it reached (it
## never retreats and never kills her) and fades the shelter away. Instead,
## Caelen can follow physical landmarks west of the buried towers to an old
## dry-stone lee wall that costs nobody's skin.
##
## Durable state on ch16_expedition (read defensively, added to default_state):
##   palm_line  : float  0.0..1.0  (dark street line from palm to forearm cuff)
##   palm_route : String "" | "palm" | "long"
## One-time plain speech by Eda is deduplicated via game.story_flags so reloads
## never repeat her answer. Runtime nodes live only in level_root metadata.

const Controls = preload("res://scripts/controls.gd")
const Cloth = preload("res://scripts/cloth.gd")
const More := preload("res://scripts/chapters/more_to_say.gd")
const L = preload("res://scripts/level_builder.gd")
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const C = preload("res://scripts/chapters/house_court.gd")

const META_KEY := "expedition_palm"
const GROUP := "expedition_palm"
const SPOKE_FLAG := "expedition_palm_eda_spoke"

const GUIDE_POS := Vector3(2.0, 0.0, -35.0)
const INSTRUMENT := Vector3(5.8, 0.0, -31.0)
const SHELTER_POS := Vector3(20.5, 0.0, -42.0)
const SHELTER_PLATE := Vector3(20.5, 0.0, -43.8)
const CHOICES_WEST := Vector3(-6.0, 0.0, -50.0)
const CHOICES_EAST := Vector3(6.0, 0.0, -50.0)
const CAMP_TABLE := Vector3(4.35, 0.0, 31.3)
const CAMP_EDA := Vector3(3.35, 0.0, 29.8)

# West outer basin landmarks (all clear of towers at x=-12 and west rim x=-29.3).
const LM1 := Vector3(-16.5, 0.0, -28.0)
const LM2 := Vector3(-24.2, 0.0, -36.5)
const LM3 := Vector3(-23.2, 0.0, -46.0)
const LONG_END := Vector3(-21.5, 0.0, -55.0)

const INST_REACH := 2.2
const GUIDE_REACH := 2.4
const CAMP_REACH := 2.15
const LONG_REACH := 2.5
const PLATE_REACH := 2.2
const HOLD_DURATION := 4.0
const FADE_RATE := 1.15

const EDA_COL := Color("ffd4a3")
const AMBER := Color("ffae52")
const TEAL := Color("63ddd1")
const INK := Color("0b0810")
const SKIN := Color("7d5540")   # the basin is bright; a paler skin burns out to white
const CLOTH := Color("e6d2a2")
# Where the painting of Eda (art/cast/src/eda.png) shows her palm, wrist and cuff, in metres.
const Cast := preload("res://scripts/cast.gd")
const PALM := Vector3(0.166, 1.35, 0.08)
const WRIST := Vector3(0.168, 1.312, 0.08)
const CUFF := Vector3(0.174, 1.078, 0.08)


static func default_state() -> Dictionary:
	return {"palm_line": 0.0, "palm_route": ""}


static func normalize(st: Dictionary) -> void:
	var raw_line: Variant = st.get("palm_line", 0.0)
	var line := clampf(float(raw_line) if (raw_line is float or raw_line is int) else 0.0, 0.0, 1.0)
	var route := str(st.get("palm_route", ""))
	if not route in ["", "palm", "long"]:
		route = ""
	if route == "palm":
		line = 1.0
	st["palm_line"] = line
	st["palm_route"] = route


static func runtime(game) -> Dictionary:
	if is_instance_valid(game) and is_instance_valid(game.level_root) and game.level_root.has_meta(META_KEY):
		return game.level_root.get_meta(META_KEY)
	return {}


static func _sight_yaw() -> float:
	var d := SHELTER_POS - INSTRUMENT
	return atan2(-d.x, -d.z)


static func _reduced_motion(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_motion", false))


static func _reduced_effects(game) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get("reduced_effects", false))


# =============================================================================
# Build
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	normalize(st)
	var exp_rt: Dictionary = root.get_meta("expedition")
	var m: Dictionary = exp_rt.m.duplicate()
	m.skin = _mat(SKIN, 0.72)
	m.ink = _mat(INK, 0.35)
	m.coat = _mat(Color("3c343e"), 0.88)
	m.hood = _mat(Color("26202a"), 0.9)
	m.cloth = _mat(CLOTH, 0.82)
	m.slate = _mat(Color("242830"), 0.76)
	m.parchment = _mat(Color("d8c8a4"), 0.86)
	m.ember = game._material(Color("ff8b3d"), true)
	m.amber_glow = game._material(AMBER, true)
	m.teal_glow = game._material(TEAL, true)
	m.chalk = _mat(Color("ebe3cf"), 0.85)
	m.cairn = preload("res://scripts/surfaces.gd").grain(_mat(Color("4c4952"), 0.9), "stone")

	var rt := {
		"m": m,
		"clock": 0.0,
		"holding": false,
		"shelter_vis": 1.0 if str(st.get("palm_route", "")) == "palm" else 0.0,
		"intro_said": false,
		"broke_said": false,
		"tick_step": int(floorf(float(st.get("palm_line", 0.0)) * 4.0)),
		"wrist_segs": [],
		"wrist_branches": [],
		"wrist_tip": null,
		"eda_arm": null,
		"cloths": [],
		"shelter_solids": [],
		"map_shelter_entry": null,
		"map_lee_entry": null,
	}
	root.set_meta(META_KEY, rt)

	_build_eda(exp_rt.scout, m, rt)
	_build_instrument(game, root, m, rt)
	_build_shelter(game, root, m, rt)
	_build_long_route(game, root, m, rt)
	_build_choice_marks(root, m, rt)
	_build_camp_record(game, root, m, rt)
	_register_map_markers(game, rt)
	_sync(game, st, rt)


static func _mat(color: Color, rough := 0.85) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	return mat


static func _build_eda(scout: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Eda's physical figure inside rt.scout (which chapter_16_expedition toggles with notes==3).
	var body := Node3D.new()
	body.name = "eda_body"
	scout.add_child(body)
	rt.eda_body = body
	L.cone(body, "eda_coat", Vector3(0.0, 0.44, 0.0), 0.34, 0.21, 0.88, m.coat, 8)
	L.cylinder(body, "eda_torso", Vector3(0.0, 1.06, 0.0), 0.20, 0.48, m.coat, false, 8)
	L.cylinder(body, "eda_belt", Vector3(0.0, 0.84, 0.0), 0.23, 0.07, m.dark, false, 8)
	L.cylinder(body, "eda_head", Vector3(0.0, 1.44, 0.02), 0.125, 0.24, m.skin, false, 8)
	L.cone(body, "eda_hood", Vector3(0.0, 1.52, -0.02), 0.21, 0.04, 0.40, m.hood, 7)
	for side: float in [-1.0, 1.0]:
		L.box(body, "eda_boot", Vector3(side * 0.13, 0.05, 0.08), Vector3(0.13, 0.10, 0.28), m.dark, false)
	Cast.swap(body, "eda", 1.74)
	# The painting shows her bare left forearm; the ink grows on it from the wrist to the cuff.
	# `eda_arm` stands on her axis and turns with the painting, so the line stays on the skin.
	var arm := Node3D.new()
	arm.name = "eda_arm_l"
	body.add_child(arm)
	rt.eda_arm = arm
	var down := (CUFF - WRIST).normalized()
	var over := Vector3(-down.y, down.x, 0.0)
	var pitch := WRIST.distance_to(CUFF) / 10.0
	var lean := atan2(down.x, -down.y)
	# Faint base mark inside her open palm (always present from the first meeting).
	L.box(arm, "eda_palm_seed", PALM, Vector3(0.012, 0.016, 0.003), m.ink, false).rotation.z = lean
	# 10 segments advancing from the wrist to the cuff, stepping aside at each corner like a street.
	for i in 10:
		var step_aside: Vector3 = over * [0.0, 0.004, 0.004, -0.003, -0.003, 0.002, 0.006, 0.006, -0.002, 0.0][i]
		var seg := L.box(arm, "wrist_seg_%d" % i, WRIST + down * pitch * (float(i) + 0.5) + step_aside, Vector3(0.006, pitch * 1.12, 0.003), m.ink, false)
		seg.rotation.z = lean
		seg.visible = false
		rt.wrist_segs.append(seg)
	# 4 side streets.
	for b_idx in 4:
		var side := 1.0 if b_idx % 2 == 0 else -1.0
		var branch := L.box(arm, "wrist_branch_%d" % b_idx, WRIST.lerp(CUFF, 0.20 + float(b_idx) * 0.23) + over * side * 0.011, Vector3(0.02, 0.0045, 0.003), m.ink, false)
		branch.rotation.z = lean + side * 0.16
		branch.visible = false
		rt.wrist_branches.append(branch)
	var tip := L.box(arm, "wrist_tip", WRIST, Vector3(0.011, 0.011, 0.004), m.teal_glow, false)
	tip.visible = false
	rt.wrist_tip = tip
	# Small warm lantern at Eda's waist so her wrist reads clearly in the twilight basin.
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.3, 1.2, 1.0)
	lamp.light_color = Color("ffd5a0")
	lamp.light_energy = 0.72
	lamp.omni_range = 3.0
	lamp.shadow_enabled = false
	body.add_child(lamp)
	rt.eda_lamp = lamp


static func _build_instrument(game, root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var table := Node3D.new()
	table.name = "survey_palm_instrument"
	table.position = INSTRUMENT
	table.rotation.y = _sight_yaw()
	root.add_child(table)
	rt.instrument = table

	# Solid tripod-braced surveyor's desk (compact, clear of all routes).
	L.box(table, "inst_base", Vector3(0.0, 0.46, 0.0), Vector3(1.36, 0.92, 0.74), m.timber)
	L.box(table, "inst_top", Vector3(0.0, 0.95, 0.0), Vector3(1.48, 0.07, 0.84), m.dark, false)
	for x: float in [-0.66, 0.66]:
		for z: float in [-0.34, 0.34]:
			L.cylinder(table, "inst_leg", Vector3(x, 0.48, z), 0.055, 0.96, m.iron, false, 8)

	# Left half (local x = -0.34): Brass Palm Cradle & Sighting Alidade aimed along local -Z at SHELTER_POS.
	L.box(table, "cradle_bed", Vector3(-0.34, 1.00, 0.0), Vector3(0.26, 0.04, 0.60), m.brass, false)
	for x: float in [-0.46, -0.22]:
		L.box(table, "cradle_rail", Vector3(x, 1.05, 0.0), Vector3(0.035, 0.08, 0.56), m.brass, false)
	# Brass sighting ring at the north edge aimed straight through the tower archway.
	var ring: MeshInstance3D = S._ring(table, Vector3(-0.34, 1.28, -0.34), 0.20, m.brass, 0.025)
	ring.rotation.x = PI * 0.5
	L.cylinder(table, "sight_post", Vector3(-0.34, 1.08, -0.34), 0.03, 0.16, m.brass, false, 8)
	# Shutter plate that folds across the ring once the west lee route is chosen.
	var shutter := L.box(table, "sight_shutter", Vector3(-0.34, 1.28, -0.32), Vector3(0.36, 0.36, 0.025), m.iron, false)
	shutter.visible = false
	rt.sight_shutter = shutter
	# Brass progress rule beside the cradle (mirrors palm_line permanently).
	L.box(table, "scale_bar", Vector3(-0.52, 1.00, 0.0), Vector3(0.04, 0.02, 0.48), m.parchment, false)
	var scale_ink := L.box(table, "scale_ink", Vector3(-0.52, 1.015, 0.22), Vector3(0.032, 0.012, 0.02), m.ink, false)
	scale_ink.visible = false
	rt.scale_ink = scale_ink

	# Focused surveyor's lamp over the brass cradle.
	L.box(table, "lamp_stem", Vector3(-0.62, 1.32, -0.24), Vector3(0.04, 0.68, 0.04), m.brass, false)
	L.cone(table, "lamp_hood", Vector3(-0.46, 1.62, -0.14), 0.15, 0.04, 0.14, m.brass, 8)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.34, 1.48, -0.05)
	lamp.light_color = Color("ffdca6")
	lamp.light_energy = 0.45
	lamp.omni_range = 4.2
	lamp.shadow_enabled = false
	table.add_child(lamp)
	rt.inst_lamp = lamp

	# Sight beam pointing along local -Z from just past the sighting ring to SHELTER_POS.
	var beam_len := maxf(1.0, INSTRUMENT.distance_to(SHELTER_POS) - 0.8)
	var beam := L.box(table, "sight_beam", Vector3(-0.34, 1.28, -0.60 - beam_len * 0.5), Vector3(0.032, 0.032, beam_len), m.amber_glow, false)
	beam.visible = false
	rt.sight_beam = beam

	# Right half (local x = +0.34): Incised Slate Relief Map of the north basin.
	var slate := Node3D.new()
	slate.name = "relief_map"
	slate.position = Vector3(0.34, 1.03, 0.0)
	slate.rotation.x = 0.22
	table.add_child(slate)
	L.box(slate, "slate_board", Vector3.ZERO, Vector3(0.62, 0.04, 0.56), m.slate, false)
	L.box(slate, "slate_rim", Vector3(0.0, 0.01, -0.28), Vector3(0.64, 0.05, 0.03), m.brass, false)
	# Miniature Listening Wall (south edge) and two rows of four tiny buried towers.
	L.box(slate, "map_wall", Vector3(0.0, 0.028, 0.20), Vector3(0.54, 0.018, 0.025), m.stone, false)
	for side: float in [-1.0, 1.0]:
		for i in 4:
			L.cylinder(slate, "map_tower", Vector3(side * 0.11, 0.032, 0.12 - float(i) * 0.10), 0.018, 0.028, m.stone, false, 6)
	# East side of slate: Shelter glyph + bearing line (appears while aligned or palm committed).
	var map_shelter := Node3D.new()
	map_shelter.name = "map_shelter_glyph"
	slate.add_child(map_shelter)
	L.box(map_shelter, "glyph_bearing", Vector3(0.11, 0.03, 0.04), Vector3(0.19, 0.01, 0.014), m.amber_glow, false).rotation.y = 0.62
	L.box(map_shelter, "glyph_house", Vector3(0.20, 0.038, -0.02), Vector3(0.065, 0.032, 0.075), m.amber_glow, false)
	L.cone(map_shelter, "glyph_roof", Vector3(0.20, 0.068, -0.02), 0.06, 0.0, 0.035, m.amber_glow, 4).rotation.y = PI * 0.25
	map_shelter.visible = false
	rt.map_shelter = map_shelter
	# West side of slate: Three landmark dots + lee-wall crescent (visible once long route found).
	var map_lee := Node3D.new()
	map_lee.name = "map_lee_glyph"
	slate.add_child(map_lee)
	for p: Vector3 in [Vector3(-0.15, 0.03, 0.14), Vector3(-0.22, 0.03, 0.04), Vector3(-0.21, 0.03, -0.06)]:
		L.cylinder(map_lee, "glyph_cairn", p, 0.013, 0.014, m.chalk, false, 6)
	L.box(map_lee, "glyph_lee", Vector3(-0.20, 0.035, -0.16), Vector3(0.07, 0.024, 0.045), m.teal_glow, false)
	map_lee.visible = false
	rt.map_lee = map_lee

	var title := S.sign_at(table, Vector3(0.0, 0.71, 0.43), "SURVEY SIGHT", 0.0, 0.0029)
	preload("res://scripts/signs.gd").board(title, 0.0, m, {"mat": m.iron, "room": "SHELTER FIXED", "glow": true})
	rt.inst_sign = title


static func _build_shelter(game, root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Palm Shelter at SHELTER_POS (20.5, 0, -42.0) — open west and south sides for clear entry.
	var sh := Node3D.new()
	sh.name = "palm_shelter"
	sh.position = SHELTER_POS
	root.add_child(sh)
	rt.shelter = sh

	# Dry raised timber deck (low step 0.06m, non-blocking).
	L.box(sh, "sh_deck", Vector3(0.0, 0.03, 0.0), Vector3(5.0, 0.06, 5.2), m.timber, false)
	# Four corner posts (solid ONLY when palm_route == "palm").
	for x: float in [-2.35, 2.35]:
		for z: float in [-2.45, 2.45]:
			var post := L.box(sh, "sh_post", Vector3(x, 1.5, z), Vector3(0.28, 3.0, 0.28), m.timber, true)
			rt.shelter_solids.append(post)
	# East solid wind-wall and north solid wind-wall (open west entrance & open south).
	var wall_e := L.box(sh, "sh_wall_e", Vector3(2.35, 1.35, 0.0), Vector3(0.24, 2.7, 4.9), m.timber, true)
	var wall_n := L.box(sh, "sh_wall_n", Vector3(0.0, 1.35, -2.45), Vector3(4.7, 2.7, 0.24), m.timber, true)
	rt.shelter_solids.append(wall_e)
	rt.shelter_solids.append(wall_n)
	# High pitched A-frame canopy & brass ridge (distinct silhouette visible from 18m away).
	for side: float in [-1.0, 1.0]:
		var roof := L.box(sh, "sh_roof", Vector3(side * 1.38, 3.55, 0.0), Vector3(3.15, 0.14, 5.6), m.timber, false)
		roof.rotation.z = -side * 0.44
		L.box(sh, "sh_rib", Vector3(side * 1.38, 3.45, -2.55), Vector3(3.2, 0.18, 0.18), m.brass, false).rotation.z = -side * 0.44
		L.box(sh, "sh_rib_s", Vector3(side * 1.38, 3.45, 2.55), Vector3(3.2, 0.18, 0.18), m.brass, false).rotation.z = -side * 0.44
	L.box(sh, "sh_ridge", Vector3(0.0, 4.22, 0.0), Vector3(0.24, 0.24, 5.8), m.brass, false)
	# Beacon spire above the ridge — reads brightly through the tower archway.
	L.cylinder(sh, "sh_spire", Vector3(0.0, 4.68, 0.0), 0.18, 0.65, m.amber_glow, false, 8)
	S._ring(sh, Vector3(0.0, 4.68, 0.0), 0.42, m.amber_glow, 0.055)
	# Warm brazier hearth & benches inside (open center lane).
	L.cylinder(sh, "sh_hearth", Vector3(0.6, 0.22, -0.4), 0.52, 0.44, m.iron, false, 8)
	L.cone(sh, "sh_coals", Vector3(0.6, 0.50, -0.4), 0.36, 0.08, 0.24, m.amber_glow, 7)
	L.box(sh, "sh_bench", Vector3(1.72, 0.26, 0.8), Vector3(0.55, 0.52, 2.2), m.timber, false)
	# Etched brass survey lintel on the north interior wall (shows the copied wrist plan).
	L.box(sh, "sh_plate", Vector3(0.0, 1.35, -2.26), Vector3(1.15, 0.44, 0.06), m.brass, false)
	L.box(sh, "sh_plate_line", Vector3(0.0, 1.35, -2.22), Vector3(0.86, 0.035, 0.02), m.ink, false)
	for b in 4:
		var bx := -0.32 + float(b) * 0.21
		L.box(sh, "sh_plate_branch_%d" % b, Vector3(bx, 1.35 + (0.07 if b % 2 == 0 else -0.07), -2.22), Vector3(0.03, 0.14, 0.02), m.ink, false)
	preload("res://scripts/signs.gd").board(
		S.sign_at(sh, Vector3(-2.55, 2.45, 0.0), "PALM SHELTER", -PI * 0.5, 0.006),
		-PI * 0.5,
		m,
		{"chain": 0.45}
	)

	var light := OmniLight3D.new()
	light.position = Vector3(-0.3, 3.2, 0.4)
	light.light_color = Color("ffb55c")
	light.light_energy = 0.0
	light.omni_range = 16.0
	light.shadow_enabled = false
	sh.add_child(light)
	rt.shelter_light = light


static func _build_long_route(game, root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Three readable cairn & wind-cloth landmarks west of the buried towers,
	# leading to an old dry-stone lee wall in the NW hollow (LONG_END).
	var cairns := [
		{"pos": LM1, "yaw": -0.65, "mug": false, "post": false},
		{"pos": LM2, "yaw": 0.08, "mug": true, "post": false},
		{"pos": LM3, "yaw": 0.22, "mug": false, "post": true},
	]
	for idx in cairns.size():
		var info: Dictionary = cairns[idx]
		var p: Vector3 = info.pos
		var marker := Node3D.new()
		marker.name = "long_landmark_%d" % idx
		marker.position = p
		root.add_child(marker)
		# Compact solid basalt cairn (0.8m footprint, wide clearance all around).
		# Field stones, the widest at the bottom, a chalked one on top.
		var base := L.box(marker, "cairn_base", Vector3(0.0, 0.22, 0.0), Vector3(0.82, 0.44, 0.82), m.cairn, true)
		for shape in base.find_children("*", "MeshInstance3D", true, false):
			shape.visible = false
		var heap := RandomNumberGenerator.new()
		heap.seed = 71 + idx
		for i in 9:
			var ring := i / 5
			var turn := TAU * (i % 5) / (5.0 if ring == 0 else 4.0) + ring * .5 + heap.randf() * .3
			Cloth.soft(marker, "cairn_stone", Vector3(cos(turn) * (.29 - .12 * ring), .13 + .24 * ring, sin(turn) * (.29 - .12 * ring)),
				Vector3(heap.randf_range(.36, .46), heap.randf_range(.24, .30), heap.randf_range(.32, .42)), Color.WHITE,
				{"mat": m.cairn if i % 2 else m.stone, "square": .62, "lumps": .16, "seed": idx * 10 + i}).rotation.y = heap.randf() * TAU
		Cloth.soft(marker, "cairn_mid", Vector3(0.03, 0.60, -0.02), Vector3(0.50, 0.22, 0.44), Color.WHITE, {"mat": m.stone, "square": .62, "lumps": .12, "seed": idx})
		Cloth.soft(marker, "cairn_cap", Vector3(-0.02, 0.78, 0.02), Vector3(0.36, 0.19, 0.30), Color.WHITE, {"mat": m.chalk, "square": .62, "lumps": .14, "seed": idx + 5})
		if bool(info.post):
			var post := L.box(marker, "mile_post", Vector3(0.0, 1.15, 0.0), Vector3(0.18, 2.3, 0.18), m.timber, false)
			post.rotation.z = -0.14
		else:
			L.cylinder(marker, "stake", Vector3(0.0, 1.15, 0.0), 0.035, 1.9, m.iron, false, 6)
		# Pale ochre wind-cloth strip pointing along the trail toward the next landmark.
		var cloth := Node3D.new()
		cloth.name = "wind_cloth"
		marker.add_child(cloth)
		cloth.position.y = 1.88
		Cloth.hang(cloth, "strip", Vector3(0.0, 0.0, -0.40), Vector2(0.80, 0.20), m.cloth, {"sideways": true, "wind": .08, "torn": .10}).rotation.y = PI * 0.5
		cloth.rotation.y = float(info.yaw)
		rt.cloths.append({"node": cloth, "base_yaw": float(info.yaw), "phase": float(idx) * 1.7})
		if bool(info.mug):
			L.cylinder(marker, "tin_mug", Vector3(0.23, 0.765, 0.0), 0.075, 0.15, m.brass, false, 8)
		# Modest warm trail lantern so silhouettes read clearly against the dark marl.
		var lm_light := OmniLight3D.new()
		lm_light.position = Vector3(0.0, 2.05, 0.0)
		lm_light.light_color = Color("f0cfa0")
		lm_light.light_energy = 1.15
		lm_light.omni_range = 6.5
		lm_light.shadow_enabled = false
		marker.add_child(lm_light)

	# Flat low stepping slabs between landmarks (non-colliding, purely visual trail reading).
	var legs := [
		[LM1, LM2, 4],
		[LM2, LM3, 4],
		[LM3, LONG_END, 4],
	]
	for leg: Array in legs:
		var a: Vector3 = leg[0]
		var b: Vector3 = leg[1]
		var count: int = leg[2]
		for i in range(1, count):
			var at := a.lerp(b, float(i) / float(count))
			L.box(root, "trail_stone", at + Vector3(0.0, 0.025, 0.0), Vector3(0.85, 0.05, 0.62), m.cairn, false).rotation.y = float(i) * 0.4

	# Small discovery at LONG_END (-21.5, 0, -55.0): Old dry-stone shepherd's lee wall.
	var lee := Node3D.new()
	lee.name = "old_lee_wall"
	lee.position = LONG_END
	root.add_child(lee)
	rt.lee = lee
	# U-shaped low dry-stone windbreak open to the east and south-east (interior 4.4m clear).
	L.box(lee, "lee_wall_n", Vector3(-0.3, 0.72, -2.6), Vector3(4.8, 1.44, 0.55), m.stone, true)
	L.box(lee, "lee_wall_w", Vector3(-2.6, 0.72, -0.4), Vector3(0.55, 1.44, 4.4), m.stone, true)
	L.box(lee, "lee_wall_nw", Vector3(-2.1, 0.70, -2.1), Vector3(1.2, 1.40, 0.55), m.cairn, false).rotation.y = PI * 0.25
	# River-stone fire ring, dry stacked kindling, dented copper kettle, folded tarp.
	for i in 8:
		var a := TAU * float(i) / 8.0
		Cloth.soft(lee, "hearth_stone", Vector3(cos(a) * 0.62, 0.09, sin(a) * 0.62), Vector3(0.30, 0.22 + 0.04 * sin(a * 3.0), 0.36), m.cairn, {"square": .4, "lumps": .09, "seed": i, "mat": m.cairn}).rotation.y = -a
	for i in 6:
		var stick := L.cylinder(lee, "kindling", Vector3(0.0, 0.07 + 0.035 * i, 0.0), 0.028, 0.72 - 0.05 * i, m.timber, false, 6)
		stick.rotation = Vector3(PI * 0.5, 1.15 * i, 0.0)
	L.cylinder(lee, "copper_kettle", Vector3(-0.85, 0.16, -0.85), 0.18, 0.26, m.copper, false, 10)
	Cloth.soft(lee, "folded_tarp", Vector3(-1.45, 0.12, 0.65), Vector3(0.97, 0.26, 0.74), m.cloth, {"layers": 4, "lumps": .04})
	# Carved hearthstone tally tablet.
	L.box(lee, "tally_stone", Vector3(-0.1, 0.42, -2.18), Vector3(0.76, 0.56, 0.14), m.slate, false).rotation.x = -0.2
	preload("res://scripts/signs.gd").board(
		S.sign_at(lee, Vector3(-0.1, 1.72, -2.50), "OLD LEE WALL", 0.0, 0.0055),
		0.0,
		m,
		{"post": 0.28}
	)
	# Kindled ember & marker cairn (lit once palm_route == "long").
	var ember := L.cone(lee, "lee_ember", Vector3(0.0, 0.22, 0.0), 0.30, 0.06, 0.22, m.ember, 7)
	ember.visible = false
	rt.lee_ember = ember
	var lee_light := OmniLight3D.new()
	lee_light.position = Vector3(0.0, 1.15, 0.0)
	lee_light.light_color = Color("ffa654")
	lee_light.light_energy = 0.85
	lee_light.omni_range = 8.0
	lee_light.shadow_enabled = false
	lee.add_child(lee_light)
	rt.lee_light = lee_light
	var mark_stone := L.box(lee, "lee_mark_stone", Vector3(1.85, 1.56, -2.55), Vector3(0.38, 0.26, 0.34), m.chalk, false)
	mark_stone.visible = false
	rt.lee_mark_stone = mark_stone


static func _build_choice_marks(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# West choice post (ROAD HOME / CALL THE WAGONS): brass plate showing wrist line length.
	var plate := Node3D.new()
	plate.name = "choice_wrist_plate"
	plate.position = CHOICES_WEST + Vector3(0.0, 0.66, 0.52)
	root.add_child(plate)
	L.box(plate, "plate_bg", Vector3.ZERO, Vector3(0.32, 0.54, 0.03), m.parchment, false)
	var line_bar := L.box(plate, "plate_line", Vector3(0.0, -0.20, 0.02), Vector3(0.038, 0.02, 0.015), m.ink, false)
	line_bar.visible = false
	rt.choice_line = line_bar
	var crown := L.box(plate, "plate_crown", Vector3(0.0, 0.21, 0.022), Vector3(0.12, 0.05, 0.018), m.amber_glow, false)
	crown.visible = false
	rt.choice_crown = crown

	# East choice post (BURN THE MAP / WALK): 3-stone cairn & cloth when long route was found.
	var east_cairn := Node3D.new()
	east_cairn.name = "choice_lee_cairn"
	east_cairn.position = CHOICES_EAST + Vector3(0.85, 0.0, 0.35)
	root.add_child(east_cairn)
	L.box(east_cairn, "ec_base", Vector3(0.0, 0.14, 0.0), Vector3(0.46, 0.28, 0.46), m.cairn, false)
	L.box(east_cairn, "ec_mid", Vector3(0.0, 0.36, 0.0), Vector3(0.32, 0.18, 0.32), m.stone, false)
	L.box(east_cairn, "ec_cap", Vector3(0.0, 0.50, 0.0), Vector3(0.20, 0.12, 0.20), m.chalk, false)
	Cloth.hang(east_cairn, "ec_cloth", Vector3(0.0, 0.36, 0.24), Vector2(0.10, 0.30), m.cloth, {"wind": .05, "torn": .10})
	east_cairn.visible = false
	rt.choice_cairn = east_cairn


static func _build_camp_record(game, root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Quiet camp crate tucked against east tent west wall (x=5.0), clear of central causeway.
	var camp := Node3D.new()
	camp.name = "camp_palm_table"
	camp.position = CAMP_TABLE
	root.add_child(camp)
	rt.camp_table = camp
	L.box(camp, "camp_crate", Vector3(0.0, 0.42, 0.0), Vector3(0.76, 0.84, 1.38), m.timber, true)

	# Parchment wrist-rubbing (visible later in camp after expedition_done if palm_line > 0 or palm_route != "").
	var record := Node3D.new()
	record.name = "camp_wrist_record"
	record.position = Vector3(0.0, 0.86, 0.0)
	camp.add_child(record)
	rt.camp_record = record
	L.box(record, "rubbing_sheet", Vector3(0.0, 0.0, 0.0), Vector3(0.52, 0.015, 0.88), m.parchment, false)
	# Inked wrist line on the camp rubbing — length directly matches st.palm_line.
	var rub_line := L.box(record, "rubbing_line", Vector3(0.0, 0.012, 0.32), Vector3(0.036, 0.01, 0.02), m.ink, false)
	rub_line.visible = false
	rt.camp_line = rub_line
	# Brass surveyor's weight (shown on "road") vs three lee pebbles (shown on "long" / "walk").
	var weight := L.cylinder(record, "city_weight", Vector3(-0.14, 0.06, -0.26), 0.085, 0.10, m.brass, false, 8)
	weight.visible = false
	rt.camp_weight = weight
	var pebbles := Node3D.new()
	pebbles.name = "lee_pebbles"
	record.add_child(pebbles)
	for i in 3:
		L.box(pebbles, "pebble_%d" % i, Vector3(0.14, 0.03 + float(i) * 0.045, -0.22), Vector3(0.12 - float(i) * 0.02, 0.045, 0.11 - float(i) * 0.02), m.chalk if i == 2 else m.cairn, false)
	pebbles.visible = false
	rt.camp_pebbles = pebbles
	var camp_lamp := OmniLight3D.new()
	camp_lamp.position = Vector3(-0.25, 0.65, 0.0)
	camp_lamp.light_color = Color("ffd399")
	camp_lamp.light_energy = 0.65
	camp_lamp.omni_range = 3.2
	camp_lamp.shadow_enabled = false
	record.add_child(camp_lamp)
	record.visible = false


static func _register_map_markers(game, rt: Dictionary) -> void:
	# Automap-only markers: node=null and rig=null so main.gd never treats them as talkable NPCs
	# and enemy_ai skips them, while map_overlay.gd renders their position + label cleanly.
	if not (game.get("npc_nodes") is Array):
		return
	var shelter_entry := {
		"id": "expedition_palm_shelter",
		"node": null,
		"rig": null,
		"label": "Shelter",
		"speaker": "",
		"position": SHELTER_POS,
		"departed": true,
	}
	var lee_entry := {
		"id": "expedition_palm_lee",
		"node": null,
		"rig": null,
		"label": "Lee Wall",
		"speaker": "",
		"position": LONG_END,
		"departed": true,
	}
	game.npc_nodes.append(shelter_entry)
	game.npc_nodes.append(lee_entry)
	rt.map_shelter_entry = shelter_entry
	rt.map_lee_entry = lee_entry


# =============================================================================
# Step
# =============================================================================

static func step(game, st: Dictionary, delta: float) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	normalize(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.clock = float(rt.clock) + dt

	var p: Vector3 = game.player.position
	var route := str(st.get("palm_route", ""))
	var can_hold: bool = int(st.get("notes", 0)) == 3 and bool(st.get("rescued", false)) and not bool(st.get("expedition_done", false)) and route == ""

	if bool(rt.holding):
		var still_near := _flat_dist(p, INSTRUMENT) <= INST_REACH + 0.35
		if can_hold and bool(game.unpick_held) and float(game.get("hp")) > 0.0 and still_near:
			var before := float(st.palm_line)
			st.palm_line = minf(1.0, before + dt / HOLD_DURATION)
			rt.shelter_vis = clampf(maxf(float(rt.shelter_vis), float(st.palm_line)), 0.0, 1.0)
			var step_now := int(floorf(float(st.palm_line) * 4.0))
			if step_now > int(rt.tick_step) and float(st.palm_line) < 1.0:
				rt.tick_step = step_now
				game._sound_at("vo_chime_echo", INSTRUMENT + Vector3.UP, 0.85 + float(step_now) * 0.12)
			if float(st.palm_line) >= 1.0:
				_commit_palm(game, st, rt)
		else:
			_break_alignment(game, st, rt)
	else:
		var target_vis := 1.0 if route == "palm" else 0.0
		rt.shelter_vis = move_toward(float(rt.shelter_vis), target_vis, dt * FADE_RATE)

	_sync(game, st, rt)


static func _commit_palm(game, st: Dictionary, rt: Dictionary) -> void:
	st.palm_line = 1.0
	st.palm_route = "palm"
	rt.holding = false
	rt.shelter_vis = 1.0
	game.narrative.cancel_group(GROUP)
	_eda_say(game, "Enough. That's as far as the cuff. The shelter will hold.", 4.2)
	game._sound_at("bell", SHELTER_POS + Vector3.UP * 2.0, 0.78)
	game._sound_at("key_turn", INSTRUMENT + Vector3.UP, 0.9)
	game._story_event(
		"expedition_palm_shelter",
		"THE WRIST LINE",
		"I held the brass sight over Eda's palm until the timber ribs locked into the black marl east of the towers. A dark street plan climbed all the way to her cuff before she pulled her hand free. Four dry walls out of the wind, paid for in ink that will not wash off.",
		"PALM SHELTER FIXED  •  EAST OF THE TOWERS"
	)


static func _break_alignment(game, st: Dictionary, rt: Dictionary) -> void:
	rt.holding = false
	if str(st.get("palm_route", "")) != "":
		return
	game._sound_at("key_turn", INSTRUMENT + Vector3.UP, 0.68)
	game._message("ALIGNMENT BROKEN  •  THE LINE HOLDS WHERE IT STOPPED", 3.0)
	if not bool(rt.broke_said) and float(st.get("palm_line", 0.0)) > 0.01:
		rt.broke_said = true
		game.narrative.cancel_group(GROUP)
		_eda_say(game, "Stopped. It won't go back down, and the shelter's gone. West of the buried towers, if you want to try it on foot.", 5.0)


static func _commit_long(game, st: Dictionary, rt: Dictionary) -> void:
	if str(st.get("palm_route", "")) != "":
		return
	st.palm_route = "long"
	rt.holding = false
	game._sound_at("vo_chime_echo", LONG_END + Vector3.UP, 1.1)
	game._sound_at("step", LONG_END + Vector3.UP, 0.85)
	var line := float(st.get("palm_line", 0.0))
	var tail := "I broke the sight early and left a mark on Eda's wrist, but not the rest of it." if line > 0.01 else "Eda's wrist never had to pay for dry ground."
	game._story_event(
		"expedition_palm_long",
		"THE OLD LEE WALL",
		"West of the buried towers, tucked into the cliff out of the wind, stands an old dry-stone lee wall with a copper kettle and a ring of hearth stones. People walked this way long before the City drew roads on skin. " + tail,
		"OLD LEE WALL FOUND  •  DRY GROUND OUT OF THE WIND"
	)


# =============================================================================
# Interact
# =============================================================================

static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var st: Dictionary = game._state()
	normalize(st)
	var p: Vector3 = game.player.position
	var line := float(st.palm_line)
	var route := str(st.palm_route)
	var engaged := line > 0.001 or route != ""

	# 1. Later in the south camp (after expedition_done and player engaged with palm/long route).
	if bool(st.get("expedition_done", false)) and engaged:
		if not _has_spoken(game) and _flat_dist(p, CAMP_EDA) < CAMP_REACH:
			if use:
				_speak_plainly_once(game, st)
			return "[ E ] ASK EDA ABOUT HER WRIST"
		if _flat_dist(p, CAMP_TABLE) < 2.4 and _flat_dist(p, CAMP_TABLE) <= _flat_dist(p, CAMP_EDA):
			if use:
				game._sound("page", 1.0, -17.0)
				game._message(_camp_rubbing_note(st), 3.6)
			return "[ E ] INSPECT THE WRIST RUBBING"
		if _flat_dist(p, CAMP_EDA) < CAMP_REACH:
			if use:
				More.say(game, st, "eda", "EDA", EDA_COL, [
					"One kettle between all of us. We take turns at being the one who complains.",
					"South road. I've walked it twice in my head and got lost both times.",
				])
			return "[ E ] TALK TO EDA"

	# Everything north of the Listening Wall requires the wall to be open.
	if int(st.get("notes", 0)) < 3:
		return ""

	# 2. The Survey Instrument (alidade & slate relief map).
	if _flat_dist(p, INSTRUMENT) < INST_REACH:
		if not bool(st.get("rescued", false)):
			return "SURVEY ALIDADE  •  SPEAK WITH EDA FIRST"
		if bool(st.get("expedition_done", false)):
			return "THE SURVEY SIGHT IS FOLDED"
		if route == "palm":
			return "SHELTER FIXED  •  THE LINE STOPPED AT HER CUFF"
		if route == "long":
			return "THE SIGHT IS SHUT  •  THE WEST LEE HOLDS"
		var release := "  •  RELEASE %s TO BREAK" % Controls.key_label(game.settings, "use")
		if bool(rt.holding):
			return ("LINE PAST THE WRIST" if line >= 0.55 else "ALIGNING  •  WRIST LINE RISING") + release
		if use:
			rt.holding = true
			rt.tick_step = int(floorf(line * 4.0))
			game._sound_at("key_turn", INSTRUMENT + Vector3.UP, 1.15)
			if not bool(rt.intro_said) and line <= 0.01:
				rt.intro_said = true
				_eda_say(game, "My hand, Caelen. Hold the sight if you want the shelter. Let go whenever you've had enough.", 4.6)
			_sync(game, st, rt)
			return "ALIGNING  •  WRIST LINE RISING" + release
		return "[ HOLD E ] RESUME ALIGNMENT WITH EDA'S PALM" if line > 0.01 else "[ HOLD E ] ALIGN SIGHT WITH EDA'S PALM"

	# 3. Eda at GUIDE (only after st.rescued, and only if player engaged and hasn't moved to camp).
	if bool(st.get("rescued", false)) and not bool(st.get("expedition_done", false)) and engaged and _flat_dist(p, GUIDE_POS) < GUIDE_REACH:
		if not _has_spoken(game):
			if use:
				_speak_plainly_once(game, st)
			return "[ E ] ASK EDA ABOUT HER WRIST"
		return "EDA  •  THE HORNS ARE YOURS"

	# 4. Palm Shelter interior lintel (only when committed solid).
	if route == "palm" and _flat_dist(p, SHELTER_PLATE) < PLATE_REACH:
		if use:
			game._sound("page", 1.0, -17.0)
			game._message("THE LINES IN THE BEAM MATCH EDA'S WRIST, BRANCH FOR BRANCH", 3.6)
		return "[ E ] READ THE SHELTER LINTEL"

	# 5. Old Lee Wall discovery at the end of the west landmark trail.
	if _flat_dist(p, LONG_END) < LONG_REACH:
		if route == "long":
			return "THE LEE WALL  •  DRY GROUND MARKED FOR THE WALK"
		if route == "palm":
			if use:
				game._message("AN OLD DRY-STONE LEE  •  OUT OF THE WIND BEFORE THE SURVEYORS CAME", 3.4)
			return "[ E ] INSPECT THE OLD LEE WALL"
		if use:
			_commit_long(game, st, rt)
			_sync(game, st, rt)
		return "[ E ] MARK THE OLD LEE WALL"

	return ""


## Called by chapter_16_expedition.gd when player arms a choice post (road/walk)
## so Eda acknowledges the wrist line or lee wall without touching signal_choice.
static func on_choice_armed(game, st: Dictionary, choice_idx: int) -> void:
	normalize(st)
	var line := float(st.palm_line)
	var route := str(st.palm_route)
	game.narrative.cancel_group(GROUP)
	if line <= 0.001 and route == "":
		if choice_idx == 0:
			_eda_say(game, "They'd have us home tonight. They'd copy the lines off my hands before we were warm.", 4.6)
		else:
			_eda_say(game, "Burn it and nobody cuts a road through us. Then we walk. All of us, all the way.", 4.6)
		return
	if choice_idx == 0:
		if line > 0.01:
			_eda_say(game, "The wagons will follow what's already on my arm. They'll ask for the rest of it by noon.", 4.4)
		else:
			_eda_say(game, "You found dry ground without the brass, and now you're calling the wagons anyway. Your horn.", 4.4)
	else:
		if route == "long":
			_eda_say(game, "We'll take the old stone lee west of the towers. Dry feet, and nothing left for the office to copy.", 4.6)
		elif route == "palm":
			_eda_say(game, "Four walls for tonight, and no wagons in the morning. I can live with this cuff.", 4.2)
		else:
			_eda_say(game, "Part of a road on my wrist and ash in the horn. Still beats a fort.", 4.0)


## Optional single-sentence addendum for the signal_end journal entry; returns ""
## if the player skipped the palm/long scene, leaving the default text untouched.
static func ending_note(st: Dictionary, choice_idx: int) -> String:
	normalize(st)
	var line := float(st.palm_line)
	var route := str(st.palm_route)
	if line <= 0.001 and route == "":
		return ""
	if choice_idx == 0:
		if route == "palm":
			return " Half their map was already drawn to her cuff from the shelter I held open."
		if line > 0.01:
			return " They measured the half-drawn line on her wrist before the tea went cold."
		return " Her wrist was clean when the wagons arrived, though the clerks took ink anyway."
	if route == "long":
		return " We slept dry behind the old shepherd's lee wall west of the towers, and no ink ever touched her cuff." if line <= 0.01 else " We slept dry behind the old shepherd's lee wall west of the towers; the short mark on her wrist stopped where I let go."
	if route == "palm":
		return " We spent the first night inside the shelter drawn from her cuff, then left it behind at dawn."
	return " The short dark line on her wrist came south with us, stopped where I dropped the sight."


# =============================================================================
# Dialogue & Helpers
# =============================================================================

static func _has_spoken(game) -> bool:
	var flags: Variant = game.get("story_flags")
	return flags is Array and (flags as Array).has(SPOKE_FLAG)


static func _speak_plainly_once(game, st: Dictionary) -> void:
	if _has_spoken(game):
		return
	var flags: Variant = game.get("story_flags")
	if flags is Array:
		(flags as Array).append(SPOKE_FLAG)
	var line := float(st.palm_line)
	var route := str(st.palm_route)
	game.narrative.cancel_group(GROUP)
	if route == "palm":
		_eda_say(game, "I put my hand in the brass myself. Look at the cuff. It stopped where I pulled it out. Four walls tonight, for a street map up to my sleeve.", 5.6)
	elif route == "long" and line > 0.01:
		_eda_say(game, "You let go before it took the whole wrist, and you found the old stone wall instead. This bit won't fade, and I knew that when I laid my palm down. Fair trade.", 5.8)
	elif route == "long":
		_eda_say(game, "You never touched the brass. Found the old stone lee behind the west towers on foot. My wrist is still my own.", 4.8)
	else:
		_eda_say(game, "It stops where you drop the sight. Never goes back down. If you don't want to finish it, look west of the buried towers. People crossed this basin before the City had brass.", 5.8)


static func _camp_rubbing_note(st: Dictionary) -> String:
	var line := float(st.palm_line)
	var route := str(st.palm_route)
	if line <= 0.001:
		return "CLEAN PARCHMENT  •  THREE LEE-WALL PEBBLES ON THE CORNER"
	if str(st.get("signal_choice", "")) == "road":
		return "A CITY RUBBING OF EDA'S WRIST  •  THE CLERK HAS NUMBERED THE STREETS"
	if route == "long":
		return "A TORN RUBBING  •  THREE STONES FROM THE LEE WALL HOLD IT DOWN"
	if route == "palm":
		return "A TORN RUBBING  •  THE LINE RUNS OFF THE EDGE AT HER CUFF"
	return "A TORN RUBBING  •  THE LINE STOPS WHERE YOU LET GO"


static func _eda_say(game, line: String, seconds: float) -> void:
	if is_instance_valid(game) and is_instance_valid(game.narrative):
		game.narrative.play_sequence([{"speaker": "EDA", "line": line, "duration": seconds, "color": EDA_COL}], GROUP)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# =============================================================================
# Visual Sync
# =============================================================================

static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var line := float(st.get("palm_line", 0.0))
	var route := str(st.get("palm_route", ""))
	var engaged := line > 0.001 or route != ""
	var holding := bool(rt.holding)
	var vis := clampf(float(rt.shelter_vis), 0.0, 1.0)
	var reduced_mo := _reduced_motion(game)
	var reduced_fx := _reduced_effects(game)
	var clock := float(rt.clock)

	# 1. Eda's position & pose (GUIDE, INSTRUMENT while holding, or CAMP_EDA after expedition_done).
	var exp_rt: Dictionary = game.level_root.get_meta("expedition")
	var scout: Node3D = exp_rt.scout
	if is_instance_valid(scout):
		if bool(st.get("expedition_done", false)) and engaged:
			scout.visible = true
			scout.position = CAMP_EDA
			scout.rotation.y = -PI * 0.38
		elif holding:
			scout.visible = true
			var yaw := _sight_yaw()
			scout.position = INSTRUMENT + Basis(Vector3.UP, yaw) * Vector3(-0.56, 0.0, -0.64)
			scout.rotation.y = yaw
		else:
			scout.position = GUIDE_POS
			scout.rotation.y = -0.35
			# Visibility before expedition_done stays governed by st.notes == 3.
			scout.visible = int(st.get("notes", 0)) == 3
	var arm_l: Node3D = rt.get("eda_arm")
	var eye := game.get_viewport().get_camera_3d() as Camera3D
	if is_instance_valid(arm_l) and arm_l.is_inside_tree() and eye != null:
		var way := eye.global_position - arm_l.global_position
		if Vector2(way.x, way.z).length() > 0.05:
			arm_l.global_rotation = Vector3(0.0, atan2(way.x, way.z), 0.0)
	var eda_lamp: OmniLight3D = rt.get("eda_lamp")
	if is_instance_valid(eda_lamp):
		var in_camp := bool(st.get("expedition_done", false)) and engaged
		eda_lamp.light_energy = 0.35 if in_camp else (0.55 if reduced_fx else 0.72)

	# 2. Dark street-plan line on Eda's bare forearm (0..1, exact persistent length).
	var segs: Array = rt.wrist_segs
	var lit_segs := int(ceilf(line * float(segs.size()))) if line > 0.005 else 0
	for i in segs.size():
		(segs[i] as Node3D).visible = i < lit_segs
	var branches: Array = rt.wrist_branches
	for b_idx in branches.size():
		var thresh := 0.20 + float(b_idx) * 0.23
		(branches[b_idx] as Node3D).visible = line >= thresh
	var tip: Node3D = rt.get("wrist_tip")
	if is_instance_valid(tip):
		tip.visible = holding and line < 1.0
		if tip.visible:
			tip.position = WRIST.lerp(CUFF, line)
			tip.scale = Vector3.ONE if reduced_mo else Vector3.ONE * (1.0 + 0.18 * sin(clock * 8.0))

	# 3. Survey instrument scale bar, shutter, sight beam, and slate map glyphs.
	var scale_ink: Node3D = rt.get("scale_ink")
	if is_instance_valid(scale_ink):
		scale_ink.visible = line > 0.005
		if scale_ink.visible:
			var span := maxf(0.02, 0.44 * line)
			scale_ink.scale.z = span / 0.02
			scale_ink.position.z = 0.22 - span * 0.5
	var shutter: Node3D = rt.get("sight_shutter")
	if is_instance_valid(shutter):
		shutter.visible = route == "long" or bool(st.get("expedition_done", false))
	var beam: Node3D = rt.get("sight_beam")
	if is_instance_valid(beam):
		beam.visible = holding and not reduced_fx
	var map_sh: Node3D = rt.get("map_shelter")
	if is_instance_valid(map_sh):
		map_sh.visible = vis > 0.06
	var map_lee: Node3D = rt.get("map_lee")
	if is_instance_valid(map_lee):
		map_lee.visible = route == "long"
	var inst_sign: Label3D = rt.get("inst_sign")
	if is_instance_valid(inst_sign):
		if route == "palm":
			inst_sign.text = "SHELTER FIXED"
		elif route == "long":
			inst_sign.text = "SIGHT SHUT"
		elif line > 0.01:
			inst_sign.text = "LINE HELD"
		else:
			inst_sign.text = "SURVEY SIGHT"

	# 4. Palm Shelter in the east hollow (visible & brightening while aligned/committed; solid only when committed).
	var sh: Node3D = rt.get("shelter")
	if is_instance_valid(sh):
		sh.visible = vis > 0.02
		var rise := 0.0 if reduced_mo else lerpf(-0.55, 0.0, vis)
		sh.position = SHELTER_POS + Vector3(0.0, rise, 0.0)
		sh.scale = Vector3.ONE if (route == "palm" or reduced_mo) else Vector3(1.0, lerpf(0.35, 1.0, vis), 1.0)
	var sh_light: OmniLight3D = rt.get("shelter_light")
	if is_instance_valid(sh_light):
		var peak := 2.4 if reduced_fx else 3.8
		sh_light.light_energy = peak * vis
	var solid_layer := L.LAYER_WORLD if route == "palm" else 0
	for body: StaticBody3D in rt.shelter_solids:
		if is_instance_valid(body):
			body.collision_layer = solid_layer

	# 5. West landmark wind-cloths & Old Lee Wall ember.
	for item: Dictionary in rt.cloths:
		var node: Node3D = item.node
		if is_instance_valid(node):
			var sway := 0.0 if reduced_mo else sin(clock * 2.4 + float(item.phase)) * 0.14
			node.rotation.y = float(item.base_yaw) + sway
	var ember: Node3D = rt.get("lee_ember")
	if is_instance_valid(ember):
		ember.visible = route == "long"
	var mark_stone: Node3D = rt.get("lee_mark_stone")
	if is_instance_valid(mark_stone):
		mark_stone.visible = route == "long"
	var lee_light: OmniLight3D = rt.get("lee_light")
	if is_instance_valid(lee_light):
		var lee_base := 2.2 if route == "long" else 0.75
		lee_light.light_energy = lee_base * (0.75 if reduced_fx else 1.0)

	# 6. Choice post physical marks (west plate wrist-line, east cairn).
	var ch_line: Node3D = rt.get("choice_line")
	if is_instance_valid(ch_line):
		ch_line.visible = line > 0.005
		if ch_line.visible:
			var h := maxf(0.02, 0.40 * line)
			ch_line.scale.y = h / 0.02
			ch_line.position.y = -0.20 + h * 0.5
	var ch_crown: Node3D = rt.get("choice_crown")
	if is_instance_valid(ch_crown):
		ch_crown.visible = route == "palm"
	var ch_cairn: Node3D = rt.get("choice_cairn")
	if is_instance_valid(ch_cairn):
		ch_cairn.visible = route == "long"

	# 7. Camp rubbing record (shown in south camp after expedition_done if engaged).
	var camp_rec: Node3D = rt.get("camp_record")
	if is_instance_valid(camp_rec):
		camp_rec.visible = bool(st.get("expedition_done", false)) and engaged
		if camp_rec.visible:
			var rub_line: Node3D = rt.get("camp_line")
			if is_instance_valid(rub_line):
				rub_line.visible = line > 0.005
				if rub_line.visible:
					var span := maxf(0.02, 0.64 * line)
					rub_line.scale.z = span / 0.02
					rub_line.position.z = 0.32 - span * 0.5
			var weight: Node3D = rt.get("camp_weight")
			if is_instance_valid(weight):
				weight.visible = str(st.get("signal_choice", "")) == "road"
			var pebbles: Node3D = rt.get("camp_pebbles")
			if is_instance_valid(pebbles):
				pebbles.visible = str(st.get("signal_choice", "")) == "walk" or route == "long"

	# 8. Tab automap markers ("Shelter" appears while aligned or fixed; "Lee Wall" once found).
	var changed_map := false
	var sh_entry: Variant = rt.get("map_shelter_entry")
	if sh_entry is Dictionary:
		var want_dep := vis <= 0.06
		if bool((sh_entry as Dictionary).get("departed", true)) != want_dep:
			(sh_entry as Dictionary)["departed"] = want_dep
			changed_map = true
	var lee_entry: Variant = rt.get("map_lee_entry")
	if lee_entry is Dictionary:
		var want_lee_dep := route != "long"
		if bool((lee_entry as Dictionary).get("departed", true)) != want_lee_dep:
			(lee_entry as Dictionary)["departed"] = want_lee_dep
			changed_map = true
	if changed_map and is_instance_valid(game.get("map_overlay")) and game.map_overlay.visible:
		game.map_overlay.queue_redraw()
