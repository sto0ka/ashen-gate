extends RefCounted

## Chapter I — the gatehouse bar choice: Ware's lantern, or the bar.
##
## Ware pushes his lantern under the gatehouse bar and begs to be let through.
## Two handles on the player's side of the bar let Caelen decide, before the
## arch comes down, what happens to the lantern:
##   * the DRAW handle — pull the lantern through on the near-side release
##     (st.ware_outcome == "passed");
##   * the BRACE handle — jam the cradle so the lantern stays sheltered in the
##     gap (st.ware_outcome == "braced");
##   * do nothing — Seraphina's existing decision stands, the default
##     (st.ware_outcome == "unseen").
##
## The Ossuary consequence of the outcome is owned by another agent; this
## script only builds the machinery, animates it and records the choice.
##
## Integration contract (the parent wires these):
##   * CourtWare.build(game, root, st, ctx)  — after _gatehouse() in
##     chapter_1_court.build();
##   * CourtWare.step(game, st, ctx, delta)  — from Court._tick() beside
##     CourtRoutes.step();
##   * CourtWare.interact(self) / CourtWare.interact(self, true) — prompt and
##     use, in the ch1_court block of main.gd;
##   * two beats in "ch1_court/gatehouse_fracture":
##       _commit("ware_offer", 7.9, "court_ware_offer")
##       _commit("ware_close", 18.4, "court_ware_close")
##     registered as CourtWare.offer(game, st, ctx) / CourtWare.close(game, st, ctx).
##
## No collision on the existing bar is touched and progress is never gated here.

const L = preload("res://scripts/level_builder.gd")

const OUTCOMES: Array[String] = ["unseen", "passed", "braced"]

const BAR_Z := 30.05
const CRADLE_REST := Vector3(0.8, 0.42, 30.25)
const CRADLE_PASSED := Vector3(0.8, 0.42, 31.5)
const DRAW_POS := Vector3(2.4, 1.0, 31.05)
const BRACE_POS := Vector3(-0.8, 1.0, 31.05)
const REACH := 1.5

const GLOW := Color("ffb05a")
const TOOTH := Color("ffd9a0")


# =============================================================================
# Public API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary, ctx: Dictionary) -> void:
	if game == null or not is_instance_valid(game) or root == null or not is_instance_valid(root):
		return
	_ensure_outcome(st)
	# Idempotent: clear any previous build before rebuilding (reload-safe).
	var prev: Variant = root.get_meta("court_ware") if root.has_meta("court_ware") else null
	if prev is Dictionary and prev.get("root") is Node3D and is_instance_valid(prev.root):
		(prev.root as Node3D).queue_free()
	var w := {"offered": false, "t": 0.0, "cue_t": 0.0}
	_build_machinery(game, root, w)
	root.set_meta("court_ware", w)
	if ctx is Dictionary:
		ctx["court_ware"] = w
	_restore(w, str(st.get("ware_outcome", "unseen")))


static func step(game, st: Dictionary, ctx: Dictionary, delta: float) -> void:
	var w := _ware(game)
	if w.is_empty():
		return
	w["t"] = float(w.get("t", 0.0)) + clampf(float(delta), 0.0, 0.1)
	_advance_motion(w, clampf(float(delta), 0.0, 0.1))
	_ambient_cues(game, w)


static func interact(game, use: bool = false) -> String:
	if game == null or not is_instance_valid(game):
		return ""
	var w := _ware(game)
	if w.is_empty() or not bool(w.get("offered", false)) or _resolved(game):
		return ""
	var player: Variant = game.get("player")
	if player == null or not is_instance_valid(player):
		return ""
	var p: Vector3 = player.global_position
	var d_draw := p.distance_to(DRAW_POS)
	var d_brace := p.distance_to(BRACE_POS)
	if d_draw <= REACH and (d_draw <= d_brace or d_brace > REACH):
		if use:
			_resolve(game, "passed")
		return "[ E ] PULL WARE'S LANTERN THROUGH"
	if d_brace <= REACH:
		if use:
			_resolve(game, "braced")
		return "[ E ] BRACE THE CRADLE — SHELTER THE LANTERN"
	return ""


static func offer(game, st: Dictionary, ctx: Dictionary) -> void:
	var w := _ware(game)
	if w.is_empty() or _resolved(game):
		return
	w["offered"] = true
	w["motion"] = {"kind": "offer", "t": 0.0, "dur": 0.6}
	game._message("WARE'S LAMP IS IN THE CRADLE UNDER THE BAR  •  DRAW IT THROUGH, OR BRACE IT", 5.0)
	_sfx(game, "chain_strain", CRADLE_REST, 0.9)
	_sfx(game, "key_turn", BRACE_POS, 0.8)


static func close(game, st: Dictionary, ctx: Dictionary) -> void:
	var w := _ware(game)
	if w.is_empty() or _resolved(game):
		return
	# Do nothing / arrive late: Seraphina's decision stands.
	st["ware_outcome"] = "unseen"
	w["offered"] = false
	w["motion"] = {"kind": "unseen", "t": 0.0, "dur": 0.8}
	_sfx(game, "chain_strain", CRADLE_REST, 0.7)


# =============================================================================
# State helpers
# =============================================================================

static func _ensure_outcome(st: Dictionary) -> void:
	var v := str(st.get("ware_outcome", "unseen"))
	if not OUTCOMES.has(v):
		v = "unseen"
	st["ware_outcome"] = v


static func _resolved(game) -> bool:
	var st := _st(game)
	return not st.is_empty() and str(st.get("ware_outcome", "unseen")) in ["passed", "braced"]


static func _st(game) -> Dictionary:
	if game == null or not is_instance_valid(game):
		return {}
	var root: Variant = game.get("level_root")
	if root is Node3D and is_instance_valid(root) and (root as Node3D).has_meta("court_state"):
		var s: Variant = (root as Node3D).get_meta("court_state")
		if s is Dictionary:
			return s
	var s2: Variant = game._state()
	return s2 if s2 is Dictionary else {}


static func _ware(game) -> Dictionary:
	if game == null or not is_instance_valid(game):
		return {}
	var root: Variant = game.get("level_root")
	if root is Node3D and is_instance_valid(root) and (root as Node3D).has_meta("court_ware"):
		var w: Variant = (root as Node3D).get_meta("court_ware")
		if w is Dictionary:
			return w
	return {}


# =============================================================================
# Machinery
# =============================================================================

static func _build_machinery(game, root: Node3D, w: Dictionary) -> void:
	var m: Dictionary = game.mats
	var holder := Node3D.new()
	holder.name = "ware_gatehouse_mechanism"
	root.add_child(holder)
	w["root"] = holder

	# Slide track running south from the bar's lower edge (visual only).
	for x: float in [-0.26, 0.26]:
		L.box(holder, "slide_rail", Vector3(CRADLE_REST.x + x, 0.35, 30.85), Vector3(0.05, 0.04, 1.5), m.brass, false)

	# The cradle + Ware's hand lantern (still lit, distinct from the rubble prop).
	var cradle := Node3D.new()
	cradle.name = "ware_cradle"
	cradle.position = CRADLE_REST
	holder.add_child(cradle)
	w["cradle"] = cradle
	L.box(cradle, "cradle_tray", Vector3(0, 0.0, 0), Vector3(0.58, 0.06, 0.5), m.iron, false)
	for x: float in [-0.22, 0.22]:
		L.box(cradle, "cradle_runner", Vector3(x, -0.05, 0), Vector3(0.06, 0.05, 0.5), m.brass, false)
	var lantern := _lit_lantern(cradle, Vector3(0, 0.12, 0), m)
	w["lantern"] = lantern
	w["glow"] = lantern.get_meta("glow")

	# Draw handle — pull the lantern through (a pull-rod on a floor post).
	var draw := Node3D.new()
	draw.name = "ware_draw_handle"
	draw.position = Vector3(DRAW_POS.x, 0.0, DRAW_POS.z)
	holder.add_child(draw)
	w["draw"] = draw
	L.cylinder(draw, "post", Vector3(0, 0.8, 0), 0.05, 1.6, m.iron, false, 8)
	L.cylinder(draw, "rod", Vector3(0, 1.72, 0), 0.03, 0.5, m.brass, false, 8)
	L.box(draw, "grip", Vector3(0.05, 1.98, 0), Vector3(0.05, 0.05, 0.22), m.brass, false)
	L.box(holder, "draw_link", Vector3(1.6, 0.45, 30.6), Vector3(1.6, 0.03, 0.03), m.iron, false)
	L.box(holder, "draw_link_post", Vector3(1.6, 0.225, 30.6), Vector3(0.08, 0.47, 0.08), m.iron, false)

	# Brace handle — a lever whose pawl clamps the cradle. Pivot sits over the
	# cradle; the grip the player pulls is its -x end.
	var pivot := Node3D.new()
	pivot.name = "ware_brace_pivot"
	pivot.position = Vector3(CRADLE_REST.x, 1.0, 31.05)
	holder.add_child(pivot)
	L.box(pivot, "bracket", Vector3(0, 0.0, 0), Vector3(0.12, 0.2, 0.12), m.dark, false)
	L.box(pivot, "pivot_post", Vector3(0, -0.55, 0), Vector3(0.1, 0.92, 0.1), m.iron, false)
	L.box(pivot, "ratchet_sector", Vector3(0, -0.24, 0.06), Vector3(0.7, 0.36, 0.03), m.iron, false)
	var arm := Node3D.new()
	arm.name = "ware_brace_arm"
	pivot.add_child(arm)
	w["arm"] = arm
	L.box(arm, "lever_rod", Vector3(-0.55, 0.0, 0), Vector3(2.15, 0.05, 0.05), m.iron, false)
	L.box(arm, "pawl", Vector3(0.5, -0.16, 0), Vector3(0.2, 0.2, 0.08), m.brass, false)
	L.box(arm, "handle_grip", Vector3(-1.6, 0.0, 0), Vector3(0.06, 0.06, 0.24), m.brass, false)
	# A small ratchet sector beside the pivot, with one bright worn tooth.
	var tooth_mat := _tooth_material()
	w["tooth_mat"] = tooth_mat
	for i in 5:
		var mat: Material = tooth_mat if i == 2 else m.iron
		L.box(pivot, "ratchet_tooth_%d" % i, Vector3(-0.3 + 0.15 * i, -0.42, 0.06), Vector3(0.04, 0.09, 0.05), mat, false)


static func _lit_lantern(parent: Node3D, pos: Vector3, m: Dictionary) -> Node3D:
	var lantern := Node3D.new()
	lantern.name = "ware_hand_lantern"
	lantern.position = pos
	parent.add_child(lantern)
	# Upright, lit hand lantern — not the broken, chalked rubble prop.
	L.cylinder(lantern, "hood", Vector3(0, 0.34, 0), 0.05, 0.14, m.brass, false, 8)
	L.cylinder(lantern, "base", Vector3(0, 0.03, 0), 0.13, 0.06, m.brass, false, 8)
	for i in 4:
		var a := TAU * float(i) / 4.0
		L.box(lantern, "cage_%d" % i, Vector3(cos(a), 0.2, sin(a)) * 0.12, Vector3(0.02, 0.3, 0.02), m.iron, false)
	var wick := MeshInstance3D.new()
	var coal := SphereMesh.new()
	coal.radius = 0.05
	coal.height = 0.1
	wick.mesh = coal
	wick.material_override = m.ember
	wick.position = Vector3(0, 0.2, 0)
	lantern.add_child(wick)
	var glow := OmniLight3D.new()
	glow.name = "glow"
	glow.light_color = GLOW
	glow.light_energy = 0.0
	glow.omni_range = 3.4
	glow.position = Vector3(0, 0.2, 0)
	lantern.add_child(glow)
	lantern.set_meta("glow", glow)
	return lantern


static func _tooth_material() -> StandardMaterial3D:
	var tm := StandardMaterial3D.new()
	tm.albedo_color = TOOTH
	tm.metallic = 0.85
	tm.roughness = 0.35
	tm.emission_enabled = true
	tm.emission = TOOTH
	tm.emission_energy_multiplier = 1.2
	return tm


# =============================================================================
# Motion, cues, resolution
# =============================================================================

static func _advance_motion(w: Dictionary, dt: float) -> void:
	var motion: Variant = w.get("motion")
	if not motion is Dictionary:
		return
	var mo: Dictionary = motion
	mo["t"] = float(mo.get("t", 0.0)) + dt
	var dur := maxf(float(mo.get("dur", 0.5)), 0.001)
	var e := smoothstep(0.0, 1.0, clampf(float(mo["t"]) / dur, 0.0, 1.0))
	var kind := str(mo.get("kind", ""))
	var cradle: Variant = w.get("cradle")
	var glow: Variant = w.get("glow")
	var draw: Variant = w.get("draw")
	var arm: Variant = w.get("arm")
	match kind:
		"offer":
			if is_instance_valid(cradle):
				cradle.position.z = CRADLE_REST.z + 0.06 * sin(e * PI)
			if is_instance_valid(glow):
				glow.light_energy = lerpf(0.0, 1.1, e)
		"slide":
			if is_instance_valid(cradle):
				cradle.position.z = lerpf(CRADLE_REST.z, CRADLE_PASSED.z, e)
			if is_instance_valid(draw):
				draw.rotation.x = lerpf(0.0, -0.5, e)
			if is_instance_valid(glow):
				glow.light_energy = 1.1
		"clamp":
			if is_instance_valid(arm):
				arm.rotation.z = lerpf(0.0, -0.9, e)
			if is_instance_valid(glow):
				glow.light_energy = 1.1
		"unseen":
			if is_instance_valid(glow):
				glow.light_energy = lerpf(1.1, 0.0, e)
			if is_instance_valid(cradle):
				cradle.position.z = CRADLE_REST.z
	if float(mo["t"]) >= dur:
		w.erase("motion")


static func _ambient_cues(game, w: Dictionary) -> void:
	var tooth: Variant = w.get("tooth_mat")
	if tooth is StandardMaterial3D and bool(w.get("offered", false)) and not _resolved(game):
		# The bright worn tooth glints, inviting a look at the ratchet.
		tooth.emission_energy_multiplier = 1.2 + 0.7 * (0.5 + 0.5 * sin(float(w.get("t", 0.0)) * 4.0))
	if not bool(w.get("offered", false)):
		return
	var player: Variant = game.get("player")
	if player == null or not is_instance_valid(player):
		return
	var p: Vector3 = player.global_position
	if p.distance_to(DRAW_POS) > REACH and p.distance_to(BRACE_POS) > REACH and p.distance_to(CRADLE_REST) > 3.0:
		return
	if float(w.get("t", 0.0)) - float(w.get("cue_t", 0.0)) > 1.7:
		w["cue_t"] = float(w.get("t", 0.0))
		_sfx(game, "chain_strain", CRADLE_REST, 0.95)


static func _resolve(game, outcome: String) -> void:
	var st := _st(game)
	if st.is_empty():
		return
	st["ware_outcome"] = outcome
	var w := _ware(game)
	if not w.is_empty():
		w["offered"] = false
		w["motion"] = {"kind": "slide" if outcome == "passed" else "clamp", "t": 0.0, "dur": 0.7 if outcome == "passed" else 0.55}
	_sfx(game, "iron_release" if outcome == "passed" else "lever", CRADLE_REST, 1.0)
	_remember(game, outcome)


static func _restore(w: Dictionary, outcome: String) -> void:
	var cradle: Variant = w.get("cradle")
	var glow: Variant = w.get("glow")
	var draw: Variant = w.get("draw")
	var arm: Variant = w.get("arm")
	match outcome:
		"passed":
			if is_instance_valid(cradle):
				cradle.position = CRADLE_PASSED
			if is_instance_valid(draw):
				draw.rotation.x = -0.5
			if is_instance_valid(glow):
				glow.light_energy = 1.1
		"braced":
			if is_instance_valid(arm):
				arm.rotation.z = -0.9
			if is_instance_valid(glow):
				glow.light_energy = 1.1
		_:
			if is_instance_valid(glow):
				glow.light_energy = 0.0


# =============================================================================
# Memory & journal
# =============================================================================

static func _journal_spec(outcome: String) -> Dictionary:
	match outcome:
		"passed":
			return {"id": "story_ch1_ware_passed", "title": "THE LANTERN PASSES",
				"body": "Ware slid his lantern under the bar and I drew it through on the near-side release before the arch came down. The light goes with us — and so does the opening it left.",
				"short": "WARE'S LANTERN IS THROUGH — THE WAY IS LIT"}
		"braced":
			return {"id": "story_ch1_ware_braced", "title": "THE CRADLE HELD",
				"body": "I jammed the cradle catch and left Ware's lantern sheltered in the gap. The pursuers stay outside until the arch gives way.",
				"short": "THE CRADLE IS BRACED — THE GAP STAYS NARROW"}
	return {}


static func _remember(game, outcome: String) -> void:
	var bus: Variant = game.get("depth_bus")
	if bus != null:
		bus.npc_remembered.emit("ware", outcome)
	var spec := _journal_spec(outcome)
	if not spec.is_empty():
		game._story_event(spec.id, spec.title, spec.body, spec.short)


static func _sfx(game, name: String, pos: Vector3, pitch: float = 1.0) -> void:
	if game == null or not is_instance_valid(game):
		return
	game._sound_at(name, pos, pitch)
