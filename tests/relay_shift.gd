extends SceneTree
## Standalone verification for Chapter VII's opening shift
## (scripts/chapters/relay_shift.gd).
##
## Run with an isolated XDG_DATA_HOME:
##   XDG_DATA_HOME=/tmp/relay_shift_xdg .tools/Godot_v4.7.2-stable_linux.x86_64 \
##       --headless --path . --script tests/relay_shift.gd

const Relay = preload("res://scripts/chapters/relay_shift.gd")
const Smoke = preload("res://tests/smoke.gd")

const DT := 1.0 / 60.0
const CH := "ch7_relay"

var game
var failures: Array[String] = []


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("RELAY SHIFT TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _reset(st: Dictionary) -> Node3D:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	var level := Node3D.new()
	level.name = "RelayShiftTestRoot"
	game.add_child(level)
	game.level_root = level
	game.chapter_id = CH
	game.level_states[CH] = st
	Relay.build(game, level, st)
	await physics_frame
	await physics_frame
	return level


func _at(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _use(pos: Vector3) -> String:
	_at(pos)
	var prompt: String = Relay.interact(game, false)
	Relay.interact(game, true)
	return prompt


## `stride` > 1 steps the chapter several times per physics frame (long waits).
func _tick(st: Dictionary, seconds: float, stride := 1) -> void:
	var frames := int(ceil(seconds / DT))
	for i in frames:
		if i % stride == 0:
			await physics_frame
		Relay.step(game, st, DT)


func _blocked(from: Vector3, to: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = game.level_root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to, 1)
	q.exclude = [game.player.get_rid()]
	return not space.intersect_ray(q).is_empty()


func _north_blocked() -> bool:
	return _blocked(Vector3(0, 1.0, 4.5), Vector3(0, 1.0, 8.9)) or _blocked(Vector3(-3, 1.0, 4.5), Vector3(-3, 1.0, 8.9))


func _south_blocked() -> bool:
	return _blocked(Vector3(0, 1.0, 40.0), Vector3(0, 1.0, 33.5)) or _blocked(Vector3(3, 1.0, 40.0), Vector3(3, 1.0, 33.5))


func _json(st: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(st))


func _routine(st: Dictionary) -> void:
	_use(Relay.CLOCK_USE)
	for key: String in Relay.CARRIERS:
		_use(Relay.HOPPER + Vector3(-0.8, 0, 0))
		if key == "well":
			_use(Relay.WELL_RIM)
		else:
			_use(Relay.BOARD[key].pos + Vector3(0.9, 0, 0))
	_use(Relay.QUILL_DESK + Vector3(0, 0, 1.4))
	for _i in 3:
		_use(Relay.WHEEL_USE)


func _run() -> void:
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func() -> void: game.set_physics_process(false))
	root.add_child(game)
	Smoke.TestAudio.install(game)
	for _i in 4:
		await process_frame
	game.set_physics_process(false)
	game.set_process(false)
	game.hp = game.max_hp
	game.story_flags.append("register_home")
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}

	# ---------------------------------------------------------------------
	# 1. Build: footprint, both doorways open, routine gated on the clock.
	# ---------------------------------------------------------------------
	var st: Dictionary = {}
	await _reset(st)
	var rt: Dictionary = Relay.runtime(game)
	_check(not rt.is_empty(), "runtime missing after build")
	_check(rt.people.size() == 4, "four coworkers expected")
	_check(not _north_blocked(), "north doorway blocked before the cascade")
	_check(not _south_blocked(), "south doorway blocked at start")
	_check(_blocked(Vector3(-10, 1, 4.5), Vector3(-10, 1, 9.5)), "north wall missing beside the doorway")
	_check(_blocked(Vector3(-17.5, 1, 20), Vector3(-14, 1, 20)), "west wall missing")
	var bounds_ok := true
	for node in rt.holder.find_children("*", "StaticBody3D", true, false):
		var p: Vector3 = (node as Node3D).global_position
		if p.x < -16.01 or p.x > 16.01 or p.z < 6.0 or p.z > 38.0:
			bounds_ok = false
			printerr("  outside footprint: ", node.name, " ", p)
	_check(bounds_ok, "a solid body sits outside x -16..16 z 6..38")
	_check(Relay.guide(st).text.contains("TIME CLOCK"), "guide should start at the time clock")
	_at(Relay.HOPPER + Vector3(-0.8, 0, 0))
	_check(Relay.interact(game).contains("CLOCK IN FIRST"), "hopper usable before clocking in")
	_at(Relay.ENTRY)
	_check(Relay.interact(game) == "", "stray prompt at the entry")

	# ---------------------------------------------------------------------
	# 2. Routine: clock in, three carriers, wrong-route refusal, notice.
	# ---------------------------------------------------------------------
	_check(_use(Relay.CLOCK_USE).contains("TIME CLOCK"), "time clock prompt")
	_check(st.get("clocked", false), "clock in failed")
	_check(game.journal_entries.back().body.contains("pens stopped"), "register_home flag not reflected in the shift journal")
	_at(Relay.WHEEL_USE)
	Relay.interact(game, true)
	_check(int(st.get("wheel", 0)) == 0, "wheel turned before the notice")
	_check(_use(Relay.HOPPER + Vector3(-0.8, 0, 0)).contains("QUAY POST"), "first carrier should be for Quay Post")
	_check(st.carry == "quay", "carrier not taken")
	_check(_use(Relay.BOARD.magistrate.pos + Vector3(0.9, 0, 0)).contains("CARRIER IS FOR"), "wrong tube did not refuse")
	_check(st.carry == "quay" and int(st.get("carriers", 0)) == 0, "wrong tube accepted the carrier")
	_check(Relay.guide(st).text.contains("QUAY POST"), "guide should point to Quay Post tube")
	_use(Relay.BOARD.quay.pos + Vector3(0.9, 0, 0))
	_check(int(st.carriers) == 1 and st.carry == "magistrate", "quay delivery failed, or the second carrier went missing")
	_use(Relay.HOPPER + Vector3(-0.8, 0, 0))
	_use(Relay.BOARD.magistrate.pos + Vector3(0.9, 0, 0))
	_use(Relay.HOPPER + Vector3(-0.8, 0, 0))
	_check(st.carry == "well", "third carrier should be Nell's")
	_check(Relay.guide(st).target == Relay.WELL_RIM, "guide should point to the well")
	_use(Relay.WELL_RIM)
	_check(int(st.carriers) == 3, "well delivery failed")
	_check(_use(Relay.WELL_RIM).contains("WELL TUBE"), "Nell not reachable through the well tube")
	_check(Relay.guide(st).text.contains("QUILL"), "guide should send the player to Quill")
	await _tick(st, 0.5)
	_use(Relay.QUILL_DESK + Vector3(0, 0, 1.4))
	_check(st.get("notice", false), "notice not taken")
	_check(game.story_flags.has("relay_notice"), "notice journal missing")

	# ---------------------------------------------------------------------
	# 3. The player opens the trunk: three visible turns, then the cascade.
	# ---------------------------------------------------------------------
	var needle_rest: float = rt.needle.rotation.z
	_use(Relay.WHEEL_USE)
	await _tick(st, 1.0)
	_check(int(st.wheel) == 1 and not st.get("cascade", false), "first quarter turn")
	_check(absf(rt.needle.rotation.z - needle_rest) > 0.5, "gauge needle did not answer the wheel")
	_check(absf(rt.wheel.rotation.z - PI * 0.5) < 0.05, "wheel did not visibly turn")
	_use(Relay.WHEEL_USE)
	_use(Relay.WHEEL_USE)
	_check(st.get("cascade", false), "third turn did not open the trunk")
	_check(not _north_blocked(), "header fell before the timeline")
	await _tick(st, Relay.BURST_T + 0.2)
	_check(rt.lamps[0].light_color == Relay.ALARM, "lamps did not turn to alarm at the burst")
	_at(Relay.WHEEL_USE + Vector3(0, 0, 3))
	await _tick(st, Relay.FALL_T - Relay.BURST_T + 0.6)
	var lit := 0
	for tube: Node3D in rt.tubes:
		if tube.get_meta("speaking", false):
			lit += 1
	_check(lit == rt.tubes.size(), "voice wave did not light every horn (%d/%d)" % [lit, rt.tubes.size()])
	_check(_north_blocked(), "fallen header does not block the north doorway")
	_check(not _south_blocked(), "south doorway blocked after the collapse")
	_check(Relay.jets_live(st), "jets not live after the collapse")
	_check(not rt.people.quill.visible or rt.people.quill.position.z > 31.5, "Quill did not flee south")
	_check(Relay.guide(st).text.contains("RED DUMP"), "guide should point at the dump")
	_at(Relay.WHEEL_USE)
	_check(Relay.interact(game).contains("SHEARED"), "wheel can be closed again")

	# Scald jets shove and hurt, never kill.
	game.hp = 40
	game.hurt_cooldown = 0.0
	var jet_start := Vector3(-6.0, 0.1, 17.3)
	_at(jet_start)
	await _tick(st, 0.1)
	_check(game.hp < 40, "board jet did not scald")
	_check(game.player.global_position.distance_to(jet_start) > 0.1, "board jet did not shove")
	game.hp = 24
	game.hurt_cooldown = 0.0
	_at(jet_start)
	await _tick(st, 0.7)
	_check(game.hp == 24, "jet harmed a badly hurt player")
	game.hp = game.max_hp

	# Hoist refuses while live.
	_at(Relay.CRANK_USE)
	_check(Relay.interact(game).contains("DUMP"), "hoist should refuse until the dump")
	Relay.interact(game, true)
	_check(not st.get("header_up", false), "header lifted while live")

	# Quicksave restore mid-disaster.
	var snap := _json(st)
	_check(snap.size() > 0 and snap.get("cascade", false), "state not JSON-safe")
	await _reset(snap)
	st = snap
	rt = Relay.runtime(game)
	_check(_north_blocked(), "restored header not blocking")
	_check(Relay.jets_live(st) and rt.jets[0].emitting, "restored jets not running")
	_check(not rt.people.quill.visible and not rt.people.dot.visible, "restored coworkers should have fled")

	# ---------------------------------------------------------------------
	# 4. Escape with the rescue: dump, bar, hatch, hoist, north door.
	# ---------------------------------------------------------------------
	_check(_use(Relay.DUMP_USE).contains("RED DUMP"), "dump prompt")
	_check(st.get("dumped", false) and not Relay.jets_live(st), "dump did not kill the jets")
	_check(not rt.jets[0].emitting, "jet particles still on after dump")
	var air_before := float(st.nell_air)
	_check(_use(Relay.WELL_RIM).contains("NEEDS A LONG BAR"), "hatch should need the bar")
	_check(not st.get("nell_saved", false), "Nell saved without the bar")
	_check(Relay.guide(st).text.contains("NELL IS STILL BELOW"), "guide should mention Nell after the dump")
	_check(_use(Relay.CART).contains("BAR"), "bar pickup prompt")
	_check(st.get("has_bar", false), "bar not taken")
	await _tick(st, 1.0)
	_check(float(st.nell_air) < air_before, "well is not filling")
	_check(Relay.guide(st).target == Relay.WELL_RIM, "guide should send the bar holder to the well")
	_check(_use(Relay.WELL_RIM).contains("PRY"), "pry prompt")
	_check(st.get("nell_saved", false), "rescue did not set nell_saved")
	_check(game.story_flags.has("relay_nell_saved"), "rescue journal missing")
	await _tick(st, 2.5)
	_check(rt.people.nell.visible and rt.people.nell.position.y > -0.05, "Nell did not climb out")
	_check(_use(Relay.CRANK_USE).contains("CRANK"), "crank prompt after dump")
	_check(st.get("header_up", false), "hoist did not lift")
	await _tick(st, 3.0)
	_check(not _north_blocked(), "north doorway still blocked after the hoist")
	_check(Relay.guide(st).text.contains("NORTH DOORWAY"), "guide should point north")
	_at(Vector3(0, 0, 9.0))
	await _tick(st, 0.1)
	_check(not st.get("shift_done", false), "shift done before the doorway")
	_at(Vector3(0, 0, 6.3))
	await _tick(st, 0.1)
	_check(st.get("shift_done", false), "walking out the north door did not finish the shift")
	_check(game.story_flags.has("relay_shift_done"), "completion journal missing")
	# Retrace: south stays open and the header stays up after a reload.
	_at(Relay.ENTRY)
	await _tick(st, 0.5)
	_check(not _south_blocked() and not _north_blocked(), "retrace blocked")
	var done := _json(st)
	await _reset(done)
	_check(not _north_blocked() and not _south_blocked(), "reloaded completed room blocks a doorway")
	_check(done.get("nell_saved", false) and done.get("shift_done", false), "flags lost in save")

	# ---------------------------------------------------------------------
	# 5. Second run: Nell is lost when nobody comes. Caelen-mute voice.
	# ---------------------------------------------------------------------
	game.level_states["ch5_orchard"] = {"heart_choice": "caelen"}
	_check(Relay._companion(game) == "ILSE", "Caelen-mute run should give lines to Ilse")
	game.level_states["ch5_orchard"] = {"heart_choice": "ilse"}
	_check(Relay._companion(game) == "CAELEN", "Ilse-rooted run should give lines to Caelen")
	game.level_states.erase("ch5_orchard")
	_check(Relay._companion(game) == "CAELEN", "missing orchard state should default to Caelen")
	var lost: Dictionary = {}
	await _reset(lost)
	_routine(lost)
	_check(lost.get("cascade", false), "routine helper did not reach the cascade")
	_at(Relay.ENTRY)
	await _tick(lost, Relay.FALL_T + Relay.NELL_AIR + 1.0, 20)
	_check(lost.get("nell_lost", false) and not lost.get("nell_saved", false), "Nell should be lost after the air runs out")
	_use(Relay.CART)
	_use(Relay.DUMP_USE)
	_check(_use(Relay.WELL_RIM).contains("SILENT"), "lost well should be silent")
	_check(not lost.get("nell_saved", false), "Nell saved after being lost")
	_use(Relay.CRANK_USE)
	await _tick(lost, 3.0)
	_at(Vector3(2, 0, 6.3))
	await _tick(lost, 0.1)
	_check(lost.get("shift_done", false), "shift cannot finish without the rescue")
	_check(not lost.get("nell_saved", false), "nell_saved leaked into the unrescued run")

	if failures.is_empty():
		print("RELAY SHIFT PASS: routine, cascade, jets, save restore, rescue, loss, exit")
	else:
		printerr("RELAY SHIFT FAILED: %d" % failures.size())
	game.audio_3d.stop_all()
	game.free()
	await create_timer(0.2).timeout
	quit(0 if failures.is_empty() else 1)
