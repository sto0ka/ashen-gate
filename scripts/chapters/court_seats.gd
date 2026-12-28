extends RefCounted

## Chapter I — "Watchmen's Rest" seat tactics (East Ossuary, before the crank).
##
## The two rising seats (2 and 5, 1-indexed) telegraph their connection to the
## crank while it is still seated: they scrape under pressure and their seat pins
## visibly run to the altar. The player can physically jam ONE seat with a loose
## block so that seat's watchman never rises. Avun (the blind Keeper, "stalker")
## is pulled off the approach line by a natural noise the first time the player
## closes in. Ware's outcome colours the same space: an "unseen" bar leaves the
## pins dark, a "passed" lantern illuminates the vulnerable pins, and a "braced"
## ratchet unlocks an extra remote distraction on the tension line.
##
## State owned (stored flat on `st`, so it survives save/reload untouched by
## `_normalize_state`, which only fills missing keys):
##   st.ware_outcome : String in {"unseen", "passed", "braced"} (default "unseen")
##   st.jammed_seat  : int in {0, 2, 5} (0 = no seat jammed; a single loose block)

const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const L = preload("res://scripts/level_builder.gd")

const JAMMABLE_SEATS: Array = [2, 5]  # 1-indexed seat numbers on the 2.6 m ring.
const SEAT_SPAWN := {2: "court_ambush_shr1", 5: "court_ambush_shr2"}

const CRANK_CENTER := Vector3(22.0, -0.7, -13.1)
const SEAT_POS := {
	2: Vector3(19.8, -0.7, -12.0),
	5: Vector3(24.3, -0.7, -14.4),
}

# Avun's first-approach natural noise: a loose ring settling in the west aisle,
# away from the approach path (same lure line proven by tests/avun_hearing.gd).
const NATURAL_LURE_POS := Vector3(19.0, -0.7, -2.0)
const NATURAL_LURE_RADIUS := 22.0
const NATURAL_LURE_STRENGTH := 2.2

const APPROACH_RADIUS := 6.5   # first-approach trigger around the altar
const SCRAPE_RADIUS := 9.0     # scrape while the crank is still seated
const SCRAPE_PERIOD := 1.4
const JAM_REACH := 2.6         # interact reach to a seat

# Braced ratchet: a remote tension line the player can pluck to misdirect Avun.
const TENSION_LURE_POS := Vector3(26.0, -0.7, 6.0)
const TENSION_LURE_RADIUS := 24.0
const TENSION_LURE_STRENGTH := 2.6

const AMBER := Color("ffbd70")
const IRON := Color("3b454e")


# =============================================================================
# State
# =============================================================================

static func ensure_state(st: Dictionary) -> void:
	if not st.get("ware_outcome") is String or str(st.get("ware_outcome", "")) not in ["unseen", "passed", "braced"]:
		st["ware_outcome"] = "unseen"
	# JSON parses the saved seat number as a float.
	var seat: Variant = st.get("jammed_seat", 0)
	st.jammed_seat = int(seat) if (seat is float or seat is int) and (seat == 2 or seat == 5) else 0


static func jammed(st: Dictionary, index: int) -> bool:
	ensure_state(st)
	return index in JAMMABLE_SEATS and int(st.get("jammed_seat", 0)) == index


# =============================================================================
# Build
# =============================================================================

static func build(game, root: Node3D, st: Dictionary, ctx: Dictionary) -> void:
	ensure_state(st)
	if game == null or not is_instance_valid(game) or root == null:
		return
	var m: Dictionary = game.get("mats") if game.get("mats") is Dictionary else {}
	var pins := {}
	var wedges := {}
	for idx: int in JAMMABLE_SEATS:
		pins[idx] = _build_pin(game, root, idx, m)
		wedges[idx] = _build_wedge(game, root, idx, m)
	ctx["seat_pins"] = pins
	ctx["seat_wedges"] = wedges
	ctx["seats_lure_fired"] = bool(ctx.get("seats_lure_fired", false))
	ctx["seats_scrape_t"] = float(ctx.get("seats_scrape_t", 0.0))
	ctx["seats_scrape_count"] = int(ctx.get("seats_scrape_count", 0))
	_sync_pins(game, st, ctx)
	_sync_wedges(game, st, ctx)


static func _build_pin(game, root: Node3D, idx: int, m: Dictionary) -> Node3D:
	var holder: Variant = _seat_holder(game, idx)
	var pin := Node3D.new()
	pin.name = "seat_pin_%d" % idx
	if holder is Node3D and is_instance_valid(holder):
		(holder as Node3D).add_child(pin)
	else:
		pin.position = SEAT_POS[idx]
		root.add_child(pin)
	var brass: Material = m.get("brass")
	var iron: Material = m.get("iron")
	if brass == null and game.has_method("_material"):
		brass = game._material(AMBER)
	if iron == null and game.has_method("_material"):
		iron = game._material(IRON)
	# A short brass pin post that runs toward the crank altar.
	var to_center: Vector3 = CRANK_CENTER - SEAT_POS[idx]
	pin.rotation.y = atan2(-to_center.x, -to_center.z)
	L.cylinder(pin, "pin_post", Vector3(0, 0.34, 0), 0.045, 0.7, brass if brass != null else iron, false, 8)
	L.box(pin, "pin_collar", Vector3(0, 0.05, 0), Vector3(0.16, 0.1, 0.16), brass if brass != null else iron, false)
	# The vulnerable tip; Ware's light / the braced ratchet can reveal it.
	var glow := OmniLight3D.new()
	glow.name = "vulnerable_glow"
	glow.position.y = .55
	glow.omni_range = 3.0
	glow.light_energy = 0.0
	glow.light_color = AMBER
	glow.visible = false
	pin.add_child(glow)
	pin.set_meta("glow", glow)
	pin.set_meta("seat_index", idx)
	pin.set_meta("vulnerable", true)
	pin.set_meta("highlighted", false)
	return pin


static func _build_wedge(game, root: Node3D, idx: int, m: Dictionary) -> Node3D:
	var holder: Variant = _seat_holder(game, idx)
	var wedge := Node3D.new()
	wedge.name = "seat_wedge_%d" % idx
	if holder is Node3D and is_instance_valid(holder):
		(holder as Node3D).add_child(wedge)
	else:
		wedge.position = SEAT_POS[idx]
		root.add_child(wedge)
	var timber: Material = m.get("timber")
	if timber == null and game.has_method("_material"):
		timber = game._material(Color("6a5233"))
	var block := L.box(wedge, "loose_block", Vector3(0, 0.12, 0.3), Vector3(0.22, 0.14, 0.5), timber if timber != null else m.get("stone"), false)
	wedge.set_meta("block", block)
	wedge.set_meta("seat_index", idx)
	wedge.set_meta("inserted", false)
	wedge.set_meta("interact_hint", "SEAT %d PIN — WEDGE SHUT [E]" % idx)
	return wedge


static func _seat_holder(game, idx: int) -> Variant:
	var root: Variant = game.get("level_root") if game != null else null
	if root is Node3D and is_instance_valid(root) and (root as Node3D).has_meta("court_ctx"):
		var ctx: Dictionary = (root as Node3D).get_meta("court_ctx")
		return ctx.get("watchman_seat_%d" % idx)
	return null


# =============================================================================
# Per-frame step
# =============================================================================

static func step(game, st: Dictionary, ctx: Dictionary, delta: float) -> void:
	ensure_state(st)
	var p := _player(game)
	if p == null:
		return
	var pp := p.global_position
	var d2c := (Vector2(pp.x, pp.z) - Vector2(CRANK_CENTER.x, CRANK_CENTER.z)).length()
	var crank_free := not bool(st.get("has_lever", false))
	# 1) Scrape + vulnerable pins while the crank is still seated.
	if crank_free and d2c < SCRAPE_RADIUS:
		ctx["seats_scrape_t"] = float(ctx.get("seats_scrape_t", 0.0)) - delta
		if float(ctx.get("seats_scrape_t", 0.0)) <= 0.0:
			ctx["seats_scrape_t"] = SCRAPE_PERIOD
			ctx["seats_scrape_count"] = int(ctx.get("seats_scrape_count", 0)) + 1
			_scrape(game, ctx, st.jammed_seat)
	# 2) Avun hears a natural noise and leaves the approach on first contact.
	if not bool(ctx.get("seats_lure_fired", false)) and d2c < APPROACH_RADIUS:
		ctx["seats_lure_fired"] = true
		_fire_natural_lure(game)
	# 3) Ware's outcome colours the pins / unlocks the braced tension line.
	_sync_pins(game, st, ctx)
	_sync_wedges(game, st, ctx)
	_spring(game, st, ctx, delta, crank_free and d2c < SCRAPE_RADIUS)


# His weight winds up the pin. Stepping off releases it, as does the wedge.
static func _spring(game, st: Dictionary, ctx: Dictionary, delta: float, armed: bool) -> void:
	var avun: Variant = ctx.get("avun")
	armed = armed and is_instance_valid(avun) and not avun.is_queued_for_deletion()
	for idx: int in JAMMABLE_SEATS:
		var pin: Node3D = ctx.seat_pins[idx]
		var glow: OmniLight3D = pin.get_meta("glow")
		var t := float(pin.get_meta("pressure", 0.0))
		if not armed or idx == st.jammed_seat or avun.position.distance_to(SEAT_POS[idx]) > 2.2:
			if t > 0.0:
				pin.set_meta("pressure", 0.0)
				pin.scale.y = 1.0
				glow.light_color = AMBER
			continue
		if t == 0.0:
			game._sound_at("chain_strain", SEAT_POS[idx], 1.2)
		var sprung := t + delta >= .6
		if sprung and t < .6:
			CombatSystems._stagger(avun, 3.0)
			avun.velocity = Vector3.ZERO
			game._sound_at("impact_deep", SEAT_POS[idx])
			# Leave the last blow to the player.
			if avun.get_meta("hp") > 1:
				game._damage_enemy(avun, mini(70, avun.get_meta("hp") - 1), false)
				avun.set_meta("hit_flash", 0.0 if game.settings.get("reduced_effects", false) else .35)
		pin.set_meta("pressure", t + delta)
		if t >= 3.6:
			glow.light_color = AMBER
			pin.scale.y = 1.0
			continue
		glow.visible = true
		glow.light_color = Color("92dbff") if sprung else Color("ff641f")
		glow.light_energy = 2.8 if game.settings.get("reduced_effects", false) else 5.0
		pin.scale.y = 2.8 if sprung else 1.0 + t


static func _scrape(game, ctx: Dictionary, wedged: int) -> void:
	for idx: int in JAMMABLE_SEATS:
		if idx == wedged:
			continue
		if game.has_method("_sound_at"):
			game._sound_at("gear_grind", SEAT_POS[idx], 0.7 + 0.1 * float(idx))
	var pins: Variant = ctx.get("seat_pins")
	if pins is Dictionary:
		for idx: int in JAMMABLE_SEATS:
			if idx == wedged:
				continue
			var pin: Variant = (pins as Dictionary).get(idx)
			if pin is Node3D and is_instance_valid(pin) and (pin as Node3D).is_inside_tree():
				var tw := (pin as Node3D).create_tween()
				tw.tween_property(pin, "rotation:x", 0.06, 0.05).set_trans(Tween.TRANS_SINE)
				tw.tween_property(pin, "rotation:x", 0.0, 0.08).set_trans(Tween.TRANS_SINE)


static func _fire_natural_lure(game) -> void:
	PhysicsSandbox.emit_noise(game.noise_events, NATURAL_LURE_POS, NATURAL_LURE_RADIUS, NATURAL_LURE_STRENGTH)
	if game.has_method("_sound_at"):
		game._sound_at("impact_deep", NATURAL_LURE_POS, 0.8)
	if game.has_method("_message"):
		game._message("SOMETHING SETTLES IN THE WEST AISLE — KEEPER AVUN TURNS AWAY", 2.6)


# =============================================================================
# Interact
# =============================================================================

static func interact(game, use: bool = false) -> String:
	if game == null or not is_instance_valid(game):
		return ""
	var st: Dictionary = _state(game)
	var ctx: Dictionary = _ctx(game)
	ensure_state(st)
	var p := _player(game)
	if p == null:
		return ""
	var idx := _nearest_seat(p.global_position)
	if idx == 0:
		return ""
	var jam := int(st.get("jammed_seat", 0))
	if not st.get("has_lever", false) and jam == idx and st.ware_outcome == "braced":
		return remote_lure(game, st, ctx) if use else "SEAT %d WEDGED — PLUCK THE TENSION LINE [E]" % idx
	if jam != 0 and jam != idx and not st.get("has_lever", false):
		if use:
			game._sound("refuse", 1.0, -16.0)
		return "YOUR WEDGE IS ALREADY IN SEAT %d." % jam
	if use:
		if bool(st.get("has_lever", false)):
			game._sound("refuse", 1.0, -16.0)
			return "THE CRANK IS GONE — THE SEATS HAVE ALREADY RISEN."
		if jam == idx:
			game._sound("refuse", 1.0, -16.0)
			return "SEAT %d IS ALREADY WEDGED." % idx
		st["jammed_seat"] = idx
		_sync_wedges(game, st, ctx)
		if game.has_method("_sound_at"):
			game._sound_at("iron_release", SEAT_POS[idx], 0.9)
		return "SEAT %d WEDGED — ITS WATCHMAN CANNOT RISE." % idx
	# Look / inspect (use = false).
	if int(st.get("jammed_seat", 0)) == idx:
		return "SEAT %d PIN — WEDGED FAST. THE MECHANISM IS BLOCKED." % idx
	if bool(st.get("has_lever", false)):
		return "SEAT %d — THE WATCHMAN HAS RISEN." % idx
	return "SEAT %d PIN — RUNS TO THE CRANK. WEDGE IT SHUT [E]." % idx


static func _nearest_seat(pos: Vector3) -> int:
	var best := 0
	var best_d := JAM_REACH
	for idx: int in JAMMABLE_SEATS:
		var d := (Vector2(pos.x, pos.z) - Vector2(SEAT_POS[idx].x, SEAT_POS[idx].z)).length()
		if d <= best_d:
			best_d = d
			best = idx
	return best


# =============================================================================
# Braced tension line (extra remote distraction)
# =============================================================================

static func remote_lure(game, st: Dictionary, ctx: Dictionary) -> String:
	ensure_state(st)
	if str(st.get("ware_outcome", "unseen")) != "braced":
		return ""
	PhysicsSandbox.emit_noise(game.noise_events, TENSION_LURE_POS, TENSION_LURE_RADIUS, TENSION_LURE_STRENGTH)
	if game.has_method("_sound_at"):
		game._sound_at("chain_strain", TENSION_LURE_POS, 1.0)
	if game.has_method("_message"):
		game._message("THE TENSION LINE SNAPS TAUT — A CRACK ECHOES ACROSS THE OSSUARY", 2.8)
	return "TENSION LINE PLUCKED — KEEPER AVUN LISTENS TO THE FAR WALL."


# =============================================================================
# Sync / helpers
# =============================================================================

static func _sync_pins(game, st: Dictionary, ctx: Dictionary) -> void:
	var highlight := str(st.get("ware_outcome", "unseen")) in ["passed", "braced"]
	var pins: Variant = ctx.get("seat_pins")
	if pins is Dictionary:
		for idx: int in JAMMABLE_SEATS:
			var pin: Variant = (pins as Dictionary).get(idx)
			if pin is Node3D and is_instance_valid(pin):
				(pin as Node3D).set_meta("highlighted", highlight)
				var glow: Variant = (pin as Node3D).get_meta("glow")
				if glow is OmniLight3D and is_instance_valid(glow):
					(glow as OmniLight3D).visible = highlight
					(glow as OmniLight3D).light_energy = 2.2 if highlight else 0.0
	ctx["seats_remote_unlocked"] = str(st.get("ware_outcome", "unseen")) == "braced"


static func _sync_wedges(game, st: Dictionary, ctx: Dictionary) -> void:
	var wedges: Variant = ctx.get("seat_wedges")
	if not wedges is Dictionary:
		return
	var jammed_seat := int(st.get("jammed_seat", 0))
	for idx: int in JAMMABLE_SEATS:
		var w: Variant = (wedges as Dictionary).get(idx)
		if w is Node3D and is_instance_valid(w):
			var inserted := jammed_seat == idx
			(w as Node3D).set_meta("inserted", inserted)
			var block: Variant = (w as Node3D).get_meta("block")
			if block is Node3D and is_instance_valid(block):
				(block as Node3D).position = Vector3(0, 0.05, 0.05) if inserted else Vector3(0, 0.12, 0.3)


static func _player(game) -> Node3D:
	if game == null or not is_instance_valid(game):
		return null
	var p: Variant = game.get("player")
	if p is Node3D and is_instance_valid(p):
		return p
	return null


static func _state(game) -> Dictionary:
	var root: Variant = game.get("level_root") if game != null else null
	if root is Node3D and is_instance_valid(root) and (root as Node3D).has_meta("court_state"):
		return (root as Node3D).get_meta("court_state")
	return {}


static func _ctx(game) -> Dictionary:
	if game == null or not is_instance_valid(game):
		return {}
	var root: Variant = game.get("level_root")
	if root is Node3D and is_instance_valid(root) and (root as Node3D).has_meta("court_ctx"):
		return (root as Node3D).get_meta("court_ctx")
	return {}
