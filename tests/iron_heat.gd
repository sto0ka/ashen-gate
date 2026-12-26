extends SceneTree

## Headless verification for Chapter XIII — "Whose ticket heats the car?"
## (scripts/chapters/iron_heat.gd wired through chapter_13_iron.gd).
##
## Run via:
##   TEST_TIMEOUT=170s nice -n 10 ./run-tests.sh tests/iron_heat.gd

const L = preload("res://scripts/level_builder.gd")
const Line = preload("res://scripts/chapters/chapter_13_iron.gd")
const Sleeper = preload("res://scripts/chapters/iron_sleeper.gd")
const Freight = preload("res://scripts/chapters/iron_freight.gd")
const Chapel = preload("res://scripts/chapters/iron_engine.gd")
const Heat = preload("res://scripts/chapters/iron_heat.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const RelayBunks = preload("res://scripts/echoes/relay_bunks.gd")

const DT := 1.0 / 60.0
const CH := "ch13_iron"

var game
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("IRON HEAT TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.08, pos.z)
	game.player.velocity = Vector3.ZERO


func _step(seconds: float) -> void:
	var n := int(ceil(seconds / DT))
	for _i in n:
		game._update_puzzles(DT)
		if game.hurt_cooldown > 0.0:
			game.hurt_cooldown = maxf(0.0, game.hurt_cooldown - DT)


func _load_ch13(state: Dictionary, heart := "", flags: Array = []) -> Dictionary:
	game.story_flags.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.level_states["ch12_house"] = {"house_choice": "keep", "house_done": true}
	game.level_states[CH] = state.duplicate(true)
	game._load_chapter(CH, true, false)
	await _frames(3)
	game.hp = game.max_hp
	game.hurt_cooldown = 0.0
	return game._state()


func _can_walk(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CapsuleShape3D.new()
	s.radius = 0.4
	s.height = 1.7
	q.shape = s
	q.transform = Transform3D(Basis(), from)
	q.motion = to - from
	q.collision_mask = L.LAYER_WORLD
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	return space.intersect_shape(q, 1).is_empty() and space.cast_motion(q)[0] >= 1.0


func _solid_at(center: Vector3, radius: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var s := CylinderShape3D.new()
	s.radius = radius
	s.height = 1.2
	q.shape = s
	q.transform = Transform3D(Basis(), center)
	q.collision_mask = L.LAYER_WORLD
	return not game.get_world_3d().direct_space_state.intersect_shape(q, 4).is_empty()


func _plain(v: Variant) -> bool:
	if v is Object:
		return false
	if v is Array:
		for x: Variant in v:
			if not _plain(x):
				return false
	if v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			if not _plain(x):
				return false
	return true


func _said_text(rt: Dictionary) -> String:
	var out := ""
	for row: Array in rt.said:
		out += str(row[0]) + ": " + str(row[1]) + "\n"
	return out


func _speakers(rt: Dictionary) -> Array:
	var out: Array = []
	for row: Array in rt.said:
		out.append(str(row[0]))
	return out


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.set_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await _frames(3)

	# =========================================================================
	# PASS 1: Real assembled chapter — cold arrival, cold corroboration, earn
	#         freight_done via real cocks, check engine side, divert to sleeper,
	#         verify walking & reversal, warm private talk, switch back.
	# =========================================================================
	var st := await _load_ch13({}, "", [Hesk.PRIVATE])
	var rt := Heat.runtime(game)
	_check(not rt.is_empty(), "iron_heat runtime missing after build")
	_check(str(st.get("heat_to", "")) == "engine", "heat_to must default to engine")
	_check(st.get("heat_heard") is Array and (st.heat_heard as Array).is_empty(), "heat_heard must default empty")
	_check(not Heat.is_sleeper_warm(st), "sleeper must start cold before freight_done")

	# Capsule walk checks along real player routes & solid pedestal check.
	_check(_solid_at(Heat.VALVE_POS + Vector3(0.0, 0.55, -0.3), 0.25), "valve pedestal should be solid")
	var walk_legs := [
		[Vector3(0.0, 1.0, 29.0), Vector3(0.0, 1.0, 21.1)],
		[Vector3(0.0, 1.0, 21.1), Vector3(-2.2, 1.0, 21.1)],
		[Vector3(0.0, 1.0, 21.1), Vector3(0.0, 1.0, 3.8)],
		[Vector3(0.0, 1.0, 3.8), Vector3(-2.4, 1.0, 3.8)],
		[Vector3(0.0, 1.0, 3.8), Vector3(3.15, 1.0, 2.2)],
		[Vector3(0.0, 1.0, 3.8), Vector3(0.0, 1.0, -5.0)],
	]
	for leg: Array in walk_legs:
		_check(_can_walk(leg[0], leg[1]), "route blocked from %s to %s" % [leg[0], leg[1]])

	# Passengers start settled at the north floor grate, clear of the 1.4 m aisle.
	for actor: Dictionary in rt.actors:
		var pos: Vector3 = (actor.node as Node3D).position
		_check(absf(pos.x) >= 2.0, "cold passenger %s stands too close to aisle (x=%.2f)" % [actor.id, pos.x])
		_check((actor.breath as MeshInstance3D).visible, "cold passenger %s should show breath" % actor.id)
	_check((rt.frost_panes[0] as Node3D).visible, "frost panes should be visible when cold")
	_check(is_equal_approx((rt.curtains[0].inner as Node3D).scale.x, 1.0), "curtains should be closed when cold")

	# Hear the COLD corroboration at the north floor grate.
	_place(Heat.COLD_TALK_USE)
	_check(Line.interact(game, false).contains("GRATE"), "cold grate prompt missing")
	Line.interact(game, true)
	_check((st.heat_heard as Array).has("cold"), "cold talk must record 'cold' in heat_heard")
	_check(Line.interact(game, false) == "LISTENING", "pressing again while live must not restart dialogue")
	_check(_said_text(rt).contains("Pilgrim Stair") and _said_text(rt).contains("forty yards past the Halt"), "cold corroboration missing correction")
	_check(_journal("iron_heat_cold").contains("forty yards") or _journal("iron_heat_cold").contains("Forty yards"), "cold journal entry missing")
	game.narrative.cancel_group(Heat.GROUP)
	# Repeat cold talk must not duplicate heat_heard.
	Line.interact(game, true)
	_check((st.heat_heard as Array).size() == 1, "repeat cold talk must not duplicate heat_heard")
	game.narrative.cancel_group(Heat.GROUP)

	# Prompt coexistence check in sleeper: stove, radio, return mirror, relay bunks clear.
	_place(Sleeper.STOVE + Vector3(-1.2, 0.0, 0.0))
	_check(Line.interact(game, false).contains("COLD"), "sleeper stove prompt shadowed before steam")
	_place(Sleeper.RADIO + Vector3(0.6, 0.0, -0.4))
	_check(Line.interact(game, false).contains("FIELD RECEIVER"), "field radio prompt shadowed")
	_place(Line.RETURN + Vector3(0.0, 0.0, -1.0))
	_check(Line.interact(game, false).contains("RETURN"), "return mirror prompt shadowed")
	_place(RelayBunks.RACK + Vector3(0.0, 0.0, -1.2))
	_check(Heat.interact(game, false) == "", "iron_heat must keep clear of relay_bunks")

	# Earn freight_done through real steam cocks in the boiler car (SHUT OPEN SHUT).
	_place(Freight.VALVE_POS[0] + Vector3(0.0, 0.0, 1.5))
	Line.interact(game, true)
	Line.interact(game, true)
	_place(Freight.VALVE_POS[2] + Vector3(0.0, 0.0, 1.5))
	Line.interact(game, true)
	Line.interact(game, true)
	_step(0.1)
	_check(bool(st.freight_done), "real boiler cocks should restore steam")

	# Stove heal prompt still works once steam is restored.
	_place(Sleeper.STOVE + Vector3(-1.2, 0.0, 0.0))
	_check(Line.interact(game, false).contains("WARM YOUR HANDS"), "stove heal prompt shadowed after steam")

	# Engine chapel side with heat_to == "engine" (full steam):
	# high gauge, tall plumes, lifting relief flap.
	_check(_can_walk(Vector3(0.0, 1.0, -34.0), Vector3(0.0, 1.0, -40.0)), "engine pew aisle blocked")
	_check(_can_walk(Vector3(0.0, 1.0, -40.0), Vector3(-1.6, 1.0, -42.0)), "engine west turn blocked")
	_check(_can_walk(Vector3(-1.6, 1.0, -42.0), Vector3(-1.6, 1.0, -56.0)), "engine west bypass lane blocked")
	_check(float((rt.engine_needle as Node3D).rotation.z) < -0.5, "engine gauge should read high under full steam")
	_check(float((rt.plumes[0].root as Node3D).scale.y) > 1.5, "engine firebox plumes should be tall under full steam")

	# The relief flap lifts under full pressure, and the default run gains no new danger.
	_place(Vector3(2.8, 0.0, -47.5))
	game.hp = game.max_hp
	var lifted := false
	for i in 60:
		_step(0.1)
		lifted = lifted or int(rt.vent_phase) == 1
	_check(lifted, "engine relief flap should lift under full steam")
	_check(game.hp == game.max_hp, "full engine steam must not hurt anyone (hp %d)" % game.hp)

	# Existing engine chapel prompts remain intact.
	_place(Chapel.CONDUCTOR_USE)
	_check(Line.interact(game, false).contains("TICKET"), "conductor prompt shadowed")

	# Now throw the steam diverter valve to SLEEPER!
	_place(Heat.VALVE_USE)
	_check(Line.interact(game, false).contains("SLEEPER"), "valve should offer diverting to sleeper")
	Line.interact(game, true)
	_check(str(st.heat_to) == "sleeper" and Heat.is_sleeper_warm(st), "valve must switch heat_to to sleeper")

	# Immediately check engine side: gauge drops, plumes shrink, relief vent quiets!
	_step(0.2)
	_check(float((rt.engine_needle as Node3D).rotation.z) > 0.2, "engine gauge should drop when diverted to sleeper")
	_check(float((rt.plumes[0].root as Node3D).scale.y) < 0.8, "engine plumes should shrink when diverted to sleeper")
	_place(Vector3(2.8, 0.0, -47.5))
	game.hp = game.max_hp
	_step(3.5)
	_check(int(rt.vent_phase) == 0 and game.hp == game.max_hp, "relief vent must stay off and harmless when steam is diverted")

	# Passengers WALK (not teleport!): check mid-walk position and smooth reversal.
	var sorrel: Dictionary = rt.actors[0]
	var mid_t := float(sorrel.route_t)
	_check(mid_t > 0.5 and mid_t < float(sorrel.total_len) - 0.5, "passengers must walk, not teleport (route_t=%.2f / %.2f)" % [mid_t, float(sorrel.total_len)])
	_place(Heat.WARM_TALK_USE)
	_check(Line.interact(game, false).contains("RETURNING"), "warm talk should wait until Sorrel reaches her berth")

	# Mid-walk reversal back to engine then back to sleeper: no jump/teleport!
	_place(Heat.VALVE_USE)
	Line.interact(game, true)
	_step(0.4)
	var rev_t := float(sorrel.route_t)
	_check(rev_t > mid_t and rev_t < float(sorrel.total_len), "reversing valve mid-walk should turn passengers smoothly without teleporting")
	Line.interact(game, true)
	# Step until all passengers finish walking to their warm berths.
	_step(11.0)
	for actor: Dictionary in rt.actors:
		var pos: Vector3 = (actor.node as Node3D).position
		_check(float(actor.route_t) <= 0.05, "warm passenger %s should reach berth" % actor.id)
		_check(absf(pos.x) >= 2.0, "warm passenger %s stands too close to aisle (x=%.2f)" % [actor.id, pos.x])
		_check(not (actor.breath as MeshInstance3D).visible, "warm passenger %s should hide breath" % actor.id)
	_check(not (rt.frost_panes[0] as Node3D).visible, "frost panes should clear when warm")
	_check(float((rt.curtains[0].inner as Node3D).scale.x) < 0.35, "curtains should part when warm")

	# Private warm conversation with Sorrel at her parted curtain.
	_place(Heat.WARM_TALK_USE)
	_check(Line.interact(game, false).contains("PARTED CURTAIN"), "warm private talk prompt missing")
	Line.interact(game, true)
	_check((st.heat_heard as Array).has("warm") and (st.heat_heard as Array).size() == 2, "warm talk must add 'warm' to heat_heard")
	_check(_said_text(rt).contains("Bellgate") and _said_text(rt).contains("Master's voucher"), "warm private talk missing booking window revelation")
	_check(_journal("iron_heat_warm").contains("Bellgate"), "warm journal entry missing")
	game.narrative.cancel_group(Heat.GROUP)

	# Continuity & style checks on everything spoken and journaled in iron_heat.
	var all_text := _said_text(rt) + "\n" + _journal("iron_heat_warm") + "\n" + _journal("iron_heat_cold")
	_check(not all_text.contains("—"), "new iron_heat lines/journals must contain no em dashes")
	var pip_re := RegEx.new()
	pip_re.compile("(?i)\\b(pip|mara|hesk)\\b")
	_check(pip_re.search(all_text) == null, "iron_heat must keep private Hesk anonymous")

	# Switch back to engine: reversible, passengers walk back to grate, frost returns.
	_place(Heat.VALVE_USE)
	Line.interact(game, true)
	_step(11.0)
	_check(str(st.heat_to) == "engine" and not Heat.is_sleeper_warm(st), "valve must switch back to engine")
	_check((rt.frost_panes[0] as Node3D).visible, "frost should return when switched back to engine")
	_check(float((rt.curtains[0].inner as Node3D).scale.x) > 0.9, "curtains should close when switched back to engine")
	_check(float(sorrel.route_t) >= float(sorrel.total_len) - 0.05, "passengers should walk back to grate when switched cold")

	# =========================================================================
	# PASS 2: Reload restores final places immediately + JSON safety + old save
	# =========================================================================
	st["heat_to"] = "sleeper"
	_check(_plain(st), "ch13_iron state must hold only plain JSON-safe values")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	var st_reloaded := await _load_ch13(saved)
	var rt_reloaded := Heat.runtime(game)
	_check(str(st_reloaded.heat_to) == "sleeper" and (st_reloaded.heat_heard as Array).size() == 2, "reload lost heat_to / heat_heard")
	_check(float(rt_reloaded.actors[0].route_t) == 0.0, "warm reload must restore passengers directly to berths")
	_check(not (rt_reloaded.frost_panes[0] as Node3D).visible, "warm reload must restore cleared frost")
	_check(float((rt_reloaded.curtains[0].inner as Node3D).scale.x) < 0.35, "warm reload must restore parted curtains")
	_check((rt_reloaded.said as Array).is_empty(), "reload must not replay dialogue")

	# Old save missing heat_to / heat_heard keys entirely.
	var st_old := await _load_ch13({"freight_done": true})
	var rt_old := Heat.runtime(game)
	_check(str(st_old.heat_to) == "engine" and (st_old.heat_heard as Array).is_empty(), "old save must default heat_to='engine' and heat_heard=[]")
	_check(float(rt_old.actors[0].route_t) >= float(rt_old.actors[0].total_len) - 0.05, "cold reload must restore passengers directly to grate")

	# =========================================================================
	# PASS 3: Orchard voice branches (mute Caelen vs rooted Ilse), reduced_effects,
	#         aftermath lines after engine_done, and Pip pronoun regression check.
	# =========================================================================
	# Mute Caelen ("caelen"): Ilse speaks for him, Caelen never speaks.
	var st_mute := await _load_ch13({"freight_done": true, "heat_to": "sleeper"}, "caelen")
	var rt_mute := Heat.runtime(game)
	_place(Heat.WARM_TALK_USE)
	Line.interact(game, true)
	_check(not _speakers(rt_mute).has("CAELEN") and _speakers(rt_mute).has("ILSE"), "mute Caelen must not speak; Ilse speaks for him")
	game.narrative.cancel_group(Heat.GROUP)

	# Rooted Ilse ("ilse"): Caelen speaks, absent Ilse never speaks.
	var st_ilse := await _load_ch13({"freight_done": true, "heat_to": "sleeper"}, "ilse")
	var rt_ilse := Heat.runtime(game)
	_place(Heat.WARM_TALK_USE)
	Line.interact(game, true)
	_check(_speakers(rt_ilse).has("CAELEN") and not _speakers(rt_ilse).has("ILSE"), "rooted/absent Ilse must not speak")
	game.narrative.cancel_group(Heat.GROUP)

	# Reduced effects keeps particles off cleanly.
	game.settings["reduced_effects"] = true
	_step(0.1)
	_check(not (rt_ilse.grate_mist as GPUParticles3D).emitting, "reduced_effects should silence grate mist particles")
	game.settings["reduced_effects"] = false

	# Aftermath lines reflect engine_done accurately (no stale pre-choice dialogue).
	var st_after := await _load_ch13({"freight_done": true, "heat_to": "sleeper", "engine_done": true, "engine_choice": "ride"})
	var rt_after := Heat.runtime(game)
	_place(Heat.WARM_TALK_USE)
	Line.interact(game, true)
	_check(_said_text(rt_after).contains("struck clean across"), "post-ride aftermath line missing")
	game.narrative.cancel_group(Heat.GROUP)

	# Pip continuity check in iron_engine.gd (public Hesk must use "her", not "him"/"his").
	var st_pip := await _load_ch13({"freight_done": true, "engine_ticket": true}, "", [Hesk.PUBLIC])
	_place(Chapel.WITNESSES.widow.use)
	Line.interact(game, true)
	var eng_said := ""
	for row: Array in Chapel.runtime(game).said:
		eng_said += str(row[1]) + "\n"
	_check(eng_said.contains("ask for her back") and not eng_said.contains("ask for him back"), "Pip must be 'her' in iron_engine.gd")

	game.audio_3d.stop_all()
	game.queue_free()
	await process_frame

	if failures.is_empty():
		print("IRON HEAT PASS (%d checks): valve, warm/cold sleeper, walking, engine pressure/plume/vent, reload, voices, continuity" % checks)
		quit(0)
	else:
		printerr("IRON HEAT FAILED %d/%d" % [failures.size(), checks])
		quit(1)
