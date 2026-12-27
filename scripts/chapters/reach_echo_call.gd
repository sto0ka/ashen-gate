extends RefCounted

## Chapter VIII, The Grey Reach: "Is that really our caller?"
##
## In the listening station's Observation Room, before the player keys the final
## road, a second distress call repeats on a stray copper wire brought in from
## the north road. Beside it on the east bench sits the Long Relay trunk sounder,
## tapping the true three-beat sorting rhythm.
##
## Every beat is visible as well as audible: pivoting brass sounder arms, signal
## lamps (distinct in shape and brightness), and scrolling paper strips that
## print ink marks. Tapping one beat early during the wide quiet gap tests the
## wire:
##   - On the Relay Trunk, a living night-shift operator breaks rhythm, pauses,
##     double-taps back and answers.
##   - On the Stray Line, the arm ignores the early tap and carries on at the
##     exact same cadence, leaving the player's mark wedged in the paper gap.
##
## From there the player can:
##   - Cut the false line at the south-east knife switch ("cut"): the stray wire
##     drops dead, Fold #10 on the north road collapses permanently, and three
##     amber road-marker lanterns light along that stretch of the road home.
##   - Mistake the loop for a living caller and reply ("answered"): the caught
##     call plays back verbatim over the reply, the yard horn rings out to draw
##     the existing north-road stalker via game.noise_events, and the next wire
##     storm draws closer (always with warning time while under cover).
##   - Skip it completely: the station finale, Wenna, and station_choice stay
##     entirely untouched.
##
## Persistent state: flat string `st.caller_test` in ch8_reach:
##   "" | "tested" | "cut" | "answered"
## Runtime node refs and transient timers live in root metadata under META_KEY.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const Sound = preload("res://scripts/physics_sandbox.gd")
const Station = preload("res://scripts/chapters/reach_station.gd")

const CHAPTER := "ch8_reach"
const META_KEY := &"reach_echo_call"

const DECK_Y := 5.4
const BENCH_POS := Vector3(5.28, DECK_Y, -47.45)
const RELAY_POS := Vector3(5.25, DECK_Y + 0.90, -48.35)
const ECHO_POS := Vector3(5.25, DECK_Y + 0.90, -46.55)
const CUT_BOX_POS := Vector3(4.35, DECK_Y, -44.32)
const ANSWER_BOX_POS := Vector3(2.45, DECK_Y, -44.32)

# Non-overlapping interaction points inside the Observation Room (all clear of
# OPEN_USE, RECEIVER_USE, PRIVATE_USE and the south doorway x -1.5..1.5).
const RELAY_USE := Vector3(4.15, DECK_Y, -48.35)
const ECHO_USE := Vector3(4.15, DECK_Y, -46.55)
const CUT_USE := Vector3(4.35, DECK_Y, -44.85)
const ANSWER_USE := Vector3(2.45, DECK_Y, -44.85)
const REACH_BENCH := 0.85
const REACH_WALL := 0.75

# Exterior junction pole and north-road safe-path lanterns.
const YARD_POLE := Vector3(4.5, 0.0, -37.5)
const YARD_HORN := Vector3(4.5, 2.8, -37.5)
const YARD_NOISE_POS := Vector3(4.5, 0.5, -37.5)
const FOLD_POS := Vector3(2.0, 0.0, -16.0)
const FOLD_INDEX := 10
const SAFE_LAMPS: Array[Vector3] = [
	Vector3(3.2, 0.0, -33.0),
	Vector3(2.8, 0.0, -24.5),
	Vector3(4.8, 0.0, -16.0),
]

# Slow, clear rhythms with generous (~2 s) early-tap windows.
const RELAY_CYCLE := 3.6
const RELAY_BEATS := [0.0, 0.72, 1.44]
const RELAY_EARLY_START := 1.62
const ECHO_CYCLE := 4.2
const ECHO_BEATS := [0.0, 0.95, 1.90]
const ECHO_EARLY_START := 2.08
const BEAT_PULSE := 0.28
const TAPE_SLOTS := 10
const TAPE_STEP := 0.42

const DISTRESS_LINE := "Three of us by the north pole. The lantern is nearly out. Answer the wire."

const AMBER := Color("ffbe5c")
const ICE_BLUE := Color("8be0ff")
const INK_COL := Color("151318")
const PAPER_COL := Color("dfd2b4")
const DEAD_COL := Color("34383a")
const SHIFT_COL := Color("ffd36b")
const STRAY_COL := Color("a8d8e6")
const ILSE_COL := Color("e6d5ff")
const CAELEN_COL := Color("c8dcff")
const WARN_COL := Color("ff8e52")


# =============================================================================
# Public contract
# =============================================================================

static func state_value(st: Dictionary) -> String:
	var v := str(st.get("caller_test", ""))
	return v if v in ["tested", "cut", "answered"] else ""


static func runtime(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root):
		return {}
	if not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)


static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(game) or not is_instance_valid(root):
		return
	if not st.has("caller_test"):
		st["caller_test"] = ""
	else:
		st["caller_test"] = state_value(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			(old.holder as Node).free()

	var holder := Node3D.new()
	holder.name = "ReachEchoCall"
	root.add_child(holder)

	var mats := _make_mats(game)
	var cur := state_value(st)
	var rt := {
		"holder": holder,
		"mats": mats,
		"clock": 0.0,
		"relay_clock": 0.4,
		"echo_clock": 1.1,
		"relay_last_beat": -1,
		"echo_last_beat": -1,
		"relay_pulse": 0.0,
		"echo_pulse": 0.0,
		"relay_react_t": 0.0,
		"relay_reply_done": 0,
		"relay_tested": false,
		"relay_tape_t": 0.0,
		"echo_tape_t": 0.0,
		"relay_marks": [1, 1, 1, 0, 0, 1, 1, 1, 0, 0],
		"echo_marks": [1, 0, 1, 0, 1, 0, 2 if cur == "tested" else 0, 1, 0, 1],
		"relay_pending": 0,
		"echo_pending": 0,
		"heard_intro": cur != "",
		"ring_t": 0.0,
		"ring_echo_t": 0.0,
		"said": [],
		"safe_globes": [],
		"safe_lights": [],
	}
	root.set_meta(META_KEY, rt)

	_build_bench(holder, game, mats, rt)
	_build_wall_controls(holder, game, mats, rt)
	_build_exterior(holder, game, mats, rt)
	_sync_state(game, st, rt)
	_refresh_tape(rt.relay_slots, rt.relay_marks, mats)
	_refresh_tape(rt.echo_slots, rt.echo_marks, mats)


static func step(game, st: Dictionary, delta: float, _phase: String = "calm") -> void:
	var rt := runtime(game)
	if rt.is_empty() or str(game.chapter_id) != CHAPTER:
		return
	if _ui_paused(game):
		return
	var dt := clampf(delta, 0.0, 0.1)
	rt.clock = float(rt.clock) + dt
	var cur := state_value(st)
	var done := bool(st.get("station_done", false))
	var reduced_motion := _setting(game, "reduced_motion")
	var reduced_effects := _setting(game, "reduced_effects")

	# Delayed follow-up echo pulse on the yard horn after a mistaken reply.
	if float(rt.ring_echo_t) > 0.0:
		rt.ring_echo_t = maxf(0.0, float(rt.ring_echo_t) - dt)
		if float(rt.ring_echo_t) <= 0.0:
			_emit_yard_noise(game, 24.0, 2.8)
			game._sound_at("iron_release", YARD_HORN, 0.88)

	if float(rt.ring_t) > 0.0:
		rt.ring_t = maxf(0.0, float(rt.ring_t) - dt)

	# Gentle first distress call when the player steps into the Observation Room.
	var p := _player_pos(game)
	var in_room := _in_room(p)
	if not bool(rt.heard_intro) and not done and cur == "" and in_room:
		var stage := int(st.get("station_call", 0))
		if stage == 0 or stage >= 7:
			rt.heard_intro = true
			_say(game, rt, "STRAY WIRE", DISTRESS_LINE, 4.6, STRAY_COL)
			game._sound_at("iron_release", ECHO_POS, 1.55)

	# Keep Relay Trunk ticking while the station finale is still undecided.
	var relay_live := not done
	var echo_live := (not done) and (cur == "" or cur == "tested")

	if relay_live:
		_step_relay(game, rt, dt, in_room)
	else:
		rt.relay_pulse = maxf(0.0, float(rt.relay_pulse) - dt * 2.0)

	if echo_live:
		_step_echo(game, rt, dt, in_room)
	else:
		rt.echo_pulse = maxf(0.0, float(rt.echo_pulse) - dt * 2.0)

	_animate(st, rt, reduced_motion, reduced_effects)


static func interact(game, use := false) -> String:
	var rt := runtime(game)
	if rt.is_empty() or not is_instance_valid(game.player):
		return ""
	var st: Dictionary = game._state()
	if bool(st.get("station_done", false)):
		return ""
	var p := _player_pos(game)
	var cur := state_value(st)

	if _near(p, RELAY_USE, REACH_BENCH):
		if use:
			_tap_relay(game, rt)
		return "[ E ] TAP RELAY KEY EARLY"

	if _near(p, ECHO_USE, REACH_BENCH):
		if cur == "cut":
			return "STRAY LINE CUT"
		if cur == "answered":
			return "STRAY LINE TRIPPED"
		if use:
			_tap_echo(game, st, rt)
		return "[ E ] TAP STRAY KEY EARLY" if cur == "" else "[ E ] TEST STRAY KEY AGAIN"

	if _near(p, CUT_USE, REACH_WALL):
		if cur == "cut":
			return "STRAY LINE CUT  •  NORTH ROAD CLEAR"
		if cur == "answered":
			return "STRAY LINE ALREADY TRIPPED"
		if use:
			_cut_line(game, st, rt)
		return "[ E ] CUT THE FALSE LINE" if cur == "tested" else "[ E ] CUT THE STRAY LINE"

	if _near(p, ANSWER_USE, REACH_WALL):
		if cur == "cut":
			return "STRAY LINE CUT"
		if cur == "answered":
			return "STRAY CALL ANSWERED  •  YARD HORN RANG OUT"
		if use:
			_answer_line(game, st, rt)
		return "[ E ] ANSWER THE LOOP ANYWAY" if cur == "tested" else "[ E ] ANSWER THE STRAY CALL"

	return ""


# =============================================================================
# Rhythm & Early-Tap Mechanics
# =============================================================================

static func relay_in_early_window(rt: Dictionary) -> bool:
	return float(rt.get("relay_react_t", 0.0)) <= 0.0 and float(rt.get("relay_clock", 0.0)) >= RELAY_EARLY_START


static func echo_in_early_window(rt: Dictionary) -> bool:
	return float(rt.get("echo_clock", 0.0)) >= ECHO_EARLY_START


static func _step_relay(game, rt: Dictionary, dt: float, audible: bool) -> void:
	rt.relay_pulse = maxf(0.0, float(rt.relay_pulse) - dt)
	var react := float(rt.relay_react_t)
	if react > 0.0:
		react = maxf(0.0, react - dt)
		rt.relay_react_t = react
		# Living operator pauses, then answers with a double-tap.
		var done_count := int(rt.relay_reply_done)
		if done_count == 0 and react <= 1.85:
			rt.relay_reply_done = 1
			rt.relay_pulse = BEAT_PULSE
			rt.relay_pending = 3
			if audible:
				game._sound_at("key_turn", RELAY_POS, 1.38)
		elif done_count == 1 and react <= 1.38:
			rt.relay_reply_done = 2
			rt.relay_pulse = BEAT_PULSE
			rt.relay_pending = 3
			if audible:
				game._sound_at("key_turn", RELAY_POS, 1.38)
		if react <= 0.0:
			# Resume the sorting count cleanly from a fresh rest.
			rt.relay_clock = RELAY_EARLY_START
			rt.relay_last_beat = 2
	else:
		var prev := float(rt.relay_clock)
		var next := prev + dt
		if next >= RELAY_CYCLE:
			next = fmod(next, RELAY_CYCLE)
			rt.relay_last_beat = -1
		rt.relay_clock = next
		for i in RELAY_BEATS.size():
			var bt := float(RELAY_BEATS[i])
			if int(rt.relay_last_beat) < i and next >= bt:
				rt.relay_last_beat = i
				rt.relay_pulse = BEAT_PULSE
				rt.relay_pending = 1
				if audible:
					game._sound_at("key_turn", RELAY_POS, 1.08 + float(i) * 0.06)

	rt.relay_tape_t = float(rt.relay_tape_t) + dt
	if float(rt.relay_tape_t) >= TAPE_STEP:
		rt.relay_tape_t = fmod(float(rt.relay_tape_t), TAPE_STEP)
		_push_mark(rt.relay_marks, int(rt.relay_pending))
		rt.relay_pending = 0
		_refresh_tape(rt.relay_slots, rt.relay_marks, rt.mats)


static func _step_echo(game, rt: Dictionary, dt: float, audible: bool) -> void:
	rt.echo_pulse = maxf(0.0, float(rt.echo_pulse) - dt)
	var next := float(rt.echo_clock) + dt
	if next >= ECHO_CYCLE:
		next = fmod(next, ECHO_CYCLE)
		rt.echo_last_beat = -1
	rt.echo_clock = next
	for i in ECHO_BEATS.size():
		var bt := float(ECHO_BEATS[i])
		if int(rt.echo_last_beat) < i and next >= bt:
			rt.echo_last_beat = i
			rt.echo_pulse = BEAT_PULSE
			rt.echo_pending = 1
			if audible:
				game._sound_at("key_turn", ECHO_POS, 0.82)

	rt.echo_tape_t = float(rt.echo_tape_t) + dt
	if float(rt.echo_tape_t) >= TAPE_STEP:
		rt.echo_tape_t = fmod(float(rt.echo_tape_t), TAPE_STEP)
		_push_mark(rt.echo_marks, int(rt.echo_pending))
		rt.echo_pending = 0
		_refresh_tape(rt.echo_slots, rt.echo_marks, rt.mats)


static func _tap_relay(game, rt: Dictionary) -> void:
	game._sound_at("lever", RELAY_POS, 1.5)
	if float(rt.relay_react_t) > 0.0:
		game._message("THE RELAY OPERATOR IS ALREADY ANSWERING YOUR TAP", 2.4)
		return
	if not relay_in_early_window(rt):
		_push_mark(rt.relay_marks, 2)
		_refresh_tape(rt.relay_slots, rt.relay_marks, rt.mats)
		game._message("MID-COUNT. TAP IN THE QUIET GAP BEFORE THE NEXT BEAT", 2.8)
		return
	# Early tap accepted: the living operator immediately breaks rhythm.
	rt.relay_react_t = 3.1
	rt.relay_reply_done = 0
	rt.relay_pulse = 0.0
	_push_mark(rt.relay_marks, 2)
	_refresh_tape(rt.relay_slots, rt.relay_marks, rt.mats)
	game._message("RELAY TRUNK BROKE RHYTHM AND ANSWERED BACK", 3.4)
	if not bool(rt.relay_tested):
		rt.relay_tested = true
		var who := _shift_speaker(game)
		_say(game, rt, who, "Easy, you came in ahead of the count. Good to feel a live hand on the wire.", 4.2, SHIFT_COL)


static func _tap_echo(game, st: Dictionary, rt: Dictionary) -> void:
	game._sound_at("lever", ECHO_POS, 1.35)
	if not bool(rt.heard_intro):
		rt.heard_intro = true
	if not echo_in_early_window(rt):
		_push_mark(rt.echo_marks, 2)
		_refresh_tape(rt.echo_slots, rt.echo_marks, rt.mats)
		game._message("MID-COUNT. TAP IN THE QUIET GAP BEFORE THE NEXT BEAT", 2.8)
		return
	# Early tap on the loop: mark prints in the gap, arm NEVER breaks step.
	_push_mark(rt.echo_marks, 2)
	_refresh_tape(rt.echo_slots, rt.echo_marks, rt.mats)
	_say(game, rt, "STRAY WIRE", DISTRESS_LINE, 3.8, STRAY_COL)
	game._message("THE ARM DID NOT BREAK STEP. IT IS A CAUGHT LOOP", 4.0)
	if state_value(st) == "":
		st["caller_test"] = "tested"
		_caelen(
			game, rt,
			"It did not break the count. The wire is repeating a caught call.",
			"It did not pause when you tapped ahead of it. That is not a living hand."
		)


static func _cut_line(game, st: Dictionary, rt: Dictionary) -> void:
	var cur := state_value(st)
	if cur == "cut" or cur == "answered":
		return
	# Commit once before moving parts or playing effects.
	st["caller_test"] = "cut"
	rt.heard_intro = true
	_sync_state(game, st, rt)
	game._sound_at("chain_snap", CUT_BOX_POS + Vector3.UP, 1.15)
	game._sound_at("iron_release", YARD_HORN, 0.85)
	game._message("FALSE LINE CUT  •  NORTH ROAD FOLD QUIET AND MARKERS LIT", 4.6)
	_caelen(
		game, rt,
		"Cut clean. The shimmer by the north pole dropped and the amber road lamps came on.",
		"Dead now. Look down the north road. The fold dropped and the marker lamps took hold."
	)
	game._story_event(
		"reach_echo_cut",
		"THE CAUGHT WIRE",
		"A second wire at the listening station kept repeating the same plea for help. When I tapped ahead of its count, the arm never broke step. I pulled its knife switch. Out on the north road the fold collapsed and three old marker lamps came steady.",
		""
	)
	if game.has_method("_on_checkpoint_reached"):
		game._on_checkpoint_reached("reach_echo_cut", "Listening Station")


static func _answer_line(game, st: Dictionary, rt: Dictionary) -> void:
	var cur := state_value(st)
	if cur == "cut" or cur == "answered":
		return
	# Commit once before triggering external noise, weather nudge or dialogue.
	st["caller_test"] = "answered"
	rt.heard_intro = true
	rt.ring_t = 4.5
	rt.ring_echo_t = 2.1
	_sync_state(game, st, rt)

	# Fair, warned consequence: yard horn draws the existing north-road stalker
	# and pulls the next wire storm warning closer (always leaving warning time).
	_emit_yard_noise(game, 24.0, 3.0)
	if not bool(st.get("station_done", false)):
		var w := float(st.get("weather", 0.0))
		if w < 58.0:
			st["weather"] = minf(60.0, w + 16.0)

	game._sound_at("bell_crack", YARD_HORN, 0.92)
	game._sound_at("alarm", YARD_HORN, 0.82)
	_shake(game, 0.14)
	_say(game, rt, "STRAY WIRE", DISTRESS_LINE, 4.0, STRAY_COL)
	game._message("IT WAS A LOOP. THE YARD HORN RANG OUT TOWARD THE NORTH ROAD", 4.8)
	_caelen(
		game, rt,
		"Same words back, beat for beat. The yard horn rang out down the north road. Watch the yard before we leave.",
		"It answered with the exact same words. That ring carried down the north road. Watch the yard before we go out."
	)
	game._story_event(
		"reach_echo_answered",
		"A CAUGHT WIRE",
		"I answered the second distress call at the listening station and got the exact same words back over my own key. A caught loop on the wet wire. The yard horn rang out down the north road before the line tripped.",
		""
	)
	if game.has_method("_on_checkpoint_reached"):
		game._on_checkpoint_reached("reach_echo_answered", "Listening Station")


# =============================================================================
# Visuals & State Sync
# =============================================================================

static func _sync_state(game, st: Dictionary, rt: Dictionary) -> void:
	var cur := state_value(st)
	var cut := cur == "cut"
	var answered := cur == "answered"
	var m: Dictionary = rt.mats

	var cut_lever: Node3D = rt.get("cut_lever")
	if is_instance_valid(cut_lever):
		cut_lever.rotation.x = -0.82 if cut else 0.48
	var cut_lamp: MeshInstance3D = rt.get("cut_lamp")
	if is_instance_valid(cut_lamp):
		cut_lamp.material_override = m.dead if (cut or answered) else m.ice
	var ans_lever: Node3D = rt.get("answer_lever")
	if is_instance_valid(ans_lever):
		ans_lever.rotation.x = -0.52 if answered else 0.12
	var ans_lamp: MeshInstance3D = rt.get("answer_lamp")
	if is_instance_valid(ans_lamp):
		ans_lamp.material_override = m.warn if answered else (m.dead if cut else m.ice)

	var live_wire: Node3D = rt.get("live_wire")
	if is_instance_valid(live_wire):
		live_wire.visible = not cut
	var cut_wire: Node3D = rt.get("cut_wire")
	if is_instance_valid(cut_wire):
		cut_wire.visible = cut

	var yard_spark: MeshInstance3D = rt.get("yard_spark")
	if is_instance_valid(yard_spark):
		yard_spark.visible = not cut
		yard_spark.material_override = m.warn if answered else m.ice
	var yard_light: OmniLight3D = rt.get("yard_light")
	if is_instance_valid(yard_light):
		yard_light.visible = not cut
		yard_light.light_color = WARN_COL if answered else ICE_BLUE
		yard_light.light_energy = 2.8 if answered else 1.2

	# Road safe-path lanterns: lit warm amber once the false line is cut.
	var globes: Array = rt.get("safe_globes", [])
	var lights: Array = rt.get("safe_lights", [])
	for i in globes.size():
		if is_instance_valid(globes[i]):
			(globes[i] as MeshInstance3D).material_override = m.amber if cut else m.dead
	for i in lights.size():
		if is_instance_valid(lights[i]):
			var l := lights[i] as OmniLight3D
			l.visible = cut
			l.light_energy = 3.8 if cut else 0.0

	# Immediately quiet Fold #10 on the north road when cut (even before step).
	if cut and is_instance_valid(game.level_root) and game.level_root.has_meta("reach"):
		var r: Dictionary = game.level_root.get_meta("reach")
		var bells: Array = r.get("bells", [])
		if bells.size() > FOLD_INDEX:
			var b: Dictionary = bells[FOLD_INDEX]
			if is_instance_valid(b.get("node")):
				(b.node as Node3D).visible = false


static func _animate(st: Dictionary, rt: Dictionary, reduced_motion: bool, reduced_effects: bool) -> void:
	var cur := state_value(st)
	var done := bool(st.get("station_done", false))
	var m: Dictionary = rt.mats
	var swing := 0.20 if reduced_motion else 0.36
	var r_on := float(rt.relay_pulse) > 0.0 and not done
	var e_on := float(rt.echo_pulse) > 0.0 and not done and (cur == "" or cur == "tested")

	var r_arm: Node3D = rt.get("relay_arm")
	if is_instance_valid(r_arm):
		r_arm.rotation.z = -swing if r_on else 0.06
	var r_bulb: MeshInstance3D = rt.get("relay_bulb")
	if is_instance_valid(r_bulb):
		r_bulb.material_override = m.amber if r_on else m.dead
	var r_light: OmniLight3D = rt.get("relay_light")
	if is_instance_valid(r_light):
		r_light.light_energy = (1.6 if reduced_effects else 2.6) if r_on else 0.15

	var e_arm: Node3D = rt.get("echo_arm")
	if is_instance_valid(e_arm):
		e_arm.rotation.z = -swing if e_on else (0.06 if (cur == "" or cur == "tested") and not done else -0.02)
	var e_bulb: MeshInstance3D = rt.get("echo_bulb")
	if is_instance_valid(e_bulb):
		e_bulb.material_override = m.ice if e_on else m.dead
	var e_light: OmniLight3D = rt.get("echo_light")
	if is_instance_valid(e_light):
		e_light.light_energy = (1.6 if reduced_effects else 2.6) if e_on else 0.0

	var yard_light: OmniLight3D = rt.get("yard_light")
	if is_instance_valid(yard_light) and yard_light.visible:
		if float(rt.ring_t) > 0.0:
			var pulse := 1.0 if reduced_effects else (0.65 + 0.35 * sin(float(rt.clock) * 14.0))
			yard_light.light_energy = 4.2 * pulse
		elif cur != "answered":
			yard_light.light_energy = 1.2 if reduced_effects else (1.0 + 0.5 * float(e_on))


static func _push_mark(marks: Array, kind: int) -> void:
	marks.pop_back()
	marks.push_front(kind)


static func _refresh_tape(slots: Array, marks: Array, m: Dictionary) -> void:
	for i in mini(slots.size(), marks.size()):
		var bar := slots[i] as MeshInstance3D
		if not is_instance_valid(bar):
			continue
		var kind := int(marks[i])
		bar.visible = kind > 0
		if kind == 1:
			bar.material_override = m.ink
			bar.scale = Vector3(1.0, 1.0, 1.0)
		elif kind == 2:
			bar.material_override = m.ice
			bar.scale = Vector3(1.25, 2.2, 1.35)
		elif kind == 3:
			bar.material_override = m.amber
			bar.scale = Vector3(1.15, 1.8, 1.2)


# =============================================================================
# Geometry Builders
# =============================================================================

static func _build_bench(root: Node3D, game, m: Dictionary, rt: Dictionary) -> void:
	# Solid timber-and-iron work bench along the east side of the Observation Room.
	L.box(root, "echo_bench_top", BENCH_POS + Vector3(0.0, 0.86, 0.0), Vector3(0.92, 0.08, 3.60), m.timber)
	L.box(root, "echo_bench_body", BENCH_POS + Vector3(0.0, 0.41, 0.0), Vector3(0.84, 0.82, 3.44), m.iron)
	L.box(root, "echo_bench_trim", BENCH_POS + Vector3(-0.46, 0.86, 0.0), Vector3(0.04, 0.09, 3.62), m.brass, false)

	# 1. North Set: RELAY TRUNK (true 3-beat sorting rhythm, round amber dome).
	var r_set := _build_sounder(root, game, m, RELAY_POS, true)
	rt.relay_arm = r_set.arm
	rt.relay_bulb = r_set.bulb
	rt.relay_light = r_set.light
	rt.relay_slots = r_set.slots
	Signs.board(_label(root, RELAY_POS + Vector3(0.32, 0.72, 0.0), -PI * 0.5, "RELAY TRUNK", AMBER, 30), -PI * 0.5, m, {"mat": m.iron, "post": 0.72})

	# 2. South Set: STRAY LINE (caught distress call, hooded square ice lamp).
	var e_set := _build_sounder(root, game, m, ECHO_POS, false)
	rt.echo_arm = e_set.arm
	rt.echo_bulb = e_set.bulb
	rt.echo_light = e_set.light
	rt.echo_slots = e_set.slots
	Signs.board(_label(root, ECHO_POS + Vector3(0.32, 0.72, 0.0), -PI * 0.5, "STRAY LINE", ICE_BLUE, 30), -PI * 0.5, m, {"mat": m.iron, "post": 0.72})
	# Small rusted earpiece horn on a short stem so it reads as a second receiver.
	L.cylinder(root, "stray_ear_stem", ECHO_POS + Vector3(0.24, 0.16, 0.54), 0.032, 0.26, m.iron, false, 8)
	var horn := L.cone(root, "stray_ear_horn", ECHO_POS + Vector3(0.24, 0.34, 0.54), 0.03, 0.16, 0.36, m.copper, 12)
	horn.rotation = Vector3(0.0, 0.0, PI * 0.42)


static func _build_sounder(root: Node3D, game, m: Dictionary, pos: Vector3, is_relay: bool) -> Dictionary:
	var tag := "relay" if is_relay else "echo"
	L.box(root, tag + "_plate", pos + Vector3(0.0, 0.03, 0.0), Vector3(0.76, 0.06, 1.24), m.iron, false)
	# Coil yoke on the east half.
	for dz: float in [-0.12, 0.12]:
		L.cylinder(root, tag + "_coil", pos + Vector3(0.18, 0.16, dz), 0.075, 0.22, m.copper if is_relay else m.rust, false, 10)
	# Anvil post under the arm tip (west side).
	L.box(root, tag + "_anvil", pos + Vector3(-0.22, 0.10, 0.0), Vector3(0.12, 0.14, 0.16), m.brass, false)
	# Pivoting brass sounder arm: extends west so its up/down strike is unmistakable.
	var pivot := Node3D.new()
	pivot.name = tag + "_arm_pivot"
	pivot.position = pos + Vector3(0.18, 0.30, 0.0)
	root.add_child(pivot)
	L.box(pivot, tag + "_arm_bar", Vector3(-0.20, 0.0, 0.0), Vector3(0.46, 0.055, 0.07), m.brass, false)
	L.box(pivot, tag + "_arm_hammer", Vector3(-0.40, -0.04, 0.0), Vector3(0.09, 0.10, 0.11), m.brass if is_relay else m.copper, false)

	# Signal lamp: round tall dome on Relay, square hooded blinker on Stray.
	var bulb: MeshInstance3D
	var lamp_pos := pos + Vector3(0.12, 0.44, -0.38)
	if is_relay:
		L.cylinder(root, "relay_lamp_stem", pos + Vector3(0.12, 0.22, -0.38), 0.04, 0.32, m.brass, false, 8)
		var g := L.cylinder(root, "relay_lamp_globe", lamp_pos, 0.11, 0.22, m.dead, false, 12)
		bulb = g.get_child(0) as MeshInstance3D
		L.cone(root, "relay_lamp_cap", lamp_pos + Vector3.UP * 0.15, 0.14, 0.04, 0.09, m.brass, 10)
	else:
		L.box(root, "echo_lamp_stem", pos + Vector3(0.12, 0.20, -0.38), Vector3(0.08, 0.32, 0.08), m.iron, false)
		L.box(root, "echo_lamp_hood", pos + Vector3(0.12, 0.44, -0.38), Vector3(0.22, 0.24, 0.22), m.iron, false)
		var b := L.box(root, "echo_lamp_face", pos + Vector3(0.0, 0.44, -0.38), Vector3(0.04, 0.18, 0.18), m.dead, false)
		bulb = b.get_child(0) as MeshInstance3D
	var light := _omni(root, lamp_pos + Vector3(-0.35, 0.05, 0.0), AMBER if is_relay else ICE_BLUE, 0.0, 4.2)

	# Paper tape strip lying across the south half of the plate, printing marks west.
	var strip_z := 0.34
	L.cylinder(root, tag + "_reel", pos + Vector3(0.28, 0.12, strip_z), 0.09, 0.18, m.brass, false, 10)
	L.box(root, tag + "_paper", pos + Vector3(-0.08, 0.072, strip_z), Vector3(0.62, 0.014, 0.18), m.paper, false)
	var slots: Array = []
	for i in TAPE_SLOTS:
		var x := 0.18 - float(i) * 0.056
		var bar_node := L.box(root, tag + "_mark", pos + Vector3(x, 0.088, strip_z), Vector3(0.028, 0.022, 0.13), m.ink, false)
		var mi := bar_node.get_child(0) as MeshInstance3D
		mi.visible = false
		slots.append(mi)

	# Brass tapping key on the front-west edge.
	L.box(root, tag + "_key_base", pos + Vector3(-0.28, 0.08, -0.32), Vector3(0.18, 0.05, 0.22), m.timber, false)
	L.box(root, tag + "_key_arm", pos + Vector3(-0.28, 0.13, -0.32), Vector3(0.14, 0.03, 0.05), m.brass, false)
	L.cylinder(root, tag + "_key_knob", pos + Vector3(-0.34, 0.16, -0.32), 0.045, 0.04, m.timber, false, 10)

	return {"arm": pivot, "bulb": bulb, "light": light, "slots": slots}


static func _build_wall_controls(root: Node3D, _game, m: Dictionary, rt: Dictionary) -> void:
	# 1. South-East Line-Cut Knife Switch (where the stray copper wire exits).
	L.box(root, "cut_switch_box", CUT_BOX_POS + Vector3(0.0, 0.65, 0.0), Vector3(0.56, 1.30, 0.32), m.iron)
	L.box(root, "cut_switch_face", CUT_BOX_POS + Vector3(0.0, 0.96, -0.17), Vector3(0.42, 0.56, 0.04), m.timber, false)
	var cut_pivot := Node3D.new()
	cut_pivot.name = "cut_lever"
	cut_pivot.position = CUT_BOX_POS + Vector3(0.0, 0.95, -0.20)
	root.add_child(cut_pivot)
	L.box(cut_pivot, "cut_blade", Vector3(0.0, 0.18, -0.05), Vector3(0.07, 0.38, 0.04), m.brass, false)
	L.cylinder(cut_pivot, "cut_grip", Vector3(0.0, 0.37, -0.06), 0.045, 0.22, m.timber, false, 10).rotation.z = PI * 0.5
	rt.cut_lever = cut_pivot
	var cut_lamp_n := L.cylinder(root, "cut_lamp", CUT_BOX_POS + Vector3(0.0, 1.38, -0.05), 0.085, 0.14, m.ice, false, 10)
	rt.cut_lamp = cut_lamp_n.get_child(0) as MeshInstance3D
	_label(root, CUT_BOX_POS + Vector3(0.0, 1.66, -0.08), PI, "LINE CUT", ICE_BLUE, 28)

	# 2. South Wall Stray Reply Horn & Key (east of the south door).
	L.box(root, "answer_box", ANSWER_BOX_POS + Vector3(0.0, 0.56, 0.0), Vector3(0.62, 1.12, 0.32), m.iron)
	L.box(root, "answer_top", ANSWER_BOX_POS + Vector3(0.0, 1.14, 0.0), Vector3(0.68, 0.05, 0.38), m.brass, false)
	var r_horn := L.cone(root, "answer_horn", ANSWER_BOX_POS + Vector3(0.0, 1.38, -0.08), 0.04, 0.18, 0.34, m.brass, 12)
	r_horn.rotation.x = -PI * 0.38
	var ans_pivot := Node3D.new()
	ans_pivot.name = "answer_lever"
	ans_pivot.position = ANSWER_BOX_POS + Vector3(0.0, 1.18, -0.14)
	root.add_child(ans_pivot)
	L.box(ans_pivot, "answer_key_bar", Vector3(0.0, 0.02, -0.11), Vector3(0.10, 0.04, 0.24), m.brass, false)
	L.cylinder(ans_pivot, "answer_key_knob", Vector3(0.0, 0.06, -0.20), 0.05, 0.05, m.timber, false, 10)
	rt.answer_lever = ans_pivot
	var ans_lamp_n := L.cylinder(root, "answer_lamp", ANSWER_BOX_POS + Vector3(0.22, 1.24, -0.05), 0.065, 0.12, m.ice, false, 10)
	rt.answer_lamp = ans_lamp_n.get_child(0) as MeshInstance3D
	_label(root, ANSWER_BOX_POS + Vector3(0.0, 1.66, -0.08), PI, "STRAY REPLY", AMBER, 28)

	# Interior copper lead connecting the Stray Receiver -> Knife Switch -> Reply Box.
	_wire(root, "in_wire_1", ECHO_POS + Vector3(0.32, 0.12, 0.45), Vector3(5.65, DECK_Y + 1.02, -44.32), 0.022, m.copper)
	_wire(root, "in_wire_2", Vector3(5.65, DECK_Y + 1.02, -44.32), CUT_BOX_POS + Vector3(0.28, 1.02, 0.0), 0.022, m.copper)
	_wire(root, "in_wire_3", CUT_BOX_POS + Vector3(-0.28, 1.02, 0.0), ANSWER_BOX_POS + Vector3(0.30, 1.02, 0.0), 0.018, m.copper)


static func _build_exterior(root: Node3D, game, m: Dictionary, rt: Dictionary) -> void:
	# Yard junction pole just south of the station, facing the north road.
	L.cylinder(root, "yard_pole", YARD_POLE + Vector3(0.0, 1.6, 0.0), 0.09, 3.2, m.iron, true, 10)
	L.box(root, "yard_crossarm", YARD_POLE + Vector3(0.0, 2.95, 0.0), Vector3(0.9, 0.10, 0.10), m.timber, false)
	var horn := L.cone(root, "yard_horn", YARD_HORN + Vector3(0.0, 0.05, 0.25), 0.06, 0.28, 0.65, m.brass, 12)
	horn.rotation.x = PI * 0.48
	var spark_n := L.cylinder(root, "yard_spark", YARD_POLE + Vector3(0.0, 3.28, 0.0), 0.14, 0.24, m.ice, false, 10)
	rt.yard_spark = spark_n.get_child(0) as MeshInstance3D
	rt.yard_light = _omni(root, YARD_POLE + Vector3(0.0, 3.3, 0.35), ICE_BLUE, 1.2, 8.5)

	# Live overhead stray wire from south-east Observation Room wall -> Yard Pole -> Fold #10.
	var live_group := Node3D.new()
	live_group.name = "stray_live_wire"
	root.add_child(live_group)
	var wall_exit := Vector3(CUT_BOX_POS.x, DECK_Y + 1.02, -43.95)
	var eave_pin := Vector3(CUT_BOX_POS.x, DECK_Y + 1.18, -41.75)
	_wire(live_group, "wire_deck", wall_exit, eave_pin, 0.024, m.copper)
	_wire(live_group, "wire_drop", eave_pin, YARD_POLE + Vector3(0.0, 3.05, 0.0), 0.024, m.copper)
	_wire(live_group, "wire_road_1", YARD_POLE + Vector3(0.0, 2.95, 0.0), Vector3(3.2, 2.05, -33.0), 0.020, m.copper)
	_wire(live_group, "wire_road_2", Vector3(3.2, 2.05, -33.0), Vector3(2.8, 2.05, -24.5), 0.020, m.copper)
	_wire(live_group, "wire_road_3", Vector3(2.8, 2.05, -24.5), FOLD_POS + Vector3(0.0, 1.5, 0.0), 0.020, m.copper)
	rt.live_wire = live_group

	# Limp hanging wire shown once the player cuts the line.
	var cut_group := Node3D.new()
	cut_group.name = "stray_cut_wire"
	root.add_child(cut_group)
	_wire(cut_group, "wire_limp_wall", wall_exit, Vector3(CUT_BOX_POS.x + 0.1, DECK_Y + 0.15, -43.82), 0.024, m.rust)
	_wire(cut_group, "wire_limp_pole", YARD_POLE + Vector3(0.0, 3.0, 0.0), YARD_POLE + Vector3(0.25, 0.35, -0.35), 0.024, m.rust)
	cut_group.visible = false
	rt.cut_wire = cut_group

	# Three north-road safe-path marker posts with lanterns (unlit until cut).
	for i in SAFE_LAMPS.size():
		var pos: Vector3 = SAFE_LAMPS[i]
		L.box(root, "safe_marker_post_%d" % i, pos + Vector3(0.0, 1.10, 0.0), Vector3(0.16, 2.20, 0.16), m.timber)
		L.box(root, "safe_marker_arm_%d" % i, pos + Vector3(-0.24, 2.08, 0.0), Vector3(0.56, 0.09, 0.10), m.iron, false)
		var g_pos := pos + Vector3(-0.44, 1.84, 0.0)
		var globe := L.cylinder(root, "safe_marker_globe_%d" % i, g_pos, 0.14, 0.30, m.dead, false, 10)
		L.cone(root, "safe_marker_hood_%d" % i, g_pos + Vector3.UP * 0.21, 0.24, 0.05, 0.14, m.brass, 10)
		var l := _omni(root, g_pos + Vector3(-0.25, -0.1, 0.0), AMBER, 0.0, 11.5)
		l.visible = false
		(rt.safe_globes as Array).append(globe.get_child(0))
		(rt.safe_lights as Array).append(l)


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	parent.add_child(l)
	return l


static func _wire(parent: Node3D, node_name: String, a: Vector3, b: Vector3, r: float, mat: Material) -> Node3D:
	var n := L.cylinder(parent, node_name, (a + b) * 0.5, r, a.distance_to(b), mat, false, 6)
	if a.distance_to(b) > 0.001:
		n.quaternion = Quaternion(Vector3.UP, a.direction_to(b))
	return n


static func _label(parent: Node3D, pos: Vector3, rot_y: float, text: String, color: Color, size := 30) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = rot_y
	l.font_size = size
	l.pixel_size = 0.0055
	l.modulate = color
	l.outline_size = 6
	parent.add_child(l)
	return l


static func _mat(color: Color, glow := 0.0, rough := 0.72, metal := 0.1) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


static func _make_mats(game) -> Dictionary:
	var gm: Dictionary = game.mats
	return {
		"timber": gm.timber,
		"iron": gm.iron,
		"brass": gm.brass,
		"copper": gm.copper,
		"rust": _mat(Color("683e2a"), 0.0, 0.82, 0.35),
		"paper": _mat(PAPER_COL, 0.0, 0.92, 0.0),
		"ink": _mat(INK_COL, 0.0, 0.95, 0.0),
		"dead": _mat(DEAD_COL, 0.0, 0.65, 0.25),
		"amber": _mat(AMBER, 3.4, 0.25, 0.0),
		"ice": _mat(ICE_BLUE, 3.0, 0.25, 0.0),
		"warn": _mat(WARN_COL, 3.8, 0.25, 0.0),
	}


# =============================================================================
# Helpers
# =============================================================================

static func _emit_yard_noise(game, radius: float, strength: float) -> void:
	if game.get("noise_events") is Array:
		Sound.emit_noise(game.noise_events, YARD_NOISE_POS, radius, strength)


static func _shift_speaker(game) -> String:
	var who := Station.caller(game)
	match str(who.get("id", "")):
		"nell":
			return "NELL, RELAY TRUNK"
		"tam":
			return "TAM, RELAY TRUNK"
		"lisk":
			return "LISK, RELAY TRUNK"
		_:
			return "MARRIT, RELAY TRUNK"


static func _heart(game) -> String:
	var states: Variant = game.get("level_states")
	if states is Dictionary and (states as Dictionary).get("ch5_orchard") is Dictionary:
		return str(((states as Dictionary)["ch5_orchard"] as Dictionary).get("heart_choice", ""))
	return ""


static func _say(game, rt: Dictionary, speaker: String, line: String, seconds: float, color: Color) -> void:
	(rt.said as Array).append([speaker, line])
	var n: Variant = game.get("narrative")
	if n is Object and is_instance_valid(n) and (n as Object).has_method("say"):
		(n as Object).call("say", speaker, line, seconds, color)


static func _caelen(game, rt: Dictionary, line: String, for_him: String, seconds := 4.2) -> void:
	if _heart(game) == "caelen":
		_say(game, rt, "ILSE", for_him, seconds, ILSE_COL)
	else:
		_say(game, rt, "CAELEN", line, seconds, CAELEN_COL)


static func _setting(game, key: String) -> bool:
	var s: Variant = game.get("settings")
	return s is Dictionary and bool((s as Dictionary).get(key, false))


static func _shake(game, amount: float) -> void:
	var scale := 0.35 if _setting(game, "reduced_motion") else 1.0
	game.camera_shake = maxf(float(game.camera_shake), amount * scale)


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


static func _in_room(p: Vector3) -> bool:
	return p.x > -5.9 and p.x < 5.9 and p.z > -53.9 and p.z < -44.1 and absf(p.y - DECK_Y) < 2.2


static func _near(p: Vector3, at: Vector3, r: float) -> bool:
	return Vector2(p.x - at.x, p.z - at.z).length() <= r and absf(p.y - at.y) < 2.2
