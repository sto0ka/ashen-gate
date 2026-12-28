extends SceneTree
## Things a player notices and the other suites miss: keys that act behind an
## open journal or map, caches that swallow a flask the player cannot carry,
## siege supplies that vanish on a reload, and signs buried in their own arch.

const L = preload("res://scripts/level_builder.gd")
const Court = preload("res://scripts/chapters/chapter_1_court.gd")

## chapter, module, state flag
const CACHES := [
	["ch11_cathedral", "cathedral_works", "works_secret"],
	["ch12_house", "house_workshop", "workshop_secret"],
	["ch13_iron", "iron_freight", "freight_secret"],
	["ch14_flesh", "flesh_lung", "lung_secret"],
	["ch14_flesh", "flesh_loom", "loom_secret"],
	["ch15_watch", "watch_arsenal", "arsenal_secret"],
	["ch15_watch", "watch_ward", "ward_secret"],
	["ch17_briars", "briar_keep", "keep_secret"],
	["ch17_briars", "briar_barrow", "barrow_secret"],
	["ch18_isle", "isle_village", "village_secret"],
	["ch18_isle", "isle_forge", "forge_secret"],
]

## Signs a player has to read, by chapter. Each must be clear from the front.
const SIGNS := {
	"ch1_court": ["THE EAST ROAD", "THERE\nARE NO\nRAFTS", "C.  —  LINE III"],
	"ch3_kiln": ["CHARGING BRIDGE\nTO THE AQUEDUCT"],
	"ch4_hollow": ["CUSTOMS HOUSE  ·  LOWER WARD", "DEPARTURES  ·  ALL PASSES TO BE STAMPED"],
	"ch5_orchard": ["I  •  CATCH\nTHE CHORUS", "II  •  ANSWER\nIN THE CALM", "VOICE PAN  ·  SET MILLSTONE", "CATCH ON I  ·  STRIKE PIN"],
	"ch6_register": ["ENGRAVED PLATEN · STAMP", "ENGRAVED PLATEN  ·  STRIKE TO SET THE CROSSING", "DEPARTED   •   3011"],
	"ch7_relay": ["TIME CLOCK\nPUNCH IN", "INCOMING CARRIERS", "SERVICE BULKHEAD", "SOUTH INTAKE SHORTCUT"],
	"ch11_cathedral": ["QUARTER NOTICE", "TIDE RHYME"],
	"ch12_house": ["HOROLOGIST'S WORKSHOP", "CONSERVATORY", "ESCAPEMENT  +  LIVING KEY", "THE HOUSE OF YESTERDAY"],
	"ch13_iron": ["SORTERS", "RUNNERS", "CLERKS", "THE NAMES, COPIED"],
	"ch15_watch": ["THE CAGE\nHOLLIS BRAND"],
	"ch16_expedition": ["SORTERS", "RUNNERS", "CLERKS"],
}

var game
var failed := 0


func _initialize():
	create_timer(150).timeout.connect(func(): quit(1))
	call_deferred("_run")


func check(ok: bool, what: String):
	if not ok:
		failed += 1
		printerr("FAIL: ", what)


func _run():
	game = preload("res://main.tscn").instantiate()
	game.ready.connect(func(): game.set_physics_process(false))
	root.add_child(game)
	preload("res://tests/smoke.gd").TestAudio.install(game)
	await physics_frame
	game.set_process(false)
	_overlay_keys()
	await _siege_supplies()
	await _caches()
	await _signs()
	if failed == 0:
		print("PLAYTEST PASS: overlays spend nothing, caches keep, siege supplies return, signs read clear")
	game.queue_free()
	await process_frame
	await process_frame
	quit(mini(failed, 1))


func _press(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	game._input(event)


func _overlay_keys() -> void:
	game.hp = 40
	game.flasks = 2
	game.mana = 75
	for overlay: Control in [game.journal_panel, game.map_overlay]:
		overlay.visible = true
		for key: Key in [KEY_F, KEY_Q, KEY_C, KEY_X, KEY_SPACE, KEY_G]:
			_press(key)
		check(game.hp == 40 and game.flasks == 2 and game.mana == 75, "nothing is spent behind " + str(overlay.name))
		overlay.visible = false
	_press(KEY_J)
	check(game.journal_panel.visible, "journal opens")
	check(game.labels.journal_keys.text.ends_with("L DECISIONS"), "the journal says where L goes")
	_press(KEY_L)
	check(game.labels.journal_keys.text.ends_with("L JOURNAL"), "the decisions page says where L goes back to")
	_press(KEY_J)
	check(not game.journal_panel.visible, "journal closes with the same key")
	_press(KEY_F)
	check(game.flasks == 1 and game.hp == 85, "a flask still works in play")


func _load(chapter: String) -> void:
	game._load_chapter(chapter, true, false)
	game.set_physics_process(false)
	await physics_frame


func _has_flask() -> bool:
	return game.pickups.any(func(p): return p.id == "court_siege_flask")


func _siege_supplies() -> void:
	const Saves = preload("res://scripts/save_system.gd")
	game._init_level_states()
	await _load("ch1_court")
	check(not _has_flask(), "no siege flask before the siege")
	var st: Dictionary = game._state()
	st.lever_inserted = true
	st.siege_stage = 1
	var save := Saves.serialize_game(game)
	game._restore_game(save.duplicate(true), "")
	await physics_frame
	check(_has_flask(), "the siege flask survives a reload")
	check(game.level_root.has_node("alchemical_cask_court_cask_siege"), "the siege cask survives a reload")
	save.level_states.ch1_court.taken.append("court_siege_flask")
	save.level_states.ch1_court.broken.append("court_cask_siege")
	game._restore_game(save.duplicate(true), "")
	await physics_frame
	check(not _has_flask(), "a taken siege flask stays taken")
	check(not game.level_root.has_node("alchemical_cask_court_cask_siege"), "a spent siege cask stays spent")


func _caches() -> void:
	game._init_level_states()
	for cache: Array in CACHES:
		if game.chapter_id != cache[0]:
			await _load(cache[0])
		var module: GDScript = load("res://scripts/chapters/%s.gd" % cache[1])
		var constants := module.get_script_constant_map()
		var st: Dictionary = game._state()
		if constants.has("SECRET_BAR_ID"):
			st.broken.append(constants.SECRET_BAR_ID)
		game.player.position = constants.get("SECRET_POS", constants.get("SECRET", Vector3.ZERO))
		game.flasks = 5
		game.mana = 10
		var prompt: String = module.interact(game, true)
		check(prompt.contains("WILL KEEP") and not st.get(cache[2], false), "%s waits for room (%s)" % [cache[1], prompt])
		check(game.flasks == 5 and game.mana == 10, cache[1] + " gives nothing while it waits")
		game.flasks = 4
		module.interact(game, true)
		check(st.get(cache[2], false) and game.flasks == 5 and game.mana == 50, cache[1] + " pays in full once there is room")


func _signs() -> void:
	game._init_level_states()
	game.level_states.ch4_hollow.customs_way = "broke"
	game.level_states.ch7_relay.line_choice = "all_nell"
	for chapter: String in SIGNS:
		await _load(chapter)
		var boxes: Array[MeshInstance3D] = []
		for mesh: MeshInstance3D in game.level_root.find_children("*", "MeshInstance3D", true, false):
			if mesh.mesh is BoxMesh and mesh.is_visible_in_tree():
				boxes.append(mesh)
		var labels: Array[Node] = game.level_root.find_children("*", "Label3D", true, false)
		for words: String in SIGNS[chapter]:
			var found := labels.filter(func(l: Label3D): return l.text == words)
			check(not found.is_empty(), "%s has the sign %s" % [chapter, words])
			for label: Label3D in found:
				check(label.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "%s is fixed to its board" % words)
				check(_clear(label, boxes), "%s: %s is not covered" % [chapter, words.replace("\n", " ")])


## Nine points along the words, each looking 30 cm out from the face.
func _clear(label: Label3D, boxes: Array[MeshInstance3D]) -> bool:
	var face := label.get_aabb()
	var out := label.global_basis.z.normalized()
	for i in 9:
		var at: Vector3 = label.global_transform * Vector3(face.position.x + face.size.x * (i + 0.5) / 9.0, face.get_center().y, 0)
		for box in boxes:
			var inverse := box.global_transform.affine_inverse()
			if box.get_aabb().intersects_segment(inverse * (at + out * 0.004), inverse * (at + out * 0.3)) != null:
				return false
	return true
