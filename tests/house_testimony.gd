extends SceneTree

## Standalone headless regression for Chapter XII — the House of Yesterday
## north wing (scripts/chapters/house_testimony.gd).
##
##   XDG_DATA_HOME=$(mktemp -d) ./run.sh --headless --script tests/house_testimony.gd
## The wing is mounted alone with a stub estate floor south of z -16.

const L = preload("res://scripts/level_builder.gd")
const Hesk = preload("res://scripts/hesk_vigil.gd")
const House = preload("res://scripts/chapters/house_testimony.gd")

const DT := 1.0 / 60.0
const CH := "ch12_house"


class TestAudio extends "res://scripts/audio_3d.gd":
	func set_chapter(_id: String, _acoustics: String = "", _crossfade: float = 0.60) -> void:
		pass

	func play_2d(_cue: String, _pitch: float = 1.0, _volume: float = -6.0) -> void:
		pass

	func play_at(_parent: Node3D, _cue: String, _pos: Vector3, _pitch: float = 1.0, _distance: float = 30.0, _volume: float = -6.0) -> void:
		pass

	func play_speaker_cue(_cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		pass


class TestGame extends "res://scripts/main.gd":
	func _setup_audio() -> void:
		audio_3d = TestAudio.new()
		add_child(audio_3d)


var game: TestGame
var failures: Array[String] = []
var checks := 0


func _initialize() -> void:
	create_timer(180.0).timeout.connect(func() -> void:
		printerr("HOUSE TESTIMONY TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		failures.append(msg)
		printerr("FAIL: ", msg)


func _frames(n: int) -> void:
	for _i in n:
		await physics_frame


func _mount(state: Dictionary, offer := "name", heart := "", flags: Array = [], crown := "", lock := "", tide := "keep") -> Dictionary:
	if is_instance_valid(game.level_root):
		game.remove_child(game.level_root)
		game.level_root.free()
	game.story_flags.clear()
	for f: String in flags:
		game.story_flags.append(f)
	game.journal_entries.clear()
	game.level_root = Node3D.new()
	game.level_root.name = "LevelRoot"
	game.add_child(game.level_root)
	game.chapter_id = CH
	game.level_states[CH] = state
	game.level_states["ch11_cathedral"] = {"cathedral_offer": offer, "cathedral_tide": tide}
	game.level_states["ch5_orchard"] = {"heart_choice": heart}
	game.level_states["ch9_glass"] = {"crown_choice": crown}
	game.level_states["ch4_hollow"] = {"lk_choice": lock}
	game.camera_shake = 0.0
	L.slab(game.level_root, "stub_estate", Rect2(-20.0, -16.0, 40.0, 8.0), 0.0, game.mats.stone, 0.6)
	var st: Dictionary = game._state()
	House.build(game, game.level_root, st)
	_place(House.HUB)
	await _frames(3)
	return st


func _place(pos: Vector3) -> void:
	game.player.global_position = Vector3(pos.x, pos.y + 0.1, pos.z)
	game.player.velocity = Vector3.ZERO


func _pos() -> Vector3:
	return game.player.global_position


func _tick(st: Dictionary, seconds: float) -> void:
	for _i in int(ceil(seconds / DT)):
		House.step(game, st, DT)


func _use(at: Vector3) -> String:
	_place(at)
	var prompt := House.interact(game, false)
	House.interact(game, true)
	return prompt


## The parent's era toggle: ask first, then apply.
func _shift(st: Dictionary, yest: bool) -> bool:
	if bool(st.get("yesterday", true)) == yest:
		return true
	if not House.can_shift(game, st):
		return false
	st.yesterday = yest
	House.set_era(game, st)
	await _frames(2)
	return true


func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	return game.get_world_3d().direct_space_state.intersect_ray(q)


func _floor_y(x: float, z: float, from_y := 6.0) -> float:
	var hit := _ray(Vector3(x, from_y, z), Vector3(x, -3, z))
	return (hit.position as Vector3).y if not hit.is_empty() else -99.0


func _journal(id: String) -> String:
	for j: Dictionary in game.journal_entries:
		if str(j.id) == id:
			return str(j.body)
	return ""


func _speakers() -> Array:
	var out: Array = []
	for s: Array in House.runtime(game).said:
		out.append(str(s[0]))
	return out


func _said() -> String:
	var out := ""
	for s: Array in House.runtime(game).said:
		out += str(s[0]) + ": " + str(s[1]) + "\n"
	return out


func _guide_ok(st: Dictionary, stage: String) -> void:
	var g := House.guide(st)
	_check(g.has("text") and g.has("target") and g.target is Vector3, "guide malformed at %s" % stage)
	_check(str(g.text).length() <= 42, "guide too long at %s: '%s'" % [stage, g.text])


func _bounds_ok() -> bool:
	var ok := true
	var stack: Array = [House.runtime(game).holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var box: AABB = mi.global_transform * mi.mesh.get_aabb()
			if box.position.x < -14.05 or box.end.x > 14.05 or box.position.z < -48.05 or box.end.z > -15.95 or box.position.y < -1.0:
				printerr("out of bounds: ", mi.get_parent().name, " ", box)
				ok = false
	return ok


func _walk(to: Vector3, seconds: float) -> void:
	var body: CharacterBody3D = game.player
	for _i in int(seconds / DT):
		var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
		if d.length() < 0.2:
			break
		var v := d.normalized() * 4.0
		body.velocity.x = v.x
		body.velocity.z = v.z
		body.velocity.y = body.velocity.y - 18.0 * DT if not body.is_on_floor() else -0.5
		body.move_and_slide()
		await physics_frame
	body.velocity = Vector3.ZERO


## Plays from a fresh, gated-open wing to the choice; returns the state.
func _play_to_choice(offer := "name", heart := "", flags: Array = [], crown := "", lock := "", tide := "keep") -> Dictionary:
	var st := await _mount({"workshop_done": true, "garden_done": true, "yesterday": true}, offer, heart, flags, crown, lock, tide)
	_place(House.ENTRY + Vector3(0, 0, -1.0))
	_tick(st, 0.1)
	_use(House.DOOR_USE)
	_use(House.CLOCK_USE)
	await _frames(2)
	_place(House.BOX_USE)
	await _shift(st, false)
	_use(House.BOX_USE)
	await _shift(st, true)
	return st


func _run() -> void:
	game = TestGame.new()
	root.add_child(game)
	await _frames(3)
	game.set_physics_process(false)
	game.set_process(false)

	# 1. Build, footprint, shell, opening.
	var st := await _mount({})
	_check(st.has("house_done") and not bool(st.house_done) and str(st.house_choice) == "", "defaults wrong")
	_check(game.level_root.has_meta(House.META_KEY) and not House.runtime(game).is_empty(), "runtime missing from root meta")
	_check(_bounds_ok(), "geometry escapes x -14..14 z -48..-16")
	_check(absf(_floor_y(0, -17)) < 0.05 and absf(_floor_y(-10, -40)) < 0.05 and absf(_floor_y(10, -20)) < 0.05, "floor not at y 0")
	_check(_ray(Vector3(0, 1.2, -14), Vector3(0, 1.2, -19)).is_empty(), "south opening blocked")
	_check(_ray(Vector3(2.7, 1.2, -14), Vector3(2.7, 1.2, -19)).is_empty() and _ray(Vector3(-2.7, 1.2, -14), Vector3(-2.7, 1.2, -19)).is_empty(), "south opening narrower than ±3")
	_check(not _ray(Vector3(5, 1.2, -14), Vector3(5, 1.2, -19)).is_empty() and not _ray(Vector3(-9, 1.2, -14), Vector3(-9, 1.2, -19)).is_empty(), "south wall missing")
	_check(not _ray(Vector3(0, 5.5, -14), Vector3(0, 5.5, -19)).is_empty(), "no lintel")
	_check(not _ray(Vector3(10, 1.2, -30), Vector3(16, 1.2, -30)).is_empty() and not _ray(Vector3(-10, 1.2, -30), Vector3(-16, 1.2, -30)).is_empty(), "side walls missing")
	_check(not _ray(Vector3(8, 1.2, -44), Vector3(8, 1.2, -50)).is_empty(), "north wall missing")
	_guide_ok(st, "fresh")
	_check(str(House.guide(st).text).contains("ESCAPEMENT"), "guide should ask for the workshop first")
	st.workshop_done = true
	_check(str(House.guide(st).text).contains("LIVING KEY"), "guide should ask for the garden next")

	# 2. Arrival hook (no geometry), both offers.
	var kids: int = House.runtime(game).holder.get_child_count()
	House.arrival(game, st)
	_check(_journal("house_arrival").contains("make room for my name") and bool(st.house_arrived), "name-offer arrival hook missing")
	_check(House.runtime(game).holder.get_child_count() == kids, "arrival built geometry")
	var n := game.journal_entries.size()
	House.arrival(game, st)
	_check(game.journal_entries.size() == n, "arrival fired twice")
	st = await _mount({}, "roll")
	House.arrival(game, st)
	_check(_journal("house_arrival").contains("ask him why"), "roll-offer arrival hook missing")
	_check(_speakers().has("CAELEN"), "Caelen should speak by default")

	# 3. Eras: door, beams, bookcase and the safety check.
	st = await _mount({"workshop_done": true, "garden_done": true, "yesterday": true})
	_check(not _ray(Vector3(0, 1.2, -35), Vector3(0, 1.2, -41)).is_empty(), "locked study door not solid in yesterday")
	_place(Vector3(0, 0, -20))
	_tick(st, 0.1)
	_check(bool(st.house_seen) and _journal("house_north") != "", "entering the wing did not register")
	_check(_use(House.SPINES_USE).contains("SPINES") and bool(st.house_spines), "spines missing in yesterday")
	_place(Vector3(0, 0, -20))
	_check(await _shift(st, false), "shift refused in open gallery")
	_check(not _ray(Vector3(0, 1.0, -35), Vector3(0, 1.0, -41)).is_empty(), "beams not solid today")
	_check(_ray(Vector3(11, 1.2, -30), Vector3(13.3, 1.2, -30)).is_empty(), "bookcase still solid today")
	_check(_use(House.DOOR_USE).contains("NOT TODAY") and not bool(st.house_door), "door opened today")
	_guide_ok(st, "today, door")
	_check(_use(House.MARKS_USE).contains("BURNED WALL") and _journal("house_marks").contains("measured me"), "height marks discovery missing")
	_place(House.MARKS_USE)
	_check(not House.can_shift(game, st), "can_shift should refuse inside the bookcase")
	_check(not await _shift(st, true) and not bool(st.yesterday), "unsafe shift went through")
	_place(Vector3(-7, 0, -27))
	_check(House.can_shift(game, st) == true, "rafter is today-only: shifting to yesterday there is safe")
	_place(Vector3(0, 0, -20))
	await _shift(st, true)
	_place(Vector3(-7, 0, -27))
	_check(not House.can_shift(game, st), "can_shift should refuse inside today's fallen rafter")
	_check(_ray(Vector3(11, 1.2, -30), Vector3(13.3, 1.2, -30)).size() > 0, "bookcase not solid in yesterday")
	_guide_ok(st, "yesterday, door")
	_check(str(House.guide(st).text).contains("UNLOCK"), "guide should send to the door")

	# 4. Door, walk in, clock gates.
	_check(_use(House.DOOR_USE).contains("CUT A KEY") and bool(st.house_door), "door did not unlock")
	await _frames(2)
	_check(_ray(Vector3(0, 1.2, -35), Vector3(0, 1.2, -41)).is_empty(), "unlocked door still solid")
	_place(Vector3(0, 0, -30))
	await _frames(2)
	await _walk(Vector3(0, 0, -43), 5.0)
	_check(_pos().z < -42.0, "could not walk into the study (%s)" % str(_pos()))
	_place(Vector3(0, 0, -38.0))
	_check(not House.can_shift(game, st), "can_shift should refuse in the doorway (beams today)")
	st.garden_done = false
	_check(_use(House.CLOCK_USE).contains("NO KEY") and not bool(st.house_clock), "clock wound without the living key")
	st.garden_done = true
	_check(_use(House.MASTER_USE).contains("STOPPED"), "master should be frozen before the clock")
	_check(_use(House.KEEP_USE).contains("STOPPED") and not bool(st.house_done), "choice open before the clock")
	_check(_use(House.CLOCK_USE).contains("WIND") and bool(st.house_clock), "clock did not wind")
	_check(_said().contains("box in the wall"), "master should point to the box")
	_check(_use(House.MASTER_USE).contains("SPEAK") and int(st.house_master) == 1, "master talk missing")
	_check(_use(House.KEEP_USE).contains("BOX FIRST") and not bool(st.house_done), "choice open before the discovery")
	_check(_use(House.BOX_USE).contains("TAPESTRY") and not bool(st.house_roll), "strongbox open in yesterday")
	_guide_ok(st, "clock")
	_check(str(House.guide(st).text).contains("TODAY"), "guide should ask for today")
	_place(House.BOX_USE)
	_check(await _shift(st, false), "shift refused at the tapestry")
	_check(_use(House.BOX_USE).contains("STRONGBOX") and bool(st.house_roll), "strongbox did not open")
	var page := _journal("house_roll")
	_check(page.contains("He wrote himself over me") and page.contains("Iron Line"), "roll page discovery missing")
	_check(_use(House.KEEP_USE).contains("ASH") and not bool(st.house_done), "choice taken today")
	_guide_ok(st, "roll, today")
	_place(House.BOX_USE)
	await _shift(st, true)
	_guide_ok(st, "choice")

	# 5. Reload mid-chapter: JSON round trip keeps progress.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(st))
	st = await _mount(saved)
	_check(bool(st.house_roll) and bool(st.house_door) and not bool(st.house_done), "reload lost progress")
	_check(_ray(Vector3(0, 1.2, -35), Vector3(0, 1.2, -41)).is_empty(), "reloaded door should be open")

	# 6. Choice: single press arms, second commits; KEEP.
	_check(_use(House.KEEP_USE).contains("KEEP THE HOUSE") and not bool(st.house_done), "first press committed")
	_check(House.interact(game, false).contains("CONFIRM"), "confirm prompt missing")
	House.interact(game, true)
	_check(bool(st.house_done) and str(st.house_choice) == "keep", "keep did not commit")
	_check(_journal("house_keep").contains("clock running") and _journal("house_pilgrimage").contains("train"), "keep ending / train seed missing")
	_check(House.runtime(game).master.visible, "master should stay after keep")
	_check(_use(House.BURN_USE) == "" and str(st.house_choice) == "keep", "choice changed after completion")
	_guide_ok(st, "done")
	_check(str(House.guide(st).text).contains("SOUTH"), "done guide wrong")
	var jj: Dictionary = JSON.parse_string(JSON.stringify(st))
	_check(bool(jj.house_done) and str(jj.house_choice) == "keep", "done state not JSON safe")

	# 7. BURN with roll offer, mute Caelen, public Hesk, crown hold, mark.
	st = await _play_to_choice("roll", "caelen", [Hesk.PUBLIC], "hold", "mark", "rise")
	_check(bool(st.house_roll) and bool(st.yesterday), "playthrough helper failed")
	_check(_journal("house_roll").contains("PIP HESK") and _journal("house_roll").contains("whose place"), "public Hesk / roll offer not reflected")
	_check(_journal("house_door").contains("filed this sign"), "lk mark not reflected")
	_check(_journal("house_north").contains("I grew up in this house") and not _journal("house_north").contains("never been here"), "on the Roll route he should own up to knowing the house")
	_check(_journal("house_roll").contains("never a foundling") and _journal("house_roll").contains("newer slip") and _journal("house_roll").contains("made out for one passage"), "roll page contradicts his parents, Pip's age or the unpunched ticket")
	_check(not _speakers().has("CAELEN") and _speakers().has("ILSE"), "mute Caelen should not speak")
	_check(_use(House.MASTER_USE).contains("SIGN TO THE MASTER") and _said().contains("came up singing") and _said().contains("crown of names"), "master ignores tide/crown/mute")
	_use(House.BURN_USE)
	House.interact(game, true)
	_check(str(st.house_choice) == "burn" and bool(st.house_done), "burn did not commit")
	_check(_journal("house_burn").contains("escapement") and _journal("house_burn").contains("crown of names"), "burn ending missing")
	_check(_journal("house_pilgrimage").contains("regulator"), "burn train seed missing")
	_check(not House.runtime(game).master.visible, "master should be gone after burn")

	# 8. Private Hesk stays unnamed; name-offer burn returns the memory.
	st = await _play_to_choice("name", "", [Hesk.PRIVATE])
	_check(not _journal("house_roll").contains("HESK") and _journal("house_roll").contains("only Merrow reads"), "private Hesk leaked")
	_check(_journal("house_north").contains("never been here") and not _journal("house_north").contains("I grew up in this house"), "a man who gave his name must not remember the house")
	_use(House.BURN_USE)
	House.interact(game, true)
	_check(_journal("house_burn").contains("the house came back"), "name-offer burn should return the memory")

	# 9. Defaults repair junk.
	st = await _mount({"house_choice": "maybe", "house_done": 1.0, "house_master": 2.0})
	_check(str(st.house_choice) == "keep" and bool(st.house_done) and int(st.house_master) == 2, "junk state not repaired")

	if failures.is_empty():
		print("HOUSE TESTIMONY PASS (%d checks)" % checks)
		quit(0)
	else:
		printerr("HOUSE TESTIMONY FAILED %d/%d" % [failures.size(), checks])
		quit(1)
