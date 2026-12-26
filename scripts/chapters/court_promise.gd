extends RefCounted

## Chapter I, "The promise": Torin said he would be at the gearbox and that he would
## remember. This module stages his empty camp, the walk with whatever he chose to
## carry, and the reunion before the siege.
##
## The rhyme answer decides what he brings: the slate (chalk), his bowl (hum), or
## only his own boot (silence, or never asked). Everything here is optional and
## visual. It never writes puzzle, siege, NPC or lock state, and it hands Torin back
## to the Court as soon as the portcullis starts to move.
##
## Wiring: build() after the Court's actors exist, step() from the Court tick, and
## interact() before the generic inscription and NPC interactions in main.gd.
## Durable keys are all read with defaults, so older saves need no migration.

const L = preload("res://scripts/level_builder.gd")
const Rhyme = preload("res://scripts/torin_rhyme.gd")

const CHALK := "chalk"
const HUM := "hum"
const SILENCE := "silence"

const KEY_ATTEMPT := "court_promise_attempt"      # overheard the failed rhyme
const KEY_MET := "court_promise_met"              # reunion acknowledged
const KEY_WET_FIRST := "court_promise_wet_first"  # the ram was charged at the reunion
const KEY_PRESSURE := "court_promise_pressure"    # noticed the water after a dry reunion
const KEY_TAPS := "court_promise_taps"            # taps given on the bowl, 0 to 3
const KEY_AID := "court_promise_aid"              # looked at / joined in what he worked out
const KEY_HAND := "court_promise_hand"            # the last small thing at the seated crank
const KEY_CAMP := "court_promise_camp"            # checked his empty place

const META := "court_promise"
const GROUP := "court_promise"
const GEARBOX := Vector3(-5.0, 0.0, -15.8)
const SOCKET := Vector3(-5.8, 0.0, -16.9)
const CAMP := Vector3(6.2, 0.0, 25.6)
const BOWL := Vector3(5.2, 0.05, 25.6)
const RAM_TOP := Vector3(-7.8, 2.8, -17.6)
const REACH := 3.0
const TAPS := 3
## One ram stroke. Torin's hand is up from CUE until the rod drops at KICK.
const PERIOD := 4.0
const CUE := 2.4
const KICK := 3.4
const TAP_TIMES := [0.6, 1.4]

const LINES := {
	"attempt_chalk": ["Crown that willed it... Agna. Then a square. Then— no. Read it again.", 4.6],
	"attempt_hum": ["(Two notes from the gearbox. A wrong third. He starts over.)", 4.0],
	"attempt_silence": ["Moon that saw it. Crown that... crown. No. Start from the moon.", 4.4],
	"met_dry": ["Square hole. I've kept my hand in it. So I'd know what was missing.", 4.6],
	"met_wet": ["Kept my hand in the socket, so I'd know why I came. She's pushing back. When my hand goes up, stay off the ram.", 6.4],
	"met_seated": ["That's what the hole was for. I kept a hand in it. So I'd know.", 4.4],
	"pressure": ["Feel that? Water's up. When my hand goes up, stay off the ram.", 4.2],
	"aid_chalk": ["Her name first. Then the shape. I was afraid I'd only manage the one.", 4.6],
	"aid_hum_dry": ["I'll tap. You turn. That way one of us knows where we are.", 4.2],
	"aid_hum_wet": ["Turn while I'm tapping. When I stop, she kicks.", 3.8],
	"aid_silence": ["Boot's in the teeth. Slipped once. Hasn't since. Worked that out myself.", 4.6],
	"hand_chalk": ["That's three of us on it, then.", 3.2],
	"hand_hum": ["(He hums two notes, and leaves room for yours.)", 3.4],
	"hand_silence": ["Cold foot. Good. I'll know I'm standing here.", 3.6],
}

const CAMP_NOTES := {
	CHALK: "The bowl is full and cold. The easel is empty. He took the slate.",
	HUM: "A wet ring where his bowl stood. He took it with him.",
	SILENCE: "The bowl is full and cold. He got two lines onto the slate by himself. A cut bootlace lies beside it.",
}
const JOURNAL := {
	CHALK: "Torin carried the slate to the gearbox. Under Agna’s name he had drawn the crank, so he would know it when he saw it.",
	HUM: "Torin carried his bowl to the gearbox. I tapped three times. He took up the beat and kept it.",
	SILENCE: "Torin reached the gearbox alone and wedged his boot under the ratchet. It holds. Nobody told him how.",
}


# --- Reads --------------------------------------------------------------------

static func route(game) -> String:
	match Rhyme.choice(game):
		Rhyme.CHALKED:
			return CHALK
		Rhyme.HUMMED:
			return HUM
	return SILENCE


static func _ctx(game) -> Dictionary:
	var root: Variant = game.get("level_root")
	if root is Node3D and is_instance_valid(root) and (root as Node3D).has_meta(META):
		return (root as Node3D).get_meta(META)
	return {}


static func _flag(st: Dictionary, key: String) -> bool:
	return bool(st.get(key, false))


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _torin(c: Dictionary) -> Node3D:
	var entry: Variant = (c.court as Dictionary).get("torin_entry")
	if not entry is Dictionary:
		return null
	var node: Variant = (entry as Dictionary).get("node")
	return node if is_instance_valid(node) and node is Node3D else null


## From the first grind of the gears on, Torin belongs to the Court's siege.
static func _siege(game, st: Dictionary) -> bool:
	if int(st.get("siege_stage", 0)) > 0 or _flag(st, "gate_open") or _flag(st, "torin_hollowed"):
		return true
	var d: Variant = game.get("story_director")
	if not is_instance_valid(d):
		return false
	return d.is_sequence_running("ch1_court/north_portcullis") or d.is_sequence_completed("ch1_court/north_portcullis")


## He leaves only once the crank is found, so `gone` implies the ossuary is done.
static func _gone(st: Dictionary, torin: Node3D) -> bool:
	return torin != null and (_flag(st, "has_lever") or _flag(st, "torin_hollowed")) \
		and _flat(torin.global_position, CAMP) > 4.0


static func _settled(st: Dictionary, torin: Node3D) -> bool:
	return _gone(st, torin) and _flat(torin.global_position, GEARBOX) < 0.25


# --- Build --------------------------------------------------------------------

static func build(game, root: Node3D, st: Dictionary, ctx: Dictionary) -> void:
	if root.has_meta(META):
		return
	var m: Dictionary = game.mats
	var chalk: Material = game._material(Rhyme.CHALK)
	var set_root := Node3D.new()
	set_root.name = META
	root.add_child(set_root)
	var c := {
		"court": ctx, "root": set_root, "t": 0.0, "near_t": 0.0, "wait": 0.0, "glance": 0.0,
		"pending": "", "ready": false, "handed_over": false,
	}
	c["props"] = {
		CHALK: _slate_props(set_root, m, chalk),
		HUM: _bowl_props(set_root, m),
		SILENCE: _boot_props(set_root, m),
	}
	_camp_traces(set_root, m, c)
	var rod := L.cylinder(set_root, "ram_rod", RAM_TOP, 0.16, 0.9, m.iron, false, 10)
	L.cylinder(rod, "ram_rod_cap", Vector3(0, 0.48, 0), 0.26, 0.1, m.brass, false, 10)
	c["rod"] = rod
	root.set_meta(META, c)
	_listen(game, set_root, st, c)
	_refresh(game, st, c, 0.0)


static func _xf(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_euler(rot), pos)


static func _prop(parent: Node3D, prop_name: String, rest: Transform3D, used: Transform3D, carry: Vector3) -> Dictionary:
	var node := Node3D.new()
	node.name = prop_name
	node.visible = false
	node.transform = rest
	parent.add_child(node)
	return {"node": node, "rest": rest, "used": used, "carry": carry, "when": "seated"}


# Chalk: the slate from camp, back turned until he shows it, and a timber prop.
# Evidence sits west of the pedestal, where Torin does not stand in front of it.
static func _slate_props(parent: Node3D, m: Dictionary, chalk: Material) -> Array:
	var at := Vector3(-6.25, 0.36, -15.95)
	var slate := _prop(parent, "promise_slate", _xf(at, Vector3(0.2, PI, 0)), _xf(at, Vector3(-0.2, 0, 0)), Vector3(0.1, 1.0, -0.36))
	slate.when = "aid"
	var n: Node3D = slate.node
	L.box(n, "slate_board", Vector3.ZERO, Vector3(0.95, 0.62, 0.05), m.dark, false)
	var agna := Label3D.new()
	agna.name = "slate_name"
	agna.text = "AGNA"
	agna.font_size = 40
	agna.pixel_size = 0.0036
	agna.modulate = Rhyme.CHALK
	agna.outline_size = 0
	agna.double_sided = false
	agna.position = Vector3(0, 0.18, 0.032)
	n.add_child(agna)
	# The crank, drawn as he understood it: a square, an arm, a grip.
	var drawing := Node3D.new()
	drawing.name = "slate_crank"
	n.add_child(drawing)
	for s: float in [-1.0, 1.0]:
		L.box(drawing, "square", Vector3(-0.2 + s * 0.06, -0.12, 0.03), Vector3(0.012, 0.13, 0.006), chalk, false)
		L.box(drawing, "square", Vector3(-0.2, -0.12 + s * 0.06, 0.03), Vector3(0.13, 0.012, 0.006), chalk, false)
	L.box(drawing, "arm", Vector3(0.03, -0.12, 0.03), Vector3(0.33, 0.014, 0.006), chalk, false)
	L.box(drawing, "grip", Vector3(0.2, -0.07, 0.03), Vector3(0.014, 0.12, 0.006), chalk, false)
	var brace := _prop(parent, "promise_brace", _xf(Vector3(-6.2, 0.06, -15.7), Vector3(0, 0.12, PI * 0.5)),
		_xf(Vector3(-5.9, 0.66, -16.4), Vector3(-0.16, 0, 0.06)), Vector3(-0.3, 0.85, -0.1))
	L.box(brace.node, "brace_timber", Vector3.ZERO, Vector3(0.1, 1.3, 0.1), m.timber, false)
	var palms := Node3D.new()
	palms.name = "chalk_palms"
	palms.visible = false
	brace.node.add_child(palms)
	for y: float in [0.12, 0.36]:
		L.box(palms, "palm", Vector3(0, y, 0.052), Vector3(0.075, 0.09, 0.004), chalk, false)
		for i in 4:
			L.box(palms, "finger", Vector3(-0.03 + i * 0.02, y + 0.075, 0.052), Vector3(0.012, 0.05, 0.004), chalk, false)
	return [slate, brace]


# Hum: his bowl, upside down, and the spoon he beats it with.
static func _bowl_props(parent: Node3D, m: Dictionary) -> Array:
	var at := _xf(Vector3(-4.35, 0.05, -15.5))
	var bowl := _prop(parent, "promise_bowl", at, at, Vector3(0.28, 0.95, -0.2))
	L.cylinder(bowl.node, "bowl", Vector3.ZERO, 0.16, 0.1, m.clay, false, 10)
	L.cylinder(bowl.node, "bowl_foot", Vector3(0, 0.06, 0), 0.08, 0.03, m.clay, false, 10)
	var spoon := Node3D.new()
	spoon.name = "spoon"
	spoon.position = Vector3(0.2, 0.05, 0)
	bowl.node.add_child(spoon)
	L.box(spoon, "spoon_stem", Vector3(-0.09, 0.03, 0), Vector3(0.26, 0.018, 0.022), m.iron, false)
	return [bowl]


# Silence: his own boot, jammed under the ratchet.
static func _boot_props(parent: Node3D, m: Dictionary) -> Array:
	var ratchet := _prop(parent, "promise_ratchet", Transform3D.IDENTITY, Transform3D.IDENTITY, Vector3.ZERO)
	ratchet["fixed"] = true
	var wheel := L.cylinder(ratchet.node, "ratchet_wheel", Vector3(-6.2, 0.46, -16.45), 0.24, 0.07, m.brass, false, 12)
	wheel.rotation.x = PI * 0.5
	for i in 8:
		var a := TAU * i / 8.0
		var tooth := L.box(ratchet.node, "ratchet_tooth", Vector3(-6.2 + cos(a) * 0.26, 0.46 + sin(a) * 0.26, -16.45), Vector3(0.07, 0.07, 0.07), m.iron, false)
		tooth.rotation.z = a
	var boot := _prop(parent, "promise_boot", _xf(Vector3(-6.3, 0.05, -16.18), Vector3(0.22, 0, 0)),
		_xf(Vector3(-6.3, 0.05, -16.24), Vector3(0.3, 0, 0)), Vector3.ZERO)
	boot["worn"] = true
	L.box(boot.node, "boot_sole", Vector3(0, 0.02, 0), Vector3(0.12, 0.05, 0.32), m.dark, false)
	L.box(boot.node, "boot_foot", Vector3(0, 0.09, -0.02), Vector3(0.11, 0.1, 0.27), m.timber, false)
	L.box(boot.node, "boot_shaft", Vector3(0, 0.23, 0.09), Vector3(0.12, 0.24, 0.13), m.timber, false)
	var lace := L.box(boot.node, "boot_strap", Vector3(0, 0.14, 0.02), Vector3(0.135, 0.035, 0.2), m.brass, false)
	lace.visible = false
	return [ratchet, boot]


static func _camp_traces(parent: Node3D, m: Dictionary, c: Dictionary) -> void:
	var traces := {}
	for id: String in [CHALK, HUM, SILENCE]:
		var holder := Node3D.new()
		holder.name = "camp_trace_" + id
		holder.visible = false
		parent.add_child(holder)
		traces[id] = holder
	for id: String in [CHALK, SILENCE]:
		L.cylinder(traces[id], "cold_broth", BOWL + Vector3.UP * 0.052, 0.135, 0.008, m.water, false, 10)
	L.cylinder(traces[HUM], "bowl_ring", Vector3(BOWL.x, 0.006, BOWL.z), 0.17, 0.006, m.water, false, 14)
	var words := Label3D.new()
	words.name = "torin_hand"
	words.text = "One for the moon\nOne for the"
	words.font_size = 26
	words.pixel_size = 0.0028
	words.modulate = Color(Rhyme.CHALK, 0.7)
	words.outline_size = 0
	words.position = Rhyme.SLATE + Vector3(-0.08, 0.98, 0.078)
	words.rotation = Vector3(-0.18, 0, 0.07)
	traces[SILENCE].add_child(words)
	var lace := L.box(traces[SILENCE], "cut_bootlace", Vector3(5.45, 0.012, 25.3), Vector3(0.34, 0.012, 0.018), m.timber, false)
	lace.rotation.y = 0.6
	c["traces"] = traces


## A beat counts as heard only when its line ran to the end.
static func _listen(game, set_root: Node3D, st: Dictionary, c: Dictionary) -> void:
	var narrative: Object = game.narrative
	var heard := func(id: String, interrupted: bool) -> void:
		if str(c.pending).is_empty() or id != "c1.tor.promise_" + str(c.pending):
			return
		var beat: String = c.pending
		c.pending = ""
		c.wait = 2.5
		if interrupted:
			return
		if beat.begins_with("attempt"):
			st[KEY_ATTEMPT] = true
		elif beat.begins_with("met"):
			_meet(st, bool(c.get("pending_wet", false)))
		elif beat == "pressure":
			st[KEY_PRESSURE] = true
	narrative.line_finished.connect(heard)
	set_root.tree_exiting.connect(func() -> void:
		if is_instance_valid(narrative) and narrative.line_finished.is_connected(heard):
			narrative.line_finished.disconnect(heard), CONNECT_ONE_SHOT)


static func _meet(st: Dictionary, wet: bool) -> void:
	if _flag(st, KEY_MET):
		return
	st[KEY_MET] = true
	st[KEY_WET_FIRST] = wet
	if wet:
		st[KEY_PRESSURE] = true


# --- Step ---------------------------------------------------------------------

static func step(game, st: Dictionary, _court_ctx: Dictionary, delta: float) -> void:
	var c := _ctx(game)
	if c.is_empty():
		return
	c.t = float(c.t) + delta
	c.wait = maxf(0.0, float(c.wait) - delta)
	c.glance = maxf(0.0, float(c.glance) - delta)
	_refresh(game, st, c, delta)
	var torin := _torin(c)
	if _siege(game, st):
		if not bool(c.handed_over):
			c.handed_over = true
			c.pending = ""
			game.narrative.cancel_group(GROUP)
		return
	if not _settled(st, torin):
		return
	_pose(game, st, c, torin, delta)
	_ram(game, st, c, delta)
	_speak_when_quiet(game, st, c, torin, delta)


static func _refresh(game, st: Dictionary, c: Dictionary, delta: float) -> void:
	var torin := _torin(c)
	var gone := _gone(st, torin)
	var settled := _settled(st, torin)
	var picked := route(game)
	for id: String in c.traces:
		(c.traces[id] as Node3D).visible = gone and id == picked
	if gone:
		_empty_camp(game.level_root, picked)
	var seated := _flag(st, "lever_inserted")
	var aid := _flag(st, KEY_AID)
	for id: String in c.props:
		for prop: Dictionary in c.props[id]:
			var node: Node3D = prop.node
			var was_shown := node.visible
			node.visible = gone and id == picked and (settled or not (prop.has("worn") or prop.has("fixed")))
			if not node.visible or prop.has("fixed"):
				continue
			var held: Transform3D = torin.global_transform * _xf(prop.carry)
			if not settled:
				node.global_transform = held
				continue
			var used: bool = aid if prop.when == "aid" else seated
			var target: Transform3D = prop.used if used else prop.rest
			if not bool(c.ready):
				node.transform = target
			else:
				if not was_shown:
					node.global_transform = held
				node.transform = node.transform.interpolate_with(target, 1.0 - exp(-delta * 5.0))
	# A load that finds him already there snaps the props into place.
	if delta > 0.0 or settled:
		c.ready = true
	var hand := _flag(st, KEY_HAND)
	(c.props[CHALK][1].node.get_node("chalk_palms") as Node3D).visible = hand
	(c.props[SILENCE][1].node.get_node("boot_strap") as Node3D).visible = hand


# The rhyme module owns the slate's text; only visibility changes here.
static func _empty_camp(root: Node3D, picked: String) -> void:
	if picked == CHALK:
		for part: String in ["slate_board", "slate_chalk", "chalk_stub"]:
			var node := root.get_node_or_null("torin_rhyme_slate/" + part) as Node3D
			if node != null:
				node.visible = false
	elif picked == HUM:
		var bowl := root.get_node_or_null("camp_bowl") as Node3D
		if bowl != null:
			bowl.visible = false


static func _phase(c: Dictionary) -> float:
	return fposmod(float(c.t), PERIOD)


static func _pose(game, st: Dictionary, c: Dictionary, torin: Node3D, delta: float) -> void:
	var rig: Variant = c.court.torin_entry.get("rig")
	if not is_instance_valid(rig):
		return
	# A hand in the empty socket. Once the ram is charged he lifts it before each stroke.
	var gesture := "unlock"
	var phase := _phase(c)
	if _flag(st, "cistern_raised") and phase >= CUE and phase < KICK:
		gesture = "beckon"
	elif _flag(st, "lever_inserted") and route(game) == SILENCE:
		gesture = "kneel"
	if str(rig.get_meta("gesture", "")) != gesture:
		rig.set_meta("gesture", gesture)
	var look: Vector3 = game.player.global_position if float(c.glance) > 0.0 else SOCKET
	var to := look - torin.global_position
	if Vector2(to.x, to.z).length() > 0.1:
		torin.rotation.y = lerp_angle(torin.rotation.y, atan2(-to.x, -to.z), minf(1.0, delta * 4.0))


static func _ram(game, st: Dictionary, c: Dictionary, delta: float) -> void:
	var phase := _phase(c)
	var before := fposmod(phase - delta, PERIOD)
	var near := _flat(game.player.global_position, GEARBOX) < 10.0
	var wet := _flag(st, "cistern_raised")
	var rod: Node3D = c.rod
	var lift := 0.0
	if wet:
		lift = 0.42 * smoothstep(0.0, KICK, phase) * (1.0 - smoothstep(KICK, KICK + 0.12, phase))
		if near and before < KICK and phase >= KICK:
			game._sound_at("hit", RAM_TOP, 0.5)
	rod.position.y = RAM_TOP.y + lift
	# On the hummed route he keeps the beat, and rests through the stroke.
	if route(game) != HUM:
		return
	var spoon := c.props[HUM][0].node.get_node("spoon") as Node3D
	var swing := 0.0
	if _flag(st, KEY_AID):
		for at: float in TAP_TIMES:
			swing = maxf(swing, 1.0 - clampf(absf(phase - at) / 0.22, 0.0, 1.0))
			if near and before < at and phase >= at:
				game._sound_at("key_turn", (spoon.get_parent() as Node3D).global_position, 1.5)
	spoon.rotation.z = -0.55 * swing


static func _quiet(game, c: Dictionary) -> bool:
	if not str(c.pending).is_empty() or float(c.wait) > 0.0 or game.hp <= 0 or game.narrative.is_busy():
		return false
	for enemy: Variant in game.enemies:
		if is_instance_valid(enemy) and enemy.global_position.distance_to(game.player.global_position) < 12.0:
			return false
	return true


static func _speak_when_quiet(game, st: Dictionary, c: Dictionary, torin: Node3D, delta: float) -> void:
	var p: Vector3 = game.player.global_position
	var gap := _flat(p, torin.global_position)
	var in_court := absf(p.x) < 10.0 and p.z > -19.0 and p.z < 16.0 and absf(p.y) < 1.5
	c.near_t = float(c.near_t) + delta if in_court and gap < 5.5 else 0.0
	if not in_court or not _quiet(game, c):
		return
	var wet := _flag(st, "cistern_raised")
	if not _flag(st, KEY_MET):
		if gap < 5.5:
			# Leave the hand in the socket alone for a moment first.
			if float(c.near_t) >= 0.8:
				c["pending_wet"] = wet
				var beat := "met_seated" if _flag(st, "lever_inserted") else "met_wet" if wet else "met_dry"
				_beat(game, c, torin, beat)
		elif gap > 6.5 and gap < 24.0 and not _flag(st, KEY_ATTEMPT):
			_beat(game, c, torin, "attempt_" + route(game))
	elif wet and gap < 6.0 and not _flag(st, KEY_PRESSURE):
		_beat(game, c, torin, "pressure")


static func _beat(game, c: Dictionary, torin: Node3D, beat: String) -> void:
	c.pending = beat
	if not _say(game, torin, beat):
		c.pending = ""
		c.wait = 2.5


static func _say(game, torin: Node3D, beat: String) -> bool:
	var spec: Array = LINES[beat]
	return game.narrative.submit_line({"id": "c1.tor.promise_" + beat, "group_id": GROUP, "speaker_id": "torin",
		"line": spec[0], "duration": spec[1], "world_origin": torin.global_position + Vector3.UP * 1.6})


# --- Interaction --------------------------------------------------------------

## Returns the prompt, or "" when Torin, the lock or the crank should have the key.
static func interact(game, use := false) -> String:
	if game.chapter_id != "ch1_court" or game.hp <= 0:
		return ""
	var c := _ctx(game)
	if c.is_empty():
		return ""
	var st: Dictionary = game._state()
	var torin := _torin(c)
	var p: Vector3 = game.player.global_position
	if not _gone(st, torin) or _siege(game, st) or game._find_unpick_lock() != null:
		return ""
	if _flat(p, BOWL) < 1.7 and absf(p.y) < 1.5:
		return _check_camp(game, st, use)
	if not _settled(st, torin) or absf(p.y) > 1.5 or p.x < -6.3 or _flat(p, torin.global_position) > REACH:
		return ""
	var gearbox: Variant = game.switch_node
	if is_instance_valid(gearbox) and p.distance_to(gearbox.global_position + Vector3.UP * 1.2) < 2.8:
		return ""
	if not _flag(st, KEY_AID):
		return _aid(game, st, c, torin, use)
	if _flag(st, "lever_inserted") and not _flag(st, KEY_HAND):
		return _hand(game, st, c, torin, use)
	return ""


static func _check_camp(game, st: Dictionary, use: bool) -> String:
	if _flag(st, KEY_CAMP):
		return ""
	if use:
		st[KEY_CAMP] = true
		game._message(CAMP_NOTES[route(game)], 4.5)
	return "[ E ] CHECK TORIN’S PLACE"


static func _aid(game, st: Dictionary, c: Dictionary, torin: Node3D, use: bool) -> String:
	var picked := route(game)
	var taps := int(st.get(KEY_TAPS, 0))
	var prompt := "[ E ] ASK TO SEE THE SLATE"
	if picked == HUM:
		prompt = "[ E ] TAP THE BOWL  •  %d OF %d" % [taps, TAPS]
	elif picked == SILENCE:
		prompt = "[ E ] LOOK AT WHAT HE WEDGED UNDER THE RATCHET"
	if not use:
		return prompt
	c.glance = 3.0
	var wet := _flag(st, "cistern_raised")
	_meet(st, wet)
	var beat := "aid_" + picked
	if picked == HUM:
		taps += 1
		st[KEY_TAPS] = taps
		game._sound_at("key_turn", c.props[HUM][0].node.global_position, 1.5)
		if taps < TAPS:
			return prompt
		beat += "_wet" if wet else "_dry"
	else:
		game._sound_at("pickup", torin.global_position + Vector3.UP, 0.7)
	st[KEY_AID] = true
	_say(game, torin, beat)
	game._story_event("court_promise_kept", "I’LL REMEMBER", JOURNAL[picked])
	return prompt


static func _hand(game, st: Dictionary, c: Dictionary, torin: Node3D, use: bool) -> String:
	var picked := route(game)
	if use:
		st[KEY_HAND] = true
		c.glance = 4.0
		game._sound_at("key_turn", torin.global_position + Vector3.UP, 0.8)
		_say(game, torin, "hand_" + picked)
	return {
		CHALK: "[ E ] SET YOUR HAND BESIDE HIS ON THE BRACE",
		HUM: "[ E ] HUM IT WITH HIM",
		SILENCE: "[ E ] PULL THE BOOT STRAP TIGHT",
	}[picked]
