extends RefCounted

## Chapter XVII echo. A menders' lean-to stands on the east verge of the pilgrim
## road. Two red cords with sliding toggles hang beside its door. Set them to the
## knot counts in route order, the orchard then Merrow, and the door opens once.

const L = preload("res://scripts/level_builder.gd")
const Remembrance = preload("res://scripts/depth/remembrance.gd")
const Signs = preload("res://scripts/signs.gd")
const Cloth = preload("res://scripts/cloth.gd")

const CLAIM_ID := "menders_shelter"
const GIFT_ID := "menders_gift"
const JOURNAL_ID := "menders_shelter_open"
const ORCHARD_KNOTS := 2
const MERROW_KNOTS := 3

const DOOR := Vector3(9.0, 0.0, 20.0)
const TOGGLES := [Vector3(7.6, 0.0, 19.0), Vector3(7.6, 0.0, 21.0)]
const GIFT := Vector3(10.3, 0.0, 20.0)
const HANG_X := 0.42
const LINEN := Color("a8936a")
const REACH := 2.2

const TITLE := "THE MENDERS' SHELTER"
const SHORT := "THE SHELTER OPENS  •  SOMETHING WAS LEFT INSIDE"


static func build(game, root: Node3D, _st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var cord: Material = game._material(Color("b43936"))
	var cloth: Material = game._material(Color("e3cb98"))
	var holder := Node3D.new()
	holder.name = "menders_shelter"
	root.add_child(holder)
	var rt := {"toggles": [1, 1], "rings": [], "door": null}
	_shelter(holder, m, rt)
	_toggles(holder, cord, m, rt)
	_interior(holder, m, cloth, cord, Remembrance.menders(game))
	if Remembrance.claimed(game, CLAIM_ID):
		rt.toggles = [ORCHARD_KNOTS, MERROW_KNOTS]
		rt.door.collision_layer = 0
		rt.door.hide()
	rt.gift = Cloth.soft(holder, "menders_gift", Vector3(10.9, 0.46, 20.0), Vector3(0.36, 0.25, 0.34), Color("b39c70"), {"square": 0.6, "lumps": 0.12, "band": cord.albedo_color, "bands": 1})
	rt.gift.visible = not Remembrance.claimed(game, GIFT_ID)
	for i in 2:
		_set_ring(rt, i)
	root.set_meta("thread_shelter", rt)
	game._light(Vector3(8.2, 1.7, 19.2), Color("ffc87a"), 1.7, 5.5)


static func step(_game, _st: Dictionary, _delta: float) -> void:
	pass


static func interact(game, use: bool = false) -> String:
	var root: Node3D = game.level_root
	if not root.has_meta("thread_shelter"):
		return ""
	var rt: Dictionary = root.get_meta("thread_shelter")
	var p: Vector3 = game.player.position
	if Remembrance.claimed(game, CLAIM_ID):
		return _take_gift(game, rt, use) if p.distance_to(GIFT) < 1.5 else ""
	var idx := -1
	var best := INF
	for i in 2:
		var d: float = p.distance_to(TOGGLES[i])
		if d < REACH and d < best:
			best = d
			idx = i
	if idx < 0:
		return ""
	if use:
		rt.toggles[idx] = (rt.toggles[idx] % 4) + 1
		_set_ring(rt, idx)
		game._sound_at("key_turn", TOGGLES[idx] + Vector3.UP, 0.9)
		if rt.toggles[0] == ORCHARD_KNOTS and rt.toggles[1] == MERROW_KNOTS:
			_open(game, rt)
	return "[ E ] SLIDE TOGGLE %s  •  %d" % ["I" if idx == 0 else "II", rt.toggles[idx]]


## A back wall, two side walls and a sloped roof over a single clear opening.
## The door is a solid panel that is removed once the toggles are set.
static func _shelter(holder: Node3D, m: Dictionary, rt: Dictionary) -> void:
	L.box(holder, "shelter_back", Vector3(11.4, 1.05, 20.0), Vector3(0.16, 2.1, 3.0), m.timber)
	for z in [18.5, 21.5]:
		L.box(holder, "shelter_side", Vector3(10.2, 1.05, z), Vector3(2.6, 2.1, 0.16), m.timber)
		L.cylinder(holder, "shelter_post", Vector3(9.0, 1.3, z), 0.09, 2.6, m.timber, true, 8)
	var roof := L.box(holder, "shelter_roof", Vector3(10.2, 2.35, 20.0), Vector3(2.9, 0.08, 3.2), m.iron)
	roof.rotation.z = -atan(0.5 / 2.6)
	rt.door = L.box(holder, "shelter_door", Vector3(9.0, 1.15, 20.0), Vector3(0.16, 2.3, 3.0), m.timber)


## Two vertical red cords hang beside the door. Each carries a brass ring that
## slides between four stops, one for each possible count.
static func _toggles(holder: Node3D, cord: Material, m: Dictionary, rt: Dictionary) -> void:
	for i in 2:
		var c: Vector3 = TOGGLES[i]
		L.cylinder(holder, "toggle_post_%d" % i, c + Vector3.UP * 0.85, 0.05, 1.7, m.timber, true, 6)
		var arm := L.cylinder(holder, "toggle_arm_%d" % i, c + Vector3(0.2, 1.55, 0.0), 0.03, 0.45, m.brass, false, 6)
		arm.rotation.z = PI * 0.5
		L.cylinder(holder, "toggle_cord_%d" % i, c + Vector3(HANG_X, 0.95, 0.0), 0.02, 1.3, cord, false, 6)
		for j in 4:
			var y := 0.45 + 0.25 * j
			L.box(holder, "toggle_stop_%d_%d" % [i, j], c + Vector3(0.07, y, 0.0), Vector3(0.05, 0.03, 0.05), m.brass, false)
		rt.rings.append(_ring_node(holder, Vector3(c.x + HANG_X, 0.45, c.z), cord))
		var label := Label3D.new()
		label.text = "I" if i == 0 else "II"
		label.font_size = 40
		label.pixel_size = 0.004
		label.modulate = Color("ffdea0")
		label.outline_size = 6
		label.position = c + Vector3(-0.08, 1.62, 0.0)
		holder.add_child(label)
		Signs.board(label, -PI * 0.5, m, {"mat": m.iron})


static func _ring_node(holder: Node3D, pos: Vector3, cord: Material) -> MeshInstance3D:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.04
	torus.outer_radius = 0.065
	torus.rings = 12
	torus.ring_segments = 6
	ring.mesh = torus
	ring.material_override = cord
	ring.position = pos
	holder.add_child(ring)
	return ring


static func _set_ring(rt: Dictionary, i: int) -> void:
	rt.rings[i].position.y = 0.45 + 0.25 * (rt.toggles[i] - 1)


## Who travelled this way, shown as furniture behind the door.
static func _interior(holder: Node3D, m: Dictionary, cloth: Material, cord: Material, who: String) -> void:
	match who:
		"infirmary":
			for z in [19.4, 20.6]:
				L.box(holder, "sickbed", Vector3(10.6, 0.17, z), Vector3(1.9, 0.12, 0.66), m.timber, false)
				Cloth.soft(holder, "pillow", Vector3(11.1, 0.29, z), Vector3(0.52, 0.17, 0.46), LINEN, {"square": 0.6, "lumps": 0.08})
				L.cylinder(holder, "bandage", Vector3(11.1, 0.34, z), 0.09, 0.12, cloth, false, 8)
				L.box(holder, "red_mark", Vector3(10.6, 0.28, z), Vector3(0.12, 0.18, 0.12), cord, false)
		"lockhouse":
			L.box(holder, "tool_shelf", Vector3(11.0, 1.1, 20.0), Vector3(0.7, 0.06, 2.6), m.brass, false)
			for z in [19.2, 20.0, 20.8]:
				L.box(holder, "tool", Vector3(10.85, 1.0, z), Vector3(0.1, 0.22, 0.1), m.iron, false)
			for z in [18.9, 21.1]:
				Cloth.hang(holder, "child_coat", Vector3(9.3, 0.85, z), Vector2(0.5, 0.7), LINEN, {"torn": 0.25}).rotation.y = PI * 0.5
		_:
			var roll := Cloth.soft(holder, "bedroll", Vector3(10.6, 0.22, 20.0), Vector3(1.0, 0.38, 0.38), LINEN, {"square": 0.45, "lumps": 0.06, "band": cord.albedo_color, "bands": 2})
			roll.rotation.y = PI * 0.5


static func _open(game, rt: Dictionary) -> void:
	rt.door.collision_layer = 0
	rt.door.hide()
	if Remembrance.claim(game, CLAIM_ID):
		game._sound_at("iron_release", DOOR + Vector3.UP, 1.0)
		game._story_event(JOURNAL_ID, TITLE, _body(Remembrance.menders(game)), SHORT)


## The bundle waits for a player who has room for some of it.
static func _take_gift(game, rt: Dictionary, use: bool) -> String:
	if Remembrance.claimed(game, GIFT_ID):
		return ""
	if not Remembrance.room_for(game, "flask") and not Remembrance.room_for(game, "mana"):
		return "THE MENDERS' BUNDLE  •  YOU HAVE ALL YOU CAN CARRY"
	if use and Remembrance.claim(game, GIFT_ID):
		rt.gift.hide()
		var flask := Remembrance.give(game, "flask", 1)
		var mana := Remembrance.give(game, "mana", game.max_mana)
		game._sound("pickup")
		game._message("FLASK +%d  •  BLUE MANA +%d" % [flask, mana], 3.0)
	return "[ E ] TAKE THE MENDERS' BUNDLE"


static func _body(who: String) -> String:
	var inside: String = (
		"Two low sickbeds stand against the back wall, bandages folded on each pillow."
		if who == "infirmary"
		else "Tools hang from the back wall and two children's coats sit on the pegs."
		if who == "lockhouse"
		else "A single bedroll lies unmarked in the dust."
	)
	return (
		"The shelter by the road opened when I set the two counts in order. "
		+ "The orchard first, then the crossing. Inside, out of the wind: " + inside
	)
