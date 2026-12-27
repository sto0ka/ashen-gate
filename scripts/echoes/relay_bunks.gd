extends RefCounted

## Chapter XIII echo: the three Relay crews' belongings, left in the sleeper.
## A crew still below the Relay has an empty place on the rack, with the strap
## still hanging and its lamp out. The crews that came up left their things
## and a lit lamp. One bundle on the shelf is for the player. The rest stays.

const L = preload("res://scripts/level_builder.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const META_KEY := "relay_bunks"
const RACK := Vector3(-4.2, 0.0, 33.5)
const REACH := 2.2
const CLAIM_ID := "relay_bunks"

## What the bundle holds, by outcome.
const GIFTS := {"left_sorters": ["flask", 1], "left_runners": ["flask", 1], "left_clerks": ["flask", 1], "all_nell": ["green", 30], "all_archive": ["mana", 35]}

const GROUPS := ["sorters", "runners", "clerks"]
const NAMES := {"sorters": "SORTERS", "runners": "RUNNERS", "clerks": "CLERKS"}
const OFFSET := {"sorters": -0.8, "runners": 0.0, "clerks": 0.8}

const LAMP_ON := Color("ffc98a")
const LAMP_OFF := Color("38302a")
const PAPER := Color("c7b68c")
const LEATHER := Color("3a2a24")
const CREAM := Color("e8d6b0")
const ASH := Color("7a2a22")


static func build(game, root: Node3D, st: Dictionary) -> void:
	var line := Remembrance.fact(game, "line")
	var left := Remembrance.left_below(game)
	var m: Dictionary = game.mats
	var came_up: Array = []
	if line != "":
		for g: String in GROUPS:
			if left != g:
				came_up.append(g)
	var rt := {"time": 0.0, "contents": [], "lamps": [], "came_up": came_up, "burned": line == "all_archive"}
	root.set_meta(META_KEY, rt)
	# Backboard and shelf against the rear wall, west of the return mirror.
	L.box(root, "bunks_back", RACK + Vector3(0, 1.9, 0.2), Vector3(2.6, 3.0, 0.12), m.timber, false)
	L.box(root, "bunks_shelf", RACK + Vector3(0, 1.55, 0.0), Vector3(2.6, 0.08, 0.5), m.timber, false)
	for g: String in GROUPS:
		_build_niche(game, root, rt, m, g, line, left)
	_build_archive(root, line)
	# The bundle sits in the empty place, or with the clerks' things if all came up.
	var tint: Color = {"flask": LEATHER, "green": Color("38ff88"), "mana": Color("5ab4ff")}.get(GIFTS.get(line, [""])[0], LEATHER)
	var spot: float = OFFSET.get(left, 0.4)
	rt.gift = L.cylinder(root, "bunks_gift", RACK + Vector3(spot, 1.7, -0.12), 0.06, 0.22, _glow(tint, left == ""), false, 8)
	rt.gift.visible = line != "" and not Remembrance.claimed(game, CLAIM_ID)


static func _build_niche(game, root: Node3D, rt: Dictionary, m: Dictionary, g: String, line: String, left: String) -> void:
	var at: Vector3 = RACK + Vector3(OFFSET[g], 0.0, 0.0)
	var lit := line != "" and left != g
	# Hanging strap stays whether or not the crew came up.
	L.box(root, "bunks_strap_" + g, at + Vector3(0, 2.6, 0.1), Vector3(0.06, 0.5, 0.03), game._material(Color("5a4630")), false)
	# A name plate hangs off the front of the shelf, facing down the car.
	L.box(root, "bunks_plate_" + g, at + Vector3(0, 1.4, -0.26), Vector3(0.7, 0.2, 0.02), m.timber, false)
	_label(root, at + Vector3(0, 1.4, -0.28), NAMES[g], Color("c9b58a"), 26, 0.004)
	if lit:
		_build_belongings(root, rt, m, g, at)
	_build_lamp(game, root, rt, at + Vector3(0, 2.15, -0.1), lit)


static func _build_belongings(root: Node3D, rt: Dictionary, m: Dictionary, g: String, at: Vector3) -> void:
	match g:
		"sorters":
			for i in 2:
				var p: Node3D = L.box(root, "bunks_parcel_" + str(i), at + Vector3(-0.12 + i * 0.24, 1.72 + (i % 2) * 0.16, 0.0), Vector3(0.22, 0.14, 0.2), _solid(PAPER), false)
				rt.contents.append(p)
			var twine: Node3D = L.cylinder(root, "bunks_string", at + Vector3(0, 1.86, 0.0), 0.02, 0.42, _solid(Color("6b5a3a")), false, 6)
			twine.rotation.z = PI * 0.5
			rt.contents.append(twine)
		"runners":
			for i in 2:
				var shoe: Node3D = L.box(root, "bunks_shoe_" + str(i), at + Vector3(-0.14 + i * 0.28, 1.62, 0.0), Vector3(0.2, 0.1, 0.3), _solid(LEATHER), false)
				rt.contents.append(shoe)
		"clerks":
			var stamp: Node3D = L.cylinder(root, "bunks_stamp", at + Vector3(-0.1, 1.72, 0.0), 0.05, 0.14, m.brass, false, 8)
			rt.contents.append(stamp)
			var ledger: Node3D = L.box(root, "bunks_ledger", at + Vector3(0.14, 1.62, 0.0), Vector3(0.26, 0.05, 0.2), _solid(CREAM), false)
			rt.contents.append(ledger)


static func _build_lamp(game, root: Node3D, rt: Dictionary, at: Vector3, lit: bool) -> void:
	var bulb := L.cylinder(root, "bunks_lamp", at, 0.05, 0.12, _glow(LAMP_ON if lit else LAMP_OFF, lit), false, 8)
	var light: OmniLight3D = game._light(at, LAMP_ON, 1.1 if lit else 0.0, 2.6)
	rt.lamps.append({"bulb": bulb, "light": light, "lit": lit})


## Copies of the names hang above the rack. The archive itself never left the
## Relay. all_archive shows the capsules scorched blank.
static func _build_archive(root: Node3D, line: String) -> void:
	if line == "":
		return
	if line == "all_archive":
		for i in 5:
			L.cylinder(root, "bunks_name_cap", RACK + Vector3(-0.9 + i * 0.45, 3.05, 0.06), 0.05, 0.24, _glow(ASH, true), false, 6)
		return
	for i in 5:
		L.cylinder(root, "bunks_name_cap", RACK + Vector3(-0.9 + i * 0.45, 3.05, 0.06), 0.05, 0.24, _glow(CREAM, false), false, 6)
	_label(root, RACK + Vector3(0, 3.28, 0.12), "THE NAMES, COPIED", Color("c9b58a"), 26, 0.006)


static func _label(root: Node3D, pos: Vector3, text: String, color: Color, size: int, pixel: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.font_size = size
	l.pixel_size = pixel
	l.modulate = color
	l.outline_size = 6
	l.rotation.y = PI
	root.add_child(l)
	return l


static func _glow(color: Color, lit: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.6
	if lit:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 2.2
	return m


static func _solid(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.86
	return m


static func step(game, _st: Dictionary, delta: float) -> void:
	var rt := _rt(game)
	if rt.is_empty():
		return
	rt.time = float(rt.time) + delta
	for lamp: Variant in rt.lamps:
		var d: Dictionary = lamp
		var light: OmniLight3D = d.light as OmniLight3D
		if bool(d.lit) and is_instance_valid(light):
			light.light_energy = 1.05 + 0.12 * sin(float(rt.time) * 3.0 + light.position.x)


static func interact(game, use: bool) -> String:
	var p: Vector3 = game.player.global_position
	if Vector2(p.x - RACK.x, p.z - RACK.z).length() > REACH or absf(p.y - RACK.y) > 2.6:
		return ""
	var line := Remembrance.fact(game, "line")
	if line == "":
		return "AN EMPTY RACK  •  NOBODY'S THINGS MADE THIS TRAIN"
	if Remembrance.claimed(game, CLAIM_ID):
		return "THE RELAY RACK  •  THE REST IS THEIRS"
	var kind: String = GIFTS[line][0]
	if not Remembrance.room_for(game, kind):
		return "THE RELAY RACK  •  %s" % {"flask": "YOUR FLASKS ARE FULL", "green": "YOUR GREEN MANA IS FULL", "mana": "YOUR BLUE MANA IS FULL"}[kind]
	if use:
		_take(game, line)
	return "[ E ] TAKE WHAT THEY LEFT YOU"


static func _take(game, line: String) -> void:
	if not Remembrance.claim(game, CLAIM_ID):
		return
	game._sound("pickup", 1.0)
	Remembrance.give(game, GIFTS[line][0], GIFTS[line][1])
	match line:
		"left_sorters":
			game._message("A SEALED RATION  •  LEFT FOR THE SORTERS", 3.2)
			game._story_event("echo_bunks_sorters", "THE RELAY RACK",
				"The sorters' place on the rack is empty. The strap still hangs and the lamp is out. The runners and the clerks left a sealed ration beneath it, for the ones who stayed below.", "")
		"left_runners":
			game._message("A SEALED RATION  •  LEFT FOR THE RUNNERS", 3.2)
			game._story_event("echo_bunks_runners", "THE RELAY RACK",
				"The runners' shoes aren't on the rack. Only the strap and a cold lamp. The sorters and the clerks left a ration in the empty space, for the ones who stayed below.", "")
		"left_clerks":
			game._message("A SEALED RATION  •  LEFT FOR THE CLERKS", 3.2)
			game._story_event("echo_bunks_clerks", "THE RELAY RACK",
				"The clerks' stamp and ledger are not on the rack. The strap hangs empty and the lamp is out. The sorters and the runners left a ration beside the cold place, for the ones who stayed below.", "")
		"all_nell":
			game._message("A GREEN PHIAL  •  FROM THE SORTERS' PARCELS", 3.2)
			game._story_event("echo_bunks_all_nell", "THE RELAY RACK",
				"Three places, all lit. The sorters' parcels, the runners' shoes, the clerks' stamp and ledger. Somebody has copied out the archive and hung it above them. In one parcel a green phial nobody ever sorted away.", "")
		"all_archive":
			game._message("A BLUE CAPSULE  •  THE LAST NAME TO SURVIVE", 3.2)
			game._story_event("echo_bunks_all_archive", "THE RELAY RACK",
				"Three places, all lit, and above them the name capsules scorched blank. The archive is gone. Under the clerks' stamp one blue capsule survived the burn, with a name on it I cannot read.", "")
	var rt := _rt(game)
	if rt.is_empty():
		return
	rt.gift.hide()


static func _rt(game) -> Dictionary:
	if not is_instance_valid(game) or not is_instance_valid(game.level_root) or not game.level_root.has_meta(META_KEY):
		return {}
	return game.level_root.get_meta(META_KEY)
