extends RefCounted

## Chapter XVI echo of the two drowned-name choices. A small Gillwright bell
## carried up from Merrow sits on the east side of the camp.
##
## quarter "spoken": the name LORAS is cut into the bell, and it hums as the
##         player draws near. "written": the bell is wrapped in cloth beside a
##         slate turned face down, so the name stays unwitnessed.
## tide "keep": still seawater waits in a basin. "rise": dry salt and a green
##         shoot. An unmade value shows a plain bell or a bare patch of marl.

const L = preload("res://scripts/level_builder.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const META_KEY := &"echo_merrow_bell"
const CLAIM_ID := "merrow_bell"

## East of the camp (x > 0), beside the east tent.
const ANCHOR := Vector3(12.0, 0.0, 31.5)
const REACH := 2.2
const HUM_RADIUS := 4.0
const HUM_RESET := 6.5


static func build(game, root: Node3D, _st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var quarter := Remembrance.fact(game, "quarter")
	var tide := Remembrance.fact(game, "tide")
	var claimed := Remembrance.claimed(game, CLAIM_ID)
	var meta := {"quarter": quarter, "tide": tide, "claimed": claimed, "anchor": ANCHOR, "hummed": false}
	root.set_meta(META_KEY, meta)
	var holder := Node3D.new()
	holder.name = "MerrowBell"
	holder.position = ANCHOR
	root.add_child(holder)
	meta["holder"] = holder
	_build_bell(game, holder, quarter, tide)


static func step(game, _st: Dictionary, _delta: float) -> void:
	var root: Node3D = game.level_root
	if not is_instance_valid(root) or not root.has_meta(META_KEY):
		return
	var meta: Dictionary = root.get_meta(META_KEY)
	if str(meta.get("quarter", "")) != "spoken":
		return
	var d: float = game.player.position.distance_to(meta.get("anchor", ANCHOR) as Vector3)
	if d < HUM_RADIUS and not bool(meta.get("hummed", false)):
		meta["hummed"] = true
		game._sound_at("underwater_bell", (meta.get("anchor", ANCHOR) as Vector3) + Vector3.UP, 0.85)
	elif d > HUM_RESET:
		meta["hummed"] = false


static func interact(game, use := false) -> String:
	var root: Node3D = game.level_root
	if not is_instance_valid(root) or not root.has_meta(META_KEY):
		return ""
	if game.player.position.distance_to(ANCHOR) > REACH:
		return ""
	var meta: Dictionary = root.get_meta(META_KEY)
	var quarter := str(meta.get("quarter", ""))
	var claimed := bool(meta.get("claimed", false))
	var kind := "mana" if meta.get("tide", "") == "keep" else "green"
	if not claimed and not Remembrance.room_for(game, kind):
		return "THE MERROW BELL  •  YOUR %s MANA IS FULL" % ("BLUE" if kind == "mana" else "GREEN")
	if use and not claimed:
		_claim(game, root, meta)
	if claimed:
		return "THE SLATE STAYS FACE DOWN" if quarter == "written" else "THE BELL IS QUIET NOW"
	match quarter:
		"spoken":
			return "[ E ] RING THE HUMMING BELL"
		"written":
			return "[ E ] TURN THE SLATE"
		_:
			return "[ E ] RING THE CAMP BELL"


# ---------------------------------------------------------------------------
# Geometry.
# ---------------------------------------------------------------------------

static func _build_bell(game, holder: Node3D, quarter: String, tide: String) -> void:
	var m: Dictionary = game.mats
	L.cylinder(holder, "plinth", Vector3(0, 0.16, 0), 0.38, 0.32, m.stone, false, 10)
	var bell := L.cone(holder, "bell", Vector3(0, 0.95, 0), 0.34, 0.15, 0.52, m.brass, 10)
	bell.rotation.x = PI
	L.cylinder(holder, "bell_crown", Vector3(0, 1.22, 0), 0.1, 0.1, m.iron, false, 6)
	_omni(holder, Vector3(0, 1.3, 0), Color("9be8e0"), 0.9, 3.2)
	if quarter == "spoken":
		L.cylinder(holder, "name_band", Vector3(0, 0.95, 0), 0.36, 0.12, game._material(Color("9be8e0"), true), false, 10)
		_label(holder, Vector3(-0.37, 0.95, 0), "LORAS", Color("dff6f2"))
	elif quarter == "written":
		L.cylinder(holder, "bell_cloth", Vector3(0, 1.04, 0), 0.42, 0.62, game._material(Color("d8d0c0")), false, 10)
		var slate := L.box(holder, "slate", Vector3(0.52, 0.06, 0.34), Vector3(0.4, 0.05, 0.5), m.dark, false)
		slate.rotation.y = -0.4
		L.box(holder, "slate_chalk", Vector3(0.52, 0.09, 0.34), Vector3(0.05, 0.012, 0.5), game._material(Color("e8e4d8")), false)
	match tide:
		"keep":
			L.cylinder(holder, "basin", Vector3(0.72, 0.1, -0.24), 0.55, 0.2, m.dark, false, 12)
			L.cylinder(holder, "sea_water", Vector3(0.72, 0.16, -0.24), 0.46, 0.03, game._material(Color("2f8fa3"), true), false, 12)
		"rise":
			L.cone(holder, "salt_mound", Vector3(0.72, 0.1, -0.24), 0.5, 0.18, 0.2, game._material(Color("e8f4f2")), 8)
			L.cone(holder, "green_shoot", Vector3(0.72, 0.28, -0.24), 0.04, 0.12, 0.5, game._material(Color("38ff88"), true), 6)


static func _claim(game, _root: Node3D, meta: Dictionary) -> void:
	if not Remembrance.claim(game, CLAIM_ID):
		return
	meta["claimed"] = true
	game._sound_at("bell", ANCHOR + Vector3.UP, 0.9)
	var quarter := str(meta.get("quarter", ""))
	var tide := str(meta.get("tide", ""))
	var body := "A little Gillwright bell, carried up from Merrow and set down on the east side of the camp. "
	if quarter == "spoken":
		body += "Loras is cut into its side, and it hums when I stand near, as if the name were still being said somewhere. "
	elif quarter == "written":
		body += "It is wrapped in cloth, and a slate lies beside it face down. I turned it over once, alone. Nobody else will read it. "
	else:
		body += "Somebody carried it a long way and set it down gently. "
	match tide:
		"keep":
			body += "Around it a basin of still seawater, kept the way Merrow keeps: patient, holding."
		"rise":
			body += "Around it dry salt and one green shoot, already reaching up."
		_:
			body += "The ground around it is just black marl."
	var reward: String
	match tide:
		"keep":
			reward = "BLUE MANA +%d" % Remembrance.give(game, "mana", 25)
		"rise":
			reward = "GREEN MANA +%d" % Remembrance.give(game, "green", 25)
		_:
			reward = "GREEN MANA +%d" % Remembrance.give(game, "green", 20)
	game._story_event("merrow_bell_taken", "THE MERROW BELL", body, reward)


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	parent.add_child(light)


static func _label(parent: Node3D, pos: Vector3, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.rotation.y = -PI * 0.5
	l.font_size = 36
	l.pixel_size = 0.0028
	l.modulate = color
	l.outline_size = 6
	l.outline_modulate = Color(color.darkened(0.7), 0.8)
	l.double_sided = false
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	parent.add_child(l)
