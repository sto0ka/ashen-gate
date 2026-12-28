extends SceneTree

## Chapters VI to XVIII for somebody who runs. A way onward never closes a
## chapter on an unfinished sentence, whether it is pressed or walked into, and
## a choice that cannot be undone waits until its price has been said.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Nave = preload("res://scripts/chapters/cathedral_nave.gd")
const Engine13 = preload("res://scripts/chapters/iron_engine.gd")
const Core = preload("res://scripts/chapters/flesh_core.gd")
const Verdict = preload("res://scripts/chapters/watch_verdict.gd")
const Expedition = preload("res://scripts/chapters/chapter_16_expedition.gd")

const WAYS := [
	["ch6_register", {"press_done": true}, "to_relay"],
	["ch7_relay", {"relay_home": true, "shift_done": true, "exchange_done": true, "line_done": true}, "to_reach"],
	["ch8_reach", {"coil_done": true, "reed_done": true, "station_done": true, "reach_home": true}, "to_glass"],
	["ch9_glass", {"crown_done": true}, "to_breach"],
	["ch10_breach", {"rampart_done": true}, "to_cathedral"],
	["ch11_cathedral", {"descent": 1.0, "cathedral_done": true}, "to_house"],
	["ch12_house", {"house_done": true}, "to_iron"],
	["ch13_iron", {"engine_done": true, "engine_stopped": true, "engine_choice": "ride"}, "to_flesh"],
	["ch14_flesh", {"core_done": true, "core_choice": "key"}, "to_watch"],
	["ch15_watch", {"verdict_done": true, "verdict_choice": "witness"}, "to_expedition"],
	["ch16_expedition", {"notes": 3, "rescued": true, "expedition_done": true, "signal_choice": "walk"}, "to_briars"],
	["ch17_briars", {"briars_done": true, "briars_choice": "plant"}, "to_isle"],
	["ch18_isle", {"village_done": true, "forge_done": true, "witness_done": true, "isle_done": true, "isle_choice": "mend", "passage_book": true}, "to_briars"],
]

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


func mount(id: String, over := {}) -> Dictionary:
	g._init_level_states()
	g.story_flags.clear()
	g.journal_entries.clear()
	var st := Registry.default_state(id)
	st.merge(over, true)
	g.level_states[id] = st
	g.hp = g.max_hp
	g._load_chapter(id, true, false)
	for i in 2:
		await physics_frame
	hush()
	return g._state()


func hush() -> void:
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	g.narrative.set_gameplay_hud_visible(true)


func listen() -> void:
	for i in 900:
		if not g.narrative.is_speaking():
			return
		g.narrative.tick(.1)


func talk() -> void:
	g.narrative.say("CAELEN", "One more thing.", 3.0)
	g.narrative.tick(.1)


func _run() -> void:
	create_timer(100.0).timeout.connect(func() -> void: quit(1))
	g = preload("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	await process_frame
	g.story_director.set_physics_process(false)
	g.story_director.set_process(false)
	TestAudio.install(g)
	for way: Array in WAYS:
		await threshold(way[0], way[1], way[2])
	await leap()
	await loaded_on_the_line()
	await tide()
	await ticket()
	await valve_and_verdict()
	await horns()
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	print("HEARD OUT NORTH %s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(int(failures > 0))


## Chapter X: the bell hangs past the parapet. A leap for it while somebody is
## talking must not be stopped over the drop.
func leap() -> void:
	await mount("ch10_breach", {"rampart_done": true})
	var d = g.story_director
	g.player.global_position = Vector3(0, .06, -50.5)
	d.step_physics(1.0)
	d.step_physics(.02)
	talk()
	for z in [-52.6, -53.4, -53.9, -54.1]:
		g.player.global_position = Vector3(0, 1.6, z)
		d.step_physics(.02)
	check(d.is_transitioning(), "the leap for the bell lands in the bell")
	d._travel = {}
	d._fade_rect.visible = false


## A save made while he was held loads him inside the threshold.
func loaded_on_the_line() -> void:
	for way: Array in [WAYS[3], WAYS[6], WAYS[11]]:
		for quietly in [false, true]:
			await mount(way[0], way[1])
			var d = g.story_director
			var r: Dictionary = d._routes[way[2]]
			var dir: Vector3 = ((r.area as Area3D).global_basis * (r.direction_local as Vector3)).normalized()
			var line: Vector3 = (r.marker as Node3D).global_position
			line.y = (r.area as Node3D).global_position.y - .9
			g.player.global_position = line - dir * .04
			for i in 3:
				d.step_physics(1.0)
			check(not d.is_transitioning(), way[0] + " does not take him by itself")
			if not quietly:
				talk()
				g.player.global_position = line + dir * .05
				d.step_physics(.02)
				check(not d.is_transitioning() and (g.player.global_position - line).dot(dir) < 0.0, way[0] + " still waits after a load")
				listen()
			g.player.global_position = line + dir * .05
			d.step_physics(.02)
			check(d.is_transitioning(), way[0] + " opens after a load")
			d._travel = {}
			d._fade_rect.visible = false


func threshold(id: String, over: Dictionary, way: String) -> void:
	await mount(id, over)
	if id == "ch6_register":
		g.story_flags.append("register_home")
	var d = g.story_director
	var r: Dictionary = d._routes.get(way, {})
	check(not r.is_empty() and d._route_open(r), id + " is open")
	if r.is_empty():
		return
	var dir: Vector3 = ((r.area as Area3D).global_basis * (r.direction_local as Vector3)).normalized()
	var line: Vector3 = (r.marker as Node3D).global_position
	line.y = (r.area as Node3D).global_position.y - .9
	g.player.global_position = line - dir * 1.2
	d.step_physics(1.0)
	d.step_physics(.02)
	check(bool(r.armed), id + " is armed")
	# Walked into, at a run, while somebody speaks.
	talk()
	# In X the line is past the parapet, where nobody is held: see leap().
	for i in (0 if id == "ch10_breach" else 3):
		g.player.global_position = line + dir * .1
		d.step_physics(.02)
		check(not d.is_transitioning(), id + " waits for the sentence")
		check((g.player.global_position - line).dot(dir) < 0.0, id + " holds him at the threshold")
	# Pressed.
	# The diving bell is boarded from the rampart, short of its own aperture.
	if id == "ch10_breach":
		g.player.global_position = Vector3(0, .06, -49.5)
	g._update_prompt()
	var text := str(g.labels.prompt.text)
	check("LET THEM FINISH" in text, "%s says why: '%s'" % [id, text])
	check(not d.request_transition(way) and not d.is_transitioning(), id + " cannot be forced")
	check(d.get_exit_position(way) != null, id + " stays on the map")
	# Then it is an ordinary door again.
	listen()
	g._update_prompt()
	check("[ E ]" in str(g.labels.prompt.text), "%s opens: '%s'" % [id, g.labels.prompt.text])
	g.player.global_position = line + dir * .1
	d.step_physics(.02)
	check(d.is_transitioning(), id + " opens when they are done")
	d._travel = {}
	d._fade_rect.visible = false


## Pressing while they speak only makes it quiet: the choice still asks for its own press.
func cut(prompt: Callable, choices: Array) -> void:
	for choice: String in choices:
		check("CUT THEM SHORT" in prompt.call(choice, false) and g.narrative.is_speaking(), choice + " waits")
	check("CUT THEM SHORT" in prompt.call(choices[0], true), "a press cuts in")
	check(not g.narrative.is_speaking() and not "CONFIRM" in prompt.call(choices[0], false), "and chooses nothing")


## XI. The pin and the tide.
func tide() -> void:
	var st := await mount("ch11_cathedral", {"descent": 1.0})
	var rt := Nave.runtime(g)
	st.cathedral_cradle = false
	Nave._wake_drum(g, st, rt)
	st.erase("pin_from")
	g.narrative.tick(.1)
	for offer in ["name", "roll"]:
		check("HEAR THE CANTOR" in Nave._offer_prompt(g, st, rt, offer, true), offer + " waits for its price")
	check(str(st.cathedral_offer) == "", "nothing is pinned early")
	listen()
	check("CANNOT BE UNDONE" in Nave._offer_prompt(g, st, rt, "name", false), "then the plates open")
	st.cathedral_offer = "name"
	st.cathedral_round = 0.0
	g.narrative.say("THE CANTOR", "It is sung.", 4.6)
	g.narrative.tick(.1)
	check("HEAR THE CANTOR" in Nave._tide_prompt(g, st, rt, "rise", true) and not bool(st.cathedral_done), "the tide waits")
	listen()
	check("CANNOT BE UNDONE" in Nave._tide_prompt(g, st, rt, "rise", false), "then turns")


## XIII. The Conductor explains the ticket, then it can be spent.
func ticket() -> void:
	var st := await mount("ch13_iron", {"engine_ticket": true, "engine_heard": ["stoker", "widow"]})
	var rt := Engine13.runtime(g)
	Engine13._set_regulator(g, st, rt)
	g.narrative.tick(.1)
	cut(func(choice: String, use: bool) -> String: return Engine13._choice_prompt(g, st, rt, choice, use), ["ride", "burn"])
	check(not bool(st.engine_done), "no ticket is spent mid-sentence")
	check("RIDE" in Engine13._choice_prompt(g, st, rt, "ride", false), "then it can be")


func valve_and_verdict() -> void:
	var st := await mount("ch14_flesh", {"core_tender": true, "core_valve": true, "core_assessor": true})
	talk()
	cut(func(choice: String, use: bool) -> String: return Core._choice_prompt(g, st, Core.runtime(g), choice, use), ["key", "blind"])
	check(not bool(st.core_done), "and is not cut")
	st = await mount("ch15_watch", {"verdict_dock": true, "verdict_rusk": true})
	talk()
	cut(func(choice: String, use: bool) -> String: return Verdict._choice_prompt(g, st, Verdict.runtime(g), choice, use), ["witness", "seal"])
	check(not bool(st.verdict_done), "and nothing is on the record")


## XVI. The first press asks Eda. The second waits for all of her answer.
func horns() -> void:
	for i in 2:
		for line in [0.0, .8]:
			var st := await mount("ch16_expedition", {"notes": 3, "rescued": true, "palm_line": line})
			var tag := "horn %d, line %.1f: " % [i, line]
			g.player.global_position = Expedition.CHOICES[i] + Vector3.UP * .06
			Expedition.interact(g, true)
			g.narrative.tick(.1)
			check(str(g.narrative.get_active_line().get("speaker", "")) == "EDA", tag + "she says what it costs")
			for n in 60:
				var said := Expedition.interact(g, true)
				Expedition.step(g, st, .1)
				g.narrative.tick(.1)
				if not g.narrative.is_speaking():
					break
				check("EDA IS SPEAKING" in said and not bool(st.expedition_done), tag + "a hammered key waits")
			check("CONFIRM" in Expedition.interact(g, false), tag + "then the second press counts: " + Expedition.interact(g, false))
			Expedition.interact(g, true)
			check(bool(st.expedition_done), tag + "done")
