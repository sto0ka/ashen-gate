extends RefCounted

## XI. The thing that swims round Merrow can hear. Knock on the glass, or make
## any great noise, and it leaves its round to come and see. While it hangs
## over you its shadow covers everything: soldiers of the Hollow stop and look
## up, and the sea in the nave waits for it to go by.
##
## It never leaves the path cathedral_vista.gd laid out for it. It only swims
## that path faster and lingers, so it cannot touch a wall.
const S = preload("res://scripts/chapters/cathedral_crossing.gd")
const L = preload("res://scripts/level_builder.gd")

const META := &"cathedral_whale"
const LOUD := 2.0
## Head past the listener, so its middle ends up overhead.
const LEAD := 9.0
const FAST := 5.2
const SLOW := .16
const LINGER := 8.0
const REST := 30.0
## How long after a stop is drawn she is heard, far off, on the walk to the next.
const PASSING := 7.0
const HUSH := 26.0
const AMBIENT := .34
## Under glass the whole sea dims. Indoors the lamps still have to do.
const EXPOSURE := .46
const EXPOSURE_INDOORS := .8


static func build(game, root: Node3D) -> void:
	root.set_meta(META, {"mode": "idle", "left": 0.0, "target": 0.0, "dark": 0.0, "last": {}, "ring": 0.0})
	L.box(root, "glass_notice", Vector3(3.93, 1.72, 34.0), Vector3(.08, .74, 2.4), game.mats.dark, false)
	S.sign_at(root, Vector3(3.87, 1.72, 34.0), "DO NOT KNOCK\nON THE GLASS.\nSHE THINKS IT'S FOR HER.", -PI * .5, .0034)


static func _rt(game) -> Dictionary:
	var root: Node = game.level_root
	return root.get_meta(META) if is_instance_valid(root) and root.has_meta(META) else {}


## The glass walk and the crossing, where there is nothing between you and it.
static func _under_glass(p: Vector3) -> bool:
	return absf(p.x) < 14.5 and p.z > -14.5


## True while it is overhead.
static func overhead(game) -> bool:
	return str(_rt(game).get("mode", "")) == "over"


static func step(game, st: Dictionary, delta: float, vista: Script) -> void:
	var rt := _rt(game)
	if rt.is_empty():
		return
	var v: Dictionary = vista._resolve_runtime(game)
	if v.is_empty():
		return
	var env: Environment = game.world_env
	if not rt.has("ambient"):
		rt.ambient = env.ambient_light_energy
		rt.exposure = env.tonemap_exposure
	rt.left = maxf(0.0, float(rt.left) - delta)
	var stops: int = (st.get("cathedral_stops", []) as Array).size()
	if stops != int(rt.get("stops", stops)):
		rt.passing = PASSING
	rt.stops = stops
	if float(rt.get("passing", 0.0)) > 0.0:
		rt.passing = float(rt.passing) - delta
		if float(rt.passing) <= 0.0 and str(rt.mode) == "idle":
			var ear: Vector3 = game.player.global_position
			game._sound_at("whale_call", ear + (vista.whale_position(v) - ear).limit_length(14.0), .6, -15.0)
	var here: Vector3 = game.player.global_position
	var speed := 1.0
	match str(rt.mode):
		"idle":
			var called := _heard(game, rt)
			if called and float(rt.left) > 0.0 and not rt.get("answered", false):
				# Still resting: it answers from far off, once, and does not come.
				rt.answered = true
				game._sound_at("whale_call", vista.whale_position(v), .55)
				game._message("A LONG WAY OFF, SOMETHING ANSWERS", 2.6)
			elif called and float(rt.left) <= 0.0:
				rt.answered = false
				rt.mode = "coming"
				rt.target = vista.nearest_arc(here) + LEAD
				rt.ring = 1.6
				game._message("SOMETHING VERY LARGE HEARD THAT", 3.0)
		"coming":
			_heard(game, rt)
			if float(rt.ring) > 0.0:
				rt.ring = float(rt.ring) - delta
				if float(rt.ring) <= 0.0:
					game._sound_at("whale_call", vista.whale_position(v), 1.0)
			var ahead := fposmod(float(rt.target) - vista.whale_arc(v), vista.whale_path())
			speed = clampf(ahead / 9.0, .8, FAST)
			# Overshooting wraps round to almost a whole lap.
			if ahead < 1.0 or ahead > vista.whale_path() - 6.0:
				_arrive(game, st, rt, v, vista)
		"over":
			_heard(game, rt)
			speed = SLOW
			if float(rt.left) <= 0.0:
				rt.mode = "idle"
				rt.left = REST
				game._sound_at("whale_call", vista.whale_position(v), .8)
	v.whale_time = float(v.get("whale_time", 0.0)) + delta * (speed - 1.0)
	# The tail works harder, but never like a fish's.
	v.whale_swim = float(v.get("whale_swim", 0.0)) + delta * (clampf(speed, .6, 2.1) - 1.0)
	rt.dark = move_toward(float(rt.dark), 1.0 if rt.mode == "over" else 0.0, delta / 1.8)
	var k := smoothstep(0.0, 1.0, float(rt.dark))
	env.ambient_light_energy = lerpf(rt.ambient, float(rt.ambient) * AMBIENT, k)
	rt.shade = move_toward(float(rt.get("shade", EXPOSURE)), EXPOSURE if _under_glass(here) else EXPOSURE_INDOORS, delta * .25)
	env.tonemap_exposure = lerpf(rt.exposure, float(rt.exposure) * float(rt.shade), k)


static func _arrive(game, st: Dictionary, rt: Dictionary, v: Dictionary, vista: Script) -> void:
	rt.mode = "over"
	rt.left = LINGER
	game._sound_at("whale_call", vista.whale_position(v), 1.12)
	game.camera_shake = maxf(game.camera_shake, .05)
	game._message("THE SEA GOES DARK", 2.6)
	var here: Vector3 = game.player.global_position
	for enemy in game.enemies:
		if is_instance_valid(enemy) and not enemy.get_meta("boss", false) and enemy.global_position.distance_to(here) < HUSH:
			enemy.set_meta("pending", "")
			enemy.set_meta("windup", 0.0)
			enemy.set_meta("stagger", maxf(4.0, float(enemy.get_meta("stagger", 0.0))))
			var warning: Variant = enemy.get_meta("warning", null)
			if warning is Node3D:
				warning.hide()
	if not st.get("whale_met", false) and _under_glass(here):
		st["whale_met"] = true
		game._story_event("cathedral_whale", "SHE THINKS IT'S FOR HER",
			"I made a noise, and the light went out over the glass from one end to the other. It took me a while to see that the dark had an eye in it. She hung there looking for whoever had knocked. Nothing under her moved, not the Hollow's people either. Then she must have decided it was nobody she knew.",
			"SHE THINKS IT'S FOR HER   •   JOURNAL")


## A knock on glass, or anything loud, since the last look.
static func _heard(game, rt: Dictionary) -> bool:
	var events: Array = game.noise_events
	if events.is_empty():
		return false
	var newest: Dictionary = events.back()
	var found := false
	for i in range(events.size() - 1, -1, -1):
		var event: Dictionary = events[i]
		if is_same(event, rt.last):
			break
		if float(event.strength) >= LOUD or str(event.get("on", "")) == "glass":
			found = true
	rt.last = newest
	return found
