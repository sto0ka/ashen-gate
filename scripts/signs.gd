extends RefCounted
## The writing in the world. `dress` picks a hand for every sign once a chapter is
## built, and `board` gives a sign something to be written on.
##
## Cut or painted signs are Cinzel, chalk and pencil are Caveat Brush, ink on paper
## is IM Fell English. The Relay and the Glass Parish keep their plain enamel type.

const L = preload("res://scripts/level_builder.gd")

const CUT := preload("res://fonts/Cinzel.ttf")
const HAND := preload("res://fonts/CaveatBrush.ttf")
const PRINT := preload("res://fonts/IMFellEnglishSC.ttf")
const ENAMEL := ["ch7_relay", "ch9_glass"]
## Put on a label to choose its hand: "cut", "hand", "print" or "plain".
const HAND_META := &"hand"

static var _faces := {}


static func face(hand: String) -> Font:
	if hand == "plain":
		return ThemeDB.fallback_font
	if not _faces.has(hand):
		var font := FontVariation.new()
		# Signs shrink with distance, so they need mipmaps. Import settings are not
		# kept in the repository, and the interface shares Cinzel without them.
		var type: FontFile = {"cut": CUT, "hand": HAND, "print": PRINT}[hand].duplicate()
		type.generate_mipmaps = true
		font.base_font = type
		if hand == "cut":
			font.variation_opentype = {"wght": 800}
		# Old type is thin, and most signs are read from across a room.
		font.variation_embolden = {"cut": .25, "hand": 0.0, "print": .6}[hand]
		# Arrows, bullets and the odd rune come from the plain font.
		font.fallbacks = [ThemeDB.fallback_font]
		_faces[hand] = font
	return _faces[hand]


static func dress(level: Node3D, chapter: String) -> void:
	for label: Label3D in level.find_children("*", "Label3D", true, false):
		# From behind, words would read backwards.
		if label.billboard == BaseMaterial3D.BILLBOARD_DISABLED:
			label.double_sided = false
		if label.font == null:
			letter(label, _hand_of(label, chapter))


static func _hand_of(label: Label3D, chapter: String) -> String:
	if label.has_meta(HAND_META):
		return str(label.get_meta(HAND_META))
	# Words underfoot were scratched or chalked there by somebody on their knees.
	if String(label.name).to_lower().contains("chalk") or absf(label.global_basis.z.normalized().y) > .9:
		return "hand"
	if label.modulate.get_luminance() < .3:
		return "print"
	return "plain" if chapter in ENAMEL else "cut"


## Changes the hand and keeps the width, so the words still fit what they are on.
static func letter(label: Label3D, hand: String) -> void:
	var font := face(hand)
	var words := label.text if not label.text.is_empty() else "THE LAMPLIGHTERS"
	var before := _wide(label.font if label.font != null else ThemeDB.fallback_font, words, label.font_size)
	var after := _wide(font, words, label.font_size)
	label.font = font
	if hand == "print":
		label.outline_size = 0
	if after > before:
		label.pixel_size *= before / after


static func _wide(font: Font, words: String, size: int) -> float:
	return maxf(1.0, font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)


## Stops `label` from turning to the eye and mounts it on a board that faces `yaw`.
## opts:
##   mat    material of the board. Dark timber by default.
##   hand   "cut", "hand", "print" or "plain"
##   post   metres from the middle of the board down to the floor: stands on two legs
##   chain  metres from the middle of the board up to what it hangs from
##   both   true to write on the back as well. Only for words that never change.
##   room   the longest words the sign will ever carry, if they change
##   glow   true to keep the letters lit. Otherwise the lamps light them.
static func board(label: Label3D, yaw: float, mats: Dictionary, opts := {}) -> Node3D:
	label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	label.rotation = Vector3(0, yaw, 0)
	label.double_sided = false
	label.outline_size = 0
	label.shaded = not opts.get("glow", false)
	letter(label, opts.get("hand", "cut"))
	var words: String = opts.get("room", label.text)
	var size := label.font.get_multiline_string_size(words, label.horizontal_alignment, -1, label.font_size) * label.pixel_size
	var wide := size.x + maxf(.14, size.y * .8)
	var high := size.y + maxf(.05, size.y * .3)
	var wood: Material = opts.get("mat", mats.get("timber"))
	var iron: Material = mats.get("iron", wood)
	var back := Node3D.new()
	back.name = "sign_board"
	label.add_child(back)
	L.box(back, "sign_plank", Vector3(0, 0, -.035), Vector3(wide, high, .05), wood, false)
	for y: float in [-.5, .5]:
		L.box(back, "sign_rail", Vector3(0, y * high, -.035), Vector3(wide + .06, .035, .075), iron, false)
	if opts.get("both", false):
		var other := label.duplicate(0) as Label3D
		for child in other.get_children():
			other.remove_child(child)
			child.free()
		other.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, -.07))
		back.add_child(other)
	for x: float in [-.5, .5]:
		if opts.has("post"):
			var tall: float = opts.post + high * .5
			L.box(back, "sign_leg", Vector3(x * (wide - .1), high * .5 - tall * .5, -.09), Vector3(.07, tall, .06), wood, false)
		if opts.has("chain"):
			var rise: float = opts.chain - high * .5
			L.cylinder(back, "sign_chain", Vector3(x * (wide - .2), high * .5 + rise * .5, -.035), .014, rise, iron, false, 6)
	return back
