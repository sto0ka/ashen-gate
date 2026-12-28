extends SceneTree

## One sitting, the whole campaign: from the Court to the last page of the
## passage book, through the real ways out, with one set of choices all along.
## other_life.gd makes every choice the other way.
const TestAudio = preload("res://tests/smoke.gd").TestAudio
const Registry = preload("res://scripts/chapters/chapter_registry.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Save = preload("res://scripts/save_system.gd")
const Ending = preload("res://scripts/ending.gd")

## Chapter, what finishing it leaves behind, and the way onward.
const ROAD := [
	["ch1_court", {"gate_open": true}, "court_to_tower"],
	["ch2_tower", {"boss_dead": true}, "tower_to_kiln"],
	["ch3_kiln", {"act_complete": true}, "kiln_to_quay"],
	["ch4_hollow", {}, "enter_orchard", ["orchard_knock"]],
	["ch5_orchard", {"heart_lead": true}, "to_register"],
	["ch6_register", {"press_done": true}, "to_relay", ["register_home"]],
	["ch7_relay", {"relay_home": true, "shift_done": true, "exchange_done": true, "line_done": true}, "to_reach"],
	["ch8_reach", {"coil_done": true, "reed_done": true, "station_done": true, "reach_home": true}, "to_glass"],
	["ch9_glass", {"clinic_done": true, "rail_done": true, "crown_done": true}, "to_breach"],
	["ch10_breach", {"rampart_done": true}, "to_cathedral"],
	["ch11_cathedral", {"descent": 1.0, "cathedral_done": true}, "to_house"],
	["ch12_house", {"house_done": true}, "to_iron"],
	["ch13_iron", {"engine_done": true, "engine_stopped": true, "pipe_primed": true}, "to_flesh"],
	["ch14_flesh", {"lung_done": true, "loom_done": true, "core_done": true}, "to_watch"],
	["ch15_watch", {"verdict_done": true}, "to_expedition"],
	["ch16_expedition", {"notes": 3, "rescued": true, "expedition_done": true}, "to_briars"],
	["ch17_briars", {"keep_done": true, "barrow_done": true, "duel_done": true, "briars_done": true}, "to_isle"],
	["ch18_isle", {"village_done": true, "forge_done": true, "witness_done": true, "isle_done": true}, "to_briars"],
]

var g
var checks := 0
var failures := 0
var chosen := {}


## Which of the offered answers this life gives.
func pick(offered: Array) -> String:
	return offered.front()


func _initialize() -> void:
	call_deferred("_run")


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", label)


func frames(count: int) -> void:
	for i in count:
		g.hp = g.max_hp
		await physics_frame


func settle(id: String, over: Dictionary, flags: Array) -> void:
	var st: Dictionary = g._state()
	st.merge(over, true)
	for flag: String in flags:
		if not flag in g.story_flags:
			g.story_flags.append(flag)
	for key: String in Remembrance.FACTS:
		var spec: Array = Remembrance.FACTS[key]
		if spec[0] == id:
			chosen[key] = pick(spec[2])
			st[spec[1]] = chosen[key]
	if id == "ch2_tower":
		st.story_world.belfry_shaft_open = true


func remembers(where: String) -> void:
	for key: String in chosen:
		check(Remembrance.fact(g, key) == chosen[key], "%s: %s is still %s" % [where, key, chosen[key]])


func arrived(id: String) -> void:
	check(g.chapter_id == id, "stands in %s, not %s" % [id, g.chapter_id])
	var p: Vector3 = g.player.global_position
	check(p.is_finite() and g.hp > 0, id + ": alive and somewhere")
	check(g.player.is_on_floor(), "%s: on the ground at %s" % [id, p.snappedf(.1)])
	check(not str(g.labels.goal.text).strip_edges().is_empty(), id + ": there is something to do")
	check(not g.story_director.is_transitioning(), id + ": the way in has closed")
	check(not paused, id + ": the game runs")


func _run() -> void:
	create_timer(560.0, true, false, true).timeout.connect(func() -> void: quit(1))
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	TestAudio.install(g)
	g._load_chapter("ch1_court", true, false)
	await frames(20)
	arrived("ch1_court")
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for i in ROAD.size():
		var id: String = ROAD[i][0]
		var way: String = ROAD[i][2]
		var next: String = ROAD[i + 1][0] if i + 1 < ROAD.size() else "ch17_briars"
		settle(id, ROAD[i][1], ROAD[i][3] if ROAD[i].size() > 3 else [])
		# The chapter goes on for a moment with everything in it settled.
		await frames(45)
		remembers(id)
		if i % 6 == 4:
			# Somebody puts the game down here and comes back tomorrow.
			g._save_game()
			g.level_states.clear()
			g.story_flags.clear()
			g._load_game()
			await frames(12)
			check(g.chapter_id == id, "%s: the save opens here" % id)
			remembers(id + " after loading")
		g.narrative.clear_chapter()
		if id == "ch18_isle":
			check(Ending.due(g), "the passage book is due")
			var pages := Ending.book(g)
			check(pages.size() >= 10, "%d people in the book" % pages.size())
			for page: Dictionary in pages:
				check(not str(page.line).strip_edges().is_empty(), "nobody has an empty line: " + str(page.title))
			check(not g.story_director.request_transition(way, true), "nobody sails past the book")
			g._state().passage_book = true
			check(not Ending.due(g), "and it is read once")
		check(g.story_director.request_transition(way, true), "%s: %s is open" % [id, way])
		var waited := 0
		while (g.story_director.is_transitioning() or g.chapter_id != next) and waited < 600:
			waited += 1
			await frames(1)
		await frames(20)
		arrived(next)
		remembers(next)
		var now := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
		check(now <= orphans + 40, "%s: %d nodes left behind, %d at the start" % [next, now, orphans])
		print("%s -> %s, %d nodes, %d pages, %d MB" % [id, next, get_node_count(), g.journal_entries.size(), int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)])
	check(chosen.size() == Remembrance.FACTS.size(), "every choice was made")
	var saved := Save.read_save(true)
	check(str(saved.get("chapter_id", "")) == "ch17_briars", "the last crossing is saved")
	var ids := {}
	for page: Dictionary in g.journal_entries:
		check(not ids.has(page.id), "journal page twice: " + str(page.id))
		ids[page.id] = true
	print("ONE LIFE ", "FAIL" if failures else "PASS", ": ", checks, " checks, ", failures, " failures")
	g.audio_3d.stop_all()
	g.free()
	quit(1 if failures else 0)
