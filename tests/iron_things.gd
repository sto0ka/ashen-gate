extends SceneTree

## What the pages of X and XIII speak of is there to be seen: the clocks, the last
## leaf of the timetable, the drawing on the blanket, and a warning before the deed.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Clocks = preload("res://scripts/chapters/iron_clocks.gd")
const Chapel = preload("res://scripts/chapters/iron_engine.gd")
const Sleeper = preload("res://scripts/chapters/iron_sleeper.gd")

var g
var checks := 0
var failures := 0


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func mount(id: String, before := {}, over := {}) -> void:
	g._init_level_states()
	g.story_flags.clear()
	g.triggered_volumes.clear()
	for other: String in before:
		g.level_states[other] = before[other]
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g._load_chapter(id, true, false)
	g.pause_menu.hide()
	paused = false
	for i in 3:
		await physics_frame


## What a dial says, in minutes, from where its two hands point.
func minutes(pair: Array) -> Array:
	var short := fposmod(-pair[0].rotation.z / TAU, 1.0) * 720.0
	var long := fposmod(-pair[1].rotation.z / TAU, 1.0) * 60.0
	return [roundi(short), roundi(long)]


func dials() -> Array:
	return (g.level_root.get_meta(Clocks.META) as Dictionary).values().map(minutes)


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	TestAudio.install(g)
	g.set_physics_process(false)
	for house: String in ["", "keep"]:
		await mount("ch13_iron", {"ch12_house": {"house_choice": house}})
		check(dials().size() == Clocks.PLACES.size() and dials().all(func(d: Array) -> bool: return d == [400, 40]), "every clock says twenty to seven (%s) %s" % [house, dials()])
	await mount("ch13_iron", {"ch12_house": {"house_choice": "burn"}})
	var lost := dials()
	check(lost[0] != lost[1] and not [400, 40] in lost, "after the fire no two agree " + str(lost))
	check(lost.all(func(d: Array) -> bool: return d[0] % 60 == d[1]), "each still a time a clock can show")
	await mount("ch13_iron", {"ch12_house": {"house_choice": "burn"}}, {"engine_regulator": true})
	check(dials()[0] == dials()[1], "with the regulator set they tick together")
	var rt: Dictionary = g.level_root.get_meta(Chapel.META_KEY)
	check("FLESHWORKS" in rt.leaf.text and rt.leaf.modulate.get_luminance() > .6, "the last leaf can be read on its dark board")
	var cloth: Node3D = g.level_root.find_child("blanket_drawing", true, false)
	check(cloth != null and cloth.global_position.distance_to(Sleeper.RADIO) < 3.6, "the drawing lies beside what it shows")

	await mount("ch10_breach")
	var gate: Area3D = g.level_root.find_child("trigger_breach_gate_approach", true, false)
	var chain := Vector3(6, 0, 26)
	check(gate != null and gate.position.z - 2.0 > chain.z + 2.8, "X: the warning comes before the chain is in reach")
	check(g.player.position.z > gate.position.z + 2.0, "X: and not already on arrival")
	g.player.global_position = gate.position + Vector3.DOWN * 1.9
	for i in 4:
		await physics_frame
	check("breach_gate_note" in g.story_flags or g.triggered_volumes.has("breach_gate_approach"), "X: it is given on the way")
	print("IRON THINGS %s: %d checks, %d failed" % ["PASS" if failures == 0 else "FAILED", checks, failures])
	quit(1 if failures else 0)
