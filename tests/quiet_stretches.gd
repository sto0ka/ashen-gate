extends SceneTree

## The long quiet walks and waits each have something in them.
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Eleven = preload("res://scripts/chapters/chapter_11_cathedral.gd")
const Sixteen = preload("res://scripts/chapters/chapter_16_expedition.gd")
const Reach = preload("res://scripts/chapters/chapter_8_reach.gd")
const Call = preload("res://scripts/chapters/reach_echo_call.gd")
const Isle = preload("res://scripts/chapters/isle_story.gd")

class Ears extends "res://tests/smoke.gd".TestAudio:
	var heard := []

	func play_at(_parent: Node3D, sname: String, _pos: Vector3, pitch: float = 1.0, _max_dist: float = 30.0, _vol_db: float = -6.0) -> void:
		heard.append([sname, pitch])

var g
var ears: Ears
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func mount(id: String, over := {}) -> Dictionary:
	g._init_level_states()
	g.story_flags.clear()
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g._load_chapter(id, true, false)
	for i in 2:
		await physics_frame
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	g.narrative.set_gameplay_hud_visible(true)
	return g._state()


func said(part: String) -> bool:
	for i in 60:
		if str(g.narrative._active.get("line", "")).contains(part):
			return true
		g.narrative.tick(.1)
	return false


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	g.audio_3d.stop_all()
	g.audio_3d.queue_free()
	ears = Ears.new()
	g.audio_3d = ears
	g.add_child(ears)

	# XI: high, deep, middle, three times on the way down.
	var st := await mount("ch11_cathedral")
	st.descent = 0.0
	ears.heard.clear()
	var rt: Dictionary = g.level_root.get_meta("cathedral")
	for i in 125:
		if st.descent < 1.0:
			Eleven._descend(g, st, rt, .1 / Eleven.DURATION)
	var code := ears.heard.filter(func(h): return h[0] == "bell").map(func(h): return h[1])
	check(code == [1.17, .59, .78, 1.17, .59, .78, 1.17, .59, .78], "the salvage bell rings its code: %s" % [code])
	st.descent = 0.0
	ears.heard.clear()
	Eleven._descend(g, st, rt, 1.0)
	check(ears.heard.filter(func(h): return h[0] == "bell").is_empty(), "skipping the descent does not ring nine bells at once")

	# XVI: the wait at the horns can be read.
	var ex := Registry.default_state("ch16_expedition")
	ex.cycle = 3.2
	check(Sixteen.status(ex).ends_with("LISTEN  5"), "seconds to listen: " + Sixteen.status(ex))
	ex.cycle = 11.5
	check(Sixteen.status(ex).ends_with("STAND STILL  1"), "seconds to stand still: " + Sixteen.status(ex))

	# VIII: the wire speaks once from the wreck.
	st = await mount("ch8_reach")
	g.story_flags.append("reach_intro")
	g.player.global_position = Reach.Field.COIL + Vector3(5, .1, 0)
	Reach.step(g, st, .05)
	check(st.get("wreck_voice", false) and said(Call.DISTRESS_LINE), "the wreck has a voice")
	g.narrative.clear_chapter()
	Reach.step(g, st, .05)
	check(not said(Call.DISTRESS_LINE), "only once")

	# XVIII: the ferry-keeper calls up when it is over, and not before.
	for done in [false, true]:
		st = await mount("ch18_isle", {"isle_done": done, "village_done": done, "forge_done": done, "witness_done": done, "isle_choice": "mend" if done else ""})
		g.story_flags.append("isle_intro")
		g.player.global_position = Isle.GATE + Vector3(0, .1, 3)
		Isle.step(g, st, .05)
		check(said("Wind's turned") == done, "the keeper calls, done=%s" % done)
	print("QUIET STRETCHES ", "FAIL" if failures else "PASS", ": ", failures, " failures")
	g.free()
	quit(1 if failures else 0)
