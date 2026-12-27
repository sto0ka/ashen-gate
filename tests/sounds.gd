extends SceneTree
## Things that happen to you are heard: blows, steps on each floor, a shield,
## a wall, a refusal, a voice, the menus. Also: every sound name used anywhere
## in the scripts exists.

const Narrative = preload("res://scripts/narrative.gd")

class Ear extends "res://scripts/audio_3d.gd":
	var heard: Array[String] = []
	func play_2d(sname: String, _pitch: float = 1.0, _vol_db: float = -6.0) -> void:
		heard.append(sname)
	func play_at(_parent: Node3D, sname: String, _pos: Vector3, _pitch: float = 1.0, _max_dist: float = 30.0, _vol_db: float = -6.0) -> void:
		heard.append(sname)
	func play_ui(sname: String, _pitch: float = 1.0, _vol_db: float = -12.0) -> void:
		heard.append(sname)
	func play_speaker_cue(cue: String, _parent: Node3D = null, _origin: Variant = null, _channel: String = "", _syllables: int = 8) -> void:
		heard.append(cue)

var game
var ear: Ear
var failed := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		printerr("FAIL: ", what, "  heard ", ear.heard if ear != null else [])


func _after(act: Callable) -> Array[String]:
	ear.heard.clear()
	act.call()
	return ear.heard


func _run() -> void:
	create_timer(50.0).timeout.connect(func() -> void: quit(1))
	game = preload("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.audio_3d.queue_free()
	ear = Ear.new()
	game.audio_3d = ear
	game.add_child(ear)
	game._load_chapter("ch1_court", true, false)
	await physics_frame
	paused = false
	game.pause_menu.close_menu()
	game.set_physics_process(false)

	_names()
	_voices()
	_check("hurt" in _after(func() -> void: game._hurt(10)), "a blow is heard")
	_check("refuse" in _after(func() -> void: game._refuse("NO")), "a refusal is heard")
	_check(not "refuse" in _after(func() -> void: game._refuse("NO")), "a held button does not rattle")
	_check("page" in _after(func() -> void: _key(KEY_J)), "the journal opens with a page")
	_check("page" in _after(func() -> void: _key(KEY_J)), "the journal closes with a page")
	_check("page" in _after(func() -> void: _key(KEY_TAB)), "the map opens")
	_key(KEY_TAB)
	await _floors()
	_walkers()
	_death()
	game.pause_menu.open_menu(game.settings)
	_check("tick" in _after(func() -> void: game.pause_menu.touched.emit(1.0)), "the menu ticks")
	game.pause_menu.close_menu()
	print("sounds: %d failed" % failed)
	quit(1 if failed else 0)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	game._input(event)


## The same step on boards, iron, wet stone and stone.
func _floors() -> void:
	var L = preload("res://scripts/level_builder.gd")
	var x := 0.0
	for spec: Array in [[game.mats.timber, "step_wood"], [game.mats.iron, "step_metal"], [game.mats.stone, "step"]]:
		var at := Vector3(400 + x, 50, 400)
		x += 10.0
		L.box(game.level_root, "sound_floor", at, Vector3(6, .4, 6), spec[0])
		await physics_frame
		await physics_frame
		game.player.global_position = at + Vector3.UP * .2
		_check(spec[1] in _after(func() -> void: game._footstep(false)), "a step sounds like " + spec[1])


## Somebody who walks past is heard, somebody who sways or is far away is not.
func _walkers() -> void:
	const Footfalls = preload("res://scripts/chapters/footfalls.gd")
	var here: Vector3 = game.player.global_position
	for spec: Array in [["walks", 1.5, 3.0, 4, 8], ["sways", 0.0, 3.0, 0, 0], ["is far off", 1.5, 40.0, 0, 0]]:
		var rt := {}
		ear.heard.clear()
		for i in 180:
			var at := here + Vector3(spec[2] + sin(i * .05) * .02, 0, spec[1] * i / 60.0)
			rt.foot_frame = -1  # each turn of this loop stands for a new frame
			Footfalls.walk(game, rt, "someone", at, 1.0 / 60.0)
		var steps := ear.heard.count("step")
		_check(steps >= spec[3] and steps <= spec[4], "somebody who %s makes %d to %d steps, not %d" % [spec[0], spec[3], spec[4], steps])


func _death() -> void:
	game._enemy(game.player.global_position + Vector3(0, 0, -2), true, "ear_test", false, "executioner")
	var enemy = game.enemies[-1]
	_check("body_fall" in _after(func() -> void: game._damage_enemy(enemy, 9999)), "a foe falls")


func _voices() -> void:
	for pair: Array in [["Quartermaster Brand", "voice_low"], ["DOT FERRANCE", "voice_high"], ["A CHILD ABOVE", "voice_small"],
			["THE FERRY-KEEPER", "voice_even"], ["STRAY WIRE", ""], ["PALACE ORDER   •   INSIDE THE LATCH", ""]]:
		_check(Narrative.voice_of(pair[0]) == pair[1], "%s speaks as %s, not %s" % [pair[0], pair[1], Narrative.voice_of(pair[0])])


## Every name handed to a sound call, in every script, is a sound that exists.
func _names() -> void:
	var real = preload("res://scripts/audio_3d.gd")
	var known := {}
	for list in [real.WAV_NAMES, real.SYNTH_LENGTHS, real.STORY_LENGTHS, real.ALIASES]:
		for sname: String in list:
			known[sname] = true
	for from: String in real.ALIASES:
		_check(known.has(real.ALIASES[from]), "alias %s leads to a sound" % from)
	var call := RegEx.create_from_string("(?:_sound|_sound_at|_sound_ui|play_2d|play_ui)\\(\"([a-z_0-9]+)\"[,)]")
	var count := 0
	for path: String in _scripts("res://scripts"):
		for found: RegExMatch in call.search_all(FileAccess.get_file_as_string(path)):
			count += 1
			_check(known.has(found.get_string(1)), "%s asks for a sound called %s" % [path.get_file(), found.get_string(1)])
	_check(count > 200, "the scripts were searched (%d calls)" % count)


func _scripts(folder: String) -> Array[String]:
	var out: Array[String] = []
	for sub: String in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder + "/" + sub))
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder + "/" + file)
	return out
