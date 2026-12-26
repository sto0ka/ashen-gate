extends RefCounted

## Chapter IV optional side complex: the Bonded Stores beneath the Inverted Quay.
## Footprint strictly inside x -60..-20, z 20..38, main floor y 0, roof top y 6.8
## (clears hollow_skyline overhead roofs >= 7.76 and quay_net at y -3.2).
##
## Three enclosed chambers linked by a continuous yellow hoist chain:
##   West Weigh House (-59.5..-47.0), Central Flooded Store (-47.0..-31.5) with
##   twin safe recovery stairs, and East Bell Winch (-31.5..-20.5).
##
## Three solutions to cross the Flooded Store to the East Upper Balcony (y 2.8):
##   1. Weight: Grasp [G] the stamped weight onto PAN to wake the tide raft
##      (rides the 23s bell tide: calm 0.0 -> warning 0.75 -> rise 2.8).
##   2. Frost:  Cast Frost [RMB] on the tide raft to lift & hold it at y 2.8
##      and freeze a brine-ice ramp up from the west quay.
##   3. Force:  Pull the loud red FORCE lever to drop the south iron gangway
##      (parent alerts patrol via _bonded_action("force")).
## Turning WINCH in Stage 1 locks the raft level at y 0.0 and opens the lower
## floodgate for a permanent two-way dry shortcut along z 29.

const L = preload("res://scripts/level_builder.gd")
const BRINE_SHADER = preload("res://shaders/stores_brine.gdshader")
const Porter = preload("res://scripts/chapters/hollow_porter.gd")

const META := "bonded_stores"

# Exposed test landmarks (all inside x -60..-20, z 20..38, clear of spawns/hatches).
const PAN := Vector3(-51.6, 0.0, 25.2)
const WEIGHT := Vector3(-53.2, 0.56, 32.8)
const FORCE := Vector3(-48.4, 0.0, 33.4)
const RECALL := Vector3(-55.4, 0.0, 34.8)
const WINCH := Vector3(-27.2, 0.0, 33.4)

# Internal architectural coordinates.
const CLUE_BOARD := Vector3(-51.6, 0.0, 21.8)
const WEST_EXIT := Vector3(-58.0, 0.0, 29.0)
const EAST_EXIT := Vector3(-22.0, 0.0, 29.0)
const FLOODGATE_POS := Vector3(-31.5, 0.0, 29.0)

const X_MIN := -60.0
const X_MAX := -20.0
const Z_MIN := 20.0
const Z_MAX := 38.0
const CEIL_Y := 6.2
const ROOF_TOP_Y := 6.8
const SUMP_Y := -1.6
const UPPER_Y := 2.8

const RAFT_X := -37.5
const RAFT_Z := 29.0
const RAFT_LOW_Y := -1.15
const RAFT_CALM_Y := 0.0
const RAFT_WARN_Y := 0.75
const RAFT_HIGH_Y := UPPER_Y

const GANGWAY_Z := 33.4
const GANGWAY_STOWED_POS := Vector3(-37.65, 5.05, GANGWAY_Z)
const GANGWAY_DROPPED_POS := Vector3(-37.65, UPPER_Y * 0.5, GANGWAY_Z)
const GANGWAY_DROPPED_ROT_Z := 0.234926  # atan2(2.8, 11.7)

const GATE_CLOSED_Z := 28.9
const GATE_OPEN_Z := 24.0

# Palette
const AMBER := Color("ffbd6a")
const YELLOW := Color("f5cb42")
const TEAL := Color("6fe6dc")
const ICE := Color("9ef3ff")
const CRIMSON := Color("ff6e54")
const VIOLET := Color("9a82f2")


# =============================================================================
# Public Static API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var stage := _stage(st)
	var method := _method(st)
	var mats := _build_materials(game)

	var room: Dictionary = {
		"root": root,
		"mats": mats,
		"stage": stage,
		"method": method,
		"last_phase": "calm",
		"time": 0.0,
		"pan_settled": 0.0,
		"pan_occupied": stage >= 1 and method == "weight",
		"raft_y": _raft_target_y(stage, method, "calm"),
		"water_y": _water_target_y(stage, method, "calm"),
		"raft_chains": [],
		"raft_deck_meshes": [],
		"raft_frost_nodes": [],
		"chain_beacons": [],
		"store_lights": [],
		"mist_jets": [],
		"dry_aprons": [],
	}
	root.set_meta(META, room)

	_build_shell(root, mats)
	_build_weigh_house(game, root, mats, room, stage, method)
	_build_flooded_store(game, root, mats, room, stage, method)
	_build_bell_winch(game, root, mats, room, stage)
	_build_yellow_chain_network(root, mats, room)
	_build_lighting(root, room)
	_apply_stage(game, room, stage, method, "calm", false)
	Porter.build(game, root, st)


static func step(game, st: Dictionary, delta: float, phase: String) -> void:
	var room := _room(game)
	if room.is_empty():
		return
	if _is_paused_or_dead(game):
		return

	var dt := clampf(delta, 0.0, 0.1)
	var p_key := _norm_phase(phase)
	room.time = float(room.time) + dt
	var t: float = float(room.time)

	var stage := _stage(st)
	var method := _method(st)

	# Re-sync poses immediately whenever shared state changed externally or via action.
	if stage != int(room.stage) or method != str(room.method):
		_apply_stage(game, room, stage, method, p_key, true)

	# Phase transition audio & player cues (only while player is inside Bonded Stores).
	if p_key != str(room.last_phase):
		room.last_phase = p_key
		_on_phase_change(game, room, stage, method, p_key)

	# 1. Stamped weight on Scale Pan detection + safety recovery.
	_step_weight_and_pan(game, st, room, dt, stage, method)

	# 2. Tide raft movement, hoist chains & anti-crush clearance.
	_step_raft_and_water(game, room, dt, t, stage, method, p_key)

	# 3. Ambient visual cues (phase lighting, mist jets, chain glow, drum motion).
	_step_atmosphere(room, dt, t, stage, method, p_key)

	# 4. Optional dynamic porter Noll (west loading edge, first crossing).
	Porter.step(game, st, delta, phase)


static func interact(game, use := false) -> String:
	var room := _room(game)
	if room.is_empty():
		return ""
	var player := _player(game)
	if not is_instance_valid(player):
		return ""
	var p: Vector3 = player.global_position
	if p.x < X_MIN - 0.5 or p.x > X_MAX + 0.5 or p.z < Z_MIN - 0.5 or p.z > Z_MAX + 0.5:
		return ""

	var st := _state_of(game)
	var stage := _stage(st)
	var method := _method(st)

	# 0. Optional dynamic porter Noll (west loading edge, first crossing).
	var porter := Porter.interact(game, use)
	if not porter.is_empty():
		return porter

	# 1. East Bell Winch (completes stage 1 -> stage 2 permanent two-way dry shortcut).
	if _near(p, WINCH, 2.55):
		if stage >= 2:
			if use:
				_sound(game, "bell", WINCH, 0.94)
				_msg(game, "THE BONDED BELL RINGS CLEAR  •  DRY PASSAGE OPEN WEST AND EAST", 3.2)
			return "[ E ] RING THE BONDED BELL"
		if stage == 1:
			if use:
				if _bonded_action(game, "winch"):
					var after_st := _state_of(game)
					_apply_stage(game, room, _stage(after_st), _method(after_st), str(room.last_phase), true)
					_sound(game, "bell", WINCH, 0.82)
					_sound(game, "iron_release", FLOODGATE_POS, 0.95)
					_sound(game, "gate_grind", FLOODGATE_POS, 1.0)
					_banner(game, "BONDED STORES OPEN  •  PERMANENT DRY SHORTCUT", TEAL)
					_msg(game, "THE BELL WINCH LOCKS THE RAFT LEVEL  •  TWO-WAY DRY PASSAGE OPEN", 4.5)
				else:
					_sound(game, "lever", WINCH, 0.6)
					_msg(game, "THE WINCH PAWLS CATCH  •  ENGAGE THE CROSSING FIRST", 2.8)
			return "[ E ] TURN BELL WINCH  •  LOCK DRY PASSAGE"
		if use:
			_sound(game, "lever", WINCH, 0.55)
			_msg(game, "THE YELLOW CHAIN IS SLACK  •  ENGAGE THE CROSSING FROM THE WEIGH HOUSE", 3.2)
		return "BELL WINCH LOCKED  •  ENGAGE CROSSING FIRST"

	# 2. Loud Force Lever (drops south iron gangway; parent alerts patrol).
	if _near(p, FORCE, 2.4):
		if stage >= 2:
			return "FORCE LEVER  •  DRY PASSAGE ALREADY OPEN"
		if stage == 1 and method == "force":
			if use:
				_sound(game, "lever", FORCE, 0.7)
				_msg(game, "GANGWAY ALREADY DROPPED  •  CROSS SOUTH TO THE BELL WINCH", 2.8)
			return "FORCE GANGWAY DROPPED  •  CROSS TO BELL WINCH"
		if use:
			if _bonded_action(game, "force"):
				var after_st := _state_of(game)
				_apply_stage(game, room, _stage(after_st), _method(after_st), str(room.last_phase), true)
				_sound(game, "chain_snap", FORCE, 0.9)
				_sound(game, "impact_deep", GANGWAY_DROPPED_POS, 0.85)
				_sound(game, "alarm", FORCE, 1.05)
				_shake(game, 0.28)
				_banner(game, "FORCE GANGWAY DROPPED  •  WATCH ALERTED", CRIMSON)
				_msg(game, "THE IRON GANGWAY SLAMS DOWN  •  THE CLANG CARRIES TO THE QUAY", 4.2)
		return "[ E ] FORCE GANGWAY  •  LOUD (ALERTS PATROL)"

	# 3. Weight Recall Lever (ALWAYS recalls lost stamped weight to WEIGHT).
	if _near(p, RECALL, 2.4):
		if use:
			_recall_weight(game, room)
		return "[ E ] RECALL STAMPED WEIGHT"

	# 4. Clerk's Bonded Stores Tally / Clue Board.
	if _near(p, CLUE_BOARD, 2.3):
		if use:
			_sound(game, "key_turn", CLUE_BOARD, 1.0)
			_msg(
				game,
				"BONDED STORES TALLY\n"
				+ "1) Grasp [G] the Stamped Weight onto the Scale Pan to wake the 23s Tide Raft.\n"
				+ "2) Cast Frost [RMB] on the raft to lift and hold it solid.\n"
				+ "3) Pull the red Force Lever to drop the south gangway (loud — alerts Watch).",
				6.5
			)
		return "[ E ] READ BONDED STORES TALLY"

	# 5. Contextual guidance prompts on sealed floodgate & scale pan.
	if stage < 2 and _near(p, FLOODGATE_POS, 2.5):
		return "FLOODGATE SEALED  •  TURN THE EAST BELL WINCH"
	if stage == 0 and _near(p, PAN, 2.1):
		return "SCALE PAN  •  GRASP [G] STAMPED WEIGHT HERE"

	return ""


static func freeze(game, col: Object) -> bool:
	if col == null:
		return false
	var room := _room(game)
	if room.is_empty():
		return false
	var raft: Node3D = room.get("raft")
	if not is_instance_valid(raft):
		return false
	var hit_raft := col == raft or (col is Node and raft.is_ancestor_of(col as Node))
	if not hit_raft:
		return false

	var st := _state_of(game)
	var stage := _stage(st)
	var hit_pos := raft.global_position + Vector3.UP * 0.4
	_sound(game, "frost", hit_pos, 1.0)

	if stage >= 2:
		_msg(game, "RAFT LOCKED BY BELL WINCH  •  DRY PASSAGE OPEN", 2.5)
		return true

	var changed := _bonded_action(game, "frost")
	var after_st := _state_of(game)
	var after_stage := _stage(after_st)
	var after_method := _method(after_st)
	if changed or (after_stage == 1 and after_method == "frost"):
		_apply_stage(game, room, after_stage, after_method, str(room.last_phase), true)
		_banner(game, "FROST LOCK  •  TIDE RAFT LIFTED & HELD", ICE)
		_msg(game, "BRINE FREEZES SOLID  •  CROSS THE FROZEN RAFT TO THE BELL WINCH", 4.0)
	return true


static func guide(st: Dictionary) -> Dictionary:
	var stage := _stage(st)
	var method := _method(st)
	if stage >= 2:
		return {"text": "DRY PASSAGE OPEN  •  WEST OR EAST", "target": EAST_EXIT}
	if stage == 1:
		match method:
			"weight":
				return {"text": "RIDE TIDE RAFT  •  TURN BELL WINCH", "target": WINCH}
			"frost":
				return {"text": "CROSS FROZEN RAFT  •  TURN BELL WINCH", "target": WINCH}
			"force":
				return {"text": "CROSS GANGWAY  •  TURN BELL WINCH", "target": WINCH}
			_:
				return {"text": "CROSS STORE  •  TURN THE BELL WINCH", "target": WINCH}
	return {"text": "WEIGH PAN, FROST RAFT, OR FORCE LEVER", "target": PAN}


# =============================================================================
# Materials & Helpers
# =============================================================================

static func _build_materials(game) -> Dictionary:
	var out := {}
	var defaults := {
		"floor": [Color("6e7874"), false],
		"stone": [Color("9ca4a0"), false],
		"dark": [Color("4b5458"), false],
		"basalt": [Color("3a353c"), false],
		"timber": [Color("7a5a3e"), false],
		"iron": [Color("6b7680"), false],
		"brass": [Color("d8ae6c"), false],
		"copper": [Color("4a907d"), false],
		"clay": [Color("88634a"), false],
		"blood": [Color("9e3d32"), false],
		"ember": [Color("ff9244"), true],
		"mana": [Color("45d8ee"), true],
		"ice": [Color("9ef3ff"), true],
	}
	var src: Dictionary = game.get("mats") if game != null and game.get("mats") is Dictionary else {}
	for k: String in defaults:
		if src.has(k) and src[k] is Material:
			out[k] = src[k]
		else:
			var spec: Array = defaults[k]
			out[k] = _make_flat_mat(spec[0], spec[1])

	# Signature yellow hoist chain material linking all stations.
	var chain_mat := StandardMaterial3D.new()
	chain_mat.albedo_color = YELLOW
	chain_mat.metallic = 0.56
	chain_mat.roughness = 0.34
	chain_mat.emission_enabled = true
	chain_mat.emission = Color("d89a14")
	chain_mat.emission_energy_multiplier = 0.35
	out["yellow_chain"] = chain_mat

	# Translucent brine-ice ramp material for Frost solution.
	var frost_mat := StandardMaterial3D.new()
	frost_mat.albedo_color = Color(0.62, 0.94, 1.0, 0.88)
	frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_mat.roughness = 0.1
	frost_mat.metallic = 0.15
	frost_mat.emission_enabled = true
	frost_mat.emission = Color("54d9f2")
	frost_mat.emission_energy_multiplier = 0.85
	out["frost_ramp"] = frost_mat

	# Brine water shader material for the Flooded Store basin.
	var brine_mat := ShaderMaterial.new()
	brine_mat.shader = BRINE_SHADER
	brine_mat.set_shader_parameter("surge", 0.0)
	brine_mat.set_shader_parameter("frost_mix", 0.0)
	out["brine"] = brine_mat

	return out


static func _make_flat_mat(col: Color, glow: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.65
	if glow:
		mat.emission_enabled = true
		mat.emission = col
		mat.emission_energy_multiplier = 1.2
	return mat


static func _sign(parent: Node3D, pos: Vector3, yaw: float, text: String, tint: Color, plate_mat: Material = null, size := 34) -> Label3D:
	if plate_mat != null:
		var width := clampf(float(text.length()) * 0.11 + 0.5, 1.6, 4.4)
		var plate := L.box(parent, "stores_sign_plate", pos - Vector3.BACK.rotated(Vector3.UP, yaw) * 0.055, Vector3(width, 0.44, 0.08), plate_mat, false)
		plate.rotation.y = yaw
	var label := Label3D.new()
	label.position = pos
	label.rotation.y = yaw
	label.text = text
	label.font_size = size
	label.pixel_size = 0.0046
	label.outline_size = 7
	label.modulate = tint
	parent.add_child(label)
	return label


static func _rail(parent: Node3D, a: Vector3, b: Vector3, mats: Dictionary, solid := true) -> void:
	var span := b - a
	var length := span.length()
	if length < 0.05:
		return
	var yaw := atan2(span.x, span.z)
	var bar := L.box(parent, "stores_rail", (a + b) * 0.5 + Vector3.UP * 0.95, Vector3(0.11, 0.12, length), mats.brass, solid)
	bar.rotation.y = yaw
	var mid := L.box(parent, "stores_midrail", (a + b) * 0.5 + Vector3.UP * 0.48, Vector3(0.08, 0.08, length), mats.iron, false)
	mid.rotation.y = yaw
	var posts := maxi(1, ceili(length / 1.8))
	for i in range(posts + 1):
		var p := a.lerp(b, float(i) / float(posts))
		L.box(parent, "stores_post", p + Vector3.UP * 0.5, Vector3(0.09, 1.0, 0.09), mats.iron, false)


static func _pulley(parent: Node3D, pos: Vector3, axis_x: bool, mats: Dictionary) -> Node3D:
	var holder := Node3D.new()
	holder.name = "stores_pulley"
	holder.position = pos
	parent.add_child(holder)
	L.box(holder, "bracket", Vector3.UP * 0.34, Vector3(0.16, 0.68, 0.16), mats.iron, false)
	var wheel := L.cylinder(holder, "sheave", Vector3.ZERO, 0.28, 0.14, mats.brass, false, 14)
	if axis_x:
		wheel.rotation.z = PI * 0.5
	else:
		wheel.rotation.x = PI * 0.5
	var rim := L.cylinder(holder, "sheave_rim", Vector3.ZERO, 0.32, 0.05, mats.yellow_chain, false, 14)
	if axis_x:
		rim.rotation.z = PI * 0.5
	else:
		rim.rotation.x = PI * 0.5
	return holder


static func _drum(parent: Node3D, center: Vector3, radius: float, mats: Dictionary) -> Node3D:
	var wheel := Node3D.new()
	wheel.name = "stores_winch_drum"
	wheel.position = center
	parent.add_child(wheel)
	L.cylinder(wheel, "hub", Vector3.ZERO, radius * 0.28, 0.66, mats.brass, false, 12).rotation.x = PI * 0.5
	L.cylinder(wheel, "barrel", Vector3.ZERO, radius * 0.65, 0.44, mats.yellow_chain, false, 14).rotation.x = PI * 0.5
	var rim := MeshInstance3D.new()
	var mesh := TorusMesh.new()
	mesh.outer_radius = radius
	mesh.inner_radius = radius * 0.80
	rim.mesh = mesh
	rim.rotation.x = PI * 0.5
	rim.material_override = mats.copper
	wheel.add_child(rim)
	for i in 6:
		var a := float(i) * PI / 6.0
		L.box(wheel, "spoke", Vector3.ZERO, Vector3(radius * 1.9, 0.09, 0.12), mats.iron, false).rotation.z = a
	return wheel


static func _set_assembly_solid(node: Node, solid: bool) -> void:
	if node is CollisionObject3D:
		(node as CollisionObject3D).collision_layer = L.LAYER_WORLD if solid else 0
	for child in node.get_children():
		_set_assembly_solid(child, solid)


# =============================================================================
# Architecture: Enclosed Shell Strictly Inside x -60..-20, z 20..38, y -2.2..6.8
# =============================================================================

static func _build_shell(root: Node3D, mats: Dictionary) -> void:
	# Floors: Room 1 + West Quay (-60..-43.5), Room 2 Sump (-44..-31 at y -1.6), Room 3 (-31.5..-20).
	L.slab(root, "stores_west_floor", Rect2(-60.0, 20.0, 16.5, 18.0), 0.0, mats.floor, 0.7)
	L.slab(root, "stores_sump_floor", Rect2(-44.0, 20.0, 13.0, 18.0), SUMP_Y, mats.basalt, 0.6)
	L.slab(root, "stores_east_floor", Rect2(-31.5, 20.0, 11.5, 18.0), 0.0, mats.floor, 0.7)

	# Sump retaining walls below west quay and east threshold so no slab undersides show.
	L.box(root, "stores_west_quay_face", Vector3(-43.75, -0.8, 29.0), Vector3(0.5, 1.6, 17.6), mats.basalt)
	L.box(root, "stores_east_quay_face", Vector3(-31.25, -0.8, 29.0), Vector3(0.5, 1.6, 17.6), mats.basalt)
	# Subtle brass center runner along z 29 on west & east floors (flush, never blocks hatches).
	L.box(root, "stores_west_runner", Vector3(-49.2, 0.015, 29.0), Vector3(11.0, 0.03, 0.22), mats.brass, false)
	L.box(root, "stores_east_runner", Vector3(-28.4, 0.015, 29.0), Vector3(6.2, 0.03, 0.22), mats.brass, false)

	# Outer perimeter enclosure walls (x -60..-20, z 20..38, y -2.0..6.8).
	L.box(root, "stores_wall_west", Vector3(-59.75, 2.4, 29.0), Vector3(0.5, 8.8, 18.0), mats.dark)
	L.box(root, "stores_wall_east", Vector3(-20.25, 2.4, 29.0), Vector3(0.5, 8.8, 18.0), mats.dark)
	L.box(root, "stores_wall_north", Vector3(-40.0, 2.4, 20.25), Vector3(40.0, 8.8, 0.5), mats.dark)
	L.box(root, "stores_wall_south", Vector3(-40.0, 2.4, 37.75), Vector3(40.0, 8.8, 0.5), mats.dark)

	# Enclosed roof slab (y 6.2..6.8, strictly below hollow_skyline overhead roofs).
	L.box(root, "stores_roof", Vector3(-40.0, 6.5, 29.0), Vector3(40.0, 0.6, 18.0), mats.basalt)

	# Interior timber & iron roof rafters plus wall pilasters.
	for rx: float in [-56.0, -51.5, -47.0, -42.5, -37.5, -32.5, -27.5, -23.0]:
		L.box(root, "stores_ceiling_beam", Vector3(rx, CEIL_Y - 0.18, 29.0), Vector3(0.45, 0.36, 17.2), mats.timber, false)
		L.box(root, "stores_beam_cap", Vector3(rx, CEIL_Y - 0.38, 29.0), Vector3(0.50, 0.06, 17.2), mats.brass, false)
		for sz: float in [20.65, 37.35]:
			L.box(root, "stores_pilaster", Vector3(rx, 2.9, sz), Vector3(0.55, 6.4, 0.38), mats.stone, false)

	# Partition 1: West Weigh House -> Central Flooded Store at x = -47.0.
	L.box(root, "stores_p1_north", Vector3(-47.0, 3.1, 22.45), Vector3(0.6, 6.2, 3.9), mats.basalt)
	L.box(root, "stores_p1_south", Vector3(-47.0, 3.1, 36.25), Vector3(0.6, 6.2, 2.5), mats.basalt)
	L.box(root, "stores_p1_header", Vector3(-47.0, 5.4, 29.7), Vector3(0.6, 1.6, 10.6), mats.basalt)
	for pz: float in [26.3, 31.7]:
		L.box(root, "stores_p1_pier", Vector3(-47.0, 2.3, pz), Vector3(0.72, 4.6, 0.48), mats.stone)
		L.box(root, "stores_p1_trim", Vector3(-47.0, 4.55, pz), Vector3(0.84, 0.18, 0.60), mats.brass, false)
	L.box(root, "stores_p1_beam_trim", Vector3(-47.0, 4.58, 29.7), Vector3(0.76, 0.14, 10.6), mats.brass, false)
	_sign(root, Vector3(-47.38, 4.95, 29.0), -PI * 0.5, "FLOODED STORE  ·  23s TIDE / FROST [RMB]", TEAL, mats.iron)
	_sign(root, Vector3(-46.62, 4.95, 29.0), PI * 0.5, "WEST WEIGH HOUSE  ·  RETURN HATCH", AMBER, mats.iron)

	# Partition 2: Central Flooded Store -> East Bell Winch at x = -31.5.
	L.box(root, "stores_p2_north", Vector3(-31.5, 2.3, 23.55), Vector3(0.65, 7.8, 6.1), mats.basalt)
	L.box(root, "stores_p2_south", Vector3(-31.5, 2.3, 36.15), Vector3(0.65, 7.8, 2.7), mats.basalt)
	L.box(root, "stores_p2_spandrel", Vector3(-31.5, 5.8, 30.7), Vector3(0.65, 0.8, 8.2), mats.basalt)
	L.box(root, "stores_p2_gangway_apron", Vector3(-31.5, 0.45, 33.0), Vector3(0.65, 4.1, 3.6), mats.basalt)
	L.box(root, "stores_p2_gate_lintel", Vector3(-31.5, 2.65, 28.9), Vector3(0.72, 0.30, 4.6), mats.stone)
	L.box(root, "stores_p2_upper_mullion", Vector3(-31.5, 4.1, 31.7), Vector3(0.65, 2.6, 0.50), mats.stone)
	L.box(root, "stores_p2_upper_trim", Vector3(-31.5, 5.36, 30.7), Vector3(0.78, 0.14, 8.2), mats.brass, false)
	L.box(root, "stores_p2_sill_trim", Vector3(-31.5, 2.78, 30.7), Vector3(0.78, 0.08, 8.2), mats.brass, false)
	_sign(root, Vector3(-31.92, 5.55, 29.0), -PI * 0.5, "EAST BELL WINCH  ·  UPPER DECK", AMBER, mats.iron)
	_sign(root, Vector3(-31.12, 4.95, 29.0), PI * 0.5, "FLOODED STORE  ·  WEST WEIGH HOUSE", TEAL, mats.iron)


# =============================================================================
# Room 1: West Weigh House (-59.5 .. -47.0)
# =============================================================================

static func _build_weigh_house(game, root: Node3D, mats: Dictionary, room: Dictionary, stage: int, method: String) -> void:
	# Decorative bonded crates tucked strictly along far north/south margins (clear of -58/-56, z 29).
	for spec: Array in [
		[Vector3(-58.2, 0.55, 21.8), Vector3(1.1, 1.1, 1.1), 0.12],
		[Vector3(-56.6, 0.45, 21.7), Vector3(0.9, 0.9, 0.9), -0.2],
		[Vector3(-58.2, 0.55, 36.2), Vector3(1.1, 1.1, 1.1), -0.15],
		[Vector3(-49.2, 0.55, 21.8), Vector3(1.0, 1.1, 1.0), 0.08],
	]:
		var c := L.box(root, "stores_bonded_crate", spec[0], spec[1], mats.timber)
		c.rotation.y = float(spec[2])
		L.box(c, "crate_band", Vector3.ZERO, (spec[1] as Vector3) + Vector3(0.05, -0.78, 0.05), mats.iron, false)

	# Clerk's Bonded Stores Tally / Clue Board (north wall, clearly readable from Weigh House).
	var board := Node3D.new()
	board.name = "stores_clue_board"
	board.position = CLUE_BOARD
	root.add_child(board)
	L.box(board, "lectern", Vector3(0.0, 0.58, 0.0), Vector3(1.1, 1.16, 0.55), mats.timber)
	L.box(board, "tally_slate", Vector3(0.0, 1.55, -0.18), Vector3(2.3, 0.92, 0.10), mats.iron, false)
	L.box(board, "tally_frame", Vector3(0.0, 1.55, -0.22), Vector3(2.44, 1.04, 0.08), mats.brass, false)
	_sign(board, Vector3(0.0, 1.66, -0.10), 0.0, "BONDED STORES TALLY  ·  [ E ] READ", AMBER, null, 28)
	_sign(board, Vector3(0.0, 1.38, -0.10), 0.0, "WEIGH PAN  /  FROST RAFT  /  FORCE GANGWAY", TEAL, null, 24)

	# Scale Pan Station at PAN = (-51.6, 0.0, 25.2).
	L.cylinder(root, "stores_pan_ring", PAN + Vector3.UP * 0.03, 1.36, 0.06, mats.brass, false, 24)
	var plate := L.cylinder(root, "stores_pan_plate", PAN + Vector3.UP * 0.07, 1.16, 0.05, mats.dark, false, 24)
	room["pan_plate"] = plate
	room["pan_plate_mesh"] = plate.get_child(0)
	for corner: Vector2 in [Vector2(-0.56, -0.56), Vector2(0.56, -0.56), Vector2(-0.56, 0.56), Vector2(0.56, 0.56)]:
		L.box(plate, "pan_rivet", Vector3(corner.x, 0.03, corner.y), Vector3(0.14, 0.03, 0.14), mats.copper, false)

	# Overhead scale balance yoke & brass dial needle above PAN.
	var balance_beam := Node3D.new()
	balance_beam.name = "stores_balance_beam"
	balance_beam.position = Vector3(PAN.x, 4.35, PAN.z)
	root.add_child(balance_beam)
	L.box(balance_beam, "beam_arm", Vector3.ZERO, Vector3(2.2, 0.18, 0.22), mats.brass, false)
	L.cylinder(balance_beam, "beam_pivot", Vector3.ZERO, 0.22, 0.34, mats.iron, false, 12).rotation.x = PI * 0.5
	L.hanging_chain(balance_beam, Vector3(-0.95, 0.0, 0.0), Vector3(-0.95, -1.65, 0.0), 0.07, mats.yellow_chain)
	L.cylinder(balance_beam, "counter_bob", Vector3(-0.95, -1.85, 0.0), 0.28, 0.48, mats.iron, false, 10)
	room["balance_beam"] = balance_beam

	room["pan_label"] = _sign(root, PAN + Vector3(0.0, 2.35, -1.25), 0.0, "SCALE PAN  ·  PLACE STAMPED WEIGHT [G]", AMBER, mats.iron, 30)
	var pan_conduit := L.add_floor_conduit(
		root,
		PackedVector3Array([PAN + Vector3(1.3, 0.0, 0.0), Vector3(-47.6, 0.0, PAN.z), Vector3(-47.6, 0.0, 29.0), Vector3(-43.6, 0.0, 29.0)]),
		mats.copper,
		mats.mana,
		0.18
	)
	room["pan_conduit"] = pan_conduit

	# Low wooden cargo pallet under WEIGHT home position.
	L.box(root, "stores_weight_pallet", Vector3(WEIGHT.x, 0.03, WEIGHT.z), Vector3(1.5, 0.06, 1.5), mats.timber, false)
	L.box(root, "stores_weight_rim", Vector3(WEIGHT.x, 0.04, WEIGHT.z), Vector3(1.56, 0.03, 1.56), mats.yellow_chain, false)
	_sign(root, Vector3(WEIGHT.x, 1.95, WEIGHT.z + 1.15), PI, "STAMPED WEIGHT  ·  GRASP [G]", YELLOW, mats.iron, 28)

	# Stamped Bonded Weight RigidBody3D (exposed in root.get_meta("bonded_stores").weight).
	var weight_start := (PAN + Vector3.UP * 0.56) if (stage >= 1 and method == "weight") else WEIGHT
	var weight := _build_stamped_weight(game, root, weight_start, mats)
	room["weight"] = weight

	# Weight Recall Lever at RECALL = (-55.4, 0.0, 34.8).
	var recall_lever := L.lever(root, "stores_recall_lever", RECALL, mats.iron, mats.brass, "[ E ] RECALL STAMPED WEIGHT")
	recall_lever.rotation.y = PI
	_sign(root, RECALL + Vector3(0.0, 2.05, 0.65), PI, "RECALL WEIGHT", YELLOW, mats.iron, 30)
	room["recall_arm"] = recall_lever.get_meta("lever_arm")

	# Loud Force Lever at FORCE = (-48.4, 0.0, 33.4).
	var force_lever := L.lever(root, "stores_force_lever", FORCE, mats.blood, mats.brass, "[ E ] FORCE GANGWAY  •  LOUD")
	force_lever.rotation.y = -PI * 0.5
	L.box(force_lever, "force_warning_stripe", Vector3(0.0, 0.55, 0.37), Vector3(0.55, 0.22, 0.04), mats.ember, false)
	room["force_arm"] = force_lever.get_meta("lever_arm")
	room["force_label"] = _sign(root, FORCE + Vector3(0.0, 2.15, 0.0), -PI * 0.5, "FORCE GANGWAY  ·  LOUD", CRIMSON, mats.iron, 30)


static func _build_stamped_weight(game, root: Node3D, pos: Vector3, mats: Dictionary) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = "bonded_stamped_weight"
	body.position = pos
	body.mass = 4.5
	body.linear_damp = 2.6
	body.angular_damp = 4.0
	body.axis_lock_angular_x = true
	body.axis_lock_angular_z = true
	body.collision_layer = L.LAYER_PUSHABLE
	body.collision_mask = L.LAYER_WORLD | L.LAYER_ENEMY | L.LAYER_PUSHABLE | L.LAYER_PLAYER
	if game != null and game.get("stone_physics_mat") != null:
		body.physics_material_override = game.stone_physics_mat
	root.add_child(body)

	var sz := Vector3(1.04, 1.04, 1.04)
	var vis := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = sz
	vis.mesh = mesh
	vis.material_override = mats.copper
	body.add_child(vis)

	# Heavy brass customs straps, top lifting ring, and stamped diamond seals.
	L.box(body, "weight_band_mid", Vector3.ZERO, Vector3(1.10, 0.16, 1.10), mats.yellow_chain, false)
	L.cylinder(body, "weight_lug", Vector3(0.0, 0.56, 0.0), 0.18, 0.12, mats.brass, false, 12)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.13
	torus.outer_radius = 0.20
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.72, 0.0)
	ring.rotation.x = PI * 0.5
	ring.material_override = mats.yellow_chain
	body.add_child(ring)
	for side: float in [-1.0, 1.0]:
		var s_z := L.box(body, "stamp_z", Vector3(0.0, 0.0, side * 0.54), Vector3(0.40, 0.40, 0.04), mats.brass, false)
		s_z.rotation.z = PI * 0.25
		var s_x := L.box(body, "stamp_x", Vector3(side * 0.54, 0.0, 0.0), Vector3(0.04, 0.40, 0.40), mats.brass, false)
		s_x.rotation.x = PI * 0.25

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	body.set_meta("pushable_block", true)
	body.set_meta("id", "bonded_stores_weight")
	body.set_meta("interact_hint", "STAMPED WEIGHT  •  GRASP [G] ONTO SCALE PAN")
	if game != null and game.get("pushable_blocks") is Array:
		game.pushable_blocks.append(body)
	return body


# =============================================================================
# Room 2: Central Flooded Store (-47.0 .. -31.5)
# =============================================================================

static func _build_flooded_store(_game, root: Node3D, mats: Dictionary, room: Dictionary, stage: int, method: String) -> void:
	# Twin Safe Recovery Stairs climbing out of the flooded sump back up to West Quay (y 0).
	L.staircase(root, "stores_recovery_stair_n", Vector3(-39.6, SUMP_Y, 22.0), Vector3(-43.5, 0.0, 22.0), 2.2, mats.stone, mats.iron)
	L.staircase(root, "stores_recovery_stair_s", Vector3(-39.6, SUMP_Y, 36.2), Vector3(-43.5, 0.0, 36.2), 2.0, mats.stone, mats.iron)
	_sign(root, Vector3(-40.5, 0.35, 20.68), 0.0, "RECOVERY STAIR  ↑  WEIGH HOUSE", TEAL, mats.iron, 26)
	_sign(root, Vector3(-40.5, 0.35, 37.32), PI, "RECOVERY STAIR  ↑  WEIGH HOUSE", TEAL, mats.iron, 26)

	# Low brass safety bollards along West Quay edge (leaving raft, frost ramp, gangway & stairs clear).
	for bz: float in [23.8, 31.6, 34.7]:
		L.cylinder(root, "stores_quay_bollard", Vector3(-43.8, 0.35, bz), 0.16, 0.7, mats.brass, true, 10)

	# Flooded Store Brine Water Plane (custom stores_brine.gdshader).
	var water := MeshInstance3D.new()
	water.name = "stores_brine_water"
	var wmesh := PlaneMesh.new()
	wmesh.size = Vector2(12.2, 17.2)
	wmesh.subdivide_width = 16
	wmesh.subdivide_depth = 16
	water.mesh = wmesh
	water.material_override = mats.brine
	water.position = Vector3(-37.5, float(room.water_y), 29.0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	room["water"] = water

	# Brine mist jets along sump flanks (emit on tide warning/rise).
	for jx: float in [-41.0, -37.5, -34.0]:
		var jet := L.add_steam_jet(root, Vector3(jx, -0.95, 24.0), Vector3.UP, Color(0.45, 0.90, 0.96, 0.45))
		jet.emitting = false
		room.mist_jets.append(jet)

	# Tide Raft AnimatableBody3D (exposed in root.get_meta("bonded_stores").raft).
	var raft := AnimatableBody3D.new()
	raft.name = "bonded_tide_raft"
	raft.position = Vector3(RAFT_X, float(room.raft_y), RAFT_Z)
	raft.sync_to_physics = true
	raft.collision_layer = L.LAYER_WORLD
	raft.collision_mask = 0
	root.add_child(raft)
	room["raft"] = raft

	var rcol := CollisionShape3D.new()
	var rshape := BoxShape3D.new()
	rshape.size = Vector3(11.6, 0.34, 4.2)
	rcol.shape = rshape
	rcol.position = Vector3(0.0, -0.17, 0.0)
	raft.add_child(rcol)

	# Timber deck planks, iron pontoons, brass gunwales, and frost-hit collar posts.
	for i in 12:
		var px := -5.3 + float(i) * 0.964
		var plank := L.box(raft, "raft_plank_%d" % i, Vector3(px, -0.17, 0.0), Vector3(0.90, 0.34, 4.16), mats.timber, false)
		room.raft_deck_meshes.append(plank.get_child(0))
	for sz: float in [-1.96, 1.96]:
		L.box(raft, "raft_rail_trim", Vector3(0.0, -0.02, sz), Vector3(11.64, 0.10, 0.16), mats.brass, false)
		L.box(raft, "raft_pontoon", Vector3(0.0, -0.44, sz * 0.88), Vector3(11.2, 0.24, 0.45), mats.iron, false)
	for sx: float in [-4.8, 4.8]:
		for sz: float in [-1.85, 1.85]:
			L.cylinder(raft, "raft_cleat", Vector3(sx, 0.18, sz), 0.13, 0.36, mats.yellow_chain, false, 10)
	# Small frost-crystal rim accents visible when method == "frost".
	for sx: float in [-4.0, 0.0, 4.0]:
		for sz: float in [-2.05, 2.05]:
			var icicle := L.cone(raft, "raft_frost_crystal", Vector3(sx, -0.58, sz), 0.04, 0.22, 0.72, mats.ice, 5)
			icicle.visible = false
			room.raft_frost_nodes.append(icicle)

	# Raft status beacon post (low and out of center walking path, along north edge of raft).
	L.cylinder(raft, "raft_mast", Vector3(0.0, 0.92, -1.92), 0.08, 1.84, mats.brass, false, 10)
	var raft_lamp := L.cylinder(raft, "raft_beacon", Vector3(0.0, 1.88, -1.92), 0.18, 0.26, mats.ember, false, 10)
	room["raft_beacon_mesh"] = raft_lamp.get_child(0)
	room["raft_label"] = _sign(raft, Vector3(0.0, 1.45, -1.78), 0.0, "TIDE RAFT  ·  LOCKED", AMBER, mats.iron, 28)
	raft.set_meta("interact_hint", "TIDE RAFT  •  WEIGH PAN OR FROST [RMB] TO LIFT")

	# Dynamic yellow hoist chains from overhead sheaves (y 5.1) down to the raft's 4 cleats.
	for sx: float in [-4.8, 4.8]:
		for sz: float in [-1.85, 1.85]:
			var hc := L.cylinder(root, "raft_hoist_chain", Vector3(RAFT_X + sx, 3.0, RAFT_Z + sz), 0.055, 1.0, mats.yellow_chain, false, 8)
			room.raft_chains.append(hc)

	# Solution B: Crystalline Brine-Ice Ramp along north flank (z 24.4..26.6), active when stage==1 & frost.
	var frost_ramp := Node3D.new()
	frost_ramp.name = "stores_frost_ramp"
	root.add_child(frost_ramp)
	var ramp_run := 5.6
	var ramp_len := sqrt(ramp_run * ramp_run + UPPER_Y * UPPER_Y)
	var ramp_angle := atan2(UPPER_Y, ramp_run)
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "frost_ramp_slope"
	ramp_body.position = Vector3(-43.5 + ramp_run * 0.5, UPPER_Y * 0.5, 25.5)
	ramp_body.rotation.z = ramp_angle
	ramp_body.collision_layer = L.LAYER_WORLD
	ramp_body.collision_mask = 0
	frost_ramp.add_child(ramp_body)
	var fr_vis := MeshInstance3D.new()
	var fr_mesh := BoxMesh.new()
	fr_mesh.size = Vector3(ramp_len + 0.04, 0.28, 2.2)
	fr_vis.mesh = fr_mesh
	fr_vis.position = Vector3(0.0, -0.14, 0.0)
	fr_vis.material_override = mats.frost_ramp
	ramp_body.add_child(fr_vis)
	var fr_col := CollisionShape3D.new()
	var fr_shape := BoxShape3D.new()
	fr_shape.size = Vector3(ramp_len + 0.04, 0.28, 2.2)
	fr_col.shape = fr_shape
	fr_col.position = Vector3(0.0, -0.14, 0.0)
	ramp_body.add_child(fr_col)
	# Top ice bridge shelf stepping seamlessly onto the frozen raft's north edge (z 26.9, y 2.8).
	L.slab(frost_ramp, "frost_ramp_landing", Rect2(-37.9, 24.4, 2.5, 2.7), UPPER_Y, mats.frost_ramp, 0.28)
	for ic_x: float in [-41.8, -39.5, -37.0]:
		L.cone(frost_ramp, "ice_pillar", Vector3(ic_x, 0.0, 24.5), 0.32, 0.14, 3.2, mats.ice, 6)
	_sign(frost_ramp, Vector3(-41.2, 2.1, 24.35), 0.0, "FROZEN BRINE RAMP", ICE, mats.iron, 26)
	room["frost_ramp"] = frost_ramp

	# Solution C: Heavy Iron Force Gangway along south bay (z 33.4, width 2.2m).
	var gangway := StaticBody3D.new()
	gangway.name = "stores_force_gangway"
	gangway.collision_layer = L.LAYER_WORLD
	gangway.collision_mask = 0
	var gw_dropped := stage >= 1 and method == "force"
	gangway.position = GANGWAY_DROPPED_POS if gw_dropped else GANGWAY_STOWED_POS
	gangway.rotation.z = GANGWAY_DROPPED_ROT_Z if gw_dropped else 0.0
	root.add_child(gangway)
	var gw_len := sqrt(11.7 * 11.7 + UPPER_Y * UPPER_Y) + 0.04
	var gw_vis := MeshInstance3D.new()
	var gw_mesh := BoxMesh.new()
	gw_mesh.size = Vector3(gw_len, 0.28, 2.2)
	gw_vis.mesh = gw_mesh
	gw_vis.position = Vector3(0.0, -0.14, 0.0)
	gw_vis.material_override = mats.iron
	gangway.add_child(gw_vis)
	var gw_col := CollisionShape3D.new()
	var gw_shape := BoxShape3D.new()
	gw_shape.size = Vector3(gw_len, 0.28, 2.2)
	gw_col.shape = gw_shape
	gw_col.position = Vector3(0.0, -0.14, 0.0)
	gangway.add_child(gw_col)
	for side: float in [-1.0, 1.0]:
		L.box(gangway, "gw_chord", Vector3(0.0, 0.02, side * 1.04), Vector3(gw_len, 0.16, 0.14), mats.blood, false)
		L.box(gangway, "gw_rail", Vector3(0.0, 0.85, side * 1.04), Vector3(gw_len - 0.6, 0.08, 0.08), mats.brass, false)
	for rx: float in [-4.5, -2.25, 0.0, 2.25, 4.5]:
		L.box(gangway, "gw_rib", Vector3(rx, -0.02, 0.0), Vector3(0.14, 0.08, 2.12), mats.brass, false)
	gangway.set_meta("interact_hint", "IRON GANGWAY  •  RELEASED BY FORCE LEVER")
	room["gangway"] = gangway

	# Stage 2 Dry Shortcut Apron Plates bridging the 0.2m seams at West Quay (-43.4) & East Threshold (-31.6).
	for ax: float in [-43.4, -31.6]:
		var apron := L.box(root, "stores_dry_apron", Vector3(ax, -0.03, RAFT_Z), Vector3(0.65, 0.08, 4.2), mats.brass, true) as StaticBody3D
		room.dry_aprons.append(apron)

	# Watertight Lower Floodgate at x = -31.5 (slides north into solid wall pocket at stage 2).
	var gate := L.box(
		root,
		"stores_lower_floodgate",
		Vector3(-31.5, 1.25, GATE_OPEN_Z if stage >= 2 else GATE_CLOSED_Z),
		Vector3(0.36, 2.5, 4.6),
		mats.iron,
		true
	) as StaticBody3D
	for dz: float in [-1.7, -0.85, 0.0, 0.85, 1.7]:
		L.box(gate, "gate_rib", Vector3(0.0, 0.0, dz), Vector3(0.46, 2.5, 0.10), mats.brass, false)
	L.box(gate, "gate_seal_diamond", Vector3(-0.22, 0.0, 0.0), Vector3(0.06, 0.65, 0.65), mats.yellow_chain, false).rotation.x = PI * 0.25
	gate.set_meta("interact_hint", "FLOODGATE SEALED  •  TURN THE EAST BELL WINCH")
	room["floodgate"] = gate
	room["gate_sign"] = _sign(root, Vector3(-31.92, 2.35, 29.0), -PI * 0.5, "SEALED  ·  TURN BELL WINCH", AMBER, mats.iron, 26)


# =============================================================================
# Room 3: East Bell Winch (-31.5 .. -20.5)
# =============================================================================

static func _build_bell_winch(_game, root: Node3D, mats: Dictionary, room: Dictionary, stage: int) -> void:
	# East Upper Crossing Balcony (y 2.8, bottom y 2.5 -> 2.5m clear headroom above y 0 shortcut).
	L.slab(root, "stores_east_balcony", Rect2(-31.8, 23.0, 2.8, 12.0), UPPER_Y, mats.stone, 0.3)
	for cz: float in [23.3, 25.8, 32.0, 34.7]:
		L.cylinder(root, "stores_balcony_col", Vector3(-29.25, 1.25, cz), 0.20, 2.5, mats.iron, true, 10)
	_rail(root, Vector3(-29.08, UPPER_Y, 25.4), Vector3(-29.08, UPPER_Y, 34.92), mats, true)
	_rail(root, Vector3(-31.5, UPPER_Y, 34.92), Vector3(-29.08, UPPER_Y, 34.92), mats, true)
	_rail(root, Vector3(-31.5, UPPER_Y, 23.08), Vector3(-29.08, UPPER_Y, 23.08), mats, true)

	# Smooth descent staircase along north wall (z 23.1..25.3), completely clear of (-24,0,29) & (-22,0,29).
	L.staircase(root, "stores_east_stair", Vector3(-24.2, 0.0, 24.2), Vector3(-29.1, UPPER_Y, 24.2), 2.2, mats.stone, mats.iron)

	# Bell Winch Assembly at WINCH = (-27.2, 0.0, 33.4).
	var station := Node3D.new()
	station.name = "stores_bell_winch"
	station.position = WINCH
	root.add_child(station)
	L.cylinder(station, "winch_dais", Vector3(0.0, 0.07, 0.0), 1.45, 0.14, mats.stone, false, 10)
	L.cylinder(station, "winch_rim", Vector3(0.0, 0.15, 0.0), 1.32, 0.05, mats.brass, false, 10)
	for sx: float in [-0.72, 0.72]:
		L.box(station, "winch_frame", Vector3(sx, 1.15, 0.0), Vector3(0.24, 2.2, 0.65), mats.iron)
		L.cylinder(station, "winch_post", Vector3(sx, 2.65, 0.0), 0.12, 1.4, mats.brass, false, 10)
	L.box(station, "winch_yoke", Vector3(0.0, 3.35, 0.0), Vector3(1.85, 0.24, 0.42), mats.brass, false)
	L.hanging_chain(station, Vector3(0.0, 3.25, 0.0), Vector3(0.0, 2.68, 0.0), 0.06, mats.yellow_chain)
	L.cone(station, "winch_bell", Vector3(0.0, 2.35, 0.0), 0.48, 0.20, 0.72, mats.brass, 14)
	L.cylinder(station, "winch_bell_lip", Vector3(0.0, 1.98, 0.0), 0.52, 0.10, mats.copper, false, 14)
	var drum := _drum(station, Vector3(0.0, 1.12, 0.0), 0.68, mats)
	drum.rotation.y = PI * 0.5
	room["winch_drum"] = drum

	var winch_gem := L.cylinder(station, "winch_status_gem", Vector3(0.0, 3.68, 0.0), 0.20, 0.30, mats.mana if stage >= 2 else mats.ember, false, 12)
	room["winch_gem"] = winch_gem.get_child(0)
	room["winch_label"] = _sign(root, WINCH + Vector3(0.0, 4.18, -0.15), PI, "BELL WINCH  ·  LOCK DRY PASSAGE", AMBER, mats.iron, 30)

	# Floor conduit linking Bell Winch to the Lower Floodgate.
	var winch_conduit := L.add_floor_conduit(
		root,
		PackedVector3Array([WINCH + Vector3(0.0, 0.0, -1.35), Vector3(WINCH.x, 0.0, 29.0), Vector3(-31.2, 0.0, 29.0)]),
		mats.copper,
		mats.mana,
		0.18
	)
	room["winch_conduit"] = winch_conduit


# =============================================================================
# Continuous Yellow Chain Visually Linking All Stations
# =============================================================================

static func _build_yellow_chain_network(root: Node3D, mats: Dictionary, room: Dictionary) -> void:
	var cmat: Material = mats.yellow_chain
	var h := 5.10

	# Overhead pulley sheaves along the continuous yellow chain trunk.
	var sheaves := [
		[Vector3(RECALL.x, h, RECALL.z), false],
		[Vector3(WEIGHT.x, h, WEIGHT.z), false],
		[Vector3(PAN.x, h, PAN.z), false],
		[Vector3(-48.4, h, 29.0), true],
		[Vector3(FORCE.x, h, FORCE.z), false],
		[Vector3(-42.3, h, 29.0), true],
		[Vector3(-32.7, h, 29.0), true],
		[Vector3(-27.2, h, 29.0), true],
		[Vector3(WINCH.x, h, WINCH.z), false],
	]
	for spec: Array in sheaves:
		var p: Vector3 = spec[0]
		_pulley(root, p, bool(spec[1]), mats)
		var b := L.cylinder(root, "chain_beacon", p + Vector3.DOWN * 0.34, 0.10, 0.10, mats.ember, false, 8)
		room.chain_beacons.append(b.get_child(0))

	# Chain segments linking every station across all three rooms.
	var spans := [
		# Recall lever -> overhead -> Weight hoist -> Weigh House trunk
		[RECALL + Vector3(0.0, 1.15, 0.0), Vector3(RECALL.x, h, RECALL.z)],
		[Vector3(RECALL.x, h, RECALL.z), Vector3(WEIGHT.x, h, WEIGHT.z)],
		[Vector3(WEIGHT.x, h, WEIGHT.z), Vector3(-48.4, h, 29.0)],
		# Scale Pan balance beam -> overhead -> Weigh House trunk
		[Vector3(PAN.x, 4.42, PAN.z), Vector3(PAN.x, h, PAN.z)],
		[Vector3(PAN.x, h, PAN.z), Vector3(-48.4, h, 29.0)],
		# Force lever -> overhead -> hanging iron gangway catch
		[FORCE + Vector3(0.0, 1.15, 0.0), Vector3(FORCE.x, h, FORCE.z)],
		[Vector3(FORCE.x, h, FORCE.z), Vector3(-48.4, h, 29.0)],
		[Vector3(FORCE.x, h, FORCE.z), Vector3(-37.5, h, GANGWAY_Z)],
		# Main central spine through Weigh House -> Flooded Store Raft Pulleys -> East Bell Winch
		[Vector3(-48.4, h, 29.0), Vector3(-42.3, h, 29.0)],
		[Vector3(-42.3, h, 29.0), Vector3(-32.7, h, 29.0)],
		[Vector3(-32.7, h, 29.0), Vector3(-27.2, h, 29.0)],
		[Vector3(-27.2, h, 29.0), Vector3(WINCH.x, h, WINCH.z)],
		[Vector3(WINCH.x, h, WINCH.z), WINCH + Vector3(0.0, 1.45, 0.0)],
	]
	for seg: Array in spans:
		L.hanging_chain(root, seg[0], seg[1], 0.075, cmat)

	# Cross spreader beams above raft connecting center trunk to the 4 hoist cleats.
	for sx: float in [-4.8, 4.8]:
		var x := RAFT_X + sx
		L.box(root, "stores_hoist_spreader", Vector3(x, h, RAFT_Z), Vector3(0.20, 0.18, 4.1), mats.iron, false)
		for sz: float in [-1.85, 1.85]:
			_pulley(root, Vector3(x, h, RAFT_Z + sz), false, mats)


# =============================================================================
# Lighting
# =============================================================================

static func _build_lighting(root: Node3D, room: Dictionary) -> void:
	# Room 1: West Weigh House
	_add_lamp(root, Vector3(-54.5, 4.7, 29.0), AMBER, 3.2, 12.0)
	_add_lamp(root, Vector3(PAN.x, 4.4, PAN.z), TEAL, 2.2, 9.0)
	_add_lamp(root, Vector3(FORCE.x, 3.8, FORCE.z), CRIMSON, 1.8, 7.5)
	# Room 2: Central Flooded Store (phase-modulated lights)
	room.store_lights.append(_add_lamp(root, Vector3(-41.0, 4.8, 29.0), TEAL, 3.0, 14.0))
	room.store_lights.append(_add_lamp(root, Vector3(-34.0, 4.8, 29.0), TEAL, 3.0, 14.0))
	# Room 3: East Bell Winch
	room["winch_light"] = _add_lamp(root, Vector3(WINCH.x, 4.4, WINCH.z), AMBER, 3.2, 11.5)
	_add_lamp(root, Vector3(-24.0, 4.6, 29.0), AMBER, 2.8, 11.0)


static func _add_lamp(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = col
	light.light_energy = energy
	light.omni_range = reach
	light.light_volumetric_fog_energy = 0.22
	parent.add_child(light)
	return light


# =============================================================================
# Stage Pose Rebuilding & Runtime Stepping
# =============================================================================

static func _raft_target_y(stage: int, method: String, phase: String) -> float:
	if stage >= 2:
		return RAFT_CALM_Y
	if stage == 1:
		if method == "frost":
			return RAFT_HIGH_Y
		if method == "weight":
			if phase == "rise":
				return RAFT_HIGH_Y
			if phase == "warning":
				return RAFT_WARN_Y
			return RAFT_CALM_Y
	return RAFT_LOW_Y


static func _water_target_y(stage: int, method: String, phase: String) -> float:
	if stage >= 2:
		return -1.52
	if stage == 1 and method == "frost":
		return -0.95
	if phase == "rise":
		return -0.25 if stage == 1 and method == "weight" else -0.82
	if phase == "warning":
		return -0.72 if stage == 1 and method == "weight" else -1.02
	return -1.22


static func _apply_stage(game, room: Dictionary, stage: int, method: String, phase: String, animate: bool) -> void:
	room.stage = stage
	room.method = method
	var mats: Dictionary = room.mats

	# 1. Scale Pan & Conduit
	var weight_active := stage >= 1 and method == "weight"
	var pan_lit := weight_active or stage >= 2
	var pan_plate: Node3D = room.pan_plate
	pan_plate.position.y = -0.02 if weight_active else 0.07
	room.pan_plate_mesh.material_override = mats.mana if pan_lit else mats.dark
	room.balance_beam.rotation.z = -0.26 if weight_active else 0.14
	L.set_floor_conduit_powered(room.pan_conduit, pan_lit)
	room.pan_label.text = (
		"SCALE BALANCED  ·  DRY PASSAGE OPEN" if stage >= 2
		else ("SCALE BALANCED  ·  TIDE RAFT ACTIVE" if weight_active else "SCALE PAN  ·  PLACE STAMPED WEIGHT [G]")
	)
	room.pan_label.modulate = TEAL if pan_lit else AMBER

	# 2. Frost Ramp & Frost Raft Visuals
	var frost_active := stage == 1 and method == "frost"
	var frost_ramp: Node3D = room.frost_ramp
	frost_ramp.visible = frost_active
	_set_assembly_solid(frost_ramp, frost_active)
	for m_node: MeshInstance3D in room.raft_deck_meshes:
		m_node.material_override = mats.ice if frost_active else mats.timber
	for ic: Node3D in room.raft_frost_nodes:
		ic.visible = frost_active

	# 3. Force Lever & Iron Gangway
	var gangway_down := stage >= 1 and method == "force"
	var force_arm: Node3D = room.force_arm
	force_arm.rotation.x = -0.75 if gangway_down else 0.4
	room.force_label.text = "GANGWAY DROPPED" if gangway_down else "FORCE GANGWAY  ·  LOUD"
	room.force_label.modulate = TEAL if gangway_down else CRIMSON
	var gw: StaticBody3D = room.gangway
	gw.collision_layer = L.LAYER_WORLD if gangway_down else 0
	var gw_pos := GANGWAY_DROPPED_POS if gangway_down else GANGWAY_STOWED_POS
	var gw_rot := GANGWAY_DROPPED_ROT_Z if gangway_down else 0.0
	if animate and gw.is_inside_tree():
		if gw.has_meta("gw_tw"):
			var old_tw: Tween = gw.get_meta("gw_tw")
			if is_instance_valid(old_tw):
				old_tw.kill()
		var tw := gw.create_tween().set_parallel(true)
		tw.tween_property(gw, "position", gw_pos, 0.42).set_trans(Tween.TRANS_BOUNCE if gangway_down else Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(gw, "rotation:z", gw_rot, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		gw.set_meta("gw_tw", tw)
	else:
		gw.position = gw_pos
		gw.rotation.z = gw_rot

	# 4. Lower Floodgate, Dry Shortcut Aprons & Bell Winch
	var solved := stage >= 2
	var gate: StaticBody3D = room.floodgate
	gate.collision_layer = 0 if solved else L.LAYER_WORLD
	var gate_z := GATE_OPEN_Z if solved else GATE_CLOSED_Z
	if animate and gate.is_inside_tree():
		if gate.has_meta("gate_tw"):
			var old_gtw: Tween = gate.get_meta("gate_tw")
			if is_instance_valid(old_gtw):
				old_gtw.kill()
		var gtw := gate.create_tween()
		gtw.tween_property(gate, "position:z", gate_z, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		gate.set_meta("gate_tw", gtw)
	else:
		gate.position.z = gate_z

	for apron: StaticBody3D in room.dry_aprons:
		apron.visible = solved
		apron.collision_layer = L.LAYER_WORLD if solved else 0

	room.gate_sign.text = "DRY PASSAGE  ·  OPEN" if solved else "SEALED  ·  TURN BELL WINCH"
	room.gate_sign.modulate = TEAL if solved else AMBER
	L.set_floor_conduit_powered(room.winch_conduit, solved)
	room.winch_gem.material_override = mats.mana if solved else (mats.yellow_chain if stage == 1 else mats.ember)
	room.winch_light.light_color = TEAL if solved else AMBER
	room.winch_light.light_energy = 3.8 if solved else 3.0
	room.winch_label.text = (
		"BELL WINCH  ·  DRY PASSAGE OPEN" if solved
		else ("BELL WINCH  ·  [ E ] LOCK DRY PASSAGE" if stage == 1 else "BELL WINCH  ·  CHAIN SLACK")
	)
	room.winch_label.modulate = TEAL if solved else AMBER

	# 5. Chain beacons & Raft immediate pose on build/reload (non-animated).
	var chain_mat: StandardMaterial3D = mats.yellow_chain
	chain_mat.emission_energy_multiplier = 0.72 if solved else (0.55 if stage == 1 else 0.30)
	for b_mesh: MeshInstance3D in room.chain_beacons:
		b_mesh.material_override = mats.mana if solved else (mats.ice if frost_active else (mats.yellow_chain if stage == 1 else mats.ember))

	if not animate:
		room.raft_y = _raft_target_y(stage, method, phase)
		room.water_y = _water_target_y(stage, method, phase)
		room.raft.position = Vector3(RAFT_X, float(room.raft_y), RAFT_Z)
		room.water.position.y = float(room.water_y)
		_update_raft_chains(room, float(room.raft_y))

	_update_raft_status(room, stage, method, phase)
	# Also ensure brine shader reflects frost/surge immediately.
	var brine: ShaderMaterial = mats.brine
	brine.set_shader_parameter("frost_mix", 1.0 if frost_active else 0.0)
	brine.set_shader_parameter("surge", 0.0 if solved else (1.0 if phase == "rise" else (0.48 if phase == "warning" else 0.0)))
	if animate and solved and is_instance_valid(room.winch_drum) and room.winch_drum.is_inside_tree():
		room.winch_drum.create_tween().tween_property(room.winch_drum, "rotation:z", room.winch_drum.rotation.z + TAU, 1.1).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if game != null and animate and game.has_method("_objective"):
		game._objective()


static func _step_weight_and_pan(game, st: Dictionary, room: Dictionary, dt: float, stage: int, method: String) -> void:
	var weight: RigidBody3D = room.get("weight")
	if not is_instance_valid(weight):
		return

	# World-bounds safety net if a thrown weight ever clips below the sump.
	if weight.global_position.y < SUMP_Y - 1.2:
		_recall_weight(game, room, false)
		return

	var held: bool = game != null and game.get("held_body") == weight
	var delta_xz := Vector2(weight.global_position.x - PAN.x, weight.global_position.z - PAN.z).length()
	var on_pan := (
		not held
		and delta_xz < 1.25
		and weight.global_position.y >= -0.25
		and weight.global_position.y <= 1.35
		and weight.linear_velocity.length() < 1.35
	)

	if on_pan:
		room.pan_settled = minf(1.0, float(room.pan_settled) + dt)
		if stage < 2 and float(room.pan_settled) >= 0.25:
			if stage == 0 or (stage == 1 and method != "weight" and not bool(room.pan_occupied)):
				room.pan_occupied = true
				if _bonded_action(game, "weight"):
					var after_st := _state_of(game)
					if after_st.is_empty():
						after_st = st
					_apply_stage(game, room, _stage(after_st), _method(after_st), str(room.last_phase), true)
					_sound(game, "bell", PAN, 1.08)
					_sound(game, "chain_strain", PAN, 0.95)
					_sound(game, "iron_release", Vector3(RAFT_X, 0.5, RAFT_Z), 0.9)
					_banner(game, "SCALE BALANCED  •  TIDE RAFT ENGAGED", YELLOW)
					_msg(game, "THE YELLOW CHAIN TIGHTENS  •  RIDE THE TIDE RAFT ON HIGH TIDE", 4.0)
	else:
		room.pan_settled = 0.0
		room.pan_occupied = false


static func _step_raft_and_water(game, room: Dictionary, dt: float, t: float, stage: int, method: String, phase: String) -> void:
	var raft: AnimatableBody3D = room.raft
	var target_y := _raft_target_y(stage, method, phase)
	var prev_y := float(room.raft_y)
	var speed := 3.0 if (stage >= 2 or method == "frost") else 2.6
	var cur_y := move_toward(prev_y, target_y, dt * speed)
	room.raft_y = cur_y

	# Gentle bob only while un-locked in water; locked dry shortcut or frozen stays rock steady.
	var bob := 0.0
	if stage < 2 and method != "frost":
		var amp := 0.055 if phase == "rise" else (0.035 if phase == "warning" else 0.018)
		bob = sin(t * (2.6 if phase != "calm" else 1.3)) * amp
	raft.position = Vector3(RAFT_X, cur_y + bob, RAFT_Z)
	_update_raft_chains(room, cur_y + bob)

	# Keep player from ever getting wedged underneath a descending raft in the sump.
	if cur_y < prev_y and cur_y < 0.4:
		var player := _player(game)
		if is_instance_valid(player):
			var pp := player.global_position
			if absf(pp.x - RAFT_X) < 5.9 and absf(pp.z - RAFT_Z) < 2.2 and pp.y < cur_y - 0.15:
				var escape_z := RAFT_Z - 2.65 if pp.z <= RAFT_Z else RAFT_Z + 2.65
				player.global_position.z = escape_z

	# Brine water height follows tide / drained stage.
	var w_target := _water_target_y(stage, method, phase)
	room.water_y = move_toward(float(room.water_y), w_target, dt * 1.4)
	room.water.position.y = float(room.water_y)

	_update_raft_status(room, stage, method, phase)


static func _step_atmosphere(room: Dictionary, dt: float, t: float, stage: int, method: String, phase: String) -> void:
	var mats: Dictionary = room.mats
	var frost_active := stage == 1 and method == "frost"
	var solved := stage >= 2

	var target_col := TEAL
	var target_energy := 2.9
	if solved:
		target_col = AMBER
		target_energy = 3.2
	elif frost_active:
		target_col = ICE
		target_energy = 3.8 + sin(t * 2.5) * 0.25
	elif phase == "warning":
		target_col = AMBER
		target_energy = 3.6 + sin(t * 7.0) * 0.55
	elif phase == "rise":
		target_col = VIOLET
		target_energy = 4.2 + sin(t * 5.0) * 0.45

	for l_v: Variant in room.store_lights:
		if is_instance_valid(l_v):
			var light := l_v as OmniLight3D
			light.light_color = light.light_color.lerp(target_col, minf(1.0, dt * 4.0))
			light.light_energy = lerpf(light.light_energy, target_energy, minf(1.0, dt * 4.0))

	var jets_on := not solved and not frost_active and (phase == "warning" or phase == "rise")
	for jet_v: Variant in room.mist_jets:
		if is_instance_valid(jet_v):
			(jet_v as GPUParticles3D).emitting = jets_on

	var brine: ShaderMaterial = mats.brine
	var surge_val := 0.0 if solved else (1.0 if phase == "rise" else (0.48 if phase == "warning" else 0.0))
	brine.set_shader_parameter("surge", surge_val)
	brine.set_shader_parameter("frost_mix", 1.0 if frost_active else 0.0)


static func _update_raft_chains(room: Dictionary, raft_y: float) -> void:
	var top_y := 5.10
	var bottom_y := raft_y + 0.18
	var span := maxf(0.15, top_y - bottom_y)
	for hc: Node3D in room.raft_chains:
		if is_instance_valid(hc):
			hc.position.y = (top_y + bottom_y) * 0.5
			hc.scale.y = span


static func _update_raft_status(room: Dictionary, stage: int, method: String, phase: String) -> void:
	var lbl: Label3D = room.raft_label
	var beacon: MeshInstance3D = room.raft_beacon_mesh
	var mats: Dictionary = room.mats
	if stage >= 2:
		lbl.text = "DRY PASSAGE  ·  LOCKED LEVEL"
		lbl.modulate = TEAL
		beacon.material_override = mats.mana
	elif stage == 1 and method == "frost":
		lbl.text = "TIDE RAFT  ·  FROZEN HIGH"
		lbl.modulate = ICE
		beacon.material_override = mats.ice
	elif stage == 1 and method == "force":
		lbl.text = "SOUTH GANGWAY OPEN"
		lbl.modulate = CRIMSON
		beacon.material_override = mats.ember
	elif stage == 1 and method == "weight":
		lbl.text = "TIDE RAFT  ·  " + phase.to_upper()
		lbl.modulate = AMBER if phase == "warning" else (ICE if phase == "rise" else TEAL)
		beacon.material_override = mats.ember if phase == "warning" else mats.mana
	else:
		lbl.text = "TIDE RAFT  ·  LOCKED"
		lbl.modulate = AMBER
		beacon.material_override = mats.ember


static func _on_phase_change(game, room: Dictionary, stage: int, method: String, phase: String) -> void:
	var player := _player(game)
	if not is_instance_valid(player):
		return
	var p := player.global_position
	if p.x < X_MIN or p.x > X_MAX or p.z < Z_MIN or p.z > Z_MAX:
		return
	if stage >= 2 or (stage == 1 and method == "frost"):
		return
	var raft_pos := Vector3(RAFT_X, float(room.raft_y), RAFT_Z)
	if phase == "warning":
		_sound(game, "chain_strain", raft_pos, 0.92)
		if stage == 1 and method == "weight":
			_msg(game, "BELL TIDE WARNING  •  BOARD THE TIDE RAFT NOW", 2.8)
	elif phase == "rise":
		_sound(game, "flood_rush", raft_pos, 0.88)
		if stage == 1 and method == "weight":
			_msg(game, "HIGH TIDE  •  RAFT RISING TO EAST BELL WINCH", 2.8)
	elif phase == "calm":
		_sound(game, "splash", raft_pos, 0.95)


static func _recall_weight(game, room: Dictionary, feedback := true) -> void:
	var weight: RigidBody3D = room.get("weight")
	if not is_instance_valid(weight):
		return
	if game != null and game.get("held_body") == weight and game.has_method("_toggle_grasp"):
		game._toggle_grasp()
	weight.freeze = false
	weight.gravity_scale = 1.0
	weight.linear_velocity = Vector3.ZERO
	weight.angular_velocity = Vector3.ZERO
	weight.global_position = WEIGHT
	weight.rotation = Vector3.ZERO
	weight.sleeping = false
	room.pan_settled = 0.0
	room.pan_occupied = false
	var arm: Node3D = room.get("recall_arm")
	if is_instance_valid(arm) and arm.is_inside_tree():
		var tw := arm.create_tween()
		tw.tween_property(arm, "rotation:x", -0.7, 0.14)
		tw.tween_property(arm, "rotation:x", 0.4, 0.24)
	if feedback:
		_sound(game, "lever", RECALL, 1.05)
		_sound(game, "chain_strain", WEIGHT, 1.15)
		_msg(game, "STAMPED WEIGHT RECALLED  •  READY AT WEIGH HOUSE", 2.6)


# =============================================================================
# Shared State & Safe Game Accessors (Zero Direct Writes to st / story_world)
# =============================================================================

static func _story_world(st: Dictionary) -> Dictionary:
	var sw: Variant = st.get("story_world")
	return sw if sw is Dictionary else {}


static func _stage(st: Dictionary) -> int:
	return clampi(int(_story_world(st).get("bonded_stage", 0)), 0, 2)


static func _method(st: Dictionary) -> String:
	return str(_story_world(st).get("bonded_method", ""))


static func _state_of(game) -> Dictionary:
	if game != null and game.has_method("_state"):
		var s: Variant = game._state()
		if s is Dictionary:
			return s
	return {}


static func _bonded_action(game, action: String) -> bool:
	if game != null and game.has_method("_bonded_action"):
		return bool(game._bonded_action(action))
	return false


static func _room(game) -> Dictionary:
	if game == null:
		return {}
	var root: Variant = game.get("level_root")
	if root is Node3D and is_instance_valid(root):
		if (root as Node3D).has_meta(META):
			var d: Variant = (root as Node3D).get_meta(META)
			if d is Dictionary:
				return d
		for child in (root as Node3D).get_children():
			if child.has_meta(META):
				var cd: Variant = child.get_meta(META)
				if cd is Dictionary:
					return cd
	return {}


static func _player(game) -> Node3D:
	if game == null:
		return null
	var p: Variant = game.get("player")
	return p as Node3D if p is Node3D and is_instance_valid(p) else null


static func _is_paused_or_dead(game) -> bool:
	if game == null:
		return false
	var hp_v: Variant = game.get("hp")
	if hp_v != null and int(hp_v) <= 0:
		return true
	for panel_key: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var panel: Variant = game.get(panel_key)
		if panel is CanvasItem and is_instance_valid(panel) and (panel as CanvasItem).visible:
			return true
	return false


static func _norm_phase(phase: String) -> String:
	var k := phase.strip_edges().to_lower()
	return k if k in ["calm", "warning", "rise"] else "calm"


static func _near(p: Vector3, target: Vector3, reach: float) -> bool:
	return Vector2(p.x - target.x, p.z - target.z).length() < reach and absf(p.y - target.y) < 1.8


static func _sound(game, sname: String, pos: Vector3, pitch := 1.0) -> void:
	if game == null:
		return
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)
	elif game.has_method("_sound"):
		game._sound(sname, pitch)


static func _msg(game, text: String, seconds := 3.2) -> void:
	if game != null and game.has_method("_message"):
		game._message(text, seconds)


static func _banner(game, text: String, col: Color) -> void:
	if game == null:
		return
	var nar: Variant = game.get("narrative")
	if nar != null and is_instance_valid(nar) and nar.has_method("show_style_banner"):
		nar.show_style_banner(text, col)


static func _shake(game, amount: float) -> void:
	if game == null:
		return
	var cur: Variant = game.get("camera_shake")
	if cur is float or cur is int:
		game.camera_shake = maxf(float(cur), amount)
