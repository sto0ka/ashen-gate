extends SceneTree

## The leviathan of XI hears the glass, comes along its own path, darkens the
## sea for a while, and goes back to its round.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Eleven = preload("res://scripts/chapters/chapter_11_cathedral.gd")
const Whale = preload("res://scripts/chapters/cathedral_whale.gd")
const Vista = preload("res://scripts/chapters/cathedral_vista.gd")
const Nave = preload("res://scripts/chapters/cathedral_nave.gd")
const Knock = preload("res://scripts/depth/knock.gd")
const Sandbox = preload("res://scripts/physics_sandbox.gd")

var g
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


## Steps until the whale is in this mode. Seconds, or INF.
func until(st: Dictionary, mode: String, limit := 60.0) -> float:
	var rt := Whale._rt(g)
	var t := 0.0
	while t < limit:
		if rt.mode == mode:
			return t
		Whale.step(g, st, .05, Vista)
		Vista.step(g, st, .05)
		t += .05
	return INF


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	TestAudio.install(g)
	var st := Registry.default_state("ch11_cathedral")
	st.descent = 1.0
	g.level_states["ch11_cathedral"] = st
	g._load_chapter("ch11_cathedral", true, false)
	for i in 2:
		await physics_frame
	st = g._state()
	var rt := Whale._rt(g)
	var v: Dictionary = Vista._resolve_runtime(g)
	var path := Vista.whale_path()
	g.noise_events.clear()

	# Small sounds and a knock on stone are nothing to it.
	Sandbox.emit_noise(g.noise_events, Vector3.ZERO, 14.0, 1.5)
	g.noise_events.back()["on"] = "stone"
	check(until(st, "coming", 2.0) == INF, "ordinary noise does not call it")

	# Four places, from wherever it is at the time.
	for spot: Array in [["glass walk", Vector3(3, .1, 34)], ["hub", Vector3(0, .1, 5)], ["works", Vector3(-38, .1, 0)], ["nave", Vector3(0, .1, -40)]]:
		g.player.global_position = spot[1]
		rt.mode = "idle"
		rt.left = 0.0
		Sandbox.emit_noise(g.noise_events, spot[1], 11.0, 1.0)
		g.noise_events.back()["on"] = "glass"
		check(until(st, "coming", 1.0) < 1.0, spot[0] + ": it hears a knock on glass")
		var before := Vista.whale_position(v)
		var took := until(st, "over", 40.0)
		check(took < 26.0, "%s: it takes %.1f s" % [spot[0], took])
		check(before.distance_to(Vista.whale_position(v)) > 1.0, "it moved")
		var head := Vista.whale_position(v)
		var away := Vector2(head.x - spot[1].x, head.z - spot[1].z).length()
		check(away < 36.0, "%s: it hangs %.1f m away" % [spot[0], away])
		print("%s: %.1f s, head %s" % [spot[0], took, head])
		check(until(st, "idle", 12.0) < 12.0, spot[0] + ": it leaves again")
		check(rt.left > 0.0, "and rests")

	# Resting, it answers a knock once from far off and stays where it is.
	rt.mode = "idle"
	rt.left = 20.0
	for i in 2:
		Sandbox.emit_noise(g.noise_events, Vector3.ZERO, 11.0, 1.0)
		g.noise_events.back()["on"] = "glass"
		Whale.step(g, st, .05, Vista)
		check(rt.answered and rt.mode == "idle", "it answers and rests on")

	# A real knock, on every pane within reach of the walk and the hub.
	for pane: Array in [["the walk, west", Vector3(-2.6, .06, 34), Vector3(-4.06, 1.6, 34)], ["the walk, east", Vector3(2.6, .06, 24), Vector3(4.06, 1.6, 24)],
			["the bell", Vector3(2.4, .06, 45), Vector3(4, 1.6, 45)], ["the bell's hatch side", Vector3(-2.4, .06, 47), Vector3(-4, 1.6, 47)],
			["beside the walk", Vector3(9, .06, 12.6), Vector3(9, 1.6, 14)], ["the floor", Vector3(0, .06, 30), Vector3(0, 0, 30.5)]]:
		g.noise_events.clear()
		g.player.global_position = pane[1]
		g.player.rotation = Vector3.ZERO
		g.head.rotation = Vector3.ZERO
		g.camera.look_at(pane[2])
		Knock._rt(g).time += 2.0
		check(Knock.press(g), pane[0] + " can be knocked on")
		g.camera.rotation = Vector3.ZERO
		var on := "" if g.noise_events.is_empty() else str(g.noise_events.back().get("on", ""))
		check(on == ("stone" if pane[0] == "the floor" else "glass"), "%s sounds like '%s'" % [pane[0], on])
		if on == "glass":
			rt.mode = "idle"
			rt.left = 0.0
			check(until(st, "coming", 1.0) < 1.0, pane[0] + " calls it")
	until(st, "over", 40.0)
	until(st, "idle", 12.0)

	# Dark while it is there, and exactly as bright as before afterwards.
	for i in 60:
		Whale.step(g, st, .05, Vista)
	var env: Environment = g.world_env
	var ambient: float = env.ambient_light_energy
	var exposure: float = env.tonemap_exposure
	check(is_equal_approx(ambient, rt.ambient) and is_equal_approx(exposure, rt.exposure), "the light comes back")
	rt.left = 0.0
	g.player.global_position = Vector3(-33, .1, 0)
	Sandbox.emit_noise(g.noise_events, Vector3(-33, 0, 0), 20.0, 2.0)
	until(st, "over", 40.0)
	var held := 0
	for enemy in g.enemies:
		held += int(float(enemy.get_meta("stagger", 0.0)) > 3.0)
	check(held >= 2, "the Hollow's people look up: %d" % held)
	for i in 50:
		Whale.step(g, st, .05, Vista)
	check(env.ambient_light_energy < ambient * .5, "the sea is dark")

	# The sea in the nave holds off, and only from a calm.
	st.cathedral_stops = ["moon"]
	var nave := Nave.runtime(g)
	nave.surge_t = 1.0
	rt.left = 8.0
	for i in 40:
		Nave._step_surge(g, st, nave, .05)
	check(is_equal_approx(nave.surge_t, 1.0), "the surge waits")
	nave.surge_t = Nave.SURGE_IDLE + .5
	Nave._step_surge(g, st, nave, .05)
	check(nave.surge_t > Nave.SURGE_IDLE + .5, "a surge already on its way comes")
	until(st, "idle", 12.0)
	nave.surge_t = 1.0
	Nave._step_surge(g, st, nave, .05)
	check(nave.surge_t > 1.0, "and the sea moves again")

	# One page, once.
	var pages: Array = g.journal_entries.filter(func(e): return e.id == "cathedral_whale")
	check(pages.size() == 1, "one journal page, not %d" % pages.size())
	# Its body never bends sharply however it is hurried: no jump between steps.
	rt.mode = "idle"
	rt.left = 0.0
	Sandbox.emit_noise(g.noise_events, Vector3.ZERO, 20.0, 2.0)
	var last := Vista.whale_arc(v)
	var most := 0.0
	for i in 500:
		Whale.step(g, st, .05, Vista)
		Vista.step(g, st, .05)
		var now := Vista.whale_arc(v)
		var moved := fposmod(now - last, path)
		most = maxf(most, moved if moved < path * .5 else path - moved)
		last = now
	check(most < 2.4, "never faster than it could swim: %.2f m a step" % most)
	print("CATHEDRAL WHALE ", "FAIL" if failures else "PASS", ": ", failures, " failures, path %.0f m" % path)
	g.audio_3d.stop_all()
	g.free()
	quit(1 if failures else 0)
