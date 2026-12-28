extends SceneTree
## People the player comes back to: a second line instead of the first one again, and
## nobody asks for a thing that is already done. Each chapter is loaded for real and
## every line is taken from the subtitles.
const Chapters = preload("res://scripts/chapters/chapter_registry.gd")
const Smoke = preload("res://tests/smoke.gd")
const Account = preload("res://scripts/chapters/watch_account.gd")
const Clinic = preload("res://scripts/chapters/glass_clinic.gd")
const Quarter = preload("res://scripts/chapters/cathedral_quarter.gd")
const Oath = preload("res://scripts/chapters/briar_oath.gd")
const Isle = preload("res://scripts/chapters/isle_story.gd")
const Village = preload("res://scripts/chapters/isle_village.gd")
const Supper = preload("res://scripts/chapters/register_supper.gd")
const Column = preload("res://scripts/chapters/register_column.gd")
const Heart = preload("res://scripts/chapters/orchard_heart.gd")
const Wicket = preload("res://scripts/chapters/breach_wicket.gd")
const Palm = preload("res://scripts/chapters/expedition_palm.gd")
var game
var failures := 0
var last_prompt := ""


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(150).timeout.connect(func() -> void: quit(1))
	call_deferred("_run")


func _load(chapter: String, over: Dictionary, flags: Array = []) -> void:
	game.story_flags.clear()
	game.journal_entries.clear()
	game.story_flags.append_array(flags)
	var st := Chapters.default_state(chapter)
	st.merge(over, true)
	game.level_states[chapter] = st
	game.hp = game.max_hp
	game._load_chapter(chapter, true, false)
	for i in 3:
		await physics_frame
	_quiet()


func _quiet() -> void:
	game.narrative.queue.clear()
	Smoke.hear_out(game)


## Everything said for one press of E, as one text.
func _press(part, at: Vector3) -> String:
	_quiet()
	game.player.position = at + Vector3.UP * .06
	game.player.velocity = Vector3.ZERO
	last_prompt = part.interact(game, true)
	return _said()


func _said() -> String:
	var said := str(game.narrative._active.get("line", ""))
	for row: Dictionary in game.narrative.queue:
		said += " " + str(row.get("line", ""))
	return said.strip_edges()


func _two(part, at: Vector3, who: String) -> Array[String]:
	var lines: Array[String] = [_press(part, at), _press(part, at), _press(part, at)]
	_check(lines[0] != "" and lines[1] != "" and lines[0] != lines[1], "%s has a second line (%s): %s" % [who, last_prompt, lines])
	_check(lines[2] == lines[0], who + " comes round again")
	return lines


func _run() -> void:
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	Smoke.TestAudio.install(game)
	for i in 3:
		await physics_frame
	await _watch()
	await _glass()
	await _cathedral()
	await _road()
	await _isle()
	await _register()
	await _orchard()
	await _breach()
	await _expedition()
	if failures == 0:
		print("COMING BACK PASS")
	quit(mini(failures, 1))


func _watch() -> void:
	for early: bool in [false, true]:
		await _load("ch15_watch", {"crossed": true, "ward_done": true, "account_choice": "withhold", "early_witness": early}, ["kiln_confession"])
		var said := _press(Account, Account.WITNESS_USE)
		_check(said.contains("east yard") and not said.contains("Snuff") and not said.contains("slip past") and not said.contains("still on the sill"), "Maren knows the lane is empty: " + said)
	await _load("ch15_watch", {"crossed": true, "ward_done": true, "arsenal_done": true})
	_check(not _press(Account, Account.WITNESS_USE).contains("fetch the seal"), "Maren sees the seal")


func _glass() -> void:
	for choice: String in ["copy", "lend"]:
		await _load("ch9_glass", {"clinic_done": true, "clinic_choice": choice, "clinic_wenna": 1, "clinic_kett": true})
		for line in _two(Clinic, Clinic.KETT_USE, "Kett"):
			_check(not line.contains("vault"), "Kett sells no way in any more")
	game.level_states["ch8_reach"] = {"station_choice": "open"}
	await _load("ch9_glass", {"clinic_done": true, "clinic_choice": "copy", "clinic_wenna": 0})
	_check(not _press(Clinic, Clinic.WENNA_USE).contains("Imre"), "Wenna offers no help with a thing that is done")
	_two(Clinic, Clinic.WENNA_USE, "Wenna")


func _cathedral() -> void:
	await _load("ch11_cathedral", {})
	var first := _two(Quarter, Quarter.YSABEL_USE, "Ysabel")
	_check(first[0].contains("three gills") and first[2].contains("three gills"), "Ysabel still tells the way in")
	_check(_press(Quarter, Quarter.DOOR_USE).contains("lever"), "Ysabel explains the door once")
	_two(Quarter, Quarter.DOOR_USE, "Fenn behind the door")
	_check(_two(Quarter, Quarter.FENN_USE, "Fenn beside the shut door")[0].contains("lever"), "Fenn points at the lever")
	await _load("ch11_cathedral", {"quarter_door_open": true, "quarter_asked": true, "quarter_done": true, "quarter_choice": "written", "works_done": true})
	_two(Quarter, Quarter.YSABEL_USE, "Ysabel after")
	_two(Quarter, Quarter.FENN_USE, "Fenn after")


func _road() -> void:
	for choice: String in ["wear", "plant"]:
		await _load("ch17_briars", {"briars_done": true, "briars_choice": choice, "briars_witness": true, "duel_done": true})
		var said := " ".join(_two(Oath, Oath.WITNESS, "the road-mender"))
		_check(said.contains("crown") == (choice == "wear"), "the road-mender saw what was done")


func _isle() -> void:
	await _load("ch18_isle", {"isle_ferry": true, "witness_done": true, "isle_heard": true, "village_elder": true})
	var before := _two(Isle, Isle.KEEPER, "the ferry-keeper")
	_two(Isle, Isle.WITNESS_SEAT, "the Last Witness")
	_two(Village, Village.ELDER, "the elder")
	await _load("ch18_isle", {"isle_ferry": true, "witness_done": true, "isle_heard": true, "isle_done": true, "isle_choice": "mend", "village_elder": true, "village_crew": true, "village_done": true, "forge_done": true})
	_check(_two(Isle, Isle.KEEPER, "the ferry-keeper after")[0] != before[0], "the ferry-keeper has news")
	_two(Isle, Isle.WITNESS_SEAT, "the Last Witness after")
	_two(Village, Village.ELDER, "the elder after")


func _register() -> void:
	game.level_states["ch7_relay"] = {"relay_home": true}
	for choice: String in ["sign", "blank"]:
		await _load("ch6_register", {"press_done": true, "column_choice": choice, "supper": "done"}, ["register_home"])
		var st: Dictionary = game._state()
		var room: Dictionary = game.level_root.get_meta("register")
		var said: Array[String] = []
		for i in 2:
			_quiet()
			game.player.position = Column.LEAF + Vector3(.1, .06, 1)
			Column.interact(game, st, room, true)
			said.append(_said())
		_check(said[0] != "" and said[1] != "" and said[0] != said[1], "Seraphina at the line: %s" % [said])
	_two(Supper, Vector3(Supper.STAND_X, Supper.FLOOR, Supper.BOWL_Z), "the night cook")


func _orchard() -> void:
	await _load("ch5_orchard", {"mill_done": true, "hospital_done": true, "heart_woken": true, "heart_knots": 3, "heart_echo": "caelen", "heart_heard": true, "heart_choice": "caelen", "heart_met": true, "heart_lead": true}, ["heart_hesk_row", "heart_gallery", "heart_pool"])
	var room: Dictionary = Heart._room(game)
	_check(room.ilse.visible, "Ilse is at the tree")
	_two(Heart, room.ilse.position, "Ilse under the tree")


func _breach() -> void:
	await _load("ch10_breach", {"wicket_choice": "admit"}, [Wicket.MOTHER_FLAG])
	game.level_root.get_meta(Wicket.META_KEY).open_t = 1.0
	_two(Wicket, Wicket.ADMIT_SPOTS[1], "the woman with the lantern")


func _expedition() -> void:
	await _load("ch16_expedition", {"expedition_done": true, "palm_route": "long", "rescued": true, "notes": 3}, [Palm.SPOKE_FLAG])
	_two(Palm, Palm.CAMP_EDA, "Eda")
