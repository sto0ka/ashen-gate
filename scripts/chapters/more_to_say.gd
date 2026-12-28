extends RefCounted
## People the player comes back to. Each has a few lines and gives the next one every
## time; nothing is said over somebody who is still speaking.


## The next of `lines`, or "" while somebody is talking. Kept with the chapter, so a
## reload does not start the person over.
static func next(game, st: Dictionary, who: String, lines: Array) -> String:
	if game.narrative.is_busy():
		return ""
	var key := "more_" + who
	var turn := maxi(0, int(st.get(key, 0)))
	st[key] = turn + 1
	return lines[turn % lines.size()]


static func say(game, st: Dictionary, who: String, voice: String, colour: Color, lines: Array) -> void:
	var line := next(game, st, who, lines)
	if line != "":
		game.narrative.say(voice, line, maxf(3.2, 1.6 + line.length() * .05), colour)
