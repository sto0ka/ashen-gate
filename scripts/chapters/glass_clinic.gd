extends RefCounted

## CHAPTER IX — THE GLASS PARISH, west district: the Mending House and the
## Seal Market.
##
## Footprint x -56..-19, z -26..18 on the parent's continuous ground (y 0).
## The east edge (Lamp Square, Lantern Row at z ~0) and the south edge (the
## market) stay open. Layout, north to south:
##   * Wire Alley        x -54..-38, z -26..-24. The vault's mag-lock
##                       junction hangs on the clinic's north wall.
##   * THE MENDING HOUSE x -54..-38, z -24..-10, walls 4.7, roof y 5.0.
##       waiting room    x -42..-38. Front door east (z -18..-16), Imre's
##                       counter, the counter gate (z -13.6..-12).
##       fitting room    x -50..-42, z -24..-17. Surgeon Vey's bench.
##       recovery ward   x -50..-42, z -17..-10. Brannoc Tull, a Wall courier,
##                       under a new glass hand. Back door south (x -49.6..-48).
##       seal vault      x -54..-50. Vault door from the fitting room
##                       (z -21.6..-20), skylight above (x -53..-51,
##                       z -20..-18), hidden panel west (z -16..-14.4), the
##                       engraving lathe and Brannoc's seal in its cradle.
##       roof            reached by an iron stair from the Drain Yard; the
##                       skylight is padlocked and has a shutter motor.
##   * Lamp Square       x -38..-19, z -24..-3, open east.
##   * Drain Yard        x -54..-38, z -10..-3. A Warden lens watches it.
##   * Needle passage    x -56..-54, z -24..6 (the secret). Behind the market's
##                       mirror confessional, along the clinic's blind side to
##                       the vault panel, past the drawer of names.
##   * Seal Market       x -54..-20, z -1..17. Marrow Kett's stall, the board
##                       of seals, and (open road only) Wenna Croft's oil stall.
##
## THE HEIST (no combat, never locks the player out). Goal: Brannoc's seal.
##   Ways in: an appointment chit from Kett (the ward and fitting room become
##   legal), a distraction (splice the clinic sign, or ask Wenna), the back door
##   (pick it under the yard lens), the roof (pick the padlock or splice the
##   motor, drop into the vault), the vault junction (splice it, the vault door
##   goes dead), or the secret (knock like family on the confessional mirror).
##   The vault door from the fitting room must be picked while Surgeon Vey is
##   on her ward round, unless the junction was spliced.
##   Being seen trespassing (by Imre, by Vey, by a lens) fills st.clinic_alarm.
##   At 1.0 the player is walked out to Lamp Square. Progress is kept.
##   Finale at the vault: COPY the seal on the lathe (Brannoc never knows) or,
##   having asked him, take the seal he LENDS you. Sets st.clinic_done = true
##   and st.clinic_choice = "copy" | "lend".
##
## Story inputs: ch8_reach.station_choice ("open": Wenna's group got home and
## Wenna helps, the Wall knows the route and a third Warden lens watches the
## roof; "private": Wenna never came, her seal hangs on the dead board).
## ch5_orchard.heart_choice "caelen": Caelen is mute and Ilse speaks for him.
## Hesk: only named when the record is public.
##
## Contract: build(game, root, st), step(game, st, delta, phase) with phase in
## "live" | "blackout" (temporary, from the player's street splicing) |
## "free" (after the finale), interact(game, use) -> String, guide(st) ->
## {text, target}, splice(game, point) -> bool for the ranged splicing tool.
## State is JSON-safe and read with defaults; runtime refs live in root meta.

const SmallThings = preload("res://scripts/small_things.gd")
const Cloth = preload("res://scripts/cloth.gd")
const More := preload("res://scripts/chapters/more_to_say.gd")
const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Locks = preload("res://scripts/locks.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const Papers = preload("res://scripts/chapters/glass_checkpoint.gd")

const CHAPTER := "ch9_glass"
const META_KEY := &"glass_clinic"

const X_MIN := -56.0
const X_MAX := -19.0
const Z_MIN := -26.0
const Z_MAX := 18.0

const CLINIC := Rect2(-54.0, -24.0, 16.0, 14.0)
const VAULT := Rect2(-54.0, -24.0, 4.0, 14.0)
const FITTING := Rect2(-50.0, -24.0, 8.0, 7.0)
const WARD := Rect2(-50.0, -17.0, 8.0, 7.0)
const WAITING := Rect2(-42.0, -24.0, 4.0, 14.0)
const PASSAGE := Rect2(-56.0, -24.0, 2.0, 30.0)
const CLERK_SEES := Rect2(-45.4, -17.0, 3.4, 7.0)
const WALL_H := 4.7
const ROOF_Y := 5.0
const SKY_HOLE := Rect2(-53.0, -20.0, 2.0, 2.0)

const FRONT_DOOR := Vector3(-38.0, 0.0, -17.0)
const CLERK_POS := Vector3(-41.4, 0.0, -15.2)
const CLERK_SIGN := Vector3(-36.6, 0.0, -19.6)
const VEY_BENCH := Vector3(-46.8, 0.0, -21.4)
const VEY_WARD := Vector3(-44.6, 0.0, -14.4)
const BED := Vector3(-46.6, 0.0, -13.0)
const BRANNOC_USE := Vector3(-46.6, 0.0, -11.8)
const BACK_OUT := Vector3(-48.8, 0.0, -9.2)
const BACK_IN := Vector3(-48.8, 0.0, -10.9)
const VAULT_OUT := Vector3(-49.2, 0.0, -20.8)
const VAULT_IN := Vector3(-50.8, 0.0, -20.8)
const LATHE := Vector3(-52.9, 0.0, -22.7)
const LATHE_USE := Vector3(-52.6, 0.0, -21.2)
const CRADLE := Vector3(-52.2, 0.0, -11.2)
const CRADLE_USE := Vector3(-52.2, 0.0, -12.4)
const PANEL_VAULT := Vector3(-53.2, 0.0, -15.2)
const PANEL_PASSAGE := Vector3(-55.0, 0.0, -15.2)
const DRAWER := Vector3(-55.5, 0.0, -4.0)
const DRAWER_USE := Vector3(-54.9, 0.0, -4.0)
const MIRROR_BOOTH := Vector3(-53.1, 0.0, 4.3)
const MIRROR_PASSAGE := Vector3(-55.0, 0.0, 4.3)
const CHALK_USE := Vector3(-50.6, 0.0, 2.0)
const KETT := Vector3(-44.0, 0.0, 8.4)
const KETT_USE := Vector3(-44.0, 0.0, 6.6)
const BOARD := Vector3(-38.5, 0.0, 12.6)
const BOARD_USE := Vector3(-38.5, 0.0, 11.2)
const WENNA := Vector3(-31.0, 0.0, 10.4)
const WENNA_USE := Vector3(-31.0, 0.0, 9.0)
const WENNA_COUNTER := Vector3(-39.4, 0.0, -14.0)
const STAIR_FOOT := Vector3(-40.0, 0.0, -3.4)
# Flush with the roof's south lip (z -9.8) so the ramp meets the slab at its
# top surface instead of tucking under it.
const STAIR_TOP := Vector3(-40.0, ROOF_Y, -9.75)
const SKY_USE := Vector3(-50.5, ROOF_Y, -19.0)
const SKY_MOTOR := Vector3(-50.4, ROOF_Y + 0.35, -20.6)
const SIGN_JUNCTION := Vector3(-37.72, 2.2, -19.6)
const LOCK_JUNCTION := Vector3(-51.2, 2.2, -24.32)
const SQUARE_OUT := Vector3(-28.0, 0.0, -12.0)
const ENTRY := Vector3(-24.0, 0.0, 0.0)

const REACH := 1.25
## Seconds a first press at the lathe stays meant.
const LATHE_ARMED := 10.0
const PICK_TIME := 2.2
const KNOCK_GAP := 0.5
const KNOCK_END := 1.3
const DISTRACT_SIGN := 20.0
const DISTRACT_WENNA := 30.0
const LOOP_TIME := 25.0
const VEY_CYCLE := [16.0, 2.0, 10.0, 2.0]
const BLACKOUT_SIGHT := 2.5
const SPLICE_RANGE := 30.0
const SPLICE_HIT := 1.0

const NEON_PINK := Color("ff4fb4")
const NEON_CYAN := Color("4ff0ff")
const NEON_GOLD := Color("ffc95a")
const NEON_VIOLET := Color("a77bff")
const LENS_COL := Color("ff5a3c")
const LOOP_COL := Color("5aa0ff")
const CLINIC_LIGHT := Color("e9fbff")
const CLERK_COL := Color("ffb8d9")
const VEY_COL := Color("bff3ff")
const BRANNOC_COL := Color("f2c48a")
const KETT_COL := Color("d9c27a")
const WENNA_COL := Color("c9e3a8")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"clinic_seen": false,
		"clinic_kett": false,
		"clinic_chit": false,
		"clinic_board": false,
		"clinic_wenna": 0,
		"clinic_hint": false,
		"clinic_knock_fail": 0,
		"clinic_talked": false,
		"clinic_lent": false,
		"clinic_back_open": false,
		"clinic_sky_open": false,
		"clinic_lock_cut": false,
		"clinic_vault_open": false,
		"clinic_mirror_open": false,
		"clinic_panel_open": false,
		"clinic_secret": false,
		"clinic_alarm": 0.0,
		"clinic_caught": 0,
		"clinic_done": false,
		"clinic_choice": "",
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "GlassClinic"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"phase": "live",
		"open_road": _station(game) == "open",
		"said": [],
		"lamps": [],
		"neon": [],
		"doors": {},
		"lenses": [],
		"junctions": {},
		"knocks": [],
		"pick": "",
		"pick_t": 0.0,
		"clerk_away": 0.0,
		"clerk_by": "",
		"vey_t": 0.0,
		"seen_by": "",
		"barked": {},
		"kett_i": 0,
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	var m: Dictionary = rt.mats
	_build_clinic(holder, m, rt)
	_build_interior(holder, m, rt)
	_build_roof(holder, m, rt)
	_build_passage(holder, m, rt)
	_build_market(holder, m, rt)
	_build_square(holder, m, rt)
	_build_lenses(holder, m, rt)
	_build_people(holder, m, rt)
	_sync(st, rt)
	_animate(game, st, rt, 0.0)


static func step(game, st: Dictionary, delta: float, phase: String = "live") -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return
	if _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	if not ["live", "blackout", "free"].has(phase):
		phase = "live"
	if phase != str(rt.phase):
		_phase_changed(game, st, rt, phase)
	var p := _player_pos(game)
	if not bool(st.clinic_seen) and _inside(p):
		_arrive(game, st, rt)
	rt.clerk_away = maxf(0.0, float(rt.clerk_away) - dt)
	if float(rt.clerk_away) <= 0.0:
		rt.clerk_by = ""
	rt.vey_t = fmod(float(rt.vey_t) + dt, _vey_period())
	for lens: Dictionary in rt.lenses:
		lens.loop = maxf(0.0, float(lens.loop) - dt)
	_step_knocks(game, st, rt)
	_step_pick(game, st, rt, p, dt)
	_step_watch(game, st, rt, p, dt)
	_animate(game, st, rt, dt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player):
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	if not str(rt.pick).is_empty():
		return "PICKING THE LOCK  •  HOLD STILL"
	if _near(p, KETT_USE):
		return _kett_prompt(game, st, rt, use)
	if _near(p, BOARD_USE):
		if use:
			_read_board(game, st, rt)
		return "[ E ] READ THE BOARD OF SEALS"
	if bool(rt.open_road) and _near(p, WENNA_USE):
		return _wenna_prompt(game, st, rt, use)
	if _near(p, CHALK_USE):
		if use:
			_read_chalk(game, st, rt)
		return "[ E ] READ THE CHALK ON THE CONFESSIONAL"
	if _near(p, MIRROR_BOOTH):
		return _mirror_booth_prompt(game, st, rt, use)
	if _near(p, MIRROR_PASSAGE):
		if bool(st.clinic_mirror_open):
			return ""
		if use:
			_open(game, st, rt, "mirror")
		return "[ E ] PUSH THE MIRROR FROM BEHIND"
	if _near(p, DRAWER_USE):
		if use:
			_read_drawer(game, st, rt)
		return "[ E ] OPEN THE NARROW DRAWER"
	if _near(p, PANEL_PASSAGE):
		if bool(st.clinic_panel_open):
			return ""
		if use:
			_open(game, st, rt, "panel")
		return "[ E ] SLIDE THE PAINTED PANEL"
	if _near(p, PANEL_VAULT):
		if bool(st.clinic_panel_open) or not bool(st.clinic_mirror_open):
			return ""
		if use:
			_open(game, st, rt, "panel")
		return "[ E ] SLIDE THE HIDDEN PANEL"
	if _near(p, LATHE_USE):
		return _lathe_prompt(game, st, rt, use)
	if _near(p, CRADLE_USE):
		return _cradle_prompt(game, st, rt, use)
	if _near(p, VAULT_IN):
		if bool(st.clinic_vault_open):
			return ""
		if use:
			_open(game, st, rt, "vault")
		return "[ E ] LIFT THE VAULT LATCH"
	if _near(p, VAULT_OUT):
		return _vault_prompt(game, st, rt, use)
	if _near(p, BRANNOC_USE):
		return _brannoc_prompt(game, st, rt, use)
	if _near(p, BACK_IN):
		if bool(st.clinic_back_open):
			return ""
		if use:
			_open(game, st, rt, "back")
		return "[ E ] SLIDE THE BACK BOLT"
	if _near(p, BACK_OUT):
		if bool(st.clinic_back_open):
			return ""
		if use:
			_start_pick(game, st, rt, "back")
		return "[ E ] PICK THE BACK DOOR  •  MIND THE YARD LENS"
	if _near(p, SKY_USE):
		if bool(st.clinic_sky_open):
			return "THE SKYLIGHT IS OPEN  •  DROP INTO THE VAULT"
		if use:
			_start_pick(game, st, rt, "sky")
		return "[ E ] PICK THE SKYLIGHT PADLOCK  •  MIND THE ROOF LENS"
	return ""


static func guide(st: Dictionary) -> Dictionary:
	var vault_target := VAULT_OUT
	if bool(st.get("clinic_done", false)):
		return {"text": "IDENTITY SEAL TAKEN  •  BACK TO THE STREET", "target": SQUARE_OUT}
	if bool(st.get("clinic_lent", false)):
		return {"text": "TAKE BRANNOC'S LENT SEAL FROM THE VAULT", "target": CRADLE_USE}
	if bool(st.get("clinic_vault_open", false)) or bool(st.get("clinic_panel_open", false)) or bool(st.get("clinic_sky_open", false)):
		return {"text": "COPY THE SEAL, OR ASK BRANNOC TO LEND IT", "target": LATHE_USE}
	if bool(st.get("clinic_mirror_open", false)):
		return {"text": "FOLLOW THE NEEDLE PASSAGE TO THE VAULT", "target": PANEL_PASSAGE}
	if bool(st.get("clinic_lock_cut", false)):
		return {"text": "THE VAULT LOCK IS DEAD  •  GO IN", "target": vault_target}
	if not bool(st.get("clinic_kett", false)):
		return {"text": "SEAL MARKET  •  ASK MARROW KETT", "target": KETT_USE}
	return {"text": "REACH THE MENDING HOUSE VAULT", "target": vault_target}


## Ranged splicing tool. The parent hands over the point on a solid world
## surface the player aimed at; returns true when it hit one of this
## district's junction boxes (and spliced it).
static func splice(game, point: Vector3) -> bool:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return false
	var st: Dictionary = game._state()
	_defaults(st)
	if _player_pos(game).distance_to(point) > SPLICE_RANGE:
		return false
	var best := ""
	var best_d := SPLICE_HIT
	var junctions: Dictionary = rt.junctions
	for id: String in junctions:
		var d := (junctions[id] as Vector3).distance_to(point)
		if d <= best_d:
			best = id
			best_d = d
	if best.is_empty():
		return false
	var at: Vector3 = junctions[best]
	game._sound_at("voltaic", at, 1.3)
	if best == "sign":
		if bool(st.clinic_done):
			return true
		rt.clerk_away = maxf(float(rt.clerk_away), DISTRACT_SIGN)
		rt.clerk_by = "sign"
		rt.sign_fault = 2.4
		game._message("THE MENDING HOUSE SIGN STUTTERS  •  IMRE GOES OUT TO IT", 3.6)
		_say(game, rt, "IMRE — CLERK", "Not again. Nobody touch the bell, I'll be one minute.", 3.2, CLERK_COL)
	elif best == "lock":
		if not bool(st.clinic_lock_cut):
			st.clinic_lock_cut = true
			game._story_event("clinic_lock_cut", "A DEAD MAG-LOCK",
				"The vault's mag-lock drinks from a junction on the alley wall. One splice and the blue in its tube went out. The vault door will open for a pull now.",
				"THE VAULT MAG-LOCK IS DEAD")
	elif best == "motor":
		if not bool(st.clinic_sky_open):
			_open(game, st, rt, "sky")
			game._message("THE SHUTTER MOTOR KICKS  •  THE SKYLIGHT ROLLS BACK", 3.6)
	elif best.begins_with("lens_"):
		var i := int(best.trim_prefix("lens_"))
		if i < (rt.lenses as Array).size():
			var lens: Dictionary = rt.lenses[i]
			lens.loop = LOOP_TIME
			game._message("THE LENS LOOPS ON AN EMPTY STREET  •  %ds" % int(LOOP_TIME), 3.4)
	_sync(st, rt)
	return true


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


## Where Surgeon Vey is in her round: "bench", "ward" or "walking".
static func vey_at(game) -> String:
	var rt := runtime(game)
	if rt.is_empty():
		return "bench"
	return _vey_where(float(rt.vey_t))


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k]
	if not ["", "copy", "lend"].has(str(st.clinic_choice)):
		st.clinic_choice = ""
	st.clinic_alarm = clampf(float(st.clinic_alarm), 0.0, 1.0)
	st.clinic_wenna = clampi(int(st.clinic_wenna), 0, 2)


static func _ui_paused(game) -> bool:
	for field: String in ["pause_menu", "map_overlay", "journal_panel"]:
		var ui: Variant = game.get(field)
		if ui is Control and is_instance_valid(ui) and (ui as Control).visible:
			return true
	return false


static func _player_pos(game) -> Vector3:
	var pl: Variant = game.get("player")
	if pl is Node3D and is_instance_valid(pl):
		return (pl as Node3D).global_position
	return Vector3(0, -100, 0)


static func _inside(p: Vector3) -> bool:
	return p.x > X_MIN and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX and p.y > -2.0


static func _near(p: Vector3, at: Vector3, r := REACH) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 1.6


static func _in(r: Rect2, p: Vector3) -> bool:
	return r.has_point(Vector2(p.x, p.z))


static func _level(game, id: String) -> Dictionary:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


static func _station(game) -> String:
	return str(_level(game, "ch8_reach").get("station_choice", ""))


static func _heart(game) -> String:
	return str(_level(game, "ch5_orchard").get("heart_choice", ""))


static func _hesk(game) -> String:
	var flags: Variant = game.get("story_flags")
	if flags is Array:
		return Hesk.result(game)
	return ""


static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


## Caelen's line, or Ilse's for him when he gave his voice to the Orchard.
static func _caelen(game, rt: Dictionary, line: String, for_him: String, seconds := 4.2) -> void:
	if _heart(game) == "caelen":
		_say(game, rt, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", line, seconds, CAELEN_COL)


static func _vey_period() -> float:
	var t := 0.0
	for s: float in VEY_CYCLE:
		t += s
	return t


static func _vey_where(t: float) -> String:
	var a: float = VEY_CYCLE[0]
	var b: float = a + float(VEY_CYCLE[1])
	var c: float = b + float(VEY_CYCLE[2])
	if t < a:
		return "bench"
	if t < b:
		return "walking"
	if t < c:
		return "ward"
	return "walking"


static func _vey_pos(t: float) -> Vector3:
	var a: float = VEY_CYCLE[0]
	var b: float = a + float(VEY_CYCLE[1])
	var c: float = b + float(VEY_CYCLE[2])
	if t < a:
		return VEY_BENCH
	if t < b:
		return VEY_BENCH.lerp(VEY_WARD, (t - a) / (b - a))
	if t < c:
		return VEY_WARD
	return VEY_WARD.lerp(VEY_BENCH, (t - c) / (_vey_period() - c))


# =============================================================================
# Watching: trespass, staff, lenses, alarm
# =============================================================================

## Is the player somewhere they would be thrown out of, right now?
static func _trespass(st: Dictionary, rt: Dictionary, p: Vector3) -> bool:
	if bool(st.clinic_done):
		return false
	if not str(rt.pick).is_empty():
		return true
	if _in(CLINIC, p) and p.y > ROOF_Y - 0.8:
		return true
	if p.y > 3.0:
		return false
	if _in(VAULT, p):
		return true
	if (_in(WARD, p) or _in(FITTING, p)) and not bool(st.clinic_chit):
		return true
	return false


static func _lens_dir(lens: Dictionary, t: float) -> float:
	return float(lens.yaw) + float(lens.sweep) * sin(t * float(lens.speed) + float(lens.offset))


static func _lens_sees(game, rt: Dictionary, lens: Dictionary, p: Vector3) -> bool:
	if float(lens.loop) > 0.0 or str(rt.phase) != "live":
		return false
	var eye: Vector3 = lens.eye
	var chest := p + Vector3.UP * 1.1
	var flat := Vector2(chest.x - eye.x, chest.z - eye.z)
	if flat.length() > float(lens.range) or flat.length() < 0.2:
		return false
	var yaw := _lens_dir(lens, float(rt.time))
	var look := Vector2(sin(yaw), cos(yaw))
	if look.angle_to(flat.normalized()) > float(lens.half) or look.angle_to(flat.normalized()) < -float(lens.half):
		return false
	return _clear(game, eye, chest)


static func _clear(game, a: Vector3, b: Vector3) -> bool:
	var world: Variant = game.get_world_3d() if game.has_method("get_world_3d") else null
	if not (world is World3D):
		return true
	var q := PhysicsRayQueryParameters3D.create(a + (b - a).normalized() * 0.3, b)
	q.collision_mask = L.LAYER_WORLD
	var pl: Variant = game.get("player")
	if pl is CollisionObject3D and is_instance_valid(pl):
		q.exclude = [(pl as CollisionObject3D).get_rid()]
	return (world as World3D).direct_space_state.intersect_ray(q).is_empty()


## Who sees the player trespass: "imre", "vey", "lens_N" or "".
static func _seen_by(game, st: Dictionary, rt: Dictionary, p: Vector3) -> String:
	if str(rt.phase) == "free" or not _trespass(st, rt, p):
		return ""
	var dark := str(rt.phase) == "blackout"
	if p.y < 3.0 and _in(CLINIC, p):
		# Imre at the counter: the gate and the front of the ward.
		if float(rt.clerk_away) <= 0.0:
			if dark:
				if Vector2(p.x - CLERK_POS.x, p.z - CLERK_POS.z).length() < BLACKOUT_SIGHT:
					return "imre"
			elif _in(CLERK_SEES, p):
				return "imre"
		# Surgeon Vey on her round.
		var where := _vey_where(float(rt.vey_t))
		var vp := _vey_pos(float(rt.vey_t))
		if dark:
			if Vector2(p.x - vp.x, p.z - vp.z).length() < BLACKOUT_SIGHT and where != "walking":
				return "vey"
		elif where == "bench" and (_in(FITTING, p) or (str(rt.pick) == "vault")):
			return "vey"
		elif where == "ward" and _in(WARD, p):
			return "vey"
	var lenses: Array = rt.lenses
	for i in lenses.size():
		if _lens_sees(game, rt, lenses[i], p):
			return "lens_%d" % i
	return ""


static func _step_watch(game, st: Dictionary, rt: Dictionary, p: Vector3, dt: float) -> void:
	var who := _seen_by(game, st, rt, p)
	rt.seen_by = who
	var alarm := float(st.clinic_alarm)
	if who.is_empty():
		alarm = maxf(0.0, alarm - 0.3 * dt)
		if alarm <= 0.0:
			rt.barked = {}
	else:
		var rate := 1.2 if not who.begins_with("lens") else 0.7
		if who.begins_with("lens") and bool(rt.open_road):
			rate *= 1.35
		if not str(rt.pick).is_empty():
			rate *= 1.6
		alarm += rate * dt
		_bark(game, rt, who)
	st.clinic_alarm = clampf(alarm, 0.0, 1.0)
	if float(st.clinic_alarm) >= 1.0:
		_caught(game, st, rt, who)


static func _bark(game, rt: Dictionary, who: String) -> void:
	var barked: Dictionary = rt.barked
	if barked.has(who):
		return
	barked[who] = true
	if who == "imre":
		_say(game, rt, "IMRE — CLERK", "Excuse me. Excuse me! Appointments only past the counter.", 3.0, CLERK_COL)
	elif who == "vey":
		_say(game, rt, "OTTOLINE VEY — SURGEON", "Who's there? This is a clean room. Show me your hands.", 3.0, VEY_COL)
	else:
		game._sound_at("alarm", _lens_at(rt, who), 1.4)
		game._message("A WARDEN LENS HAS YOU  •  GET OUT OF ITS BEAM", 2.4)


static func _lens_at(rt: Dictionary, who: String) -> Vector3:
	var i := int(who.trim_prefix("lens_"))
	if i >= 0 and i < (rt.lenses as Array).size():
		return (rt.lenses[i] as Dictionary).eye
	return CLINIC.get_center().x * Vector3.RIGHT


static func _caught(game, st: Dictionary, rt: Dictionary, who: String) -> void:
	st.clinic_alarm = 0.0
	st.clinic_caught = int(st.clinic_caught) + 1
	rt.pick = ""
	rt.pick_t = 0.0
	rt.barked = {}
	var pl: Variant = game.get("player")
	if pl is CharacterBody3D and is_instance_valid(pl):
		(pl as CharacterBody3D).global_position = SQUARE_OUT + Vector3.UP * 0.1
		(pl as CharacterBody3D).velocity = Vector3.ZERO
		# Caught mid-fall (off the roof, say): no fall damage on the square,
		# and drop anything carried.
		var held: Variant = game.get("held_body")
		if is_instance_valid(held) and held is RigidBody3D:
			(held as RigidBody3D).gravity_scale = 1.0
		game.set("held_body", null)
		if game.has_method("_reset_arrival_motion"):
			game.call("_reset_arrival_motion")
	game._sound_at("door_slam", FRONT_DOOR + Vector3.UP, 0.9)
	var by := "Imre"
	if who == "vey":
		by = "Surgeon Vey"
	elif who.begins_with("lens"):
		by = "A parish warden who came running when the lens shrieked"
	game._story_event("clinic_caught", "SHOWN THE DOOR",
		"Caught where I shouldn't be. %s walked me out to Lamp Square by the elbow and told me the parish has long memory and short patience. Nobody called the Wall. In the Glass Parish, nobody ever calls the Wall." % by,
		"")
	game._message("CAUGHT  •  WALKED OUT TO LAMP SQUARE  •  TRY ANOTHER WAY", 4.0)


# =============================================================================
# Picking, knocking, doors
# =============================================================================

static func _lock_spot(id: String) -> Vector3:
	match id:
		"back":
			return BACK_OUT
		"sky":
			return SKY_USE
		_:
			return VAULT_OUT


static func _start_pick(game, st: Dictionary, rt: Dictionary, id: String) -> void:
	if bool(st.clinic_done):
		return
	rt.pick = id
	rt.pick_t = 0.0
	game._sound_at("key_turn", _lock_spot(id) + Vector3.UP, 0.7)
	game._message("PICKING  •  STAY CLOSE  •  STAY UNSEEN", 2.0)


static func _step_pick(game, st: Dictionary, rt: Dictionary, p: Vector3, dt: float) -> void:
	var id := str(rt.pick)
	if id.is_empty():
		return
	if not _near(p, _lock_spot(id), REACH + 0.5):
		rt.pick = ""
		rt.pick_t = 0.0
		game._message("THE PICK SLIPS  •  YOU STEPPED AWAY", 2.0)
		return
	rt.pick_t = float(rt.pick_t) + dt
	if float(rt.pick_t) < PICK_TIME:
		return
	rt.pick = ""
	rt.pick_t = 0.0
	game._sound_at("key_turn", _lock_spot(id) + Vector3.UP, 1.2)
	_open(game, st, rt, id)
	if id == "vault":
		_caelen(game, rt, "Five pins and a lie. Whoever cut this lock wanted it to look harder than it is.",
			"His fingers stop. One small nod. ...It's open. He's almost disappointed.")


static func _open(game, st: Dictionary, rt: Dictionary, id: String) -> void:
	var key := "clinic_%s_open" % id
	if bool(st.get(key, false)):
		return
	st[key] = true
	_sync(st, rt)
	match id:
		"back":
			game._sound_at("door_groan", BACK_OUT + Vector3.UP, 1.1)
		"sky":
			game._sound_at("gear_grind", SKY_USE + Vector3.UP, 0.9)
			game._story_event("clinic_skylight", "THE SKYLIGHT",
				"The shutter rolled back on a square of cold blue light: the vault, straight down. Rain fell past me into it and hissed on the lathe.",
				"THE SKYLIGHT IS OPEN  •  DROP INTO THE VAULT")
		"vault":
			game._sound_at("iron_release", VAULT_OUT + Vector3.UP, 1.0)
			game._story_event("clinic_vault", "THE SEAL VAULT",
				"Glass hands in velvet trays, wax blanks, the engraving lathe humming under a hood, and in a lit cradle at the far end the seal of Brannoc Tull, courier of the Wall: his name, his face, his right to walk through a gate.",
				"THE VAULT IS OPEN")
		"mirror":
			game._sound_at("door_groan", MIRROR_BOOTH + Vector3.UP, 1.4)
		"panel":
			game._sound_at("gear_grind", PANEL_PASSAGE + Vector3.UP, 1.3)


static func _step_knocks(game, st: Dictionary, rt: Dictionary) -> void:
	var knocks: Array = rt.knocks
	if knocks.is_empty():
		return
	if float(rt.time) - float(knocks[knocks.size() - 1]) < KNOCK_END:
		return
	var groups: Array[int] = [1]
	for i in range(1, knocks.size()):
		if float(knocks[i]) - float(knocks[i - 1]) > KNOCK_GAP:
			groups.append(1)
		else:
			groups[groups.size() - 1] += 1
	knocks.clear()
	if groups == [1, 2, 1]:
		_open(game, st, rt, "mirror")
		var body := "Once, twice, once, on the confessional mirror. It thought about it, and swung inward on a passage no wider than my shoulders, running north along the blind side of the Mending House."
		if _station(game) == "private":
			body += " The same knock we sent out on the sealed band. Somebody in this parish was listening that night."
		game._story_event("clinic_mirror", "KNOCK LIKE FAMILY", body, "THE MIRROR OPENS  •  A PASSAGE NORTH")
		return
	st.clinic_knock_fail = int(st.clinic_knock_fail) + 1
	game._message("THE MIRROR SHOWS YOU YOURSELF  •  NOTHING ELSE", 2.4)
	if int(st.clinic_knock_fail) == 2:
		_caelen(game, rt, "Not like a stranger. Like family. Once, twice, once.",
			"He takes my hand and knocks it for me on my own palm: once, twice, once.")


# =============================================================================
# Interactions
# =============================================================================

static func _arrive(game, st: Dictionary, rt: Dictionary) -> void:
	st.clinic_seen = true
	var body := "The west of the Glass Parish never sleeps and never dries. Neon in every gutter, and a back-alley clinic lit like an operating theatre: the Mending House, where they fit glass hands and, if you know who to ask, the seals that go in them. A Wall courier is under the knife tonight. His seal is the way through."
	if bool(rt.open_road):
		body += " Since the open road, the Wall knows how people come in. There are new red lenses on the poles."
	else:
		body += " The Wall doesn't know the sealed road. Its lenses here are old and bored."
	game._story_event("clinic_arrival", "THE MENDING HOUSE", body, "THE GLASS PARISH  •  THE MENDING HOUSE")
	_caelen(game, rt, "A seal is a name you can hold. Somebody here sells them. Let's see who.",
		"He's watching the clinic sign. He taps his own wrist, where a seal would sit. ...We need one of those.")


static func _kett_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.clinic_done):
		if use:
			More.say(game, st, "kett", "MARROW KETT — FIXER", KETT_COL, [
				"Two of him in the city now. I give it a month before one of them owes me money." if str(st.clinic_choice) == "copy" else "Vey counts her cradles in the morning. I'd be somewhere else in the morning.",
				"No refunds on chits. Yours worked.",
			])
		return "[ E ] TALK TO MARROW KETT"
	if not bool(st.clinic_kett):
		if use:
			st.clinic_kett = true
			st.clinic_chit = true
			_say(game, rt, "MARROW KETT — FIXER", "A seal off the Mending House? Ha. Vey's got a courier on her table tonight, Brannoc Tull. His seal's sitting in her vault in a little lit cradle like a saint's knucklebone.", 5.0, KETT_COL)
			_say(game, rt, "MARROW KETT — FIXER", "Here. An appointment chit. Imre lets you past the counter with that. The vault's your own problem.", 4.2, KETT_COL)
			game._message("APPOINTMENT CHIT  •  THE WARD AND FITTING ROOM ARE OPEN TO YOU", 4.0)
		return "[ E ] TALK TO MARROW KETT"
	if use:
		var tips := [
			"Vey does her round every half-minute. While she's at the courier's bed, nobody's looking at the vault door.",
			"Imre's sign shorts out if you look at it wrong. Its junction is right there by the door. She always goes out to kick it.",
			"Back door's a cheap bolt. The yard lens is not cheap. Splice its box and it'll watch an empty yard for a while.",
			"Roof's got a skylight straight into the vault. Padlock, or the shutter motor next to it. Mind the lens on the corner.",
			"The vault's mag-lock eats from a box on the north alley. Cut it and the door's just a door.",
			"Me? I'd confess. That booth by the passage wall takes the old knock. Don't tell anyone I told you.",
		]
		var i := int(rt.kett_i) % tips.size()
		rt.kett_i = i + 1
		if i == tips.size() - 1:
			st.clinic_hint = true
		_say(game, rt, "MARROW KETT — FIXER", tips[i], 4.6, KETT_COL)
	return "[ E ] ASK KETT HOW TO GET IN"


static func _read_board(game, st: Dictionary, rt: Dictionary) -> void:
	st.clinic_board = true
	game._sound("page", 1.0, -17.0)
	var body := "Kett's board of seals: rows of little glass discs on hooks, each with a paper tag. TAILOR, NORTH QUAY, HONEST FACE. CLERK, NO DEBTS. And at the bottom, under a strip of black tape, the dead: seals whose owners drowned or walked into the Reach and never came back."
	if _station(game) == "private":
		body += " One tag reads W. CROFT, DROWNED FARMS, PRESUMED. Wenna Croft, who asked the open band for a road and got silence. Her face is for sale for nine crowns."
	elif _station(game) == "open":
		body += " A tag reads W. CROFT, WITHDRAWN, and someone has written underneath in a child's hand: SHE CAME HOME."
	var hesk := _hesk(game)
	if hesk == Hesk.PUBLIC:
		body += " Pinned apart from the rest: PIP HESK, NOT FOR SALE. Everybody knows that face now."
	elif hesk == Hesk.PRIVATE:
		body += " One tag has been turned to the wall. Kett won't say whose. I didn't ask twice."
	game._story_event("clinic_board", "THE BOARD OF SEALS", body, "THE BOARD OF SEALS  •  JOURNAL")


static func _wenna_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	var stage := int(st.clinic_wenna)
	if stage == 0:
		if use:
			st.clinic_wenna = 1
			var known := "I'd know that knock in the dark." if _heart(game) == "caelen" else "I'd know that voice in the dark."
			_say(game, rt, "WENNA CROFT", "You! You're the mast. %s Six of us walked in on your road, two small. We're selling lamp oil to the clinic now, if you can believe it." % known, 5.2, WENNA_COL)
			if not bool(st.clinic_done):
				_say(game, rt, "WENNA CROFT", "If you need Imre looking the other way, I owe you a great deal more than a chat at her counter.", 4.2, WENNA_COL)
		return "[ E ] TALK TO WENNA CROFT"
	if float(rt.clerk_away) > 0.0 and str(rt.clerk_by) == "wenna":
		return "WENNA IS KEEPING IMRE BUSY"
	if bool(st.clinic_done):
		if use:
			More.say(game, st, "wenna", "WENNA CROFT", WENNA_COL, [
				"I bought a bottle in the end. I felt bad. I don't know what it's for.",
				"The small ones have seen a tram. That's all we'll hear about until spring.",
			])
		return "[ E ] TALK TO WENNA CROFT"
	if use:
		st.clinic_wenna = 2
		rt.clerk_away = DISTRACT_WENNA
		rt.clerk_by = "wenna"
		_say(game, rt, "WENNA CROFT", "Leave it with me. I'll ask her about every bottle twice.", 3.4, WENNA_COL)
		game._message("WENNA GOES TO IMRE'S COUNTER  •  %ds" % int(DISTRACT_WENNA), 3.6)
	return "[ E ] ASK WENNA TO KEEP IMRE BUSY"


static func _read_chalk(game, st: Dictionary, rt: Dictionary) -> void:
	st.clinic_hint = true
	game._sound("page", 1.0, -17.0)
	game._message("CHALK ON THE BOOTH: KNOCK LIKE FAMILY", 3.6)
	_caelen(game, rt, "Knock like family. Once, twice, once. The supper knock I taught Sera and Ilse.",
		"He's tracing the chalk. He knocks on the air: once, twice, once.")


static func _mirror_booth_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.clinic_mirror_open):
		return ""
	if use:
		(rt.knocks as Array).append(float(rt.time))
		game._sound_at("door_slam", MIRROR_BOOTH + Vector3.UP * 1.4, 2.2)
	if bool(st.clinic_hint):
		return "[ E ] KNOCK ON THE MIRROR  •  LIKE FAMILY"
	return "[ E ] KNOCK ON THE MIRROR"


static func _read_drawer(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.clinic_secret):
		game._message("THE DRAWER OF NAMES  •  YOU'VE SEEN ENOUGH", 2.4)
		return
	st.clinic_secret = true
	game._sound("page", 1.0, -17.0)
	var body := "A narrow drawer in the passage wall, wet with condensation. Inside, packed in sawdust, two hundred seals, all of them cut from the hands of the drowned that the Reach gives back each spring. Vey doesn't make blanks. She harvests them. Every 'new' name in the Glass Parish was somebody's."
	if _station(game) == "private":
		body += " Wenna Croft's tag isn't here. Hers made it as far as Kett's board."
	game._story_event("clinic_secret", "THE DRAWER OF NAMES", body, "THE DRAWER OF NAMES  •  JOURNAL")
	_caelen(game, rt, "Every name in this parish is borrowed from somebody who can't ask for it back.",
		"He closes the drawer very gently, as if someone inside were asleep.")


static func _vault_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.clinic_vault_open):
		return ""
	if bool(st.clinic_lock_cut):
		if use:
			_open(game, st, rt, "vault")
		return "[ E ] PULL THE DEAD MAG-LOCK DOOR"
	if use:
		_start_pick(game, st, rt, "vault")
	return "[ E ] PICK THE VAULT LOCK  •  WAIT FOR VEY TO LOOK AWAY"


static func _brannoc_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.clinic_done):
		if use:
			var papers_line := Papers.brannoc_line(st)
			if not papers_line.is_empty():
				_say(game, rt, "BRANNOC TULL — COURIER", papers_line, 6.0, BRANNOC_COL)
			elif str(st.clinic_choice) == "lend":
				_say(game, rt, "BRANNOC TULL — COURIER", "Bring it back warm. I'll be here, learning to hold a cup with glass.", 3.6, BRANNOC_COL)
			else:
				_say(game, rt, "BRANNOC TULL — COURIER", "Still here? Vey says I'll ride again by spring. Good as new. Good as ever.", 3.6, BRANNOC_COL)
		return "[ E ] SPEAK WITH BRANNOC"
	if not bool(st.clinic_talked):
		if use:
			st.clinic_talked = true
			_say(game, rt, "BRANNOC TULL — COURIER", "Twelve years on the gate road and a cart wheel takes my hand in the last mile. They're putting the seal in a glass one. Says it'll feel like mine in a month.", 5.2, BRANNOC_COL)
			if bool(rt.open_road):
				_say(game, rt, "BRANNOC TULL — COURIER", "Since that open road went out, the Wardens ride my route at night with their lenses lit. Hunting walkers. I hand them their letters and pretend I can't see.", 4.8, BRANNOC_COL)
			else:
				_say(game, rt, "BRANNOC TULL — COURIER", "There's a knock going round the gate camps lately. Once, twice, once. The Wardens can't make head or tail of it. I like that.", 4.8, BRANNOC_COL)
			_caelen(game, rt, "We need to get through the Wall. Your seal could do it.",
				"He's showing the courier his empty wrist. Then the Wall, on the map. Brannoc understands before I say a word.")
		return "[ E ] SIT WITH THE COURIER"
	if not bool(st.clinic_lent):
		if use:
			st.clinic_lent = true
			if bool(rt.open_road):
				_say(game, rt, "BRANNOC TULL — COURIER", "Take it. Better my name walks with you than rides with them. Bring it back. Without it I'm nobody, and nobody doesn't get paid.", 5.0, BRANNOC_COL)
			else:
				_say(game, rt, "BRANNOC TULL — COURIER", "You'd ask, wouldn't you. Most would just take. ...Go on. It's in her vault. Bring it back before the frost, or I'm a ghost with a glass hand.", 5.0, BRANNOC_COL)
			game._story_event("clinic_lent", "A NAME ON LOAN",
				"Brannoc Tull said yes. Until I bring his seal back he can't ride, can't draw his pay, can't prove he's anyone. He said yes anyway.",
				"BRANNOC WILL LEND HIS SEAL  •  IT IS IN THE VAULT")
		return "[ E ] ASK BRANNOC TO LEND YOU HIS SEAL"
	if use:
		_say(game, rt, "BRANNOC TULL — COURIER", "Vault's through the fitting room. Mind Vey. She bites.", 3.0, BRANNOC_COL)
	return "BRANNOC  •  'IT'S IN HER VAULT. BRING IT BACK.'"


static func _lathe_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.clinic_done):
		if str(st.clinic_choice) == "copy":
			return "THE LATHE TICKS AS IT COOLS"
		return "THE LATHE IS COLD"
	# The price is said at the lathe. The second press pays it.
	if float(rt.time) - float(rt.get("lathe_t", -INF)) > LATHE_ARMED:
		if use:
			rt.lathe_t = rt.time
			game._sound("key_turn", 0.9)
			var price := "Two hands with one name. The Wall's lenses will read them both, and some night one of them will be the wrong one."
			if bool(rt.open_road):
				price += " They check couriers twice now."
			_caelen(game, rt, price, price, 5.5)
			game._message("TWO SEALS, ONE NAME  •  THE WALL READS BOTH", 5.0)
		return "[ E ] COPY BRANNOC'S SEAL INTO BLANK GLASS  •  HE WILL NEVER KNOW"
	if use:
		rt.lathe_t = -INF
		_complete(game, st, rt, "copy")
	return "[ E ] AGAIN TO CUT THE COPY  •  CANNOT BE UNDONE"


static func _cradle_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.clinic_done):
		if str(st.clinic_choice) == "lend":
			return "AN EMPTY CRADLE"
		return "BRANNOC'S SEAL  •  BACK IN ITS CRADLE  •  AND IN YOUR POCKET"
	if not bool(st.clinic_lent):
		if bool(st.clinic_talked):
			return "BRANNOC TULL'S SEAL  •  ASK HIM FOR IT, OR COPY IT AT THE LATHE"
		return "BRANNOC TULL'S SEAL  •  NOT YOURS  •  COPY IT AT THE LATHE, OR FIND ITS OWNER"
	if use:
		_complete(game, st, rt, "lend")
	return "[ E ] TAKE THE SEAL BRANNOC LENT YOU  •  CANNOT BE UNDONE"


static func _complete(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	if bool(st.clinic_done):
		return
	st.clinic_done = true
	st.clinic_choice = choice
	st.clinic_alarm = 0.0
	st.clinic_vault_open = true
	rt.pick = ""
	_sync(st, rt)
	var station := _station(game)
	var heart := _heart(game)
	game._sound_at("glass_burst", LATHE + Vector3.UP, 1.6 if choice == "copy" else 2.0)
	game._sound_at("bell", CRADLE + Vector3.UP, 1.4)
	var body := ""
	if choice == "copy":
		body = "I set Brannoc Tull's seal in the lathe and let it read him into a drowned man's blank. Ten minutes of blue light, and there were two of him. His went back into its cradle, warm. He'll wake with a glass hand and never know."
		body += " The Wall's lenses will read us both. Some night at some gate, one of us will be the wrong one."
		if station == "open":
			body += " And the Wall checks couriers twice since the open road. It won't be a long wait."
		elif station == "private":
			body += " Wenna Croft's face was still on Kett's board when I left. I could have copied hers instead. Nobody would have minded, because nobody is left to mind. That's the trouble."
	else:
		body = "I lifted Brannoc Tull's seal out of its cradle with his blessing. It's warm in my pocket, the weight of a man's whole name. Until I bring it back he can't ride, can't draw his pay, can't prove he's anyone."
		if station == "open":
			body += " He'd rather a stranger carried his name than see a Warden ride it down the open road."
		elif station == "private":
			body += " He likes the knock going round the camps. He thinks a man should be asked. I think so too, now."
		body += " Vey will find an empty cradle in the morning and a courier who swears he lost it in his sleep."
	if bool(st.clinic_secret):
		body += " I know where her blanks come from now. A drawer of drowned names behind the vault wall."
	if heart == "caelen":
		body += " I did the work with my hands. Losing my voice didn't cost me my trade."
	game._story_event("clinic_" + choice, "BRANNOC'S SEAL", body, "")
	if choice == "copy":
		_caelen(game, rt, "Two of him now. Let's be the one that deserves it.",
			"He holds the copy to the light. Two of the same face. He puts it away and won't look at me.")
	else:
		_caelen(game, rt, "A name you've been lent is heavier than one you've stolen.",
			"He closes his fist on the seal, then opens it, then closes it again. Carefully.")
	game._message("IDENTITY SEAL TAKEN  •  LEAVE THE MENDING HOUSE", 5.0)


# =============================================================================
# Phases, sync and animation
# =============================================================================

static func _phase_changed(game, st: Dictionary, rt: Dictionary, phase: String) -> void:
	var was := str(rt.phase)
	rt.phase = phase
	if phase == "blackout" and not bool(st.clinic_done):
		_say(game, rt, "IMRE — CLERK", "Lights! Who's on the street lines again? Doctor, I can't see the book!", 3.0, CLERK_COL)
	elif was == "blackout" and phase == "live" and not bool(st.clinic_done):
		game._message("THE PARISH LIGHTS COME BACK", 2.0)


static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var doors: Dictionary = rt.doors
	for id: String in doors:
		var d: Dictionary = doors[id]
		var open := bool(st.get("clinic_%s_open" % id, false))
		var leaf: Variant = d.get("leaf")
		if leaf is CollisionObject3D and is_instance_valid(leaf):
			(leaf as CollisionObject3D).collision_layer = 0 if open else L.LAYER_WORLD
		d.target = 1.0 if open else 0.0
	var lock_tube: Variant = rt.get("lock_tube")
	if lock_tube is MeshInstance3D and is_instance_valid(lock_tube):
		(lock_tube as MeshInstance3D).material_override = (rt.mats as Dictionary).dead if bool(st.clinic_lock_cut) else (rt.mats as Dictionary).neon_cyan
	var seal: Variant = rt.get("seal_node")
	if seal is Node3D and is_instance_valid(seal):
		(seal as Node3D).visible = not (bool(st.clinic_done) and str(st.clinic_choice) == "lend")


static func _animate(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var phase := str(rt.phase)
	var dark := phase == "blackout"
	var m: Dictionary = rt.mats
	# Doors swing or slide toward their target.
	var doors: Dictionary = rt.doors
	for id: String in doors:
		var d: Dictionary = doors[id]
		var k := move_toward(float(d.k), float(d.target), dt * 2.2) if dt > 0.0 else float(d.target)
		d.k = k
		var node: Node3D = d.node
		if not is_instance_valid(node):
			continue
		if str(d.kind) == "swing":
			node.rotation.y = float(d.yaw) * k
		else:
			node.position = (d.rest as Vector3) + (d.slide as Vector3) * k
	# Neon: steady when live, out in the blackout, a stutter on the spliced sign.
	rt.sign_fault = maxf(0.0, float(rt.get("sign_fault", 0.0)) - dt)
	for n: Variant in rt.neon:
		if not (n is GeometryInstance3D) or not is_instance_valid(n):
			continue
		var g := n as GeometryInstance3D
		var lit := not dark
		if g.has_meta("sign") and float(rt.sign_fault) > 0.0:
			lit = fmod(t * 11.0, 1.0) > 0.55
		g.visible = lit
	for lamp: Variant in rt.lamps:
		if not (lamp is OmniLight3D) or not is_instance_valid(lamp):
			continue
		var l := lamp as OmniLight3D
		var base := float(l.get_meta("base", 1.0))
		if dark:
			l.light_energy = base * (0.12 if l.has_meta("candle") else 0.0)
		else:
			l.light_energy = base * (0.92 + 0.08 * sin(t * 9.0 + l.position.x * 3.0))
	# Lenses sweep; looped lenses freeze blue; all dark in the blackout.
	var seen := str(rt.seen_by)
	var lenses: Array = rt.lenses
	for i in lenses.size():
		var lens: Dictionary = lenses[i]
		var pivot: Node3D = lens.pivot
		if not is_instance_valid(pivot):
			continue
		var looped := float(lens.loop) > 0.0
		var off := dark or phase == "free" or bool(st.get("clinic_done", false))
		if not looped and not dark:
			pivot.rotation.y = _lens_dir(lens, t)
		var beam: Node3D = lens.beam
		beam.visible = not dark
		var mat: Material = m.lens_beam
		if looped:
			mat = m.loop_beam
		elif off:
			mat = m.idle_beam
		elif seen == "lens_%d" % i:
			mat = m.lens_hot
		(lens.beam_mesh as MeshInstance3D).material_override = mat
	# Imre: at her counter, at the sign, or chatting with Wenna.
	var clerk: Variant = rt.get("clerk")
	if clerk is Node3D and is_instance_valid(clerk):
		var to := CLERK_POS
		if float(rt.clerk_away) > 0.0:
			to = CLERK_SIGN if str(rt.clerk_by) == "sign" else Vector3(-40.6, 0.0, -14.0)
		(clerk as Node3D).position = (clerk as Node3D).position.move_toward(to, maxf(dt, 0.0) * 3.0) if dt > 0.0 else to
		Footfalls.walk(game, rt, "clerk", (clerk as Node3D).global_position, dt)
	var wenna: Variant = rt.get("wenna")
	if wenna is Node3D and is_instance_valid(wenna):
		var wto := WENNA
		if float(rt.clerk_away) > 0.0 and str(rt.clerk_by) == "wenna":
			wto = WENNA_COUNTER
		(wenna as Node3D).position = (wenna as Node3D).position.move_toward(wto, dt * 4.0) if dt > 0.0 else wto
		Footfalls.walk(game, rt, "wenna", (wenna as Node3D).global_position, dt)
	var vey: Variant = rt.get("vey")
	if vey is Node3D and is_instance_valid(vey):
		(vey as Node3D).position = _vey_pos(float(rt.vey_t))
		Footfalls.walk(game, rt, "vey", (vey as Node3D).global_position, dt)
	# The seal in its cradle breathes cold light; the lathe hums.
	var seal: Variant = rt.get("seal_node")
	if seal is Node3D and is_instance_valid(seal):
		(seal as Node3D).rotation.y = t * 0.8
	var pick_glow: Variant = rt.get("pick_glow")
	if pick_glow is Node3D and is_instance_valid(pick_glow):
		(pick_glow as Node3D).visible = not str(rt.pick).is_empty()
		if (pick_glow as Node3D).visible:
			(pick_glow as Node3D).position = _lock_spot(str(rt.pick)) + Vector3(0, 1.1, 0)


# =============================================================================
# Geometry helpers
# =============================================================================

## Blown glass that still shows its shape.
static func _blown() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("8fc3cf")
	mat.roughness = 0.12
	mat.metallic = 0.25
	mat.rim_enabled = true
	mat.rim = 1.0
	mat.emission_enabled = true
	mat.emission = Color("2c6f7c")
	mat.emission_energy_multiplier = 0.45
	return mat


static func _mat(color: Color, glow := 0.0, alpha := 1.0, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


static func _beam_mat(color: Color, alpha: float) -> ShaderMaterial:
	var b := ShaderMaterial.new()
	b.shader = preload("res://shaders/glass_beam.gdshader")
	b.set_shader_parameter("beam", Color(color, alpha))
	b.set_shader_parameter("pool", false)
	return b


static func _tinted(gm: Dictionary, key: String, hex: String, rough: float) -> Material:
	var src = gm.get(key)
	if src is StandardMaterial3D:
		var d: StandardMaterial3D = src.duplicate()
		d.albedo_color = Color(hex)
		d.roughness = rough
		d.remove_meta(&"surface_kind")
		return d
	return _mat(Color(hex), 0.0, 1.0, 0.0, rough)


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	return {
		"stone": gm.get("stone", _mat(Color("8f8a86"))),
		"dark": gm.get("dark", _mat(Color("4a4f52"))),
		"timber": gm.get("timber", _mat(Color("7a5a40"))),
		"iron": gm.get("iron", _mat(Color("5d6670"), 0.0, 1.0, 0.6, 0.5)),
		"brass": gm.get("brass", _mat(Color("c9a35d"), 0.0, 1.0, 0.7, 0.35)),
		"copper": gm.get("copper", _mat(Color("529e8a"))),
		"wet_stone": _tinted(gm, "dark", "5c6070", 0.28),
		"brick": _tinted(gm, "dark", "8b6369", 0.62),
		"tile": _tinted(gm, "floor", "a7bbb7", 0.28),
		"tile_dark": _tinted(gm, "floor", "6e8280", 0.32),
		"plaster": _tinted(gm, "stone", "b0bebb", 0.74),
		"glass": _mat(Color("b8f3ff"), 0.25, 0.22, 0.2, 0.05),
		"puddle": _mat(Color("18202c"), 0.0, 0.46, 0.55, 0.04),
		"velvet": _mat(Color("4a1838"), 0.0, 1.0, 0.0, 0.9),
		"linen": _mat(Color("eef2ef")),
		"paper": _mat(Color("d8ccb0")),
		"canvas_pink": _mat(Color("5c2140"), 0.0, 1.0, 0.0, 0.8),
		"canvas_teal": _mat(Color("1f4a4f"), 0.0, 1.0, 0.0, 0.8),
		"canvas_gold": _mat(Color("5a4520"), 0.0, 1.0, 0.0, 0.8),
		"skin": _mat(Color("c49a7c")),
		"coat_white": _mat(Color("e9f1f2")),
		"coat_pink": _mat(Color("b2507e")),
		"coat_grey": _mat(Color("4b4e57")),
		"coat_green": _mat(Color("586b3c")),
		"coat_brown": _mat(Color("6e4a33")),
		"blown": _blown(),
		"glass_hand": _mat(Color("c9f6ff"), 1.4, 0.55, 0.3, 0.05),
		"neon_pink": _mat(NEON_PINK, 4.0),
		"neon_cyan": _mat(NEON_CYAN, 3.6),
		"neon_gold": _mat(NEON_GOLD, 3.2),
		"neon_violet": _mat(NEON_VIOLET, 3.4),
		"lamp": _mat(Color("fff1d2"), 3.0),
		"seal": _mat(Color("9fe8ff"), 3.4, 0.85, 0.4, 0.05),
		"dead": _mat(Color("2a2d33"), 0.0, 1.0, 0.3, 0.6),
		"lens_head": _mat(Color("2c2124"), 0.0, 1.0, 0.6, 0.3),
		"lens_eye": _mat(LENS_COL, 4.0),
		"lens_beam": _beam_mat(LENS_COL, 0.3),
		"lens_hot": _beam_mat(Color("ff2020"), 0.75),
		"loop_beam": _beam_mat(LOOP_COL, 0.22),
		"idle_beam": _beam_mat(Color("704040"), 0.2),
		"junction": _mat(Color("3d4652"), 0.0, 1.0, 0.7, 0.4),
	}


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.006
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(color.darkened(0.7), 0.8)
	parent.add_child(l)
	return l


static func _omni(parent: Node3D, rt: Dictionary, pos: Vector3, color: Color, energy: float, reach: float, candle := false) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.set_meta("base", energy)
	if candle:
		l.set_meta("candle", true)
	parent.add_child(l)
	(rt.lamps as Array).append(l)
	return l


static func _neon(parent: Node3D, rt: Dictionary, node_name: String, pos: Vector3, size: Vector3, mat: Material, is_sign := false) -> Node3D:
	var n := L.box(parent, node_name, pos, size, mat, false)
	var mi := n.get_child(0) as MeshInstance3D
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if is_sign:
		mi.set_meta("sign", true)
	(rt.neon as Array).append(mi)
	return n


static func _sphere(parent: Node3D, node_name: String, pos: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Axis wall along x at constant z, with door gaps [[x0, x1], ...] and lintels.
static func _wall_x(parent: Node3D, mat: Material, z: float, x0: float, x1: float, gaps: Array = [], h := WALL_H, head := 2.6) -> void:
	var cuts: Array = [x0]
	for g: Array in gaps:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(x1)
	for i in range(0, cuts.size(), 2):
		var a := float(cuts[i])
		var b := float(cuts[i + 1])
		if b - a > 0.01:
			L.box(parent, "wall", Vector3((a + b) * 0.5, h * 0.5, z), Vector3(b - a, h, 0.4), mat)
	for g: Array in gaps:
		var a := float(g[0])
		var b := float(g[1])
		if h > head:
			L.box(parent, "lintel", Vector3((a + b) * 0.5, (head + h) * 0.5, z), Vector3(b - a, h - head, 0.4), mat)


static func _wall_z(parent: Node3D, mat: Material, x: float, z0: float, z1: float, gaps: Array = [], h := WALL_H, head := 2.6) -> void:
	var cuts: Array = [z0]
	for g: Array in gaps:
		cuts.append(float(g[0]))
		cuts.append(float(g[1]))
	cuts.append(z1)
	for i in range(0, cuts.size(), 2):
		var a := float(cuts[i])
		var b := float(cuts[i + 1])
		if b - a > 0.01:
			L.box(parent, "wall", Vector3(x, h * 0.5, (a + b) * 0.5), Vector3(0.4, h, b - a), mat)
	for g: Array in gaps:
		var a := float(g[0])
		var b := float(g[1])
		if h > head:
			L.box(parent, "lintel", Vector3(x, (head + h) * 0.5, (a + b) * 0.5), Vector3(0.4, h - head, b - a), mat)


## A hinged door. `axis` is the wall direction ("x" or "z"); the leaf spans
## `width` from the hinge in +axis. Opens by `yaw` radians.
static func _door(parent: Node3D, rt: Dictionary, id: String, hinge: Vector3, width: float, axis: String, yaw: float, mat: Material, trim: Material) -> void:
	var pivot := Node3D.new()
	pivot.name = "door_" + id
	pivot.position = hinge
	parent.add_child(pivot)
	var size := Vector3(width, 2.5, 0.14) if axis == "x" else Vector3(0.14, 2.5, width)
	var off := Vector3(width * 0.5, 1.25, 0) if axis == "x" else Vector3(0, 1.25, width * 0.5)
	var leaf := L.box(pivot, "leaf_" + id, off, size, mat)
	var plate := Vector3(width * 0.85, 1.1, 0) if axis == "x" else Vector3(0, 1.1, width * 0.85)
	L.box(pivot, "handle", plate, Vector3(0.1, 0.1, 0.3) if axis == "x" else Vector3(0.3, 0.1, 0.1), trim, false)
	(rt.doors as Dictionary)[id] = {"node": pivot, "leaf": leaf, "kind": "swing", "yaw": yaw, "k": 0.0, "target": 0.0}


static func _slider(parent: Node3D, rt: Dictionary, id: String, pos: Vector3, size: Vector3, slide: Vector3, mat: Material) -> Node3D:
	var holder := Node3D.new()
	holder.name = "slider_" + id
	holder.position = pos
	parent.add_child(holder)
	var leaf := L.box(holder, "leaf_" + id, Vector3.ZERO, size, mat)
	(rt.doors as Dictionary)[id] = {"node": holder, "leaf": leaf, "kind": "slide", "rest": pos, "slide": slide, "k": 0.0, "target": 0.0}
	return holder


static func _junction(parent: Node3D, rt: Dictionary, m: Dictionary, id: String, pos: Vector3, facing: Vector3) -> void:
	var size := Vector3(0.5, 0.6, 0.22)
	if absf(facing.x) > 0.5:
		size = Vector3(0.22, 0.6, 0.5)
	L.box(parent, "junction_" + id, pos, size, m.junction)
	_neon(parent, rt, "junction_lamp_" + id, pos + facing * 0.13 + Vector3.UP * 0.18, Vector3(0.08, 0.08, 0.08), m.neon_cyan)
	(rt.junctions as Dictionary)[id] = pos


static func _figure(parent: Node3D, node_name: String, pos: Vector3, yaw: float, coat: Material, skin: Material, extra: Material = null) -> Node3D:
	var f := Node3D.new()
	f.name = node_name
	f.position = pos
	f.rotation.y = yaw
	parent.add_child(f)
	L.cone(f, "coat", Vector3(0, 0.62, 0), 0.32, 0.2, 1.24, coat, 10)
	L.cylinder(f, "torso", Vector3(0, 1.38, 0), 0.19, 0.42, coat, false, 10)
	_sphere(f, "head", Vector3(0, 1.74, 0), 0.15, skin)
	for side in [-1.0, 1.0]:
		var arm := L.cylinder(f, "arm", Vector3(side * 0.25, 1.28, 0.05), 0.06, 0.6, coat, false, 6)
		arm.rotation.x = 0.25
	if extra != null:
		_sphere(f, "glass_hand", Vector3(0.27, 1.0, 0.16), 0.08, extra)
	return f


# =============================================================================
# The Mending House
# =============================================================================

static func _build_clinic(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var x0 := CLINIC.position.x
	var x1 := CLINIC.end.x
	var z0 := CLINIC.position.y
	var z1 := CLINIC.end.y
	# Tiled floor inside, a hair above the parent's ground.
	L.box(root, "clinic_floor", Vector3(-46.0, 0.01, -17.0), Vector3(15.6, 0.02, 13.6), m.tile, false)
	L.box(root, "vault_floor", Vector3(-52.0, 0.015, -17.0), Vector3(3.6, 0.02, 13.6), m.tile_dark, false)
	# Outer walls: brick, neon trim, doors.
	_wall_x(root, m.brick, z0, x0, x1)
	_wall_x(root, m.brick, z1, x0, x1, [[-49.6, -48.0]])
	_wall_z(root, m.brick, x1, z0, z1, [[-18.0, -16.0]], WALL_H, 3.0)
	_wall_z(root, m.brick, x0, z0, z1, [[-16.0, -14.4]])
	# Interior partitions.
	_wall_z(root, m.plaster, -42.0, z0 + 0.2, z1 - 0.2, [[-13.6, -12.0]])
	_wall_x(root, m.plaster, -17.0, -49.8, -42.2, [[-45.2, -43.6]])
	_wall_z(root, m.plaster, -50.0, z0 + 0.2, z1 - 0.2, [[-21.6, -20.0]])
	# Doors.
	_door(root, rt, "back", Vector3(-49.6, 0.0, -10.0), 1.6, "x", -1.45, m.timber, m.brass)
	_door(root, rt, "vault", Vector3(-50.0, 0.0, -21.6), 1.6, "z", -1.4, m.iron, m.brass)
	_slider(root, rt, "panel", Vector3(-54.0, 1.3, -15.2), Vector3(0.3, 2.6, 1.6), Vector3(0, 0, 1.7), m.brick)
	# Glass shopfront either side of the front door: bright, open, inviting.
	for z: float in [-21.5, -12.5]:
		L.box(root, "shop_window", Vector3(x1 + 0.22, 1.9, z), Vector3(0.06, 2.2, 3.4), m.glass, false)
		_neon(root, rt, "window_tube", Vector3(x1 + 0.27, 3.1, z), Vector3(0.05, 0.06, 3.6), m.neon_cyan)
		L.box(root, "window_sill", Vector3(x1 + 0.3, 0.75, z), Vector3(0.25, 0.1, 3.6), m.iron, false)
	# The sign and its junction.
	# Keep emissive tubing away from the lettering so the name survives bloom.
	L.box(root, "sign_back", Vector3(x1 + 0.48, 3.64, -17.0), Vector3(0.09, 1.49, 7.2), m.iron, false)
	for y: float in [2.94, 4.34]:
		_neon(root, rt, "sign_frame", Vector3(x1 + 0.54, y, -17.0), Vector3(0.055, 0.042, 7.2), m.neon_pink, true)
	for z: float in [-21.5, -12.5]:
		for i in [-1, 0, 1]:
			L.box(root, "sash", Vector3(x1 + 0.28, 1.9, z + i * 1.13), Vector3(0.08, 2.21, 0.054), m.brass, false)
		L.box(root, "sash", Vector3(x1 + 0.28, 2.36, z), Vector3(0.08, 0.06, 3.4), m.brass, false)
	var sign := _label(root, Vector3(x1 + 0.57, 3.82, -17.0), PI * 0.5, "THE MENDING HOUSE", NEON_PINK, 96)
	sign.set_meta("sign", true)
	(rt.neon as Array).append(sign)
	var sub := _label(root, Vector3(x1 + 0.57, 3.26, -17.0), PI * 0.5, "HANDS  •  EYES  •  SEALS FITTED", NEON_CYAN, 48)
	(rt.neon as Array).append(sub)
	_neon(root, rt, "glass_hand_sign", Vector3(x1 + 0.4, 4.35, -17.0), Vector3(0.06, 0.5, 0.36), m.neon_cyan, true)
	_junction(root, rt, m, "sign", SIGN_JUNCTION, Vector3.RIGHT)
	L.box(root, "sign_cable", Vector3(x1 + 0.25, 3.0, -19.0), Vector3(0.05, 1.6, 0.05), m.iron, false)
	_omni(root, rt, Vector3(x1 + 1.6, 3.4, -17.0), NEON_PINK, 2.4, 9.0)
	# The mag-lock junction on the north wall and its tube into the vault.
	_junction(root, rt, m, "lock", LOCK_JUNCTION, Vector3.FORWARD)
	var tube := L.box(root, "lock_tube", Vector3(-52.6, 3.0, -24.27), Vector3(2.6, 0.06, 0.06), m.neon_cyan, false)
	rt.lock_tube = tube.get_child(0)
	L.box(root, "lock_tube_drop", Vector3(-51.2, 2.6, -24.27), Vector3(0.06, 0.8, 0.06), m.iron, false)
	# Brick pilasters and a cornice so the block reads from the square.
	for z: float in [z0, -19.5, -14.5, z1]:
		L.box(root, "pilaster", Vector3(x1 + 0.3, WALL_H * 0.5, z), Vector3(0.3, WALL_H, 0.5), m.dark, false)
	L.box(root, "cornice_e", Vector3(x1 + 0.3, WALL_H, -17.0), Vector3(0.35, 0.3, 14.6), m.dark, false)
	# Drain pipes and steam from the clinic's boiler.
	for spot: Vector3 in [Vector3(-38.6, 0, -9.7), Vector3(-53.0, 0, -9.7)]:
		L.cylinder(root, "drain_pipe", spot + Vector3(0, 2.4, 0), 0.09, 4.8, m.copper)
	L.add_steam_jet(root, Vector3(-44.5, 0.1, -9.6), Vector3(0.1, 1, 0.3), Color(0.8, 0.9, 1.0, 0.35))


static func _build_interior(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Waiting room: benches, the counter, a wall of glass hands.
	L.box(root, "counter", Vector3(-40.7, 0.55, -15.4), Vector3(0.8, 1.1, 2.4), m.timber)
	L.box(root, "counter_top", Vector3(-40.7, 1.13, -15.4), Vector3(1.0, 0.06, 2.6), m.brass, false)
	L.box(root, "appointment_book", Vector3(-40.6, 1.19, -15.6), Vector3(0.4, 0.05, 0.55), m.paper, false)
	_neon(root, rt, "counter_strip", Vector3(-40.28, 0.9, -15.4), Vector3(0.03, 0.04, 2.4), m.neon_pink)
	L.box(root, "bell", Vector3(-40.4, 1.22, -14.6), Vector3(0.12, 0.08, 0.12), m.brass, false)
	for z: float in [-22.6, -20.2]:
		L.box(root, "bench", Vector3(-38.9, 0.28, z), Vector3(0.9, 0.56, 1.8), m.timber, false)
	var notice := _label(root, Vector3(-41.75, 2.8, -12.8), PI * 0.5, "APPOINTMENTS ONLY", Color("5a2a3a"), 32)
	Signs.board(notice, PI * 0.5, m, {"hand": "print", "mat": m.paper, "glow": true})
	for i in 6:
		var hz := -23.2 + float(i) * 0.55
		L.box(root, "hand_hook", Vector3(-41.65, 2.0, hz), Vector3(0.1, 0.06, 0.06), m.brass, false)
		SmallThings.hand(root, "display_hand", Vector3(-41.50, 1.80, hz), 0.34, m.blown).rotation.y = -PI * 0.5 + 0.12 * (i - 2)
	_omni(root, rt, Vector3(-40.0, 4.0, -17.0), CLINIC_LIGHT, 2.2, 9.0, true)
	# Fitting room: the bench, the chair, racks of limbs.
	L.box(root, "fitting_bench", Vector3(-47.0, 0.5, -22.8), Vector3(2.4, 1.0, 1.0), m.iron)
	L.box(root, "fitting_cloth", Vector3(-47.0, 1.02, -22.8), Vector3(2.2, 0.04, 0.8), m.linen, false)
	for i in 4:
		_sphere(root, "tool_glass", Vector3(-47.9 + float(i) * 0.6, 1.1, -22.7), 0.06, m.glass_hand)
	var chair := L.box(root, "fitting_chair", Vector3(-45.0, 0.45, -20.6), Vector3(0.9, 0.9, 1.1), m.velvet)
	for child in chair.get_children():
		if child is MeshInstance3D:
			child.visible = false
	var plush := Color("4a1f4f")
	Cloth.soft(chair, "chair_seat", Vector3(0.0, 0.14, 0.05), Vector3(0.78, 0.24, 0.92), plush, {"square": .8, "lumps": .02})
	Cloth.soft(chair, "chair_back", Vector3(0.0, 0.78, -0.50), Vector3(0.76, 1.10, 0.22), plush, {"square": .8, "lumps": .02}).rotation.x = -0.16
	Cloth.soft(chair, "chair_rest", Vector3(0.0, 1.40, -0.60), Vector3(0.46, 0.24, 0.20), plush, {"square": .7, "lumps": .02}).rotation.x = -0.16
	L.cylinder(chair, "chair_post", Vector3(0.0, -0.22, 0.0), 0.10, 0.50, m.iron, false, 10)
	L.cylinder(chair, "chair_foot", Vector3(0.0, -0.42, 0.0), 0.40, 0.07, m.iron, false, 14)
	for side: float in [-1.0, 1.0]:
		L.box(chair, "chair_arm", Vector3(side * 0.44, 0.38, 0.05), Vector3(0.10, 0.06, 0.66), m.brass, false)
		L.box(chair, "chair_arm_post", Vector3(side * 0.44, 0.20, 0.26), Vector3(0.05, 0.34, 0.05), m.iron, false)
	L.box(chair, "chair_step", Vector3(0.0, -0.24, 0.62), Vector3(0.56, 0.04, 0.24), m.brass, false).rotation.x = 0.3
	for i in 3:
		var rz := -23.2 + float(i) * 1.6
		L.box(root, "limb_rack", Vector3(-42.55, 1.6, rz), Vector3(0.25, 3.0, 1.2), m.iron, false)
		for j in 3:
			SmallThings.hand(root, "rack_limb", Vector3(-42.82, 0.95 + float(j) * 0.8, rz), 0.62, m.blown).rotation = Vector3(0.0, -PI * 0.5, 0.18 * (j - 1))
	L.cylinder(root, "surgery_lamp", Vector3(-47.0, 3.6, -21.6), 0.45, 0.2, m.lamp)
	L.cylinder(root, "surgery_lamp_rod", Vector3(-47.0, 4.2, -21.6), 0.04, 1.06, m.iron, false, 6)
	_omni(root, rt, Vector3(-46.0, 4.0, -20.5), CLINIC_LIGHT, 2.6, 9.0, true)
	# Recovery ward: Brannoc's bed, a screen, a bottle rack.
	L.box(root, "bed", BED + Vector3(0, 0.35, 0), Vector3(2.0, 0.7, 0.9), m.iron)
	L.box(root, "bed_linen", BED + Vector3(0, 0.74, 0), Vector3(1.9, 0.08, 0.85), m.linen, false)
	L.box(root, "bed_far", Vector3(-43.4, 0.35, -11.0), Vector3(0.9, 0.7, 2.0), m.iron)
	L.box(root, "bed_far_linen", Vector3(-43.4, 0.74, -11.0), Vector3(0.85, 0.08, 1.9), m.linen, false)
	L.box(root, "ward_screen", Vector3(-48.6, 1.0, -14.4), Vector3(1.6, 2.0, 0.05), m.canvas_teal, false)
	L.cylinder(root, "drip_stand", BED + Vector3(1.1, 1.0, 0.2), 0.03, 2.0, m.brass)
	_sphere(root, "drip_bulb", BED + Vector3(1.1, 1.9, 0.2), 0.12, m.glass)
	_omni(root, rt, Vector3(-46.0, 3.8, -13.5), Color("d6f0ff"), 1.6, 8.0, true)
	# The vault: velvet trays, the lathe, the cradle, a bale under the skylight.
	L.box(root, "lathe_bench", LATHE + Vector3(0, 0.5, 0), Vector3(1.4, 1.0, 1.4), m.iron)
	L.cylinder(root, "lathe_wheel", LATHE + Vector3(0, 1.35, 0), 0.4, 0.12, m.brass, false, 18).rotation.x = PI * 0.5
	L.cone(root, "lathe_hood", LATHE + Vector3(0, 2.2, 0), 0.6, 0.2, 0.6, m.iron, 8)
	_neon(root, rt, "lathe_glow", LATHE + Vector3(0, 1.03, 0.55), Vector3(1.2, 0.04, 0.04), m.neon_violet)
	L.box(root, "cradle_stand", CRADLE + Vector3(0, 0.5, 0), Vector3(1.0, 1.0, 0.7), m.velvet)
	var seal := Node3D.new()
	seal.name = "brannoc_seal"
	seal.position = CRADLE + Vector3(0, 1.25, 0)
	root.add_child(seal)
	var disc := L.cylinder(seal, "seal_disc", Vector3.ZERO, 0.16, 0.04, m.seal, false, 20)
	disc.rotation.x = PI * 0.5
	rt.seal_node = seal
	_omni(root, rt, CRADLE + Vector3(0, 1.8, 0), NEON_CYAN, 1.2, 4.0)
	for i in 4:
		L.box(root, "seal_tray", Vector3(-53.55, 0.9 + float(i % 2) * 0.7, -18.0 + float(i >> 1) * 1.6 + 4.0), Vector3(0.6, 0.08, 1.2), m.velvet, false)
	preload("res://scripts/cloth.gd").soft(root, "linen_bale", Vector3(-52.0, 0.35, -19.0), Vector3(1.4, 0.7, 1.4), Color("9a9484"), {"layers": 6, "square": 0.75})
	_omni(root, rt, Vector3(-52.0, 3.8, -17.0), Color("9fd8ff"), 1.4, 7.0)
	var pick := _sphere(root, "pick_glow", VAULT_OUT + Vector3.UP, 0.06, m.neon_gold)
	pick.visible = false
	rt.pick_glow = pick


static func _build_roof(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var y := ROOF_Y - 0.15
	var t := 0.3
	var x0 := CLINIC.position.x - 0.2
	var x1 := CLINIC.end.x + 0.2
	var z0 := CLINIC.position.y - 0.2
	var z1 := CLINIC.end.y + 0.2
	var h := SKY_HOLE
	# Four slabs around the skylight hole.
	L.box(root, "roof_w", Vector3((x0 + h.position.x) * 0.5, y, (z0 + z1) * 0.5), Vector3(h.position.x - x0, t, z1 - z0), m.wet_stone)
	L.box(root, "roof_e", Vector3((h.end.x + x1) * 0.5, y, (z0 + z1) * 0.5), Vector3(x1 - h.end.x, t, z1 - z0), m.wet_stone)
	L.box(root, "roof_n", Vector3(h.get_center().x, y, (z0 + h.position.y) * 0.5), Vector3(h.size.x, t, h.position.y - z0), m.wet_stone)
	L.box(root, "roof_s", Vector3(h.get_center().x, y, (h.end.y + z1) * 0.5), Vector3(h.size.x, t, z1 - h.end.y), m.wet_stone)
	# Parapet, open where the stair lands.
	var py := ROOF_Y + 0.3
	L.box(root, "parapet_n", Vector3((x0 + x1) * 0.5, py, z0 + 0.1), Vector3(x1 - x0, 0.6, 0.2), m.dark)
	L.box(root, "parapet_w", Vector3(x0 + 0.1, py, (z0 + z1) * 0.5), Vector3(0.2, 0.6, z1 - z0), m.dark)
	L.box(root, "parapet_e", Vector3(x1 - 0.1, py, (z0 + z1) * 0.5), Vector3(0.2, 0.6, z1 - z0), m.dark)
	L.box(root, "parapet_s", Vector3((x0 + -41.3) * 0.5, py, z1 - 0.1), Vector3(-41.3 - x0, 0.6, 0.2), m.dark)
	L.box(root, "parapet_se", Vector3((-38.7 + x1) * 0.5, py, z1 - 0.1), Vector3(x1 - -38.7, 0.6, 0.2), m.dark)
	# The skylight: glazed frame, a sliding shutter, the padlock and motor.
	for side in [-1.0, 1.0]:
		L.box(root, "sky_curb", Vector3(h.get_center().x + side * 1.08, ROOF_Y + 0.12, h.get_center().y), Vector3(0.16, 0.24, 2.3), m.iron, false)
	_slider(root, rt, "sky", Vector3(h.get_center().x, ROOF_Y + 0.08, h.get_center().y), Vector3(2.1, 0.16, 2.1), Vector3(0, 0, -2.2), m.iron)
	L.box(root, "sky_track", Vector3(h.get_center().x, ROOF_Y + 0.02, h.position.y - 1.1), Vector3(2.2, 0.04, 2.2), m.dark, false)
	_neon(root, rt, "sky_glow", Vector3(h.get_center().x, ROOF_Y + 0.25, h.end.y + 0.12), Vector3(2.0, 0.04, 0.04), m.neon_violet)
	Locks.padlock(root, "padlock", SKY_USE + Vector3(-0.4, 0.25, 0), 0.0, m, 0.09)
	_junction(root, rt, m, "motor", SKY_MOTOR, Vector3.RIGHT)
	# Exterior stair from the Drain Yard.
	L.staircase(root, "roof_stair", STAIR_FOOT, STAIR_TOP, 2.0, m.iron, m.dark)
	# Roof clutter: a water tank, a chimney, cables to the street.
	L.cylinder(root, "water_tank", Vector3(-43.5, ROOF_Y + 1.0, -13.0), 1.0, 2.0, m.copper, true, 14)
	L.box(root, "chimney", Vector3(-48.0, ROOF_Y + 0.9, -12.0), Vector3(0.9, 1.8, 0.9), m.brick)
	_label(root, Vector3(-48.0, ROOF_Y + 1.2, -11.53), 0.0, "VEY", NEON_GOLD, 72)


# =============================================================================
# The Needle passage (the secret) and the confessional
# =============================================================================

static func _build_passage(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var ph := 3.0
	# Outer west skin, north cap, south cap, inner wall south of the clinic.
	L.box(root, "needle_outer", Vector3(-55.9, ph * 0.5, -9.0), Vector3(0.2, ph, 30.4), m.brick)
	L.box(root, "needle_cap_n", Vector3(-55.0, ph * 0.5, -24.1), Vector3(2.0, ph, 0.2), m.brick)
	L.box(root, "needle_cap_s", Vector3(-55.0, ph * 0.5, 6.1), Vector3(2.0, ph, 0.2), m.brick)
	_wall_z(root, m.brick, -54.0, -10.0, 6.0, [[3.5, 5.1]], ph, 2.5)
	L.box(root, "needle_roof", Vector3(-55.0, ph + 0.15, -9.0), Vector3(2.2, 0.3, 30.4), m.dark)
	L.box(root, "needle_floor", Vector3(-55.0, 0.01, -9.0), Vector3(1.6, 0.02, 30.0), m.wet_stone, false)
	# Weak violet glow along the passage floor.
	for i in 6:
		_neon(root, rt, "needle_glow", Vector3(-55.75, 0.1, -21.0 + float(i) * 5.0), Vector3(0.04, 0.04, 1.2), m.neon_violet)
	_omni(root, rt, Vector3(-55.0, 2.4, -14.0), NEON_VIOLET, 0.8, 6.0, true)
	_omni(root, rt, Vector3(-55.0, 2.4, 0.0), NEON_VIOLET, 0.8, 6.0, true)
	# The drawer of names.
	L.box(root, "drawer_cabinet", DRAWER + Vector3(0, 0.6, 0), Vector3(0.6, 1.2, 1.4), m.timber)
	L.box(root, "drawer_face", DRAWER + Vector3(0.31, 0.8, 0), Vector3(0.02, 0.25, 1.2), m.brass, false)
	L.box(root, "drawer_lamp", DRAWER + Vector3(0, 1.25, 0), Vector3(0.32, 0.10, 0.32), m.lamp, false)
	_omni(root, rt, DRAWER + Vector3(0.32, 1.52, 0), NEON_GOLD, 0.9, 3.4)
	# The confessional: walls, curtain, mirror door.
	_wall_x(root, m.timber, 6.0, -54.0, -51.4, [], ph)
	_wall_x(root, m.timber, 2.6, -54.0, -51.4, [], ph)
	L.box(root, "booth_roof", Vector3(-52.7, ph + 0.1, 4.3), Vector3(2.8, 0.2, 3.8), m.dark, false)
	L.box(root, "booth_curtain", Vector3(-51.4, 2.6, 5.4), Vector3(0.05, 0.8, 1.2), m.velvet, false)
	_door(root, rt, "mirror", Vector3(-54.0, 0.0, 3.5), 1.6, "z", 1.4, m.glass, m.brass)
	L.box(root, "mirror_frame", Vector3(-53.83, 2.65, 4.3), Vector3(0.1, 0.12, 1.8), m.brass, false)
	_neon(root, rt, "booth_halo", Vector3(-51.35, 3.2, 4.3), Vector3(0.05, 0.05, 2.8), m.neon_gold)
	_label(root, Vector3(-51.25, 3.55, 4.3), PI * 0.5, "CONFESSIONS  •  HALF A CROWN", NEON_GOLD, 40)
	var chalk := _label(root, Vector3(-53.6, 1.4, 1.4), PI * 0.5, "knock like family", Color("e8e3d2"), 36)
	chalk.set_meta(&"hand", "hand")
	_omni(root, rt, Vector3(-52.6, 2.6, 4.3), NEON_GOLD, 0.9, 4.0)


# =============================================================================
# The Seal Market, Lamp Square, the Drain Yard
# =============================================================================

static func _build_market(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Kett's stall.
	_stall(root, rt, m, KETT, m.canvas_gold, m.neon_gold, "KETT  •  CHITS  •  PAPERS  •  FAVOURS", NEON_GOLD)
	# The board of seals: a timber wall of glass discs.
	L.box(root, "seal_board", BOARD + Vector3(0, 1.6, 0.3), Vector3(4.0, 3.2, 0.25), m.timber)
	for i in 24:
		var col := i % 8
		var row := i >> 3
		var disc := L.cylinder(root, "board_seal", BOARD + Vector3(-1.6 + float(col) * 0.45, 1.2 + float(row) * 0.6, 0.12), 0.11, 0.03, m.seal if row < 2 else m.dead, false, 12)
		disc.rotation.x = PI * 0.5
	L.box(root, "dead_tape", BOARD + Vector3(0, 0.9, 0.15), Vector3(3.8, 0.08, 0.02), m.dead, false)
	_neon(root, rt, "board_header", BOARD + Vector3(0, 3.3, 0.12), Vector3(3.6, 0.08, 0.05), m.neon_cyan)
	_label(root, BOARD + Vector3(0, 3.0, 0.1), PI, "SEALS  •  NAMES  •  FACES", NEON_CYAN, 64)
	_omni(root, rt, BOARD + Vector3(0, 3.2, -1.4), NEON_CYAN, 1.6, 7.0)
	# Wenna's lamp-oil stall, only if she came home on the open road.
	if bool(rt.open_road):
		_stall(root, rt, m, WENNA, m.canvas_teal, m.neon_cyan, "CROFT  •  LAMP OIL  •  FROM THE FARMS", WENNA_COL)
		for i in 5:
			L.cylinder(root, "oil_jar", WENNA + Vector3(-0.8 + float(i) * 0.4, 1.25, -1.0), 0.12, 0.3, m.glass, false, 10)
	else:
		_stall(root, rt, m, WENNA, m.canvas_teal, m.neon_violet, "EYES  •  RE-SILVERED WHILE YOU WAIT", NEON_VIOLET)
	# More stalls and crates fill the market without closing it.
	_stall(root, rt, m, Vector3(-46.0, 0.0, 14.6), m.canvas_pink, m.neon_pink, "FINGERS BY THE KNUCKLE", NEON_PINK)
	_stall(root, rt, m, Vector3(-25.0, 0.0, 14.6), m.canvas_pink, m.neon_pink, "VOICES  •  BOTTLED", NEON_PINK)
	for spot: Vector3 in [Vector3(-48.6, 0, 9.0), Vector3(-34.6, 0, 6.8), Vector3(-27.0, 0, 9.8)]:
		L.box(root, "crate", spot + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), m.timber)
	# Strings of lamps across the market, rain puddles everywhere.
	for i in 7:
		var x := -50.0 + float(i) * 4.4
		_sphere(root, "string_lamp", Vector3(x, 4.2 + 0.25 * sin(float(i)), 4.0), 0.12, m.neon_gold if i % 2 == 0 else m.neon_pink)
	L.box(root, "lamp_string", Vector3(-37.0, 4.25, 4.0), Vector3(28.0, 0.02, 0.02), m.iron, false)
	_omni(root, rt, Vector3(-44.0, 3.6, 4.0), NEON_GOLD, 1.8, 10.0)
	_omni(root, rt, Vector3(-30.0, 3.6, 4.0), NEON_PINK, 1.8, 10.0)
	for spec: Array in [[Vector3(-42.0, 0.012, 3.0), Vector3(3.0, 0.01, 1.6)], [Vector3(-33.0, 0.012, 12.5), Vector3(2.2, 0.01, 1.4)],
			[Vector3(-28.0, 0.012, -6.0), Vector3(3.4, 0.01, 2.0)], [Vector3(-46.0, 0.012, -6.5), Vector3(2.6, 0.01, 1.6)]]:
		L.box(root, "puddle", spec[0], spec[1], m.puddle, false)


static func _stall(root: Node3D, rt: Dictionary, m: Dictionary, at: Vector3, canvas: Material, neon: Material, text: String, color: Color) -> void:
	# A counter you talk across from the south, an awning, a neon edge.
	L.box(root, "stall_counter", at + Vector3(0, 0.55, -0.8), Vector3(2.4, 1.1, 0.6), m.timber)
	for side in [-1.0, 1.0]:
		L.cylinder(root, "stall_post", at + Vector3(side * 1.25, 1.4, -1.0), 0.06, 2.8, m.iron)
		L.cylinder(root, "stall_post", at + Vector3(side * 1.25, 1.4, 0.8), 0.06, 2.8, m.iron)
	var awning := L.box(root, "stall_awning", at + Vector3(0, 2.85, -0.2), Vector3(2.8, 0.06, 2.4), canvas, false)
	awning.rotation.x = -0.18
	_neon(root, rt, "stall_edge", at + Vector3(0, 2.62, -1.42), Vector3(2.8, 0.05, 0.05), neon)
	var sign := _label(root, at + Vector3(0, 2.30, -1.14), PI, text, color, 40)
	var width := ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, sign.font_size).x
	sign.pixel_size = minf(sign.pixel_size, 2.48 / width)
	Signs.board(sign, PI, m, {"hand": "plain", "mat": m.iron, "glow": true, "chain": 0.39})


static func _build_square(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	# Lamp Square: a dry fountain of glass hands, two gas lamps, a kiosk.
	L.cylinder(root, "fountain_basin", Vector3(-29.0, 0.35, -18.0), 1.8, 0.7, m.wet_stone, true, 18)
	L.cylinder(root, "fountain_water", Vector3(-29.0, 0.66, -18.0), 1.6, 0.04, m.puddle, false, 18)
	L.cylinder(root, "fountain_shaft", Vector3(-29.0, 1.5, -18.0), 0.25, 2.0, m.stone, true)
	for i in 5:
		var a := float(i) * TAU / 5.0
		SmallThings.hand(root, "fountain_hand", Vector3(-29.0 + cos(a) * 0.35, 2.66, -18.0 + sin(a) * 0.35), 0.44, m.blown).rotation = Vector3(-0.35, PI * 0.5 - a, 0.0)
	for spot: Vector3 in [Vector3(-33.0, 0, -6.0), Vector3(-23.0, 0, -22.0), Vector3(-23.0, 0, 6.0)]:
		L.cylinder(root, "gas_lamp_post", spot + Vector3(0, 1.8, 0), 0.08, 3.6, m.iron, true)
		_sphere(root, "gas_lamp", spot + Vector3(0, 3.7, 0), 0.2, m.lamp)
	_omni(root, rt, Vector3(-33.0, 3.6, -6.0), Color("ffd9a0"), 1.6, 9.0)
	_omni(root, rt, Vector3(-23.0, 3.6, -22.0), Color("ffd9a0"), 1.6, 9.0)
	L.box(root, "news_kiosk", Vector3(-22.0, 1.2, -13.0), Vector3(1.6, 2.4, 1.6), m.timber)
	_neon(root, rt, "kiosk_tube", Vector3(-22.0, 2.5, -13.85), Vector3(1.6, 0.06, 0.05), m.neon_violet)
	_label(root, Vector3(-22.0, 2.0, -13.84), PI, "NO WALL NEWS TODAY", NEON_VIOLET, 36)
	# Wire Alley sign at its mouth, Drain Yard bins.
	_label(root, Vector3(-37.4, 2.6, -25.0), PI * 0.5, "WIRE ALLEY", Color("bfc6d0"), 40)
	for spot: Vector3 in [Vector3(-44.0, 0, -4.2), Vector3(-45.2, 0, -4.2)]:
		L.cylinder(root, "bin", spot + Vector3(0, 0.5, 0), 0.4, 1.0, m.iron, true, 10)
	_omni(root, rt, Vector3(-48.0, 3.0, -6.0), Color("9fd8ff"), 0.9, 7.0)


# =============================================================================
# Warden lenses
# =============================================================================

static func _build_lenses(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	_lens(root, m, rt, Vector3(-52.6, 0.0, -4.2), 4.2, BACK_OUT, 0.55, 0.5, 12.0, 0.32)
	_lens(root, m, rt, Vector3(-39.0, ROOF_Y, -23.0), 1.6, Vector3(-52.0, ROOF_Y, -18.0), 0.45, 0.42, 18.0, 0.26)
	if bool(rt.open_road):
		_lens(root, m, rt, Vector3(-31.0, 0.0, -11.0), 7.0, Vector3(-46.0, ROOF_Y, -17.0), 0.4, 0.36, 22.0, 0.24)


static func _lens(root: Node3D, m: Dictionary, rt: Dictionary, foot: Vector3, height: float, aim: Vector3, sweep: float, speed: float, reach: float, half: float) -> void:
	var i := (rt.lenses as Array).size()
	var eye := foot + Vector3.UP * height
	L.cylinder(root, "lens_pole_%d" % i, foot + Vector3.UP * ((height - 0.25) * 0.5), 0.09, height - 0.25, m.iron, true)
	var pivot := Node3D.new()
	pivot.name = "lens_%d" % i
	pivot.position = eye
	root.add_child(pivot)
	L.box(pivot, "lens_head", Vector3(0, 0, 0.05), Vector3(0.36, 0.3, 0.5), m.lens_head, false)
	var eye_ball := L.cylinder(pivot, "lens_eye", Vector3(0, 0, 0.32), 0.12, 0.05, m.lens_eye, false, 14)
	eye_ball.rotation.x = PI * 0.5
	var pitch := atan2(height - 0.6, reach * 0.65)
	var tilt := Node3D.new()
	tilt.rotation.x = pitch
	pivot.add_child(tilt)
	var beam := L.cone(tilt, "lens_beam", Vector3(0, 0, reach * 0.5), 0.06, reach * tan(half), reach, m.lens_beam, 14)
	beam.rotation.x = PI * 0.5
	var beam_mesh := beam.get_child(0) as MeshInstance3D
	beam_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var yaw := atan2(aim.x - eye.x, aim.z - eye.z)
	pivot.rotation.y = yaw
	var jpos := foot + Vector3(0.2, 1.3, 0.0)
	if foot.y > 1.0:
		jpos = foot + Vector3(0.0, 0.35, 0.35)
	L.box(root, "lens_junction_%d" % i, jpos, Vector3(0.3, 0.45, 0.3), m.junction)
	(rt.junctions as Dictionary)["lens_%d" % i] = jpos
	(rt.lenses as Array).append({
		"eye": eye, "yaw": yaw, "sweep": sweep, "speed": speed, "offset": float(i) * 1.3,
		"range": reach, "half": half, "loop": 0.0, "pivot": pivot, "beam": tilt, "beam_mesh": beam_mesh,
	})


# =============================================================================
# People
# =============================================================================

static func _build_people(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	rt.clerk = _figure(root, "imre", CLERK_POS, PI * 0.5, m.coat_pink, m.skin)
	rt.vey = _figure(root, "vey", VEY_BENCH, PI, m.coat_white, m.skin, m.glass_hand)
	# The same seated courier and glass hand the player can see on the wall.
	var cast := preload("res://scripts/cast.gd")
	var brannoc := Node3D.new()
	brannoc.name = "brannoc"
	brannoc.position = BED + Vector3(0, 0.02, 0.56)
	root.add_child(brannoc)
	cast.paint(brannoc, "courier", 1.56)
	_figure(root, "kett", KETT, PI, m.coat_brown, m.skin)
	if bool(rt.open_road):
		rt.wenna = _figure(root, "wenna", WENNA, PI, m.coat_green, m.skin)
	else:
		_figure(root, "eye_seller", WENNA, PI, m.coat_grey, m.skin, m.glass_hand)
	# A few patients waiting in the bright room, a smoker in the yard.
	cast.swap(_figure(root, "patient", Vector3(-39.85, 0, -22.6), -PI * 0.5, m.coat_grey, m.skin), "patient_a", 1.8)
	cast.swap(_figure(root, "patient", Vector3(-39.85, 0, -19.8), -PI * 0.5, m.coat_brown, m.skin, m.glass_hand), "patient_b", 1.76)
	_figure(root, "yard_smoker", Vector3(-42.0, 0.0, -3.8), PI, m.coat_grey, m.skin)
