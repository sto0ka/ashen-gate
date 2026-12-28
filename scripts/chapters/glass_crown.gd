extends RefCounted

## CHAPTER IX — THE GLASS PARISH: the north finale district.
##
## Footprint: x -31..31, z -55..-30, on the parent's continuous ground at y 0.
## The ground stays open on every side; the south approach on x 0 is clear.
##
## The Glass Parish is a cathedral that is also a bank. It leases identities to
## the people of the rain-city: a name to sign with, a face the wards will read,
## a seal the rail gates accept. Every lease is written into the Glass Crown in
## its sanctum, and a missed rent means a recall: the name goes back into the
## glass and the city stops remembering its wearer.
##
##   * The Plaza: wet flagstones z -38..-30, starved street lamps, the KERB
##     BREAKER (x 9, z -33.5) where the Parish's halo meets the street mains.
##   * The Plinth: x -16..16, z -52..-38, top at y 3. Grand ramp south
##     (x -4.5..4.5, z -31..-38), side ramps west and east (x ±16..±21,
##     z -31..-41) onto landings at z -45..-41.
##   * The Nave (the counting house): x -10..10, z -50..-40, floor y 3, walls
##     to y 12, glass roof. South door x -3..3; side doors z -45.5..-43. The
##     teller counter is east, the Roll of Leases west. Two sentry beams sweep
##     the band z -46.5..-42.3 in front of the sanctum.
##   * The Sanctum: x -4.5..4.5, z -50..-46.2, behind a neon WARD curtain. The
##     Crown floats in a reliquary with two locks: an identity seal and a
##     transit seal. Two lecterns flank it.
##   * The spire rises above the sanctum to y ~30, crowned in glass.
##
## THE HEIST (never locks the player out; early visits welcome):
##   1. Arrive; optionally speak to the teller and read the Roll of Leases.
##   2. Splice the three HALO FEEDS (west and east on the plinth, north on the
##      ground behind it) by hand or with the ranged splice tool. Persistent.
##   3. Throw the kerb breaker: the Parish's halo dumps into the street lamps.
##      BLACKOUT for BLACKOUT_TIME seconds: the ward drops, the sentries go
##      dark. When the power returns, anyone in the sanctum is shown out (no
##      failure; throw the breaker again). The blackout is temporary state.
##   4. In blackout, open the reliquary with st.clinic_done (identity seal) and
##      st.rail_done (transit seal). st.clinic_choice "copy"|"lend" colours it.
##   5. Choose, irreversibly, what the Crown's identities become:
##        REMEMBER  every name written back to its bearer, outright and public.
##        FORGIVE   the Crown broken: no debts, and no record of anyone.
##        HOLD      take the Crown: every debt is now owed to you.
##      Sets st.crown_done = true and st.crown_choice. After the finale the
##      sanctum is free: the ward and sentries are gone for good.
##   Caught in a sentry beam outside a blackout: shown out to the plaza and
##   remembered (st.crown_caught).
##
## Respects ch5_orchard.heart_choice (a mute Caelen: Ilse speaks), the Hesk
## record (named only if public) and ch8_reach.station_choice open|private.
##
## Contract: build(game, root, st), step(game, st, delta, phase),
## interact(game, use) -> String, guide(st) -> {text, target} (text <= 42),
## splice(game, point) -> bool. State is JSON-safe and read with defaults;
## runtime refs live in root metadata. The parent handles the return south.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")

const CHAPTER := "ch9_glass"
const META_KEY := &"glass_crown"

const X_MIN := -31.0
const X_MAX := 31.0
const Z_MIN := -55.0
const Z_MAX := -30.0

const PLINTH := Rect2(-16.0, -52.0, 32.0, 14.0)
const TOP := 3.0
const NAVE := Rect2(-10.0, -50.0, 20.0, 10.0)
const NAVE_H := 9.0
const SANCTUM := Rect2(-4.5, -50.0, 9.0, 3.8)
const WARD_Z := -46.2
const BEAM_Z0 := -46.5
const BEAM_Z1 := -42.3

const CROWN := Vector3(0.0, TOP, -49.0)
const RELIQ_USE := Vector3(0.0, TOP, -47.2)
const HOLD_USE := Vector3(0.0, TOP, -47.9)
const REMEMBER_USE := Vector3(-2.8, TOP, -47.6)
const FORGIVE_USE := Vector3(2.8, TOP, -47.6)
const TELLER := Vector3(6.8, TOP, -43.0)
const TELLER_USE := Vector3(6.8, TOP, -41.0)
const ROLL_USE := Vector3(-8.4, TOP, -41.6)
const BREAKER := Vector3(9.0, 0.0, -33.5)
const BREAKER_USE := Vector3(9.0, 0.0, -32.5)
const EJECT := Vector3(0.0, 0.0, -32.0)
const ENTRY := Vector3(0.0, 0.0, -30.6)

const JUNCTIONS := {
	"west": {"at": Vector3(-14.5, TOP + 0.8, -48.0), "use": Vector3(-13.4, TOP, -48.0), "label": "WEST FEED"},
	"east": {"at": Vector3(14.5, TOP + 0.8, -48.0), "use": Vector3(13.4, TOP, -48.0), "label": "EAST FEED"},
	"north": {"at": Vector3(0.0, 0.8, -52.35), "use": Vector3(0.0, 0.0, -53.5), "label": "NORTH FEED"},
}
const JUNCTION_ORDER := ["west", "east", "north"]

const REACH := 1.3
const SPLICE_RANGE := 30.0
const SPLICE_SNAP := 1.5
const BLACKOUT_TIME := 42.0
const BEAM_SWING := 8.6
const BEAM_SPEED := 0.8
const BEAM_HALF := 1.2
const SEEN_LIMIT := 0.25

const NEON_PINK := Color("ff3fa4")
const NEON_CYAN := Color("3ff2ff")
const NEON_GOLD := Color("ffcf6b")
const NEON_RED := Color("ff4a3d")
const GLASS_COL := Color("9fe8ff")
const STREET_COL := Color("ffb46a")
const TELLER_COL := Color("bfefff")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")
const WHITE := Color("f4fbff")

const CHOICES := ["remember", "forgive", "hold"]

const TELLER_LINES := [
	"Welcome to the Parish. A name for the week? A face for the wards? We hold everything, and we hold it gently.",
	"Rent is due at the bell. A missed bell is a recall. Recalled names come home to the Crown. The city forgets the rest.",
	"The sanctum? Only the Crown goes past the ward, citizen. And the Crown does not go anywhere.",
	"Our halo is fed from the street mains. The street does not need light. The ledger does.",
]


# =============================================================================
# Public contract
# =============================================================================

static func default_state() -> Dictionary:
	return {
		"crown_seen": false,
		"crown_teller": 0,
		"crown_roll": false,
		"crown_splices": [],
		"crown_blackout": 0.0,
		"crown_blackouts": 0,
		"crown_locks_seen": false,
		"crown_open": false,
		"crown_caught": 0,
		"crown_done": false,
		"crown_choice": "",
	}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_defaults(st)
	# A save inside the sanctum must retain the remaining time to choose.
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()
	var holder := Node3D.new()
	holder.name = "GlassParish"
	root.add_child(holder)
	var rt := {
		"holder": holder,
		"time": 0.0,
		"phase": "live",
		"said": [],
		"neon": [],
		"lamps": [],
		"street": [],
		"parish_lights": [],
		"beams": [],
		"seen": 0.0,
		"breaker_cool": 0.0,
		"junction_nodes": {},
		"feed_strips": {},
		"mats": _make_mats(game),
	}
	root.set_meta(META_KEY, rt)
	var m: Dictionary = rt.mats
	_build_plaza(holder, m, rt)
	_build_plinth(holder, m, rt)
	_build_nave(holder, m, rt)
	_build_sanctum(holder, m, rt)
	_build_spire(holder, m, rt)
	_build_feeds(holder, m, rt)
	_sync(st, rt)
	_animate(st, rt, 0.0)


static func step(game, st: Dictionary, delta: float, phase: String = "live") -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return
	if _ui_paused(game):
		return
	_defaults(st)
	var dt := clampf(delta, 0.0, 0.1)
	rt.time = float(rt.time) + dt
	rt.phase = phase
	rt.breaker_cool = maxf(0.0, float(rt.breaker_cool) - dt)
	var p := _player_pos(game)
	if not bool(st.crown_seen) and _inside(p):
		_arrive(game, st, rt)
	if bool(st.crown_done):
		st.crown_blackout = 0.0
	elif float(st.crown_blackout) > 0.0:
		st.crown_blackout = maxf(0.0, float(st.crown_blackout) - dt)
		if float(st.crown_blackout) <= 0.0:
			_power_returns(game, st, rt)
	_step_sentries(game, st, rt, dt)
	_animate(st, rt, dt)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player) or str(game.chapter_id) != CHAPTER:
		return ""
	var st: Dictionary = game._state()
	_defaults(st)
	var p := _player_pos(game)
	for id: String in JUNCTION_ORDER:
		if _near(p, JUNCTIONS[id].use, REACH):
			return _junction_prompt(game, st, rt, id, use)
	if _near(p, BREAKER_USE, REACH):
		return _breaker_prompt(game, st, rt, use)
	if _near(p, TELLER_USE, REACH):
		if use:
			_talk_teller(game, st, rt)
		return "[ E ] SPEAK TO THE GLASS TELLER"
	if _near(p, ROLL_USE, REACH):
		if use:
			_read_roll(game, st)
		return "[ E ] READ THE ROLL OF LEASES"
	if bool(st.crown_open) and not bool(st.crown_done) and not _choice_armed(game, st, rt):
		if _near(p, REMEMBER_USE, REACH) or _near(p, FORGIVE_USE, REACH) or _near(p, HOLD_USE, REACH) \
				or _near(p, RELIQ_USE, REACH):
			return "THE SEALS ARE SET  •  STEP TO A LECTERN OR THE CROWN TO CHOOSE"
	elif bool(st.crown_open) or bool(st.crown_done):
		if _near(p, REMEMBER_USE, REACH):
			return _choice_prompt(game, st, rt, "remember", use)
		if _near(p, FORGIVE_USE, REACH):
			return _choice_prompt(game, st, rt, "forgive", use)
		if _near(p, HOLD_USE, REACH):
			return _choice_prompt(game, st, rt, "hold", use)
	elif _near(p, RELIQ_USE, REACH):
		return _reliquary_prompt(game, st, rt, use)
	return ""


static func guide(st: Dictionary) -> Dictionary:
	var spliced := _splices(st).size()
	var blackout := float(st.get("crown_blackout", 0.0))
	var secs := int(ceil(blackout))
	if bool(st.get("crown_done", false)):
		return {"text": "THE CROWN IS SETTLED  •  LEAVE THE HOUSE", "target": ENTRY}
	if not bool(st.get("crown_seen", false)):
		return {"text": "CLIMB TO THE HOUSE OF ACCOUNTS", "target": Vector3(0, TOP, -39.0)}
	# The teller is optional: suggest it only before any feed work, and never
	# let it hold the guide back once the player has started splicing.
	if int(st.get("crown_teller", 0)) <= 0 and spliced == 0 and blackout <= 0.0:
		return {"text": "ASK THE TELLER  •  OR SPLICE THE FEEDS", "target": TELLER_USE}
	if blackout > 0.0:
		if bool(st.get("crown_open", false)):
			return {"text": "CHOOSE THE CROWN'S DEBTS  •  %ds" % secs, "target": HOLD_USE}
		if _seals_ready(st):
			return {"text": "OPEN THE RELIQUARY  •  %ds" % secs, "target": RELIQ_USE}
		return {"text": "BLACKOUT  •  %ds  •  SEALS MISSING" % secs, "target": RELIQ_USE}
	if spliced < JUNCTION_ORDER.size():
		var nxt := "west"
		for id: String in JUNCTION_ORDER:
			if not _splices(st).has(id):
				nxt = id
				break
		return {"text": "SPLICE THE HALO FEEDS  •  %d/3" % spliced, "target": JUNCTIONS[nxt].use}
	var id_ok := bool(st.get("clinic_done", false))
	var rail_ok := bool(st.get("rail_done", false))
	if not id_ok and not rail_ok:
		return {"text": "NEEDS IDENTITY AND TRANSIT SEALS", "target": ENTRY}
	if not id_ok:
		return {"text": "THE RELIQUARY NEEDS THE IDENTITY SEAL", "target": ENTRY}
	if not rail_ok:
		return {"text": "THE RELIQUARY NEEDS THE TRANSIT SEAL", "target": ENTRY}
	return {"text": "THROW THE KERB BREAKER  •  BLACKOUT", "target": BREAKER_USE}


## Ranged splice: the parent's tool hits a solid world surface; if it lands on
## a halo feed junction (or the kerb breaker) within range, it splices it.
static func splice(game, point: Vector3) -> bool:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return false
	if not is_instance_valid(game.player):
		return false
	var st: Dictionary = game._state()
	_defaults(st)
	if bool(st.crown_done):
		return false
	var p := _player_pos(game)
	if p.distance_to(point) > SPLICE_RANGE:
		return false
	for id: String in JUNCTION_ORDER:
		var at: Vector3 = JUNCTIONS[id].at
		if point.distance_to(at) <= SPLICE_SNAP:
			if _splices(st).has(id):
				return false
			_do_splice(game, st, rt, id, true)
			return true
	if point.distance_to(BREAKER + Vector3.UP * 0.9) <= SPLICE_SNAP:
		return _throw_breaker(game, st, rt)
	return false


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


static func blackout_active(st: Dictionary) -> bool:
	return float(st.get("crown_blackout", 0.0)) > 0.0 and not bool(st.get("crown_done", false))


static func ward_up(st: Dictionary) -> bool:
	return not bool(st.get("crown_done", false)) and not blackout_active(st)


## Floor positions of the two sentry beams (for tests and debugging).
static func beam_feet(rt: Dictionary) -> Array:
	var t := float(rt.get("time", 0.0))
	return [
		Vector3(BEAM_SWING * sin(t * BEAM_SPEED), TOP, -45.3),
		Vector3(BEAM_SWING * sin(t * BEAM_SPEED + PI), TOP, -43.5),
	]


# =============================================================================
# State helpers
# =============================================================================

static func _defaults(st: Dictionary) -> void:
	var d := default_state()
	for k: String in d:
		if not st.has(k):
			st[k] = d[k] if not (d[k] is Array) else []
	if not (st.crown_splices is Array):
		st.crown_splices = []
	var clean: Array = []
	for s in st.crown_splices:
		if JUNCTION_ORDER.has(str(s)) and not clean.has(str(s)):
			clean.append(str(s))
	st.crown_splices = clean
	if not CHOICES.has(str(st.crown_choice)):
		st.crown_choice = ""
	st.crown_teller = int(st.crown_teller)
	st.crown_caught = int(st.crown_caught)
	st.crown_blackouts = int(st.crown_blackouts)
	st.crown_blackout = clampf(float(st.crown_blackout), 0.0, BLACKOUT_TIME)


static func _splices(st: Dictionary) -> Array:
	var s: Variant = st.get("crown_splices", [])
	return s if s is Array else []


static func _seals_ready(st: Dictionary) -> bool:
	return bool(st.get("clinic_done", false)) and bool(st.get("rail_done", false))


static func _clinic(st: Dictionary) -> String:
	var c := str(st.get("clinic_choice", ""))
	return c if c in ["copy", "lend"] else ""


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
	return p.x > X_MIN and p.x < X_MAX and p.z > Z_MIN and p.z < Z_MAX - 0.4 and p.y > -2.0


static func _in_sanctum(p: Vector3) -> bool:
	return SANCTUM.has_point(Vector2(p.x, p.z)) and p.y > TOP - 0.6 and p.y < TOP + 6.0


static func _in_beam_band(p: Vector3) -> bool:
	return p.x > NAVE.position.x and p.x < NAVE.end.x and p.z > BEAM_Z0 and p.z < BEAM_Z1 \
		and p.y > TOP - 0.6 and p.y < TOP + 4.0


static func _near(p: Vector3, at: Vector3, r: float) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.2


static func _level(game, id: String) -> Dictionary:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get(id) is Dictionary:
		return (states as Dictionary)[id]
	return {}


static func _heart(game) -> String:
	return str(_level(game, "ch5_orchard").get("heart_choice", ""))


static func _station(game) -> String:
	var s := str(_level(game, "ch8_reach").get("station_choice", ""))
	return s if s in ["open", "private"] else ""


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


static func _banner(game, text: String, color: Color) -> void:
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("show_style_banner"):
		(n as Object).call("show_style_banner", text, color)


static func _shake(game, amount: float) -> void:
	var settings: Variant = game.get("settings")
	var scale := 1.0
	if settings is Dictionary and bool((settings as Dictionary).get("reduced_motion", false)):
		scale = 0.4
	game.camera_shake = maxf(float(game.camera_shake), amount * scale)


static func _place_player(game, at: Vector3) -> void:
	var pl: Variant = game.get("player")
	if pl is CharacterBody3D and is_instance_valid(pl):
		(pl as CharacterBody3D).global_position = at + Vector3.UP * 0.1
		(pl as CharacterBody3D).velocity = Vector3.ZERO
		# A beam can catch a player mid-fall: clear the fall speed and any
		# carried body so the plaza landing is harmless.
		var held: Variant = game.get("held_body")
		if is_instance_valid(held) and held is RigidBody3D:
			(held as RigidBody3D).gravity_scale = 1.0
		game.set("held_body", null)
		if game.has_method("_reset_arrival_motion"):
			game.call("_reset_arrival_motion")


# =============================================================================
# Story beats and interactions
# =============================================================================

static func _arrive(game, st: Dictionary, rt: Dictionary) -> void:
	st.crown_seen = true
	game._story_event("crown_arrival", "THE HOUSE OF ACCOUNTS",
		"North of the rail, the rain turns pink. The House of Accounts stands on a stone plinth above the street like a lantern someone forgot to put down: a cathedral with teller windows, a nave lit by neon saints, a spire of glass that hums. Its sign promises NAMES LEASED, FACES HELD. The street lamps around it are starved to a glow. All the light in the district goes up the steps.",
		"THE HOUSE OF ACCOUNTS")
	_caelen(game, rt, "They sell names in there. Rent them. And the whole street goes dark to keep the sign lit.",
		"He's staring at the sign. He wants to know what a name costs here. ...So do I.")


static func _talk_teller(game, st: Dictionary, rt: Dictionary) -> void:
	var i := int(st.crown_teller)
	st.crown_teller = i + 1
	game._sound_at("vo_chime_echo", TELLER, 1.0)
	_say(game, rt, "GLASS TELLER", TELLER_LINES[i % TELLER_LINES.size()], 4.6, TELLER_COL)
	var body := "The teller is a figure of blown glass with a lamp where its heart should be. It explained the Parish without being asked: every name in the district that is not born is leased here. A face the wards will read, a seal the rail gates will take, a signature the clinic will honour. Rent is due at every bell. Miss one and the lease is recalled into the Glass Crown in the sanctum, and the city simply stops remembering you."
	var station := _station(game)
	if station == "open":
		body += " It mentioned, proudly, a rush of new custom: families who walked in from the Reach on some open band, all needing names at once."
	elif station == "private":
		body += " It complained that some arrivals from the Reach never come to the counter. They knock on each other's doors instead, and the Parish cannot rent to a knock."
	body += " The ward behind the counter is fed from the street mains. The street goes dark so that the ledger never does."
	game._story_event("crown_teller", "WHAT THE PARISH LEASES", body, "THE TELLER  •  JOURNAL")


static func _read_roll(game, st: Dictionary) -> void:
	st.crown_roll = true
	game._sound("page", 1.0, -17.0)
	var body := "The Roll of Leases runs floor to vault in neon script. Most lines are numbers. Some are names with a weekly price: a dock porter's face, two shillings. A dead grandmother's name, leased to a girl who needed a guardian on paper, four. A transit seal, eleven, recalled."
	var station := _station(game)
	if station == "open":
		body += " Near the bottom, new and bright: CROFT, W. and five more under the same entry. They leased their names the week the open band brought them in."
	elif station == "private":
		body += " There is nobody from the Reach on it. The families who came home under the knock never signed."
	if _hesk(game) == Hesk.PUBLIC:
		body += " HESK, P. is on it, leased in public under a family name everyone knows."
	body += " At the very top, in red, the word RECALLED, and under it a list that keeps scrolling."
	game._story_event("crown_roll", "THE ROLL OF LEASES", body, "THE ROLL OF LEASES  •  JOURNAL")


static func _junction_prompt(game, st: Dictionary, rt: Dictionary, id: String, use: bool) -> String:
	var label: String = JUNCTIONS[id].label
	if bool(st.crown_done):
		return "%s  •  QUIET NOW" % label
	if _splices(st).has(id):
		return "%s  •  SPLICED TO THE STREET" % label
	if use:
		_do_splice(game, st, rt, id, false)
	return "[ E ] SPLICE THE %s INTO THE STREET MAINS" % label


static func _do_splice(game, st: Dictionary, rt: Dictionary, id: String, ranged: bool) -> void:
	var s := _splices(st).duplicate()
	if s.has(id):
		return
	s.append(id)
	st.crown_splices = s
	game._sound_at("voltaic", JUNCTIONS[id].at, 1.0 if not ranged else 1.15)
	game._sound_at("chain_snap", JUNCTIONS[id].at, 1.3)
	_shake(game, 0.08)
	var n := s.size()
	if n >= JUNCTION_ORDER.size():
		game._message("ALL THREE FEEDS SPLICED  •  THE KERB BREAKER IS LIVE", 4.0)
		game._story_event("crown_spliced", "THE HALO FEEDS",
			"Three feeds run the Parish's halo: west, east and north. I crossed each one into the street mains. Now one throw of the kerb breaker in the plaza will send the Parish's light where it came from. The ward will drop. It won't stay dropped: the Parish has its own reserve, and the street can't hold that much light for long.",
			"")
	else:
		game._message("%s SPLICED  •  %d/3" % [JUNCTIONS[id].label, n], 3.0)
	_sync(st, rt)


static func _breaker_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if bool(st.crown_done):
		return "THE KERB BREAKER  •  THE STREET KEEPS ITS LIGHT"
	var n := _splices(st).size()
	if n < JUNCTION_ORDER.size():
		return "THE KERB BREAKER  •  %d/3 HALO FEEDS SPLICED" % n
	if blackout_active(st):
		return "THE KERB BREAKER  •  THROWN  •  %ds OF DARK" % int(ceil(float(st.crown_blackout)))
	if float(rt.breaker_cool) > 0.0:
		return "THE KERB BREAKER  •  RESETTING"
	if use:
		_throw_breaker(game, st, rt)
	return "[ E ] THROW THE KERB BREAKER  •  BLACK OUT THE HOUSE OF ACCOUNTS"


static func _throw_breaker(game, st: Dictionary, rt: Dictionary) -> bool:
	if bool(st.crown_done) or blackout_active(st) or float(rt.breaker_cool) > 0.0:
		return false
	if _splices(st).size() < JUNCTION_ORDER.size():
		return false
	st.crown_blackout = BLACKOUT_TIME
	st.crown_blackouts = int(st.crown_blackouts) + 1
	rt.seen = 0.0
	game._sound_at("lever", BREAKER, 0.8)
	game._sound_at("impact_deep", Vector3(0, TOP + 6.0, -45.0), 0.7)
	_shake(game, 0.18)
	_banner(game, "BLACKOUT", STREET_COL)
	game._message("THE HOUSE OF ACCOUNTS GOES DARK  •  THE STREET LIGHTS UP  •  %ds" % int(BLACKOUT_TIME), 4.0)
	if int(st.crown_blackouts) == 1:
		_caelen(game, rt, "Look at the street. People are coming out to see the lamps. Go, before the glass wakes up.",
			"He's pulling my sleeve toward the steps. The whole street just lit up. ...Go!")
		game._story_event("crown_blackout", "THE BLACKOUT",
			"I threw the kerb breaker and the Parish went black from spire to steps. Every starved lamp on the street came up at once, orange and hissing in the rain. Doors opened. Someone laughed. Inside, the ward fell and the sentry beams died. I have until the Parish finds its reserve.",
			"")
	_sync(st, rt)
	return true


static func _power_returns(game, st: Dictionary, rt: Dictionary) -> void:
	rt.breaker_cool = 3.0
	game._sound_at("voltaic", Vector3(0, TOP + 5.0, -46.0), 0.7)
	_sync(st, rt)
	var p := _player_pos(game)
	if _in_sanctum(p) or _in_beam_band(p):
		rt.seen = 0.0
		_place_player(game, EJECT)
		game._message("THE WARD IS UP  •  RESET THE BREAKER", 4.0)
	else:
		game._message("THE HALO COMES BACK ON  •  THE WARD IS UP", 3.5)


static func _caught(game, st: Dictionary, rt: Dictionary, msg: String) -> void:
	st.crown_caught = int(st.crown_caught) + 1
	rt.seen = 0.0
	_place_player(game, EJECT)
	game._sound_at("alarm", TELLER, 1.0)
	game._message(msg, 4.0)
	_say(game, rt, "GLASS TELLER", "We have your face now, citizen. We keep faces. Do come again during opening hours.", 4.0, TELLER_COL)
	game._story_event("crown_caught", "SHOWN OUT",
		"The glass saw me. Two tellers took my elbows, very politely, and walked me down the steps into the rain. Nobody hurt me. The Parish doesn't need to hurt anyone. It photographed my face onto a plate and filed it. I can try again. It will remember that I did.",
		"")


static func _reliquary_prompt(game, st: Dictionary, rt: Dictionary, use: bool) -> String:
	if ward_up(st):
		return "THE WARD IS UP  •  BLACK OUT THE HOUSE OF ACCOUNTS"
	var id_ok := bool(st.get("clinic_done", false))
	var rail_ok := bool(st.get("rail_done", false))
	if not id_ok or not rail_ok:
		if use and not bool(st.crown_locks_seen):
			st.crown_locks_seen = true
			game._story_event("crown_locks", "THE RELIQUARY",
				"The Crown hangs inside a bell of glass with two locks set in its brass foot. One is shaped for an identity seal, the kind the clinic stamps under the skin. The other takes a transit seal, the rail's own. Without both, the glass won't open, dark or not.",
				"")
		var missing: Array = []
		if not id_ok:
			missing.append("IDENTITY SEAL (CLINIC)")
		if not rail_ok:
			missing.append("TRANSIT SEAL (RAIL)")
		return "THE RELIQUARY IS LOCKED  •  NEEDS " + "  •  ".join(missing)
	if use:
		_open_reliquary(game, st, rt)
	return "[ E ] SET THE IDENTITY AND TRANSIT SEALS"


## Placing the seals and choosing are separate acts. After the seals go in, the
## choices stay disarmed until the player steps off the socket and a moment has
## passed, so a double tap on Use at the reliquary can never pick HOLD.
const CHOICE_STEP := 0.45
const CHOICE_DELAY := 0.35


static func _choice_armed(game, st: Dictionary, rt: Dictionary) -> bool:
	# Kept in the save: a load puts the player back at the socket, one press from HOLD.
	var kept: Variant = st.get("crown_from")
	if not kept is Array or (kept as Array).size() != 2:
		return true
	var from := Vector3(float(kept[0]), 0.0, float(kept[1]))
	var p := _player_pos(game)
	if Vector2(p.x - from.x, p.z - from.z).length() >= CHOICE_STEP \
			and float(rt.time) - float(rt.get("choice_at", -1.0)) >= CHOICE_DELAY:
		st.erase("crown_from")
		return true
	return false


static func _open_reliquary(game, st: Dictionary, rt: Dictionary) -> void:
	if bool(st.crown_open):
		return
	st.crown_open = true
	var at := _player_pos(game)
	st.crown_from = [at.x, at.z]
	rt.choice_at = float(rt.time)
	game._sound_at("key_turn", RELIQ_USE, 1.0)
	game._sound_at("choir_whisper", CROWN + Vector3.UP * 2.0, 0.9)
	_shake(game, 0.12)
	var body := "Identity seal in the left lock, transit seal in the right. The bell of glass lifted on its own. Inside, the Crown turned slowly, and every facet was a name: thousands of them, leased and owed and recalled, all faintly warm."
	match _clinic(st):
		"copy":
			body += " The identity seal I used was a copy, lifted at the clinic from someone who never knew. The Crown paused on it, found the original, and set the two side by side."
		"lend":
			body += " The identity seal was lent to me at the clinic, a stranger's own name on loan. The Crown read it and wrote a new line under it: OWED."
	body += " Two lecterns stand either side, and the Crown itself is close enough to take. Whatever I do here, every name in it goes with me."
	game._story_event("crown_reliquary", "THE GLASS CROWN", body, "THE RELIQUARY OPENS")
	_caelen(game, rt, "All of them. Every name they ever rented. ...Whatever you do, do it before the lights come back.",
		"He put his hand flat on the glass. He's counting faces. ...Choose before the lights come back.")
	_sync(st, rt)


static func _choice_prompt(game, st: Dictionary, rt: Dictionary, choice: String, use: bool) -> String:
	if bool(st.crown_done):
		if str(st.crown_choice) == choice:
			match choice:
				"remember":
					return "EVERY NAME RETURNED  •  ON THE BOARD IN THE RAIN"
				"forgive":
					return "THE CROWN IS BROKEN  •  NOBODY OWES, NOBODY IS WRITTEN"
				_:
					return "THE PEDESTAL IS EMPTY  •  THE CROWN IS YOURS"
		return "THE CROWN IS SETTLED"
	if ward_up(st):
		return "THE WARD IS UP  •  BLACK OUT THE HOUSE OF ACCOUNTS"
	if use:
		_complete(game, st, rt, choice)
		return "THE CROWN IS SETTLED"
	match choice:
		"remember":
			return "[ E ] REMEMBER  •  WRITE EVERY NAME BACK TO ITS BEARER, IN PUBLIC  •  CANNOT BE UNDONE"
		"forgive":
			return "[ E ] FORGIVE  •  BREAK THE CROWN: EVERY DEBT, AND EVERY RECORD  •  CANNOT BE UNDONE"
		_:
			return "[ E ] HOLD  •  TAKE THE CROWN: EVERY DEBT OWED TO YOU  •  CANNOT BE UNDONE"


static func _complete(game, st: Dictionary, rt: Dictionary, choice: String) -> void:
	if bool(st.crown_done) or not CHOICES.has(choice):
		return
	st.crown_done = true
	st.crown_choice = choice
	st.crown_blackout = 0.0
	var station := _station(game)
	var hesk := _hesk(game)
	var heart := _heart(game)
	var clinic := _clinic(st)
	var caught := int(st.crown_caught)
	game._sound_at("bell", CROWN + Vector3.UP * 20.0, 0.75)
	game._sound_at("bell_crack" if choice == "forgive" else "resonance_wave", CROWN, 1.0)
	_shake(game, 0.28 if choice == "forgive" else 0.16)
	var body := ""
	match choice:
		"remember":
			body = "I wrote every leased name back to the one who wears it. The Crown's glass went clear, and the Parish had to print its whole ledger on the Lease Board in the rain: who had borrowed a face, who had rented a road, who had pawned a mother's name to keep a room. Nobody owes the Parish now. Everybody is remembered, and anybody can read them, the Wardens included."
			if station == "open":
				body += " Wenna Croft's family came in on the open band and leased six names at this counter. They own them now, outright, in letters a foot high."
			elif station == "private":
				body += " The families who came home under the knock never signed the ledger. They are still nowhere on it. I left it that way."
			if hesk == Hesk.PUBLIC:
				body += " Pip Hesk's line was on the board by morning, owned and public, like everyone else's."
			elif hesk == Hesk.PRIVATE:
				body += " One family's line I wrote back in a hand only they will recognise. On the board it shows as a blank."
			if clinic == "copy":
				body += " The identity seal I carried was a copy. The Crown wrote the original back too: somewhere a person woke up with their own name returned and a stranger's footprints in it."
			elif clinic == "lend":
				body += " The name lent to me at the clinic went home to its owner tonight, free and clear. I owe them that, and now they know it."
			if caught > 0:
				body += " The tellers' plate of my face went up on the board with the rest."
		"forgive":
			body = "I broke the Crown. Every lease, every debt, every borrowed face went out of it at once like breath off cold glass. Nobody in the district owes anyone now. Nobody is on any roll either: the wards don't know them, the rail gates won't read them, the clinic has no line to write them on. They are free the way the rain is free."
			if station == "open":
				body += " Wenna's family leased their names here when the open band brought them in. Tonight those names are no one's. They'll have to choose new ones, out loud, to each other."
			elif station == "private":
				body += " The knock families were never in the glass. For one night the whole district is as unrecorded as they are."
			if hesk == Hesk.PUBLIC:
				body += " Pip Hesk's public line broke with everything else. The name is still spoken. It just isn't written."
			elif hesk == Hesk.PRIVATE:
				body += " Somewhere a family that kept itself off every list found the lists gone too."
			if clinic == "copy":
				body += " My copied seal went dark in my hand. Whoever it was copied from is nobody's now, and so am I."
			elif clinic == "lend":
				body += " The name lent to me at the clinic came back unowed. I still owe the one who lent it. That debt isn't written anywhere, so it's real."
			if caught > 0:
				body += " The plate with my face on it cracked with the rest."
		_:
			body = "I took the Crown. It was warm, and it knew every name in it. The tellers bowed their glass heads and sent the ledger after me: every lease, every debt, every face held against the rent. Nobody will be recalled tonight. Everybody owes me instead. I can be kinder than the Parish. I could also be exactly the same."
			if station == "open":
				body += " Wenna Croft's six names are in my keeping now. She'll come to me, not the counter, when the rent is due. Or when it isn't."
			elif station == "private":
				body += " The knock families still aren't in it. I'm the only one who knows exactly who isn't."
			if hesk == Hesk.PUBLIC:
				body += " Pip Hesk's line is in the Crown with all the others, owed to me."
			elif hesk == Hesk.PRIVATE:
				body += " One family's line is in it too, unnamed. I'm keeping it that way, and now I'm the only one who can."
			if clinic == "copy":
				body += " The copied name I wore is in here beside the one it was copied from. I hold them both."
			elif clinic == "lend":
				body += " The stranger who lent me a name at the clinic is in here. Now we owe each other, and only one of us holds the glass."
			if caught > 0:
				body += " My own face is in it too, on the tellers' plate. I hold that as well."
	if heart == "ilse":
		body += " Ilse's roots ran under the plinth. She heard every name go."
	elif heart == "caelen":
		body += " I watched in silence. For once, I didn't miss my voice."
	game._story_event("crown_" + choice, "THE GLASS CROWN", body, "")
	match choice:
		"remember":
			_say(game, rt, "GLASS TELLER", "Ledger published. All leases discharged. ...Citizen, we have nothing left to hold.", 4.4, TELLER_COL)
			_caelen(game, rt, "Every name on the board, in the rain. Everyone can read them. ...I hope that's a kindness.",
				"He's reading the board. He found someone he knew. ...He's smiling. Mostly.")
		"forgive":
			_say(game, rt, "GLASS TELLER", "Ledger... unreadable. Leases... no one. Welcome to the Parish, citizen n—", 4.4, TELLER_COL)
			_caelen(game, rt, "Nobody owes. Nobody's written down. ...Out there, people are already shouting new names at each other.",
				"He's laughing without a sound. Listen: the street is shouting names. New ones.")
		_:
			_say(game, rt, "GLASS TELLER", "Ledger transferred. All leases now payable to the bearer of the Crown. ...Welcome, Parish.", 4.4, TELLER_COL)
			_caelen(game, rt, "You're holding all of them. ...Just remember they're people, not rent.",
				"He won't look at the Crown. He's looking at you. ...Remember they're people.")
	_banner(game, "THE CROWN IS SETTLED", _choice_color(choice))
	game._message("THE CROWN IS SETTLED  •  THE BREACH GATE IS OPEN", 5.0)
	_sync(st, rt)


static func _choice_color(choice: String) -> Color:
	match choice:
		"remember":
			return NEON_GOLD
		"forgive":
			return NEON_CYAN
	return NEON_RED


# =============================================================================
# Sentries
# =============================================================================

static func _step_sentries(game, st: Dictionary, rt: Dictionary, dt: float) -> void:
	if not ward_up(st):
		rt.seen = 0.0
		return
	var p := _player_pos(game)
	var lit := false
	if _in_beam_band(p) or _in_sanctum(p):
		for foot: Vector3 in beam_feet(rt):
			if absf(p.x - foot.x) < BEAM_HALF and absf(p.z - foot.z) < 1.3:
				lit = true
		if _in_sanctum(p):
			lit = true
	if lit:
		rt.seen = float(rt.seen) + dt
	else:
		rt.seen = maxf(0.0, float(rt.seen) - dt * 0.5)
	if float(rt.seen) >= SEEN_LIMIT:
		_caught(game, st, rt, "THE GLASS SEES YOU  •  YOU ARE SHOWN OUT")


# =============================================================================
# Runtime visuals
# =============================================================================

static func _sync(st: Dictionary, rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var done := bool(st.get("crown_done", false))
	var choice := str(st.get("crown_choice", ""))
	var dark := blackout_active(st)
	var up := ward_up(st)
	var spliced := _splices(st)
	var ward: Variant = rt.get("ward")
	if ward is StaticBody3D and is_instance_valid(ward):
		var wb: StaticBody3D = ward
		wb.collision_layer = L.LAYER_WORLD if up else 0
		wb.visible = up
	for id: String in JUNCTION_ORDER:
		var on := spliced.has(id)
		var strips: Array = (rt.feed_strips as Dictionary).get(id, [])
		for s: Node3D in strips:
			var mi := _mesh_of(s)
			if mi:
				mi.material_override = m.cyan if on else m.pink
		var jn: Variant = (rt.junction_nodes as Dictionary).get(id)
		if jn is Node3D and is_instance_valid(jn):
			var lamp := (jn as Node3D).get_node_or_null("splice_lamp")
			if lamp is Node3D:
				var lm := _mesh_of(lamp)
				if lm:
					lm.material_override = m.cyan if on else m.red
	for b: Node3D in rt.beams:
		b.visible = up
	var case_node: Variant = rt.get("case")
	if case_node is Node3D and is_instance_valid(case_node):
		var cn: Node3D = case_node
		cn.position.y = 2.6 if bool(st.get("crown_open", false)) or done else 0.0
		cn.visible = not done
	var crown: Variant = rt.get("crown")
	if crown is Node3D and is_instance_valid(crown):
		var cr: Node3D = crown
		cr.visible = not done or choice == "remember"
	var shards: Variant = rt.get("shards")
	if shards is Node3D and is_instance_valid(shards):
		var sh: Node3D = shards
		sh.visible = done and choice == "forgive"
	var sign: Variant = rt.get("sign")
	if sign is Label3D and is_instance_valid(sign):
		var lbl := sign as Label3D
		if done:
			match choice:
				"remember":
					lbl.text = "ALL NAMES RETURNED"
				"forgive":
					lbl.text = "—  NO DEBTS  —"
				_:
					lbl.text = "HELD IN TRUST"
			lbl.modulate = _choice_color(choice)
		else:
			lbl.text = "HOUSE OF ACCOUNTS"
			lbl.modulate = NEON_PINK if not dark else Color(0.25, 0.1, 0.18)
	var motto: Variant = rt.get("motto")
	if motto is Label3D and is_instance_valid(motto):
		var mo: Label3D = motto
		mo.visible = not done and not dark


static func _mesh_of(n: Node) -> MeshInstance3D:
	if n is MeshInstance3D:
		return n as MeshInstance3D
	for c in n.get_children():
		if c is MeshInstance3D:
			return c as MeshInstance3D
	return null


static func _animate(st: Dictionary, rt: Dictionary, dt: float) -> void:
	var t := float(rt.time)
	var done := bool(st.get("crown_done", false))
	var dark := blackout_active(st)
	var choice := str(st.get("crown_choice", ""))
	var splices := _splices(st).size()
	# Parish lights die in a blackout; street lamps blaze.
	for l: OmniLight3D in rt.parish_lights:
		var base := float(l.get_meta("base", 1.0))
		var flick := 0.88 + 0.12 * sin(t * 13.0 + l.position.x)
		l.light_energy = base * (0.04 if dark else flick)
	var street_e := 0.25 + 0.15 * splices
	if dark:
		street_e = 3.2
	elif done:
		street_e = 2.2 if choice != "hold" else 1.0
	for l: OmniLight3D in rt.street:
		l.light_energy = street_e * (0.9 + 0.1 * sin(t * 7.0 + l.position.x * 1.3))
	var street_glow: StandardMaterial3D = rt.mats.street_glow
	street_glow.emission_energy_multiplier = 0.3 + street_e
	var neon: StandardMaterial3D = rt.mats.pink
	neon.emission_energy_multiplier = (0.15 if dark else 2.6 + 0.5 * sin(t * 2.3)) if not done else 1.2
	var cyan: StandardMaterial3D = rt.mats.cyan
	cyan.emission_energy_multiplier = 2.4 + 0.8 * absf(sin(t * 5.0))
	var glass_glow: StandardMaterial3D = rt.mats.glass_glow
	glass_glow.emission_energy_multiplier = 0.1 if dark else 1.4 + 0.4 * sin(t * 1.7)
	# Crown and spire.
	var crown: Variant = rt.get("crown")
	if crown is Node3D and is_instance_valid(crown):
		var cr: Node3D = crown
		cr.rotation.y += dt * (0.25 if not done else 0.08)
		cr.position.y = 2.3 + 0.08 * sin(t * 1.3)
	for r: Node3D in rt.neon:
		r.rotation.y += dt * float(r.get_meta("spin", 0.0))
	# Sentries.
	var feet := beam_feet(rt)
	var beams: Array = rt.beams
	for i in mini(beams.size(), feet.size()):
		var b: Node3D = beams[i]
		var foot: Vector3 = feet[i]
		var head := Vector3(0.0, TOP + NAVE_H - 0.6, foot.z)
		var d := foot - head
		b.position = (head + foot) * 0.5
		if d.length() > 0.01:
			b.quaternion = Quaternion(Vector3.UP, -d.normalized())


# =============================================================================
# Geometry helpers
# =============================================================================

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


static func _tinted(gm: Dictionary, key: String, hex: String, rough: float) -> Material:
	var src = gm.get(key)
	if src is StandardMaterial3D:
		var d: StandardMaterial3D = src.duplicate()
		d.albedo_color = Color(hex)
		d.roughness = rough
		d.remove_meta(&"surface_kind")
		return d
	return _mat(Color(hex), 0.0, 1.0, 0.1, rough)


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	var beam := ShaderMaterial.new()
	beam.shader = preload("res://shaders/glass_beam.gdshader")
	beam.set_shader_parameter("beam", Color("e8f6ff", .3))
	var ward := _mat(NEON_PINK, 1.5, 0.14)
	ward.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return {
		"stone": _tinted(gm, "dark", "6d687f", 0.44),
		"wet": _tinted(gm, "floor", "464354", 0.18),
		"trim": _tinted(gm, "stone", "938ea2", 0.42),
		"iron": gm.get("iron", _mat(Color("9ea9b3"), 0.0, 1.0, 0.7, 0.4)),
		"brass": gm.get("brass", _mat(Color("e6be82"), 0.0, 1.0, 0.8, 0.3)),
		"copper": gm.get("copper", _mat(Color("529e8a"), 0.0, 1.0, 0.6, 0.4)),
		"water": _mat(Color("1b2530"), 0.0, 0.78, 0.4, 0.03),
		"glass": _mat(GLASS_COL, 0.2, 0.22, 0.3, 0.05),
		"glass_glow": _mat(GLASS_COL, 1.4, 0.55, 0.2, 0.05),
		"pink": _mat(NEON_PINK, 2.6),
		"cyan": _mat(NEON_CYAN, 2.6),
		"gold": _mat(NEON_GOLD, 2.4),
		"red": _mat(NEON_RED, 2.4),
		"white": _mat(WHITE, 3.0),
		"street_glow": _mat(STREET_COL, 0.6),
		"teller": _mat(TELLER_COL, 0.9, 0.45, 0.2, 0.05),
		"paper": _mat(Color("d8ccb0")),
		"beam": beam,
		"ward": ward,
	}


static func _strut(parent: Node3D, node_name: String, a: Vector3, b: Vector3, thick: float, mat: Material, solid := false) -> Node3D:
	var d := b - a
	var length := d.length()
	var n := L.box(parent, node_name, (a + b) * 0.5, Vector3(thick, thick, length), mat, solid)
	if length > 0.001:
		n.quaternion = Quaternion(Vector3.BACK, d / length)
	return n


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 64) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.008
	l.modulate = color
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.8)
	parent.add_child(l)
	return l


static func _omni(parent: Node3D, list: Array, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.set_meta("base", energy)
	parent.add_child(l)
	list.append(l)
	return l


## A solid ramp whose top surface runs from a (low) to b (high), both on the
## centre line, with the given width across x.
static func _ramp_z(parent: Node3D, node_name: String, x: float, width: float, z_low: float, z_high: float, y_low: float, y_high: float, mat: Material) -> Node3D:
	var run := absf(z_high - z_low)
	var rise := y_high - y_low
	var length := sqrt(run * run + rise * rise)
	var theta := atan2(rise, run)
	var thick := 0.5
	var dir := signf(z_low - z_high) # +1 when the ramp climbs toward -z
	var top_mid := Vector3(x, (y_low + y_high) * 0.5, (z_low + z_high) * 0.5)
	var normal := Vector3(0.0, cos(theta), dir * sin(theta))
	var n := L.box(parent, node_name, top_mid - normal * thick * 0.5, Vector3(width, thick, length), mat)
	n.rotation.x = theta * dir
	return n


static func _wall_x(parent: Node3D, m: Dictionary, z: float, x0: float, x1: float, y0: float, y1: float) -> void:
	if x1 - x0 < 0.05 or y1 - y0 < 0.05:
		return
	L.box(parent, "parish_wall", Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5, z), Vector3(x1 - x0, y1 - y0, 0.6), m.stone)


static func _wall_z(parent: Node3D, m: Dictionary, x: float, z0: float, z1: float, y0: float, y1: float) -> void:
	if z1 - z0 < 0.05 or y1 - y0 < 0.05:
		return
	L.box(parent, "parish_wall", Vector3(x, (y0 + y1) * 0.5, (z0 + z1) * 0.5), Vector3(0.6, y1 - y0, z1 - z0), m.stone)


# =============================================================================
# Geometry
# =============================================================================

static func _build_plaza(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var plaza := Node3D.new()
	plaza.name = "Plaza"
	root.add_child(plaza)
	# Wet flags and puddles (visual only; the parent owns the ground).
	for i in 9:
		var x := -26.0 + i * 6.5
		L.box(plaza, "puddle", Vector3(x + sin(i * 2.1) * 1.4, 0.015, -33.5 + cos(i * 1.7) * 1.8), Vector3(2.6 + (i % 3) * 0.7, 0.02, 1.4 + (i % 2) * 0.8), m.water, false)
	L.box(plaza, "gutter_w", Vector3(-17.5, 0.02, -30.6), Vector3(26.0, 0.03, 0.35), m.wet, false)
	L.box(plaza, "gutter_e", Vector3(17.5, 0.02, -30.6), Vector3(26.0, 0.03, 0.35), m.wet, false)
	# Starved street lamps: they blaze when the Parish blacks out.
	for x: float in [-27.0, -12.0, 12.0, 27.0]:
		for z: float in [-31.4, -36.5]:
			if absf(x) < 13.0 and z < -35.0:
				continue
			L.cylinder(plaza, "lamp_post", Vector3(x, 2.2, z), 0.09, 4.4, m.iron, true, 8)
			L.box(plaza, "lamp_arm", Vector3(x, 4.35, z + 0.35), Vector3(0.08, 0.08, 0.8), m.iron, false)
			L.box(plaza, "lamp_cage", Vector3(x, 4.1, z + 0.7), Vector3(0.4, 0.5, 0.4), m.street_glow, false)
			_omni(plaza, rt.street, Vector3(x, 3.9, z + 0.7), STREET_COL, 0.4, 9.0)
	# Hanging wires across the plaza with little neon charms.
	for x: float in [-22.0, 22.0]:
		_strut(plaza, "street_wire", Vector3(x, 4.4, -31.4), Vector3(x * 0.55, 4.0, -36.4), 0.03, m.iron)
	# The kerb breaker: a cast-iron cabinet where halo meets street mains.
	var br := L.box(plaza, "kerb_breaker", BREAKER + Vector3(0, 0.9, -0.1), Vector3(0.8, 1.8, 0.5), m.iron)
	L.box(br, "breaker_face", Vector3(0, 0.1, 0.27), Vector3(0.6, 1.2, 0.04), m.copper, false)
	L.box(br, "breaker_handle", Vector3(0.18, 0.2, 0.36), Vector3(0.08, 0.5, 0.08), m.red, false)
	_label(br, Vector3(0, 1.1, 0.27), 0.0, "KERB MAINS", STREET_COL, 36)
	_strut(plaza, "breaker_cable", BREAKER + Vector3(0, 0.05, -0.4), Vector3(4.5, 0.05, -37.6), 0.12, m.wet)


static func _build_plinth(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var pl := Node3D.new()
	pl.name = "Plinth"
	root.add_child(pl)
	L.box(pl, "plinth", Vector3(PLINTH.get_center().x, TOP * 0.5, PLINTH.get_center().y), Vector3(PLINTH.size.x, TOP, PLINTH.size.y), m.stone)
	L.box(pl, "plinth_cap", Vector3(0, TOP + 0.02, -45.0), Vector3(31.6, 0.04, 13.6), m.wet, false)
	# Grand ramp south, with lit nosings and neon balustrades.
	_ramp_z(pl, "grand_ramp", 0.0, 9.0, -31.0, -38.0, 0.0, TOP, m.trim)
	for i in 12:
		var f := (float(i) + 0.5) / 12.0
		L.box(pl, "ramp_nosing", Vector3(0, TOP * f + 0.03, -31.0 - 7.0 * f), Vector3(8.6, 0.03, 0.08), m.gold if i % 3 == 0 else m.wet, false)
	for side: float in [-1.0, 1.0]:
		_strut(pl, "ramp_balustrade", Vector3(side * 4.75, 0.45, -31.0), Vector3(side * 4.75, TOP + 0.45, -38.0), 0.4, m.stone, true)
		_strut(pl, "ramp_neon", Vector3(side * 4.75, 0.72, -31.0), Vector3(side * 4.75, TOP + 0.72, -38.0), 0.06, m.pink)
		# Side ramps and landings (west and east).
		var rx := side * 18.5
		_ramp_z(pl, "side_ramp", rx, 5.0, -31.0, -41.0, 0.0, TOP, m.trim)
		L.box(pl, "side_landing", Vector3(rx, TOP * 0.5, -43.0), Vector3(5.0, TOP, 4.0), m.stone)
		_strut(pl, "side_rail", Vector3(side * 21.2, 0.45, -31.0), Vector3(side * 21.2, TOP + 0.45, -41.0), 0.3, m.stone, true)
		L.box(pl, "landing_rail", Vector3(side * 21.2, TOP + 0.45, -43.0), Vector3(0.3, 0.9, 4.0), m.stone)
		L.box(pl, "landing_rail_n", Vector3(rx, TOP + 0.45, -44.85), Vector3(5.0, 0.9, 0.3), m.stone)
		_strut(pl, "side_neon", Vector3(side * 21.2, 0.95, -31.0), Vector3(side * 21.2, TOP + 0.95, -41.0), 0.05, m.cyan)
		# Parapets around the plinth top (gaps for the ramps and landings).
		L.box(pl, "parapet_s", Vector3(side * 10.25, TOP + 0.45, -38.15), Vector3(11.5, 0.9, 0.3), m.stone)
		L.box(pl, "parapet_side_s", Vector3(side * 15.85, TOP + 0.45, -39.5), Vector3(0.3, 0.9, 3.0), m.stone)
		L.box(pl, "parapet_side_n", Vector3(side * 15.85, TOP + 0.45, -48.5), Vector3(0.3, 0.9, 7.0), m.stone)
		L.box(pl, "parapet_neon", Vector3(side * 10.25, TOP + 0.93, -38.15), Vector3(11.5, 0.05, 0.08), m.pink, false)
		# Lantern pylons at the ramp heads.
		L.box(pl, "pylon", Vector3(side * 5.2, TOP + 1.6, -38.4), Vector3(0.7, 3.2, 0.7), m.trim)
		L.box(pl, "pylon_glass", Vector3(side * 5.2, TOP + 3.5, -38.4), Vector3(0.5, 0.7, 0.5), m.glass_glow, false)
		_omni(pl, rt.parish_lights, Vector3(side * 5.2, TOP + 3.6, -37.6), NEON_PINK, 1.6, 8.0)
	L.box(pl, "parapet_n", Vector3(0, TOP + 0.45, -51.85), Vector3(32.0, 0.9, 0.3), m.stone)
	_label(pl, Vector3(-10.25, TOP - 0.9, -37.97), 0.0, "NAMES LEASED  •  FACES HELD", NEON_CYAN, 44)
	_label(pl, Vector3(10.25, TOP - 0.9, -37.97), 0.0, "SEALS BY THE NIGHT", NEON_CYAN, 44)


static func _build_nave(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var nv := Node3D.new()
	nv.name = "Nave"
	root.add_child(nv)
	var x0 := NAVE.position.x
	var x1 := NAVE.end.x
	var z0 := NAVE.position.y
	var z1 := NAVE.end.y
	var y0 := TOP
	var y1 := TOP + NAVE_H
	# South facade with the great door.
	_wall_x(nv, m, z1, x0, -3.0, y0, y1)
	_wall_x(nv, m, z1, 3.0, x1, y0, y1)
	_wall_x(nv, m, z1, -3.0, 3.0, y0 + 5.5, y1)
	# North wall.
	_wall_x(nv, m, z0, x0, x1, y0, y1)
	# West and east walls with side doors z -45.5..-43.
	for x: float in [x0, x1]:
		_wall_z(nv, m, x, z0, -45.5, y0, y1)
		_wall_z(nv, m, x, -43.0, z1, y0, y1)
		_wall_z(nv, m, x, -45.5, -43.0, y0 + 4.0, y1)
		var side := signf(x)
		L.box(nv, "side_door_neon", Vector3(x + side * 0.32, y0 + 4.05, -44.25), Vector3(0.05, 0.08, 2.6), m.cyan, false)
		# Buttresses with neon flying struts.
		for z: float in [-41.6, -49.0]:
			L.box(nv, "buttress", Vector3(x + side * 0.75, y0 + 3.2, z), Vector3(0.9, 6.4, 1.0), m.trim)
			_strut(nv, "flying_neon", Vector3(x + side * 0.4, y1 - 0.5, z), Vector3(x + side * 3.6, y0 + 0.2, z), 0.07, m.pink)
			_strut(nv, "flying_arm", Vector3(x + side * 0.4, y1 - 0.9, z), Vector3(x + side * 3.2, y0 + 0.4, z), 0.28, m.trim)
	# Corner pinnacles.
	for x: float in [x0, x1]:
		for z: float in [z0, z1]:
			L.box(nv, "pinnacle", Vector3(x, y1 + 1.6, z), Vector3(0.9, 3.2, 0.9), m.trim, false).set_meta("old_pinnacle", true)
			L.cone(nv, "pinnacle_tip", Vector3(x, y1 + 3.2, z), 0.5, 0.02, 1.6, m.pink).set_meta("old_pinnacle", true)
	# Glass roof (solid) on iron ribs.
	L.box(nv, "glass_roof", Vector3(0, y1 + 0.15, -45.0), Vector3(20.6, 0.3, 10.6), m.glass)
	for z in [-48.0, -45.0, -42.0]:
		L.box(nv, "roof_rib", Vector3(0, y1 - 0.15, z), Vector3(20.0, 0.3, 0.25), m.iron, false)
	# Floor inlay: a neon aisle to the sanctum.
	L.box(nv, "aisle", Vector3(0, y0 + 0.02, -43.1), Vector3(1.2, 0.03, 5.6), m.wet, false)
	L.box(nv, "aisle_l", Vector3(-0.65, y0 + 0.03, -43.1), Vector3(0.05, 0.03, 5.6), m.pink, false)
	L.box(nv, "aisle_r", Vector3(0.65, y0 + 0.03, -43.1), Vector3(0.05, 0.03, 5.6), m.pink, false)
	# Facade: rose window, sign and motto.
	var rose := Node3D.new()
	rose.name = "rose_window"
	rose.position = Vector3(0, y0 + 7.6, z1 + 0.34)
	nv.add_child(rose)
	rose.set_meta("spin", 0.12)
	(rt.neon as Array).append(rose)
	for i in 16:
		var a := TAU * float(i) / 16.0
		var spoke := L.box(rose, "rose_spoke", Vector3(cos(a), sin(a), 0) * 0.6, Vector3(0.07, 1.1, 0.05), m.pink if i % 2 == 0 else m.cyan, false)
		spoke.rotation.z = a - PI * 0.5
		L.box(rose, "rose_petal", Vector3(cos(a), sin(a), 0) * 1.2, Vector3(0.24, 0.24, 0.05), m.glass_glow, false)
	var heart := L.cylinder(rose, "rose_heart", Vector3.ZERO, 0.3, 0.06, m.gold, false, 16)
	heart.rotation.x = PI * 0.5
	rt.sign = _label(nv, Vector3(0, y0 + 5.85, z1 + 0.36), 0.0, "HOUSE OF ACCOUNTS", NEON_PINK, 72)
	rt.motto = _label(nv, Vector3(0, y0 + 6.7, WARD_Z + 0.45), 0.0, "ALL DEBTS ARE REMEMBERED", NEON_GOLD, 40)
	L.box(nv, "door_neon_l", Vector3(-3.05, y0 + 2.75, z1 + 0.32), Vector3(0.07, 5.5, 0.05), m.pink, false)
	L.box(nv, "door_neon_r", Vector3(3.05, y0 + 2.75, z1 + 0.32), Vector3(0.07, 5.5, 0.05), m.pink, false)
	L.box(nv, "door_neon_t", Vector3(0, y0 + 5.5, z1 + 0.32), Vector3(6.1, 0.07, 0.05), m.pink, false)
	# Teller counter (east) with three glass tellers.
	L.box(nv, "counter", Vector3(6.75, y0 + 0.55, -42.1), Vector3(5.5, 1.1, 0.8), m.trim)
	L.box(nv, "counter_glass", Vector3(6.75, y0 + 1.6, -42.1), Vector3(5.5, 1.0, 0.05), m.glass, false)
	L.box(nv, "counter_neon", Vector3(6.75, y0 + 1.12, -41.68), Vector3(5.5, 0.05, 0.05), m.cyan, false)
	_label(nv, Vector3(6.75, y0 + 2.4, -42.05), 0.0, "LEASES  •  RENTS  •  RECALLS", NEON_CYAN, 40)
	for i in 3:
		var tx := 4.9 + i * 1.85
		var fig := Node3D.new()
		fig.name = "glass_teller"
		fig.position = Vector3(tx, y0, -43.0)
		nv.add_child(fig)
		var body := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.32
		cap.height = 1.7
		body.mesh = cap
		body.material_override = m.teller
		body.position = Vector3(0, 0.85, 0)
		fig.add_child(body)
		var head := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.2
		sph.height = 0.4
		head.mesh = sph
		head.material_override = m.glass_glow
		head.position = Vector3(0, 1.95, 0)
		fig.add_child(head)
		L.box(fig, "teller_heart", Vector3(0, 1.25, 0.2), Vector3(0.12, 0.12, 0.05), m.gold, false)
		preload("res://scripts/cast.gd").swap(fig, "glass_teller", 2.05)
	_omni(nv, rt.parish_lights, TELLER + Vector3(0, 2.6, 1.0), TELLER_COL, 1.3, 7.0)
	# Roll of Leases (west wall).
	L.box(nv, "roll_board", Vector3(-9.55, y0 + 3.2, -42.9), Vector3(0.12, 4.6, 2.05), m.wet, false)
	var roll := _label(nv, Vector3(-9.45, y0 + 3.2, -42.9), PI * 0.5, "ROLL OF LEASES\nRECALLED\n—\nCROFT, W. ......... 2s\nPORTER (FACE) ..... 2s\nGRANDMOTHER (NAME). 4s\nTRANSIT SEAL ...... 11s", NEON_GOLD, 30)
	roll.pixel_size = 0.0052
	preload("res://scripts/chapters/told_things.gd").faces(nv, Vector3(-9.0, y0 + 2.5, -47.8), m)
	# Name banners hanging in the nave.
	var names := ["A. VOSS — LEASED", "MARL — RECALLED", "NO. 4471 — HELD", "T. ORRIN — LEASED", "SISTER (NAME) — RENT DUE", "NO. 0012 — RECALLED"]
	for i in names.size():
		var side := -1.0 if i % 2 == 0 else 1.0
		var bz := -41.5 - floorf(i / 2.0) * 2.6
		L.box(nv, "banner", Vector3(side * 8.6, y0 + 6.4, bz), Vector3(0.04, 2.2, 0.9), m.wet, false)
		_label(nv, Vector3(side * 8.55 - side * 0.04, y0 + 6.4, bz), side * -PI * 0.5, str(names[i]).replace(" — ", "\n"), NEON_PINK if i % 3 else NEON_CYAN, 28)
	# Nave light.
	for z: float in [-41.5, -45.0, -48.5]:
		for x: float in [-6.0, 6.0]:
			_omni(nv, rt.parish_lights, Vector3(x, y0 + 7.5, z), NEON_PINK if z > -44.0 else NEON_CYAN, 1.0, 9.0)
	# Sentry beams: two ceiling lamps sweeping the band before the ward.
	for i in 2:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = BEAM_HALF
		cm.height = NAVE_H - 0.6
		cone.mesh = cm
		cone.material_override = m.beam
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.name = "sentry_beam"
		nv.add_child(cone)
		(rt.beams as Array).append(cone)
		L.box(nv, "sentry_rail", Vector3(0, y1 - 0.35, -45.3 if i == 0 else -43.5), Vector3(19.0, 0.15, 0.15), m.iron, false)


static func _build_sanctum(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var sn := Node3D.new()
	sn.name = "Sanctum"
	root.add_child(sn)
	var y0 := TOP
	var sx0 := SANCTUM.position.x
	var sx1 := SANCTUM.end.x
	for x: float in [sx0, sx1]:
		_wall_z(sn, m, x, NAVE.position.y + 0.3, WARD_Z, y0, y0 + 6.0)
		L.box(sn, "ward_pillar", Vector3(x, y0 + 3.2, WARD_Z), Vector3(0.8, 6.4, 0.8), m.trim)
		L.box(sn, "pillar_neon", Vector3(x, y0 + 3.2, WARD_Z + 0.42), Vector3(0.06, 6.0, 0.05), m.pink, false)
	L.box(sn, "sanctum_lid", Vector3(0, y0 + 6.15, -48.1), Vector3(9.6, 0.3, 4.2), m.glass)
	rt.ward = L.box(sn, "ward_curtain", Vector3(0, y0 + 3.0, WARD_Z), Vector3(sx1 - sx0 - 0.8, 6.0, 0.12), m.ward)
	for i in 7:
		L.box(rt.ward, "ward_line", Vector3(-3.3 + i * 1.1, 0, 0.08), Vector3(0.04, 5.9, 0.02), m.pink, false)
	# Pedestal, reliquary case and the Crown.
	L.cylinder(sn, "pedestal", CROWN + Vector3(0, 0.6, 0), 0.75, 1.2, m.trim, true, 16)
	L.cylinder(sn, "pedestal_ring", CROWN + Vector3(0, 1.22, 0), 0.8, 0.06, m.gold, false, 16)
	var lock_base := L.box(sn, "lock_plate", CROWN + Vector3(0, 0.75, 0.78), Vector3(0.9, 0.4, 0.06), m.brass, false)
	L.box(lock_base, "lock_identity", Vector3(-0.22, 0, 0.04), Vector3(0.18, 0.18, 0.03), m.cyan, false)
	L.box(lock_base, "lock_transit", Vector3(0.22, 0, 0.04), Vector3(0.18, 0.18, 0.03), m.gold, false)
	var case_holder := Node3D.new()
	case_holder.name = "reliquary"
	case_holder.position = Vector3(CROWN.x, 0, CROWN.z)
	sn.add_child(case_holder)
	var bell := L.cylinder(case_holder, "reliquary_bell", Vector3(0, y0 + 2.3, 0), 0.7, 2.0, m.glass, false, 20)
	L.cylinder(bell, "bell_band", Vector3(0, -0.98, 0), 0.74, 0.08, m.brass, false, 20)
	rt.case = case_holder
	var crown_root := Node3D.new()
	crown_root.name = "crown_mount"
	crown_root.position = Vector3(0, TOP, 0)
	sn.add_child(crown_root)
	var crown := Node3D.new()
	crown.name = "glass_crown"
	crown.position = Vector3(CROWN.x, 2.3, CROWN.z)
	crown_root.add_child(crown)
	for i in 12:
		var a := TAU * float(i) / 12.0
		var h := 0.42 if i % 2 == 0 else 0.28
		var prism := L.box(crown, "crown_prism", Vector3(cos(a) * 0.38, h * 0.5, sin(a) * 0.38), Vector3(0.07, h, 0.07), m.glass_glow, false)
		prism.rotation.y = -a
	L.cylinder(crown, "crown_band", Vector3(0, 0.03, 0), 0.4, 0.06, m.gold, false, 24)
	var core := MeshInstance3D.new()
	var cs := SphereMesh.new()
	cs.radius = 0.13
	cs.height = 0.26
	core.mesh = cs
	core.material_override = m.white
	core.position = Vector3(0, 0.18, 0)
	crown.add_child(core)
	rt.crown = crown
	var crown_light := OmniLight3D.new()
	crown_light.position = Vector3(0, 0.3, 0)
	crown_light.light_color = GLASS_COL
	crown_light.light_energy = 1.4
	crown_light.omni_range = 5.0
	crown.add_child(crown_light)
	# Shards (shown after FORGIVE).
	var shards := Node3D.new()
	shards.name = "crown_shards"
	sn.add_child(shards)
	for i in 18:
		var a := float(i) * 2.39
		var r := 0.9 + fmod(float(i) * 0.37, 1.6)
		var s := L.box(shards, "shard", Vector3(cos(a) * r, y0 + 0.04, CROWN.z + 0.8 + sin(a) * r * 0.6), Vector3(0.18, 0.04, 0.08 + 0.04 * (i % 3)), m.glass_glow, false)
		s.rotation.y = a
	rt.shards = shards
	# Lecterns.
	for pair: Array in [[REMEMBER_USE, "REMEMBER", NEON_GOLD, m.gold], [FORGIVE_USE, "FORGIVE", NEON_CYAN, m.cyan]]:
		var at: Vector3 = pair[0]
		var lec := L.box(sn, "lectern", Vector3(at.x, y0 + 0.55, at.z - 0.75), Vector3(0.7, 1.1, 0.5), m.trim)
		L.box(lec, "lectern_top", Vector3(0, 0.58, 0.05), Vector3(0.8, 0.06, 0.6), pair[3], false)
		_label(sn, Vector3(at.x, y0 + 1.6, at.z - 0.75), 0.0, pair[1], pair[2], 36)
	_label(sn, CROWN + Vector3(0, 3.4, 0.2), 0.0, "HOLD", NEON_RED, 36)
	_omni(sn, rt.parish_lights, Vector3(0, y0 + 5.2, -48.0), NEON_PINK, 1.4, 7.0)


static func _build_spire(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var sp := Node3D.new()
	sp.name = "Spire"
	root.add_child(sp)
	var base_y := TOP + NAVE_H + 0.3
	var z := -47.5
	var widths := [3.2, 2.6, 2.0, 1.5, 1.0, 0.6]
	var y := base_y
	for i in widths.size():
		var w: float = widths[i]
		var h := 2.6 - i * 0.15
		L.box(sp, "spire_stage", Vector3(0, y + h * 0.5, z), Vector3(w, h, w), m.glass_glow if i % 2 else m.trim, false)
		var ring := Node3D.new()
		ring.name = "spire_ring"
		ring.position = Vector3(0, y + h, z)
		ring.set_meta("spin", 0.4 * (1.0 if i % 2 == 0 else -1.0))
		sp.add_child(ring)
		(rt.neon as Array).append(ring)
		for k in 4:
			var a := TAU * float(k) / 4.0
			var bar := L.box(ring, "ring_bar", Vector3(cos(a), 0, sin(a)) * (w * 0.5 + 0.25), Vector3(0.06, 0.06, w + 0.5), m.pink if i % 2 == 0 else m.cyan, false)
			bar.rotation.y = -a + PI * 0.5
		y += h
	L.cone(sp, "spire_needle", Vector3(0, y, z), 0.3, 0.01, 3.2, m.glass_glow)
	var halo := Node3D.new()
	halo.name = "spire_crown"
	halo.position = Vector3(0, y + 3.4, z)
	halo.set_meta("spin", 0.6)
	sp.add_child(halo)
	(rt.neon as Array).append(halo)
	for i in 8:
		var a := TAU * float(i) / 8.0
		L.box(halo, "halo_prism", Vector3(cos(a), 0, sin(a)) * 0.9, Vector3(0.1, 0.7, 0.1), m.glass_glow, false)
	_omni(sp, rt.parish_lights, Vector3(0, y + 3.4, z), NEON_PINK, 3.0, 22.0)


static func _build_feeds(root: Node3D, m: Dictionary, rt: Dictionary) -> void:
	var fd := Node3D.new()
	fd.name = "HaloFeeds"
	root.add_child(fd)
	for id: String in JUNCTION_ORDER:
		var at: Vector3 = JUNCTIONS[id].at
		var jn := L.box(fd, "feed_junction_" + id, at, Vector3(0.9, 1.6, 0.9), m.iron)
		var lamp := L.box(jn, "splice_lamp", Vector3(0, 0.95, 0), Vector3(0.3, 0.3, 0.3), m.red, false)
		lamp.name = "splice_lamp"
		_label(jn, Vector3(0, 1.4, 0.0), PI if id == "north" else (PI * 0.5 if id == "west" else -PI * 0.5), JUNCTIONS[id].label, NEON_CYAN, 30)
		(rt.junction_nodes as Dictionary)[id] = jn
		var strips: Array = []
		var floor_y := at.y - 0.78
		match id:
			"west":
				strips.append(L.box(fd, "feed_strip", Vector3(-12.2, floor_y + 0.03, -48.0), Vector3(4.2, 0.04, 0.14), m.pink, false))
				strips.append(_strut(fd, "feed_riser", Vector3(-10.35, TOP + 0.05, -48.0), Vector3(-10.35, TOP + 8.5, -48.0), 0.1, m.pink))
			"east":
				strips.append(L.box(fd, "feed_strip", Vector3(12.2, floor_y + 0.03, -48.0), Vector3(4.2, 0.04, 0.14), m.pink, false))
				strips.append(_strut(fd, "feed_riser", Vector3(10.35, TOP + 0.05, -48.0), Vector3(10.35, TOP + 8.5, -48.0), 0.1, m.pink))
			_:
				strips.append(_strut(fd, "feed_riser", Vector3(0.6, 0.1, -52.2), Vector3(0.6, TOP + 0.1, -52.2), 0.1, m.pink))
				strips.append(_strut(fd, "feed_riser", Vector3(0.6, TOP + 0.1, -50.35), Vector3(0.6, TOP + 8.5, -50.35), 0.1, m.pink))
		(rt.feed_strips as Dictionary)[id] = strips
