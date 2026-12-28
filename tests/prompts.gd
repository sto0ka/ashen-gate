extends SceneTree

## Prompts name the input the player really has, only offer what they own, and
## come when they can be read.

const Controls = preload("res://scripts/controls.gd")
const Hollow = preload("res://scripts/chapters/chapter_4_hollow.gd")
const Ware = preload("res://scripts/chapters/court_ware.gd")

var g
var failures := 0
var checks := 0


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func mount(id: String) -> Dictionary:
	g._load_chapter(id, true, false)
	await physics_frame
	return g._state()


func _run() -> void:
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	preload("res://tests/smoke.gd").TestAudio.install(g)

	# No key letters outside brackets: those can never follow a rebind or a pad.
	var bare := RegEx.create_from_string("\"[^\"]*(\\bLMB\\b(?!\\])|\\bRMB\\b(?!\\])|\\([XEGQ]\\))[^\"]*\"")
	for path in ["res://scripts/main.gd", "res://scripts/combat_systems.gd", "res://scripts/chapters/isle_witness.gd", "res://scripts/chapters/briar_duel.gd"]:
		for line: String in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			var hit := bare.search(line)
			check(hit == null, "%s: %s" % [path, line.strip_edges()])

	Controls.last_device = "pad"
	var text := Controls.format_text("GRASP  •  WHEEL TO REACH  •  [LMB] TO HURL  •  [G] TO DROP", g.settings)
	check("[RT]" in text and "[LB]" in text, "a pad reads its own buttons: " + text)
	text = Controls.format_text("CAGE ROPE — SHOOT WITH THE ARBALEST [2]", g.settings)
	check("LEFT/RIGHT" in text, "and how it changes weapon: " + text)
	Controls.last_device = "key"

	await mount("ch1_court")
	var foe := func(kind: String) -> CharacterBody3D:
		g._enemy(Vector3(0, .1, 0), kind == "executioner", "prompt_" + kind + str(g.enemies.size()), false, kind)
		return g.enemies.back()
	g.has_voltaic = false
	check(not "SHOCK" in g._enemy_reticle_hint(foe.call("executioner")), "no fork, no word of it")
	g.has_voltaic = true
	check("SHOCK [4]" in g._enemy_reticle_hint(foe.call("executioner")), "the fork is named once it is owned")
	check("[Q]" in g._enemy_reticle_hint(foe.call("acolyte")), "an acolyte says what sends its fire back")

	var st: Dictionary = g._state()
	st.ware_outcome = "unseen"
	Ware.offer(g, st, {})
	check("CRADLE" in g.message_raw, "I the lamp is pointed out: " + g.message_raw)

	st = await mount("ch10_breach")
	var man: CharacterBody3D = foe.call("shrieker")
	check("[Q]" in g._enemy_reticle_hint(man), "X the wall is a weapon")
	st.spike_kills = 1
	check(not "[Q]" in g._enemy_reticle_hint(man), "X said until it has been done once")

	g.story_flags.erase("quay_arrival")
	st = await mount("ch4_hollow")
	check(not "blue stones" in g.message_raw, "IV nothing is said under the title")
	for i in 50:
		Hollow.step(g, st, .1)
	check("blue stones" in g.message_raw, "IV the way is given once the title is gone: " + g.message_raw)

	print("PROMPTS: %d checks, %d failures" % [checks, failures])
	g.audio_3d.stop_all()
	g.free()
	await process_frame
	quit(1 if failures else 0)
