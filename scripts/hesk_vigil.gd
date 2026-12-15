extends RefCounted

## Optional, interruptible memorial. All durable state uses the journal flags already
## saved across chapters. The player can walk away at any point without losing a turn.
const L = preload("res://scripts/level_builder.gd")
const DOLL := "inscription_anna’s_doll"
const KNOCK := "hesk_knock"
const VIGIL := "hesk_vigil"
const LISTENED := "hesk_listened"
const PUBLIC := "hesk_recorded"
const PRIVATE := "hesk_home"
const INFANT := "HESK — INFANT, UNNAMED"

static func result(game) -> String:
	for key: String in [PUBLIC, PRIVATE]:
		if game.story_flags.has(key):
			return key
	return ""


static func build_vigil(game, root: Node3D, altar: Node3D) -> void:
	root.set_meta("hesk_altar", altar)
	var plate := L.cylinder(altar, "listening_plate", Vector3(0, .06, .396), .29, .04, game.mats.brass, false, 24)
	plate.rotation.x = PI * .5
	for i in 7:
		var angle := float(i) * TAU / 7.0
		L.cylinder(plate, "grille", Vector3(.17*cos(angle), .022, .17*sin(angle)), .026, .008, game.mats.dark, false, 8)
	var mark := Label3D.new()
	mark.text = "C"
	mark.position = Vector3(0,.06,.427)
	mark.font_size = 48
	mark.pixel_size = .004
	mark.modulate = Color("ffd493")
	altar.add_child(mark)
	for i in 4:
		var foot := Vector3((i - 1.5) * .34, .57, 0)
		L.cylinder(altar, "votive_cup", foot + Vector3.UP * .04, .105, .08, game.mats.brass)
		var height := .19 + .045 * i
		L.cylinder(altar, "votive_wax", foot + Vector3.UP * (.08 + height * .5), .062, height, game.mats.ash)
		var flame := MeshInstance3D.new()
		var mesh := QuadMesh.new()
		mesh.size = Vector2(.15, .26)
		flame.mesh = mesh
		flame.material_override = game.mats.flame
		flame.position = foot + Vector3.UP * (height + .19)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		altar.add_child(flame)
		if i == 3:
			flame.name = "fourth_flame"
			flame.visible = game.story_flags.has(VIGIL)


static func build_rack(game, root: Node3D, rack: Node3D) -> void:
	root.set_meta("hesk_vessels", rack)
	for side in [-1, 1]:
		var tag := Label3D.new()
		tag.name = "register" if side < 0 else "family"
		tag.position = Vector3(side * 1.24, 2.02, .36)
		L.box(rack, "register_strip", tag.position + Vector3.FORWARD * .055, Vector3(2.22, .25, .07), game.mats.iron, false)
		tag.pixel_size = .003
		tag.font_size = 40
		tag.outline_size = 7
		tag.modulate = Color("ffd493") if side < 0 else Color("8deae9")
		rack.add_child(tag)
	_sync_rack(game, rack)


static func _sync_rack(game, rack: Node3D) -> void:
	var choice := result(game)
	var choosing: bool = game.story_flags.has(LISTENED) and choice.is_empty()
	var ink := rack.get_node("register") as Label3D
	var home := rack.get_node("family") as Label3D
	ink.text = "THE REGISTER" if choosing else "HESK  ·  IV"
	home.text = "THE FAMILY"
	home.visible = choosing
	var label: Label3D = rack.get_meta("labels")[INFANT]
	if choice == PUBLIC:
		label.text = "HESK, PIP"
		label.pixel_size = .0034
		label.modulate = ink.modulate
	elif choice == PRIVATE:
		label.text = "—"
		label.modulate = home.modulate


# Use the same local bounds for the prompt and the action. The back of the rack
# faces the slag channel and must never offer a choice through the iron backing.
static func interaction(game, use := false) -> String:
	var root: Node3D = game.level_root
	var pos: Vector3 = game.player.global_position
	if root.has_meta("hesk_altar") and not game.story_flags.has(VIGIL):
		var altar: Node3D = root.get_meta("hesk_altar")
		if pos.distance_to(altar.global_position) < 2.15:
			return _altar(game, altar, use)
	if root.has_meta("hesk_vessels") and not game._state().great_gate_open and result(game).is_empty():
		var rack: Node3D = root.get_meta("hesk_vessels")
		var local := rack.to_local(pos)
		if local.z > .25 and local.z < 2.65 and absf(local.y) < 1.3 and absf(local.x) < 2.65:
			return _rack(game, rack, local.x, use)
	return ""


static func _altar(game, altar: Node3D, use: bool) -> String:
	if not game.story_flags.has(KNOCK):
		if use:
			game._sound_at("lever", altar.global_position, 1.45)
			var echo := altar.create_tween()
			echo.tween_interval(.32)
			echo.tween_callback(game._sound_at.bind("lever", altar.global_position, 1.52))
			var clue := "Anna’s signal. Two knocks from the other side." if game.story_flags.has(DOLL) else "Two knocks. Under the wax, a child has scratched ‘knock once for home’."
			game._story_event(KNOCK, "THE OTHER SIDE OF THE DOOR",
				"I fitted brass listening plates to the doors of the Lower Ward. The Watch paid me by the door. Tonight, at Malcor’s altar, I heard someone on the other side. Two knocks. I remember how to answer.", clue)
		return "[ E ] LISTEN AT MALCOR’S VIGIL  •  THREE CANDLES BURN"
	if use:
		altar.get_node("fourth_flame").show()
		game._sound_at("bell", altar.global_position, 1.35)
		game._story_event(VIGIL, "THE FOURTH CANDLE",
			"Malcor wore a hollow in the stone beside the fourth candle. Forty nights trying to remember a name. I knocked once. A girl answered through the wax. “Pip. Mum calls her Pip when she won’t sleep.” Find the Hesk vessels on the west side of the Crucible Hall.",
			"ANNA  ·  “Pip. Mum calls her Pip when she won’t sleep.”\nFind the Hesk rack on the west side of the Crucible Hall.")
	return "[ E ] KNOCK ONCE FOR HOME"


static func _rack(game, rack: Node3D, x: float, use: bool) -> String:
	if not game.story_flags.has(LISTENED):
		if use:
			game._sound_at("bell", rack.global_position, .68)
			var lead := "Two knocks inside the iron. I knocked back."
			if game.story_flags.has(VIGIL) or game.story_flags.has(DOLL) or game.story_flags.has(KNOCK):
				lead = "I knew the knock. I answered before I’d even put down my tools."
			game._story_event(LISTENED, "A NAME FOR HOME",
				lead + " Anna whispered, “We call her Pip.” I built this lock. Every name I cut into its brass can be heard across the city. The King can hear it too. At the gold end I can put Pip on the public roll. At the blue end I can tell her family alone. I can also walk away.",
				"ANNA  ·  “We call her Pip.”\nGold records her name for all, even the King. Blue keeps it in the family.")
			_sync_rack(game, rack)
		return "[ E ] LISTEN TO THE FOURTH HESK VESSEL"
	if absf(x) < .65:
		return "‹  GOLD · PUBLIC RECORD    /    BLUE · FAMILY ONLY  ›"
	var public_name := x < 0.0
	if use:
		if public_name:
			game._story_event(PUBLIC, "THE LINE I CUT",
				"I put Pip’s name beside Anna’s. I used the narrow punch I used on the King’s seals. My hand still knew the angle. Anyone can read it now. Anyone.",
				"PIP HESK  ·  The brass takes the name. Every vessel rings.")
		else:
			game._story_event(PRIVATE, "THE LINE I LEFT BLANK",
				"I took the little brass tongue out of the register and whispered Pip into the hollow. Mara said it back, very softly, the way you do when a child has just fallen asleep.",
				"The register falls silent. From inside the iron, Mara whispers, “Pip.”")
		_sync_rack(game, rack)
		mark_raft(game, game.level_root)
		game._sound_at("bell" if public_name else "pickup", rack.global_position, .92 if public_name else .72)
	return "[ E ] RECORD PIP FOR THE CITY AND THE KING" if public_name else "[ E ] WHISPER PIP TO HER FAMILY ALONE"

# Keep the family's lights visible through the open gate, including after a reload.
static func mark_raft(game, root: Node3D) -> void:
	var choice := result(game)
	if choice.is_empty() or not root.has_meta("hesk_raft"):
		return
	var raft: Node3D = root.get_meta("hesk_raft")
	if raft.has_meta("memorial"):
		return
	raft.set_meta("memorial", true)
	raft.position = Vector3(1.8, -.6, -56.0)
	var glow := StandardMaterial3D.new()
	glow.emission_enabled = true
	glow.emission = Color("ffbc54") if choice == PUBLIC else Color("65eee1")
	glow.emission_energy_multiplier = 4.0
	for i in 4:
		var x := (i - 1.5) * .75
		var h := .46 if i == 3 else .76
		L.cylinder(raft, "lantern_foot", Vector3(x,-.14,1.25), .18,.12, game.mats.brass)
		L.cylinder(raft, "passenger_light", Vector3(x,-.2-h*.5,1.25), .13,h, glow)
		L.cone(raft, "lantern_cap", Vector3(x,-.28-h,1.25), .04,.21,.16,game.mats.brass)
