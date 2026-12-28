extends SceneTree

## The small sounds and words on the emptiest walks: each comes when it should,
## once where it should be once, and not again after a reload.
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Monastery = preload("res://scripts/chapters/monastery.gd")
const Whale = preload("res://scripts/chapters/cathedral_whale.gd")
const Vista = preload("res://scripts/chapters/cathedral_vista.gd")
const Keepsake = preload("res://scripts/chapters/house_keepsake.gd")
const Village = preload("res://scripts/chapters/isle_village.gd")
const Save = preload("res://scripts/save_system.gd")


class Ears extends "res://tests/smoke.gd".TestAudio:
	var heard: Array = []

	func play_at(_parent: Node3D, cue: String, pos: Vector3, pitch := 1.0, _far := 30.0, db := -6.0) -> void:
		heard.append({"cue": cue, "pos": pos, "pitch": pitch, "db": db})

	func count(cue: String) -> int:
		return heard.filter(func(h: Dictionary) -> bool: return h.cue == cue).size()


var g
var ears: Ears
var failures := 0
var checks := 0


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func load_chapter(id: String, changes := {}) -> Dictionary:
	var st := Registry.default_state(id)
	st.merge(changes, true)
	g.level_states[id] = st
	g._load_chapter(id, true, false)
	await physics_frame
	await physics_frame
	ears.heard.clear()
	return g._state()


func stand(at: Vector3) -> void:
	g.player.position = at


func wait(seconds: float) -> void:
	for i in roundi(seconds / .05):
		g._update_puzzles(.05)


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	ears = Ears.new()
	g.audio_3d.free()
	g.audio_3d = ears
	g.add_child(ears)
	await _bells()
	await _whale()
	await _watch()
	await _elder()
	print("QUIET ROADS: %d checks, %d failures" % [checks, failures])
	g.free()
	await process_frame
	quit(1 if failures else 0)


func _bells() -> void:
	var st: Dictionary = await load_chapter("bonaval")
	stand(Vector3(-12, .1, -6))
	wait(8)
	check(ears.count("bell") == 0, "no bells before the table is answered")
	st.answered = true
	stand(Vector3(-1, .1, -20.2))
	wait(8)
	check(ears.count("bell") == 0, "no bells while still at the table")
	stand(Vector3(-12, .1, -6))
	wait(1)
	check(ears.count("bell") == 1 and not st.tolled, "the first bell on the way out")
	wait(8)
	check(ears.count("bell") == 3 and st.tolled, "three bells")
	var pitches: Array = ears.heard.map(func(h: Dictionary) -> float: return h.pitch)
	check(pitches == [.74, 1.0, 1.3], "bread, salt, water")
	for h: Dictionary in ears.heard:
		check(h.pos.distance_to(g.player.position) < 14.0 and h.db < -12.0, "soft, and near enough to hear")
	check(Save.write_save(g), "saved")
	g._load_game(false)
	await physics_frame
	ears.heard.clear()
	stand(Vector3(-12, .1, -6))
	wait(8)
	check(g.chapter_id == "bonaval" and g._state().tolled and ears.count("bell") == 0, "not again after a reload")


func _whale() -> void:
	var st: Dictionary = await load_chapter("ch11_cathedral", {"works_done": true, "gills_done": true, "descent": 1.0, "cathedral_seen": true})
	stand(Vector3(0, .1, -40))
	g.noise_events.clear()
	var rt := Whale._rt(g)
	var v: Dictionary = Vista._resolve_runtime(g)
	for i in 400:
		Whale.step(g, st, .05, Vista)
	check(ears.count("whale_call") == 0, "quiet until a stop is drawn")
	for n in 2:
		st.cathedral_stops = ["moon", "crown"].slice(0, n + 1)
		for i in 100:
			Whale.step(g, st, .05, Vista)
		check(ears.count("whale_call") == n, "not at once")
		for i in 400:
			Whale.step(g, st, .05, Vista)
		check(ears.count("whale_call") == n + 1, "one call after stop %d" % (n + 1))
	check(rt.mode == "idle" and not v.is_empty(), "she only passes")
	# A saved game with stops already drawn does not start with a call.
	st = await load_chapter("ch11_cathedral", {"works_done": true, "gills_done": true, "descent": 1.0, "cathedral_seen": true, "cathedral_stops": ["moon"]})
	for i in 400:
		Whale.step(g, st, .05, Vista)
	check(ears.count("whale_call") == 0, "no call for an old stop")


func _watch() -> void:
	var st: Dictionary = await load_chapter("ch12_house", {"house_arrived": true})
	var rt: Dictionary = g.level_root.get_meta("house")
	for yesterday: bool in [false, true]:
		st.yesterday = yesterday
		stand(Vector3(0, .1, 35.85))
		ears.heard.clear()
		for i in 100:
			Keepsake.step(g, rt, st, .05)
		var n := ears.count("tick")
		check(n in [5, 6] if yesterday else n == 0, "ticks from the drive only yesterday: %d" % n)
	stand(Vector3(0, .1, 0))
	ears.heard.clear()
	for i in 100:
		Keepsake.step(g, rt, st, .05)
	check(ears.count("tick") == 0, "silent from the court")


func _elder() -> void:
	var st: Dictionary = await load_chapter("ch18_isle")
	st.village_seen = true
	var line := func() -> String: return str(g.narrative.sub_text_lbl.text)
	stand(Village.ELDER + Vector3(4, .1, 0))
	wait(.5)
	check(not st.village_sent and not "Ash House" in line.call(), "says nothing of the Ash House at first")
	st.village_done = true
	wait(.5)
	check(st.village_sent and "Ash House" in line.call(), "points the way once the blade-half is taken")
	st = await load_chapter("ch18_isle", {"village_seen": true, "village_done": true, "forge_done": true})
	stand(Village.ELDER + Vector3(4, .1, 0))
	wait(.5)
	check(not st.village_sent, "nothing to say when both are done")
