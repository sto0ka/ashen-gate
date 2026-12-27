extends SceneTree

## The King over the death screen: who hears him, what he may know, and that he
## never repeats himself or holds up a reload.

const King = preload("res://scripts/depth/king_voice.gd")
const Save = preload("res://scripts/save_system.gd")
const Lockyard = preload("res://scripts/chapters/hollow_lockyard.gd")

var g
var failures := 0
var checks := 0


func _initialize():
	create_timer(240.0).timeout.connect(func():
		printerr("FAIL king voice timeout")
		quit(1))
	call_deferred("run")


func check(ok: bool, label: String):
	checks += 1
	if not ok:
		printerr("FAIL ", label)
		failures += 1


func route(lock: String, offer := ""):
	g.level_states.ch4_hollow.lk_choice = lock
	g.level_states.ch11_cathedral.cathedral_offer = offer


## Die on paper in a chapter without building it.
func die_in(chapter: String, fell := false) -> String:
	var real: String = g.chapter_id
	g.chapter_id = chapter
	var said := King.on_death(g, fell)
	g.chapter_id = real
	g.narrative.clear_chapter()
	return said


func run():
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	g.set_physics_process(false)
	preload("res://tests/smoke.gd").TestAudio.install(g)
	await physics_frame
	King.forget()

	# Nobody hears him before he has a reason to look, or across the sea.
	route("")
	check(die_in("ch9_glass").is_empty(), "no lock choice, no King")
	route("barge")
	for chapter in ["ch1_court", "ch3_kiln", "bonaval", "ch4_hollow", "ch5_orchard", "ch18_isle"]:
		check(die_in(chapter).is_empty(), chapter + " is out of his reach")
	check(not FileAccess.file_exists(King.PATH), "silence leaves no trace")

	# The two routes never share a line, and each chapter has its own.
	var barge := {}
	for c in King.CHAPTER:
		check(Save.CHAPTER_IDS.has(c), c + " exists")
		check(King._in_reach(c), c + " in reach")
	for i in range(King._index(King.FIRST_CHAPTER), King._index(King.LAST_CHAPTER) + 1):
		check(King.CHAPTER.has(Save.CHAPTER_IDS[i]), Save.CHAPTER_IDS[i] + " has its lines")
	for lock in ["barge", "mark"]:
		for c in King.CHAPTER:
			for given in [false, true]:
				var ids := {}
				for option in King.candidates(c, lock, true, given):
					var line: String = option[1]
					check(not ids.has(option[0]), "unique id " + option[0])
					ids[option[0]] = true
					check(line.length() <= 150, "short enough to read: " + line)
					for private_name in ["Hesk", "Pip", "Mara", "Ilse", "Seraphina", "Varrow", "Merrow"]:
						check(not line.contains(private_name), "he can't know " + private_name)
					check(not line.contains("!"), "he never raises his voice: " + line)
					if lock == "barge":
						barge[line] = true
					else:
						check(not barge.has(line), "route line shared: " + line)
						check(not line.contains(King.HIS_NAME), "a filed mark has no name: " + line)
						check(not line.contains("Down is only"), "stranger's line")
					var late: bool = King._index(c) >= King._index("ch11_cathedral")
					if given and late:
						check(not line.contains(King.HIS_NAME), "a given name can't be taken: " + line)

	# One line for the first death in a chapter, then he leaves you alone a while.
	King.forget()
	check(die_in("ch6_register") == King.CHAPTER.ch6_register.barge, "first death in VI")
	check(die_in("ch6_register").is_empty() and die_in("ch6_register").is_empty(), "two quiet deaths")
	check(die_in("ch6_register", true) == King.FALL.barge[0], "a fall is a fall")
	check(die_in("ch7_relay") == King.CHAPTER.ch7_relay.barge, "a new chapter breaks the quiet")

	# He runs out rather than repeating himself.
	for lock in ["barge", "mark"]:
		King.forget()
		route(lock)
		var heard := {}
		var last := ""
		for i in 120:
			var said := die_in("ch9_glass", i % 2 == 0)
			if said.is_empty():
				continue
			check(not heard.has(said), "repeated: " + said)
			heard[said] = true
			last = said
		check(heard.size() == 12, "%s says all twelve, said %d" % [lock, heard.size()])
		check(die_in("ch9_glass").is_empty(), "then silence")
		check(last == King.GENERAL[lock][-1], "his last word is the last one written")

	# Merrow has the name now.
	King.forget()
	route("barge", "name")
	check(die_in("ch10_breach") == King.CHAPTER.ch10_breach.barge, "the Breach comes before Merrow")
	check(die_in("ch12_house") == King.NAME_GIVEN.barge, "he has lost the name")
	route("barge", "roll")
	King.forget()
	check(die_in("ch12_house") == King.CHAPTER.ch12_house.barge, "the Roll route keeps it")

	# A damaged file is an empty one.
	var f := FileAccess.open(King.PATH, FileAccess.WRITE)
	f.store_string('{"heard": 4, "quiet": "x", "chapter": []}')
	f.close()
	check(die_in("ch8_reach") == King.CHAPTER.ch8_reach.barge, "damaged memory")

	# Real deaths, the real subtitle lane and a real reload.
	King.forget()
	route("mark")
	g._load_chapter("ch6_register", true, false)
	await physics_frame
	g.hp = 60
	check(Save.write_save(g, true), "checkpoint")
	g.narrative.clear_chapter()
	g.narrative.say("SERA", "Hold the line open.", 30.0)
	g.hurt_cooldown = 0.0
	g._hurt(9999)
	g.narrative.tick(0.016)
	var live: Dictionary = g.narrative.get_active_line()
	check(g.hp <= 0 and live.get("speaker") == "A VOICE BEYOND THE GATE", "he speaks over everyone")
	check(live.get("line") == King.CHAPTER.ch6_register.mark, "a stranger's line")
	check(g.labels.message.text.contains("PRESS R"), "the way out stays on screen")
	var press := InputEventKey.new()
	press.keycode = KEY_R
	press.pressed = true
	g._unhandled_input(press) if g.has_method("_unhandled_input") else g._input(press)
	check(g.hp > 0, "R works while he is talking")
	check(not g.narrative.is_group_live("king_voice"), "and it stops him")
	check(str(King._memory().heard).contains("mark_ch6_register"), "the reload doesn't make him forget")
	g._kill_player_by_fall("YOU FELL", Color.RED)
	check(not g.narrative.is_group_live("king_voice"), "quiet the second time")
	g._load_game(true)

	# Choosing again at the Great Lock starts him over.
	check(FileAccess.file_exists(King.PATH), "memory on disk")
	Lockyard.KingVoice.forget()
	check(not FileAccess.file_exists(King.PATH), "forgotten")

	g.audio_3d.stop_all()
	g.free()
	await process_frame
	if not failures:
		print("KING VOICE PASS  %d checks" % checks)
	quit(1 if failures else 0)
