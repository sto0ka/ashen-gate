extends SceneTree

## The side wicket on the city face of the Sable Gate, played through the real
## chapter with real key events and the chapter's own damage/choice paths:
##   * no knock before the portcullis falls; the knock starts only in a real
##     lull, captioned and visible, with no objective or marker drawn;
##   * silence tires and stops with no blame, and returns in a later lull;
##   * holding the ratchet admits (release cancels, a fight interrupts, no
##     enemies are spawned), the slate takes two names and leaves one line,
##     and the unnamed arrival holds the capstone winch so a missed capstone
##     re-hoists visibly faster from then on;
##   * tapping the pipe guides them away along the wall to the south lift end,
##     where the player sees them later through the open breach, and the
##     capstone stays at its normal slow hoist;
##   * both outcomes checkpoint, rebuild the same picture on reload, and an
##     old save with no key still works.

const Breach = preload("res://scripts/chapters/chapter_10_breach.gd")
const Wicket = preload("res://scripts/chapters/breach_wicket.gd")
const Save = preload("res://scripts/save_system.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const L = preload("res://scripts/level_builder.gd")

const CH := "ch10_breach"
const DT := 1.0 / 60.0
const PIPE_STAND := Vector3(5.20, 0.1, 16.25)
const RATCHET_STAND := Vector3(7.70, 0.1, 16.25)
const SLATE_STAND := Vector3(8.80, 0.1, 16.25)
const YARD_SPOT := Vector3(6.40, 0.1, 14.20)
const PARK_BREAKER := Vector3(0.0, 0.0, -23.0)


class TestAudio extends "res://scripts/audio_3d.gd":
	var cues: Array[String] = []

	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_at(_parent: Node3D, cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		cues.append(cue)

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


var game
var failures: Array[String] = []
var parked: CharacterBody3D = null


func _initialize() -> void:
	create_timer(150.0).timeout.connect(func() -> void:
		printerr("BREACH WICKET TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	await process_frame
	preload("res://tests/smoke.gd").TestAudio.install(game)
	var rec := TestAudio.new()
	game.add_child(rec)
	game.audio_3d = rec
	await _frames(2)

	await _silence_and_return()
	await _admit_flow()
	await _guide_flow()
	await _old_save_and_settings()

	game.audio_3d.stop_all()
	for i in 4:
		await process_frame
	game.free()
	await process_frame
	if failures.is_empty():
		print("BREACH WICKET PASS: lull gate, silence tires and returns, admit + slate + capstone winch, guide + safe arrival, saves, old saves")
		quit(0)
	else:
		printerr("BREACH WICKET FAILED (%d): %s" % [failures.size(), ", ".join(failures)])
		quit(1)


# ------------------------------------------------------------------- helpers --

func _cues() -> Array[String]:
	return (game.audio_3d as TestAudio).cues


func _refs() -> Dictionary:
	return Wicket.runtime(game)


func _fresh() -> Dictionary:
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.labels.message.text = ""
	game.settings["reduced_motion"] = false
	game.settings["reduced_effects"] = false
	game._load_chapter(CH, true, false)
	await physics_frame
	await physics_frame
	game.hp = game.max_hp
	game.hurt_cooldown = 0.0
	parked = null
	return game._state()


func _place(pos: Vector3) -> void:
	game.player.global_position = pos
	game.player.velocity = Vector3.ZERO


func _ticks(count: int) -> void:
	game.hp = game.max_hp
	for i in count:
		game._update_puzzles(DT)


func _key(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_E
	ev.physical_keycode = KEY_E
	ev.pressed = down
	game._input(ev)


func _tap() -> void:
	_key(true)
	_key(false)
	_ticks(2)


func _journal_count(id: String) -> int:
	var n := 0
	for entry: Dictionary in game.journal_entries:
		if str(entry.get("id", "")) == id:
			n += 1
	return n


func _journal_body(id: String) -> String:
	for entry: Dictionary in game.journal_entries:
		if str(entry.get("id", "")) == id:
			return str(entry.get("body", entry.get("text", "")))
	return ""


func _plain(v: Variant) -> bool:
	if v is Object:
		return false
	if v is Array:
		for x: Variant in v:
			if not _plain(x):
				return false
	if v is Dictionary:
		for x: Variant in v.values():
			if not _plain(x):
				return false
	return true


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


func _clear_line(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, L.LAYER_WORLD)
	return game.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _walk_to(target: Vector3, max_frames := 260) -> bool:
	var p: CharacterBody3D = game.player
	for i in max_frames:
		await physics_frame
		var offset := target - p.global_position
		offset.y = 0.0
		if offset.length() < 0.22:
			return true
		var fall := -0.4 if p.is_on_floor() else p.velocity.y - 9.8 * DT
		p.velocity = offset.normalized() * 3.6 + Vector3.UP * fall
		p.move_and_slide()
	return false


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


## Drops the portcullis through the real gate lever and clears the yard through
## the chapter's own damage path, leaving one breaker parked far up the wall so
## the lull holds without touching any state flag by hand.
func _fall_and_clear(clear_all := false) -> void:
	_place(Breach.GATE_LEVER + Vector3(0.0, 0.1, 0.0))
	_ticks(1)
	_key(true)
	_key(false)
	_ticks(80)
	var st: Dictionary = game._state()
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v):
			continue
		var e: CharacterBody3D = e_v
		if e.get_meta("boss", false):
			continue
		if clear_all or parked != null:
			game._damage_enemy(e, Breach.KILL_DAMAGE)
			continue
		if str(e.get_meta("kind", "")) == "executioner":
			parked = e
			e.global_position = PARK_BREAKER
			e.velocity = Vector3.ZERO
			continue
		game._damage_enemy(e, Breach.KILL_DAMAGE)
	_ticks(2)
	game.labels.message.text = ""
	_check(st.gate_flooded == true, "gate_flooded should be set by the real gate lever")
	_check(st.portcullis_settled == true, "portcullis should settle after its fall")


func _wait_knock(max_ticks := 260) -> bool:
	for i in max_ticks:
		if str(_refs().get("phase", "")) == "knocking":
			return true
		_ticks(1)
	return str(_refs().get("phase", "")) == "knocking"


func _measure_rehoist() -> int:
	# Pulls the capstone lever with the boss clear of the ring, then counts the
	# frames the missed stone takes to climb back to CAPSTONE_READY_Y.
	var cap: Node3D = game.level_root.get_meta("breach_capstone")
	if is_instance_valid(game.boss):
		game.boss.global_position = Vector3(0.0, 0.0, -48.0)
		game.boss.velocity = Vector3.ZERO
	_place(Breach.CAPSTONE_LEVER + Vector3(0.0, 0.1, 0.4))
	_ticks(1)
	var prompt: String = Breach.interact(game, false)
	_check(prompt.contains("DROP THE CAPSTONE"), "capstone lever prompt must be intact, got: %s" % prompt)
	_key(true)
	_key(false)
	var dropped := false
	for i in 120:
		_ticks(1)
		if bool(game._state().get("capstone_dropped", false)):
			dropped = true
		elif dropped:
			break
	_check(dropped, "capstone should drop from the real lever")
	_check(not bool(game._state().get("capstone_dropped", false)), "capstone should miss and start re-hoisting with the boss out of the ring")
	var frames := 0
	for i in 300:
		if cap.position.y >= Breach.CAPSTONE_READY_Y:
			break
		_ticks(1)
		frames += 1
	_check(cap.position.y >= Breach.CAPSTONE_READY_Y, "capstone should finish re-hoisting")
	return frames


# -------------------------------------------------------------------- cases --

func _silence_and_return() -> void:
	var st := await _fresh()
	_check(st.has("wicket_choice") and str(st.get("wicket_choice", "x")) == "", "default_state should carry an empty wicket_choice")
	_check(Wicket.choice(st) == "" and Wicket.hoist_multiplier(st) == 1.0, "wicket should start undecided and unhelped")

	# Walk check with the real capsule before anything fires: the courtyard, the
	# pipe, the ratchet and the slate are all reachable on foot.
	_place(Vector3(0.0, 0.1, 13.5))
	await physics_frame
	for leg: Array in [
		[Vector3(0.0, 0.95, 13.5), Vector3(5.2, 0.95, 16.25)],
		[Vector3(5.2, 0.95, 16.25), Vector3(7.7, 0.95, 16.25)],
		[Vector3(7.7, 0.95, 16.25), Vector3(8.8, 0.95, 16.25)],
		[Vector3(8.8, 0.95, 16.25), Vector3(0.0, 0.95, 13.5)],
		[Vector3(0.0, 0.95, 13.5), Vector3(0.0, 0.95, 8.0)],
	]:
		_check(_can_walk(leg[0], leg[1]), "walk capsule blocked from %s to %s" % [leg[0], leg[1]])
	_check(await _walk_to(PIPE_STAND), "could not walk from the arch to the pipe")
	_check(await _walk_to(RATCHET_STAND), "could not walk along the wall to the ratchet")
	_check(await _walk_to(SLATE_STAND), "could not walk along the wall to the slate")
	_check(await _walk_to(Vector3(0.0, 0.1, 13.5)), "could not walk back to the arch from the wall")

	# Clear the yard before the gate falls: a lull alone is not enough.
	_clear_yard_without_gate()
	_place(YARD_SPOT)
	_ticks(120)
	_check(str(_refs().get("phase", "")) == "idle", "no knock may start before the portcullis has fallen")
	_check(Wicket.choice(st) == "", "no choice before the knock")

	# Now drop the portcullis for real and let the yard go quiet.
	_place(Breach.GATE_LEVER + Vector3(0.0, 0.1, 0.0))
	_ticks(1)
	_key(true)
	_key(false)
	_ticks(80)
	_check(bool(st.get("gate_flooded", false)) and bool(st.get("portcullis_settled", false)), "gate should fall and settle from the lever")
	var guide_before: Dictionary = Breach.guide(game, st)
	var enemies_before: int = game.enemies.size()
	_check(not _journal_count("breach_wicket_admit") and not _journal_count("breach_wicket_guide"), "no wicket journal before the knock")
	_place(YARD_SPOT)
	_cues().clear()
	_check(_wait_knock(260), "the knock should come in the lull after the portcullis falls")
	_ticks(30)
	_check(_cues().has("hit") and _cues().has("chain_strain"), "the knock should play the Court's bang and ratchet strain, got %s" % str(_cues()))
	_check(str(game.labels.message.text).contains("SIDE WICKET"), "the knock needs a caption, got '%s'" % str(game.labels.message.text))
	var guide_during: Dictionary = Breach.guide(game, st)
	_check(guide_during == guide_before, "the knock must not change the objective or compass: %s vs %s" % [str(guide_during), str(guide_before)])
	_check(game.enemies.size() == enemies_before, "the knock must spawn no enemies")
	var refs := _refs()
	var knock_light: OmniLight3D = refs.get("knock_light")
	_check(is_instance_valid(knock_light) and knock_light.light_energy > 0.5, "a lantern should shine behind the grille while knocking")
	var orbs: Array = refs.get("knock_orbs", [])
	_check(orbs.size() == 3 and (orbs[0] as Node3D).visible, "warm lights should be visible beyond the grille")
	var tooth: StandardMaterial3D = refs.get("tooth_mat")
	_check(tooth != null and tooth.emission_energy_multiplier > 1.2, "the worn tooth should brighten while knocking")
	var grille: Node3D = refs.get("grille")
	_check(absf(grille.rotation.y) < 0.01, "grille stays closed while knocking")

	# Prompts: ours on the wall, and the chapter's own levers still theirs.
	_place(RATCHET_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ HOLD E ] WORK THE WICKET RATCHET", "ratchet prompt, got '%s'" % str(game.labels.prompt.text))
	_place(PIPE_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] TAP THE SAFE ROUTE ON THE PIPE", "pipe prompt, got '%s'" % str(game.labels.prompt.text))
	_place(SLATE_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] READ THE WATCH SLATE", "slate prompt, got '%s'" % str(game.labels.prompt.text))
	_place(YARD_SPOT)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "", "no wall prompt away from the wicket, got '%s'" % str(game.labels.prompt.text))
	_place(Breach.FOUNDRY_LEVER + Vector3(0.0, 0.1, 0.0))
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] PURGE THE FOUNDRY VENTS", "foundry lever prompt must be untouched, got '%s'" % str(game.labels.prompt.text))
	_check(Breach.interact(game, false) == "[ E ] PURGE THE FOUNDRY VENTS", "Breach.interact must keep the foundry lever")

	# The slate is what stands in for Seraphina's question.
	_place(SLATE_STAND)
	_ticks(1)
	game.labels.message.text = ""
	game._update_prompt()
	_tap()
	_check(str(game.labels.message.text) == "THE WATCH SLATE IS BLANK", "blank slate caption, got '%s'" % str(game.labels.message.text))

	# Silence: stay put. The knocking tires and stops with no blame.
	_place(YARD_SPOT)
	_ticks(40)
	_check(str(refs.get("phase", "")) == "knocking", "knock should still be going mid-episode")
	var journal_before: int = game.journal_entries.size()
	_ticks(520)
	_check(str(refs.get("phase", "")) == "idle" and bool(refs.get("tired", false)), "the knocking should tire and stop")
	_check(str(game.labels.message.text) == "THE KNOCKING STOPS", "tiring caption, got '%s'" % str(game.labels.message.text))
	_check(Wicket.choice(st) == "", "silence leaves the choice undecided")
	_check(game.journal_entries.size() == journal_before, "silence adds no journal entry")
	_check(game.enemies.size() == enemies_before, "silence spawns nothing")
	_check(game.hp == game.max_hp, "silence never hurts the player")
	_check(not (orbs[0] as Node3D).visible and knock_light.light_energy == 0.0, "lights behind the grille go out when the knocking stops")
	_check(tooth.emission_energy_multiplier < 0.8, "the tooth settles when the knocking stops")
	_ticks(90)
	_check(str(refs.get("phase", "")) == "idle" and int(refs.get("knocks", 0)) == 0, "it must not nag after it tires")

	# A later lull can bring it back while nothing was decided: leave the wall.
	_place(Vector3(-6.0, 0.1, 2.0))
	_ticks(600)
	_check(str(refs.get("phase", "")) == "idle", "a tired knock must not repeat within seconds for somebody across the yard")
	_check(float(refs.quiet) > 0.0, "a tired knock should leave a long quiet")
	refs.quiet = 0.0
	_ticks(4)
	_place(YARD_SPOT)
	_cues().clear()
	_check(_wait_knock(200), "the knock should come back in a later lull")
	_ticks(32)
	_check(_cues().has("hit"), "the returning knock should sound again")
	# And walking back through the gate mid-episode ends it without deciding anything.
	_place(Vector3(0.0, 0.1, 24.0))
	_ticks(6)
	_check(str(refs.get("phase", "")) == "idle" and Wicket.choice(st) == "", "leaving the wall ends the knocking undecided")
	# The chapter's own route still works untouched after silence.
	_place(Breach.FOUNDRY_LEVER + Vector3(0.0, 0.1, 0.0))
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] PURGE THE FOUNDRY VENTS", "default encounter stays intact after silence")


func _clear_yard_without_gate() -> void:
	for e_v: Variant in game.enemies.duplicate():
		if not is_instance_valid(e_v):
			continue
		var e: CharacterBody3D = e_v
		if e.get_meta("boss", false):
			continue
		if parked == null and str(e.get_meta("kind", "")) == "executioner":
			parked = e
			e.global_position = PARK_BREAKER
			e.velocity = Vector3.ZERO
			continue
		game._damage_enemy(e, Breach.KILL_DAMAGE)
	_ticks(2)
	game.labels.message.text = ""


func _admit_flow() -> void:
	var st := await _fresh()
	await _fall_and_clear()
	_check(parked != null and is_instance_valid(parked), "one breaker should stay parked far up the wall")
	_place(YARD_SPOT)
	_cues().clear()
	_check(_wait_knock(260), "knock should start after the gate falls")
	_ticks(20)
	var enemies_before: int = game.enemies.size()
	var journal_before: int = _journal_count("breach_wicket_admit")

	# Holding the ratchet is deliberate: a press only starts it, release cancels.
	_place(RATCHET_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ HOLD E ] WORK THE WICKET RATCHET", "ratchet prompt before holding, got '%s'" % str(game.labels.prompt.text))
	_key(true)
	_ticks(1)
	_check(bool(_refs().get("arm", false)), "a press should arm the ratchet hold")
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "WORKING THE WICKET RATCHET  •  LET GO TO STOP", "holding prompt, got '%s'" % str(game.labels.prompt.text))
	_ticks(36)
	var crank: Node3D = _refs().get("crank")
	_check(float(_refs().hold) > 0.2 and float(_refs().hold) < 0.95, "hold should grow gradually, got %s" % str(_refs().hold))
	_check(absf(crank.rotation.z) > 0.2, "the crank should turn with the hold")
	_check(Wicket.choice(st) == "", "a partial hold must not decide anything")
	var kept := [_refs().knocks, _refs().knock_t]
	_refs().knocks = Wicket.KNOCKS + Wicket.WAIT_KNOCKS
	_refs().knock_t = 99.0
	_ticks(2)
	_check(str(_refs().phase) == "knocking" and bool(_refs().arm), "the knocking must not tire while the ratchet is held")
	_refs().knocks = kept[0]
	_refs().knock_t = kept[1]
	_key(false)
	_ticks(3)
	_check(not bool(_refs().get("arm", false)) and float(_refs().hold) == 0.0, "release should cancel the hold")
	_check(Wicket.choice(st) == "" and absf(crank.rotation.z) < 0.01, "release leaves the choice open and the crank back")
	_check(str(game.labels.message.text) == "THE RATCHET EASES BACK", "release caption, got '%s'" % str(game.labels.message.text))

	# No fight starts while holding, except from something already in the world:
	# a living enemy walking into range interrupts the hold and halts the knock.
	_key(true)
	_ticks(30)
	parked.global_position = Vector3(0.0, 0.0, 9.0)
	parked.set_meta("windup", 0.4)
	_ticks(3)
	_check(not bool(_refs().get("arm", false)), "a fight should interrupt the hold")
	_check(Wicket.choice(st) == "", "an interrupted hold must not admit anyone")
	_check(str(_refs().get("phase", "")) == "idle", "the knock pauses while a fight is on")
	_key(false)
	_check(game.enemies.size() == enemies_before, "no fight was spawned by the wicket")
	parked.global_position = PARK_BREAKER
	parked.set_meta("windup", 0.0)
	_ticks(6)
	_place(YARD_SPOT)
	_check(_wait_knock(220), "the knock should return in the next lull after the fight")

	# Now hold to commit through the real key event.
	_place(RATCHET_STAND)
	_ticks(1)
	game.labels.message.text = ""
	_key(true)
	_ticks(90)
	_key(false)
	_check(str(st.get("wicket_choice", "")) == "admit", "holding the ratchet should admit, got '%s'" % str(st.get("wicket_choice", "")))
	_check(Wicket.choice(st) == "admit", "Wicket.choice should read admit")
	_check(_journal_count("breach_wicket_admit") == journal_before + 1, "admit should write its journal once")
	_check(game.story_flags.has("breach_wicket_admit"), "admit story flag should be set")
	_check(Save.read_save(true).level_states.ch10_breach.wicket_choice == "admit", "admit should be checkpointed")
	_check(game.enemies.size() == enemies_before, "admitting spawns no enemies")
	_check(game.hp == game.max_hp, "admitting never hurts the player")

	# Watch the grille open and the arrivals step in; one walks on up the wall.
	_ticks(6)
	var grille: Node3D = _refs().get("grille")
	_check(grille.rotation.y < -0.2, "the grille should swing open after admitting, got %s" % grille.rotation.y)
	_ticks(220)
	_check(absf(grille.rotation.y + 1.72) < 0.02, "the grille should stand open")
	var refs := _refs()
	var admitted: Array = refs.get("admitted", [])
	var spots: Array = refs.get("admit_spots", [])
	_check(admitted.size() == 2, "two named arrivals stay at the wicket")
	for i in admitted.size():
		var fig: Node3D = admitted[i]
		_check(fig.visible and fig.position.distance_to(spots[i]) < 0.05, "arrival %d should stand at its spot" % i)
	var walker: Node3D = refs.get("walker")
	_check(is_instance_valid(walker) and not walker.visible, "the third arrival should have walked on up the wall")
	var strokes: Array = refs.get("strokes", [])
	for s_v: Variant in strokes:
		_check((s_v as Node3D).visible, "the slate should carry the chalked names")
	var knob: Node3D = refs.get("tap_valve")
	_check(absf(knob.rotation.z) < 0.01, "the pipe valve stays untouched on admit")
	var knock_light: OmniLight3D = refs.get("knock_light")
	_check(knock_light.light_energy == 0.0, "the lantern beyond the grille goes quiet after admitting")
	_check(refs.get("knock_orbs", [])[0] is Node3D and not (refs.knock_orbs[0] as Node3D).visible, "no lights remain beyond the open grille")

	# The helper holds the capstone winch at the Last Rampart.
	var helper: Node3D = refs.get("helper_root")
	_check(is_instance_valid(helper) and helper.visible, "the unnamed arrival should be at the capstone winch")
	_check(helper.position.distance_to(Wicket.HELPER_POS) < 0.05, "helper at the capstone winch position")
	var helper_light: OmniLight3D = refs.get("helper_light")
	_check(is_instance_valid(helper_light) and helper_light.visible, "helper lantern should be lit")

	# The woman with the dented palm: seen before she is explained, never named here.
	var mother_stand := Vector3(6.30, 0.1, 14.95)
	_check(await _walk_to(mother_stand) or _can_walk(Vector3(6.4, 0.95, 14.2), Vector3(6.30, 0.95, 14.95)), "the woman at the wicket should be reachable on foot")
	_place(mother_stand)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] SPEAK TO THE WOMAN WITH THE LANTERN", "mother prompt, got '%s'" % str(game.labels.prompt.text))
	_tap()
	_check(_journal_count("breach_dented_palm") == 1, "speaking to her should write one journal page")
	_check(_journal_body("breach_dented_palm").contains("crescent") and not _journal_body("breach_dented_palm").contains("Tomas") and not _journal_body("breach_dented_palm").to_lower().contains("hesk"), "an unrecorded family must stay unnamed: %s" % _journal_body("breach_dented_palm"))
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "SHE IS WATCHING WHO COMES IN", "she should have a resting prompt")
	_tap()
	_check(_journal_count("breach_dented_palm") == 1, "her page must not repeat")

	# Nobody asks for help once resolved.
	_place(RATCHET_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "", "no ratchet prompt once resolved, got '%s'" % str(game.labels.prompt.text))
	_place(PIPE_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "", "no pipe prompt once resolved, got '%s'" % str(game.labels.prompt.text))
	_place(SLATE_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] READ THE WATCH SLATE", "slate stays readable")
	game.labels.message.text = ""
	_tap()
	_check(str(game.labels.message.text) == "TWO NAMES ARE CHALKED. ONE LINE IS LEFT EMPTY", "admitted slate caption, got '%s'" % str(game.labels.message.text))
	_place(YARD_SPOT)
	_cues().clear()
	_ticks(200)
	_check(str(refs.get("phase", "")) == "idle" and not _cues().has("hit") and not _cues().has("chain_strain"), "the knock never returns once resolved")
	_check(_journal_count("breach_wicket_admit") == journal_before + 1, "admit journal never repeats")

	# The consequence: pull the foundry winch, then miss the capstone on purpose.
	_place(Breach.FOUNDRY_LEVER + Vector3(0.0, 0.1, 0.0))
	_ticks(1)
	_key(true)
	_key(false)
	_ticks(2)
	_check(bool(st.get("foundry_done", false)), "foundry winch should still work")
	_check(Wicket.hoist_multiplier(st) == 3.0, "admitted helper should speed the capstone hoist")
	var wheel: Node3D = refs.get("helper_wheel")
	var wheel_before: float = wheel.rotation.x
	var helped_frames: int = _measure_rehoist()
	_check(helped_frames > 0 and helped_frames <= 34, "helped re-hoist should be short (~24 frames), took %d" % helped_frames)
	_check(wheel.rotation.x > wheel_before, "the helper should turn the hand winch while the stone rises")

	# Reload from JSON as a save would carry it: same picture, no repeated journal.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	game.level_states[CH] = saved
	game._load_chapter(CH, true, false)
	await _frames(2)
	st = game._state()
	refs = _refs()
	_check(str(st.get("wicket_choice", "")) == "admit", "reloaded save keeps wicket_choice = admit")
	_check(_plain(st), "state must stay flat and plain after admit")
	_check(_journal_count("breach_wicket_admit") == 1, "reload does not repeat the admit journal")
	_check((refs.get("grille") as Node3D).rotation.y < -1.6, "reloaded grille stays open")
	for i in 2:
		_check((refs.get("admitted", [])[i] as Node3D).visible, "reloaded arrival %d stays present" % i)
	_check((refs.get("admitted", [])[0] as Node3D).position.distance_to(Wicket.ADMIT_SPOTS[0]) < 0.05, "reloaded arrival stands at its spot")
	for s_v: Variant in refs.get("strokes", []):
		_check((s_v as Node3D).visible, "reloaded slate keeps its chalk")
	_check((refs.get("helper_root") as Node3D).visible, "reloaded helper stays at the capstone winch")
	_check((refs.get("walker") as Node3D) == null or not (refs.get("walker") as Node3D).visible, "reloaded walker stays gone")
	_check(Wicket.hoist_multiplier(st) == 3.0, "reloaded helper still speeds the hoist")
	_check(str(refs.get("phase", "")) == "idle", "reloaded resolved wicket stays quiet")


func _guide_flow() -> void:
	var st := await _fresh()
	await _fall_and_clear(true)
	_place(YARD_SPOT)
	_cues().clear()
	_check(_wait_knock(260), "knock should start for the guide path")
	_ticks(20)
	var enemies_before: int = game.enemies.size()
	var journal_before: int = _journal_count("breach_wicket_guide")
	_place(PIPE_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] TAP THE SAFE ROUTE ON THE PIPE", "pipe prompt, got '%s'" % str(game.labels.prompt.text))
	_cues().clear()
	_tap()
	_check(str(st.get("wicket_choice", "")) == "guide", "tapping the pipe should guide, got '%s'" % str(st.get("wicket_choice", "")))
	_check(Wicket.choice(st) == "guide", "Wicket.choice should read guide")
	_check(_journal_count("breach_wicket_guide") == journal_before + 1, "guide should write its journal once")
	_check(game.story_flags.has("breach_wicket_guide"), "guide story flag should be set")
	_check(Save.read_save(true).level_states.ch10_breach.wicket_choice == "guide", "guide should be checkpointed")
	_check(game.enemies.size() == enemies_before, "guiding spawns no enemies")

	var refs := _refs()
	var grille: Node3D = refs.get("grille")
	_ticks(30)
	_check(absf(grille.rotation.y) < 0.01, "grille stays closed when they are guided")
	for s_v: Variant in refs.get("strokes", []):
		_check(not (s_v as Node3D).visible, "no names are chalked when they are guided")
	var guided: Node3D = refs.get("guided_root")
	_check(is_instance_valid(guided) and not guided.visible, "the guided lights have not arrived yet mid-animation")
	var orbs: Array = refs.get("knock_orbs", [])
	_check((orbs[0] as Node3D).visible, "the lights beyond the grille should still be moving mid-animation")
	var x_before: float = (orbs[0] as Node3D).position.x
	_ticks(70)
	_check((orbs[0] as Node3D).position.x > x_before + 0.2, "lights should move away along the wall toward the east corner")
	_ticks(80)
	var hits := 0
	for c: String in _cues():
		if c == "hit":
			hits += 1
	_check(hits == 3, "the pipe should knock three times, got %d" % hits)
	_check(not (orbs[0] as Node3D).visible, "the lights beyond the grille leave")
	_check(refs.get("knock_light", null).light_energy == 0.0, "the grille lantern goes quiet")
	_check(guided.visible, "the guided arrivals should appear at the south end")
	var valve: Node3D = refs.get("tap_valve")
	_check(absf(valve.rotation.z - 1.1) < 0.01, "the pipe valve turns when tapped")
	var helper: Node3D = refs.get("helper_root")
	_check(not helper.visible, "nobody goes to the capstone winch when they are guided")
	_check(Wicket.hoist_multiplier(st) == 1.0, "the capstone hoist stays at its normal speed with guide")

	# Seen from the city side through the open breach: the guided lights are in
	# the safe centre lane at the south end, clear of both spike runs.
	var guided_pos: Vector3 = Wicket.GUIDED_SPOT + Wicket.GUIDED_OFFSETS[1]
	_check(guided_pos.z > 44.0 and absf(guided_pos.x) < 9.0, "guided arrivals stand at the south lift end, away from the spikes")
	_check(absf(guided_pos.z - 53.5) < 6.0, "guided arrivals wait near the lift lamps")
	_check(_clear_line(Vector3(0.0, 1.35, 14.0), Vector3(Wicket.GUIDED_SPOT.x, 1.25, Wicket.GUIDED_SPOT.z)), "guided arrivals should be visible through the open breach from the courtyard")
	_check(_clear_line(Vector3(0.0, 0.1, 13.0), Vector3(0.0, 0.1, 47.0)), "the centre of the gate yard is a clear walk")

	# She is with the guided group too, and says his name when the family is public.
	game.story_flags.append(Hesk.PUBLIC)
	_place(Vector3(3.35, 0.1, 47.2))
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] SPEAK TO THE WOMAN WITH THE LANTERN", "guided mother prompt, got '%s'" % str(game.labels.prompt.text))
	_tap()
	_check(_journal_body("breach_dented_palm").contains("a Tomas") and not _journal_body("breach_dented_palm").contains("Pip"), "a public family should be asked after by name")
	_place(Breach.RETURN_EXIT + Vector3(0.0, 0.1, 0.0))
	_check(Breach.interact(game, false) == "[ E ] LIFT BACK TO THE GLASS PARISH", "she must not cover the lift prompt")

	# Resolved: no more asking, blank slate, nothing repeated.
	_place(RATCHET_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "", "no ratchet prompt after guiding")
	_place(PIPE_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "", "no pipe prompt after guiding")
	_place(SLATE_STAND)
	_ticks(1)
	game._update_prompt()
	_check(str(game.labels.prompt.text) == "[ E ] READ THE WATCH SLATE", "slate stays readable after guiding")
	game.labels.message.text = ""
	_tap()
	_check(str(game.labels.message.text) == "THE WATCH SLATE IS BLANK", "guided slate stays blank, got '%s'" % str(game.labels.message.text))
	_cues().clear()
	_ticks(150)
	_check(not _cues().has("chain_strain") and not _cues().has("hit"), "the knock never returns once guided")
	_check(_journal_count("breach_wicket_guide") == journal_before + 1, "guide journal never repeats")

	# Capstone stays slow without the helper (contrast with the admit run).
	_place(Breach.FOUNDRY_LEVER + Vector3(0.0, 0.1, 0.0))
	_ticks(1)
	_key(true)
	_key(false)
	_ticks(2)
	_check(bool(st.get("foundry_done", false)), "foundry winch should work in the guide run")
	var slow_frames: int = _measure_rehoist()
	_check(slow_frames >= 64, "unhelped re-hoist should take ~72 frames, took %d" % slow_frames)

	# Reload: the guided picture rebuilds straight away, no repeated journal.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	game.level_states[CH] = saved
	game._load_chapter(CH, true, false)
	await _frames(2)
	st = game._state()
	refs = _refs()
	_check(str(st.get("wicket_choice", "")) == "guide", "reloaded save keeps wicket_choice = guide")
	_check(_plain(st), "state must stay flat and plain after guide")
	_check(_journal_count("breach_wicket_guide") == 1, "reload does not repeat the guide journal")
	_check((refs.get("guided_root") as Node3D).visible, "reloaded guided arrivals are visible")
	_check(not (refs.get("grille") as Node3D).rotation.y < -0.1, "reloaded grille stays closed")
	_check(not (refs.get("knock_orbs", [])[0] as Node3D).visible, "reloaded grille lights stay gone")
	_check(not (refs.get("helper_root") as Node3D).visible, "reloaded helper stays absent")
	_check(str(refs.get("phase", "")) == "idle", "reloaded guided wicket stays quiet")


func _old_save_and_settings() -> void:
	# An old save with no wicket_choice key at all.
	game._init_level_states()
	game.story_flags.clear()
	game.journal_entries.clear()
	game.level_states[CH].erase("wicket_choice")
	game._load_chapter(CH, true, false)
	await _frames(2)
	var st: Dictionary = game._state()
	_check(st.has("wicket_choice") and str(st.get("wicket_choice", "x")) == "", "old save should gain an empty wicket_choice")
	_check(Wicket.choice(st) == "" and Wicket.hoist_multiplier(st) == 1.0, "old save works as undecided")
	_check(_refs().get("grille") != null, "old save still builds the wicket")
	_check(not (_refs().get("helper_root") as Node3D).visible and not (_refs().get("guided_root") as Node3D).visible, "old save shows neither outcome")

	# Reduced motion and reduced effects: the knock still reads by light and shape.
	game.settings["reduced_motion"] = true
	game.settings["reduced_effects"] = true
	_place(Breach.GATE_LEVER + Vector3(0.0, 0.1, 0.0))
	_ticks(1)
	_key(true)
	_key(false)
	_ticks(80)
	for e_v: Variant in game.enemies.duplicate():
		if is_instance_valid(e_v) and not (e_v as Node3D).get_meta("boss", false):
			game._damage_enemy(e_v, Breach.KILL_DAMAGE)
	_ticks(2)
	_place(YARD_SPOT)
	_cues().clear()
	_check(_wait_knock(260), "the knock should still come with reduced motion and effects")
	_ticks(25)
	_check((_refs().get("knock_light") as OmniLight3D).light_energy > 0.5, "lantern light should still mark the knock with reduced effects")
	_check((_refs().get("knock_orbs", [])[0] as Node3D).visible, "lights beyond the grille should still show with reduced effects")

	# Mid-hold save is uncommitted and resets safely.
	_place(RATCHET_STAND)
	_ticks(1)
	_key(true)
	_ticks(35)
	_check(float(_refs().hold) > 0.2 and Wicket.choice(st) == "", "partial hold before the save")
	game._save_game()
	game._load_game()
	await _frames(2)
	st = game._state()
	_key(false)
	_check(str(st.get("wicket_choice", "")) == "", "a save mid-hold must load undecided")
	_check(not bool(_refs().get("arm", false)) and float(_refs().hold) == 0.0, "a save mid-hold loads with the ratchet at rest")
