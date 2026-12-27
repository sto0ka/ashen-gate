extends SceneTree
const Glass = preload("res://scripts/chapters/chapter_9_glass.gd")
const Rail = Glass.PARTS.rail
const Crown = Glass.PARTS.crown
const Clinic = Glass.PARTS.clinic
const Save = preload("res://scripts/save_system.gd")
var g


func _initialize():
	create_timer(180).timeout.connect(func(): quit(1))
	call_deferred("run")


func use(at: Vector3, word: String):
	g.player.position = at + Vector3.UP * .06
	g._update_prompt()
	assert(word in g.labels.prompt.text, str(g.labels.prompt.text, " instead of ", word))
	g._use()


func shoot(at: Vector3, offset: Vector3):
	g.player.position = Vector3(at.x, 0.08, at.z) + offset
	g.camera.look_at(at)
	Glass.splice(g)
	for i in 43:
		g._update_puzzles(.1)


func run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	g._load_chapter("ch9_glass", true, false)
	await physics_frame
	var st = g._state()
	shoot(Rail.SPLICE_SHUNT_W, Vector3.LEFT * 3)
	assert(st.get("rail_shunt_w", false))
	shoot(Rail.SPLICE_SHUNT_E, Vector3.RIGHT * 2.3)
	assert(st.get("rail_shunt_e", false))
	use(Rail.SEAL_POS + Vector3.BACK * 1.8, "CLAIM")
	assert(st.rail_done and Save.read_save(true).level_states.ch9_glass.rail_done)
	g.camera.rotation = Vector3.ZERO
	# Bypass the optional teller and retain useful guidance on the timed leg.
	for key in ["west", "east"]:
		use(Crown.JUNCTIONS[key].use, "SPLICE")
	shoot(Crown.JUNCTIONS.north.at, Vector3.FORWARD * 3.)
	assert(st.crown_splices.size() == 3)
	use(Crown.BREAKER_USE, "THROW")
	use(Crown.RELIQ_USE, "IDENTITY SEAL")
	assert(not st.crown_open)
	shoot(Clinic.LOCK_JUNCTION, Vector3.FORWARD * 3.)
	assert(st.clinic_lock_cut)
	use(Clinic.LATHE_USE, "COPY")
	assert(not st.clinic_done)
	use(Clinic.LATHE_USE, "AGAIN")
	assert(st.clinic_done and st.clinic_choice == "copy")
	assert(Save.read_save(true).level_states.ch9_glass.clinic_done)
	assert(Glass.guide(g, st).target == Crown.RELIQ_USE)
	use(Crown.RELIQ_USE, "SET THE IDENTITY")
	assert(st.crown_open)
	g._save_game()
	for choice in ["remember", "forgive", "hold"]:
		g._load_game()
		await physics_frame
		st = g._state()
		assert(st.crown_open and st.crown_blackout > 0.)
		var dest: Vector3 = {
			"remember": Crown.REMEMBER_USE, "forgive": Crown.FORGIVE_USE, "hold": Crown.HOLD_USE
		}[choice]
		use(dest, "[ E ]")
		assert(st.crown_done and st.crown_choice == choice)
		assert(Save.read_save(true).level_states.ch9_glass.crown_choice == choice)
		# Round the plinth first, then the exit itself.
		assert(Glass.guide(g, st).target != Glass.BREACH_EXIT)
		g.player.position = Vector3(-21, .06, -28.5)
		assert(Glass.guide(g, st).target == Glass.BREACH_EXIT)
		g._update_puzzles(.1)
		assert("parish_home" in g.story_flags and Glass.phase(st) == "free")
	g.audio_3d.stop_all()
	g.free()
	await process_frame
	print(
		"GLASS HEIST PASS: remote rail shunts, seal checkpoint, halo feeds, missing ID, mid-heist save and three endings"
	)
	quit()
