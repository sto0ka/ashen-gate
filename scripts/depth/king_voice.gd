extends RefCounted

## King Vaelor, when Caelen falls.
##
## He wants a living key. The moment the player stops moving is the moment he
## can reach them, so from Chapter VI he may say one line over the death screen.
## Nothing waits for him: [R] still loads the checkpoint at once.
##
##   * Mark kept on the Great Lock ("barge"): the lock knows its maker. He knows
##     who this is, and he is glad.
##   * Mark filed off ("mark"): a lock that doesn't know its maker can't call him
##     home. He can tell somebody is there. He is courteous to a stranger, and
##     guesses wrong.
##   * No choice on record: he says nothing.
##
## He knows only what a lock could tell him. He never mentions a choice, a rescue
## or a person he has no way of knowing about, and he never raises his voice.
##
## No line repeats in a playthrough. He speaks on the first death in a chapter,
## then keeps quiet for the next QUIET. When he has nothing left he is silent.
## On the Isle there is a sea between them, and he is silent there too.
##
## What he has said must outlive the checkpoint that a death rolls back to, so it
## lives in its own small file. The lock choice in Chapter IV clears it.

const Saves = preload("res://scripts/save_system.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const PATH := "user://ashen_gate_king.json"
const FIRST_CHAPTER := "ch6_register"
const LAST_CHAPTER := "ch17_briars"
const NAME_GIVEN_FROM := "ch11_cathedral"
const QUIET := 2

const GENERAL := {
	"barge": [
		"There you are, lock-smith. Lie still a moment. Nobody is cross with you.",
		"It's a good lock. I put my hand to it and it is still warm from yours.",
		"You needn't hurry. I have kept your place. It is exactly your size.",
		"The lamp you gave me burns very well. People used to steer by it, I believe.",
		"It only hurts while you go on turning.",
		"And up you get again. Of course you do. I chose well.",
		"I would know your hand in the dark, Caelen. I do.",
		"One day you'll be tired, and the door will be open, and it will seem like your own idea.",
	],
	"mark": [
		"Who is that? ...Is it the baker? You needn't get up. Only tell me your name.",
		"I had a lock-smith once. You'd have liked him. You don't happen to know where he got to?",
		"The brass is smooth where his mark was. I keep putting my thumb there.",
		"Is that the boy with the coal? Leave it by the door. ...No. He had a lighter step.",
		"Somebody is lying very still on the other side of something. I would help, if I knew whom to help.",
		"I have tried every name I was brought. I was brought a great many.",
		"If you should meet a man with black hands, tell him his place is kept. He needn't knock.",
		"You're not him, are you? ...No. He would have answered. He had manners.",
	],
}

const FALL := {
	"barge": [
		"Down is only another door. You'll find I am behind most of them.",
		"Somebody ought to have fitted a rail there. You would have, I think.",
		"All that way, and you've landed nearer to me.",
	],
	"mark": [
		"Something fell. Was that you, or was it something of mine?",
		"That's a long way to come without knocking.",
		"Do mind the step, whoever you are.",
	],
}

const CHAPTER := {
	"ch6_register": {
		"barge": "They have you written down in there, I expect. I never needed it. I have the lock.",
		"mark": "I can hear pages. Is that the archivist? Would you look somebody up for me?",
	},
	"ch7_relay": {
		"barge": "So many wires, and all any of them says is hello. You and I have a door. It's better company.",
		"mark": "There's somebody on the line who won't say who. Good evening, whoever you are.",
	},
	"ch8_reach": {
		"barge": "You've gone outside the wall. Nobody locks anything out there. Aren't you cold?",
		"mark": "It's windy where you are. He never cared for weather. You're not from the workshops, then?",
	},
	"ch9_glass": {
		"barge": "I hear they sell faces there. Don't buy one, lock-smith. I'd know you by the hands.",
		"mark": "I send for his likeness. They post me a different man every week, and it's always the same face.",
	},
	"ch10_breach": {
		"barge": "They're all pushing at that gate, and not one of them has thought to ask it. You would have.",
		"mark": "So many of you at one gate. Is one of you a lock-smith? Put your hand up. ...I can't see hands.",
	},
	"ch11_cathedral": {
		"barge": "There's a sea on top of you. I can hear it leaning on the locks. You'll be wanting a dry room.",
		"mark": "You sound as if you're under water. Is it one of the fishermen? I had a good many fishermen.",
	},
	"ch12_house": {
		"barge": "There are doors in that house you cut when you could hardly reach them. I can feel where the file slipped.",
		"mark": "Is that a kettle? ...I don't believe I was ever asked in.",
	},
	"ch13_iron": {
		"barge": "You're moving. I can tell by the bolts, they chatter. Do sit down. Everybody else aboard has a seat.",
		"mark": "A train. I can hear it go over the joints. Is he aboard? He'd be the one looking at the hinges.",
	},
	"ch14_flesh": {
		"barge": "Something down there beats against a lock I know. I thought it was you. It was only your work.",
		"mark": "I thought I had him, just then. It was only a heartbeat.",
	},
	"ch15_watch": {
		"barge": "So many bolts going home tonight. People do love a lock when they're frightened. It was always good for us both.",
		"mark": "All those shutters closing. I say good night to every one. One of you might be him.",
	},
	"ch16_expedition": {
		"barge": "There isn't a door for a hundred miles. How do you bear it?",
		"mark": "Snow. I can hear it not knocking. Do go in, whoever you are.",
	},
	"ch17_briars": {
		"barge": "A hedge is only a door that nobody finished. Come back to one that's done.",
		"mark": "Thorns? He'd have used a hinge.",
	},
}

## Merrow sings a given name every tide, and a name that is given can't be taken.
## From there on he has lost Caelen's.
const NAME_GIVEN := {
	"barge": "I had a name for you. I went to pick it up and somebody was singing it. ...Lock-smith, then.",
	"mark": "I've lost even the name of him now. It was a short one. Somebody is singing it, and they won't stop for me.",
}
const HIS_NAME := "Caelen"


## Every line he could still use here, best first, as [id, text].
static func candidates(chapter: String, route: String, fell: bool, name_given: bool) -> Array:
	var out: Array = []
	if not GENERAL.has(route) or not _in_reach(chapter):
		return out
	var lost_name := name_given and _index(chapter) >= _index(NAME_GIVEN_FROM)
	if lost_name:
		out.append(["%s_name" % route, NAME_GIVEN[route]])
	if CHAPTER.has(chapter):
		out.append(["%s_%s" % [route, chapter], CHAPTER[chapter][route]])
	if fell:
		_add_all(out, "%s_fall" % route, FALL[route], lost_name)
	_add_all(out, route, GENERAL[route], lost_name)
	return out


## Call once when the player dies. Returns the line he says, or "".
static func on_death(game, fell: bool) -> String:
	var route := Remembrance.fact(game, "lock")
	var chapter := str(game.chapter_id)
	if route.is_empty() or not _in_reach(chapter):
		return ""
	var memory := _memory()
	if memory.chapter == chapter and int(memory.quiet) > 0:
		memory.quiet = int(memory.quiet) - 1
		Saves._write_json(PATH, memory)
		return ""
	var given := Remembrance.fact(game, "offer") == "name"
	for option: Array in candidates(chapter, route, fell, given):
		if memory.heard.has(option[0]):
			continue
		memory.heard.append(option[0])
		memory.chapter = chapter
		memory.quiet = QUIET
		Saves._write_json(PATH, memory)
		game.narrative.submit_line({
			"id": "king_" + str(option[0]), "group_id": "king_voice", "speaker_id": "king", "line": option[1],
			"duration": 7.0, "priority": NarrativeSystem.Priority.URGENT,
			"interrupt": NarrativeSystem.Interrupt.DROP_LOWER,
		})
		return option[1]
	return ""


## A new lock choice is a new playthrough as far as he is concerned.
static func forget() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)


static func _add_all(out: Array, prefix: String, lines: Array, lost_name: bool) -> void:
	for i in lines.size():
		if not (lost_name and str(lines[i]).contains(HIS_NAME)):
			out.append(["%s_%d" % [prefix, i], lines[i]])


static func _index(chapter: String) -> int:
	return Saves.CHAPTER_IDS.find(chapter)


static func _in_reach(chapter: String) -> bool:
	return _index(chapter) >= _index(FIRST_CHAPTER) and _index(chapter) <= _index(LAST_CHAPTER)


static func _memory() -> Dictionary:
	var saved := Saves._read_json(PATH)
	var heard: Variant = saved.get("heard")
	var quiet: Variant = saved.get("quiet")
	return {
		"heard": heard if heard is Array else [],
		"chapter": str(saved.get("chapter", "")),
		"quiet": clampi(int(quiet), 0, QUIET) if quiet is float or quiet is int else 0,
	}
