extends RefCounted

## Chapter X echo of the Glass Clinic choice. By the return lift, against the
## south wall's east span, the Wall remembers what happened to Brannoc Tull.
##
## copy: a Warden lens post has caught two identical lit face-plates, one struck
##       out, and holds the courier's kit in a cage. The player can withdraw the
##       copied plate once. Brannoc never learns of it.
## lend: Brannoc himself, face returned, keeps a warm place by a brazier and a
##       parcel for whoever carried his name. The parcel is his thanks.
## unmade ("") shows nothing; the wall is just a wall.

const L = preload("res://scripts/level_builder.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")

const META_KEY := &"echo_brannoc_wall"
const CLAIM_ID := "brannoc_wall"

## 1.6 m north of the wall face (world z 52); props mount local +Z toward it.
const ANCHOR := Vector3(8.0, 0.0, 50.4)
const REACH := 2.2


static func build(game, root: Node3D, _st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var choice := Remembrance.fact(game, "clinic")
	var claimed := Remembrance.claimed(game, CLAIM_ID)
	var meta := {"choice": choice, "claimed": claimed, "anchor": ANCHOR}
	root.set_meta(META_KEY, meta)
	if choice != "copy" and choice != "lend":
		return
	var holder := Node3D.new()
	holder.name = "BrannocWall"
	holder.position = ANCHOR
	root.add_child(holder)
	meta["holder"] = holder
	if choice == "copy":
		_build_copy(game, holder, claimed)
	else:
		_build_lend(game, holder, claimed)


static func step(_game, _st: Dictionary, _delta: float) -> void:
	pass


static func interact(game, use := false) -> String:
	var root: Node3D = game.level_root
	if not is_instance_valid(root) or not root.has_meta(META_KEY):
		return ""
	if game.player.position.distance_to(ANCHOR) > REACH:
		return ""
	var meta: Dictionary = root.get_meta(META_KEY)
	var choice := str(meta.get("choice", ""))
	var claimed := bool(meta.get("claimed", false))
	if choice == "copy":
		if use and not claimed:
			_claim_copy(game, root, meta)
		return "ONE FACE LEFT  •  IT IS NOT ENOUGH" if claimed else "[ E ] WITHDRAW THE COPIED PLATE"
	if choice == "lend":
		if not claimed and not Remembrance.room_for(game, "flask"):
			return "BRANNOC'S PARCEL  •  YOUR FLASKS ARE FULL"
		if use and not claimed:
			_claim_lend(game, root, meta)
		return "BRANNOC'S BENCH  •  STILL WARM" if claimed else "[ E ] TAKE THE PARCEL"
	return ""


# ---------------------------------------------------------------------------
# Copy scene: a lens, two of the same face, one struck out, a caged kit.
# ---------------------------------------------------------------------------

static func _build_copy(game, holder: Node3D, claimed: bool) -> void:
	var m: Dictionary = game.mats
	# Warden lens post, watching the wall.
	L.cylinder(holder, "lens_post", Vector3(0, 1.35, 0), 0.09, 2.7, m.iron, false, 8)
	L.cylinder(holder, "lens_post_base", Vector3(0, 0.2, 0), 0.32, 0.4, m.dark, false, 8)
	L.box(holder, "lens_hood", Vector3(0, 2.55, 0.0), Vector3(0.34, 0.34, 0.16), m.iron, false)
	var eye := L.cylinder(holder, "lens_eye", Vector3(0, 2.55, 0.12), 0.15, 0.08, game._material(Color("ff3b30"), true), false, 10)
	eye.rotation.x = PI * 0.5
	_omni(holder, Vector3(0, 2.6, 0.35), Color("ff3b30"), 1.4, 5.5)
	# Two identical lit face-plates on the wall, one struck out.
	var face: StandardMaterial3D = game._material(Color("cfeaff"), true)
	face.emission_energy_multiplier = 1.3
	for side: float in [-1.0, 1.0]:
		L.box(holder, "face_plate_%d" % int(side), Vector3(side * 0.66, 1.7, 1.5), Vector3(0.85, 0.6, 0.06), face, false)
		L.box(holder, "face_frame_%d" % int(side), Vector3(side * 0.66, 1.7, 1.56), Vector3(0.95, 0.7, 0.04), m.brass, false)
	var struck := Node3D.new()
	struck.name = "struck_plate"
	struck.position = Vector3(0.66, 1.7, 1.46)
	holder.add_child(struck)
	var slash := L.box(struck, "strike_slash", Vector3.ZERO, Vector3(0.92, 0.07, 0.03), m.dark, false)
	slash.rotation.z = PI * 0.25
	# A courier's kit locked in a cage on the floor, off the walk line.
	_build_cage(game, holder, Vector3(-0.55, 0.0, 0.55))
	if claimed:
		struck.visible = false
		_hide_copy(holder)


static func _hide_copy(holder: Node3D) -> void:
	for part: String in ["face_plate_1", "face_frame_1"]:
		var node: Node3D = holder.get_node_or_null(part)
		if node != null:
			node.hide()


static func _build_cage(game, parent: Node3D, at: Vector3) -> void:
	var m: Dictionary = game.mats
	var cage := Node3D.new()
	cage.name = "kit_cage"
	cage.position = at
	parent.add_child(cage)
	L.box(cage, "cage_floor", Vector3(0, 0.04, 0), Vector3(0.56, 0.08, 0.56), m.iron, false)
	for x: float in [-0.26, 0.26]:
		for z: float in [-0.26, 0.26]:
			L.box(cage, "cage_bar", Vector3(x, 0.34, z), Vector3(0.05, 0.6, 0.05), m.iron, false)
	L.box(cage, "cage_top", Vector3(0, 0.66, 0), Vector3(0.56, 0.06, 0.56), m.iron, false)
	L.box(cage, "kit_satchel", Vector3(0, 0.22, 0), Vector3(0.36, 0.24, 0.32), game._material(Color("6e4a33")), false)
	L.box(cage, "kit_strap", Vector3(0, 0.3, 0), Vector3(0.06, 0.06, 0.32), m.brass, false)


# ---------------------------------------------------------------------------
# Lend scene: Brannoc himself, warm by a brazier, a parcel under the bench.
# ---------------------------------------------------------------------------

static func _build_lend(game, holder: Node3D, claimed: bool) -> void:
	var m: Dictionary = game.mats
	L.cylinder(holder, "brazier_bowl", Vector3(0, 0.55, 0), 0.5, 0.5, m.iron, false, 10)
	L.cylinder(holder, "brazier_coal", Vector3(0, 0.72, 0), 0.36, 0.16, game._material(Color("ff8c3a"), true), false, 10)
	_omni(holder, Vector3(0, 1.1, 0), Color("ffb35a"), 2.4, 6.5)
	_build_courier(game, holder, Vector3(-0.85, 0.0, 0.2))
	var parcel := Node3D.new()
	parcel.name = "parcel"
	parcel.position = Vector3(-0.85, 0.16, 0.62)
	holder.add_child(parcel)
	L.box(parcel, "parcel_box", Vector3.ZERO, Vector3(0.36, 0.24, 0.36), m.timber, false)
	L.box(parcel, "parcel_cloth", Vector3(0, 0.16, 0), Vector3(0.4, 0.08, 0.4), m.brass, false)
	if claimed:
		parcel.visible = false


static func _build_courier(game, parent: Node3D, at: Vector3) -> void:
	var m: Dictionary = game.mats
	var coat: StandardMaterial3D = game._material(Color("6e4a33"))
	var skin: StandardMaterial3D = game._material(Color("c49a7c"))
	var leather: StandardMaterial3D = game._material(Color("372622"))
	var scarf: StandardMaterial3D = game._material(Color("c39659"))
	L.box(parent, "bench", at + Vector3(0, 0.2, -0.12), Vector3(0.55, 0.4, 0.8), m.timber, false)
	var sitter := Node3D.new()
	sitter.name = "courier"
	sitter.position = at
	parent.add_child(sitter)
	parent = sitter
	at = Vector3.ZERO
	for side: float in [-1.0, 1.0]:
		L.cylinder(parent, "boot", at + Vector3(side * 0.14, 0.26, 0.3), 0.1, 0.44, leather, false, 8)
	L.cylinder(parent, "coat", at + Vector3(0, 0.9, 0), 0.28, 1.05, coat, false, 10)
	L.cylinder(parent, "chest", at + Vector3(0, 1.22, 0), 0.3, 0.5, coat, false, 10)
	L.cylinder(parent, "head", at + Vector3(0, 1.66, 0), 0.15, 0.28, skin, false, 10)
	L.cylinder(parent, "cap", at + Vector3(0, 1.82, 0), 0.17, 0.12, scarf, false, 10)
	preload("res://scripts/cast.gd").swap(sitter, "courier", 1.5)


# ---------------------------------------------------------------------------
# Claims and rewards.
# ---------------------------------------------------------------------------

static func _claim_copy(game, root: Node3D, meta: Dictionary) -> void:
	if not Remembrance.claim(game, CLAIM_ID):
		return
	meta["claimed"] = true
	var holder: Node3D = meta.get("holder")
	if is_instance_valid(holder):
		var struck: Node3D = holder.get_node_or_null("struck_plate")
		if is_instance_valid(struck):
			struck.visible = false
		_hide_copy(holder)
	# Putting it right is allowed at full mana, so it may pay nothing.
	var gain := Remembrance.give(game, "green", 15)
	var thanks := "ONE FACE LEFT  •  HE WILL NEVER KNOW"
	if gain > 0:
		thanks = "GREEN MANA +%d  •  HE WILL NEVER KNOW" % gain
	game._story_event(
		"brannoc_wall_copy",
		"THE WALL REMEMBERS",
		"Two of Brannoc Tull on the wall by the return lift, both lit, one struck out. A courier's kit sat locked in a cage under the lens, still waiting for him. I pulled the copy off its hook and left one face. It is the least of what I took. Some night at some gate, one of us will still be the wrong one.",
		thanks
	)


static func _claim_lend(game, root: Node3D, meta: Dictionary) -> void:
	if not Remembrance.claim(game, CLAIM_ID):
		return
	meta["claimed"] = true
	var holder: Node3D = meta.get("holder")
	if is_instance_valid(holder):
		var parcel: Node3D = holder.get_node_or_null("parcel")
		if is_instance_valid(parcel):
			parcel.visible = false
	game._story_event(
		"brannoc_wall_lend",
		"A WARM PLACE",
		"Brannoc Tull is here on the wall, not a face on a hook but a man beside a brazier, out of the wind. He kept a parcel for me under the bench. A flask, wound clean. He lent me his name once. He has not asked what I did with it.",
		"ALCHEMICAL FLASK +%d" % Remembrance.give(game, "flask", 1)
	)


static func _omni(parent: Node3D, pos: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	parent.add_child(light)
