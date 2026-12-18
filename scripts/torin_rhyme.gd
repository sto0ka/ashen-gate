extends Node

## Optional Chapter I choice and its later echoes: what Caelen gives Brother Torin
## when he asks how his sister's skipping rhyme goes.
##
## * Chalk the words: Torin learns the rhyme is the Tithe liturgy and gets back his
##   sister's name, Agna. He holds onto it through the siege.
## * Hum the tune: Torin keeps the rhyme the way his sister sang it, with no words.
##
## The Kiln answers either choice at TORIN, BELL-WATCH, which hangs beside the
## fresh vessel AGNA OF THE STEPS. All durable state is in `story_flags`, which
## saves already persist. The story director attaches this node after each build.
## It uses the generic inscription interaction (`on_read`), so main.gd needs no hook.

const L = preload("res://scripts/level_builder.gd")

const CHALKED := "torin_rhyme_chalked"
const HUMMED := "torin_rhyme_hummed"
const SIEGE_ECHO := "torin_rhyme_siege_echo"
const KILN_HEARD := "torin_rhyme_kiln_heard"

const SEQ_RHYME := "ch1_court/torin_rhyme"
const SEQ_RELOCATES := "ch1_court/torin_relocates"
const SEQ_SKULL := "ch1_court/siege_skull"
const CAMP := Vector3(6.2, 0.0, 25.6)
const SLATE := Vector3(6.6, 0.0, 21.0)
const RHYME := "One for the moon that saw it.\nOne for the crown that willed it.\nOne for the skull that paid it."
const CHALK := Color("eee6d2")
const SISTER := "AGNA OF THE STEPS"

const CHALK_TITLE := "THE REST OF THE RHYME"
const CHALK_TEXT := "Torin asked how his sister’s rhyme went. I chalked every word on his slate. He knew what it was before he reached the skull. Then he said her name: Agna."
const HUM_TITLE := "JUST THE TUNE"
const HUM_TEXT := "Torin asked how his sister’s rhyme went. I knew every word and what each one cost. I hummed the tune with him and left the words out. He said that was how she sang it."
const KILN_CHALK_TITLE := "FILED TOGETHER"
const KILN_CHALK_TEXT := "TORIN, BELL-WATCH. Beside him, still warm: AGNA OF THE STEPS. He gave me her name at the camp. I gave him the words that took it."
const KILN_HUM_TITLE := "TWO NOTES, ANSWERED"
const KILN_HUM_TEXT := "Torin’s vessel hums two notes of the rhyme. The vessel beside it, AGNA OF THE STEPS, hums the next two. No words. The way she sang it."

const LINES := {
	"c1.tor.rhyme_a1": ["torin", "One for the moon that saw it. One for the crown that willed it...", 3.6],
	"c1.tor.rhyme_a2": ["torin", "...the skull that paid it. That's no skipping song. Is it, Master.", 3.8],
	"c1.tor.rhyme_a3": ["torin", "Agna. My sister's Agna. She skipped it on the Steps. I've got her back.", 4.4],
	"c1.tor.rhyme_b1": ["torin", "Ha. That's it. Just the tune. She never knew the words either.", 3.8],
	"c1.tor.rhyme_b2": ["torin", "Keep the rest, Master. I'd sooner have it how she sang it.", 3.6],
	"c1.tor.rhyme_a4": ["torin", "...paid it. I know the rest now. Hold on, Agna.", 3.0],
	"c1.tor.rhyme_b3": ["torin", "(He hums the two notes and keeps his hands on the crank.)", 3.0],
	"c3.tor.rhyme_a1": ["whisper", "—one for the moon— Agna, skip—", 2.6],
	"c3.tor.rhyme_a2": ["whisper", "—I've got her back—", 2.2],
	"c3.ser.rhyme_a": ["seraphina", "Agna of the Steps. His sister? Then I'll file them together. Same page.", 4.4],
	"c3.tor.rhyme_b1": ["whisper", "(Two notes from TORIN. Two more answer from AGNA OF THE STEPS.)", 3.4],
	"c3.ser.rhyme_b": ["seraphina", "Two vessels, one tune. Skipping songs run in families.", 3.6],
}

var _game_ref: WeakRef
var _director: Node
var _chapter := ""
var _entries: Array[Dictionary] = []
var _chalk_label: Label3D


static func choice(game) -> String:
	for flag: String in [CHALKED, HUMMED]:
		if game.story_flags.has(flag):
			return flag
	return ""


## Called by the story director once a chapter finishes building. Idempotent.
static func attach(game, director: Node, chapter: String, level: Node3D) -> Node:
	if game == null or not is_instance_valid(level) or not chapter in ["ch1_court", "ch3_kiln"]:
		return null
	if not "story_flags" in game or not "inscriptions" in game:
		return null
	var existing := level.get_node_or_null("torin_rhyme")
	if existing != null:
		return existing
	var beat: Node = load("res://scripts/torin_rhyme.gd").new()
	beat.name = "torin_rhyme"
	beat._game_ref = weakref(game)
	beat._director = director
	beat._chapter = chapter
	level.add_child(beat)
	if chapter == "ch1_court":
		beat._build_court(level)
	else:
		beat._build_kiln(level)
	if director != null and director.has_signal("sequence_finished"):
		director.sequence_finished.connect(beat._on_sequence_finished)
	beat.refresh()
	return beat


func _game() -> Object:
	if _game_ref == null:
		return null
	var g: Variant = _game_ref.get_ref()
	return g if g != null and is_instance_valid(g) else null


func _physics_process(_delta: float) -> void:
	refresh()


## Offers or withdraws the interactions so prompts only appear while they make sense.
func refresh() -> void:
	var game = _game()
	if game == null:
		return
	var open := _court_open(game) if _chapter == "ch1_court" else _kiln_open(game)
	for entry: Dictionary in _entries:
		var listed: bool = game.inscriptions.has(entry)
		if open and not listed:
			# Ahead of nearby inspectables, which would otherwise take the same [E].
			game.inscriptions.push_front(entry)
		elif not open and listed:
			game.inscriptions.erase(entry)
	if is_instance_valid(_chalk_label):
		_chalk_label.text = RHYME if game.story_flags.has(CHALKED) else ""


func is_offered() -> bool:
	var game = _game()
	if game == null:
		return false
	for entry: Dictionary in _entries:
		if game.inscriptions.has(entry):
			return true
	return false


# --- Chapter I: the choice at Torin's camp -----------------------------------

func _build_court(level: Node3D) -> void:
	var game = _game()
	var m: Dictionary = game.mats
	var slate := Node3D.new()
	slate.name = "torin_rhyme_slate"
	slate.position = SLATE
	level.add_child(slate)
	L.box(slate, "slate_easel_leg", Vector3(-0.38, 0.55, 0.12), Vector3(0.07, 1.1, 0.07), m.timber, false).rotation.x = -0.18
	L.box(slate, "slate_easel_leg", Vector3(0.38, 0.55, 0.12), Vector3(0.07, 1.1, 0.07), m.timber, false).rotation.x = -0.18
	L.box(slate, "slate_board", Vector3(0, 0.95, 0.04), Vector3(0.95, 0.62, 0.05), m.dark, false).rotation.x = -0.18
	L.cylinder(slate, "chalk_stub", Vector3(0.22, 0.62, 0.16), 0.025, 0.1, m.stone, false, 6).rotation.z = PI * 0.5
	_chalk_label = Label3D.new()
	_chalk_label.name = "slate_chalk"
	_chalk_label.position = Vector3(0, 0.96, 0.075)
	_chalk_label.rotation = Vector3(-0.18, 0, 0)
	_chalk_label.font_size = 22
	_chalk_label.pixel_size = 0.0028
	_chalk_label.modulate = CHALK
	_chalk_label.outline_size = 0
	_chalk_label.width = 300.0
	_chalk_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	slate.add_child(_chalk_label)
	var hum := Node3D.new()
	hum.name = "torin_rhyme_hum"
	hum.position = CAMP
	level.add_child(hum)
	_entries.append({"node": slate, "id": "torin_rhyme_chalk", "title": CHALK_TITLE, "writing": CHALK_TEXT,
		"interact_hint": "[ E ] CHALK THE REST OF TORIN’S RHYME  •  ALL OF IT",
		"on_read": _choose.bind(CHALKED)})
	_entries.append({"node": hum, "id": "torin_rhyme_hum", "title": HUM_TITLE, "writing": HUM_TEXT,
		"interact_hint": "[ E ] HUM THE TUNE WITH TORIN  •  LEAVE OUT THE WORDS",
		"on_read": _choose.bind(HUMMED)})


func _court_open(game) -> bool:
	if not choice(game).is_empty() or _director == null:
		return false
	var st: Dictionary = game.level_states.get("ch1_court", {})
	var world: Dictionary = st.get("story_world", {})
	if bool(st.get("torin_hollowed", false)) or str(world.get("torin_mark", "")) != "torin_camp":
		return false
	if not _director.is_sequence_completed(SEQ_RHYME) or _director.is_sequence_running(SEQ_RELOCATES):
		return false
	var torin: Node3D = _director.get_actor("torin")
	return torin != null and torin.global_position.distance_to(CAMP) < 1.5


func _choose(flag: String) -> void:
	var game = _game()
	if game == null or not choice(game).is_empty():
		return
	game.story_flags.append(flag)
	refresh()
	if flag == CHALKED:
		game._sound_at("pickup", SLATE + Vector3.UP, 0.7)
		_speak(game, ["c1.tor.rhyme_a1", "c1.tor.rhyme_a2", "c1.tor.rhyme_a3"], "torin_rhyme_choice")
	else:
		_speak(game, ["c1.tor.rhyme_b1", "c1.tor.rhyme_b2"], "torin_rhyme_choice")


func _on_sequence_finished(seq_id: String) -> void:
	var game = _game()
	if game == null or seq_id != SEQ_SKULL or game.story_flags.has(SIEGE_ECHO):
		return
	var picked := choice(game)
	if picked.is_empty():
		return
	game.story_flags.append(SIEGE_ECHO)
	_speak(game, ["c1.tor.rhyme_a4" if picked == CHALKED else "c1.tor.rhyme_b3"], "torin_rhyme_siege")


# --- Chapter III: the answer at the fresh-pour rack --------------------------

func _build_kiln(level: Node3D) -> void:
	var vessel: Variant = _director.call("_resolve_node", "torin_vessel") if _director != null else null
	if not vessel is Node3D:
		return
	var listen := Node3D.new()
	listen.name = "torin_rhyme_vessel"
	level.add_child(listen)
	listen.global_position = (vessel as Node3D).global_position - Vector3.UP
	var game = _game()
	var chalked: bool = game.story_flags.has(CHALKED)
	_entries.append({"node": listen, "id": "torin_rhyme_vessel",
		"title": KILN_CHALK_TITLE if chalked else KILN_HUM_TITLE,
		"writing": KILN_CHALK_TEXT if chalked else KILN_HUM_TEXT,
		"interact_hint": "[ E ] LISTEN AT TORIN’S VESSEL  •  %s HANGS BESIDE IT" % SISTER,
		"on_read": _hear_vessel})


func _kiln_open(game) -> bool:
	return not _entries.is_empty() and not choice(game).is_empty() and not game.story_flags.has(KILN_HEARD)


func _hear_vessel() -> void:
	var game = _game()
	var picked := choice(game) if game != null else ""
	if picked.is_empty() or game.story_flags.has(KILN_HEARD):
		return
	game.story_flags.append(KILN_HEARD)
	refresh()
	var origin: Vector3 = (_entries[0].node as Node3D).global_position + Vector3.UP
	game._sound_at("bell", origin, 1.6)
	var ids: Array = ["c3.tor.rhyme_a1", "c3.tor.rhyme_a2"] if picked == CHALKED else ["c3.tor.rhyme_b1"]
	var seraphina: Node3D = _director.get_actor("seraphina") if _director != null else null
	if seraphina != null and seraphina.is_visible_in_tree() and seraphina.global_position.distance_to(origin) < 14.0:
		ids.append("c3.ser.rhyme_a" if picked == CHALKED else "c3.ser.rhyme_b")
	_speak(game, ids, "torin_rhyme_vessel", origin)


func _speak(game, ids: Array, group: String, origin: Variant = null) -> void:
	var torin: Node3D = _director.get_actor("torin") if _director != null and _chapter == "ch1_court" else null
	for id: String in ids:
		var spec: Array = LINES[id]
		var at: Variant = origin
		if at == null and torin != null:
			at = torin.global_position + Vector3.UP * 1.6
		game.narrative.submit_line({"id": id, "group_id": group, "speaker_id": spec[0], "line": spec[1],
			"duration": spec[2], "world_origin": at})
