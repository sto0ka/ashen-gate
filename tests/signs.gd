extends SceneTree
## Keeps the writing in the world on something.
## 1. No sign turns to face the player. Speech, and letters used as weapons, may.
## 2. Every sign has a typeface chosen by scripts/signs.gd.
## 3. Lettering never makes a sign wider than it was, and boards fit their words.

const Signs = preload("res://scripts/signs.gd")
const CHAPTERS := [
	"bonaval", "ch1_court", "ch2_tower", "ch3_kiln", "ch4_hollow", "ch5_orchard", "ch6_register",
	"ch7_relay", "ch8_reach", "ch9_glass", "ch10_breach", "ch11_cathedral", "ch12_house", "ch13_iron",
	"ch14_flesh", "ch15_watch", "ch16_expedition", "ch17_briars", "ch18_isle",
]
## Things that are not signs, by a part of their path.
const FLYING := ["WordSlug"]

var failures := 0


func _initialize() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		printerr("SIGNS TEST TIMEOUT")
		quit(1)
	)
	call_deferred("_run")


func _fail(message: String) -> void:
	failures += 1
	printerr("FAIL: ", message)


func _is_speech(label: Label3D, path: String) -> bool:
	# Whispers start with an ellipsis. Voices that have not spoken yet are empty.
	if label.text.is_empty() or label.text.begins_with("…"):
		return true
	return FLYING.any(func(part: String) -> bool: return path.contains(part))


func _run() -> void:
	_check_lettering()
	var game: Node = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	for i in 3:
		await process_frame
	# SIGNS_ONLY=ch4_hollow,ch5_orchard checks a few chapters while working on them.
	var only := OS.get_environment("SIGNS_ONLY")
	var signs := 0
	for chapter: String in (only.split(",") if only != "" else CHAPTERS):
		game._load_chapter(chapter, true, false)
		for i in 2:
			await physics_frame
		game.set_physics_process(false)
		for label: Label3D in game.level_root.find_children("*", "Label3D", true, false):
			signs += 1
			var path := str(game.level_root.get_path_to(label))
			var what := "%s: \"%s\" (%s)" % [chapter, label.text.replace("\n", " / "), path]
			if label.font == null:
				_fail(what + " has no typeface")
			if label.billboard != BaseMaterial3D.BILLBOARD_DISABLED and not _is_speech(label, path):
				_fail(what + " turns to face the player")
			_check_board(label, what)
	if only == "" and signs < 500:
		_fail("only %d signs were found" % signs)
	game.audio_3d.stop_all()
	print("SIGNS: %d checked, %d failures" % [signs, failures])
	quit(1 if failures > 0 else 0)


## The words of a sign must fit the plank that carries them.
func _check_board(label: Label3D, what: String) -> void:
	var back := label.get_node_or_null("sign_board")
	if back == null:
		return
	var plank := back.find_child("sign_plank*", true, false) as Node3D
	if plank == null:
		_fail(what + " has a board without a plank")
		return
	var mesh := plank as MeshInstance3D
	if mesh == null:
		mesh = plank.find_children("*", "MeshInstance3D", true, false).front()
	if mesh.mesh == null:
		return # Drawn as part of a batch.
	var wide := mesh.mesh.get_aabb().size.x * mesh.scale.x
	var words := label.font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x * label.pixel_size
	if words > wide + .01:
		_fail("%s is wider than its board (%.2f m on %.2f m)" % [what, words, wide])


func _check_lettering() -> void:
	for hand: String in ["cut", "hand", "print", "plain"]:
		for words: String in ["CUSTOMS", "3,011   •   ANSWERED", "THE NIGHT SIGNAL\nLISTEN FIRST"]:
			var label := Label3D.new()
			label.text = words
			label.font_size = 48
			var before := ThemeDB.fallback_font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x * label.pixel_size
			Signs.letter(label, hand)
			var after := label.font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x * label.pixel_size
			if after > before * 1.01:
				_fail("\"%s\" grew from %.2f to %.2f m in the %s hand" % [words, before, after, hand])
			label.free()
