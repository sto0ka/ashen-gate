extends RefCounted
## What cannot be undone is asked twice: the first press only says so.
const SECONDS := 4.0


static func sure(game, what: String) -> bool:
	var root: Node3D = game.level_root
	var asked: Array = root.get_meta("asked_twice", ["", 0.0])
	if asked[0] == what and float(game.elapsed) <= float(asked[1]):
		root.remove_meta("asked_twice")
		return true
	root.set_meta("asked_twice", [what, float(game.elapsed) + SECONDS])
	game._sound("page", 1.0, -17.0)
	game._message("THIS CANNOT BE UNDONE  •  PRESS AGAIN TO CONFIRM", SECONDS)
	return false


## A listener may cut a long speech short, on purpose: this press only makes it
## quiet, the choice still asks for its own. The journal keeps what was said.
## Returns "" once nobody is speaking.
static func cut_in(game, place: String, use: bool) -> String:
	if not game.narrative.is_speaking():
		return ""
	if use:
		game.narrative.clear_dialogue()
		game._sound("page", 1.0, -17.0)
	return "[ E ] %s  •  CUT THEM SHORT" % place
