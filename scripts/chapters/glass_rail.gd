extends RefCounted

## CHAPTER IX — THE GLASS PARISH (EAST DISTRICT: THE NEON VIADUCT & TRANSIT RAIL)
##
## Original cyberpunk-inspired dark-fantasy gaslamp medieval neon-magic city in rain.
## Footprint: x = 19..56, z = -26..18. Open approaches on all sides, especially west
## (z = 0 Lantern Plaza arch) and south (z = 18 wet avenue). Parent supplies continuous
## solid ground at y = 0 and drives district phases ("live" | "blackout" | "free").
##
## Architecture & Landmarks:
##   · West Neon-Gothic Entry Arch (open z = -4.6..4.6 at x = 20.2) framing the rain-
##     slicked Lantern Plaza and elevated Neon Viaduct skyline.
##   · Vesper's Rain-Glass Awning & Parish Vox-Kiosk (SW corner, reactive NPC).
##   · South Boarding Concourse (y = 4.2) reached via gentle South Boarding Stair.
##   · Neon Kinetic Elevated Rail (x = 38.5, z = 5.2 .. -13.0, y = 4.2): rideable
##     glass-brass carriage beneath five pulsing gothic-neon viaduct arches, with
##     retractable boarding gates, sparkling pantograph, and call-switches at both ends.
##   · North Terminus Spire (y = 4.2): vaulted stained-glass hall housing the Transit
##     Seal Reliquary behind three retracting brass-and-neon ward-clamps.
##   · East Signal Alley, East Elevated Catwalk (y = 4.2), Upper Signal Loft (y = 7.0),
##     Terminus Fuse Overhang, and Hidden Clerestory Secret Stash behind a smashable
##     frosted-glass barricade.
##   · West Return Shortcut: NW Return Balcony & Counterweighted Iron-Glass Drop-Ramp
##     (y = 4.2 -> 0.0) landing beside the West Entry Arch at (22.8, 0.0, -3.6).
##   · Three rain-slicked puddles registered in `game.wet_zones` + two spliceable
##     Rain-Arc Pylons for street-hacking voltaic ambushes.
##
## Multiple Physical Ways to Obtain the Transit Seal (`st.rail_done = true`):
##   1. "kinetic_ride": Board and ride the Neon Kinetic Rail Car north into the
##      Terminus Inductor. The docking surge blasts open the Seal Reliquary clamps.
##   2. "splice_shunt": Use the remote splicing tool (`splice(game, point)` within 30 m
##      on solid WORLD surfaces) on BOTH Seal-Ward Shunt Relays (West & East viaduct
##      piers) — OR splice the Terminus Vault Lock Box directly during a `blackout`.
##   3. "fuse_breach": Climb to the Upper Signal Loft overhang (y = 7.0) to pry the
##      Emergency Roof Interlock Lever, OR shoot/shatter the exposed Overload Glass
##      Ward-Fuse (`game.breakables` / bolts / Frost / hurled cask).
##   4. "blackout_breach": During a temporary `blackout`, the ward-clamps temporarily
##      drop offline, letting a fast player claim the Transit Seal on foot directly.
##
## Public Contract:
##   build(game, root: Node3D, st: Dictionary) -> void
##   step(game, st: Dictionary, delta: float, phase: String = "live") -> void
##   interact(game, use := false) -> String
##   guide(st: Dictionary) -> Dictionary   # {text, target}, text <= 42 chars
##   splice(game, point: Vector3) -> bool  # remote splice on solid WORLD surface <= 30 m
##
## Persistent state lives in `st` (JSON-safe primitives/arrays only, read via `.get`).
## Runtime node refs live in `root` metadata under META_KEY with no reference cycles.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const CombatSystems = preload("res://scripts/combat_systems.gd")

const META_KEY := &"glass_rail"
const OWNER_TAG := "glass_rail"

# Strict solid footprint boundaries (open west z = 0 and south z = 18 approaches)
const X_MIN := 19.0
const X_MAX := 56.0
const Z_MIN := -26.0
const Z_MAX := 18.0

# Key elevations
const FLOOR_Y := 0.0
const DECK_Y := 4.2
const UPPER_Y := 7.0

# Rail track & carriage geometry
const RAIL_X := 38.5
const CAR_SOUTH_Z := 5.2
const CAR_NORTH_Z := -13.0
const CAR_HALF_W := 2.2
const CAR_HALF_L := 2.7
const RIDE_TIME_LIVE := 4.0
const RIDE_TIME_BLACKOUT := 7.0
const RIDE_TIME_FREE := 3.4

# Key landmark & interaction positions
const WEST_RETURN_GUIDE := Vector3(19.5, 0.0, 0.0)
const CAR_SOUTH_GUIDE := Vector3(38.5, DECK_Y, CAR_SOUTH_Z)
const NORTH_DOCK_GUIDE := Vector3(38.5, DECK_Y, CAR_NORTH_Z)
const SEAL_POS := Vector3(38.5, DECK_Y, -21.2)
const SOUTH_SWITCH_POS := Vector3(35.2, DECK_Y, 9.2)
const NORTH_SWITCH_POS := Vector3(35.2, DECK_Y, -16.8)
const VESPER_POS := Vector3(23.1, 0.0, 9.2)
const LEDGER_POS := Vector3(42.2, DECK_Y, 13.6)
const FUSE_POS := Vector3(38.5, 7.45, -16.4)
const FUSE_LEVER_POS := Vector3(42.2, UPPER_Y, -16.4)
const SHORTCUT_LEVER_POS := Vector3(23.5, DECK_Y, -13.6)
const SHORTCUT_RAMP_FOOT := Vector3(22.8, 0.0, -3.45)
const SHORTCUT_RAMP_TOP := Vector3(22.8, DECK_Y, -12.45)
const STASH_POS := Vector3(52.1, UPPER_Y, -22.2)
const STASH_BAR_POS := Vector3(52.1, UPPER_Y + 1.15, -19.8)
const SCANNER_Z := -8.8

# Spliceable solid WORLD target positions (all <= 30 m remote-spliceable)
const SPLICE_MAX_RANGE := 30.2
const SPLICE_RAIL_S := Vector3(34.2, 5.2, 7.6)
const SPLICE_RAIL_N := Vector3(34.2, 5.2, -15.4)
const SPLICE_ARC_W := Vector3(27.5, 2.0, -3.4)
const SPLICE_ARC_E := Vector3(46.4, 2.0, -1.5)
const SPLICE_SHUNT_W := Vector3(33.7, 2.4, 1.2)
const SPLICE_SHUNT_E := Vector3(43.3, 2.4, -3.8)
const SPLICE_VAULT_LOCK := Vector3(42.2, 5.4, -21.2)
const SPLICE_SCANNER := Vector3(34.7, 2.0, -8.8)
const SPLICE_SHORTCUT := Vector3(21.4, 5.2, -13.2)

# Breakable IDs
const FUSE_BREAK_ID := "glass_rail_ward_fuse"
const STASH_BAR_ID := "glass_rail_stash_bar"

# Arc pylon combat tuning
const ARC_COOLDOWN := 5.0
const ARC_RADIUS := 4.9
const ARC_ENEMY_DMG := 135

# Rain puddle definitions registered in game.wet_zones
const PUDDLES := [
	{"id": "plaza_puddle", "pos": Vector3(27.6, 0.03, 0.2), "half": Vector2(4.2, 3.8)},
	{"id": "underpass_puddle", "pos": Vector3(38.5, 0.03, -2.5), "half": Vector2(3.1, 4.4)},
	{"id": "alley_puddle", "pos": Vector3(46.8, 0.03, 1.4), "half": Vector2(2.6, 3.6)},
]

# Enemy patrol spawns (grounded cleanly on y = 0 or Terminus deck y = 4.2)
const ENEMY_SPAWNS := [
	{"id": "glass_rail_exe_0", "kind": "executioner", "armored": true, "pos": Vector3(28.4, 0.05, 1.0)},
	{"id": "glass_rail_shr_0", "kind": "shrieker", "armored": false, "pos": Vector3(26.4, 0.05, -1.8)},
	{"id": "glass_rail_aco_0", "kind": "acolyte", "armored": false, "pos": Vector3(46.8, 0.05, 2.0)},
	{"id": "glass_rail_stk_0", "kind": "stalker", "armored": false, "pos": Vector3(40.8, 4.25, -18.6)},
]
const ALARM_ENEMY_ID := "glass_rail_alarm_0"
const ALARM_ENEMY_POS := Vector3(45.6, 0.05, -11.5)

# Palette — Cyberpunk Dark-Fantasy Gaslamp Neon in Rain
const NEON_CYAN := Color("48f2ff")
const NEON_MAGENTA := Color("ff3ea8")
const NEON_VIOLET := Color("9b5bff")
const NEON_AMBER := Color("ffba62")
const NEON_GOLD := Color("ffd67a")
const NEON_TEAL := Color("68f5e0")
const NEON_DEAD := Color("3b1822")
const GASLAMP_COL := Color("ffbe6b")
const FROST_BLUE := Color("88e9f5")


## The ward-scanner: stacked beams across the underpass, and one that sweeps.
const SCANNER_SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 beam : source_color;
varying vec3 at;
void vertex() { at = VERTEX; }
void fragment() {
	float row = abs(fract(at.y * 3.7) - 0.5) * 2.0;
	float width = fwidth(at.y * 3.7) * 2.0;
	float line = 1.0 - smoothstep(0.10, 0.16 + width, row);
	float halo = pow(1.0 - row, 3.0) * 0.30;
	float sweep = 1.0 - smoothstep(0.0, 0.34, abs(at.y - sin(TIME * 1.4) * 1.25));
	float haze = 0.05 + 0.03 * sin(at.x * 2.3 + TIME * 0.9);
	ALBEDO = mix(beam.rgb, vec3(1.0), line * 0.45) * 1.25;
	ALPHA = clamp(line * 0.72 + halo + sweep * 0.34 + haze, 0.0, 0.92);
}
"""

# =============================================================================
# Public Contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"rail_done": false,
		"rail_vault_open": false,
		"rail_method": "",
		"rail_car_t": 0.0,
		"rail_car_dir": 0,
		"rail_car_aboard": false,
		"rail_shunt_w": false,
		"rail_shunt_e": false,
		"rail_scanner_off": false,
		"rail_shortcut": false,
		"rail_stash": false,
		"rail_entered": false,
		"rail_vesper_talked": false,
		"rail_ledger_read": false,
		"rail_alarm_spawned": false,
		"rail_arc_kills": 0,
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if game == null or not is_instance_valid(root):
		return
	for key: String in ["dead", "taken", "broken"]:
		if not st.get(key) is Array:
			st[key] = []
	if not root.has_meta("chapter_id") and not str(game.get("chapter_id")).is_empty():
		root.set_meta("chapter_id", str(game.get("chapter_id")))
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		_purge_old_breakables(game, old)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).queue_free()
	_purge_old_wet_zones(game)

	var rail_done := bool(st.get("rail_done", false))
	var vault_open := bool(st.get("rail_vault_open", false)) or rail_done
	if vault_open and not bool(st.get("rail_vault_open", false)):
		st["rail_vault_open"] = true

	var holder := Node3D.new()
	holder.name = "GlassRailDistrict"
	root.add_child(holder)

	var mats := _make_mats(game)
	var rt := {
		"holder": holder,
		"mats": mats,
		"time": 0.0,
		"phase": "live",
		"clamps_open": 1.0 if vault_open else 0.0,
		"shortcut_anim": 1.0 if bool(st.get("rail_shortcut", false)) else 0.0,
		"car_beat": -1,
		"car_surge_cd": 0.0,
		"arc_w_cd": 0.0,
		"arc_e_cd": 0.0,
		"scanner_hit_cd": 0.0,
		"blackout_spoken": false,
		"gaslamps": [],
		"neon_lights": [],
		"arch_strips": [],
		"rain_rings": [],
		"clamps": [],
		"splice_nodes": {},
		"conduits": {},
		"owned_breakables": [],
	}
	root.set_meta(META_KEY, rt)

	_build_puddles_and_west_entry(game, holder, mats, rt)
	_build_vesper_kiosk(holder, mats, rt)
	_build_south_concourse_and_stair(holder, mats, rt)
	_build_viaduct_and_rail_car(holder, mats, rt, st)
	_build_north_terminus_and_reliquary(game, holder, mats, rt, st, vault_open, rail_done)
	_build_east_alley_and_upper_loft(game, holder, mats, rt, st, vault_open)
	_build_west_return_shortcut(holder, mats, rt, st)
	_build_splice_targets_and_conduits(holder, mats, rt, st)
	_build_enemies_and_props(game, holder, st, rail_done)

	_sync_car(rt, st)
	_sync_visuals(rt, st)


static func step(game, st: Dictionary, delta: float, phase: String = "live") -> void:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return
	var rt := runtime(game)
	if rt.is_empty() or _ui_paused(game):
		return

	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	var norm_phase := phase if phase in ["live", "blackout", "free"] else "live"
	var p: Vector3 = game.player.global_position

	if norm_phase != str(rt.phase):
		var prev_phase := str(rt.phase)
		rt.phase = norm_phase
		_on_phase_change(game, st, rt, prev_phase, norm_phase, p)

	_step_phase_visuals(rt, st, dt, norm_phase)
	_step_rail_car(game, st, rt, dt, norm_phase)
	_step_reliquary_and_fuse(game, st, rt, dt, norm_phase)
	_step_shortcut(rt, st, dt)
	_step_scanner_and_encounters(game, st, rt, dt, norm_phase, p)
	_step_arc_pylons(rt, dt)
	_step_rain_and_vesper(rt, dt)
	if int(game.hp) > 0:
		_step_entry_beat(game, st, p)


static func interact(game, use := false) -> String:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return ""
	var rt := runtime(game)
	if rt.is_empty():
		return ""
	var p: Vector3 = game.player.global_position
	if not _in_district(p, 1.2):
		return ""

	var st: Dictionary = game._state()
	var phase := str(rt.get("phase", "live"))
	var rail_done := bool(st.get("rail_done", false))
	var vault_open := bool(st.get("rail_vault_open", false)) or rail_done

	# 1. Transit Seal Reliquary at North Terminus
	if p.distance_to(SEAL_POS) < 2.65 and absf(p.y - DECK_Y) < 2.1:
		if rail_done:
			if use:
				_sound(game, "bell", SEAL_POS, 1.35)
				_msg(game, "TRANSIT SEAL SECURED  ·  RETURN WEST VIA THE DROP-RAMP OR RAIL", 3.0)
			return "[ E ] INSPECT EMPTY SEAL RELIQUARY"
		if vault_open or phase == "blackout" or phase == "free":
			if use:
				_claim_seal(game, st, rt, phase)
			return "[ E ] CLAIM TRANSIT SEAL"
		if use:
			_sound(game, "lever", SEAL_POS, 0.65)
			_msg(game, "WARD-CLAMPS LOCKED  ·  RIDE THE RAIL IN, SPLICE BOTH SHUNTS, OR BREACH THE ROOF FUSE", 3.8)
		return "SEAL LOCKED  ·  RIDE RAIL, SPLICE SHUNTS, OR BREACH FUSE"

	# 2. Neon Kinetic Rail Car (when standing aboard)
	var car: Node3D = rt.get("car")
	if is_instance_valid(car):
		var local := car.to_local(p)
		if absf(local.x) < CAR_HALF_W + 0.15 and absf(local.z) < CAR_HALF_L - 0.1 and local.y >= -0.35 and local.y < 3.4:
			var car_dir := int(st.get("rail_car_dir", 0))
			if car_dir != 0:
				return "NEON RAIL IN TRANSIT"
			var at_south := float(st.get("rail_car_t", 0.0)) < 0.5
			if use:
				_dispatch_car(game, st, rt, true)
			return "[ E ] RIDE TO NORTH TERMINUS" if at_south else "[ E ] RIDE TO SOUTH CONCOURSE"

	# 3. South & North Platform Call-Switches
	for idx in 2:
		var sw_pos := SOUTH_SWITCH_POS if idx == 0 else NORTH_SWITCH_POS
		if p.distance_to(sw_pos) < 2.35 and absf(p.y - DECK_Y) < 1.8:
			var car_dir := int(st.get("rail_car_dir", 0))
			if car_dir != 0:
				return "NEON RAIL IN TRANSIT"
			var car_at_this := (float(st.get("rail_car_t", 0.0)) < 0.5) if idx == 0 else (float(st.get("rail_car_t", 0.0)) >= 0.5)
			if use:
				_dispatch_car(game, st, rt, false)
			return "[ E ] DISPATCH NEON RAIL CAR" if car_at_this else "[ E ] CALL NEON RAIL CAR"

	# 4. Emergency Roof Interlock Lever on Terminus Overhang (Way 3)
	if p.distance_to(FUSE_LEVER_POS) < 2.4 and p.y > 5.8:
		if not vault_open:
			if use:
				_unlock_seal(game, st, rt, "fuse_breach")
			return "[ E ] PRY ROOF WARD INTERLOCK"
		return "ROOF INTERLOCK RELEASED"

	# 5. West Return Shortcut Lever on NW Balcony
	if p.distance_to(SHORTCUT_LEVER_POS) < 2.4 and absf(p.y - DECK_Y) < 1.8:
		if not bool(st.get("rail_shortcut", false)):
			if use:
				_open_shortcut(game, st, rt)
			return "[ E ] DROP WEST RETURN RAMP"
		return "WEST RETURN RAMP DEPLOYED"

	# 6. Secret Stash: Prism-Smuggler's Cache on North Clerestory Alcove
	if p.distance_to(STASH_POS) < 2.45 and p.y > 5.8:
		if not is_instance_valid(rt.get("stash_bar")) or p.z < STASH_BAR_POS.z - 0.15:
			if not bool(st.get("rail_stash", false)):
				if use:
					_claim_stash(game, st, rt)
				return "[ E ] OPEN PRISM-SMUGGLER'S STASH"
			return "PRISM-SMUGGLER'S STASH LOOTED"

	# 7. Vesper the Signal-Tinker (Reactive NPC under SW Awning)
	if p.distance_to(VESPER_POS) < 2.65 and p.y < 2.2:
		if use:
			_talk_vesper(game, st, rt)
		return "[ E ] SPEAK WITH VESPER"

	# 8. South Concourse Transit Schematic Board
	if p.distance_to(LEDGER_POS) < 2.35 and absf(p.y - DECK_Y) < 1.8:
		if use:
			_read_ledger(game, st)
		return "[ E ] READ LINE IV SCHEMATIC"

	return ""


static func guide(st: Dictionary) -> Dictionary:
	if bool(st.get("rail_done", false)):
		return {
			"text": "TRANSIT SEAL SECURED · RETURN WEST",
			"target": WEST_RETURN_GUIDE,
		}
	if bool(st.get("rail_vault_open", false)):
		return {
			"text": "NORTH TERMINUS · CLAIM TRANSIT SEAL",
			"target": SEAL_POS,
		}
	if int(st.get("rail_car_dir", 0)) != 0:
		return {
			"text": "RIDE THE NEON RAIL NORTH",
			"target": NORTH_DOCK_GUIDE,
		}
	var sw := bool(st.get("rail_shunt_w", false))
	var se := bool(st.get("rail_shunt_e", false))
	if sw and not se:
		return {
			"text": "SPLICE EAST SHUNT RELAY",
			"target": SPLICE_SHUNT_E,
		}
	if se and not sw:
		return {
			"text": "SPLICE WEST SHUNT RELAY",
			"target": SPLICE_SHUNT_W,
		}
	return {
		"text": "RIDE NEON RAIL OR BREACH SEAL VAULT",
		"target": CAR_SOUTH_GUIDE,
	}


static func splice(game, point: Vector3) -> bool:
	if game == null or not is_instance_valid(game.level_root) or not is_instance_valid(game.player):
		return false
	var rt := runtime(game)
	if rt.is_empty():
		return false
	var p: Vector3 = game.player.global_position
	var eye := p + Vector3(0.0, 1.5, 0.0)
	if minf(p.distance_to(point), eye.distance_to(point)) > SPLICE_MAX_RANGE:
		return false

	var st: Dictionary = game._state()
	var targets := [
		{"id": "rail_call_s", "pos": SPLICE_RAIL_S, "r": 2.35},
		{"id": "rail_call_n", "pos": SPLICE_RAIL_N, "r": 2.35},
		{"id": "arc_pylon_w", "pos": SPLICE_ARC_W, "r": 2.45},
		{"id": "arc_pylon_e", "pos": SPLICE_ARC_E, "r": 2.45},
		{"id": "shunt_west", "pos": SPLICE_SHUNT_W, "r": 2.25},
		{"id": "shunt_east", "pos": SPLICE_SHUNT_E, "r": 2.25},
		{"id": "vault_lock", "pos": SPLICE_VAULT_LOCK, "r": 2.35},
		{"id": "scanner_ctrl", "pos": SPLICE_SCANNER, "r": 2.25},
		{"id": "shortcut_latch", "pos": SPLICE_SHORTCUT, "r": 2.35},
	]
	var best_id := ""
	var best_d := INF
	var best_pos := point
	for t: Dictionary in targets:
		var d := point.distance_to(t.pos as Vector3)
		if d <= float(t.r) and d < best_d:
			best_d = d
			best_id = str(t.id)
			best_pos = t.pos as Vector3
	if best_id.is_empty():
		return false

	return _handle_splice(game, st, rt, best_id, best_pos)


static func runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root):
		return {}
	if game.level_root.has_meta(META_KEY):
		var rt: Dictionary = game.level_root.get_meta(META_KEY)
		if is_instance_valid(rt.get("holder")):
			return rt
	return {}


# =============================================================================
# Materials — Wet Basalt, Wrought Iron, Brass & Dynamic Neon Glass
# =============================================================================

static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats

	var wet_basalt: StandardMaterial3D = gm.dark.duplicate()
	wet_basalt.albedo_color = Color("545c6e")
	wet_basalt.metallic = 0.12
	wet_basalt.roughness = 0.32
	wet_basalt.remove_meta(&"surface_kind")

	var wet_stone: StandardMaterial3D = gm.stone.duplicate()
	wet_stone.albedo_color = Color("747e8e")
	wet_stone.roughness = 0.34
	wet_stone.remove_meta(&"surface_kind")

	var dark_iron: StandardMaterial3D = gm.iron.duplicate()
	dark_iron.albedo_color = Color("2b323d")
	dark_iron.metallic = 0.88
	dark_iron.roughness = 0.34

	var wet_timber: StandardMaterial3D = gm.timber.duplicate()
	wet_timber.albedo_color = Color("6b5645")
	wet_timber.roughness = 0.60

	var puddle := StandardMaterial3D.new()
	puddle.albedo_color = Color(0.06, 0.13, 0.21, 0.50)
	puddle.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puddle.metallic = 0.52
	puddle.roughness = 0.05

	var glass_cyan := StandardMaterial3D.new()
	glass_cyan.albedo_color = Color(0.28, 0.86, 0.96, 0.44)
	glass_cyan.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_cyan.roughness = 0.08
	glass_cyan.emission_enabled = true
	glass_cyan.emission = NEON_CYAN
	glass_cyan.emission_energy_multiplier = 0.65

	var glass_magenta := StandardMaterial3D.new()
	glass_magenta.albedo_color = Color(0.92, 0.26, 0.64, 0.42)
	glass_magenta.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_magenta.roughness = 0.08
	glass_magenta.emission_enabled = true
	glass_magenta.emission = NEON_MAGENTA
	glass_magenta.emission_energy_multiplier = 0.60

	var glass_frost := StandardMaterial3D.new()
	glass_frost.albedo_color = Color(0.76, 0.90, 0.96, 0.72)
	glass_frost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_frost.roughness = 0.22
	glass_frost.emission_enabled = true
	glass_frost.emission = Color("7ad9ff")
	glass_frost.emission_energy_multiplier = 0.45

	var neon_cyan := _emissive_mat(NEON_CYAN, 2.4)
	var neon_magenta := _emissive_mat(NEON_MAGENTA, 2.3)
	var neon_violet := _emissive_mat(NEON_VIOLET, 2.1)
	var neon_amber := _emissive_mat(NEON_AMBER, 2.1)
	var neon_gold := _emissive_mat(NEON_GOLD, 2.4)
	var neon_dead := _emissive_mat(NEON_DEAD, 0.25)
	var gaslamp := _emissive_mat(GASLAMP_COL, 2.2)

	var scanner_beam := ShaderMaterial.new()
	scanner_beam.shader = Shader.new()
	scanner_beam.shader.code = SCANNER_SHADER
	scanner_beam.set_shader_parameter("beam", NEON_MAGENTA)

	var rain_ring := StandardMaterial3D.new()
	rain_ring.albedo_color = Color(0.55, 0.90, 1.0, 0.36)
	rain_ring.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rain_ring.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var vesper_coat := StandardMaterial3D.new()
	vesper_coat.albedo_color = Color("2e3a46")
	vesper_coat.roughness = 0.72

	return {
		"wet_basalt": wet_basalt,
		"wet_stone": wet_stone,
		"dark_iron": dark_iron,
		"timber": wet_timber,
		"brass": gm.brass,
		"iron": gm.iron,
		"copper": gm.copper,
		"stone": gm.stone,
		"puddle": puddle,
		"glass_cyan": glass_cyan,
		"glass_magenta": glass_magenta,
		"glass_frost": glass_frost,
		"neon_cyan": neon_cyan,
		"neon_magenta": neon_magenta,
		"neon_violet": neon_violet,
		"neon_amber": neon_amber,
		"neon_gold": neon_gold,
		"neon_dead": neon_dead,
		"gaslamp": gaslamp,
		"scanner_beam": scanner_beam,
		"rain_ring": rain_ring,
		"vesper_coat": vesper_coat,
	}


static func _emissive_mat(col: Color, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.18
	mat.metallic = 0.15
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = energy
	return mat


# =============================================================================
# Builders — Rain Puddles, West Neon-Gothic Entry & Vesper's Awning
# =============================================================================

static func _build_puddles_and_west_entry(game, holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# 1. Shallow rain-slicked puddles registered in game.wet_zones
	for ps: Dictionary in PUDDLES:
		var pos: Vector3 = ps.pos
		var half: Vector2 = ps.half
		L.box(holder, "puddle_bed_" + str(ps.id), Vector3(pos.x, 0.012, pos.z), Vector3(half.x * 2.12, 0.018, half.y * 2.12), m.wet_basalt, false)
		L.box(holder, "puddle_" + str(ps.id), pos, Vector3(half.x * 2.0, 0.02, half.y * 2.0), m.puddle, false)
		if game.get("wet_zones") is Array:
			game.wet_zones.append({
				"owner": OWNER_TAG,
				"id": str(ps.id),
				"pos": pos,
				"half": half,
				"active": true,
			})
		# Animated concentric raindrop splash ripple rings on puddle surface
		for ri in 2:
			var rpos := pos + Vector3((ri * 2 - 1) * half.x * 0.35, 0.028, (1 - ri * 2) * half.y * 0.28)
			var ring := MeshInstance3D.new()
			ring.name = "rain_ring_%s_%d" % [str(ps.id), ri]
			var tm := TorusMesh.new()
			tm.inner_radius = 0.36
			tm.outer_radius = 0.42
			tm.rings = 16
			tm.ring_segments = 6
			ring.mesh = tm
			ring.position = rpos
			ring.material_override = m.rain_ring
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(ring)
			rt.rain_rings.append({"node": ring, "phase": float(ri) * 1.9 + pos.x * 0.17})

	# 2. West Neon-Gothic Entry Arch at x = 20.2 framing open z = -4.6..4.6 (centered on z = 0)
	for side: float in [-1.0, 1.0]:
		var pz := side * 5.2
		L.box(holder, "west_pier", Vector3(20.2, 3.2, pz), Vector3(1.15, 6.4, 1.15), m.wet_basalt, true)
		L.box(holder, "west_pier_plinth", Vector3(20.2, 0.42, pz), Vector3(1.45, 0.84, 1.45), m.wet_stone, false)
		L.box(holder, "west_pier_strip", Vector3(19.58, 3.6, pz), Vector3(0.08, 4.6, 0.22), m.neon_cyan, false)
		L.cone(holder, "west_spire", Vector3(20.2, 7.25, pz), 0.56, 0.05, 1.8, m.dark_iron, 6)
		_add_gaslamp(holder, rt, Vector3(20.95, 4.15, pz - side * 0.35), m, 2.2, 9.5)

	# Overhead gothic-neon archway span (high at y = 6.2..7.6, non-solid visual)
	L.box(holder, "west_arch_beam", Vector3(20.2, 6.45, 0.0), Vector3(0.9, 0.65, 11.4), m.dark_iron, false)
	L.box(holder, "west_arch_glass", Vector3(20.2, 7.05, 0.0), Vector3(0.28, 0.85, 9.2), m.glass_cyan, false)
	var arch_neon := L.box(holder, "west_arch_neon", Vector3(19.72, 6.45, 0.0), Vector3(0.10, 0.18, 9.6), m.neon_cyan, false)
	rt.arch_strips.append(arch_neon.get_child(0))
	Signs.board(
		_sign(holder, Vector3(19.85, 5.75, 0.0), "LINE IV · THE GLASS VIADUCT", NEON_CYAN),
		-PI * 0.5,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "both": true, "chain": 0.55}
	)
	var arch_l := _light(holder, Vector3(21.4, 5.4, 0.0), NEON_CYAN, 2.4, 12.0)
	rt.neon_lights.append({"light": arch_l, "base": 2.4, "kind": "cyan"})

	# Subtle curb bollards along south wet avenue (leaves z = 15.6..18.0 completely open)
	for bx: float in [27.5, 34.5, 43.0, 50.5]:
		L.cylinder(holder, "south_bollard", Vector3(bx, 0.42, 16.8), 0.20, 0.84, m.dark_iron, true, 8)
		L.cylinder(holder, "south_bollard_glow", Vector3(bx, 0.86, 16.8), 0.14, 0.10, m.neon_amber, false, 8)


static func _build_vesper_kiosk(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var kiosk := Node3D.new()
	kiosk.name = "VesperKiosk"
	holder.add_child(kiosk)

	# Four wrought-iron awning posts (x = 20.8..25.4, z = 7.6..11.0)
	for sx: float in [21.0, 25.2]:
		for sz: float in [7.8, 10.8]:
			L.cylinder(kiosk, "awning_post", Vector3(sx, 1.65, sz), 0.12, 3.3, m.dark_iron, true, 8)
	# Slanted rain-glass & iron awning roof
	var awning := L.box(kiosk, "vesper_awning_roof", Vector3(23.1, 3.45, 9.3), Vector3(4.9, 0.24, 3.6), m.dark_iron, true)
	awning.rotation.x = 0.08
	L.box(kiosk, "vesper_awning_glass", Vector3(23.1, 3.58, 9.3), Vector3(4.4, 0.08, 3.1), m.glass_cyan, false)
	L.box(kiosk, "vesper_neon_trim", Vector3(23.1, 3.22, 11.12), Vector3(4.5, 0.12, 0.10), m.neon_amber, false)
	Signs.board(
		_sign(kiosk, Vector3(23.1, 2.88, 11.02), "SIGNAL-TINKER · LINE IV", NEON_AMBER),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "chain": 0.45}
	)
	_add_gaslamp(kiosk, rt, Vector3(23.1, 2.75, 9.6), m, 2.3, 8.8)

	# Tinker's vox workbench
	L.box(kiosk, "vox_bench", Vector3(23.1, 0.48, 8.2), Vector3(2.4, 0.96, 0.72), m.timber, true)
	L.box(kiosk, "vox_coil", Vector3(22.3, 1.15, 8.2), Vector3(0.42, 0.44, 0.42), m.brass, false)
	L.cylinder(kiosk, "vox_tube", Vector3(22.3, 1.52, 8.2), 0.10, 0.36, m.neon_cyan, false, 8)

	# Vesper — dark-fantasy rain-coated Signal-Tinker figure
	var vesper := Node3D.new()
	vesper.name = "VesperFigure"
	vesper.position = VESPER_POS + Vector3(0.0, 0.0, -0.35)
	kiosk.add_child(vesper)
	L.cylinder(vesper, "cloak", Vector3(0, 0.78, 0), 0.34, 1.35, m.vesper_coat, false, 10)
	L.box(vesper, "shoulders", Vector3(0, 1.38, 0), Vector3(0.64, 0.26, 0.36), m.vesper_coat, false)
	L.cylinder(vesper, "head", Vector3(0, 1.66, 0), 0.19, 0.34, m.wet_stone, false, 10)
	L.cone(vesper, "rain_hat", Vector3(0, 1.88, 0), 0.38, 0.06, 0.28, m.dark_iron, 8)
	L.box(vesper, "goggles", Vector3(0, 1.68, 0.18), Vector3(0.26, 0.09, 0.06), m.neon_cyan, false)
	L.box(vesper, "hand_lantern", Vector3(0.38, 1.08, 0.20), Vector3(0.16, 0.24, 0.16), m.gaslamp, false)
	preload("res://scripts/cast.gd").swap(vesper, "vesper", 1.98)
	rt.vesper = vesper


# =============================================================================
# Builders — South Boarding Concourse & Grand Stair
# =============================================================================

static func _build_south_concourse_and_stair(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var conc := Node3D.new()
	conc.name = "SouthConcourse"
	holder.add_child(conc)

	# Gentle South Boarding Stair: (24.2, 0.0, 13.8) -> (32.85, 4.2, 13.8) (meets deck at x = 33.0 flush)
	L.staircase(conc, "south_boarding_stair", Vector3(24.2, 0.0, 13.8), Vector3(32.85, DECK_Y, 13.8), 2.8, m.wet_stone, m.dark_iron)
	L.box(conc, "stair_neon_guide", Vector3(28.5, 2.35, 12.22), Vector3(8.4, 0.10, 0.08), m.neon_cyan, false)
	Signs.board(
		_sign(conc, Vector3(24.2, 1.95, 12.15), "↑ BOARDING CONCOURSE", NEON_CYAN),
		-PI * 0.5,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "post": 1.95}
	)

	# Main South Concourse deck slab: x = 33.0..44.0, z = 8.0..15.0, top y = 4.2
	L.slab(conc, "south_concourse_deck", Rect2(33.0, 8.0, 11.0, 7.0), DECK_Y, m.wet_basalt, 0.45)

	# Four heavy support columns underneath (leaving wide street passage x = 34.4..42.6 clear at y = 0)
	for px: float in [33.6, 43.4]:
		for pz: float in [8.6, 14.4]:
			L.box(conc, "conc_col", Vector3(px, (DECK_Y - 0.45) * 0.5, pz), Vector3(0.95, DECK_Y - 0.45, 0.95), m.wet_stone, true)
			L.box(conc, "conc_col_trim", Vector3(px, 2.2, pz), Vector3(1.06, 0.24, 1.06), m.brass, false)

	# Deck guardrails (leaving west z = 12.3..15.0 open for stair and north x = 36.2..40.8 open for rail car)
	var ry := DECK_Y + 0.55
	L.box(conc, "conc_rail_s", Vector3(38.5, ry, 14.88), Vector3(11.0, 1.1, 0.24), m.dark_iron, true)
	L.box(conc, "conc_rail_e", Vector3(43.88, ry, 11.5), Vector3(0.24, 1.1, 7.0), m.dark_iron, true)
	L.box(conc, "conc_rail_w", Vector3(33.12, ry, 10.15), Vector3(0.24, 1.1, 4.3), m.dark_iron, true)
	L.box(conc, "conc_rail_n_l", Vector3(34.6, ry, 8.12), Vector3(3.2, 1.1, 0.24), m.dark_iron, true)
	L.box(conc, "conc_rail_n_r", Vector3(42.4, ry, 8.12), Vector3(3.2, 1.1, 0.24), m.dark_iron, true)

	# Arched stained-glass station canopy above South Concourse
	for px: float in [33.4, 43.6]:
		for pz: float in [8.4, 14.6]:
			L.cylinder(conc, "canopy_post", Vector3(px, DECK_Y + 2.15, pz), 0.18, 4.3, m.dark_iron, true, 8)
	L.box(conc, "south_canopy_roof", Vector3(38.5, DECK_Y + 4.35, 11.5), Vector3(10.8, 0.30, 6.8), m.wet_basalt, true)
	L.box(conc, "south_canopy_glass", Vector3(38.5, DECK_Y + 4.18, 11.5), Vector3(9.4, 0.10, 5.4), m.glass_cyan, false)
	var s_neon := L.box(conc, "south_marquee_neon", Vector3(38.5, DECK_Y + 4.12, 14.95), Vector3(8.6, 0.16, 0.10), m.neon_cyan, false)
	rt.arch_strips.append(s_neon.get_child(0))
	Signs.board(
		_sign(conc, Vector3(38.5, DECK_Y + 3.62, 14.80), "SOUTH CONCOURSE · LINE IV", NEON_CYAN),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "both": true, "chain": 0.65}
	)
	_add_gaslamp(conc, rt, Vector3(38.5, DECK_Y + 3.35, 11.5), m, 2.6, 12.0)

	# South Platform Call-Switch pedestal
	L.box(conc, "south_switch_base", SOUTH_SWITCH_POS + Vector3(0, 0.55, 0), Vector3(0.68, 1.1, 0.68), m.dark_iron, true)
	L.box(conc, "south_switch_face", SOUTH_SWITCH_POS + Vector3(0, 1.15, 0), Vector3(0.42, 0.08, 0.42), m.glass_cyan, false)
	var s_sw := _sign(conc, SOUTH_SWITCH_POS + Vector3(0.39, 0.72, 0), "RAIL SWITCH", NEON_CYAN)
	s_sw.pixel_size = 0.0038
	Signs.board(s_sw, PI * 0.5, m, {"hand": "plain", "glow": true, "mat": m.dark_iron})

	# Line IV Transit Schematic Board (lore & multi-route hint)
	L.box(conc, "ledger_stand", LEDGER_POS + Vector3(0, 0.55, 0), Vector3(1.1, 1.1, 0.46), m.dark_iron, true)
	L.box(conc, "ledger_plate", LEDGER_POS + Vector3(0, 1.38, 0), Vector3(1.25, 0.72, 0.12), m.glass_cyan, false)
	Signs.board(
		_sign(conc, LEDGER_POS + Vector3(0, 1.98, -0.09), "LINE IV SCHEMATIC", NEON_AMBER),
		PI,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "both": true, "post": 0.24}
	)

	# Rising sewer steam jet beneath the South Concourse underpass
	L.add_steam_jet(conc, Vector3(35.2, 0.1, 11.4), Vector3(0.25, 1.0, 0.0), Color(0.56, 0.86, 0.96, 0.42))


# =============================================================================
# Builders — Neon Kinetic Viaduct & Rideable Glass-Brass Rail Car
# =============================================================================

static func _build_viaduct_and_rail_car(holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	var track := Node3D.new()
	track.name = "NeonViaduct"
	holder.add_child(track)

	var span_len := 23.8 # z = -15.8 .. 8.0, center z = -3.9
	var span_mid_z := -3.9

	# Twin glowing conductor rails & steel viaduct girders
	for side: float in [-1.0, 1.0]:
		var rx := RAIL_X + side * 1.65
		L.box(track, "viaduct_girder", Vector3(rx, DECK_Y - 0.58, span_mid_z), Vector3(0.36, 0.52, span_len), m.dark_iron, false)
		var rail_strip := L.box(track, "conductor_rail", Vector3(rx, DECK_Y - 0.28, span_mid_z), Vector3(0.14, 0.14, span_len), m.neon_cyan, false)
		rt.arch_strips.append(rail_strip.get_child(0))
		# Overhead catenary wire
		L.box(track, "catenary_wire", Vector3(RAIL_X + side * 0.9, DECK_Y + 4.35, span_mid_z), Vector3(0.06, 0.06, span_len + 2.0), m.brass, false)

	# Cross sleepers along the viaduct
	for zi in range(-15, 8, 2):
		L.box(track, "sleeper_%d" % zi, Vector3(RAIL_X, DECK_Y - 0.72, float(zi)), Vector3(4.6, 0.20, 0.34), m.dark_iron, false)

	# Five soaring Gothic-Neon Viaduct Portal Arches (z = 6.2, 1.2, -3.8, -8.8, -13.8)
	var arch_nodes: Array = []
	for az: float in [6.2, 1.2, -3.8, -8.8, -13.8]:
		for side: float in [-1.0, 1.0]:
			var px := RAIL_X + side * 4.3
			L.box(track, "arch_pier", Vector3(px, 4.5, az), Vector3(0.76, 9.0, 0.86), m.wet_basalt, true)
			L.box(track, "arch_pier_band", Vector3(px, DECK_Y, az), Vector3(0.92, 0.32, 1.02), m.brass, false)
		L.box(track, "arch_crown", Vector3(RAIL_X, 9.05, az), Vector3(9.4, 0.42, 0.72), m.dark_iron, false)
		var neon_bar := L.box(track, "arch_neon_rib", Vector3(RAIL_X, 8.76, az), Vector3(8.2, 0.18, 0.20), m.neon_cyan, false)
		var mesh_inst := neon_bar.get_child(0) as MeshInstance3D
		rt.arch_strips.append(mesh_inst)
		arch_nodes.append({"z": az, "mesh": mesh_inst})
		# Warm gaslamp hanging underneath the viaduct arch into the rain street
		if absf(az - 1.2) < 0.2 or absf(az + 8.8) < 0.2:
			_add_gaslamp(track, rt, Vector3(RAIL_X, 3.25, az), m, 2.1, 10.5)
	rt.viaduct_arches = arch_nodes

	# Underpass Ward-Scanner Gate at z = SCANNER_Z (-8.8), x = 34.6..42.4
	var beam := L.box(track, "underpass_scanner_beam", Vector3(RAIL_X, 1.45, SCANNER_Z), Vector3(7.6, 2.7, 0.14), m.scanner_beam, false)
	var beam_l := _light(track, Vector3(RAIL_X, 1.8, SCANNER_Z), NEON_MAGENTA, 2.0, 7.5)
	rt.scanner_beam = beam
	rt.scanner_light = beam_l
	for side: float in [-1.0, 1.0]:
		L.box(track, "scanner_emitter", Vector3(RAIL_X + side * 3.85, 1.5, SCANNER_Z), Vector3(0.24, 2.4, 0.30), m.dark_iron, false)

	# Platform Boarding Gates (solid when car is moving or away)
	var plat_gate_s := L.box(track, "plat_gate_s", Vector3(RAIL_X, DECK_Y + 0.62, 7.98), Vector3(4.5, 1.24, 0.14), m.dark_iron, true)
	L.box(plat_gate_s, "pgs_strip", Vector3(0, 0.56, 0), Vector3(4.4, 0.09, 0.18), m.neon_amber, false)
	var plat_gate_n := L.box(track, "plat_gate_n", Vector3(RAIL_X, DECK_Y + 0.62, -15.78), Vector3(4.5, 1.24, 0.14), m.dark_iron, true)
	L.box(plat_gate_n, "pgn_strip", Vector3(0, 0.56, 0), Vector3(4.4, 0.09, 0.18), m.neon_amber, false)
	rt.plat_gates = [plat_gate_s, plat_gate_n]

	# Rideable Neon Kinetic Glass-Brass Rail Car
	var car := Node3D.new()
	car.name = "NeonRailCar"
	car.position = Vector3(RAIL_X, DECK_Y, CAR_SOUTH_Z)
	holder.add_child(car)
	rt.car = car

	# Solid carriage floor flush at local y = 0 (world y = DECK_Y)
	L.slab(car, "car_deck", Rect2(-CAR_HALF_W, -CAR_HALF_L, CAR_HALF_W * 2.0, CAR_HALF_L * 2.0), 0.0, m.timber, 0.34)
	for i in 11:
		L.box(car, "brass_tread_%d" % i, Vector3(0, 0.012, -2.45 + float(i) * 0.49), Vector3(4.1, 0.02, 0.04), m.brass, false)
	# Neon mag-arc underglow chassis
	var under_glow := L.box(car, "car_underglow", Vector3(0, -0.36, 0), Vector3(3.8, 0.12, 4.9), m.neon_cyan, false)
	rt.car_glow_meshes = [under_glow.get_child(0)]

	# Carriage flanks, stained-glass side windows, brass stanchions & vaulted roof
	for side: float in [-1.0, 1.0]:
		var sx := side * (CAR_HALF_W - 0.08)
		L.box(car, "car_skirt", Vector3(sx, 0.42, 0), Vector3(0.16, 0.84, 5.4), m.dark_iron, true)
		L.box(car, "car_glass", Vector3(sx, 1.65, 0), Vector3(0.08, 1.45, 4.4), m.glass_cyan, false)
		L.box(car, "car_rail", Vector3(sx, 1.08, 0), Vector3(0.14, 0.10, 5.4), m.brass, false)
		L.box(car, "car_eave", Vector3(sx, 3.35, 0), Vector3(0.20, 0.24, 5.5), m.brass, false)
		for sz: float in [-2.55, 0.0, 2.55]:
			L.cylinder(car, "car_post", Vector3(sx, 1.68, sz), 0.085, 3.36, m.brass, false, 8)
		for wz: float in [-2.1, 2.1]:
			var wh := L.cylinder(car, "bogie_wheel", Vector3(side * 1.65, -0.34, wz), 0.30, 0.22, m.iron, false, 10)
			wh.rotation.z = PI * 0.5

	# Vaulted stained-glass clerestory carriage roof + brass pantograph
	L.box(car, "car_roof_core", Vector3(0, 3.55, 0), Vector3(4.5, 0.18, 5.55), m.dark_iron, false)
	L.box(car, "car_roof_glass", Vector3(0, 3.68, 0), Vector3(3.0, 0.14, 4.7), m.glass_magenta, false)
	L.box(car, "pantograph_base", Vector3(0, 3.92, 0), Vector3(1.2, 0.24, 1.0), m.brass, false)
	L.box(car, "pantograph_bow", Vector3(0, 4.28, 0), Vector3(2.1, 0.10, 0.22), m.neon_cyan, false)

	# Interior warm gaslamps + forward neon headlights
	for ez: float in [-2.35, 2.35]:
		L.cylinder(car, "car_lamp_dome", Vector3(0, 3.24, ez), 0.18, 0.26, m.gaslamp, false, 8)
		var cl := _light(car, Vector3(0, 2.95, ez), GASLAMP_COL, 1.8, 6.5)
		rt.gaslamps.append({"light": cl, "base": 1.8})
		L.box(car, "headlight", Vector3(0, 0.52, ez + signf(ez) * 0.38), Vector3(1.1, 0.18, 0.08), m.glass_cyan, false)

	var car_beacon := _light(car, Vector3(0, 1.4, 0), NEON_CYAN, 2.2, 9.5)
	rt.car_light = car_beacon

	# Retractable end gates on carriage (index 0 = south +Z, index 1 = north -Z)
	var car_gate_s := L.box(car, "car_gate_s", Vector3(0, 0.60, CAR_HALF_L - 0.08), Vector3(4.1, 1.20, 0.12), m.dark_iron, true)
	L.box(car_gate_s, "cgs_neon", Vector3(0, 0.52, 0), Vector3(4.0, 0.08, 0.16), m.neon_cyan, false)
	var car_gate_n := L.box(car, "car_gate_n", Vector3(0, 0.60, -(CAR_HALF_L - 0.08)), Vector3(4.1, 1.20, 0.12), m.dark_iron, true)
	L.box(car_gate_n, "cgn_neon", Vector3(0, 0.52, 0), Vector3(4.0, 0.08, 0.16), m.neon_cyan, false)
	rt.car_gates = [car_gate_s, car_gate_n]

	rt.car_board = _sign(car, Vector3(0, 2.75, -2.55), "→ NORTH TERMINUS", NEON_CYAN)
	Signs.board(
		rt.car_board,
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "chain": 0.75, "room": "← SOUTH CONCOURSE"}
	)
	# Also ensure state car_t is clamped cleanly
	var _t := clampf(float(st.get("rail_car_t", 0.0)), 0.0, 1.0)
	car.position.z = lerpf(CAR_SOUTH_Z, CAR_NORTH_Z, smoothstep(0.0, 1.0, _t))


# =============================================================================
# Builders — North Terminus Spire & Transit Seal Reliquary
# =============================================================================

static func _build_north_terminus_and_reliquary(game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary, vault_open: bool, rail_done: bool) -> void:
	var term := Node3D.new()
	term.name = "NorthTerminus"
	holder.add_child(term)

	# Main North Terminus platform deck: x = 33.0..44.0, z = -23.8..-15.8, top y = 4.2
	L.slab(term, "north_terminus_deck", Rect2(33.0, -23.8, 11.0, 8.0), DECK_Y, m.wet_basalt, 0.45)

	# Four heavy support piers underneath (leaves north street underpass x = 34.4..42.6 open at y = 0)
	for px: float in [33.6, 43.4]:
		for pz: float in [-16.4, -23.2]:
			L.box(term, "term_col", Vector3(px, (DECK_Y - 0.45) * 0.5, pz), Vector3(0.95, DECK_Y - 0.45, 0.95), m.wet_stone, true)
			L.box(term, "term_col_band", Vector3(px, 2.2, pz), Vector3(1.06, 0.24, 1.06), m.brass, false)

	# Ornate North Rose-Window Gothic Wall (z = -23.65, x = 33.0..44.0, y = 4.2..9.4)
	L.box(term, "term_wall_n", Vector3(38.5, DECK_Y + 2.6, -23.65), Vector3(11.0, 5.2, 0.34), m.wet_basalt, true)
	# Concentric stained-glass rose window centerpiece
	var rose := L.cylinder(term, "rose_window_outer", Vector3(38.5, DECK_Y + 3.2, -23.42), 1.95, 0.14, m.glass_magenta, false, 16)
	rose.rotation.x = PI * 0.5
	var rose_in := L.cylinder(term, "rose_window_inner", Vector3(38.5, DECK_Y + 3.2, -23.36), 1.05, 0.16, m.glass_cyan, false, 12)
	rose_in.rotation.x = PI * 0.5
	L.box(term, "rose_mullion_v", Vector3(38.5, DECK_Y + 3.2, -23.32), Vector3(0.14, 3.8, 0.14), m.dark_iron, false)
	L.box(term, "rose_mullion_h", Vector3(38.5, DECK_Y + 3.2, -23.32), Vector3(3.8, 0.14, 0.14), m.dark_iron, false)

	# Platform guardrails (leaving east z = -19.8..-16.2 open for NE Bridge, west z = -19.8..-16.2 open for West Sky-Walk, south x = 36.2..40.8 open for Rail Car)
	var ry := DECK_Y + 0.55
	L.box(term, "term_rail_s_l", Vector3(34.6, ry, -15.92), Vector3(3.2, 1.1, 0.24), m.dark_iron, true)
	L.box(term, "term_rail_s_r", Vector3(42.4, ry, -15.92), Vector3(3.2, 1.1, 0.24), m.dark_iron, true)
	L.box(term, "term_rail_e_n", Vector3(43.87, ry, -21.8), Vector3(0.24, 1.1, 4.0), m.dark_iron, true)
	L.box(term, "term_rail_w_n", Vector3(33.13, ry, -21.8), Vector3(0.24, 1.1, 4.0), m.dark_iron, true)

	# Vaulted Terminus Station Roof & Spire (y = 9.4..13.5, solid roof over hall)
	for px: float in [33.4, 43.6]:
		L.cylinder(term, "term_roof_post", Vector3(px, DECK_Y + 2.6, -16.2), 0.20, 5.2, m.dark_iron, true, 8)
	L.box(term, "terminus_hall_roof", Vector3(38.5, DECK_Y + 5.25, -19.8), Vector3(11.2, 0.36, 8.2), m.wet_basalt, true)
	L.cone(term, "terminus_spire", Vector3(38.5, DECK_Y + 7.55, -22.2), 1.35, 0.08, 4.4, m.dark_iron, 6)
	var spire_tip := L.cylinder(term, "terminus_spire_beacon", Vector3(38.5, DECK_Y + 9.9, -22.2), 0.22, 0.85, m.neon_cyan, false, 8)
	rt.arch_strips.append(spire_tip.get_child(0))
	Signs.board(
		_sign(term, Vector3(38.5, DECK_Y + 4.45, -15.95), "NORTH TERMINUS · SEAL VAULT", NEON_CYAN),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "both": true, "chain": 0.65}
	)
	_add_gaslamp(term, rt, Vector3(35.6, DECK_Y + 3.85, -19.8), m, 2.2, 10.5)
	_add_gaslamp(term, rt, Vector3(41.4, DECK_Y + 3.85, -19.8), m, 2.2, 10.5)

	# Kinetic Bumper Inductor coils at the north dock edge (lights up when rail car docks!)
	for side: float in [-1.0, 1.0]:
		L.cylinder(term, "inductor_coil", Vector3(RAIL_X + side * 1.65, DECK_Y + 0.55, -15.98), 0.24, 1.1, m.brass, false, 10)
		var ring := L.cylinder(term, "inductor_glow", Vector3(RAIL_X + side * 1.65, DECK_Y + 0.85, -15.98), 0.30, 0.16, m.neon_cyan, false, 10)
		rt.arch_strips.append(ring.get_child(0))

	# North Platform Rail Call-Switch
	L.box(term, "north_switch_base", NORTH_SWITCH_POS + Vector3(0, 0.55, 0), Vector3(0.68, 1.1, 0.68), m.dark_iron, true)
	L.box(term, "north_switch_face", NORTH_SWITCH_POS + Vector3(0, 1.15, 0), Vector3(0.42, 0.08, 0.42), m.glass_cyan, false)
	var n_sw := _sign(term, NORTH_SWITCH_POS + Vector3(0.39, 0.72, 0), "RAIL SWITCH", NEON_CYAN)
	n_sw.pixel_size = 0.0038
	Signs.board(n_sw, PI * 0.5, m, {"hand": "plain", "glow": true, "mat": m.dark_iron})

	# Transit Seal Reliquary at SEAL_POS
	L.cylinder(term, "seal_plinth", SEAL_POS + Vector3(0, 0.48, 0), 1.05, 0.96, m.wet_stone, true, 12)
	L.cylinder(term, "seal_collar", SEAL_POS + Vector3(0, 1.02, 0), 0.76, 0.16, m.brass, false, 12)
	var seal_lbl := _sign(term, SEAL_POS + Vector3(0, 0.55, 1.11), "TRANSIT SEAL RELIQUARY", NEON_TEAL)
	seal_lbl.pixel_size = 0.004
	Signs.board(seal_lbl, 0.0, m, {"hand": "plain", "glow": true, "mat": m.dark_iron})

	var seal_node := Node3D.new()
	seal_node.name = "TransitSeal"
	seal_node.position = SEAL_POS + Vector3(0, 1.52, 0)
	term.add_child(seal_node)
	L.cylinder(seal_node, "seal_ring", Vector3.ZERO, 0.34, 0.08, m.brass, false, 12).rotation.x = PI * 0.5
	L.box(seal_node, "seal_prism", Vector3.ZERO, Vector3(0.24, 0.44, 0.24), m.neon_cyan, false)
	L.box(seal_node, "seal_cross", Vector3.ZERO, Vector3(0.46, 0.10, 0.10), m.neon_gold, false)
	seal_node.visible = not rail_done
	rt.seal_node = seal_node

	var seal_light := _light(term, SEAL_POS + Vector3(0, 1.75, 0), NEON_TEAL if vault_open else NEON_MAGENTA, 2.2, 8.0)
	rt.seal_light = seal_light

	# Three retracting Neon Ward-Clamps locking the Reliquary
	for ci in 3:
		var ang := float(ci) * TAU / 3.0 + PI * 0.5
		var clamp_node := Node3D.new()
		clamp_node.name = "WardClamp_%d" % ci
		clamp_node.position = SEAL_POS + Vector3(cos(ang) * 0.42, 1.48, sin(ang) * 0.42)
		clamp_node.rotation.y = -ang
		term.add_child(clamp_node)
		L.box(clamp_node, "clamp_arm", Vector3.ZERO, Vector3(0.14, 0.92, 0.16), m.dark_iron, false)
		L.box(clamp_node, "clamp_tip", Vector3(-0.16, 0.36, 0), Vector3(0.28, 0.14, 0.16), m.neon_magenta, false)
		rt.clamps.append({"node": clamp_node, "ang": ang})

	# Way 3: Exposed Overload Glass Ward-Fuse suspended on the Terminus South Arch Truss at FUSE_POS
	L.box(term, "fuse_cradle", FUSE_POS + Vector3(0, 0.58, 0), Vector3(1.5, 0.22, 0.42), m.dark_iron, false)
	var fuse_light := _light(term, FUSE_POS + Vector3(0, -0.15, 0.4), NEON_AMBER, 0.0 if vault_open else 2.2, 7.2)
	rt.fuse_light = fuse_light

	if not vault_open and not (st.get("broken", []) as Array).has(FUSE_BREAK_ID):
		var fuse := RigidBody3D.new()
		fuse.name = "WardFuse_" + FUSE_BREAK_ID
		fuse.position = FUSE_POS
		fuse.freeze = true
		fuse.collision_layer = L.LAYER_PUSHABLE
		fuse.collision_mask = L.LAYER_WORLD | L.LAYER_PLAYER
		holder.add_child(fuse)
		var fvis := MeshInstance3D.new()
		var fmesh := CylinderMesh.new()
		fmesh.top_radius = 0.36
		fmesh.bottom_radius = 0.36
		fmesh.height = 0.96
		fvis.mesh = fmesh
		fvis.material_override = m.neon_amber
		fuse.add_child(fvis)
		var fcol := CollisionShape3D.new()
		var fshape := BoxShape3D.new()
		fshape.size = Vector3(0.95, 1.05, 0.95)
		fcol.shape = fshape
		fuse.add_child(fcol)
		fuse.set_meta("breakable", true)
		fuse.set_meta("barricade", true)
		fuse.set_meta("secret", false)
		fuse.set_meta("id", FUSE_BREAK_ID)
		fuse.set_meta("loot", "none")
		fuse.set_meta("interact_hint", "OVERLOAD WARD FUSE — SHOOT, BLAST, OR PRY OVERHANG LEVER")
		if game.get("breakables") is Array:
			game.breakables.append(fuse)
		rt.fuse_body = fuse
		rt.owned_breakables.append(fuse)


# =============================================================================
# Builders — East Signal Alley, Catwalk (y = 4.2), Upper Loft (y = 7.0) & Stash
# =============================================================================

static func _build_east_alley_and_upper_loft(game, holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary, vault_open: bool) -> void:
	var east := Node3D.new()
	east.name = "EastSignalAlley"
	holder.add_child(east)

	# Gothic-Neon East Alley Facade Buttresses & Vertical Neon Street Signs (x = 54.6..55.4)
	for bi in 4:
		var bz := 8.0 - float(bi) * 9.0 # 8.0, -1.0, -10.0, -19.0
		L.box(east, "alley_buttress_%d" % bi, Vector3(54.85, 5.2, bz), Vector3(0.95, 10.4, 1.2), m.wet_basalt, true)
		L.box(east, "alley_lancet_%d" % bi, Vector3(54.34, 5.8, bz), Vector3(0.08, 3.2, 0.52), m.glass_magenta if bi % 2 == 0 else m.glass_cyan, false)
	# Projecting high neon signs (non-solid, strictly inside x < 55.4)
	Signs.board(
		_sign(east, Vector3(53.7, 6.2, 3.0), "GLASS-WORKS", NEON_MAGENTA),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "both": true}
	)
	Signs.board(
		_sign(east, Vector3(53.7, 5.9, -6.2), "SIGNAL IV", NEON_CYAN),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "both": true}
	)

	# Alchemical Mana Font in SE shrine alcove + rising steam vent
	L.add_alchemical_font(game, Vector3(52.8, 0.0, 7.6))
	L.add_steam_jet(east, Vector3(48.8, 0.1, -6.8), Vector3(-0.18, 1.0, 0.0), Color(0.62, 0.88, 0.98, 0.40))

	# East Alley Stair: (51.4, 0.0, 5.65) -> (51.4, 4.2, -3.35) (meets catwalk at z = -3.5 flush)
	L.staircase(east, "east_alley_stair", Vector3(51.4, 0.0, 5.65), Vector3(51.4, DECK_Y, -3.35), 2.4, m.wet_stone, m.dark_iron)
	Signs.board(
		_sign(east, Vector3(49.85, 1.95, 5.65), "↑ SIGNAL CATWALK", NEON_AMBER),
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "post": 1.95}
	)

	# East Elevated Catwalk: x = 49.4..53.6, z = -19.8..-3.5, top y = 4.2
	L.slab(east, "east_catwalk_deck", Rect2(49.4, -19.8, 4.2, 16.3), DECK_Y, m.wet_basalt, 0.36)
	# Support columns under East Catwalk
	for cz: float in [-4.2, -11.6, -19.0]:
		L.box(east, "east_cat_col", Vector3(53.1, (DECK_Y - 0.36) * 0.5, cz), Vector3(0.62, DECK_Y - 0.36, 0.62), m.dark_iron, true)
	# Guardrails on East Catwalk (leaves west z = -19.6..-16.4 open for NE Cross-Bridge, z = -6.0..-3.5 open for Upper Stair landing)
	var ry := DECK_Y + 0.55
	L.box(east, "east_cat_rail_e", Vector3(53.48, ry, -11.65), Vector3(0.22, 1.1, 16.3), m.dark_iron, true)
	L.box(east, "east_cat_rail_n", Vector3(51.5, ry, -19.68), Vector3(4.2, 1.1, 0.22), m.dark_iron, true)
	L.box(east, "east_cat_rail_w_mid", Vector3(49.52, ry, -11.2), Vector3(0.22, 1.1, 10.4), m.dark_iron, true)
	_add_gaslamp(east, rt, Vector3(52.6, DECK_Y + 2.45, -11.5), m, 1.9, 8.5)

	# NE Cross-Bridge connecting East Catwalk (x = 49.4) to North Terminus (x = 44.0) at y = 4.2
	L.slab(east, "ne_cross_bridge", Rect2(44.0, -19.6, 5.4, 3.2), DECK_Y, m.wet_basalt, 0.34)
	L.box(east, "ne_bridge_rail_n", Vector3(46.7, ry, -19.48), Vector3(5.4, 1.1, 0.20), m.dark_iron, true)
	L.box(east, "ne_bridge_rail_s", Vector3(46.7, ry, -16.52), Vector3(5.4, 1.1, 0.20), m.dark_iron, true)

	# West-jutting landing for Upper Signal Loft Stair (x = 46.8..49.4, z = -6.0..-3.5, y = 4.2)
	L.slab(east, "upper_stair_landing", Rect2(46.8, -6.0, 2.6, 2.5), DECK_Y, m.wet_basalt, 0.34)
	L.box(east, "upper_landing_rail_s", Vector3(48.1, ry, -3.62), Vector3(2.6, 1.1, 0.20), m.dark_iron, true)
	L.box(east, "upper_landing_rail_w", Vector3(46.92, ry, -4.75), Vector3(0.20, 1.1, 2.5), m.dark_iron, true)

	# East Upper Stair: (48.0, 4.2, -5.85) -> (48.0, 7.0, -11.85) (meets loft at z = -12.0 flush)
	L.staircase(east, "east_upper_stair", Vector3(48.0, DECK_Y, -5.85), Vector3(48.0, UPPER_Y, -11.85), 2.0, m.wet_stone, m.dark_iron)

	# Upper Signal Loft: x = 46.6..54.0, z = -17.6..-12.0, top y = 7.0
	L.slab(east, "upper_signal_loft", Rect2(46.6, -17.6, 7.4, 5.6), UPPER_Y, m.wet_basalt, 0.34)
	var ury := UPPER_Y + 0.55
	L.box(east, "loft_rail_s_e", Vector3(51.6, ury, -12.12), Vector3(4.8, 1.1, 0.22), m.dark_iron, true)
	L.box(east, "loft_rail_e", Vector3(53.88, ury, -14.8), Vector3(0.22, 1.1, 5.6), m.dark_iron, true)
	L.box(east, "loft_rail_w_s", Vector3(46.72, ury, -13.7), Vector3(0.22, 1.1, 3.4), m.dark_iron, true)
	L.box(east, "loft_rail_n_w", Vector3(48.6, ury, -17.48), Vector3(4.0, 1.1, 0.22), m.dark_iron, true)

	# Branch A: Terminus Roof Fuse Overhang (x = 41.2..46.6, z = -17.4..-15.4, top y = 7.0)
	L.slab(east, "fuse_overhang_bridge", Rect2(41.2, -17.4, 5.4, 2.0), UPPER_Y, m.dark_iron, 0.30)
	L.box(east, "fuse_overhang_rail_n", Vector3(43.9, ury, -17.30), Vector3(5.4, 1.1, 0.18), m.dark_iron, true)
	L.box(east, "fuse_overhang_rail_s", Vector3(43.9, ury, -15.50), Vector3(5.4, 1.1, 0.18), m.dark_iron, true)
	L.box(east, "fuse_overhang_stop", Vector3(41.30, ury, -16.4), Vector3(0.18, 1.1, 2.0), m.dark_iron, true)

	# Emergency Roof Interlock Lever at FUSE_LEVER_POS
	var roof_lever := L.lever(east, "roof_interlock_lever", FUSE_LEVER_POS, m.dark_iron, m.brass, "ROOF WARD INTERLOCK — PRY [E]")
	var rl_arm: Node3D = roof_lever.get_meta("lever_arm")
	rl_arm.rotation.x = -0.55 if vault_open else 0.45
	rt.roof_lever_arm = rl_arm
	Signs.board(
		_sign(east, Vector3(41.39, 8.42, -16.4), "ROOF INTERLOCK", NEON_AMBER),
		PI * 0.5,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "post": 0.32}
	)

	# Branch B: Secret Stash Clerestory Alcove (x = 50.6..53.6, z = -23.8..-17.6, top y = 7.0)
	L.slab(east, "stash_alcove_deck", Rect2(50.6, -23.8, 3.0, 6.2), UPPER_Y, m.wet_basalt, 0.34)
	L.box(east, "stash_rail_w", Vector3(50.72, ury, -20.7), Vector3(0.22, 1.1, 6.2), m.dark_iron, true)
	L.box(east, "stash_rail_e", Vector3(53.48, ury, -20.7), Vector3(0.22, 1.1, 6.2), m.dark_iron, true)
	L.box(east, "stash_rail_n", Vector3(52.1, ury, -23.68), Vector3(3.0, 1.1, 0.22), m.dark_iron, true)

	# Smashable Frosted-Glass & Timber Barricade guarding the Secret Stash
	if not (st.get("broken", []) as Array).has(STASH_BAR_ID):
		var bar := RigidBody3D.new()
		bar.name = "StashBarricade_" + STASH_BAR_ID
		bar.position = STASH_BAR_POS
		bar.freeze = true
		bar.collision_layer = L.LAYER_PUSHABLE
		bar.collision_mask = L.LAYER_WORLD | L.LAYER_PLAYER
		holder.add_child(bar)
		var bvis := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(2.45, 2.2, 0.36)
		bvis.mesh = bmesh
		bvis.material_override = m.glass_frost
		bar.add_child(bvis)
		L.box(bar, "bar_plank_1", Vector3(0, 0.45, 0), Vector3(2.48, 0.20, 0.44), m.timber, false)
		L.box(bar, "bar_plank_2", Vector3(0, -0.45, 0), Vector3(2.48, 0.20, 0.44), m.timber, false)
		var bcol := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(2.48, 2.2, 0.42)
		bcol.shape = bshape
		bar.add_child(bcol)
		bar.set_meta("breakable", true)
		bar.set_meta("barricade", true)
		bar.set_meta("secret", true)
		bar.set_meta("id", STASH_BAR_ID)
		bar.set_meta("loot", "mana")
		bar.set_meta("interact_hint", "FROSTED GLASS BARRICADE — SMASH [1/2/3]")
		if game.get("breakables") is Array:
			game.breakables.append(bar)
		rt.stash_bar = bar
		rt.owned_breakables.append(bar)

	# Prism-Smuggler's Secret Stash Chest at STASH_POS
	var stash_taken := bool(st.get("rail_stash", false))
	L.box(east, "stash_chest_base", STASH_POS + Vector3(0, 0.38, 0), Vector3(1.2, 0.76, 0.78), m.dark_iron, true)
	L.box(east, "stash_chest_trim", STASH_POS + Vector3(0, 0.38, 0), Vector3(1.26, 0.14, 0.84), m.brass, false)
	var lid := Node3D.new()
	lid.name = "StashLid"
	lid.position = STASH_POS + Vector3(0, 0.76, -0.36)
	east.add_child(lid)
	L.box(lid, "stash_lid_mesh", Vector3(0, 0.12, 0.36), Vector3(1.22, 0.22, 0.80), m.brass, false)
	lid.rotation.x = -1.25 if stash_taken else 0.0
	rt.stash_lid = lid
	var sl := _light(east, STASH_POS + Vector3(0, 1.35, 0), NEON_GOLD, 0.0 if stash_taken else 2.2, 6.2)
	rt.stash_light = sl


# =============================================================================
# Builders — West Return Shortcut (NW Balcony + Counterweighted Drop-Ramp)
# =============================================================================

static func _build_west_return_shortcut(holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	var sc := Node3D.new()
	sc.name = "WestReturnShortcut"
	holder.add_child(sc)

	var open := bool(st.get("rail_shortcut", false))
	var ry := DECK_Y + 0.55

	# West Sky-Walk connecting North Terminus (x = 33.0) to NW Return Balcony (x = 24.6) at y = 4.2
	L.slab(sc, "west_skywalk_deck", Rect2(24.6, -19.6, 8.4, 3.2), DECK_Y, m.wet_basalt, 0.34)
	L.box(sc, "west_skywalk_rail_n", Vector3(28.8, ry, -19.48), Vector3(8.4, 1.1, 0.20), m.dark_iron, true)
	L.box(sc, "west_skywalk_rail_s", Vector3(28.8, ry, -16.52), Vector3(8.4, 1.1, 0.20), m.dark_iron, true)

	# NW Return Balcony: x = 21.0..24.6, z = -19.8..-12.6, top y = 4.2
	L.slab(sc, "nw_balcony_deck", Rect2(21.0, -19.8, 3.6, 7.2), DECK_Y, m.wet_basalt, 0.36)
	for bz: float in [-13.2, -19.2]:
		L.box(sc, "nw_balc_col", Vector3(21.5, (DECK_Y - 0.36) * 0.5, bz), Vector3(0.68, DECK_Y - 0.36, 0.68), m.wet_stone, true)
	L.box(sc, "nw_balc_rail_w", Vector3(21.12, ry, -16.2), Vector3(0.22, 1.1, 7.2), m.dark_iron, true)
	L.box(sc, "nw_balc_rail_n", Vector3(22.8, ry, -19.68), Vector3(3.6, 1.1, 0.22), m.dark_iron, true)
	L.box(sc, "nw_balc_rail_e", Vector3(24.48, ry, -14.55), Vector3(0.22, 1.1, 3.9), m.dark_iron, true)

	# Shortcut Counterweight Lever on NW Balcony
	var sc_lever := L.lever(sc, "shortcut_lever", SHORTCUT_LEVER_POS, m.dark_iron, m.brass, "WEST RETURN RAMP — DROP [E]")
	var sc_arm: Node3D = sc_lever.get_meta("lever_arm")
	sc_arm.rotation.x = -0.55 if open else 0.45
	rt.shortcut_lever_arm = sc_arm

	# Retractable Neon-Iron Gate blocking balcony south lip while ramp is stowed
	var gate := L.box(sc, "shortcut_gate", Vector3(22.8, DECK_Y + 1.15, -12.68), Vector3(3.2, 2.3, 0.20), m.dark_iron, true)
	L.box(gate, "shortcut_gate_glow", Vector3(0, 0.0, 0), Vector3(3.0, 0.14, 0.24), m.neon_amber, false)
	gate.visible = not open
	gate.collision_layer = 0 if open else L.LAYER_WORLD
	rt.shortcut_gate = gate

	# Counterweighted Iron-Glass Drop-Ramp: (22.8, 4.2, -12.6) -> (22.8, 0.0, -3.6) (run 9.0 m, rise 4.2 m, width 2.6 m)
	var ramp_root := L.staircase(sc, "west_return_ramp", SHORTCUT_RAMP_FOOT, SHORTCUT_RAMP_TOP, 2.6, m.dark_iron, m.brass)
	rt.shortcut_ramp = ramp_root
	_set_subtree_solid(ramp_root, open)
	ramp_root.visible = open

	# Overhead gantry lintel & sign visible from West Lantern Plaza
	for gx: float in [21.12, 24.48]:
		L.box(sc, "shortcut_gantry_post", Vector3(gx, DECK_Y + 2.05, -12.65), Vector3(0.16, 1.9, 0.16), m.dark_iron, false)
	L.box(sc, "shortcut_gantry_beam", Vector3(22.8, DECK_Y + 2.95, -12.65), Vector3(3.52, 0.18, 0.20), m.dark_iron, false)
	rt.shortcut_sign = _sign(
		sc,
		Vector3(22.8, DECK_Y + 2.55, -12.61),
		"RETURN SHORTCUT · OPEN" if open else "RETURN RAMP · DROP FROM ABOVE",
		NEON_TEAL if open else NEON_AMBER
	)
	# Between the gantry posts.
	rt.shortcut_sign.pixel_size = 0.0044
	Signs.board(
		rt.shortcut_sign,
		0.0,
		m,
		{"hand": "plain", "glow": true, "mat": m.dark_iron, "chain": 0.38, "room": "RETURN RAMP · DROP FROM ABOVE"}
	)


# =============================================================================
# Builders — Spliceable Solid WORLD Targets & Overhead Conduit Lines
# =============================================================================

static func _build_splice_targets_and_conduits(holder: Node3D, m: Dictionary, rt: Dictionary, st: Dictionary) -> void:
	var sp := Node3D.new()
	sp.name = "SpliceNetwork"
	holder.add_child(sp)

	# 1. Track Remote Call-Boxes (South & North Viaduct Piers)
	_make_splice_box(sp, rt, m, "rail_call_s", SPLICE_RAIL_S, Vector3(0.75, 0.95, 0.75), m.dark_iron, m.neon_cyan, "SPLICE · RAIL CALL", 0.0)
	_make_splice_box(sp, rt, m, "rail_call_n", SPLICE_RAIL_N, Vector3(0.75, 0.95, 0.75), m.dark_iron, m.neon_cyan, "SPLICE · RAIL CALL", PI)

	# 2. West & East Rain-Arc Pylons (solid WORLD Tesla-lantern spires standing beside puddles)
	_build_arc_pylon(sp, rt, "arc_pylon_w", SPLICE_ARC_W, m)
	_build_arc_pylon(sp, rt, "arc_pylon_e", SPLICE_ARC_E, m)

	# 3. Twin Seal-Ward Shunt Relays (Way 2: splice both to short-circuit Seal Reliquary!)
	_make_splice_box(sp, rt, m, "shunt_west", SPLICE_SHUNT_W, Vector3(0.82, 1.05, 0.82), m.dark_iron, m.neon_magenta, "SPLICE · WEST SHUNT", -PI * 0.5)
	_make_splice_box(sp, rt, m, "shunt_east", SPLICE_SHUNT_E, Vector3(0.82, 1.05, 0.82), m.dark_iron, m.neon_magenta, "SPLICE · EAST SHUNT", PI * 0.5)

	# Glowing floor/pier conduit lines physically tracing West & East Shunts north to the Seal Reliquary
	var c_west := L.add_floor_conduit(
		sp,
		PackedVector3Array([
			Vector3(33.7, 0.04, 1.2),
			Vector3(33.7, 0.04, -17.5),
			Vector3(34.6, DECK_Y + 0.04, -17.5),
			Vector3(37.4, DECK_Y + 0.04, -21.2),
		]),
		m.neon_magenta,
		m.neon_cyan,
		0.22
	)
	var c_east := L.add_floor_conduit(
		sp,
		PackedVector3Array([
			Vector3(43.3, 0.04, -3.8),
			Vector3(43.3, 0.04, -17.5),
			Vector3(42.4, DECK_Y + 0.04, -17.5),
			Vector3(39.6, DECK_Y + 0.04, -21.2),
		]),
		m.neon_magenta,
		m.neon_cyan,
		0.22
	)
	rt.conduits["shunt_west"] = c_west
	rt.conduits["shunt_east"] = c_east
	L.set_floor_conduit_powered(c_west, bool(st.get("rail_shunt_w", false)) or bool(st.get("rail_vault_open", false)))
	L.set_floor_conduit_powered(c_east, bool(st.get("rail_shunt_e", false)) or bool(st.get("rail_vault_open", false)))

	# 4. Terminus Vault Lock Splice Box (direct override during blackout)
	_make_splice_box(sp, rt, m, "vault_lock", SPLICE_VAULT_LOCK, Vector3(0.82, 1.15, 0.82), m.dark_iron, m.neon_magenta, "SPLICE · VAULT LOCK", -PI * 0.5)

	# 5. Underpass Ward-Scanner Emitter Splice Box
	_make_splice_box(sp, rt, m, "scanner_ctrl", SPLICE_SCANNER, Vector3(0.76, 0.92, 0.76), m.dark_iron, m.neon_magenta, "SPLICE · SCANNER", 0.0)

	# 6. West Return Shortcut Remote Latch Box
	_make_splice_box(sp, rt, m, "shortcut_latch", SPLICE_SHORTCUT, Vector3(0.76, 0.92, 0.76), m.dark_iron, m.neon_amber, "SPLICE · RAMP LATCH", PI)


static func _make_splice_box(parent: Node3D, rt: Dictionary, m: Dictionary, id: String, pos: Vector3, sz: Vector3, body_mat: Material, face_mat: Material, label: String, yaw: float) -> void:
	var body := L.box(parent, "splice_" + id, pos, sz, body_mat, true, L.LAYER_WORLD)
	body.set_meta("splice_id", id)
	var face := L.box(body, "face", Vector3(0, 0, 0), sz * Vector3(1.06, 0.56, 1.06), face_mat, false)
	L.cylinder(body, "antenna", Vector3(0, sz.y * 0.5 + 0.30, 0), 0.045, 0.60, body_mat, false, 6)
	var l := _light(parent, pos + Vector3(0, 0.25, 0), NEON_CYAN, 1.3, 5.5)
	var front := Vector3(sin(yaw) * (sz.x * 0.5 + 0.05), sz.y * 0.38, cos(yaw) * (sz.z * 0.5 + 0.05))
	# The scanner box is half sunk in a pier and the latch box stands in a corner,
	# so their plates sit off to the free side.
	var aside: float = {"scanner_ctrl": 0.5, "shortcut_latch": 0.38}.get(id, 0.0)
	var tag := _sign(parent, pos + front + Vector3(aside, 0, 0), label, NEON_CYAN)
	tag.pixel_size = 0.0034
	Signs.board(tag, yaw, m, {"hand": "plain", "glow": true, "mat": body_mat})
	rt.splice_nodes[id] = {
		"body": body,
		"face": face.get_child(0) as MeshInstance3D,
		"light": l,
	}


static func _build_arc_pylon(parent: Node3D, rt: Dictionary, id: String, pos: Vector3, m: Dictionary) -> void:
	var base := Vector3(pos.x, 0.0, pos.z)
	# Solid WORLD pylon mast from y = 0..3.6 so raycasts anywhere on the pylon hit LAYER_WORLD
	var mast := L.cylinder(parent, "splice_" + id, base + Vector3(0, 1.8, 0), 0.36, 3.6, m.dark_iron, true, 10, L.LAYER_WORLD)
	mast.set_meta("splice_id", id)
	L.box(parent, id + "_plinth", base + Vector3(0, 0.35, 0), Vector3(1.1, 0.70, 1.1), m.wet_basalt, true)
	for ri in 3:
		L.cylinder(parent, "%s_coil_%d" % [id, ri], base + Vector3(0, 2.25 + float(ri) * 0.38, 0), 0.52 - float(ri) * 0.07, 0.12, m.brass, false, 12)
	var orb := L.cylinder(parent, id + "_core", base + Vector3(0, 3.65, 0), 0.28, 0.52, m.neon_cyan, false, 10)
	var l := _light(parent, base + Vector3(0, 3.7, 0), NEON_CYAN, 2.1, 8.8)
	var tag := _sign(parent, base + Vector3(0, 1.65, 0.42), "SPLICE · ARC PYLON", NEON_CYAN)
	tag.pixel_size = 0.0038
	Signs.board(tag, 0.0, m, {"hand": "plain", "glow": true, "mat": m.dark_iron})
	rt.splice_nodes[id] = {
		"body": mast,
		"face": orb.get_child(0) as MeshInstance3D,
		"light": l,
	}


# =============================================================================
# Builders — Enemies, Pots & Tactical Explosive Casks
# =============================================================================

static func _build_enemies_and_props(game, _holder: Node3D, st: Dictionary, rail_done: bool) -> void:
	var dead: Array = st.get("dead", [])
	if not rail_done:
		for es: Dictionary in ENEMY_SPAWNS:
			if not dead.has(es.id):
				game._enemy(es.pos, bool(es.armored), str(es.id), false, str(es.kind))
	if bool(st.get("rail_alarm_spawned", false)) and not rail_done and not dead.has(ALARM_ENEMY_ID):
		game._enemy(ALARM_ENEMY_POS, false, ALARM_ENEMY_ID, false, "shrieker")

	# Smashable loot pots & explosive alchemical casks (placed safely inside bounds)
	game._pot(Vector3(24.8, 0.0, 4.2), "glass_rail_pot_0", "mana")
	game._pot(Vector3(31.8, 0.0, -9.8), "glass_rail_pot_1", "green")
	game._pot(Vector3(48.8, 0.0, 9.2), "glass_rail_pot_2", "flask")
	game._pot(Vector3(40.8, DECK_Y, 13.8), "glass_rail_pot_3", "mana")
	L.add_explosive_cask(game, Vector3(29.8, 0.0, -0.6), "glass_rail_cask_0")
	L.add_explosive_cask(game, Vector3(45.6, 0.0, 3.4), "glass_rail_cask_1")


# =============================================================================
# Step — Phases, Neon Rail Ride, Reliquary, Shortcut, Encounters & Splicing
# =============================================================================

static func _on_phase_change(game, st: Dictionary, rt: Dictionary, prev_phase: String, new_phase: String, p: Vector3) -> void:
	if new_phase == "blackout":
		_sound(game, "iron_release", p, 0.72)
		_sound(game, "bell_crack", SEAL_POS, 0.74)
		# Reactive encounter: disorient living district enemies when the neon grid drops
		var enemies: Variant = game.get("enemies")
		if enemies is Array:
			for e_v: Variant in enemies:
				if is_instance_valid(e_v):
					var e := e_v as CharacterBody3D
					if _in_district(e.global_position, 2.0):
						e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 2.8))
		if not bool(st.get("rail_done", false)) and _in_district(p, 6.0):
			_msg(game, "PARISH BLACKOUT  ·  WARD-CLAMPS & SCANNERS OFFLINE!", 3.8)
			if not bool(rt.blackout_spoken):
				rt.blackout_spoken = true
				_say(
					game,
					"VESPER · VOX",
					"Grid's down! The scanner and Terminus ward-clamps just dropped — rush the Seal or splice the vault lock before the mains catch!",
					5.4,
					NEON_AMBER
				)
	elif new_phase == "live" and prev_phase == "blackout":
		_sound(game, "resonance_wave", SEAL_POS, 1.12)
		if _in_district(p, 6.0):
			_msg(game, "NEON MAINS RESTORED  ·  VIADUCT LIVE", 2.8)
	elif new_phase == "free":
		_sound(game, "bell", SEAL_POS, 1.22)
		if _in_district(p, 8.0):
			_msg(game, "THE GLASS PARISH IS FREE  ·  LINE IV OPEN TO ALL", 3.6)

	_sync_visuals(rt, st)


static func _step_phase_visuals(rt: Dictionary, st: Dictionary, _dt: float, phase: String) -> void:
	var t := float(rt.time)
	var m: Dictionary = rt.mats

	# Update neon emissive materials based on phase (live / blackout / free)
	if phase == "blackout":
		var flicker := 0.14 if sin(t * 23.0) > 0.72 else 0.04
		(m.neon_cyan as StandardMaterial3D).emission_energy_multiplier = flicker
		(m.neon_magenta as StandardMaterial3D).emission_energy_multiplier = flicker * 0.8
		(m.neon_violet as StandardMaterial3D).emission_energy_multiplier = flicker
		(m.glass_cyan as StandardMaterial3D).emission_energy_multiplier = 0.08
		(m.glass_magenta as StandardMaterial3D).emission_energy_multiplier = 0.06
	elif phase == "free":
		var warm := 2.25 + 0.25 * sin(t * 2.2)
		(m.neon_cyan as StandardMaterial3D).emission = NEON_TEAL
		(m.neon_cyan as StandardMaterial3D).emission_energy_multiplier = warm
		(m.neon_magenta as StandardMaterial3D).emission = NEON_GOLD
		(m.neon_magenta as StandardMaterial3D).emission_energy_multiplier = warm * 0.9
		(m.glass_cyan as StandardMaterial3D).emission_energy_multiplier = 0.85
		(m.glass_magenta as StandardMaterial3D).emission_energy_multiplier = 0.75
	else:
		(m.neon_cyan as StandardMaterial3D).emission = NEON_CYAN
		(m.neon_cyan as StandardMaterial3D).emission_energy_multiplier = 2.35 + 0.35 * sin(t * 3.8)
		(m.neon_magenta as StandardMaterial3D).emission = NEON_MAGENTA
		(m.neon_magenta as StandardMaterial3D).emission_energy_multiplier = 2.2 + 0.30 * cos(t * 3.1)
		(m.neon_violet as StandardMaterial3D).emission_energy_multiplier = 2.0 + 0.25 * sin(t * 2.7)
		(m.glass_cyan as StandardMaterial3D).emission_energy_multiplier = 0.65
		(m.glass_magenta as StandardMaterial3D).emission_energy_multiplier = 0.60

	# Gaslamps glow warmer and brighter during blackout (medieval gaslamp contrast!)
	var lamp_mult := 1.45 if phase == "blackout" else (1.15 if phase == "free" else 1.0)
	for entry: Dictionary in rt.gaslamps:
		var l: OmniLight3D = entry.get("light")
		if is_instance_valid(l):
			l.light_energy = float(entry.base) * lamp_mult + sin(t * 5.2 + l.position.x) * 0.14

	for entry: Dictionary in rt.neon_lights:
		var nl: OmniLight3D = entry.get("light")
		if is_instance_valid(nl):
			if phase == "blackout":
				nl.light_energy = 0.12
			elif phase == "free":
				nl.light_color = NEON_GOLD if entry.kind == "magenta" else NEON_TEAL
				nl.light_energy = float(entry.base) * 1.1
			else:
				nl.light_color = NEON_MAGENTA if entry.kind == "magenta" else NEON_CYAN
				nl.light_energy = float(entry.base)

	# Keep splice indicators synced
	_sync_splice_lights(rt, st, phase, t)


static func _step_rail_car(game, st: Dictionary, rt: Dictionary, dt: float, phase: String) -> void:
	var car: Node3D = rt.get("car")
	if not is_instance_valid(car):
		return
	var car_dir := int(st.get("rail_car_dir", 0))
	var car_light: OmniLight3D = rt.get("car_light")
	if is_instance_valid(car_light):
		if phase == "blackout":
			car_light.light_color = NEON_AMBER
			car_light.light_energy = 1.65 + 0.3 * sin(float(rt.time) * 9.0)
		elif phase == "free":
			car_light.light_color = NEON_TEAL
			car_light.light_energy = 2.5
		else:
			car_light.light_color = NEON_CYAN if car_dir == 0 else NEON_GOLD
			car_light.light_energy = 3.2 if car_dir != 0 else 2.2

	if car_dir == 0:
		return

	var old_pos := car.position
	var local := car.to_local(game.player.global_position)
	var aboard := (
		absf(local.x) < CAR_HALF_W + 0.25
		and absf(local.z) < CAR_HALF_L + 0.15
		and local.y >= -0.35
		and local.y < 3.55
	)
	if aboard:
		st["rail_car_aboard"] = true

	var duration := RIDE_TIME_BLACKOUT if phase == "blackout" else (RIDE_TIME_FREE if phase == "free" else RIDE_TIME_LIVE)
	var new_t := clampf(float(st.get("rail_car_t", 0.0)) + float(car_dir) * dt / duration, 0.0, 1.0)
	st["rail_car_t"] = new_t
	var arrived := (car_dir > 0 and new_t >= 1.0) or (car_dir < 0 and new_t <= 0.0)
	if arrived:
		st["rail_car_dir"] = 0

	_sync_car(rt, st)

	# Translate player smoothly with carriage displacement (looking/walking/jumping stay live)
	if aboard:
		game.player.global_position += car.position - old_pos

	# Kinetic viaduct arch wave glow & rhythmic rail clack
	var beat := int(new_t * duration / 0.55)
	if beat != int(rt.car_beat):
		rt.car_beat = beat
		_sound(game, "step", car.position, 0.78 if beat % 2 == 0 else 0.96)
		if phase != "blackout":
			_sound(game, "voltaic", car.position + Vector3(0, 3.6, 0), 1.35)

	var m: Dictionary = rt.mats
	for arch: Dictionary in rt.get("viaduct_arches", []):
		var mesh_inst: MeshInstance3D = arch.get("mesh")
		if is_instance_valid(mesh_inst):
			var near_arch := absf(float(arch.z) - car.position.z) < 3.6
			if phase == "blackout":
				mesh_inst.material_override = m.neon_amber if near_arch else m.neon_dead
			elif phase == "free":
				mesh_inst.material_override = m.neon_gold if near_arch else m.neon_cyan
			else:
				mesh_inst.material_override = m.neon_gold if near_arch else m.neon_cyan

	# Kinetic rail overhead arc-surge shocks enemies directly underneath the moving track
	rt.car_surge_cd = maxf(0.0, float(rt.car_surge_cd) - dt)
	if phase != "blackout" and float(rt.car_surge_cd) <= 0.0:
		var enemies: Variant = game.get("enemies")
		if enemies is Array:
			for e_v: Variant in (enemies as Array).duplicate():
				if not is_instance_valid(e_v):
					continue
				var e := e_v as CharacterBody3D
				if e.global_position.y < 2.2 and absf(e.global_position.x - RAIL_X) < 3.2 and absf(e.global_position.z - car.position.z) < 3.0:
					rt.car_surge_cd = 0.65
					e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 1.4))
					if game.has_method("_damage_enemy"):
						game._damage_enemy(e, 45, true)
					_sound(game, "voltaic", e.global_position, 1.15)
					break

	if arrived:
		_sound(game, "iron_release", car.position, 0.95)
		var was_aboard := aboard or bool(st.get("rail_car_aboard", false))
		st["rail_car_aboard"] = false
		if car_dir > 0:
			# Docking at North Terminus — kinetic inductor surge!
			_sound(game, "resonance_wave", SEAL_POS, 1.05)
			if game.has_method("_shockwave"):
				game._shockwave(Vector3(RAIL_X, DECK_Y + 0.6, -16.2), NEON_CYAN, 5.4)
			# Reactive stagger on any enemy guarding the Terminus landing
			var enemies: Variant = game.get("enemies")
			if enemies is Array:
				for e_v: Variant in enemies:
					if is_instance_valid(e_v):
						var e := e_v as CharacterBody3D
						if e.global_position.y > 3.2 and e.global_position.distance_to(Vector3(RAIL_X, DECK_Y, -18.0)) < 5.5:
							e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 2.2))
			# Way 1: Riding the Neon Kinetic Rail Car into the Terminus Inductor unlocks the Seal Reliquary!
			if was_aboard and not bool(st.get("rail_vault_open", false)):
				_unlock_seal(game, st, rt, "kinetic_ride")


static func _step_reliquary_and_fuse(game, st: Dictionary, rt: Dictionary, dt: float, phase: String) -> void:
	var vault_open := bool(st.get("rail_vault_open", false)) or bool(st.get("rail_done", false))
	var clamps_down := vault_open or phase == "blackout" or phase == "free"
	rt.clamps_open = move_toward(float(rt.clamps_open), 1.0 if clamps_down else 0.0, dt * 1.6)
	var ct := float(rt.clamps_open)
	for c: Dictionary in rt.clamps:
		var cnode: Node3D = c.get("node")
		if is_instance_valid(cnode):
			var ang := float(c.ang)
			var r := lerpf(0.42, 0.84, ct)
			cnode.position = SEAL_POS + Vector3(cos(ang) * r, lerpf(1.48, 1.88, ct), sin(ang) * r)

	var seal_node: Node3D = rt.get("seal_node")
	if is_instance_valid(seal_node) and seal_node.visible:
		seal_node.rotation.y = float(rt.time) * (2.1 if clamps_down else 0.55)
		seal_node.position.y = SEAL_POS.y + 1.52 + sin(float(rt.time) * 3.2) * (0.08 if clamps_down else 0.02)

	var seal_light: OmniLight3D = rt.get("seal_light")
	if is_instance_valid(seal_light):
		if bool(st.get("rail_done", false)):
			seal_light.light_color = NEON_TEAL
			seal_light.light_energy = 0.65
		elif clamps_down:
			seal_light.light_color = NEON_AMBER if phase == "blackout" and not vault_open else NEON_TEAL
			seal_light.light_energy = 2.6 + 0.35 * sin(float(rt.time) * 5.0)
		else:
			seal_light.light_color = NEON_MAGENTA
			seal_light.light_energy = 1.65

	if vault_open:
		return

	# Way 3 Detection: Breakable Overload Glass Ward-Fuse shattered by weapon / bolt / Frost / cask
	var broken: Array = st.get("broken", [])
	if broken.has(FUSE_BREAK_ID) or (rt.has("fuse_body") and not is_instance_valid(rt.fuse_body)):
		_unlock_seal(game, st, rt, "fuse_breach")
		return

	# In-flight spell/arbalest bolts striking FUSE_POS
	var bolts: Variant = game.get("bolts")
	if bolts is Array:
		for bolt: Variant in (bolts as Array).duplicate():
			if not bolt is Dictionary:
				continue
			var bnode: Node3D = (bolt as Dictionary).get("node")
			if not is_instance_valid(bnode):
				continue
			var bpos := bnode.global_position
			var bvel: Vector3 = (bolt as Dictionary).get("velocity", Vector3.ZERO)
			if _seg_dist(FUSE_POS, bpos, bpos + bvel * 0.06) < 1.35:
				(bolts as Array).erase(bolt)
				bnode.queue_free()
				_unlock_seal(game, st, rt, "fuse_breach")
				return

	# Frost impact flash near FUSE_POS
	for child: Node in game.level_root.get_children():
		if child is OmniLight3D and not child.has_meta("glass_rail_frost_seen"):
			var ol := child as OmniLight3D
			if ol.light_color.is_equal_approx(FROST_BLUE) and absf(ol.omni_range - 6.5) < 0.35:
				ol.set_meta("glass_rail_frost_seen", true)
				if ol.global_position.distance_to(FUSE_POS) < 2.2:
					_unlock_seal(game, st, rt, "fuse_breach")
					return


static func _step_shortcut(rt: Dictionary, st: Dictionary, dt: float) -> void:
	var open := bool(st.get("rail_shortcut", false))
	rt.shortcut_anim = move_toward(float(rt.shortcut_anim), 1.0 if open else 0.0, dt * 1.8)
	var arm: Node3D = rt.get("shortcut_lever_arm")
	if is_instance_valid(arm):
		arm.rotation.x = lerpf(0.45, -0.55, float(rt.shortcut_anim))


static func _step_scanner_and_encounters(game, st: Dictionary, rt: Dictionary, dt: float, phase: String, p: Vector3) -> void:
	var scanner_active := (
		phase == "live"
		and not bool(st.get("rail_scanner_off", false))
		and not bool(st.get("rail_done", false))
	)
	var beam: Node3D = rt.get("scanner_beam")
	if is_instance_valid(beam):
		beam.visible = scanner_active
	var bl: OmniLight3D = rt.get("scanner_light")
	if is_instance_valid(bl):
		bl.light_energy = (2.1 + 0.45 * sin(float(rt.time) * 8.0)) if scanner_active else 0.0

	rt.scanner_hit_cd = maxf(0.0, float(rt.scanner_hit_cd) - dt)
	if scanner_active and int(game.hp) > 0 and float(rt.scanner_hit_cd) <= 0.0:
		if p.y < 2.6 and p.x > 34.4 and p.x < 42.6 and absf(p.z - SCANNER_Z) < 0.85:
			rt.scanner_hit_cd = 2.6
			_sound(game, "alarm", Vector3(RAIL_X, 2.0, SCANNER_Z), 1.05)
			_sound(game, "voltaic", p, 0.92)
			if game.has_method("_hurt") and int(game.hp) > 10:
				game._hurt(mini(10, int(game.hp) - 10), Vector3(RAIL_X, 1.4, SCANNER_Z), NEON_MAGENTA)
			_msg(game, "WARD-SCANNER TRIPPED!  SPLICE THE EMITTER OR USE BLACKOUT COVER", 3.2)
			if not bool(st.get("rail_alarm_spawned", false)):
				st["rail_alarm_spawned"] = true
				var dead: Array = st.get("dead", [])
				if not dead.has(ALARM_ENEMY_ID):
					game._enemy(ALARM_ENEMY_POS, false, ALARM_ENEMY_ID, false, "shrieker")
					_sound(game, "hollow_rise", ALARM_ENEMY_POS, 1.0)

	# In "free" phase, keep any surviving district patrol enemies standing down peacefully
	if phase == "free":
		var enemies: Variant = game.get("enemies")
		if enemies is Array:
			for e_v: Variant in enemies:
				if is_instance_valid(e_v):
					var e := e_v as CharacterBody3D
					if _in_district(e.global_position, 2.0):
						e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 0.4))


static func _step_arc_pylons(rt: Dictionary, dt: float) -> void:
	rt.arc_w_cd = maxf(0.0, float(rt.arc_w_cd) - dt)
	rt.arc_e_cd = maxf(0.0, float(rt.arc_e_cd) - dt)


static func _step_rain_and_vesper(rt: Dictionary, _dt: float) -> void:
	var t := float(rt.time)
	for r: Dictionary in rt.rain_rings:
		var node: Node3D = r.get("node")
		if is_instance_valid(node):
			var cyc := fposmod(t * 1.15 + float(r.phase), 1.0)
			var s := lerpf(0.25, 2.1, cyc)
			node.scale = Vector3(s, 1.0, s)
			node.visible = cyc < 0.92
	var vesper: Node3D = rt.get("vesper")
	if is_instance_valid(vesper):
		vesper.rotation.y = sin(t * 0.9) * 0.14


static func _step_entry_beat(game, st: Dictionary, p: Vector3) -> void:
	if bool(st.get("rail_entered", false)):
		return
	if _in_district(p, -0.5):
		st["rail_entered"] = true
		_sound(game, "wind_gust", p, 0.95)
		if game.has_method("_story_event"):
			game._story_event(
				"glass_rail_enter",
				"LINE IV · THE GLASS VIADUCT",
				"Rain needles down through glowing neon-glass arches overhead. The elevated kinetic rail spans north toward the Terminus Spire, where the Parish Transit Seal turns behind magenta ward-clamps.",
				"EAST VIADUCT  ·  REACH THE NORTH TERMINUS FOR THE TRANSIT SEAL"
			)


# =============================================================================
# Splicing Handler (Remote Splicing Tool <= 30 m on Solid WORLD Targets)
# =============================================================================

static func _handle_splice(game, st: Dictionary, rt: Dictionary, id: String, pos: Vector3) -> bool:
	var phase := str(rt.get("phase", "live"))
	_sound(game, "voltaic", pos, 1.18)
	if game.has_method("_spell_impact"):
		game._spell_impact(pos, NEON_CYAN)

	match id:
		"rail_call_s", "rail_call_n":
			if int(st.get("rail_car_dir", 0)) == 0:
				_dispatch_car(game, st, rt, false)
				_msg(game, "RAIL RELAY SPLICED  ·  NEON CAR DISPATCHED", 2.4)
			else:
				_msg(game, "NEON RAIL CAR ALREADY IN TRANSIT", 2.0)
			return true

		"arc_pylon_w":
			return _fire_arc_pylon(game, st, rt, "w", SPLICE_ARC_W)

		"arc_pylon_e":
			return _fire_arc_pylon(game, st, rt, "e", SPLICE_ARC_E)

		"shunt_west":
			if not bool(st.get("rail_shunt_w", false)):
				st["rail_shunt_w"] = true
				_sound(game, "lever", pos, 1.15)
				_sync_visuals(rt, st)
				if bool(st.get("rail_shunt_e", false)):
					_unlock_seal(game, st, rt, "splice_shunt")
				else:
					_banner(game, "WEST SHUNT SPLICED (1/2)", NEON_CYAN)
					_msg(game, "WEST WARD CONDUIT SHUNTED  ·  SPLICE EAST SHUNT RELAY TO DROP SEAL LOCK", 3.4)
			else:
				_msg(game, "WEST SHUNT RELAY ALREADY OPEN", 2.0)
			return true

		"shunt_east":
			if not bool(st.get("rail_shunt_e", false)):
				st["rail_shunt_e"] = true
				_sound(game, "lever", pos, 1.15)
				_sync_visuals(rt, st)
				if bool(st.get("rail_shunt_w", false)):
					_unlock_seal(game, st, rt, "splice_shunt")
				else:
					_banner(game, "EAST SHUNT SPLICED (1/2)", NEON_CYAN)
					_msg(game, "EAST WARD CONDUIT SHUNTED  ·  SPLICE WEST SHUNT RELAY TO DROP SEAL LOCK", 3.4)
			else:
				_msg(game, "EAST SHUNT RELAY ALREADY OPEN", 2.0)
			return true

		"vault_lock":
			if bool(st.get("rail_vault_open", false)) or bool(st.get("rail_done", false)):
				_msg(game, "TERMINUS VAULT LOCK ALREADY OPEN", 2.2)
				return true
			if phase == "blackout" or phase == "free":
				_unlock_seal(game, st, rt, "splice_shunt")
				return true
			_sound(game, "bell_crack", pos, 1.35)
			_msg(game, "VAULT FIREWALL LIVE  ·  SPLICE WEST & EAST SHUNTS, RIDE RAIL, OR CUT STREET POWER", 3.6)
			return true

		"scanner_ctrl":
			if not bool(st.get("rail_scanner_off", false)):
				st["rail_scanner_off"] = true
				_sound(game, "iron_release", pos, 1.15)
				_sync_visuals(rt, st)
				_banner(game, "UNDERPASS SCANNER SPLICED OFFLINE", NEON_CYAN)
				_msg(game, "WARD-SCANNER BEAM DROPPED  ·  UNDERPASS CLEAR", 2.8)
			else:
				_msg(game, "UNDERPASS SCANNER ALREADY OFFLINE", 2.0)
			return true

		"shortcut_latch":
			if not bool(st.get("rail_shortcut", false)):
				_open_shortcut(game, st, rt)
			else:
				_msg(game, "WEST RETURN RAMP ALREADY DEPLOYED", 2.0)
			return true

	return false


static func _fire_arc_pylon(game, st: Dictionary, rt: Dictionary, side: String, pos: Vector3) -> bool:
	var cd_key := "arc_w_cd" if side == "w" else "arc_e_cd"
	if float(rt.get(cd_key, 0.0)) > 0.0:
		_msg(game, "ARC PYLON RECHARGING (%ds)" % ceili(float(rt.get(cd_key, 0.0))), 1.8)
		return true
	rt[cd_key] = ARC_COOLDOWN

	var burst_center := Vector3(pos.x, 0.25, pos.z + (3.2 if side == "w" else 2.6))
	_sound(game, "voltaic", burst_center, 0.76)
	_sound(game, "impact_deep", burst_center, 1.1)
	if game.has_method("_shockwave"):
		game._shockwave(burst_center, NEON_CYAN, ARC_RADIUS)
	if game.has_method("_spell_impact"):
		game._spell_impact(burst_center + Vector3(0, 1.0, 0), NEON_CYAN)
	if game.player.global_position.distance_to(burst_center) < 14.0:
		game.camera_shake = maxf(float(game.get("camera_shake")), 0.22)

	var hits := 0
	var kills := 0
	var enemies: Variant = game.get("enemies")
	if enemies is Array:
		for e_v: Variant in (enemies as Array).duplicate():
			if not is_instance_valid(e_v):
				continue
			var e := e_v as CharacterBody3D
			if e.global_position.y > 2.6:
				continue
			if _flat_dist(e.global_position, burst_center) > ARC_RADIUS and _flat_dist(e.global_position, pos) > ARC_RADIUS:
				continue
			hits += 1
			var away := Vector3(e.global_position.x - pos.x, 0.0, e.global_position.z - pos.z)
			away = away.normalized() if away.length() > 0.05 else Vector3.BACK
			e.velocity += away * 10.5 + Vector3.UP * 4.8
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 1.9))
			if e.get_meta("has_shield", false):
				CombatSystems.damage_executioner_shield(game, e, 130.0, away * 9.0 + Vector3.UP * 4.5)
			if game.has_method("_damage_enemy"):
				game._damage_enemy(e, ARC_ENEMY_DMG, false)
			if not is_instance_valid(e) or not (enemies as Array).has(e):
				kills += 1

	# Detonate nearby breakable casks caught in the puddle surge
	var breakables: Variant = game.get("breakables")
	if breakables is Array:
		for b_v: Variant in (breakables as Array).duplicate():
			if is_instance_valid(b_v) and b_v is RigidBody3D:
				var rb := b_v as RigidBody3D
				if rb != rt.get("fuse_body") and rb != rt.get("stash_bar"):
					if rb.global_position.y < 2.2 and _flat_dist(rb.global_position, burst_center) < ARC_RADIUS:
						if game.has_method("_smash_pot"):
							game._smash_pot(rb)

	if hits > 0:
		st["rail_arc_kills"] = int(st.get("rail_arc_kills", 0)) + maxi(1, kills)
		_banner(game, "RAIN-ARC SURGE KILL!" if kills > 0 else "RAIN-ARC OVERLOAD!", NEON_CYAN)
	else:
		_msg(game, "RAIN-ARC PYLON DISCHARGED ACROSS THE PUDDLE", 2.2)
	return true


# =============================================================================
# State Transitions & Actions
# =============================================================================

static func _dispatch_car(game, st: Dictionary, rt: Dictionary, aboard: bool) -> void:
	if int(st.get("rail_car_dir", 0)) != 0:
		return
	var at_south := float(st.get("rail_car_t", 0.0)) < 0.5
	st["rail_car_dir"] = 1 if at_south else -1
	st["rail_car_aboard"] = aboard
	var car: Node3D = rt.get("car")
	var spos := car.position if is_instance_valid(car) else CAR_SOUTH_GUIDE
	_sound(game, "bell", spos, 1.32)
	_sound(game, "voltaic", spos + Vector3(0, 3.0, 0), 1.1)
	_sync_car(rt, st)


static func _unlock_seal(game, st: Dictionary, rt: Dictionary, method: String) -> void:
	if bool(st.get("rail_vault_open", false)):
		return
	st["rail_vault_open"] = true
	if str(st.get("rail_method", "")).is_empty():
		st["rail_method"] = method

	# Remove overload ward fuse cleanly if still present
	var fuse: Variant = rt.get("fuse_body")
	if is_instance_valid(fuse):
		if game.get("breakables") is Array:
			game.breakables.erase(fuse)
		var broken: Array = st.get("broken", [])
		if not broken.has(FUSE_BREAK_ID):
			broken.append(FUSE_BREAK_ID)
			st["broken"] = broken
		(fuse as Node).queue_free()
		rt.erase("fuse_body")

	_sync_visuals(rt, st)
	_sound(game, "iron_release", SEAL_POS, 0.92)
	_sound(game, "resonance_wave", SEAL_POS, 1.18)
	game.camera_shake = maxf(float(game.get("camera_shake")), 0.24)

	match method:
		"kinetic_ride":
			_banner(game, "KINETIC DOCK SURGE  ·  SEAL RELIQUARY OPEN!", NEON_TEAL)
			_msg(game, "THE RAIL INDUCTOR SURGED  ·  CLAIM THE TRANSIT SEAL AT THE RELIQUARY", 4.0)
		"splice_shunt":
			_banner(game, "WARD CIRCUIT SHUNTED  ·  SEAL RELIQUARY OPEN!", NEON_CYAN)
			_msg(game, "WARD-CLAMPS SHORTED  ·  CLAIM THE TRANSIT SEAL AT THE NORTH TERMINUS", 4.0)
		_:
			_banner(game, "ROOF FUSE BREACHED  ·  SEAL RELIQUARY OPEN!", NEON_AMBER)
			_msg(game, "OVERLOAD FUSE BLOWN  ·  DROP TO THE TERMINUS DECK TO CLAIM THE TRANSIT SEAL", 4.0)


static func _claim_seal(game, st: Dictionary, rt: Dictionary, phase: String) -> void:
	if bool(st.get("rail_done", false)):
		return
	if not bool(st.get("rail_vault_open", false)):
		st["rail_vault_open"] = true
		if str(st.get("rail_method", "")).is_empty():
			st["rail_method"] = "blackout_breach" if phase == "blackout" else "free_claim"
	st["rail_done"] = true
	_sync_visuals(rt, st)
	_sound(game, "pickup", SEAL_POS, 1.08)
	_sound(game, "bell", SEAL_POS, 1.42)
	_banner(game, "TRANSIT SEAL SECURED!", NEON_TEAL)
	if game.has_method("_story_event"):
		game._story_event(
			"glass_rail_seal",
			"THE LINE IV TRANSIT SEAL",
			"Cold brass and singing leaded glass drawn from the North Terminus reliquary. Its prism hums in key with the rain-slicked rails — the eastern viaduct line is yours.",
			"TRANSIT SEAL SECURED  ·  RETURN WEST TO THE GLASS PARISH HUB"
		)
	else:
		_msg(game, "TRANSIT SEAL SECURED  ·  RETURN WEST", 3.8)


static func _open_shortcut(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("rail_shortcut", false)):
		return
	st["rail_shortcut"] = true
	_sync_visuals(rt, st)
	_sound(game, "gate_grind", SHORTCUT_RAMP_TOP, 1.05)
	_sound(game, "iron_release", SHORTCUT_RAMP_FOOT, 0.92)
	game.camera_shake = maxf(float(game.get("camera_shake")), 0.18)
	_banner(game, "WEST RETURN SHORTCUT OPENED!", NEON_TEAL)
	_msg(game, "COUNTERWEIGHT RAMP DROPPED  ·  FAST RETURN TO WEST APPROACH", 3.6)


static func _claim_stash(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.get("rail_stash", false)):
		return
	st["rail_stash"] = true
	_sync_visuals(rt, st)
	game.max_hp = int(game.max_hp) + 15
	game.hp = mini(int(game.max_hp), int(game.hp) + 40)
	game.flasks = int(game.flasks) + 1
	game.mana = int(game.max_mana)
	game.green_mana = mini(int(game.max_mana), int(game.green_mana) + 45)
	if game.has_method("_refresh_hud_numbers"):
		game._refresh_hud_numbers()
	_sound(game, "key_turn", STASH_POS, 1.1)
	_sound(game, "pickup", STASH_POS, 1.0)
	_banner(game, "PRISM-SMUGGLER'S STASH (+15 MAX HP, +1 FLASK)", NEON_GOLD)
	if game.has_method("_story_event"):
		game._story_event(
			"glass_rail_stash",
			"PRISM-SMUGGLER'S STASH",
			"Hidden high above the wet alley behind frosted glass: spare alchemical vials, brass-wire splicers, and a scribbled timetable. 'Ride the car straight into the north coils if you want noise; splice both pier shunts or wait for a street blackout if you want quiet.'",
			"STASH LOOTED  ·  +15 MAX HP & +1 HEALING FLASK"
		)


static func _talk_vesper(game, st: Dictionary, rt: Dictionary) -> void:
	st["rail_vesper_talked"] = true
	_sound(game, "cue_seraphina", VESPER_POS, 0.92)
	var phase := str(rt.get("phase", "live"))
	if phase == "free":
		_say(
			game,
			"VESPER · SIGNAL-TINKER",
			"Look up at the arches — golden glass and no scanners left in the rain. Line IV runs for the whole parish tonight.",
			5.4,
			NEON_GOLD
		)
		return
	if bool(st.get("rail_done", false)):
		var m_str := str(st.get("rail_method", ""))
		var tail := (
			"Riding that carriage straight into the inductor shook every pane on the street!"
			if m_str == "kinetic_ride"
			else "Clean splice job on the ward shunts — barely tripped a bell."
			if m_str == "splice_shunt"
			else "You pulled the seal right out from under the parish mains!"
		)
		_say(
			game,
			"VESPER · SIGNAL-TINKER",
			tail + " Drop the northwest return ramp if you want a straight sprint back west.",
			5.6,
			NEON_TEAL
		)
		return
	if phase == "blackout":
		_say(
			game,
			"VESPER · SIGNAL-TINKER",
			"Don't waste the dark! The underpass scanner is dead and the Terminus clamps just dropped — splice the vault lock or grab the Seal now!",
			5.4,
			NEON_AMBER
		)
		return
	_say(
		game,
		"VESPER · SIGNAL-TINKER",
		"Three ways to crack the Terminus Seal. Ride the Neon Rail into the north coils, splice both pier Shunt Relays, or climb East Alley and blow the roof fuse.",
		6.2,
		NEON_CYAN
	)


static func _read_ledger(game, st: Dictionary) -> void:
	st["rail_ledger_read"] = true
	_sound(game, "pickup", LEDGER_POS, 0.9)
	if game.has_method("_story_event"):
		game._story_event(
			"glass_rail_ledger",
			"LINE IV TRANSIT SCHEMATIC",
			"NORTH TERMINUS SEAL INTERLOCK — THREE BYPASS PROTOCOLS:\n1. KINETIC DOCK: Ride the Line IV carriage north to surge the Terminus bumper-inductors.\n2. CONDUIT SHUNT: Remote-splice both West and East Viaduct Shunt Relays (or splice the Vault Lock directly during a parish blackout).\n3. MANUAL BREACH: Climb East Signal Alley to the Upper Loft overhang and shatter the Overload Ward-Fuse or pry the Roof Interlock.",
			"SCHEMATIC READ  ·  THREE ROUTES TO THE TRANSIT SEAL"
		)
	else:
		_msg(game, "SCHEMATIC: RIDE RAIL NORTH, SPLICE BOTH SHUNTS, OR BREACH ROOF FUSE", 3.8)


# =============================================================================
# Visual Synchronization
# =============================================================================

static func _sync_car(rt: Dictionary, st: Dictionary) -> void:
	var car: Node3D = rt.get("car")
	if not is_instance_valid(car):
		return
	var car_t := clampf(float(st.get("rail_car_t", 0.0)), 0.0, 1.0)
	var moving := int(st.get("rail_car_dir", 0)) != 0
	car.position.z = lerpf(CAR_SOUTH_Z, CAR_NORTH_Z, smoothstep(0.0, 1.0, car_t))

	var car_gates: Array = rt.get("car_gates", [])
	var plat_gates: Array = rt.get("plat_gates", [])
	for i in 2:
		var docked_here := (not moving) and ((i == 0 and car_t <= 0.001) or (i == 1 and car_t >= 0.999))
		var locked := not docked_here
		if i < car_gates.size() and is_instance_valid(car_gates[i]):
			var cg := car_gates[i] as StaticBody3D
			cg.visible = locked
			cg.collision_layer = L.LAYER_WORLD if locked else 0
		if i < plat_gates.size() and is_instance_valid(plat_gates[i]):
			var pg := plat_gates[i] as StaticBody3D
			pg.visible = locked
			pg.collision_layer = L.LAYER_WORLD if locked else 0

	var board: Label3D = rt.get("car_board")
	if is_instance_valid(board):
		if moving:
			board.text = "⚡ BLACKOUT RESERVE" if str(rt.get("phase", "live")) == "blackout" else "⚡ IN TRANSIT"
		elif car_t < 0.5:
			board.text = "→ NORTH TERMINUS"
		else:
			board.text = "← SOUTH CONCOURSE"


static func _sync_visuals(rt: Dictionary, st: Dictionary) -> void:
	var rail_done := bool(st.get("rail_done", false))
	var vault_open := bool(st.get("rail_vault_open", false)) or rail_done
	var sc_open := bool(st.get("rail_shortcut", false))
	var stash_taken := bool(st.get("rail_stash", false))

	var seal_node: Node3D = rt.get("seal_node")
	if is_instance_valid(seal_node):
		seal_node.visible = not rail_done

	var fuse_light: OmniLight3D = rt.get("fuse_light")
	if is_instance_valid(fuse_light):
		fuse_light.light_energy = 0.0 if vault_open else 2.2

	var rl_arm: Node3D = rt.get("roof_lever_arm")
	if is_instance_valid(rl_arm):
		rl_arm.rotation.x = -0.55 if vault_open else 0.45

	var gate: StaticBody3D = rt.get("shortcut_gate")
	if is_instance_valid(gate):
		gate.visible = not sc_open
		gate.collision_layer = 0 if sc_open else L.LAYER_WORLD

	var ramp: Node3D = rt.get("shortcut_ramp")
	if is_instance_valid(ramp):
		ramp.visible = sc_open
		_set_subtree_solid(ramp, sc_open)

	var sc_sign: Label3D = rt.get("shortcut_sign")
	if is_instance_valid(sc_sign):
		sc_sign.text = "RETURN SHORTCUT · OPEN" if sc_open else "RETURN RAMP · DROP FROM ABOVE"
		sc_sign.modulate = NEON_TEAL if sc_open else NEON_AMBER

	var lid: Node3D = rt.get("stash_lid")
	if is_instance_valid(lid):
		lid.rotation.x = -1.25 if stash_taken else 0.0

	var sl: OmniLight3D = rt.get("stash_light")
	if is_instance_valid(sl):
		sl.light_energy = 0.0 if stash_taken else 2.2

	var conduits: Dictionary = rt.get("conduits", {})
	if conduits.has("shunt_west") and is_instance_valid(conduits["shunt_west"]):
		L.set_floor_conduit_powered(conduits["shunt_west"], bool(st.get("rail_shunt_w", false)) or vault_open)
	if conduits.has("shunt_east") and is_instance_valid(conduits["shunt_east"]):
		L.set_floor_conduit_powered(conduits["shunt_east"], bool(st.get("rail_shunt_e", false)) or vault_open)


static func _sync_splice_lights(rt: Dictionary, st: Dictionary, phase: String, t: float) -> void:
	var m: Dictionary = rt.mats
	var nodes: Dictionary = rt.get("splice_nodes", {})
	var vault_open := bool(st.get("rail_vault_open", false)) or bool(st.get("rail_done", false))
	for id: String in nodes:
		var entry: Dictionary = nodes[id]
		var face: MeshInstance3D = entry.get("face")
		var l: OmniLight3D = entry.get("light")
		var active_col := NEON_CYAN
		var active_mat: Material = m.neon_cyan
		var energy := 1.4
		match id:
			"shunt_west":
				var done := bool(st.get("rail_shunt_w", false)) or vault_open
				active_col = NEON_TEAL if done else NEON_MAGENTA
				active_mat = m.neon_cyan if done else m.neon_magenta
			"shunt_east":
				var done := bool(st.get("rail_shunt_e", false)) or vault_open
				active_col = NEON_TEAL if done else NEON_MAGENTA
				active_mat = m.neon_cyan if done else m.neon_magenta
			"vault_lock":
				if vault_open:
					active_col = NEON_TEAL
					active_mat = m.neon_cyan
				elif phase == "blackout":
					active_col = NEON_AMBER
					active_mat = m.neon_amber
					energy = 2.0 + 0.5 * sin(t * 9.0)
				else:
					active_col = NEON_MAGENTA
					active_mat = m.neon_magenta
			"scanner_ctrl":
				var off := bool(st.get("rail_scanner_off", false)) or phase != "live"
				active_col = NEON_TEAL if off else NEON_MAGENTA
				active_mat = m.neon_cyan if off else m.neon_magenta
			"shortcut_latch":
				var open := bool(st.get("rail_shortcut", false))
				active_col = NEON_TEAL if open else NEON_AMBER
				active_mat = m.neon_cyan if open else m.neon_amber
			"arc_pylon_w":
				var cd := float(rt.get("arc_w_cd", 0.0)) > 0.0
				active_col = NEON_DEAD if cd else NEON_CYAN
				active_mat = m.neon_dead if cd else m.neon_cyan
				energy = 0.35 if cd else 2.1
			"arc_pylon_e":
				var cd := float(rt.get("arc_e_cd", 0.0)) > 0.0
				active_col = NEON_DEAD if cd else NEON_CYAN
				active_mat = m.neon_dead if cd else m.neon_cyan
				energy = 0.35 if cd else 2.1
		if phase == "blackout" and id != "vault_lock":
			energy *= 0.25
		if is_instance_valid(face):
			face.material_override = active_mat
		if is_instance_valid(l):
			l.light_color = active_col
			l.light_energy = energy


# =============================================================================
# Helpers
# =============================================================================

static func _add_gaslamp(parent: Node3D, rt: Dictionary, pos: Vector3, m: Dictionary, energy: float, reach: float) -> void:
	var pivot := Node3D.new()
	pivot.name = "Gaslamp"
	pivot.position = pos
	parent.add_child(pivot)
	L.cylinder(pivot, "rod", Vector3(0, 0.32, 0), 0.03, 0.64, m.dark_iron, false, 6)
	L.box(pivot, "hood", Vector3(0, 0.04, 0), Vector3(0.42, 0.10, 0.42), m.dark_iron, false)
	L.box(pivot, "mantle", Vector3(0, -0.18, 0), Vector3(0.24, 0.34, 0.24), m.gaslamp, false)
	var l := _light(pivot, Vector3(0, -0.25, 0), GASLAMP_COL, energy, reach)
	rt.gaslamps.append({"light": l, "base": energy})


static func _light(parent: Node3D, pos: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l


static func _sign(parent: Node3D, pos: Vector3, words: String, col: Color) -> Label3D:
	var label := Label3D.new()
	label.position = pos
	label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	label.text = words
	label.modulate = col
	label.font_size = 38
	label.outline_size = 8
	label.pixel_size = 0.0055
	parent.add_child(label)
	return label


static func _set_subtree_solid(node: Node, solid: bool) -> void:
	if node is StaticBody3D:
		(node as StaticBody3D).collision_layer = L.LAYER_WORLD if solid else 0
	for child in node.get_children():
		_set_subtree_solid(child, solid)


static func _purge_old_wet_zones(game) -> void:
	if not game.get("wet_zones") is Array:
		return
	var zones: Array = game.wet_zones
	for i in range(zones.size() - 1, -1, -1):
		if zones[i] is Dictionary and str((zones[i] as Dictionary).get("owner", "")) == OWNER_TAG:
			zones.remove_at(i)


static func _purge_old_breakables(game, old_rt: Dictionary) -> void:
	if not game.get("breakables") is Array:
		return
	var brks: Array = game.breakables
	for b: Variant in old_rt.get("owned_breakables", []):
		brks.erase(b)


static func _in_district(p: Vector3, margin: float = 0.0) -> bool:
	return (
		p.x >= X_MIN - margin
		and p.x <= X_MAX + margin
		and p.z >= Z_MIN - margin
		and p.z <= Z_MAX + margin
	)


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _seg_dist(pt: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var len_sq := ab.length_squared()
	if len_sq < 0.00001:
		return pt.distance_to(a)
	var t := clampf((pt - a).dot(ab) / len_sq, 0.0, 1.0)
	return pt.distance_to(a + ab * t)


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _sound(game, sname: String, pos: Vector3, pitch: float = 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)


static func _msg(game, text: String, secs: float = 3.0) -> void:
	if game.has_method("_message"):
		game._message(text, secs)


static func _banner(game, text: String, col: Color) -> void:
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and nar.has_method("show_style_banner"):
		nar.show_style_banner(text, col)


static func _say(game, speaker: String, line: String, secs: float, col: Color) -> void:
	var nar: Variant = game.get("narrative")
	if is_instance_valid(nar) and nar.has_method("say"):
		nar.say(speaker, line, secs, col)
