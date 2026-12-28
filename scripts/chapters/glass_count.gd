extends RefCounted

## Lamp Square. The kiosk has one clerk and two windows. A speaking tube on
## the market side keeps this job separate from Brannoc's papers round the back.
const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")
const Clerk = preload("res://scripts/chapters/glass_checkpoint.gd")
const META := &"glass_count"
const DESK := Vector3(-23.2, 0, -4.0)
# Set back from the road: people walk (0,-28) to (-24,-28) to the Breach gate.
const FIRST := Vector3(-42.4, 0, -34.0)
const SPACING := 2.45
const HOLD := .65
const FOOT := "RETURN TO THE OFFICE OF THE ASSESSOR"
const EMPTY := "------"
const HEADS := [5, 3, 4, 2, 6, 3]
const HOMES := ["THIMBLE", "BASIN", "WREN", "SPOON", "BOOT", "KITE"]
const PEOPLE := ["neighbour_a", "refugee_b", "traveller_d", "neighbour_b", "refugee_c", "traveller_b"]
const ANSWERS := [
	"Five. Six if you count the coat on the peg. I married it for the pockets.",
	"Three. Dad's in bed by the wall. We've run out of chairs to burn.",
	"Four. The lease says three. Does the landlord get a copy?",
	"Two. There's a third pillow. That's between my knees.",
	"Six. I can show you twelve boots. No two go together.",
	"Three. My girls sleep head to foot. They both want the pillow.",
]
const THANKS := [
	"He'll be home at six. I'll have his pockets dry.",
	"Look, Dad. Keep the good chair.",
	"I'll keep the chain on, all the same.",
	"I can bend them again. Both of them.",
	"First dry sock goes to whoever finds its mate.",
	"Now I can warm both ends.",
]

# A lock-smith's pen. Every downstroke finishes with the same backwards
# dogleg and long upturned hook. XV chalks these very same figures.
const STROKES := [
	"",
	"M22 31 Q40 22 47 10 L40 76",
	"M15 30 C26 -2 75 6 56 35 Q48 48 12 72 Q33 67 62 68 L40 76",
	"M16 21 Q41 3 61 13 L33 39 C80 27 64 91 13 72 L40 76",
	"M44 7 L11 54 L66 49 M51 25 L40 76",
	"M64 9 L24 12 L17 41 C72 9 75 86 15 71 L40 76",
	"M61 8 Q17 12 15 54 C12 83 60 80 60 52 Q57 26 16 52 Q12 74 40 76",
]
const TAIL := " l-14 14 36 -9 q27 -5 12 -22 l-6 7"
static var _ink := {}


static func figure(n: int) -> Texture2D:
	if not _ink.has(n):
		var img := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="100"><path d="%s" fill="none" stroke="white" stroke-width="5.5" stroke-linejoin="round" stroke-linecap="round"/></svg>'
		img.load_svg_from_string(svg % (STROKES[n] + TAIL), 3.)
		img.generate_mipmaps()
		_ink[n] = ImageTexture.create_from_image(img)
	return _ink[n]


static func default_state() -> Dictionary:
	return {"winter_taken": false, "winter_sheet": "", "winter_heads": EMPTY, "winter_knocks": 0}


# One place per door. An unanswered door (-) can still be visited. A blank
# (0) is a decision. Even an unfinished round leaves its written doors on file.
static func heads(st: Dictionary) -> String:
	var row := str(st.get("winter_heads", EMPTY))
	if row.length() != 6:
		return EMPTY
	for i in 6:
		if row[i] not in ["-", "0", str(HEADS[i]), str(HEADS[i] - 1)]:
			return EMPTY
	return row


static func door(i: int) -> Vector3:
	return FIRST + Vector3.RIGHT * SPACING * i


static func _station(p: Vector3) -> int:
	if absf(p.y) < 1.1:
		if absf(p.x - DESK.x) < 1.36 and p.z > DESK.z and p.z < DESK.z + 2.05:
			return 6
		var i := roundi((p.x - FIRST.x) / SPACING)
		if i >= 0 and i < 6 and p.z > FIRST.z and p.z < FIRST.z + 2.18 and absf(p.x - door(i).x) < 1.16:
			return i
	return -1


static func build(game, root: Node3D, st: Dictionary) -> void:
	st.merge(default_state())
	var rt := {"doors": [], "read": false, "asked": false, "arm": -1, "elapsed": 0.,
		"card": Slip.new(), "closed": game.level_states.get("ch15_watch", {}).get("verdict_arrived", false)}
	root.set_meta(META, rt)
	root.add_child(rt.card)
	rt.card.write = figure
	rt.card.hide()
	rt.card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m: Dictionary = game.mats
	var paper: Material = game._material(Color("ffdfac"))
	L.box(root, "stove_frame", DESK + Vector3.UP * 1.6, Vector3(1.42, 1.45, .15), m.brass, false)
	L.box(root, "stove_sheet", DESK + Vector3(0, 1.6, .085), Vector3(1.34, 1.37, .04), paper, false)
	sign_at(root, DESK + Vector3(0, 2.56, .12), "THE WINTER COUNT   •   STOVES", .14)
	for text: Label3D in [sign_at(root, DESK + Vector3(0, 1.94, .13), "LAMP SQUARE\nSLEEPERS PER DOOR", .087),
			sign_at(root, DESK + Vector3(0, 1.1, .13), FOOT, .056)]:
		text.modulate = Color("322118")
		text.outline_size = 0
	for i in 6:
		L.box(root, "ruling", DESK + Vector3(0, 1.28 + .08*i, .13), Vector3(1.1, .013, .005), m.iron, false)
	L.cylinder(root, "tube", DESK + Vector3(-.92, .72, .19), .06, 1.44, m.copper)
	L.cone(root, "mouthpiece", DESK + Vector3(-.92, 1.45, .31), .072, .21, .3, m.brass).rotation.x = PI/2
	L.cylinder(root, "throat", DESK + Vector3(-.92, 1.45, .46), .18, .01, m.dark).rotation.x = PI/2
	game._light(DESK + Vector3(0, 2.2, .85), Color("ffbc72"), 1.15, 4.)
	var centre := FIRST + Vector3.RIGHT * (SPACING * 2.5 + .42)
	L.box(root, "lamp_cottages", centre + Vector3(0, 2.8, -1.08), Vector3(6*SPACING, 5.6, 2.16), m.stone)
	L.box(root, "count_cornice", centre + Vector3(0, 3.12, .12), Vector3(6*SPACING, .18, .56), m.copper, false)
	sign_at(root, centre + Vector3(0, 3.62, .08), "LAMP SQUARE   •   STOVE ROUND", .24)
	var glow: Material = game._material(Color("ff8b32"), true)
	for i in 6:
		var p := door(i)
		var home := doorway(root, m, p, i)
		var w := p + Vector3(1.12, 1.54, .07)
		L.box(root, "sash", w, Vector3(.98, 1.44, .13), m.iron, false)
		home.pane = L.box(root, "firelight", w + Vector3.BACK*.08, Vector3(.84, 1.32, .03), glow, false)
		L.box(root, "mullion", w + Vector3.BACK*.12, Vector3(.05, 1.36, .06), m.timber, false)
		L.box(root, "transom", w + Vector3.BACK*.12, Vector3(.93, .05, .06), m.timber, false)
		L.box(root, "sill", w + Vector3(0, -.72, .15), Vector3(1.13, .11, .4), m.stone, false)
		# A pot-bellied stove silhouetted against the glass.
		home.stove = L.cylinder(root, "stove", w + Vector3(0, -.35, .22), .27, .51, m.iron)
		L.cylinder(home.stove, "flue", Vector3(-.1, .62, 0), .065, .99, m.iron)
		L.box(home.stove, "coals", Vector3(0, 0, .26), Vector3(.28, .12, .04), glow, false)
		for x in [-.09, 0., .09]:
			L.box(home.stove, "grate", Vector3(x, 0, .29), Vector3(.018, .15, .02), m.iron, false)
		home.light = game._light(w + Vector3.BACK*.64, Color("ff963c"), 1.6, 3.1)
		home.person = Cast.paint(root, PEOPLE[i], 1.68)
		home.person.position = p + Vector3(.37, .02, .48)
		rt.doors.append(home)
		_sync_home(st, rt, i)
		if i % 2 == 0:
			game._light(p + Vector3(1., 3., 1.8), Color("c5baff"), 1.6, 5.4)


static func sign_at(root: Node3D, pos: Vector3, words: String, height: float) -> Label3D:
	var label := Label3D.new()
	label.text = words
	label.position = pos
	label.font_size = 48
	label.pixel_size = height / 48.
	label.outline_size = 8
	label.modulate = Color("ffe5ae")
	root.add_child(label)
	return label


# Both addresses have the little enamel trade plate the household brought.
static func doorway(root: Node3D, m: Dictionary, at: Vector3, i: int) -> Dictionary:
	var frame := L.box(root, "winter_jamb", at + Vector3(0, 1.27, .07), Vector3(1.34, 2.54, .14), m.timber, false)
	var paint: StandardMaterial3D = m.timber.duplicate()
	paint.albedo_color = Color(["478374", "873f39", "496b88", "a1783a", "554565", "386269"][i])
	L.box(frame, "door_leaf", Vector3(0, -.02, .09), Vector3(1.14, 2.36, .06), paint, false)
	for h in [-.88, .85]:
		L.box(frame, "strap", Vector3(0, h, .14), Vector3(1.16, .075, .04), m.iron, false)
	L.cylinder(frame, "latch", Vector3(-.45, -.17, .17), .07, .13, m.brass).rotation.x = PI/2
	L.box(frame, "plate", Vector3(0, 1.1, .14), Vector3(1.12, .25, .06), m.iron, false)
	sign_at(frame, Vector3(0, 1.1, .18), HOMES[i], .137)
	return {"frame": frame}


static func _sync_home(st: Dictionary, rt: Dictionary, i: int) -> void:
	var n := heads(st)[i]
	var d: Dictionary = rt.doors[i]
	d.light.visible = n not in ["-", "0"]
	d.pane.visible = d.light.visible
	d.stove.visible = d.light.visible
	d.person.visible = n == "-" and bool(int(st.winter_knocks) & (1 << i)) and not rt.closed


static func _choice(p: Vector3, i: int) -> int:
	var x := p.x - door(i).x
	return HEADS[i] if x < -.33 else (0 if x > .33 else HEADS[i] - 1)


static func interact(game, use := false) -> String:
	var root: Node3D = game.level_root
	if not root.has_meta(META):
		return ""
	var rt: Dictionary = root.get_meta(META)
	var st: Dictionary = game._state()
	var p: Vector3 = game.player.position
	var i := _station(p)
	if i < 0 or rt.closed:
		return ""
	if i == 6:
		if st.winter_taken:
			return "STOVE ROUND   •   SIX DOORS BEYOND THE FOUNTAIN"
		if not rt.read:
			if game.narrative.chapter_timer > 0. or game.narrative.is_busy():
				return "THE WINTER COUNT   •   HALLOWAY AT THE TUBE"
			if use:
				rt.read = true
				rt.last = i
				game._sound("page", 1.0, -17.0)
				game.narrative.play_sequence([{"speaker": Clerk.SPEAKER_CLERK, "line": "I'm two hands short, dear. Six doors past the fountain. Just heads. No number, no stove.", "duration": 5.5}], "winter_clerk")
			return "[ E ] READ THE STOVE SHEET WITH HALLOWAY"
		if p.x < DESK.x - .25:
			if use and not rt.asked:
				rt.asked = true
				game.narrative.play_sequence([{"speaker": Clerk.SPEAKER_CLERK, "line": "Everyone, dear. It's a form.", "duration": 3.3}], "winter_clerk")
			return "TAKE THE SHEET  ›" if rt.asked else "[ E ] ASK WHO ELSE READS IT"
		if p.x < DESK.x + .25:
			return "‹  ASK WHO READS IT     /     TAKE THE SHEET  ›"
		if use:
			st.winter_taken = true
			game._sound("pickup", 1.2)
			game._message("SIX DOORS   •   NORTH OF THE FOUNTAIN", 4.)
		return "[ E ] TAKE THE STOVE SHEET"
	if not st.winter_taken:
		return "STOVE ROUND   •   SHEET AT THE PARISH KIOSK, MARKET SIDE"
	var row := heads(st)
	if row[i] != "-":
		return "%s   •   %s" % [HOMES[i], "NO STOVE" if row[i] == "0" else "STOVE LIT"]
	if not (int(st.winter_knocks) & (1 << i)):
		if use:
			rt.last = i
			game.narrative.cancel_group("winter_door")
			st.winter_knocks = int(st.winter_knocks) | (1 << i)
			_sync_home(st, rt, i)
			game.narrative.play_sequence([{"speaker": HOMES[i], "line": ANSWERS[i], "duration": 5.}], "winter_door")
		return "[ E ] KNOCK   •   " + HOMES[i]
	var n := _choice(p, i)
	if use and rt.arm < 0:
		rt.arm = i
		rt.number = n
		rt.elapsed = 0.
	return "[ HOLD E ] " + ("LEAVE BLANK   •   NO STOVE" if n == 0 else "WRITE %d   •   SEND A STOVE" % n)


static func step(game, st: Dictionary, delta: float, _phase: String) -> void:
	var rt: Dictionary = game.level_root.get_meta(META)
	var p: Vector3 = game.player.position
	var i := _station(p)
	if game.hp <= 0 or rt.closed or game.story_director.is_transitioning():
		i = -1
	if i != 6 and rt.read:
		rt.read = false
		rt.asked = false
		game.narrative.cancel_group("winter_clerk")
	if rt.arm != -1:
		if i != rt.arm or not game.unpick_held or _choice(p, i) != rt.number:
			rt.arm = -1
			rt.elapsed = 0.
		else:
			rt.elapsed += minf(.1, delta)
			if rt.elapsed >= HOLD:
				_commit(game, st, rt, i, rt.number)
	# Whoever answered finishes their sentence, even if he is already at the next door.
	if i != rt.get("last", -1):
		rt.last = i
	var card: Slip = rt.card
	card.visible = i == 6 and rt.read or i >= 0 and i < 6 and bool(int(st.winter_knocks) & (1 << i))
	if card.visible:
		card.display(i, heads(st), _choice(p, i) if i < 6 else -1, rt.elapsed, rt.asked)


static func _commit(game, st: Dictionary, rt: Dictionary, i: int, n: int) -> void:
	rt.arm = -1
	rt.elapsed = 0.
	var row := heads(st)
	if row[i] != "-":
		return
	row[i] = str(n)
	st.winter_heads = row
	st.winter_sheet = "blank" if row.replace("-", "").replace("0", "").is_empty() else "marked"
	_sync_home(st, rt, i)
	game.narrative.cancel_group("winter_door")
	var reply: String = THANKS[i] if n else ("I'll break up the good chair, then." if i == 1 else "Well. Shut the door, then.")
	game.narrative.play_sequence([{"speaker": HOMES[i], "line": reply, "duration": 3.5}], "winter_door")
	if not row.contains("-"):
		game._story_event("winter_round", "THE WINTER COUNT", "I knocked at six doors in Lamp Square. Halloway asked for heads. She didn't ask for names. At the foot of the sheet, in the smallest type they had, it said to send it to the Assessor.")


# A held-up slip, never a modal menu. The quoted answer is also on the slip
# for as long as the player wants to consider it, including after a reload.
class Slip extends Control:
	const INK := Color("272021")
	const RUST := Color("89371f")
	var write: Callable
	var station := -1
	var row := ""
	var selected := -1
	var progress := 0.
	var asked := false

	func display(i: int, counts: String, n: int, elapsed: float, question: bool) -> void:
		position = Vector2(35, get_viewport_rect().size.y * .5 - 137)
		if station == i and row == counts and selected == n and progress == elapsed and asked == question:
			return
		station = i
		row = counts
		selected = n
		progress = elapsed
		asked = question
		queue_redraw()

	func _line(words: String, y: float, px := 18, ink := INK) -> void:
		draw_string(ThemeDB.fallback_font, Vector2(12, y), words, HORIZONTAL_ALIGNMENT_CENTER, 402, px, ink)

	func _draw() -> void:
		draw_rect(Rect2(4, 6, 426, 254), Color(0, 0, 0, .66))
		draw_rect(Rect2(0, 0, 426, 254), Color("ead6ad"))
		draw_rect(Rect2(6, 6, 414, 242), RUST, false, 2.)
		_line("THE WINTER COUNT    /    LAMP SQUARE", 34, 18, RUST)
		draw_line(Vector2(15, 46), Vector2(411, 46), RUST)
		if station == 6:
			_line("One stove per door entered.", 84, 21)
			_line("Count everyone who sleeps there.", 115)
			_line("Leave a line empty and the cart goes by.", 143)
			_line("\"Everyone, dear. It's a form.\"" if asked else "Six doors beyond the fountain", 198, 18, RUST)
		elif row[station] == "-":
			draw_multiline_string(ThemeDB.fallback_font, Vector2(20, 69), ANSWERS[station], HORIZONTAL_ALIGNMENT_CENTER, 386, 16, 2, INK)
			for j in 3:
				var n: int = [HEADS[station], HEADS[station] - 1, 0][j]
				var box := Rect2(20 + 132*j, 102, 122, 89)
				if n == selected:
					draw_rect(box, RUST, false, 3.)
					draw_rect(Rect2(box.position, Vector2(122 * progress / HOLD, 6)), RUST)
				if n:
					draw_texture_rect(write.call(n), Rect2(box.position + Vector2(23, 5), Vector2(76, 80)), false, INK)
				else:
					draw_string(ThemeDB.fallback_font, box.position + Vector2(29, 51), "BLANK", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
			_line("‹  Step sideways to choose  ›", 213, 16)
		else:
			var n := int(row[station])
			if n:
				draw_texture_rect(write.call(n), Rect2(144, 50, 138, 144), false, INK)
			_line(HOMES[station] + ("    /    STOVE SENT" if n else "    /    NO STOVE"), 211 if n else 133, 20, RUST)
		_line(FOOT, 238, 15, RUST)
