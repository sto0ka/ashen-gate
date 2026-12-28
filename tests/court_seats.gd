extends SceneTree

## Isolated tests for scripts/chapters/court_seats.gd — the "Watchmen's Rest"
## seat tactics (Ossuary, before the crank). Exercises the module against the real
## ch1_court build, then drives its static API directly with physics frozen.

const Seats = preload("res://scripts/chapters/court_seats.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	for i in 5:
		await process_frame
	game.set_physics_process(false)

	# --- Precise index mapping, verified against the live chapter source. ---
	assert(Court.WATCHMAN_SEATS[1] == Seats.SEAT_POS[2], "seat 2 must be WATCHMAN_SEATS index 1")
	assert(Court.WATCHMAN_SEATS[4] == Seats.SEAT_POS[5], "seat 5 must be WATCHMAN_SEATS index 4")
	assert(Court.SPAWNS["court_ambush_shr1"][0] == Seats.SEAT_POS[2], "seat 2 rises as court_ambush_shr1")
	assert(Court.SPAWNS["court_ambush_shr2"][0] == Seats.SEAT_POS[5], "seat 5 rises as court_ambush_shr2")
	assert(Seats.SEAT_SPAWN[2] == "court_ambush_shr1" and Seats.SEAT_SPAWN[5] == "court_ambush_shr2",
		"jammed seat -> spawn id mapping")

	var root3d: Node3D = game.level_root
	var st: Dictionary = root3d.get_meta("court_state")
	var ctx: Dictionary = root3d.get_meta("court_ctx")
	st["has_lever"] = false  # fresh approach: the crank is still seated

	Seats.build(game, root3d, st, ctx)

	# --- State defaults and pure jammed(). ---
	assert(st.get("ware_outcome") == "unseen", "ware_outcome defaults to unseen")
	assert(st.get("jammed_seat") == 0, "no seat jammed initially")
	assert(not Seats.jammed(st, 2) and not Seats.jammed(st, 5), "nothing jammed at start")
	assert(not Seats.jammed(st, 1) and not Seats.jammed(st, 3) and not Seats.jammed(st, 6),
		"only seats 2 and 5 are jammable")

	# --- Interact: physically jam ONE seat. ---
	game.player.global_position = Seats.SEAT_POS[2]
	var msg := Seats.interact(game, true)
	assert(msg != "" and Seats.jammed(st, 2), "jamming seat 2 sets the jam and returns a caption")
	assert(not Seats.jammed(st, 5), "seat 5 is unaffected by jamming seat 2")

	game.player.global_position = Seats.SEAT_POS[5]
	var refused := Seats.interact(game, true)
	assert(not Seats.jammed(st, 5), "a second seat cannot be jammed with one block")
	assert(refused.contains("ALREADY"), "second jam is refused with an explanation: " + refused)

	# Look/inspect returns a hint and does not mutate state.
	game.player.global_position = Seats.SEAT_POS[2]
	var look := Seats.interact(game, false)
	assert(look != "" and Seats.jammed(st, 2), "inspect returns a hint without clearing the jam")

	# --- Step: scrape before the crank, then silence after it is taken. ---
	game.player.global_position = Seats.CRANK_CENTER + Vector3(1.0, 0, 0)
	ctx["seats_scrape_count"] = 0
	Seats.step(game, st, ctx, 2.0)
	assert(int(ctx.get("seats_scrape_count", 0)) > 0, "seats scrape while the crank is seated")
	st["has_lever"] = true
	var after_crank := int(ctx.get("seats_scrape_count", 0))
	Seats.step(game, st, ctx, 2.0)
	assert(int(ctx.get("seats_scrape_count", 0)) == after_crank, "no scrape once the crank is taken")

	# --- Step: Avun hears a natural noise on first approach (once only). ---
	game.noise_events.clear()
	ctx["seats_lure_fired"] = false
	game.player.global_position = Seats.CRANK_CENTER + Vector3(0, 0, 1.0)
	Seats.step(game, st, ctx, 0.1)
	assert(bool(ctx.get("seats_lure_fired", false)), "first approach fires the natural-noise lure")
	var lure_found := false
	for ev: Dictionary in game.noise_events:
		if ev.get("pos", Vector3.ZERO).distance_to(Seats.NATURAL_LURE_POS) < 0.01 and float(ev.get("strength", 0.0)) >= 2.0:
			lure_found = true
	assert(lure_found, "natural noise lands away from the approach line with strength >= 2.0")
	var count_before: int = game.noise_events.size()
	Seats.step(game, st, ctx, 0.1)
	assert(game.noise_events.size() == count_before, "the lure fires only once")

	# --- ware_outcome colours the pins / unlocks the braced tension line. ---
	game.player.global_position = Vector3(0, 0, 20)  # far from the altar: no scrape/lure
	var pin2: Node3D = ctx.get("seat_pins")[2]
	assert(not pin2.get_meta("highlighted"), "unseen -> pins dark")
	st["ware_outcome"] = "passed"
	Seats.step(game, st, ctx, 0.1)
	assert(bool(pin2.get_meta("highlighted")), "passed -> lantern highlights the vulnerable pins")

	game.noise_events.clear()
	st["ware_outcome"] = "braced"
	Seats.step(game, st, ctx, 0.1)
	assert(bool(ctx.get("seats_remote_unlocked", false)), "braced -> remote distraction unlocked")
	assert(Seats.remote_lure(game, st, ctx) != "" and game.noise_events.size() == 1,
		"braced tension line plucks a remote noise")
	var tension: Dictionary = game.noise_events.back()
	assert(tension.get("pos", Vector3.ZERO).distance_to(Seats.TENSION_LURE_POS) < 0.01, "tension line lands remotely")

	st["ware_outcome"] = "unseen"
	game.noise_events.clear()
	assert(Seats.remote_lure(game, st, ctx) == "" and game.noise_events.is_empty(),
		"unseen -> no remote distraction")

	# His weight winds the free pin. The wedge, leaving it and taking the crank
	# can each stop it, and staying on the pin cannot deal repeated damage.
	var avun: CharacterBody3D = ctx.avun
	var pin5: Node3D = ctx.seat_pins[5]
	var hp := int(avun.get_meta("hp"))
	st.has_lever = false
	game.player.position = Seats.CRANK_CENTER
	avun.position = Seats.SEAT_POS[2]
	Seats.step(game, st, ctx, .7)
	assert(avun.get_meta("hp") == hp and not pin2.get_meta("glow").visible, "the wedged seat stays still")
	avun.position = Seats.SEAT_POS[5]
	Seats.step(game, st, ctx, .4)
	assert(pin5.get_meta("glow").visible and not pin2.get_meta("glow").visible and avun.get_meta("hp") == hp, "only the loaded seat lights before it moves")
	avun.position = Seats.NATURAL_LURE_POS
	Seats.step(game, st, ctx, .3)
	assert(not pin5.get_meta("glow").visible and avun.get_meta("hp") == hp, "he stepped off")
	avun.position = Seats.SEAT_POS[5]
	Seats.step(game, st, ctx, .4)
	st.has_lever = true
	Seats.step(game, st, ctx, .3)
	assert(avun.get_meta("hp") == hp, "the crank is gone")
	st.has_lever = false
	Seats.step(game, st, ctx, .4)
	Seats.step(game, st, ctx, .21)
	assert(avun.get_meta("hp") == hp - 70 and avun.get_meta("stagger") >= 3 and pin5.scale.y > 2, "the rising pin holds him")
	Seats.step(game, st, ctx, 4)
	Seats.step(game, st, ctx, 1)
	assert(avun.get_meta("hp") == hp - 70, "one spring per crossing")

	print("PASS: seat pins telegraph the crank, one seat jams, Avun is drawn off, ware_outcome colours the room")
	game.audio_3d.stop_all()
	for i in 6:
		await process_frame
	game.free()
	for i in 3:
		await process_frame
	quit()
