extends RefCounted

## CHAPTER VII — THE LONG RELAY (finale district)
##
## When the Register's warrant was voided, the pressure the Register had kept
## in the city's pneumatic voice-tube network (the Relay) had nowhere to go.
## The mains burst along the whole line. Since then the tubes have been
## singing. Everyone up top assumed it was the Choir again, or echoes of the
## drowned. The voices are living. Three crews were sealed in the sorting wells
## under the Relay Hall when the mains blew, and they breathe through the tubes.
##
## The Lung, a great glass accumulator in the middle of the hall, holds what
## pressure is left: enough to lift TWO cages. There are three wells.
##   1. Route the Lung at the Routing Table (selector wheel). The floor mains
##      and the brass map light up along the chosen branch.
##   2. Open the Lung (lift lever). The chosen cage rises, its crew climb out
##      and walk to the Outfall muster.
## A third lift can be found without fighting:
##   * If Nell the signal fitter was saved in the opening (st.nell_saved), ring
##     the Fitters' Line. She opens her end of the Outfall cross-feed and talks
##     Caelen through the wheel on this side. (+1 lift, nothing lost.)
##   * Bleed the Register Main into the Lung. It works, and the Register's
##     whole archive of names, every capsule on the warrant line, burns in the
##     main. (+1 lift; the archive is gone.)
## Or seal the Relay with one well still below. The Outfall Gate (south) is
## the commitment point: it opens only when the line is settled.
##
## A few relay hollowed haunt the east gantry around the Register Main. Every
## route can be finished without fighting them: they never block the Lung,
## and the East Mains steam valve staggers the gantry without harming anyone.
##
## Echoes: Orchard heart_choice ("caelen" means Caelen is mute, so he taps on
## the tubes and Ilse speaks for him; "ilse" means Ilse is rooted in the
## trees, and her roots run along the mains so she can hear the wells), Hesk
## privacy (the Hesk name is only spoken if the family chose a public record),
## Nell, whether the player fought, and which well was left.
##
## The crews themselves (who they are, what they want, how they stand at the
## muster) and Dot's line from Dispatch live in relay_voices.gd. All optional.
##
## Parent contract:
##   build(game, root, st)   once per ch7_relay mount, after parent geometry.
##   step(game, st, delta)   every physics frame while mounted.
##   interact(game, use)     prompt / use near the player.
##   guide(st)               {text, target} objective marker.
## Parent sets st.exchange_done = true when it opens the west entry.
## This module sets st.line_done = true and st.line_choice on completion:
##   "all_nell" | "all_archive" | "left_sorters" | "left_runners" | "left_clerks"
## District: x 30..74, z -46..2, floor y 0. Entry west x 30, z -26..-18.
## Exit south x 48..56 at z 2 (Outfall Gate, raised once line_done).

const Twice = preload("res://scripts/chapters/asked_twice.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Voices = preload("res://scripts/chapters/relay_voices.gd")

const CHAPTER := "ch7_relay"
const META_KEY := "relay_line"

const X_MIN := 30.0
const X_MAX := 74.0
const Z_MIN := -46.0
const Z_MAX := 2.0
const ROOF_Y := 9.0
const ENTRY := Vector3(31.5, 0.0, -22.0)
const EXIT := Vector3(52.0, 0.0, 2.0)

const LUNG := Vector3(52.0, 0.0, -24.0)
const LUNG_LEVER := Vector3(52.0, 0.0, -19.4)
const TABLE := Vector3(43.0, 0.0, -24.0)
const SELECTOR := Vector3(43.0, 0.0, -20.4)
const SIGNAL_DESK := Vector3(36.0, 0.0, -32.0)
const CROSS_FEED := Vector3(61.0, 0.0, -1.6)
const REGISTER_MAIN := Vector3(70.6, 0.0, -18.0)
const STEAM_VALVE := Vector3(58.0, 0.0, -36.0)
const GATE_PANEL := Vector3(52.0, 0.0, -1.4)
const MUSTER := Vector3(52.0, 0.0, -5.0)
const BURST_AT := Vector3(46.0, 6.6, -24.0)
const GANTRY := Rect2(62.0, -26.0, 12.0, 16.0)

const START_CHARGES := 2
const MAX_CHARGES := 3
const CAGE_DEPTH := 5.4
const CAGE_SECONDS := 4.0
const GATE_SECONDS := 3.2
const REACH := 2.4
const WALK_SPEED := 2.6
const INTRO_TIMES := [0.0, 2.6, 6.4, 10.2]

const ORDER := ["sorters", "runners", "clerks"]
const POCKETS := {
	"sorters": {
		"name": "THE NIGHT SORTERS", "short": "SORTERS", "count": 5,
		"riser": Vector3(42.0, 0.0, -40.0), "tube": Vector3(42.0, 0.9, -45.45), "rot": 0.0,
	},
	"runners": {
		"name": "THE CAPSULE RUNNERS", "short": "RUNNERS", "count": 3,
		"riser": Vector3(66.0, 0.0, -36.0), "tube": Vector3(73.45, 0.9, -36.0), "rot": -PI * 0.5,
	},
	"clerks": {
		"name": "THE WARRANT CLERKS", "short": "CLERKS", "count": 4,
		"riser": Vector3(66.0, 0.0, -6.0), "tube": Vector3(73.45, 0.9, -6.0), "rot": -PI * 0.5,
	},
}
const ENEMIES := [
	["relay_hollow_1", Vector3(66.5, 0.05, -21.0), "acolyte"],
	["relay_hollow_2", Vector3(69.0, 0.05, -14.5), "shrieker"],
	["relay_hollow_3", Vector3(64.5, 0.05, -15.5), "shrieker"],
]

const BRASS_DIM := Color("5a4630")
const ROUTE_TEAL := Color("6fe9e0")
const LIFT_GOLD := Color("ffd27a")
const LOST_RED := Color("7a2a22")
const PRESSURE := Color("9fe6ff")
const ILSE_COL := Color("e6d5ff")
const NELL_COL := Color("ffb68a")
const CAELEN_COL := Color("c8dcff")
const WELL_COL := Color("d8c8a8")
const WARN := Color("ff6a4a")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"exchange_done": false,
		"nell_saved": false,
		"line_entered": false,
		"line_intro": 0,
		"line_intro_t": 0.0,
		"line_revealed": false,
		"line_heard": [],
		"line_route": "",
		"line_charges": START_CHARGES,
		"line_lifted": [],
		"line_lost": "",
		"line_archive_burned": false,
		"line_nell_called": false,
		"line_nell_feed": false,
		"line_vented": false,
		"line_dry_heard": false,
		"line_quiet": true,
		"line_done": false,
		"line_choice": "",
		"line_voices": {},
		"line_blankets": false,
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	_defaults(st)
	var m: Dictionary = game.mats
	var rt := {
		"time": 0.0,
		"intro_running": false,
		"lung_shown": float(st.line_charges),
		"cages": {},
		"figures": [],
		"tubes": {},
		"channels": {},
		"lamps": {},
		"gate": null,
		"gate_t": 1.0 if bool(st.line_done) else 0.0,
		"jets": {},
		"jet_t": {},
		"burst_car": null,
		"burst_car_t": 1.0 if int(st.line_intro) >= 1 else 0.0,
		"vent_t": 0.0,
		"murmur_t": 0.0,
		"archive_racks": [],
	}
	root.set_meta(META_KEY, rt)
	_build_shell(root, m)
	_build_lung(root, m, rt)
	_build_table(root, m, rt)
	_build_pockets(root, m, rt, st)
	_build_stations(root, m, rt, st)
	_build_gate(root, m, rt, st)
	_build_burst(root, m, rt, st)
	Voices.build(root, m, rt, st, POCKETS, MUSTER)
	_refresh_routes(rt, st)
	if not bool(st.line_done):
		for e: Array in ENEMIES:
			game._enemy(e[1], false, e[0], false, e[2])


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := _rt(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return
	if _ui_paused(game):
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	_check_entry(game, st)
	_step_intro(game, st, rt, dt)
	_step_lung(rt, st, dt)
	_step_cages(game, st, rt, dt)
	_step_figures(rt, dt)
	_step_jets(rt, dt)
	_step_murmur(game, st, rt, dt)
	_step_vent(game, rt, dt)
	_step_gate(rt, st, dt)
	_step_burst_car(rt, dt)
	Voices.step(game, st, rt, dt)
	if not bool(st.get("line_main_seen", false)) and game.player.global_position.distance_to(REGISTER_MAIN) < 7.0:
		st["line_main_seen"] = true
	if bool(st.line_quiet):
		for e: Array in ENEMIES:
			if (st.dead as Array).has(e[0]):
				st.line_quiet = false


static func interact(game, use := false) -> String:
	var rt := _rt(game)
	if rt.is_empty() or not is_instance_valid(game.player):
		return ""
	var p: Vector3 = game.player.global_position
	if p.x < X_MIN - 0.5 or p.x > X_MAX + 0.5 or p.z < Z_MIN - 0.5 or p.z > Z_MAX + 0.5:
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var mute := _heart(game, st) == "caelen"

	# Wells: speaking tubes
	for id: String in ORDER:
		var pk: Dictionary = POCKETS[id]
		var mouth: Vector3 = pk.tube
		if _near(p, Vector3(mouth.x, 0.0, mouth.z), REACH):
			if str(st.line_lost) == id:
				return "THE %s' TUBE  •  SEALED" % pk.short
			if not _is_lifted(st, id):
				var talk := Voices.tube(game, st, id, pk, p, use, _heart(game, st))
				if not talk.is_empty():
					return talk
			if use:
				_speak_tube(game, st, rt, id)
			if _is_lifted(st, id):
				return "%s ARE UP  •  THE TUBE IS QUIET" % pk.short
			return ("[ E ] TAP ON THE %s' TUBE" if mute else "[ E ] SPEAK INTO THE %s' TUBE") % pk.short

	if bool(st.line_done):
		if _near(p, GATE_PANEL, REACH + 0.6):
			return "THE OUTFALL IS OPEN  •  THE RIDE BACK WAITS SOUTH"
		return Voices.hall(game, st, rt, p, use)

	# Routing selector
	if _near(p, SELECTOR, REACH):
		var nxt := _next_route(st)
		if nxt.is_empty():
			return "EVERY BRANCH IS SETTLED"
		if use:
			_set_route(game, st, rt, nxt)
		var cur := str(st.line_route)
		var cur_txt := "NONE" if cur.is_empty() else str(POCKETS[cur].short)
		return "[ E ] ROUTE THE LUNG TO THE %s  (NOW: %s)" % [POCKETS[nxt].short, cur_txt]

	# Lung lift lever
	if _near(p, LUNG_LEVER, REACH):
		var route := str(st.line_route)
		if int(st.line_charges) <= 0:
			if _remaining(st).is_empty():
				return "THE LUNG IS SPENT  •  EVERY CAGE IS UP"
			return "THE LUNG IS EMPTY  •  FIND MORE PRESSURE OR SEAL THE LINE"
		if route.is_empty() or _is_lifted(st, route):
			return "THE LUNG  •  ROUTE IT AT THE TABLE FIRST"
		if _cage_moving(rt):
			return "A CAGE IS STILL RISING"
		if use:
			_lift(game, st, rt, route)
		return "[ E ] OPEN THE LUNG  •  LIFT %s  (%d LEFT)" % [POCKETS[route].name, int(st.line_charges)]

	# Fitters' line
	if _near(p, SIGNAL_DESK, REACH):
		if use:
			_ring_nell(game, st)
		if bool(st.line_nell_called):
			return "[ E ] THE FITTERS' LINE  •  NELL IS LISTENING"
		return "[ E ] RING THE FITTERS' LINE"

	# Outfall cross-feed wheel
	if _near(p, CROSS_FEED, REACH):
		if bool(st.line_nell_feed):
			return "CROSS-FEED OPEN  •  THE OUTFALL IS BREATHING INTO THE LUNG"
		if bool(st.line_nell_called):
			if use:
				_open_cross_feed(game, st, rt)
			return "[ E ] OPEN THE OUTFALL CROSS-FEED"
		if bool(st.nell_saved):
			return "CROSS-FEED  •  NEEDS A FITTER ON THE FAR END  •  RING THE FITTERS' LINE"
		return "CROSS-FEED  •  SEIZED  •  NOBODY ON THE FAR END"

	# Register Main
	if _near(p, REGISTER_MAIN, REACH + 0.4):
		if bool(st.line_archive_burned):
			return "THE REGISTER MAIN  •  ASH"
		if _remaining(st).is_empty():
			return "THE REGISTER MAIN  •  EVERY NAME IT CARRIES IS STILL IN IT"
		if _speaking(game):
			return "THE REGISTER MAIN  •  THE TUBES ARE STILL TALKING"
		if use:
			_burn_archive(game, st, rt)
		return "[ E ] BLEED THE REGISTER MAIN INTO THE LUNG  (BURNS THE ARCHIVE OF NAMES · CANNOT BE UNDONE)"

	# East mains steam valve
	if _near(p, STEAM_VALVE, REACH):
		if bool(st.line_vented) and float(rt.vent_t) <= 0.0:
			return "EAST MAINS  •  BLOWN"
		if not bool(st.line_vented):
			if use:
				_vent(game, st, rt)
			return "[ E ] BLOW THE EAST MAINS  •  STEAM ACROSS THE GANTRY"

	# Outfall Gate commitment
	if _near(p, GATE_PANEL, REACH + 0.6):
		if not bool(st.line_revealed):
			return "THE OUTFALL GATE  •  LOCKED WHILE THE LINE IS LIVE"
		var rem := _remaining(st)
		if rem.is_empty():
			if _cage_moving(rt):
				return "THE LAST CAGE IS STILL RISING"
			# Nobody is sealed in, or let out, in the middle of a sentence.
			if _speaking(game):
				return "THE OUTFALL GATE  •  THE TUBES ARE STILL TALKING"
			if use:
				_complete(game, st, rt, "")
			return "[ E ] SEAL THE RELAY AND OPEN THE OUTFALL"
		if int(st.line_charges) > 0:
			return "THE OUTFALL GATE  •  THE LUNG STILL HOLDS PRESSURE"
		if rem.size() == 1 and not _cage_moving(rt):
			# Nobody is sealed in, or let out, in the middle of a sentence.
			if _speaking(game):
				return "THE OUTFALL GATE  •  THE TUBES ARE STILL TALKING"
			var left: String = rem[0]
			if use and Twice.sure(game, left):
				_complete(game, st, rt, left)
			return "[ E ] SEAL THE RELAY  •  LEAVE %s BELOW  (CANNOT BE UNDONE)" % POCKETS[left].name
		return "THE OUTFALL GATE  •  THE LINE IS NOT SETTLED"
	return Voices.hall(game, st, rt, p, use)


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("line_done", false)):
		return {"text": "THE OUTFALL  •  RIDE BACK TO THE REGISTER", "target": EXIT + Vector3.UP}
	if not bool(st.get("exchange_done", false)):
		return {"text": "THE EXCHANGE  •  OPEN THE WAY TO THE RELAY", "target": ENTRY + Vector3.UP}
	if not bool(st.get("line_revealed", false)):
		return {"text": "THE LONG RELAY  •  LISTEN TO THE TUBES", "target": POCKETS.sorters.tube}
	var lifted: Array = st.get("line_lifted", [])
	var rem: Array = []
	for id: String in ORDER:
		if not lifted.has(id):
			rem.append(id)
	if rem.is_empty():
		return {"text": "EVERYONE IS UP  •  SEAL THE RELAY AT THE OUTFALL", "target": GATE_PANEL + Vector3.UP}
	var charges := int(st.get("line_charges", START_CHARGES))
	if charges > 0:
		var route := str(st.get("line_route", ""))
		if route.is_empty() or lifted.has(route):
			return {"text": "ROUTE THE LUNG  •  %d LIFT%s, %d WELLS" % [charges, "" if charges == 1 else "S", rem.size()], "target": SELECTOR + Vector3.UP}
		return {"text": "OPEN THE LUNG  •  LIFT %s" % POCKETS[route].short, "target": LUNG_LEVER + Vector3.UP}
	if bool(st.get("nell_saved", false)) and not bool(st.get("line_nell_called", false)):
		return {"text": "THE LUNG IS EMPTY  •  RING THE FITTERS' LINE", "target": SIGNAL_DESK + Vector3.UP}
	if bool(st.get("line_nell_called", false)) and not bool(st.get("line_nell_feed", false)):
		return {"text": "OPEN THE OUTFALL CROSS-FEED", "target": CROSS_FEED + Vector3.UP}
	if rem.size() == 1:
		# Show where the other way is before asking for a decision.
		var seen := bool(st.get("line_main_seen", false))
		return {"text": "THE LUNG IS EMPTY  •  BLEED THE REGISTER MAIN, OR SEAL THE LINE", "target": (GATE_PANEL if seen else REGISTER_MAIN) + Vector3.UP}
	return {"text": "FIND MORE PRESSURE", "target": LUNG + Vector3.UP}


static func runtime(game) -> Dictionary:
	return _rt(game)


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	for k: String in ["dead", "taken", "broken"]:
		if not st.get(k) is Array:
			st[k] = []
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = (d[k] as Array).duplicate() if d[k] is Array else d[k]
	Voices.repair(st)
	st.line_charges = clampi(int(st.line_charges), 0, MAX_CHARGES)
	st.line_intro = clampi(int(st.line_intro), 0, INTRO_TIMES.size())


static func _rt(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _near(p: Vector3, at: Vector3, r: float) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.6


static func _is_lifted(st: Dictionary, id: String) -> bool:
	return (st.line_lifted as Array).has(id)


static func _remaining(st: Dictionary) -> Array:
	var out: Array = []
	for id: String in ORDER:
		if not _is_lifted(st, id) and str(st.get("line_lost", "")) != id:
			out.append(id)
	return out


static func _next_route(st: Dictionary) -> String:
	var rem := _remaining(st)
	if rem.is_empty():
		return ""
	var cur := str(st.line_route)
	var i := rem.find(cur)
	return rem[(i + 1) % rem.size()] if i >= 0 else rem[0]


static func _heart(game, st: Dictionary) -> String:
	var own := str(st.get("heart_choice", ""))
	if not own.is_empty():
		return own
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get("ch5_orchard") is Dictionary:
		return str(((states as Dictionary)["ch5_orchard"] as Dictionary).get("heart_choice", ""))
	return ""


static func _hesk(game) -> String:
	var flags: Variant = game.get("story_flags")
	if flags is Array:
		return Hesk.result(game)
	return ""


static func _say(game, speaker: String, line: String, seconds: float, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


static func _speaking(game) -> bool:
	var n: Variant = game.get("narrative")
	return n is Object and is_instance_valid(n) and (n as Object).has_method("is_speaking") and bool((n as Object).call("is_speaking"))


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("show_style_banner"):
		(n as Object).call("show_style_banner", text, color)


## Caelen's line, or Ilse's for him when he gave his voice to the Orchard.
static func _caelen(game, st: Dictionary, line: String, for_him: String, seconds := 4.0) -> void:
	if _heart(game, st) == "caelen":
		_say(game, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, "CAELEN", line, seconds, CAELEN_COL)


static func _shake(game, amount: float) -> void:
	var scale := 0.4 if bool((game.settings as Dictionary).get("reduced_motion", false)) else 1.0
	game.camera_shake = maxf(float(game.camera_shake), amount * scale)


# =============================================================================
# Geometry
# =============================================================================

static func _mat(color: Color, glow := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.roughness = 0.6
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


static func _label(root: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = 8
	root.add_child(l)
	return l


static func _build_shell(root: Node3D, m: Dictionary) -> void:
	L.slab(root, "relay_floor", Rect2(X_MIN, Z_MIN, X_MAX - X_MIN, Z_MAX - Z_MIN), 0.0, m.floor)
	L.box(root, "relay_roof", Vector3(52.0, ROOF_Y + 0.4, -22.0), Vector3(45.0, 0.8, 49.0), m.dark)
	var h := ROOF_Y
	# West wall with the entry gap z -26..-18.
	L.box(root, "relay_west_n", Vector3(X_MIN - 0.5, h * 0.5, -36.0), Vector3(1.0, h, 20.0), m.stone)
	L.box(root, "relay_west_s", Vector3(X_MIN - 0.5, h * 0.5, -8.0), Vector3(1.0, h, 20.0), m.stone)
	L.box(root, "relay_west_lintel", Vector3(X_MIN - 0.5, 6.75, -22.0), Vector3(1.0, 4.5, 8.0), m.stone)
	L.box(root, "relay_north", Vector3(52.0, h * 0.5, Z_MIN - 0.5), Vector3(46.0, h, 1.0), m.stone)
	L.box(root, "relay_east", Vector3(X_MAX + 0.5, h * 0.5, -22.0), Vector3(1.0, h, 50.0), m.stone)
	# South wall with the Outfall gap x 48..56.
	L.box(root, "relay_south_w", Vector3(39.0, h * 0.5, Z_MAX + 0.5), Vector3(18.0, h, 1.0), m.stone)
	L.box(root, "relay_south_e", Vector3(65.0, h * 0.5, Z_MAX + 0.5), Vector3(18.0, h, 1.0), m.stone)
	L.box(root, "relay_south_lintel", Vector3(52.0, 7.25, Z_MAX + 0.5), Vector3(8.0, 3.5, 1.0), m.stone)
	# Entry vestibule: two short walls frame the west gap and lead into the hall.
	L.box(root, "vestibule_n", Vector3(34.0, 2.25, -26.5), Vector3(8.0, 4.5, 1.0), m.basalt)
	L.box(root, "vestibule_s", Vector3(34.0, 2.25, -17.5), Vector3(8.0, 4.5, 1.0), m.basalt)
	_label(root, Vector3(30.2, 4.9, -22.0), PI * 0.5, "THE LONG RELAY", LIFT_GOLD)
	_label(root, Vector3(52.0, 5.9, 1.9), PI, "OUTFALL", LIFT_GOLD)
	Signs.board(
		_label(root, Vector3(44.6, 3.1, 3.08), 0.0, "OUTFALL  •  TO THE REGISTER", LIFT_GOLD, 48),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron}
	)
	# Overhead mains: long brass pipes along the roof, fed from the Lung.
	for z: float in [-40.0, -24.0, -8.0]:
		var pipe := L.cylinder(root, "overhead_main", Vector3(52.0, 7.2, z), 0.32, 43.0, m.brass, false, 10)
		pipe.rotation.z = PI * 0.5
	for x: float in [38.0, 52.0, 66.0]:
		var pipe2 := L.cylinder(root, "overhead_spur", Vector3(x, 7.6, -22.0), 0.22, 47.0, m.copper, false, 8)
		pipe2.rotation.x = PI * 0.5
	for i in 6:
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(36.0 + i * 7.2, 6.4, -22.0 + (8.0 if i % 2 == 0 else -10.0))
		lamp.light_color = Color("ffc98a")
		lamp.light_energy = 0.9
		lamp.omni_range = 13.0
		root.add_child(lamp)


static func _build_lung(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var lung := Node3D.new()
	lung.name = "the_lung"
	lung.position = LUNG
	root.add_child(lung)
	L.cylinder(lung, "lung_base", Vector3(0, 0.4, 0), 3.0, 0.8, m.iron, true, 20)
	L.cylinder(lung, "lung_glass", Vector3(0, 4.0, 0), 2.5, 6.4, _mat(PRESSURE, 0.15, 0.22), true, 24)
	L.cylinder(lung, "lung_cap", Vector3(0, 7.4, 0), 2.8, 0.6, m.brass, false, 20)
	for a in 6:
		var ang := a * TAU / 6.0
		L.box(lung, "lung_rib", Vector3(cos(ang) * 2.62, 4.0, sin(ang) * 2.62), Vector3(0.2, 6.4, 0.2), m.brass, false)
	var col_mat := _mat(PRESSURE, 2.4, 0.75)
	var column := L.cylinder(lung, "lung_column", Vector3(0, 0.8, 0), 2.1, 1.0, col_mat, false, 20)
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 3.6, 0)
	glow.light_color = PRESSURE
	glow.omni_range = 11.0
	lung.add_child(glow)
	rt.lung_column = column
	rt.lung_mat = col_mat
	rt.lung_light = glow
	var gauge := _label(root, LUNG + Vector3(0, 2.3, 2.75), 0.0, "", PRESSURE, 40)
	Signs.board(
		gauge,
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "glow": true, "post": 1.5, "room": "LIFTS IN THE LUNG  3"}
	)
	rt.lung_gauge = gauge
	Signs.board(
		_label(root, LUNG + Vector3(0, 1.4, 2.75), 0.0, "THE LUNG", LIFT_GOLD, 56),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "post": 0.6}
	)
	var lever := L.lever(root, "lung_lever", LUNG_LEVER, m.iron, m.brass, "OPEN THE LUNG")
	rt.lung_lever = lever


static func _build_table(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	L.box(root, "routing_table", TABLE + Vector3(0, 0.5, 0), Vector3(6.0, 1.0, 4.0), m.timber)
	L.box(root, "routing_slate", TABLE + Vector3(0, 1.02, 0), Vector3(5.6, 0.04, 3.6), m.dark, false)
	Signs.board(
		_label(root, TABLE + Vector3(0, 2.2, -1.85), 0.0, "ROUTING TABLE", LIFT_GOLD, 56),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "both": true, "post": 1.2}
	)
	L.cylinder(root, "table_hub", TABLE + Vector3(0, 1.08, 0), 0.32, 0.1, m.brass, false, 12)
	var wheel := _handwheel(root, "selector_wheel", SELECTOR + Vector3(0, 1.1, 0), 0.55, m.brass, m.iron, m.copper, 0.0)
	L.box(root, "selector_post", SELECTOR + Vector3(0, 0.5, 0), Vector3(0.3, 1.0, 0.3), m.iron)
	rt.selector = wheel


static func _build_pockets(root: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	for id: String in ORDER:
		var pk: Dictionary = POCKETS[id]
		var riser: Vector3 = pk.riser
		# Shaft rim (low curb) around a 3 x 3 well, open grate drops below.
		for s: Array in [[Vector3(0, 0.15, -1.7), Vector3(3.8, 0.3, 0.4)], [Vector3(0, 0.15, 1.7), Vector3(3.8, 0.3, 0.4)],
				[Vector3(-1.7, 0.15, 0), Vector3(0.4, 0.3, 3.0)], [Vector3(1.7, 0.15, 0), Vector3(0.4, 0.3, 3.0)]]:
			L.box(root, "riser_curb_" + id, riser + s[0], s[1], m.iron)
		for x: float in [-1.6, 1.6]:
			L.box(root, "riser_post_" + id, riser + Vector3(x, 3.0, -1.6), Vector3(0.25, 6.0, 0.25), m.iron, false)
		L.box(root, "riser_head_" + id, riser + Vector3(0, 6.0, -1.6), Vector3(3.6, 0.4, 0.4), m.brass, false)
		var lifted := _is_lifted(st, id)
		var cage := Node3D.new()
		cage.name = "cage_" + id
		cage.position = riser + Vector3(0, 0.0 if lifted else -CAGE_DEPTH, 0)
		root.add_child(cage)
		L.box(cage, "cage_floor", Vector3(0, 0.05, 0), Vector3(2.8, 0.1, 2.8), m.iron, false)
		L.box(cage, "cage_roof", Vector3(0, 2.6, 0), Vector3(2.8, 0.12, 2.8), m.iron, false)
		for c: Vector2 in [Vector2(-1.3, -1.3), Vector2(1.3, -1.3), Vector2(-1.3, 1.3), Vector2(1.3, 1.3)]:
			L.box(cage, "cage_bar", Vector3(c.x, 1.3, c.y), Vector3(0.1, 2.6, 0.1), m.brass, false)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(0, 2.2, 0)
		lamp.light_color = WELL_COL
		lamp.light_energy = 1.2
		lamp.omni_range = 4.5
		cage.add_child(lamp)
		rt.cages[id] = {"node": cage, "t": 1.0 if lifted else 0.0, "rising": false, "spilled": lifted}
		var tube := L.add_speaking_tube(root, id, pk.tube, pk.rot, m.brass, m.iron)
		rt.tubes[id] = tube
		var sign_pos: Vector3 = pk.tube + Vector3(0, 2.6, 0)
		var sign_rot: float = pk.rot
		Signs.board(
			_label(root, sign_pos - Vector3(sin(sign_rot), 0, cos(sign_rot)) * 0.47, sign_rot, pk.name, WELL_COL, 48),
			sign_rot,
			m,
			{"hand": "plain", "mat": m.iron}
		)
		Signs.board(
			_label(root, riser + Vector3(0, 6.0, -1.33), 0.0, "WELL  •  " + str(pk.short), WELL_COL, 48),
			0.0,
			m,
			{"hand": "plain", "mat": m.iron}
		)
		# Floor main from the Lung to the riser: an L-shaped glowing channel.
		var mat := _mat(BRASS_DIM, 0.0)
		var lane := (ORDER.find(id) - 1) * 0.6
		var corner := Vector3(riser.x, 0.03, LUNG.z + lane)
		_channel(root, "main_" + id, LUNG + Vector3(0, 0.03, lane), corner, mat)
		L.box(root, "well_mouth_" + id, riser + Vector3(0, 0.012, 0), Vector3(3.0, 0.02, 3.0), m.dark, false)
		_channel(root, "main_" + id, corner, riser + Vector3(0, 0.03, 0), mat)
		# The same branch on the brass map, scaled into the table.
		var mini := _mat(BRASS_DIM, 0.0)
		var tip := TABLE + Vector3((riser.x - LUNG.x) / 14.0, 1.07, (riser.z - LUNG.z) / 14.0)
		_channel(root, "map_" + id, TABLE + Vector3(0, 1.07, 0), tip, mini, 0.12)
		L.cylinder(root, "map_well_" + id, tip, 0.18, 0.06, mini, false, 10)
		rt.channels[id] = [mat, mini]
		if lifted:
			for i in int(pk.count):
				_spawn_figure(root, rt, st, id, i, true)
		var jet := L.add_steam_jet(root, riser + Vector3(1.9, 0.4, 1.9), Vector3.UP)
		jet.emitting = false
		rt.jets[id] = jet
		rt.jet_t[id] = 0.0


static func _channel(root: Node3D, node_name: String, a: Vector3, b: Vector3, mat: Material, width := 0.34) -> void:
	var mid := (a + b) * 0.5
	var d := b - a
	if d.length() < 0.05:
		return
	var size := Vector3(absf(d.x) + width, 0.05, absf(d.z) + width)
	L.box(root, node_name, mid, size, mat, false)


static func _build_stations(root: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	# Fitters' signal desk.
	L.box(root, "signal_desk", SIGNAL_DESK + Vector3(0, 0.5, -0.9), Vector3(2.6, 1.0, 1.0), m.timber)
	L.add_speaking_tube(root, "fitters", SIGNAL_DESK + Vector3(0, 1.0, -1.5), 0.0, m.brass, m.iron)
	Signs.board(
		_label(root, SIGNAL_DESK + Vector3(0, 1.95, -1.25), 0.0, "FITTERS' LINE", NELL_COL, 48),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "post": 0.95}
	)
	# Outfall cross-feed wheel.
	L.box(root, "cross_feed_post", CROSS_FEED + Vector3(0, 0.6, 0), Vector3(0.4, 1.2, 0.4), m.iron)
	var cw := _handwheel(root, "cross_feed_wheel", CROSS_FEED + Vector3(0, 1.3, 0), 0.6, m.copper, m.iron, m.brass, 0.0)
	rt.cross_wheel = cw
	Signs.board(
		_label(root, CROSS_FEED + Vector3(0, 2.25, -0.09), PI, "OUTFALL CROSS-FEED", NELL_COL, 40),
		PI,
		m,
		{"hand": "plain", "mat": m.iron, "both": true, "post": 1.05}
	)
	# Register Main: flanged brass valve assembly & spoked crimson-enamel handwheel.
	L.box(root, "register_main_post", REGISTER_MAIN + Vector3(0.6, 0.8, 0), Vector3(0.6, 1.6, 0.6), m.iron)
	L.box(root, "register_main_cap", REGISTER_MAIN + Vector3(0.6, 1.64, 0), Vector3(0.74, 0.12, 0.74), m.brass, false)
	var stem := L.cylinder(root, "register_main_stem", REGISTER_MAIN + Vector3(1.36, 1.7, 0), 0.14, 1.9, m.copper, false, 10)
	stem.rotation.z = PI * 0.5
	for sx: float in [0.95, 1.85]:
		var fl := L.cylinder(root, "register_main_flange", REGISTER_MAIN + Vector3(sx, 1.7, 0), 0.26, 0.10, m.brass, false, 12)
		fl.rotation.z = PI * 0.5
	var rim_warn := _mat(Color("d85a26"), 0.0)
	rim_warn.roughness = 0.36
	rim_warn.metallic = 0.25
	_handwheel(root, "register_main_wheel", REGISTER_MAIN + Vector3(0.22, 1.7, 0), 0.70, rim_warn, m.iron, m.brass, PI * 0.5)
	var main := L.cylinder(root, "register_main_pipe", Vector3(73.0, 3.0, -18.0), 0.6, 6.0, m.brass, false, 12)
	main.rotation.x = 0.0
	for my: float in [0.8, 2.4, 4.2, 5.6]:
		L.cylinder(root, "register_main_collar", Vector3(73.0, my, -18.0), 0.72, 0.18, m.iron, false, 12)
	_label(root, REGISTER_MAIN + Vector3(2.4, 4.0, 0), -PI * 0.5, "REGISTER MAIN  •  WARRANT LINE", WARN, 44)
	var burned := bool(st.line_archive_burned)
	var cap_cyl := CylinderMesh.new()
	cap_cyl.top_radius = 0.10
	cap_cyl.bottom_radius = 0.10
	cap_cyl.height = 0.28
	cap_cyl.radial_segments = 8
	for r in 3:
		var rack := Node3D.new()
		rack.name = "archive_rack_%d" % r
		rack.position = Vector3(73.0, 0.0, [-23.4, -21.2, -13.4][r])
		root.add_child(rack)
		L.box(rack, "rack_frame", Vector3(0, 1.6, 0), Vector3(0.8, 3.2, 1.6), m.timber, true)
		# Brass shelf ledges & dark iron corner uprights framing the archive tubes.
		L.box(rack, "rack_crown", Vector3(-0.04, 3.25, 0), Vector3(0.92, 0.12, 1.72), m.brass, false)
		for sz: float in [-0.78, 0.78]:
			L.box(rack, "rack_stile", Vector3(-0.41, 1.6, sz), Vector3(0.08, 3.22, 0.08), m.iron, false)
		for y in 4:
			L.box(rack, "rack_shelf", Vector3(-0.44, 0.34 + y * 0.7, 0), Vector3(0.24, 0.05, 1.56), m.brass, false)
		var cap_mat := _mat(LOST_RED if burned else Color("dfcca4"), 0.0 if burned else 0.18)
		var cap_frames: Array[Transform3D] = []
		for y in 4:
			for zc in 3:
				cap_frames.append(Transform3D(Basis.IDENTITY, Vector3(-0.44, 0.52 + y * 0.7, -0.5 + zc * 0.5)))
		L.instances(rack, "name_capsules", cap_cyl, cap_mat, cap_frames).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rack.set_meta("cap_mat", cap_mat)
		rt.archive_racks.append(rack)
	# East mains steam valve and the gantry jets it feeds.
	L.box(root, "steam_valve_post", STEAM_VALVE + Vector3(0, 0.6, 0), Vector3(0.4, 1.2, 0.4), m.iron)
	_handwheel(root, "steam_valve_wheel", STEAM_VALVE + Vector3(0, 1.3, 0), 0.5, m.brass, m.iron, m.copper, 0.0)
	Signs.board(
		_label(root, STEAM_VALVE + Vector3(0, 2.2, 0.09), 0.0, "EAST MAINS", ROUTE_TEAL, 40),
		0.0,
		m,
		{"hand": "plain", "mat": m.iron, "both": true, "post": 1.0}
	)
	var gantry_jets: Array = []
	for z: float in [-24.0, -18.0, -12.0]:
		var gj := L.add_steam_jet(root, Vector3(62.4, 6.6, z), Vector3(1.0, -0.6, 0.0))
		gj.emitting = false
		gantry_jets.append(gj)
	rt.gantry_jets = gantry_jets
	# Open industrial iron-and-brass handrail framing the east gantry (replaces bare solid slab).
	var gx := GANTRY.position.x
	var gcz := GANTRY.get_center().y
	var glen := GANTRY.size.y
	var gr_iron: Array[Transform3D] = [
		Transform3D(Basis.from_scale(Vector3(0.14, 0.18, glen)), Vector3(gx, 0.09, gcz)),
		Transform3D(Basis.from_scale(Vector3(0.08, 0.07, glen)), Vector3(gx, 0.54, gcz)),
	]
	var gr_brass: Array[Transform3D] = [
		Transform3D(Basis.from_scale(Vector3(0.14, 0.09, glen + 0.16)), Vector3(gx, 1.02, gcz)),
	]
	for pi in 9:
		var pz := GANTRY.position.y + float(pi) * (glen / 8.0)
		var is_end := (pi == 0 or pi == 8)
		var pw := 0.16 if is_end else 0.09
		gr_iron.append(Transform3D(Basis.from_scale(Vector3(pw, 1.02, pw)), Vector3(gx, 0.51, pz)))
		gr_brass.append(Transform3D(Basis.from_scale(Vector3(pw + 0.06, 0.08, pw + 0.06)), Vector3(gx, 1.08, pz)))
	var gblk := BoxMesh.new()
	L.instances(root, "gantry_rail_iron", gblk, m.iron, gr_iron).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	L.instances(root, "gantry_rail_brass", gblk, m.brass, gr_brass).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Spoked cast-iron and brass industrial valve handwheel (local XY plane, spins around Z).
static func _handwheel(parent: Node3D, node_name: String, pos: Vector3, radius: float, rim_mat: Material, spoke_mat: Material, hub_mat: Material, yaw: float) -> Node3D:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	holder.rotation.y = yaw
	parent.add_child(holder)
	var rim := MeshInstance3D.new()
	rim.name = "rim"
	var torus := TorusMesh.new()
	torus.inner_radius = maxf(0.12, radius - 0.085)
	torus.outer_radius = radius
	torus.rings = 18
	torus.ring_segments = 8
	rim.mesh = torus
	rim.rotation.x = PI * 0.5
	rim.material_override = rim_mat
	holder.add_child(rim)
	var hub := L.cylinder(holder, "hub", Vector3.ZERO, radius * 0.24, 0.16, hub_mat, false, 12)
	hub.rotation.x = PI * 0.5
	for i in 3:
		var spoke := L.box(holder, "spoke_%d" % i, Vector3.ZERO, Vector3(radius * 1.88, 0.07, 0.065), spoke_mat, false)
		spoke.rotation.z = float(i) * PI / 3.0
	var grip := L.cylinder(holder, "grip", Vector3(radius - 0.04, 0.0, 0.12), 0.042, 0.18, hub_mat, false, 8)
	grip.rotation.x = PI * 0.5
	return holder


static func _build_gate(root: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	var gate := Node3D.new()
	gate.name = "outfall_gate"
	gate.position = Vector3(52.0, 2.75 if not bool(st.line_done) else 8.25, Z_MAX + 0.5)
	root.add_child(gate)
	L.box(gate, "gate_leaf", Vector3.ZERO, Vector3(8.0, 5.5, 0.5), m.iron, true)
	for x in 5:
		L.box(gate, "gate_band", Vector3(-3.2 + x * 1.6, 0, -0.3), Vector3(0.18, 5.5, 0.1), m.brass, false)
	rt.gate = gate
	L.box(root, "gate_panel", GATE_PANEL + Vector3(0, 0.6, -0.4), Vector3(1.2, 1.2, 0.3), m.iron)
	var lamp := _mat(LIFT_GOLD if bool(st.line_done) else WARN, 1.5)
	L.cylinder(root, "gate_lamp", GATE_PANEL + Vector3(0, 1.4, -0.4), 0.14, 0.2, lamp, false, 10)
	rt.gate_lamp = lamp


static func _build_burst(root: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	var jet := L.add_steam_jet(root, BURST_AT, Vector3(0.2, -1.0, 0.1))
	jet.emitting = int(st.line_intro) >= 1 and not bool(st.line_done)
	rt.burst_jet = jet
	var car := Node3D.new()
	car.name = "runaway_capsule_car"
	root.add_child(car)
	L.box(car, "car_body", Vector3.ZERO, Vector3(1.6, 0.9, 0.9), m.copper, false)
	L.cylinder(car, "car_capsule", Vector3(0, 0.6, 0), 0.25, 1.4, m.brass, false, 8).rotation.z = PI * 0.5
	rt.burst_car = car
	_place_car(rt)


static func _place_car(rt: Dictionary) -> void:
	var car: Node3D = rt.burst_car
	if not is_instance_valid(car):
		return
	var t := clampf(float(rt.burst_car_t), 0.0, 1.0)
	car.position = Vector3(lerpf(40.0, 70.5, t), lerpf(6.6, 0.45, t * t * t), -24.0)
	car.rotation.z = -0.9 * t * t


static func _spawn_figure(root: Node3D, rt: Dictionary, st: Dictionary, id: String, i: int, at_muster: bool) -> void:
	var pk: Dictionary = POCKETS[id]
	var fig := Node3D.new()
	fig.name = "rescued_%s_%d" % [id, i]
	var looks := Voices.dress(fig, id, i, st)
	var pose := Voices.pose(st, id, i, POCKETS, MUSTER)
	var target: Vector3 = pose.at
	var start: Vector3 = pk.riser + Vector3(-0.6 + (i % 3) * 0.6, 0.1, -0.4 + floorf(i / 3.0) * 0.6)
	fig.position = target if at_muster else start
	fig.rotation.y = pose.yaw if at_muster else 0.0
	root.add_child(fig)
	var path: Array = []
	var side := (i % 3) * 0.7
	match id:
		"sorters":
			path = [Vector3(38.5 + side, 0, -38.0), Vector3(38.5 + side, 0, -8.0)]
		"runners":
			path = [Vector3(60.0 + side, 0, -31.0), Vector3(60.0 + side, 0, -8.0)]
		_:
			path = [Vector3(60.0 + side, 0, -6.5)]
	path.append(target)
	var f := {"node": fig, "id": id, "i": i, "target": target, "yaw": pose.yaw, "path": path,
		"leg": path.size() - 1 if at_muster else 0, "delay": 0.0 if at_muster else 0.35 * i}
	f.merge(looks)
	Voices.set_lamp(f, pose.lamp)
	(rt.figures as Array).append(f)


# =============================================================================
# Step pieces
# =============================================================================

static func _check_entry(game, st: Dictionary) -> void:
	if bool(st.line_entered) or not bool(st.exchange_done):
		return
	var p: Vector3 = game.player.global_position
	if p.x > X_MIN + 4.0 and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX:
		st.line_entered = true
		game._story_event("line_enter", "CHAPTER VII  •  THE LONG RELAY",
			"With the warrant voided, the Register let go of everything it was holding in the voice tubes at once. The mains burst along the whole line. Up in the city they say the tubes have been singing ever since. Down here I can hear them myself.",
			"CHAPTER VII  •  THE LONG RELAY")
		game._on_checkpoint_reached("relay_line_entered", "The Last Line")


static func _step_intro(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	if not bool(st.line_entered) or int(st.line_intro) >= INTRO_TIMES.size():
		return
	st.line_intro_t = float(st.line_intro_t) + dt
	while int(st.line_intro) < INTRO_TIMES.size() and float(st.line_intro_t) >= float(INTRO_TIMES[int(st.line_intro)]):
		var stage := int(st.line_intro)
		st.line_intro = stage + 1
		_intro_beat(game, st, rt, stage)


static func _intro_beat(game, st: Dictionary, rt: Dictionary, stage: int) -> void:
	match stage:
		0:
			# The mains burst overhead; a capsule car breaks loose along the rail.
			var jet: GPUParticles3D = rt.burst_jet
			if is_instance_valid(jet):
				jet.emitting = true
			rt.burst_car_t = 0.0
			game._sound_at("iron_release", BURST_AT, 0.7)
			game._sound_at("gear_grind", Vector3(40.0, 6.6, -24.0), 0.8)
			_shake(game, 0.3)
			game._message("THE RELAY MAINS ARE BURSTING", 3.0)
		1:
			for id: String in ORDER:
				L.set_speaking_tube_active(rt.tubes[id], true)
			game._sound_at("choir_whisper", LUNG, 0.8)
			_say(game, "— THE TUBES —", "...present... present... present... present...", 3.6, WELL_COL)
		2:
			for id: String in ORDER:
				L.set_speaking_tube_active(rt.tubes[id], id == "sorters")
			_say(game, "— THE SORTERS' TUBE —", "*coughing* ...Hello? Those are boots. Someone's walking about up there.", 4.0, WELL_COL)
			_say(game, "— THE SORTERS' TUBE —", "We're not the Choir. We're not echoes. We're the night shift, and we're breathing, for now.", 4.8, WELL_COL)
		3:
			L.set_speaking_tube_active(rt.tubes.sorters, false)
			st.line_revealed = true
			if not (st.line_heard as Array).has("sorters"):
				(st.line_heard as Array).append("sorters")
			var body := "The singing in the tubes was never the Choir. There are people under the Relay Hall, three crews sealed in the sorting wells when the mains blew, breathing what comes down the tubes. The Lung in the middle of the hall still holds enough pressure to lift two cages. There are three wells."
			game._story_event("line_living", "THE VOICES ARE LIVING", body, "THE VOICES ARE LIVING  •  THREE WELLS, TWO LIFTS")
			var heart := _heart(game, st)
			if heart == "ilse":
				_say(game, "THE RELAY — ILSE'S VOICE", "...my roots run along these mains, love. i can feel them breathing down there. the east wells are smaller. there are children in one...", 6.0, ILSE_COL)
			elif heart == "caelen":
				_say(game, "ILSE", "They can't hear you, Caelen. Tap on the tubes. I'll say the rest.", 4.2, ILSE_COL)
			else:
				_say(game, "CAELEN", "Living. All this time they've been living, and the whole city called it singing.", 4.4, CAELEN_COL)


static func _step_lung(rt: Dictionary, st: Dictionary, dt: float) -> void:
	var target := float(st.line_charges)
	rt.lung_shown = move_toward(float(rt.lung_shown), target, dt * 0.6)
	var frac := clampf(float(rt.lung_shown) / float(MAX_CHARGES), 0.0, 1.0)
	var col: Node3D = rt.lung_column
	if is_instance_valid(col):
		var hgt := maxf(0.05, frac * 6.2)
		col.scale = Vector3(1.0, hgt, 1.0)
		col.position.y = 0.8 + hgt * 0.5
	var surge := 0.5 + 0.5 * sin(float(rt.time) * 3.1)
	var mat: StandardMaterial3D = rt.lung_mat
	mat.emission_energy_multiplier = 0.6 + frac * 2.0 + surge * 0.4 * frac
	var light: OmniLight3D = rt.lung_light
	light.light_energy = 0.3 + frac * 2.4
	var gauge: Label3D = rt.lung_gauge
	gauge.text = "LIFTS IN THE LUNG  %d" % int(st.line_charges)


static func _step_cages(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	for id: String in ORDER:
		var c: Dictionary = rt.cages[id]
		if not bool(c.rising):
			continue
		c.t = minf(1.0, float(c.t) + dt / CAGE_SECONDS)
		var e := 1.0 - pow(1.0 - float(c.t), 3.0)
		var node: Node3D = c.node
		node.position.y = lerpf(-CAGE_DEPTH, 0.0, e)
		if float(c.t) >= 1.0:
			c.rising = false
			if not bool(c.spilled):
				c.spilled = true
				for i in int(POCKETS[id].count):
					_spawn_figure(game.level_root, rt, st, id, i, false)
				game._sound_at("iron_release", POCKETS[id].riser, 1.1)
				_cage_up_line(game, st, id)


static func _step_figures(rt: Dictionary, dt: float) -> void:
	for f: Dictionary in rt.figures:
		var node: Node3D = f.node
		if not is_instance_valid(node):
			continue
		if float(f.delay) > 0.0:
			f.delay = float(f.delay) - dt
			continue
		var path: Array = f.path
		var to: Vector3 = path[int(f.leg)]
		var d := to - node.position
		d.y = 0.0
		if d.length() <= 0.05:
			if int(f.leg) < path.size() - 1:
				f.leg = int(f.leg) + 1
			else:
				node.rotation.y = lerp_angle(node.rotation.y, float(f.yaw), minf(1.0, dt * 4.0))
			continue
		node.position += d.normalized() * minf(d.length(), WALK_SPEED * dt)
		node.rotation.y = atan2(d.x, d.z)


static func _step_jets(rt: Dictionary, dt: float) -> void:
	for id: String in ORDER:
		var t := float(rt.jet_t[id])
		if t > 0.0:
			t -= dt
			rt.jet_t[id] = t
			if t <= 0.0:
				(rt.jets[id] as GPUParticles3D).emitting = false


static func _step_murmur(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	if not bool(st.line_revealed) or bool(st.line_done):
		return
	rt.murmur_t = float(rt.murmur_t) + dt
	var period := 7.0
	var rem := _remaining(st)
	if rem.is_empty():
		return
	var slot := int(float(rt.murmur_t) / period) % rem.size()
	var live := fmod(float(rt.murmur_t), period) < 1.6
	for id: String in ORDER:
		var want: bool = live and rem[slot] == id
		var tube: Node3D = rt.tubes[id]
		if bool(tube.get_meta("speaking", false)) != want:
			L.set_speaking_tube_active(tube, want)


static func _step_vent(game, rt: Dictionary, dt: float) -> void:
	if float(rt.vent_t) <= 0.0:
		return
	rt.vent_t = float(rt.vent_t) - dt
	for e: Variant in game.enemies:
		if not is_instance_valid(e):
			continue
		var n := e as Node3D
		if not str(n.get_meta("id", "")).begins_with("relay_"):
			continue
		var p := n.global_position
		if GANTRY.grow(1.0).has_point(Vector2(p.x, p.z)):
			n.set_meta("stagger", maxf(float(n.get_meta("stagger", 0.0)), 1.0))
	if float(rt.vent_t) <= 0.0:
		for j: Variant in rt.gantry_jets:
			(j as GPUParticles3D).emitting = false


static func _step_gate(rt: Dictionary, st: Dictionary, dt: float) -> void:
	if not bool(st.line_done) or float(rt.gate_t) >= 1.0:
		return
	rt.gate_t = minf(1.0, float(rt.gate_t) + dt / GATE_SECONDS)
	var gate: Node3D = rt.gate
	gate.position.y = lerpf(2.75, 8.25, smoothstep(0.0, 1.0, float(rt.gate_t)))


static func _step_burst_car(rt: Dictionary, dt: float) -> void:
	if float(rt.burst_car_t) >= 1.0:
		return
	rt.burst_car_t = minf(1.0, float(rt.burst_car_t) + dt / 2.2)
	_place_car(rt)


static func _cage_moving(rt: Dictionary) -> bool:
	for id: String in ORDER:
		if bool(rt.cages[id].rising):
			return true
	return false


static func _refresh_routes(rt: Dictionary, st: Dictionary) -> void:
	for id: String in ORDER:
		var col := BRASS_DIM
		var glow := 0.0
		if _is_lifted(st, id):
			col = LIFT_GOLD
			glow = 1.2
		elif str(st.line_lost) == id:
			col = LOST_RED
			glow = 0.4
		elif str(st.line_route) == id:
			col = ROUTE_TEAL
			glow = 2.2
		for m: Variant in rt.channels[id]:
			var mat := m as StandardMaterial3D
			mat.albedo_color = col
			mat.emission_enabled = glow > 0.0
			mat.emission = col
			mat.emission_energy_multiplier = glow
	var lamp: StandardMaterial3D = rt.gate_lamp
	var ready := bool(st.line_done)
	lamp.albedo_color = LIFT_GOLD if ready else WARN
	lamp.emission = lamp.albedo_color


## Exposed for tests and the HUD: what the floor main for a well looks like.
static func route_color(game, id: String) -> Color:
	var rt := _rt(game)
	if rt.is_empty():
		return Color.BLACK
	return (rt.channels[id][0] as StandardMaterial3D).albedo_color


# =============================================================================
# Actions
# =============================================================================

static func _speak_tube(game, st: Dictionary, rt: Dictionary, id: String) -> void:
	var mute := _heart(game, st) == "caelen"
	var first := not (st.line_heard as Array).has(id)
	if first:
		(st.line_heard as Array).append(id)
	Voices.spoke(st, id)
	if not bool(st.line_revealed):
		st.line_revealed = true
		st.line_intro = INTRO_TIMES.size()
		game._story_event("line_living", "THE VOICES ARE LIVING",
			"I put my ear to the tube and something coughed back. There are people under the Relay Hall, three crews sealed in the sorting wells, breathing what comes down the tubes. The Lung still holds enough for two lifts. There are three wells.",
			"THE VOICES ARE LIVING  •  THREE WELLS, TWO LIFTS")
	var spk := "— THE %s' TUBE —" % POCKETS[id].short
	L.set_speaking_tube_active(rt.tubes[id], true)
	game._sound_at("choir_whisper", POCKETS[id].tube, 1.15)
	if mute:
		game._sound_at("lever", POCKETS[id].tube, 1.6)
		_say(game, spk, "...knocking. Somebody's knocking. Knock twice if you can hear us. ...Twice. Thank God.", 4.0, WELL_COL)
	if _is_lifted(st, id):
		return
	var hesk := _hesk(game)
	match id:
		"sorters":
			_say(game, spk, "Five of us. Marrit's leg is under a sorting frame, but we can carry her. The air comes and goes with the tubes.", 4.8, WELL_COL)
			if first:
				_say(game, spk, "We've been sorting the city's post for thirty years. Never thought we'd be the parcel.", 4.0, WELL_COL)
		"runners":
			_say(game, spk, "It's Tam. I'm the oldest. Jory and the little one are with me. We were racing capsules when it blew. We weren't meant to be down here.", 5.4, WELL_COL)
			if first:
				_say(game, spk, "The little one keeps asking whether the singing's for us. I told her yes.", 4.2, WELL_COL)
		"clerks":
			_say(game, spk, "Warrant office. Four of us. We stamped every name that went up that line, and when the warrant was voided the line came back down on us.", 5.4, WELL_COL)
			if hesk == Hesk.PRIVATE and first:
				_say(game, spk, "There was one family we never got onto the drum. Someone took them home first. I was glad. Don't tell the Register.", 4.8, WELL_COL)
			elif first:
				_say(game, spk, "If there are only two lifts, we know where we come in the queue. We wrote the queue.", 4.4, WELL_COL)
	if first:
		var heard := (st.line_heard as Array).size()
		if heard == ORDER.size():
			_caelen(game, st, "Twelve people. Two lifts. There has to be more pressure somewhere on this line.",
				"He's counting on his fingers. Twelve people, two lifts. He wants more pressure, and he's already looking for it.", 4.6)


static func _set_route(game, st: Dictionary, rt: Dictionary, id: String) -> void:
	st.line_route = id
	_refresh_routes(rt, st)
	var wheel: Node3D = rt.selector
	if is_instance_valid(wheel):
		wheel.rotation.z = ORDER.find(id) * TAU / 3.0
	game._sound_at("gear_grind", SELECTOR, 1.3)
	game._message("LUNG ROUTED  •  %s" % POCKETS[id].name, 2.6)


static func _lift(game, st: Dictionary, rt: Dictionary, id: String) -> void:
	Voices.hush(game)
	st.line_charges = int(st.line_charges) - 1
	(st.line_lifted as Array).append(id)
	st.line_route = ""
	var c: Dictionary = rt.cages[id]
	c.rising = true
	rt.jets[id].emitting = true
	rt.jet_t[id] = CAGE_SECONDS
	var lever: Node3D = rt.lung_lever
	if is_instance_valid(lever) and lever.has_meta("lever_arm"):
		(lever.get_meta("lever_arm") as Node3D).rotation.x = -0.4
	game._sound_at("iron_release", LUNG, 0.6)
	game._sound_at("gear_grind", POCKETS[id].riser, 0.9)
	_shake(game, 0.18)
	_refresh_routes(rt, st)
	game._message("THE LUNG EXHALES  •  THE %s' CAGE IS RISING" % POCKETS[id].short, 3.4)
	if int(st.line_charges) == 0 and _remaining(st).size() > 0 and not bool(st.line_dry_heard):
		st.line_dry_heard = true
		_dry_line(game, st)
	game._on_checkpoint_reached("relay_lift_%d" % (st.line_lifted as Array).size(), "The Last Line")


static func _dry_line(game, st: Dictionary) -> void:
	var rem := _remaining(st)
	if rem.size() != 1:
		return
	var id: String = rem[0]
	var spk := "— THE %s' TUBE —" % POCKETS[id].short
	var known := Voices.dry_line(st, id)
	match id if known.is_empty() else "":
		"":
			_say(game, "%s — DOWN THE TUBE" % known[0], known[1], 4.6, WELL_COL)
		"sorters":
			_say(game, spk, "...We heard it. The big lung went quiet. ...That's all right. Sorters know what a full sack is.", 5.0, WELL_COL)
		"runners":
			_say(game, spk, "Hello? Is it us next? The little one's asking. ...Hello?", 4.2, WELL_COL)
		"clerks":
			_say(game, spk, "Good. That's the right order. Leave us. Somebody ought to stay down here with the paperwork.", 4.6, WELL_COL)
	game._message("THE LUNG IS EMPTY  •  ONE WELL STILL BELOW", 4.0)


static func _cage_up_line(game, st: Dictionary, id: String) -> void:
	var known := Voices.cage_line(st, id)
	match id if known.is_empty() else "":
		"":
			_say(game, Voices.FULL[known[0]], known[1], 4.2, WELL_COL)
		"sorters":
			_say(game, "MARRIT — NIGHT SORTER", "Air. Real air. Put me down by the gate, lads, I'll wait for the rest.", 4.2, WELL_COL)
		"runners":
			_say(game, "TAM — RUNNER", "Told you it was for us. Told you.", 3.4, WELL_COL)
		"clerks":
			_say(game, "WARRANT CLERK", "We didn't expect a lift. ...Thank you. We'll stand at the back.", 4.0, WELL_COL)


static func _ring_nell(game, st: Dictionary) -> void:
	game._sound_at("bell", SIGNAL_DESK + Vector3.UP, 1.6)
	if not bool(st.nell_saved):
		game._message("STATIC ON THE FITTERS' LINE  •  NOBODY ON THE FAR END", 3.6)
		game._story_event("line_fitters_dead", "THE FITTERS' LINE",
			"I rang the fitters' board for the whole east section. Static. Whoever should have been at the far end of this line isn't there any more.", "")
		return
	if bool(st.line_nell_called):
		var tip := "Cross-feed's south by the Outfall. I'm holding my side open. Turn yours, love."
		if bool(st.line_nell_feed):
			tip = "Gauge says your Lung took it. Good. I'll keep the outfall breathing till you're out."
		_say(game, "NELL — FITTERS' LINE", tip, 4.0, NELL_COL)
		return
	st.line_nell_called = true
	_say(game, "NELL — FITTERS' LINE", "That's the Relay Hall bell. Is that you? It's Nell. The fitter you pulled out at the start. I owe you a breath, and I know exactly where to find one.", 6.0, NELL_COL)
	_say(game, "NELL — FITTERS' LINE", "The Outfall main's venting into the street, all of it wasted. I'm at the far valve. Turn the cross-feed on your side, south by the gate, and it'll blow back into your Lung.", 6.0, NELL_COL)
	if _heart(game, st) == "caelen":
		_say(game, "ILSE", "He's nodding at the tube, Nell. He can't speak. He's nodding very hard.", 4.0, ILSE_COL)
		_say(game, "NELL — FITTERS' LINE", "Then I'll talk for both of us. I'm good at it.", 3.4, NELL_COL)
	game._story_event("line_nell", "NELL ON THE LINE",
		"Nell, the signal fitter from the flood, answered the fitters' bell. She's at the far end of the Outfall main and can turn its wasted pressure back into the Lung if I open the cross-feed on this side.",
		"NELL IS ON THE LINE  •  OPEN THE OUTFALL CROSS-FEED")


static func _open_cross_feed(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.line_nell_feed):
		return
	st.line_nell_feed = true
	st.line_charges = mini(MAX_CHARGES, int(st.line_charges) + 1)
	var w: Node3D = rt.cross_wheel
	if is_instance_valid(w):
		w.rotation.z = PI
	game._sound_at("gear_grind", CROSS_FEED, 1.0)
	game._sound_at("iron_release", LUNG, 1.2)
	_say(game, "NELL — FITTERS' LINE", "Feel that? That's the street's breath, coming home. One more lift in your Lung.", 4.4, NELL_COL)
	game._message("CROSS-FEED OPEN  •  THE LUNG FILLS  •  ONE MORE LIFT", 4.0)


static func _burn_archive(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.line_archive_burned):
		return
	st.line_archive_burned = true
	st.line_charges = mini(MAX_CHARGES, int(st.line_charges) + 1)
	for rack: Variant in rt.archive_racks:
		var r := rack as Node3D
		var cm := r.get_meta("cap_mat") as StandardMaterial3D
		cm.albedo_color = LOST_RED
		cm.emission = Color("ff7a3a")
		cm.emission_energy_multiplier = 0.3
		L.add_steam_jet(r, Vector3(-0.5, 3.4, 0), Vector3.UP, Color(0.35, 0.3, 0.28, 0.6))
	game._sound_at("iron_release", REGISTER_MAIN, 0.55)
	game._sound_at("gear_grind", REGISTER_MAIN, 0.7)
	_shake(game, 0.22)
	var hesk := _hesk(game)
	var body := "I opened the Register Main into the Lung. Every capsule on the warrant line, every name the Register ever took down, went through the main as ash and became one more breath. Whatever the Register knew about this city, it doesn't know it now."
	if hesk == Hesk.PUBLIC:
		body += " Pip Hesk's entry was in there, the public one I'd made sure of. The paper is gone. The Orchard still says the name."
	elif hesk == Hesk.PRIVATE:
		body += " The Hesk name was never in it. I'd already seen to that."
	game._story_event("line_archive", "THE ARCHIVE OF NAMES", body, "THE ARCHIVE BURNS  •  ONE MORE LIFT")
	if _heart(game, st) == "ilse":
		_say(game, "THE RELAY — ILSE'S VOICE", "...all those names. sera's handwriting, going up the pipe like seeds. i'll remember the ones i can...", 5.0, ILSE_COL)
	else:
		_caelen(game, st, "Sera spent her life on that ledger. I'll tell her myself.",
			"He's burned the ledger. He'll tell Sera. ...I'll tell Sera. He'll stand next to me.", 4.4)


static func _vent(game, st: Dictionary, rt: Dictionary) -> void:
	st.line_vented = true
	rt.vent_t = 7.0
	for j: Variant in rt.gantry_jets:
		(j as GPUParticles3D).emitting = true
	game._sound_at("iron_release", Vector3(66.0, 5.0, -18.0), 0.8)
	game._message("THE EAST MAINS BLOW  •  THE GANTRY IS BLIND WITH STEAM", 3.6)


static func _complete(game, st: Dictionary, rt: Dictionary, left: String) -> void:
	if bool(st.line_done):
		return
	var choice := ""
	if left.is_empty():
		choice = "all_archive" if bool(st.line_archive_burned) else "all_nell"
	else:
		choice = "left_" + left
		st.line_lost = left
		L.set_speaking_tube_active(rt.tubes[left], false)
	st.line_choice = choice
	st.line_done = true
	st.line_route = ""
	_refresh_routes(rt, st)
	Voices.hush(game)
	Voices.settle(rt, st, POCKETS, MUSTER)
	var gjet: GPUParticles3D = rt.burst_jet
	if is_instance_valid(gjet):
		gjet.emitting = false
	game._sound_at("gear_grind", GATE_PANEL, 0.75)
	game._sound_at("bell", EXIT + Vector3.UP * 3.0, 0.9)
	var heart := _heart(game, st)
	var hesk := _hesk(game)
	var body := ""
	if left.is_empty():
		body = "Twelve people came up out of the wells and stood by the Outfall Gate in the order they came up. Nobody stayed below."
		if choice == "all_nell":
			body += " Nell turned the street's wasted breath back into the Lung. The Register's archive is still in its main, every name in it."
		else:
			body += " It cost the Register its memory. The whole archive of names went up the main as ash, and the wells are empty."
	else:
		var nm: String = POCKETS[left].name
		body = "I sealed the Relay with %s still below. The Lung had nothing left, and I chose not to spend what else was on the line." % nm.to_lower()
		body += Voices.journal(st, left)
		match left:
			"sorters":
				body += " The sorters' tube said, quite calmly, that they would sort themselves into a good order and wait."
			"runners":
				body += " The runners' tube kept asking whether the singing was for them. I didn't answer it."
			"clerks":
				body += " The last thing up their tube was a stamp coming down on paper, once."
	if bool(st.line_quiet):
		body += " Nobody on the gantry was killed tonight, not even the hollowed."
	if bool(st.line_nell_called) and not left.is_empty():
		body += " Nell stayed on the line until the gate went up anyway."
	if hesk == Hesk.PUBLIC:
		body += " At the muster somebody read the names off a sorter's docket, and a small voice in the tubes answered for Pip."
	elif hesk == Hesk.PRIVATE:
		body += " Before the tubes went still, someone down the line knocked once, twice, once."
	body += " On the way out I heard a key tapping behind the night line's glass. That wire runs to the Reach. It was cut seven years ago."
	game._story_event("line_" + choice, "THE LONG RELAY", body, "")
	if left.is_empty():
		_say(game, "MARRIT — NIGHT SORTER", "That's everyone. Every last parcel. Open the gate, Lock-smith.", 4.4, WELL_COL)
	elif left != "sorters":
		_say(game, "MARRIT — NIGHT SORTER", "...Open the gate. We'll walk out quiet.", 3.6, WELL_COL)
	if heart == "caelen":
		_say(game, "ILSE", "He's done. Look at his hands, they won't stop shaking. ...Somebody's tapping on the night line. Take us up at Junction.", 4.8, ILSE_COL)
	elif heart == "ilse":
		_say(game, "THE RELAY — ILSE'S VOICE", "...the tubes are quiet now. only the night line's tapping. go up and see who it is, love. my sister will wait...", 5.0, ILSE_COL)
	else:
		_say(game, "CAELEN", "The line's settled. Somebody's still tapping on the night wire. I'll go up at Junction and follow it.", 3.8, CAELEN_COL)
	_banner(game, "THE LONG RELAY IS STILL", LIFT_GOLD if left.is_empty() else LOST_RED)
	game._message("THE OUTFALL GATE RISES  •  THE RIDE BACK WAITS SOUTH", 5.0)
