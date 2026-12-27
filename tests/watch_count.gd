extends SceneTree

## Headless verification for Chapter XV (ch15_watch) watch_count: the stove
## billets behind the Last Round, fed by Chapter IX's glass_count winter sheet.

const Count = preload("res://scripts/chapters/watch_count.gd")
const GlassCount = preload("res://scripts/chapters/glass_count.gd")
const City = preload("res://scripts/chapters/chapter_15_watch.gd")
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Save = preload("res://scripts/save_system.gd")
const Account = preload("res://scripts/chapters/watch_account.gd")
const Ward = preload("res://scripts/chapters/watch_ward.gd")
const Arsenal = preload("res://scripts/chapters/watch_arsenal.gd")
const Square = preload("res://scripts/chapters/watch_square.gd")
const Road = preload("res://scripts/chapters/expedition_road.gd")

const CH := "ch15_watch"
const ROW := "534263"
const SHORT_ROW := "433263"

var g
var checks := 0
var failures := 0
var journal_base := 0


func _initialize() -> void:
	create_timer(170.0).timeout.connect(func() -> void:
		printerr("WATCH COUNT TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL ", msg)


func journal_count(id: String) -> int:
	var n := 0
	for e: Dictionary in g.journal_entries:
		if str(e.get("id", "")) == id:
			n += 1
	return n


func journal_body(id: String) -> String:
	for e: Dictionary in g.journal_entries:
		if str(e.get("id", "")) == id:
			return str(e.get("body", ""))
	return ""


func flag_count(id: String) -> int:
	var n := 0
	for f in g.story_flags:
		if str(f) == id:
			n += 1
	return n


func mount(ch9: Dictionary, over: Dictionary = {}, flags: Array = [], core := "blind", heart := "caelen") -> Dictionary:
	g.story_flags.clear()
	g.journal_entries.clear()
	for f: String in flags:
		g.story_flags.append(f)
	g.level_states["ch4_hollow"] = {"customs_way": "filed", "lk_choice": ""}
	g.level_states["ch5_orchard"] = {"heart_choice": heart}
	g.level_states["ch6_register"] = {"column_choice": ""}
	g.level_states["ch14_flesh"] = {"core_choice": core, "core_done": true}
	g.level_states["ch9_glass"] = ch9.duplicate(true)
	var st: Dictionary = Chapters.default_state(CH)
	st.merge({"crossed": true, "verdict_arrived": true}, true)
	st.merge(over, true)
	g.level_states[CH] = st
	g.hp = g.max_hp
	g.unpick_held = false
	g.pause_menu.visible = false
	g.journal_panel.visible = false
	g.map_overlay.visible = false
	g.player.rotation.y = 0.0
	g.pitch = 0.0
	g.head.rotation.x = 0.0
	g._load_chapter(CH, true, false)
	await physics_frame
	await physics_frame
	g.narrative.clear_chapter()
	g.narrative.chapter_timer = 0.0
	journal_base = g.journal_entries.size()
	return g._state()


func rt() -> Dictionary:
	if not g.level_root.has_meta(Count.META):
		return {}
	return g.level_root.get_meta(Count.META)


func at(p: Vector3) -> void:
	g.player.position = Vector3(p.x, .07, p.z)
	g.player.velocity = Vector3.ZERO


func face(target: Vector3) -> void:
	var eye: Vector3 = g.player.position + Vector3(0, 1.55, 0)
	var to: Vector3 = target - eye
	g.player.rotation.y = atan2(-to.x, -to.z)
	g.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	g.head.rotation.x = g.pitch
	flush_camera()


func flush_camera() -> void:
	g.player.force_update_transform()
	g.head.force_update_transform()
	g.camera.force_update_transform()


func step_once(dt: float) -> void:
	g.narrative.tick(dt)
	g._update_puzzles(dt)


func tick(seconds: float, dt := .1) -> void:
	for i in maxi(1, roundi(seconds / dt)):
		step_once(dt)


func tick0() -> void:
	g.narrative.tick(0.0)
	g._update_puzzles(0.0)


func finish_line_now() -> void:
	var n := 0
	while g.narrative.is_group_live("winter_cart") and n < 20:
		g.narrative.tick(1.0)
		n += 1


func reload_save() -> Dictionary:
	var raw: Dictionary = JSON.parse_string(JSON.stringify(Save.serialize_game(g)))
	g._restore_game(raw, "")
	await physics_frame
	await physics_frame
	g.narrative.chapter_timer = 0.0
	flush_camera()
	return g._state()


func pic() -> Dictionary:
	var r := rt()
	var doors: Array = []
	for d: Dictionary in r.homes:
		doors.append({
			"note": str(d.note.text),
			"copy": d.copy.visible,
			"chalk": d.chalk.visible if d.has("chalk") else false,
			"loft": d.loft.visible,
			"child": d.child.visible if d.child != null else false,
			"rider": d.rider.visible if d.has("rider") else false,
		})
	var guards: Array = []
	if r.has("guards"):
		for gd: Node3D in r.guards:
			if gd.visible:
				guards.append({"vis": true, "x": snappedf(gd.position.x, .01), "z": snappedf(gd.position.z, .01)})
			else:
				guards.append({"vis": false})
	var cart := {}
	if r.has("cart"):
		cart = {"vis": r.cart.visible, "x": snappedf(r.cart.position.x, .01), "z": snappedf(r.cart.position.z, .01)}
	return {
		"doors": doors,
		"guards": guards,
		"cart": cart,
		"pointer": r.get("pointer").visible if r.has("pointer") else false,
		"lamp": r.get("lamp").visible if r.has("lamp") else false,
		"cue_visible": r.cue.visible,
		"cue_text": r.cue.text if r.cue.visible else "",
	}


func walk(to: Vector3) -> bool:
	var p: CharacterBody3D = g.player
	for i in 700:
		var d := Vector3(to.x - p.position.x, 0.0, to.z - p.position.z)
		if d.length() < .08:
			p.velocity = Vector3.ZERO
			return true
		p.velocity = d.limit_length(.1) * 60 + Vector3.DOWN * .4
		p.move_and_slide()
	check(false, "blocked walking from %s to %s" % [str(p.position), str(to)])
	return false


func _run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await physics_frame
	g.settings["reduced_motion"] = false

	# =========================================================================
	# 1. No winter key, empty sheet, malformed heads or an old save: nothing built.
	# =========================================================================
	var cases: Array = [
		[{"clinic_done": true}, "no winter key"],
		[{"winter_heads": "------", "winter_sheet": ""}, "empty sheet, no fact"],
		[{"winter_heads": "------", "winter_sheet": "marked"}, "unanswered sheet"],
		[{"winter_heads": "543463", "winter_sheet": "marked"}, "malformed digit"],
		[{"winter_heads": "53426", "winter_sheet": "marked"}, "short row"],
		[{"winter_heads": "53x263", "winter_sheet": "marked"}, "letter in row"],
	]
	for c: Array in cases:
		var ch9: Dictionary = c[0]
		var st0 := await mount(ch9, {}, [], "blind", "caelen")
		var tag := str(c[1])
		check(not g.level_root.has_meta(Count.META), "nothing built: " + tag)
		check(rt().is_empty(), "no runtime dict: " + tag)
		check(g.get_tree().get_nodes_in_group("lane_patrol").is_empty(), "no guards: " + tag)
		check(g.level_root.find_children("winter_jamb", "", true, false).is_empty(), "no doorway: " + tag)
		at(Vector3(-10.55, 0, 36.35))
		g.player.rotation.y = 0.0
		g.pitch = 0.0
		g.head.rotation.x = 0.0
		flush_camera()
		check(City.interact(g, false) == "" and City.interact(g, true) == "", "no prompt: " + tag)
		tick(.3)
		check(not bool(st0.winter_seen) and str(st0.winter_out) == "------"
			and int(st0.winter_copies) == 0 and float(st0.winter_time) == 0.0 and float(st0.winter_ride) == 0.0,
			"state untouched: " + tag)
		check(not g.narrative.is_busy() and not g.narrative.is_group_live("winter_cart"), "no line: " + tag)
		check(journal_count("winter_billets") == 0 and journal_count("winter_cart") == 0, "no journal: " + tag)

	# Old save: missing winter keys in both Chapter IX and Chapter XV.
	await mount({"clinic_done": true}, {}, [], "blind", "caelen")
	var old_raw: Dictionary = JSON.parse_string(JSON.stringify(Save.serialize_game(g)))
	var old_ch15: Dictionary = old_raw["level_states"]["ch15_watch"]
	for key: String in ["winter_seen", "winter_out", "winter_copies", "winter_time", "winter_ride"]:
		old_ch15.erase(key)
	g._restore_game(JSON.parse_string(JSON.stringify(old_raw)), "")
	await physics_frame
	await physics_frame
	var st: Dictionary = g._state()
	check(not g.level_root.has_meta(Count.META) and g.get_tree().get_nodes_in_group("lane_patrol").is_empty(), "old save builds nothing")
	check(not bool(st.get("winter_seen", false)) and str(st.get("winter_out", "------")) == "------"
		and int(st.get("winter_copies", 0)) == 0 and float(st.get("winter_time", 0.0)) == 0.0, "old save state untouched")
	at(Vector3(-10.55, 0, 36.35))
	check(City.interact(g, false) == "" and City.interact(g, true) == "", "old save no prompt")
	tick(.5)
	check(not bool(st.get("winter_seen", false)) and journal_count("winter_billets") == 0, "old save no line or journal")

	# Old Chapter XV keys with a real Chapter IX sheet: defaults merge and it works.
	await mount({"winter_sheet": "marked", "winter_heads": ROW}, {}, [], "blind", "caelen")
	var raw2: Dictionary = JSON.parse_string(JSON.stringify(Save.serialize_game(g)))
	var ch15_2: Dictionary = raw2["level_states"]["ch15_watch"]
	for key: String in ["winter_seen", "winter_out", "winter_copies", "winter_time", "winter_ride"]:
		ch15_2.erase(key)
	g._restore_game(JSON.parse_string(JSON.stringify(raw2)), "")
	await physics_frame
	await physics_frame
	var st_repair: Dictionary = g._state()
	check(g.level_root.has_meta(Count.META) and str(st_repair.winter_out) == "------" and int(st_repair.winter_copies) == 0,
		"old ch15 keys repaired from defaults")
	at(Vector3(-10.55, 0, 36.35))
	check(City.interact(g, false) == "WINTER BILLETS   •   LOOK FOR THE CART GUARD", "repaired old save prompt")

	# =========================================================================
	# 2. All doors blank: no cart, no guards, one journal entry only.
	# =========================================================================
	st = await mount({"winter_heads": "000000", "winter_sheet": "blank"})
	var r := rt()
	check(g.level_root.has_meta(Count.META) and str(r.get("row", "")) == "000000", "blank sheet built")
	check(not r.has("cart") and (r.get("guards", []) as Array).is_empty(), "blank: no cart or guards in runtime")
	check(g.get_tree().get_nodes_in_group("lane_patrol").is_empty(), "blank: no lane_patrol")
	check(r.homes.size() == 6, "blank: six doors built")
	for d: Dictionary in r.homes:
		check(not d.has("chalk") and str(d.note.text) == "", "blank door unmarked")
	at(Vector3(-7.5, 0, 35.8))
	g.player.rotation.y = 0.0
	tick(.2)
	check(bool(st.winter_seen), "blank: entering lane sees the sheet")
	check(journal_count("winter_billets") == 1 and journal_body("winter_billets").contains("No chalk on any of the doors"),
		"blank: billets journal with no chalk line")
	check(journal_count("winter_cart") == 0 and g.journal_entries.size() == journal_base + 1, "blank: exactly one journal entry")
	check(not g.narrative.is_busy() and g.narrative.get_active_line().is_empty(), "blank: no spoken line")
	check(City.interact(g, false) == "" and City.interact(g, true) == "", "blank: no prompt")
	tick(1.0)
	check(float(st.winter_time) == 0.0 and int(st.winter_copies) == 0, "blank: clock never runs, no copies")
	check(journal_count("winter_billets") == 1 and g.journal_entries.size() == journal_base + 1, "blank: still one journal entry")
	check(not r.cue.visible, "blank: no cue")

	# =========================================================================
	# 3. Actions on listed doors; partial copies do not help; full set does.
	# =========================================================================
	st = await mount({"winter_heads": ROW, "winter_sheet": "marked"})
	r = rt()
	check(r.homes.size() == 6 and str(r.row) == ROW, "row built")
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	check(City.interact(g, false) == "WINTER BILLETS   •   LOOK FOR THE CART GUARD", "pre-seen prompt")
	check(City.interact(g, true) == "WINTER BILLETS   •   LOOK FOR THE CART GUARD" and str(st.winter_out) == "------",
		"pre-seen press does nothing")
	face(Vector3(-8.1, 1.4, 34.36))
	step_once(.1)
	check(bool(st.winter_seen) and journal_count("winter_billets") == 1, "guard seen in lane")
	finish_line_now()
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[0], "wipe prompt")
	City.interact(g, true)
	check(str(st.winter_out) == "w-----", "wipe settles door 0")
	check(str(r.homes[0].note.text) == "WIPED" and not r.homes[0].chalk.visible, "wiped visuals")
	check(g.labels.message.text == "CHALK WIPED", "wiped message")
	at(Count.door(1) + Vector3(0, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[1], "loft prompt")
	City.interact(g, true)
	check(str(st.winter_out) == "wm----", "loft settles door 1")
	check(r.homes[1].loft.visible and str(r.homes[1].note.text) == "LOFT", "loft visuals")
	check(g.labels.message.text.contains("UP UNDER THE SLATES"), "loft message")
	# Settled doors are no longer listed: only chalk works on them.
	at(Count.door(0) + Vector3(-.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[2] + "   •   0/6", "chalk prompt on swept door 0")
	City.interact(g, true)
	at(Count.door(1) + Vector3(-.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[2] + "   •   1/6", "chalk count 1/6")
	City.interact(g, true)
	for i in [2, 3, 4]:
		at(Count.door(i) + Vector3(-.5, 0, -1.3))
		check(City.interact(g, false) == Count.PROMPTS[2] + "   •   %d/6" % i, "chalk prompt %d/6" % i)
		City.interact(g, true)
	check(str(st.winter_out) == "wm----", "partial copies settle nothing")
	check(int(st.winter_copies) == 31, "five copies, doors 0 and 1 swept plus doors 2-4 listed")
	check(r.guards[0].visible and r.cart.visible, "partial copies leave the party active")
	tick0()
	check(r.cue.visible and r.cue.text.contains("STOVE CART") and r.cue.text.contains(GlassCount.HOMES[2])
		and r.cue.text.contains("16s"), "partial copies leave cue on door 2")
	at(Count.door(5) + Vector3(-.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[2] + "   •   5/6", "chalk prompt 5/6")
	City.interact(g, true)
	check(str(st.winter_out) == "wmcccc", "full set of copies settles remaining doors as passed")
	check(int(st.winter_copies) == 63, "all six copies set")
	check(g.labels.message.text.contains("SIX IDENTICAL DOORS"), "copies message")
	check(journal_count("winter_cart") == 1 and journal_body("winter_cart").contains("Six copies of the same figures"),
		"copies journal")
	check(journal_count("winter_billets") == 1, "billets journal stays once")
	for i in [2, 3, 4, 5]:
		check(str(r.homes[i].note.text) == "PASSED" and r.homes[i].copy.visible and not r.homes[i].chalk.visible,
			"passed door %d visuals" % i)
	check(not r.cart.visible and not r.guards[0].visible and not r.guards[1].visible, "full set hides the party")
	tick0()
	check(not r.cue.visible, "full set hides cue")
	at(Vector3(-7.5, 0, 35.8))
	face(Vector3(-8.1, 1.4, 34.36))
	st = await reload_save()
	check(str(st.winter_out) == "wmcccc" and int(st.winter_copies) == 63, "copies survive reload")
	check(not rt().has("cart") and g.get_tree().get_nodes_in_group("lane_patrol").is_empty(),
		"copies-only result rebuilds no party")
	check(str(rt().homes[0].note.text) == "WIPED" and str(rt().homes[1].note.text) == "LOFT"
		and str(rt().homes[5].note.text) == "PASSED", "copies notes survive reload")
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 1
		and journal_body("winter_cart").contains("Six copies"), "copies journals not repeated on reload")
	tick(.5)
	check(not g.narrative.is_busy() and journal_count("winter_cart") == 1, "no line repeat after copies reload")

	# Unlisted doors (- or 0) can only be chalked.
	st = await mount({"winter_heads": "50----", "winter_sheet": "marked"})
	r = rt()
	check(str(r.row) == "50----" and r.homes.size() == 6, "mixed row built")
	at(Count.door(1) + Vector3(.5, 0, -1.3))
	face(r.guards[0].position + Vector3.UP * 1.4)
	step_once(.1)
	finish_line_now()
	at(Count.door(1) + Vector3(.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[2] + "   •   0/6", "blank-decision door only offers chalk")
	City.interact(g, true)
	check(str(st.winter_out) == "------" and int(st.winter_copies) == (1 << 1), "blank-decision door chalked, not wiped")
	at(Count.door(1) + Vector3(0, 0, -1.3))
	check(City.interact(g, false) == "ALREADY CHALKED", "blank-decision loft side is still chalk")
	check(City.interact(g, true) == "ALREADY CHALKED", "blank-decision already chalked")
	at(Count.door(3) + Vector3(.5, 0, -1.3))
	City.interact(g, true)
	check(str(st.winter_out) == "------" and (int(st.winter_copies) & (1 << 3)) != 0, "unanswered door chalked, not wiped")
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[0], "listed door 0 wipe prompt")
	City.interact(g, true)
	check(str(st.winter_out) == "w-----", "listed door 0 wiped")
	check(journal_count("winter_cart") == 1 and journal_body("winter_cart") == "The cart went empty.", "wipe-only journal")
	check(not r.guards[0].visible and not r.cart.visible, "wipe-only hides the party")

	# =========================================================================
	# 4 and 6. Time: 16 s then 8 s each; pauses, line, leaving. Save and reload
	# through the real save system at every stage.
	# =========================================================================
	st = await mount({"winter_heads": ROW, "winter_sheet": "marked"})
	r = rt()
	check(g.get_tree().get_nodes_in_group("lane_patrol").size() == 2 and r.guards.size() == 2, "two guards in lane_patrol")
	check(r.guards[0].visible and r.guards[1].visible, "guards visible while active")
	# (a) save and reload before entry.
	at(Vector3(-7.5, 0, 35.8))
	g.player.rotation.y = PI
	g.pitch = 0.0
	g.head.rotation.x = 0.0
	flush_camera()
	tick(.2)
	check(not bool(st.winter_seen), "reload a: before entry")
	tick0()
	var pic_a := JSON.stringify(pic())
	st = await reload_save()
	r = rt()
	check(not bool(st.winter_seen) and str(st.winter_out) == "------", "reload a: state kept")
	check(g.level_root.has_meta(Count.META) and not g.narrative.is_group_live("winter_cart") and not g.narrative.is_busy(),
		"reload a: rebuilt, no line")
	tick0()
	check(JSON.stringify(pic()) == pic_a, "reload a: same picture")
	check(journal_count("winter_billets") == 0 and journal_count("winter_cart") == 0, "reload a: no journal")
	# Clock does not run before the guard is seen.
	check(not g.camera.is_position_in_frustum(rt().guards[0].position + Vector3.UP * 1.4), "guard behind camera before look")
	tick(1.0)
	check(not bool(st.winter_seen) and float(st.winter_time) == 0.0, "clock does not run before guard seen")
	check(journal_count("winter_billets") == 0 and not g.narrative.is_group_live("winter_cart") and not g.narrative.is_busy(),
		"no line before guard seen")
	face(rt().guards[0].position + Vector3.UP * 1.4)
	check(g.camera.is_position_in_frustum(rt().guards[0].position + Vector3.UP * 1.4), "guard now in view")
	step_once(.1)
	check(bool(st.winter_seen) and g.narrative.is_group_live("winter_cart"), "guard seen, opening line plays")
	check(journal_count("winter_billets") == 1 and journal_body("winter_billets").contains("stove sheet"), "billets journal")
	var line: Dictionary = g.narrative.get_active_line()
	check(not line.is_empty() and str(line).contains("Lamp Square billets"), "guard opening line")
	check(r.cue.visible and r.cue.text.contains("STOVE CART") and r.cue.text.contains("THIMBLE")
		and r.cue.text.contains("16s"), "cue while opening line plays")
	tick(2.0)
	check(float(st.winter_time) == 0.0 and g.narrative.is_group_live("winter_cart"), "clock waits for opening line")
	var gs := 0
	while g.narrative.is_group_live("winter_cart") and gs < 100:
		step_once(.1)
		gs += 1
	check(not g.narrative.is_group_live("winter_cart") and bool(st.winter_seen), "opening line ends once")
	check(journal_count("winter_billets") == 1 and flag_count("winter_billets") == 1, "one billets journal and flag")
	# Pauses.
	var t0 := float(st.winter_time)
	g.pause_menu.visible = true
	tick(.6)
	check(float(st.winter_time) == t0, "clock stops in pause menu")
	check(not r.cue.visible, "cue hidden in pause")
	g.pause_menu.visible = false
	g.journal_panel.visible = true
	tick(.6)
	check(float(st.winter_time) == t0, "clock stops in journal")
	g.journal_panel.visible = false
	g.map_overlay.visible = true
	tick(.6)
	check(float(st.winter_time) == t0, "clock stops in map")
	g.map_overlay.visible = false
	g.hp = 0
	tick(.6)
	check(float(st.winter_time) == t0, "clock stops at hp 0")
	g.hp = g.max_hp
	at(Vector3(0, 0, 32))
	tick(.6)
	check(float(st.winter_time) == t0, "clock stops outside lane")
	at(Vector3(-7.5, 0, 35.8))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	tick(.6)
	var t1 := float(st.winter_time)
	check(absf(t1 - (t0 + .6)) < .02 and t1 > 0.0, "clock runs back inside")
	at(Vector3(0, 0, 32))
	tick(.5)
	check(float(st.winter_time) == t1, "clock stops again outside")
	at(Vector3(-7.5, 0, 35.8))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	tick(.5)
	check(absf(float(st.winter_time) - (t1 + .5)) < .02, "clock resumes after leaving and returning")
	# (b) save and reload in the middle of a search.
	tick(3.0)
	check(str(st.winter_out) == "------" and float(st.winter_time) > 3.0 and float(st.winter_time) < 5.5, "reload b: mid-search")
	at(Count.door(2) + Vector3(-.5, 0, -1.3))
	City.interact(g, true)
	check(int(st.winter_copies) == (1 << 2), "reload b: partial copy set")
	at(Vector3(-7.5, 0, 35.8))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	tick0()
	var time_b := float(st.winter_time)
	var pic_b := JSON.stringify(pic())
	var jb_b: int = g.journal_entries.size()
	st = await reload_save()
	r = rt()
	check(bool(st.winter_seen), "reload b: seen kept")
	check(typeof(st.winter_time) == TYPE_FLOAT and absf(float(st.winter_time) - time_b) < .01, "reload b: time float kept")
	check(typeof(st.winter_copies) == TYPE_FLOAT and int(st.winter_copies) == 4, "reload b: copies float kept")
	check(typeof(st.winter_ride) == TYPE_FLOAT and typeof(st.winter_out) == TYPE_STRING and typeof(st.winter_seen) == TYPE_BOOL,
		"reload b: value types")
	check(not g.narrative.is_group_live("winter_cart") and not g.narrative.is_busy(), "reload b: no line replay")
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 0 and g.journal_entries.size() == jb_b,
		"reload b: no repeated journal")
	tick0()
	check(JSON.stringify(pic()) == pic_b, "reload b: same picture")
	at(Count.door(2) + Vector3(-.5, 0, -1.3))
	check(City.interact(g, false) == "ALREADY CHALKED" and City.interact(g, true) == "ALREADY CHALKED"
		and int(st.winter_copies) == 4, "reload b: chalk idempotent")
	at(Count.door(4) + Vector3(-.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[2] + "   •   1/6", "reload b: partial copy prompt 1/6")
	at(Vector3(-7.5, 0, 35.8))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	var t_b := float(st.winter_time)
	tick(.5)
	check(absf(float(st.winter_time) - (t_b + .5)) < .03, "reload b: clock resumes")
	# First door after 16 s.
	var before := 0.0
	var steps := 0
	while str(st.winter_out)[0] == "-" and steps < 250:
		before = float(st.winter_time)
		step_once(.1)
		steps += 1
	check(str(st.winter_out) == "t-----", "door 0 taken first")
	check(before >= 15.9 - .02 and before <= 16.0 + .005, "first door waits 16s (before=%.3f)" % before)
	check(float(st.winter_time) == 0.0, "search timer resets after a door")
	check(g.labels.message.text == "THIMBLE   •   TAKEN BY CART", "door 0 message")
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 0, "no cart journal yet")
	# (c) save and reload after some doors are settled.
	tick(.8)
	check(float(st.winter_time) > .5 and float(st.winter_time) < 1.2, "reload c: partway into door 1")
	at(Vector3(-7.5, 0, 35.8))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	tick0()
	var time_c := float(st.winter_time)
	var pic_c := JSON.stringify(pic())
	st = await reload_save()
	r = rt()
	check(str(st.winter_out) == "t-----" and bool(st.winter_seen), "reload c: state kept")
	check(typeof(st.winter_time) == TYPE_FLOAT and absf(float(st.winter_time) - time_c) < .01, "reload c: time float kept")
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 0, "reload c: journals not repeated")
	check(not g.narrative.is_busy(), "reload c: no line replay")
	tick0()
	check(JSON.stringify(pic()) == pic_c, "reload c: same picture")
	check(str(rt().homes[0].note.text) == "CART" and rt().homes[0].rider.visible and not rt().homes[0].loft.visible,
		"reload c: taken door visuals")
	check(rt().guards[0].visible and rt().cart.visible, "reload c: party active for next door")
	check(rt().cue.visible and rt().cue.text.contains("STOVE CART") and rt().cue.text.contains("BASIN"), "reload c: cue for door 1")
	# Doors 1 to 5 in order, 8 s each.
	for d in range(1, 6):
		before = 0.0
		steps = 0
		while str(st.winter_out)[d] == "-" and steps < 150:
			before = float(st.winter_time)
			step_once(.1)
			steps += 1
		check(str(st.winter_out) == "t".repeat(d + 1) + "-".repeat(5 - d), "door %d taken in order" % d)
		check(before >= 7.9 - .02 and before <= 8.0 + .005, "door %d waits 8s (before=%.3f)" % [d, before])
		check(g.labels.message.text == GlassCount.HOMES[d] + "   •   TAKEN BY CART", "door %d message" % d)
	check(not rt().cue.visible, "cue hidden after last door")
	check(journal_count("winter_cart") == 1, "one cart journal at the end")
	check(journal_body("winter_cart") == "I watched them put the people from Thimble, Basin, Wren, Spoon, Boot, Kite on the cart.",
		"cart journal text")
	check(not journal_body("winter_cart").contains("cupboard"), "no cupboard line when not short")
	check(not rt().guards[0].visible and not rt().guards[1].visible and not rt().guards[0].is_visible_in_tree(),
		"guards hidden after last door")
	check(g.get_tree().get_nodes_in_group("lane_patrol").size() == 2, "guards remain in lane_patrol, hidden")
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	check(City.interact(g, false) == "TAKEN ON THE STOVE CART", "taken prompt")
	# (d) save and reload while the cart is leaving.
	at(Vector3(-7.5, 0, 35.8))
	tick(1.0)
	check(float(st.winter_ride) > .8 and float(st.winter_ride) < 1.3, "reload d: cart leaving")
	tick0()
	var ride_d := float(st.winter_ride)
	var pic_d := JSON.stringify(pic())
	check(rt().cart.visible and not rt().guards[0].visible and not rt().cue.visible, "reload d: cart visible, guards and cue hidden")
	st = await reload_save()
	r = rt()
	check(str(st.winter_out) == "tttttt" and typeof(st.winter_ride) == TYPE_FLOAT
		and absf(float(st.winter_ride) - ride_d) < .01, "reload d: ride float kept")
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 1, "reload d: journals once")
	check(not g.narrative.is_busy() and not g.narrative.is_group_live("winter_cart"), "reload d: no line replay")
	tick0()
	check(JSON.stringify(pic()) == pic_d, "reload d: same picture")
	var rd := float(st.winter_ride)
	tick(.5)
	check(absf(float(st.winter_ride) - (rd + .5)) < .03 and journal_count("winter_cart") == 1, "reload d: cart resumes")
	gs = 0
	while float(st.winter_ride) < 9.0 - 1e-4 and gs < 200:
		step_once(.1)
		gs += 1
	check(absf(float(st.winter_ride) - 9.0) < .01, "reload d: ride stops at RIDE")
	var cart_stop: Vector3 = rt().cart.position
	at(Vector3(-7.5, 0, 35.8))
	tick0()
	var pic_e := JSON.stringify(pic())
	check(rt().cart.visible and not rt().guards[0].visible, "reload e: cart stopped, guards hidden")
	# (e) save and reload after the cart has stopped.
	st = await reload_save()
	r = rt()
	check(typeof(st.winter_ride) == TYPE_FLOAT and absf(float(st.winter_ride) - 9.0) < .01, "reload e: ride 9 float")
	check(str(st.winter_out) == "tttttt", "reload e: outcomes kept")
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 1, "reload e: journals once")
	check(not g.narrative.is_busy(), "reload e: no line replay")
	tick0()
	check(JSON.stringify(pic()) == pic_e, "reload e: same picture")
	check(rt().cart.position.distance_to(cart_stop) < .01, "reload e: same cart spot")
	check(g.get_tree().get_nodes_in_group("lane_patrol").size() == 2 and not rt().guards[0].is_visible_in_tree(),
		"reload e: guards remain hidden after reload")
	tick(2.0)
	check(rt().cart.position.distance_to(cart_stop) < .02 and absf(float(st.winter_ride) - 9.0) < .01, "reload e: cart stays stopped")
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 1, "reload e: no repeated journal")
	st.verdict_choice = "seal"
	tick0()
	check(not rt().guards[0].visible and not rt().guards[1].visible and not rt().pointer.visible
		and not rt().lamp.visible and not rt().cue.visible, "seal after cart stopped: party hidden")
	at(Count.door(0) + Vector3(0, 0, -1.3))
	check(City.interact(g, false) == "" and City.interact(g, true) == "", "seal after cart stopped: empty prompt")

	# =========================================================================
	# 5. A too-small number: child in the cupboard, message, prompt, journal line.
	# =========================================================================
	st = await mount({"winter_heads": "4-----", "winter_sheet": "marked"})
	r = rt()
	check(r.homes[0].child != null and r.homes[1].child == null, "child built only at the short door")
	check(not r.homes[0].child.visible and not r.homes[0].rider.visible, "child and rider hidden during search")
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	face(r.guards[0].position + Vector3.UP * 1.4)
	step_once(.1)
	finish_line_now()
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	check(City.interact(g, false) == Count.PROMPTS[0] + "   •   ONE IN THE CUPBOARD", "short door warns in prompt")
	gs = 0
	while str(st.winter_out)[0] == "-" and gs < 200:
		step_once(.1)
		gs += 1
	check(str(st.winter_out) == "t-----", "short door 0 taken by cart")
	check(r.homes[0].child.visible and r.homes[0].rider.visible and not r.homes[0].loft.visible,
		"child in the cupboard after the cart takes them")
	check(g.labels.message.text == "THIMBLE   •   TAKEN BY CART   •   ONE CHILD LEFT IN THE CUPBOARD", "short message")
	check(City.interact(g, false) == "CUPBOARD OPEN   •   ONE CHILD LEFT BEHIND", "short prompt afterwards")
	check(rt().cart.visible and not rt().guards[0].visible and not rt().cue.visible, "short finish hides guards and cue")
	check(journal_count("winter_cart") == 1, "short run cart journal once")
	check(journal_body("winter_cart") == "I watched them put the people from Thimble on the cart. They took exactly the number I gave them. A cupboard door opened after they left.",
		"short run journal line")
	check(journal_count("winter_billets") == 1, "short run billets journal once")

	# =========================================================================
	# 7. Choices: core blind/key, account "", file, withhold, heart caelen/ilse.
	# =========================================================================
	var combos: Array = [
		["blind", "", "caelen"], ["blind", "file", "ilse"], ["blind", "withhold", "caelen"],
		["key", "", "ilse"], ["key", "file", "caelen"], ["key", "withhold", "ilse"],
	]
	for cb: Array in combos:
		var core: String = cb[0]
		var account: String = cb[1]
		var heart: String = cb[2]
		var st7 := await mount({"winter_heads": ROW, "winter_sheet": "marked"}, {"account_choice": account}, ["kiln_confession"], core, heart)
		var tag := "%s/%s/%s" % [core, account if account != "" else "none", heart]
		check(g.level_root.has_meta(Count.META), "combo meta " + tag)
		check(str(rt().row) == ROW and rt().homes.size() == 6, "combo doors " + tag)
		check(g.get_tree().get_nodes_in_group("lane_patrol").size() == 2, "combo guards " + tag)
		at(Count.door(0) + Vector3(.5, 0, -1.3))
		face(rt().guards[0].position + Vector3.UP * 1.4)
		step_once(.1)
		check(bool(st7.winter_seen) and journal_count("winter_billets") == 1, "combo enters " + tag)
		City.interact(g, true)
		check(str(st7.winter_out) == "w-----", "combo wipe " + tag)
	# Seal.
	st = await mount({"winter_heads": ROW, "winter_sheet": "marked"}, {"verdict_done": true, "verdict_choice": "seal"}, ["kiln_confession"])
	r = rt()
	check(g.get_tree().get_nodes_in_group("lane_patrol").size() == 2, "seal: guards still exist in group")
	check(not r.guards[0].visible and not r.guards[1].visible, "seal: guards hidden")
	check(not r.cart.visible and not r.pointer.visible and not r.lamp.visible, "seal: party gone")
	for i in 6:
		at(Count.door(i) + Vector3(0, 0, -1.3))
		check(City.interact(g, false) == "" and City.interact(g, true) == "", "seal: empty prompt door %d" % i)
	at(Vector3(-7.5, 0, 35.8))
	face(Vector3(-8.1, 1.4, 34.36))
	tick(1.0)
	check(not bool(st.winter_seen) and float(st.winter_time) == 0.0, "seal: search does not start")
	check(journal_count("winter_billets") == 0 and journal_count("winter_cart") == 0 and not g.narrative.is_busy(),
		"seal: no line or journal")
	at(Road.CITY + Vector3(0, 0, 1.0))
	var road_prompt := City.interact(g, false)
	check(road_prompt.contains("FOLLOW THE BLACK EXPEDITION"), "road exit prompt intact: " + road_prompt)
	# Seal set while a search is live.
	st = await mount({"winter_heads": ROW, "winter_sheet": "marked"})
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	step_once(.1)
	finish_line_now()
	tick(2.0)
	check(float(st.winter_time) > 1.5, "pre-seal search running")
	st.verdict_choice = "seal"
	var tw := float(st.winter_time)
	tick(.2)
	check(not rt().guards[0].visible and not rt().guards[1].visible, "sealed mid-search: guards hidden")
	check(not rt().cart.visible and not rt().pointer.visible and not rt().lamp.visible, "sealed mid-search: party gone")
	check(not rt().cue.visible, "sealed mid-search: cue hidden")
	check(float(st.winter_time) == tw, "sealed mid-search: clock stopped")
	for i in 6:
		at(Count.door(i) + Vector3(0, 0, -1.3))
		check(City.interact(g, false) == "" and City.interact(g, true) == "", "sealed mid-search: empty prompt door %d" % i)
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 0, "sealed mid-search journals")

	# =========================================================================
	# 9. Prompts do not hide Chapter XV's own; capsule walks landing to lane,
	#    through the cart, to every door and back to the main route.
	# =========================================================================
	st = await mount({"winter_heads": ROW, "winter_sheet": "marked"}, {}, ["kiln_confession"])
	at(Account.DESK_POS + Vector3(0, 0, 1.2))
	check(City.interact(g, false).contains("SERAPHINA'S ACCOUNT"), "account desk prompt intact: " + City.interact(g, false))
	at(Ward.CELLAR_USE)
	check(City.interact(g, false) == "[ E ] SECURE THE WITNESS LIST", "ward prompt intact")
	at(Arsenal.SEAL_USE)
	check(City.interact(g, false) == "[ E ] STEAL THE COMMAND SEAL", "arsenal prompt intact")
	at(Square.BAR)
	check(City.interact(g, false) == "[ E ] TAKE THE DELIVERY BADGE", "square bar prompt intact")
	at(Vector3(0, 0, 35.5))
	check(City.interact(g, false) == "[ E ] DESCEND TO THE FIRST ENGINE", "lift exit prompt intact")
	at(Vector3(0, 0, 32))
	g.player.rotation.y = 0.0
	g.pitch = 0.0
	g.head.rotation.x = 0.0
	walk(Vector3(-4.5, 0, 32.5))
	walk(Vector3(-8.0, 0, 33.3))
	check(rt().cart.visible, "cart present while walking through its spot")
	walk(Vector3(-8.0, 0, 35.0))
	walk(Vector3(-7.5, 0, 36.35))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	step_once(.1)
	check(bool(st.winter_seen), "walked into lane and saw the guard")
	for i in 6:
		walk(Vector3(Count.door(i).x, 0, 36.35))
		check(City.interact(g, false) == Count.PROMPTS[1], "door %d prompt after walk: %s" % [i, City.interact(g, false)])
		walk(Vector3(Count.door(i).x, 0, 37.25))
		check(City.interact(g, false) == Count.PROMPTS[1], "door %d front reachable: %s" % [i, City.interact(g, false)])
		walk(Vector3(Count.door(i).x, 0, 36.35))
	walk(Vector3(Count.door(0).x - .5, 0, 36.35))
	check(City.interact(g, false) == Count.PROMPTS[2] + "   •   0/6", "door 0 chalk side reachable")
	walk(Vector3(Count.door(5).x + .5, 0, 36.35))
	check(City.interact(g, false) == Count.PROMPTS[0], "door 5 wipe side reachable")
	walk(Vector3(-5.0, 0, 35.0))
	walk(Vector3(-4.0, 0, 32.0))
	walk(Vector3(0, 0, 22.0))
	check(g.player.position.distance_to(Vector3(0, g.player.position.y, 22.0)) < .1, "walked back to main route")
	at(Account.DESK_POS + Vector3(0, 0, 1.2))
	check(City.interact(g, false).contains("SERAPHINA'S ACCOUNT"), "account desk prompt intact after walk")

	# =========================================================================
	# 10. reduced_motion on: no error, same results.
	# =========================================================================
	g.settings["reduced_motion"] = true
	st = await mount({"winter_heads": ROW, "winter_sheet": "marked"})
	r = rt()
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	face(r.guards[0].position + Vector3.UP * 1.4)
	step_once(.1)
	finish_line_now()
	tick(1.0)
	check(r.guards[0].position.distance_to(Vector3(-8.1, 0, 34.36)) < .05, "reduced: guard waits at start early")
	gs = 0
	while float(st.winter_time) < 10.8 and str(st.winter_out)[0] == "-" and gs < 150:
		step_once(.1)
		gs += 1
	check(r.guards[0].position.distance_to(Count.door(0) + Vector3(0, 0, -1.46)) < .05, "reduced: guard snaps to door")
	gs = 0
	while str(st.winter_out)[0] == "-" and gs < 150:
		step_once(.1)
		gs += 1
	check(str(st.winter_out) == "t-----" and g.labels.message.text == "THIMBLE   •   TAKEN BY CART", "reduced: door 0 taken same")
	for i in [1, 2, 3, 4, 5]:
		at(Count.door(i) + Vector3(.5, 0, -1.3))
		City.interact(g, true)
	check(str(st.winter_out) == "twwwww" and journal_count("winter_cart") == 1, "reduced: same outcomes and journal")
	check(journal_body("winter_cart") == "I watched them put the people from Thimble on the cart.", "reduced: same journal text")
	tick(1.0)
	check(float(st.winter_ride) > .8 and float(st.winter_ride) < 1.3, "reduced: ride still timed")
	check(r.cart.position.distance_to(Vector3(-2.48, 0, 20.05)) < .05, "reduced: cart snaps to stop")
	g.settings["reduced_motion"] = false

	# =========================================================================
	# 11. Hammering E for two seconds on a door gives one result.
	# =========================================================================
	st = await mount({"winter_heads": ROW, "winter_sheet": "marked"})
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	face(rt().guards[0].position + Vector3.UP * 1.4)
	step_once(.1)
	finish_line_now()
	at(Count.door(0) + Vector3(.5, 0, -1.3))
	for i in 120:
		step_once(1.0 / 60.0)
		City.interact(g, true)
	check(str(st.winter_out) == "w-----", "hammer: one door settled")
	check(int(st.winter_copies) == 0, "hammer: one result only (copies=%d)" % int(st.winter_copies))
	check(journal_count("winter_billets") == 1 and journal_count("winter_cart") == 0, "hammer: no extra journal")

	# =========================================================================
	# 12. The seal empties a parked cart at once, and after a reload.
	# =========================================================================
	st = await mount({"winter_sheet": "marked", "winter_heads": ROW}, {"winter_seen": true, "winter_out": "tttttt", "winter_ride": 9.0}, [], "blind", "caelen")
	at(Vector3(-10.55, 0, 36.35))
	step_once(.1)
	check(rt().cart.visible and rt().homes.filter(func(d): return d.rider.visible).size() == 6, "six people on the parked cart")
	st.verdict_choice = "seal"
	step_once(.1)
	check(rt().homes.all(func(d): return not d.rider.visible), "the seal empties the cart")
	st = await reload_save()
	check(rt().homes.all(func(d): return not d.rider.visible), "still empty after a reload")

	# =========================================================================
	print("watch count: ", checks, " checks, ", failures, " failures")
	g.audio_3d.stop_all()
	g.queue_free()
	await process_frame
	quit(int(failures > 0))
