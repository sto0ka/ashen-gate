extends RefCounted

## CHAPTER XII — THE HOUSE OF YESTERDAY: the trial ward on the study bench.
##
## Optional beat in the master's study (house_testimony.gd owns the room). The
## bench stands against the north wall between the KEEP tablet and the tapestry.
## In yesterday a blank ward plate waits on its slope with the master's note and
## a dispatch docket pinned above it. Holding E cuts a trial ward in three
## strokes: across the top, down the spine, along the bottom. The last stroke
## always slips past its line and hooks back. The cut is Caelen's hand and the
## shape is shared with chapter XIV through error_mark().
##
## In today the plate is gone (it went out under Varrow's mark). The same bench
## is burnt and holds the plate's scorched negative: the same three strokes,
## mirrored, so the overshoot hooks the other way, toward the wall where the
## tapestry hung. The strongbox sits in that wall today, so a player who reads
## the two marks can walk straight to it before the master points it out.
##
## Varrow's part is left open: his note praises the cut, and the docket under it
## bears his mark rather than the boy's. Nobody explains what that means.
##
## Persistent state (flat on ch12_house, read defensively, written once):
##   st.trial_cut  = true once the hold completes and the plate is cut.
##   st.trial_read = true once the scorched negative has been examined today.
## Both true means the player has seen the plate and its reversed print.
## Runtime refs live under root metadata META_KEY; nothing there is saved.

const L = preload("res://scripts/level_builder.gd")

const META_KEY := &"house_trial_cut"

# The study bench, against the north wall between the KEEP tablet and the tapestry.
const BENCH_X := -5.7
const BENCH_Z := -46.72
const BENCH_POS := Vector3(-5.7, 0.0, -46.72)
const BENCH_USE := Vector3(-5.7, 0.0, -45.5)
const SLOPE_POS := Vector3(-5.7, 1.07, -46.73)
const SLOPE_TILT := -0.9625      # board face normal points up and south
const BOARD_POS := Vector3(-5.7, 1.98, -47.35)
const REACH := 1.5
const LEAVE := 2.8
const HOLD_TIME := 1.8
const GLYPH_SIZE := 0.9

# Cut progress at which each stroke starts (stroke 1 starts at 0).
const P2 := 0.33
const P3 := 0.64
const P4 := 0.86

# The error mark, in a unit plane (x right, y up, facing +z). Three straight
# strokes; the third crosses the C's right line at x = +0.15 and runs to +0.29
# before hooking back to (+0.13, -0.11). Mirrored flips x.
const MARK_T := 0.08
const MARK_DEPTH := 0.024
const MARK_S1_A := Vector2(0.15, 0.28)
const MARK_S1_B := Vector2(-0.29, 0.28)
const MARK_S2_B := Vector2(-0.29, -0.28)
const MARK_S3_B := Vector2(0.29, -0.28)
const MARK_S3_HOOK := Vector2(0.13, -0.11)

const CAELEN_COL := Color("c8dcff")
const ILSE_COL := Color("e6d5ff")

const NOTE_TEXT := "CLEAN HAND.\nBETTER THAN MINE\nAT FOURTEEN.\nSEND IT OUT.\nA.V."
const DOCKET_TEXT := "ONE TRIAL WARD\nVARROW, MASTER"

const WARD_BODY := "At the study bench, yesterday. Three strokes for a trial ward, the way my hands remember them: across the top, down the spine, along the bottom. The last one ran past its line and hooked back. I thought he would make me start again. He turned the plate in the lamp and said it was the cleanest trial hand he had seen at fourteen. Then he told me to leave it for the out tray. The docket with it read ONE TRIAL WARD, VARROW, MASTER. His mark, not mine. The plate went out that evening under his name."
const NEGATIVE_BODY := "The study bench in today is burnt black. Where the plate lay there is a print of it in the wood, pale as ash: the same three strokes I cut, turned over. The bottom one still runs past its line and hooks back, and now it hooks toward the wall where the tapestry hung. The tapestry is gone."


# =============================================================================
# Shared mark
# =============================================================================

## Draws the trial-ward error mark on a flat face. The mark is drawn in
## parent-local XY with its normal along +Z, centred on pos; strokes sit just
## proud of pos.z. Three straight strokes, the last one overshooting its line
## and hooking back. Stroke groups are named "stroke_1", "stroke_2", "stroke_3"
## and "stroke_3_hook". mirrored flips it across the mark's vertical axis.
static func error_mark(parent: Node3D, pos: Vector3, mirrored: bool, material: Material, size := 1.0) -> Node3D:
	var mark := Node3D.new()
	mark.name = "error_mark"
	mark.position = pos
	parent.add_child(mark)
	mark.set_meta("mirrored", mirrored)
	mark.set_meta("size", size)
	var s := float(size)
	var sx := -1.0 if mirrored else 1.0
	var width := MARK_T * s
	var depth := MARK_DEPTH * s
	var lift := depth * 0.5 + 0.002 * s
	var strokes := [
		["stroke_1", MARK_S1_A, MARK_S1_B],
		["stroke_2", MARK_S1_B, MARK_S2_B],
		["stroke_3", MARK_S2_B, MARK_S3_B],
		["stroke_3_hook", MARK_S3_B, MARK_S3_HOOK],
	]
	for spec: Array in strokes:
		var node := Node3D.new()
		node.name = String(spec[0])
		mark.add_child(node)
		var a: Vector2 = spec[1]
		var b: Vector2 = spec[2]
		var p0 := Vector3(a.x * sx * s, a.y * s, lift)
		var p1 := Vector3(b.x * sx * s, b.y * s, lift)
		var d := p1 - p0
		var seg := L.box(node, String(spec[0]) + "_cut", (p0 + p1) * 0.5, Vector3(d.length() + width * 0.35, width, depth), material, false)
		seg.rotation.z = atan2(d.y, d.x)
	return mark


## Local XY point where the third stroke runs past its line (before the hook).
static func overshoot_tip(mirrored := false, size := 1.0) -> Vector2:
	var sx := -1.0 if mirrored else 1.0
	return Vector2(MARK_S3_B.x * sx * float(size), MARK_S3_B.y * float(size))


# =============================================================================
# Public contract
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	if not st.has("trial_cut"):
		st["trial_cut"] = false
	if not st.has("trial_read"):
		st["trial_read"] = false
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "HouseTrialCut"
	root.add_child(holder)
	var yest := Node3D.new()
	yest.name = "TrialYesterday"
	holder.add_child(yest)
	var today := Node3D.new()
	today.name = "TrialToday"
	holder.add_child(today)
	var mats := _make_mats(game)
	var rt := {
		"holder": holder, "yest": yest, "today": today,
		"arm": false, "hold": 0.0, "clock": 0.0, "said": [],
		"mats": mats, "mark_y": null, "mark_t": null, "tip": null,
	}
	root.set_meta(META_KEY, rt)
	_build_yesterday(yest, mats, rt)
	_build_today(today, mats, rt)
	set_era(game, st)


static func set_era(game, st: Dictionary) -> void:
	var rt := runtime(game)
	if rt.is_empty():
		return
	var yesterday := bool(st.get("yesterday", false))
	# A shift interrupts an unfinished cut; nothing is committed.
	rt.arm = false
	rt.hold = 0.0
	_enable(rt.yest, yesterday)
	_enable(rt.today, not yesterday)
	_sync_visuals(rt, st)


static func step(game, st: Dictionary, delta: float) -> void:
	if game == null or not is_instance_valid(game.player):
		return
	var rt := runtime(game)
	if rt.is_empty():
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.clock = float(rt.clock) + dt
	if bool(rt.arm):
		var p: Vector3 = game.player.global_position
		var holding: bool = bool(st.get("yesterday", false)) and game.hp > 0 \
			and bool(game.unpick_held) and _flat_dist(p, BENCH_USE) <= LEAVE
		if not holding:
			rt.arm = false
			rt.hold = 0.0
		else:
			rt.hold = minf(1.0, float(rt.hold) + dt / HOLD_TIME)
			if float(rt.hold) >= 1.0:
				_commit_cut(game, st, rt)
	_sync_visuals(rt, st)


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var p: Vector3 = game.player.global_position
	if _flat_dist(p, BENCH_USE) > REACH:
		return ""
	var st: Dictionary = game._state()
	if bool(st.get("yesterday", false)):
		if bool(st.get("trial_cut", false)):
			return "THE TRIAL WARD  •  SENT OUT UNDER VARROW'S MARK"
		if bool(rt.arm):
			return "CUTTING THE TRIAL WARD  •  LET GO TO STOP"
		if use:
			rt.arm = true
			rt.hold = 0.0
			game._sound_at("key_turn", BENCH_POS + Vector3(0.0, 1.15, 0.35), 1.28)
			_sync_visuals(rt, st)
			return "CUTTING THE TRIAL WARD  •  LET GO TO STOP"
		return "[ HOLD E ] CUT THE TRIAL WARD"
	if use:
		_examine_negative(game, st, rt)
	return "[ E ] EXAMINE THE SCORCHED NEGATIVE"


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = game.level_root.get_meta(META_KEY)
	if not is_instance_valid(rt.get("holder")):
		return {}
	return rt


# =============================================================================
# Actions
# =============================================================================

static func _commit_cut(game, st: Dictionary, rt: Dictionary) -> void:
	rt.arm = false
	rt.hold = 0.0
	if bool(st.get("trial_cut", false)):
		return
	st["trial_cut"] = true
	game._sound_at("key_turn", BENCH_POS + Vector3(0.0, 1.15, 0.35), 0.92)
	game._sound_at("chime", BENCH_POS + Vector3(0.0, 1.35, 0.35), 0.86)
	_story_event(game, "house_trial_ward", "THE TRIAL WARD", WARD_BODY, "THE TRIAL WARD  •  JOURNAL")
	_caelen(game, rt, "The last stroke ran past its line. ...He didn't make me start again.",
		"His last stroke ran past its line. The old man didn't make him start again.", 4.4)
	if bool(st.get("trial_read", false)):
		_recognise(game, rt)
	_sync_visuals(rt, st)


static func _examine_negative(game, st: Dictionary, rt: Dictionary) -> void:
	var cut := bool(st.get("trial_cut", false))
	var first := not bool(st.get("trial_read", false))
	st["trial_read"] = true
	game._sound_at("key_turn", BENCH_POS + Vector3(0.0, 1.15, 0.35), 0.78)
	if cut:
		if first:
			_story_event(game, "house_trial_negative", "THE SCORCHED NEGATIVE", NEGATIVE_BODY, "THE SCORCHED NEGATIVE  •  JOURNAL")
			_caelen(game, rt, "That's my cut. Three strokes, and the last one slipped. Here it hooks the other way.",
				"That's his cut. Three strokes, and the last one slipped. Here it hooks the other way.", 4.6)
		else:
			game._message("THREE STROKES, TURNED OVER  •  THE SLIP HOOKS TOWARD THE TAPESTRY WALL", 3.0)
	else:
		if first:
			_caelen(game, rt, "A plate's print burnt into the bench. Three strokes. The last one slipped past its line.",
				"A plate's print burnt into the bench. Three strokes. The last one slipped past its line.", 4.4)
		else:
			game._message("A PLATE'S PRINT BURNT INTO THE BENCH  •  THREE STROKES", 2.8)


## Fires once when the plate and its reversed print have both been seen.
static func _recognise(game, rt: Dictionary) -> void:
	var flags: Variant = game.get("story_flags")
	var seen: bool = flags is Array and (flags as Array).has("house_trial_negative")
	_story_event(game, "house_trial_negative", "THE SCORCHED NEGATIVE", NEGATIVE_BODY, "THE SCORCHED NEGATIVE  •  JOURNAL")
	if seen:
		return
	_caelen(game, rt, "I've seen it before. Burnt into the bench today, turned over in the wood.",
		"He's seen it before. Burnt into the bench today, turned over in the wood.", 4.4)


# =============================================================================
# Build
# =============================================================================

static func _build_yesterday(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	_build_cabinet(root, "trial_yesterday", m.timber, m.timber_dark, m.brass)
	var slope := Node3D.new()
	slope.name = "trial_slope_yesterday"
	slope.position = SLOPE_POS
	slope.rotation.x = SLOPE_TILT
	root.add_child(slope)
	L.box(slope, "trial_slope_board", Vector3.ZERO, Vector3(1.44, 0.88, 0.05), m.timber, false)
	L.box(slope, "trial_slope_trim", Vector3(0.0, -0.445, 0.0), Vector3(1.46, 0.035, 0.065), m.brass, false)
	L.box(slope, "trial_plate_seat", Vector3(0.0, 0.0, 0.030), Vector3(0.77, 0.73, 0.012), m.brass, false)
	L.box(slope, "trial_plate", Vector3(0.0, 0.0, 0.051), Vector3(0.74, 0.70, 0.032), m.plate, false)
	rt.mark_y = error_mark(slope, Vector3(0.0, 0.0, 0.067), false, m.cut, GLYPH_SIZE)
	var tip := L.box(slope, "trial_graver_tip", Vector3(0.0, 0.0, 0.095), Vector3(0.06, 0.06, 0.05), m.hot, false)
	tip.visible = false
	rt.tip = tip
	# A graver resting on the bench beside the plate and a small chalk dish.
	L.cylinder(slope, "trial_graver_handle", Vector3(-0.6, -0.28, 0.065), 0.026, 0.14, m.timber, false, 8).rotation.z = 1.1
	L.box(slope, "trial_graver_shaft", Vector3(-0.52, -0.24, 0.065), Vector3(0.018, 0.16, 0.018), m.iron, false).rotation.z = 1.1
	L.cylinder(slope, "trial_chalk_dish", Vector3(0.6, 0.28, 0.05), 0.075, 0.03, m.brass, false, 12)
	_build_board(root, "trial_board_yesterday", m, false)
	# Warm bench lamp clear of the plate.
	L.box(root, "trial_lamp_arm", Vector3(-6.58, 2.06, -47.28), Vector3(0.06, 0.06, 0.28), m.brass, false)
	L.cylinder(root, "trial_lamp_globe", Vector3(-6.58, 2.06, -47.1), 0.085, 0.16, m.lamp_y, false, 10)
	_omni(root, "trial_light_yesterday", Vector3(-6.35, 2.05, -46.35), Color("ffd08a"), 0.8, 4.2)


static func _build_today(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	_build_cabinet(root, "trial_today", m.char_timber, m.char_wood, m.brass_dim)
	var slope := Node3D.new()
	slope.name = "trial_slope_today"
	slope.position = SLOPE_POS
	slope.rotation.x = SLOPE_TILT
	root.add_child(slope)
	L.box(slope, "trial_slope_board", Vector3.ZERO, Vector3(1.44, 0.88, 0.05), m.char_wood, false)
	L.box(slope, "trial_slope_trim", Vector3(0.0, -0.445, 0.0), Vector3(1.46, 0.035, 0.065), m.char_timber, false)
	# The scorched negative: the plate's ghost and its mark turned over.
	L.box(slope, "trial_plate_scorch", Vector3(0.0, 0.0, 0.031), Vector3(0.75, 0.71, 0.014), m.soot, false)
	rt.mark_t = error_mark(slope, Vector3(0.0, 0.0, 0.036), true, m.ash_mark, GLYPH_SIZE)
	_build_board(root, "trial_board_today", m, true)
	# Broken lamp bracket and a cold shaft on the bench.
	L.box(root, "trial_lamp_arm", Vector3(-6.58, 2.06, -47.28), Vector3(0.06, 0.06, 0.26), m.char_timber, false).rotation.x = 0.35
	_omni(root, "trial_light_today", Vector3(-5.85, 1.95, -46.15), Color("cdd9ff"), 0.9, 4.0)


static func _build_cabinet(root: Node3D, tag: String, cabinet_mat: Material, trim_mat: Material, knob_mat: Material) -> void:
	L.box(root, tag + "_base", Vector3(BENCH_X, 0.41, BENCH_Z), Vector3(1.5, 0.82, 0.8), cabinet_mat, true)
	L.box(root, tag + "_apron", Vector3(BENCH_X, 0.85, BENCH_Z + 0.38), Vector3(1.56, 0.07, 0.07), trim_mat, false)
	for side: float in [-1.0, 1.0]:
		L.box(root, tag + "_drawer", Vector3(BENCH_X + side * 0.37, 0.56, BENCH_Z + 0.405), Vector3(0.64, 0.24, 0.025), trim_mat, false)
		L.cylinder(root, tag + "_knob", Vector3(BENCH_X + side * 0.37, 0.56, BENCH_Z + 0.44), 0.035, 0.04, knob_mat, false, 8).rotation.x = PI * 0.5
	L.box(root, tag + "_kick", Vector3(BENCH_X, 0.06, BENCH_Z + 0.39), Vector3(1.46, 0.1, 0.04), trim_mat, false)


static func _build_board(root: Node3D, tag: String, m: Dictionary, burnt: bool) -> void:
	var board := Node3D.new()
	board.name = tag
	board.position = BOARD_POS
	root.add_child(board)
	L.box(board, "trial_board_plank", Vector3.ZERO, Vector3(1.25, 0.8, 0.05), m.char_wood if burnt else m.timber_dark, false)
	if burnt:
		# The paper burned; the brass docket plate survived the fire.
		L.box(board, "trial_note_burnt", Vector3(0.0, 0.13, 0.030), Vector3(0.8, 0.42, 0.008), m.burnt_paper, false).rotation.z = 0.05
		L.box(board, "trial_docket", Vector3(0.0, -0.26, 0.031), Vector3(1.02, 0.2, 0.012), m.brass_dim, false)
		_varrow_mark(board, Vector3(-0.35, -0.26, 0.041), m.cut, 0.135)
		_label(board, Vector3(0.12, -0.256, 0.041), DOCKET_TEXT, Color("221812"), 32, 0.00155)
		return
	L.box(board, "trial_note", Vector3(0.0, 0.13, 0.032), Vector3(0.88, 0.48, 0.012), m.paper, false)
	_label(board, Vector3(0.0, 0.13, 0.041), NOTE_TEXT, m.ink_col, 34, 0.00185)
	L.box(board, "trial_docket", Vector3(0.0, -0.26, 0.031), Vector3(1.02, 0.2, 0.012), m.dark_slip, false)
	_varrow_mark(board, Vector3(-0.35, -0.26, 0.041), m.brass, 0.135)
	_label(board, Vector3(0.12, -0.256, 0.041), DOCKET_TEXT, m.brass_col, 32, 0.00155)


## The Key-and-Fork, Varrow's master's mark.
static func _varrow_mark(parent: Node3D, pos: Vector3, mat: Material, size: float) -> Node3D:
	var mark := Node3D.new()
	mark.name = "varrow_key_and_fork"
	mark.position = pos
	parent.add_child(mark)
	var s := float(size)
	# Key, upright.
	L.cylinder(mark, "key_bow", Vector3(-0.16 * s, 0.30 * s, 0.0), 0.16 * s, 0.03 * s, mat, false, 12).rotation.x = PI * 0.5
	L.box(mark, "key_shaft", Vector3(-0.16 * s, -0.18 * s, 0.0), Vector3(0.08 * s, 0.82 * s, 0.03 * s), mat, false)
	L.box(mark, "key_bit", Vector3(-0.05 * s, -0.52 * s, 0.0), Vector3(0.24 * s, 0.1 * s, 0.03 * s), mat, false)
	# Fork, crossed behind it.
	var fork := Node3D.new()
	fork.name = "fork"
	fork.position = Vector3(0.13 * s, -0.02 * s, 0.0)
	fork.rotation.z = -0.5
	mark.add_child(fork)
	L.box(fork, "fork_shaft", Vector3(0.0, -0.36 * s, 0.0), Vector3(0.08 * s, 0.7 * s, 0.03 * s), mat, false)
	L.box(fork, "fork_back", Vector3(0.0, -0.02 * s, 0.0), Vector3(0.42 * s, 0.08 * s, 0.03 * s), mat, false)
	for side: float in [-1.0, 1.0]:
		L.box(fork, "fork_tine", Vector3(side * 0.17 * s, 0.36 * s, 0.0), Vector3(0.08 * s, 0.7 * s, 0.03 * s), mat, false)
	return mark


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats if game != null and game.get("mats") is Dictionary else {}
	var plate := StandardMaterial3D.new()
	plate.albedo_color = Color("d2ab62")
	plate.metallic = 0.55
	plate.roughness = 0.46
	plate.emission_enabled = true
	plate.emission = Color("6a4718")
	plate.emission_energy_multiplier = 0.1
	var cut := StandardMaterial3D.new()
	cut.albedo_color = Color("1a120c")
	cut.roughness = 0.95
	var char_wood := StandardMaterial3D.new()
	char_wood.albedo_color = Color("1d1612")
	char_wood.roughness = 1.0
	var burnt_paper := StandardMaterial3D.new()
	burnt_paper.albedo_color = Color("110d0b")
	burnt_paper.roughness = 1.0
	var char_timber := StandardMaterial3D.new()
	char_timber.albedo_color = Color("2c211c")
	char_timber.roughness = 1.0
	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color("2b2522")
	soot.roughness = 1.0
	var ash_mark := StandardMaterial3D.new()
	ash_mark.albedo_color = Color("a39a8a")
	ash_mark.emission_enabled = true
	ash_mark.emission = Color("d9cba6")
	ash_mark.emission_energy_multiplier = 0.06
	ash_mark.roughness = 0.85
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("d9cba8")
	paper.roughness = 0.92
	var dark_slip := StandardMaterial3D.new()
	dark_slip.albedo_color = Color("2d2722")
	dark_slip.roughness = 0.85
	var brass_dim := StandardMaterial3D.new()
	brass_dim.albedo_color = Color("9c8350")
	brass_dim.metallic = 0.65
	brass_dim.roughness = 0.55
	var timber_dark := StandardMaterial3D.new()
	timber_dark.albedo_color = Color("5a3d2a")
	timber_dark.roughness = 0.85
	var lamp_y := StandardMaterial3D.new()
	lamp_y.albedo_color = Color("ffd492")
	lamp_y.emission_enabled = true
	lamp_y.emission = Color("ffc978")
	lamp_y.emission_energy_multiplier = 2.2
	var hot := StandardMaterial3D.new()
	hot.albedo_color = Color("ffe6b0")
	hot.emission_enabled = true
	hot.emission = Color("ffd27a")
	hot.emission_energy_multiplier = 3.0
	return {
		"timber": gm.get("timber", timber_dark),
		"timber_dark": gm.get("timber", timber_dark),
		"brass": gm.get("brass", brass_dim),
		"iron": gm.get("iron", brass_dim),
		"plate": plate,
		"cut": cut,
		"char_wood": char_wood,
		"burnt_paper": burnt_paper,
		"char_timber": char_timber,
		"soot": soot,
		"ash_mark": ash_mark,
		"paper": paper,
		"ink_col": Color("2a1d14"),
		"brass_col": Color("f0d08c"),
		"dark_slip": dark_slip,
		"brass_dim": brass_dim,
		"lamp_y": lamp_y,
		"hot": hot,
	}


# =============================================================================
# Runtime visuals
# =============================================================================

static func _sync_visuals(rt: Dictionary, st: Dictionary) -> void:
	if rt.is_empty():
		return
	var done := bool(st.get("trial_cut", false))
	var arm := bool(rt.get("arm", false))
	var hold := float(rt.get("hold", 0.0))
	var mark: Variant = rt.get("mark_y")
	if mark is Node3D and is_instance_valid(mark):
		_set_stroke(mark, "stroke_1", done or (arm and hold > 0.0))
		_set_stroke(mark, "stroke_2", done or (arm and hold >= P2))
		_set_stroke(mark, "stroke_3", done or (arm and hold >= P3))
		_set_stroke(mark, "stroke_3_hook", done or (arm and hold >= P4))
	var tip: Variant = rt.get("tip")
	if tip is Node3D and is_instance_valid(tip):
		var cutting := arm and not done
		(tip as Node3D).visible = cutting
		if cutting:
			var g := _tip_at(hold)
			(tip as Node3D).position = Vector3(g.x * GLYPH_SIZE, g.y * GLYPH_SIZE, 0.095)


static func _set_stroke(mark: Node, stroke_name: String, on: bool) -> void:
	var n: Node = mark.get_node_or_null(stroke_name)
	if n is Node3D:
		(n as Node3D).visible = on


static func _tip_at(hold: float) -> Vector2:
	if hold <= P2:
		return MARK_S1_A.lerp(MARK_S1_B, clampf(hold / P2, 0.0, 1.0))
	if hold <= P3:
		return MARK_S1_B.lerp(MARK_S2_B, clampf((hold - P2) / (P3 - P2), 0.0, 1.0))
	if hold <= P4:
		return MARK_S2_B.lerp(MARK_S3_B, clampf((hold - P3) / (P4 - P3), 0.0, 1.0))
	return MARK_S3_B.lerp(MARK_S3_HOOK, clampf((hold - P4) / (1.0 - P4), 0.0, 1.0))


static func _enable(n: Variant, on: bool) -> void:
	if not (n is Node3D) or not is_instance_valid(n):
		return
	(n as Node3D).visible = on
	var stack: Array = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		stack.append_array(c.get_children())
		if c is CollisionShape3D:
			(c as CollisionShape3D).disabled = not on


# =============================================================================
# Helpers
# =============================================================================

static func _label(parent: Node3D, pos: Vector3, text: String, color: Color, font_size: int, pixel: float) -> Label3D:
	var lb := Label3D.new()
	lb.text = text
	lb.position = pos
	lb.font_size = font_size
	lb.pixel_size = pixel
	lb.modulate = color
	lb.outline_size = 6
	lb.outline_modulate = Color(0.05, 0.04, 0.03, 0.85)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.line_spacing = 4.0
	parent.add_child(lb)
	return lb


static func _omni(parent: Node3D, node_name: String, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.name = node_name
	lt.position = pos
	lt.light_color = color
	lt.light_energy = energy
	lt.omni_range = reach
	lt.shadow_enabled = false
	parent.add_child(lt)
	return lt


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _mute(game) -> bool:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get("ch5_orchard") is Dictionary:
		return str(((states as Dictionary)["ch5_orchard"] as Dictionary).get("heart_choice", "")) == "caelen"
	return false


static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	if rt.has("said"):
		(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


static func _caelen(game, rt: Dictionary, line: String, for_him: String, seconds := 4.2) -> void:
	if _mute(game):
		_say(game, rt, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", line, seconds, CAELEN_COL)


static func _story_event(game, id: String, title: String, body: String, short := "") -> void:
	if game.has_method("_story_event"):
		game._story_event(id, title, body, short)
