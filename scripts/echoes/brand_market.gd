extends RefCounted
## Chapter IX: Hollis Brand remembers the Customs choice in the night market.
## Trusted, he keeps a lit stall and hands over a parcel (plus a bonded-stores
## flask if the Tide Cellar shortcut was opened). Wronged, the stall is shuttered
## and he will not serve, but a rain crate holds a bill that can be settled for a
## different supply. Unmade, an anonymous closed stall. Durable state is only
## Remembrance claims and journal entries; runtime refs live in level_root meta.

const Remembrance = preload("res://scripts/depth/remembrance.gd")
const L = preload("res://scripts/level_builder.gd")
const Meshes3D = preload("res://scripts/meshes_3d.gd")

const META := "echo_brand_market"
const STALL := Vector3(-2.5, 0, 22)  # stall centre, front faces south (+z)
const USE := Vector3(-2.5, 0, 24.0)  # standing point for parcel / bill
const STORES := Vector3(-4.8, 0, 22.0)  # standing point for the bonded-stores crate
const REACH := 2.2
const BILL_COST := 10
const AMBER := Color("ffc27a")

const PARCEL_TITLE := "THE QUARTERMASTER'S STALL"
const PARCEL_BODY := "Quartermaster Brand keeps a stall at the north end of the night market. Crates stamped, lamp trimmed, counter swept. He slid a parcel across and said he files his dockets the way I filed his cabinet. I believed him."
const PARCEL_SHORT := "BRAND  •  A PARCEL FOR THE TRUE DEPARTURES"
const STORES_TITLE := "BONDED STORES  •  A FLASK"
const STORES_BODY := "A second crate sits apart, stamped with the bonded-stores mark from the Tide Cellar. The hasp is loose. Inside, a flask, and a tag: TO THE ONE WHO TURNED THE WINCH."
const STORES_SHORT := "BONDED STORES  •  A FLASK"
const BILL_TITLE := "THE BILL IN THE RAIN"
const BILL_BODY := "The stall is shuttered and Brand will not sell to me. A crate left out in the rain holds a bill made out to the Quartermaster. I paid it out of my own blue. He watched, and the thing he said was almost kind."
const BILL_SHORT := "BILL SETTLED  •  HE REMEMBERS"
const BILL_LINE := "You broke my cage. You paid the bill. I know the difference."


static func build(game, root: Node3D, _st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var trust := Remembrance.brand_trust(game)
	var room := {"trust": trust, "state": "", "stores": false}
	if trust == 1:
		room.state = "trusted"
		_trusted(game, root, m, room)
	elif trust == -1:
		room.state = "wronged"
		_wronged(game, root, m, room)
	else:
		room.state = "closed"
		_closed(root, m)
	root.set_meta(META, room)


static func step(_game, _st: Dictionary, _delta: float) -> void:
	pass


static func interact(game, use: bool) -> String:
	var trust := Remembrance.brand_trust(game)
	var p: Vector3 = game.player.global_position
	if trust == 1:
		if _near(p, USE):
			return _parcel(game, use)
		if Remembrance.stores_open(game) and _near(p, STORES):
			return _stores(game, use)
	elif trust == -1 and _near(p, USE):
		return _bill(game, use)
	return ""


# --- Builders ---------------------------------------------------------------

static func _trusted(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	L.box(root, "brand_counter", STALL + Vector3(0, 0.55, 0), Vector3(2.2, 1.1, 0.8), m.timber)
	L.box(root, "brand_counter_top", STALL + Vector3(0, 1.14, 0), Vector3(2.3, 0.06, 0.9), m.brass, false)
	for side in [-1.0, 1.0]:
		L.cylinder(root, "brand_post", STALL + Vector3(side * 1.25, 1.2, 0.15), 0.06, 2.4, m.timber, false, 6)
	var awning := L.box(root, "brand_awning", STALL + Vector3(0, 2.35, 0.1), Vector3(2.9, 0.08, 1.6), m.clay, false)
	awning.rotation.x = 0.12
	var parcel := L.box(root, "brand_parcel", STALL + Vector3(-0.4, 1.34, 0), Vector3(0.62, 0.36, 0.5), m.timber, false)
	L.box(parcel, "brand_stamp", Vector3(0, 0.19, -0.02), Vector3(0.3, 0.05, 0.05), m.blood, false)
	room.brand_market = parcel
	parcel.visible = not Remembrance.claimed(game, "brand_market")
	L.cylinder(root, "brand_stamp", STALL + Vector3(0.6, 1.36, 0.1), 0.05, 0.18, m.brass, false, 8)
	var brand := Meshes3D.build_npc_rig("wounded_guard", m)
	brand.position = STALL + Vector3(0, 0, -0.7)
	brand.rotation.y = PI
	root.add_child(brand)
	game._light(STALL + Vector3(0, 2.1, 0.4), AMBER, 2.4, 7)
	if Remembrance.stores_open(game):
		room.stores = true
		var crate := L.box(root, "brand_stores_crate", Vector3(-4.8, 0.55, 20.5), Vector3(1.1, 1.1, 1.1), m.timber)
		crate.rotation.y = 0.3
		L.box(crate, "stores_mark", Vector3(0, 0.1, 0.56), Vector3(0.5, 0.3, 0.03), m.brass, false)
		var flask := L.cylinder(root, "brand_stores_flask", Vector3(-4.8, 1.15, 20.5), 0.11, 0.26, m.blood, false, 8)
		room.brand_stores = flask
		flask.visible = not Remembrance.claimed(game, "brand_stores")


static func _wronged(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	# Broken slats nailed chest high. Brand watches over the top.
	L.box(root, "brand_shutter", STALL + Vector3(0, 0.66, 0.12), Vector3(2.4, 1.32, 0.12), m.timber)
	for i in 6:
		var slat := L.box(root, "brand_slat", STALL + Vector3(-1.05 + i * 0.42, 0.66, 0.2), Vector3(0.36, 1.32, 0.03), m.timber, false)
		slat.rotation.z = 0.07 if i % 2 == 0 else -0.05
	L.box(root, "brand_broken_slat", STALL + Vector3(0.9, 0.7, 0.24), Vector3(0.34, 1.1, 0.03), m.dark, false).rotation.z = 0.5
	var brand := Meshes3D.build_npc_rig("wounded_guard", m)
	brand.position = STALL + Vector3(0.4, 0, -0.6)
	brand.rotation.y = PI
	root.add_child(brand)
	# A crate left out in the rain, bill inside, in front of the shutter.
	var crate := L.box(root, "brand_bill_crate", STALL + Vector3(0, 0.45, 0.6), Vector3(0.8, 0.9, 0.8), m.timber)
	crate.rotation.y = 0.2
	var bill := L.box(crate, "brand_bill", Vector3(0, 0.44, 0), Vector3(0.5, 0.06, 0.36), m.clay, false)
	room.brand_bill = bill
	bill.visible = not Remembrance.claimed(game, "brand_bill")


static func _closed(root: Node3D, m: Dictionary) -> void:
	# Anonymous closed customs stall: plain shutter, no lamp, no keeper.
	L.box(root, "brand_shutter", STALL + Vector3(0, 1.1, 0.12), Vector3(2.4, 2.2, 0.12), m.timber)
	for side in [-1.0, 1.0]:
		L.cylinder(root, "brand_post", STALL + Vector3(side * 1.25, 1.2, 0.15), 0.06, 2.4, m.timber, false, 6)


# --- Interactions -----------------------------------------------------------

static func _parcel(game, use: bool) -> String:
	if Remembrance.claimed(game, "brand_market"):
		return ""
	if not Remembrance.room_for(game, "mana"):
		return "BRAND'S PARCEL  •  YOUR BLUE MANA IS FULL"
	if use:
		if Remembrance.claim(game, "brand_market"):
			_taken(game, "brand_market")
			Remembrance.give(game, "mana", 35)
			game._sound("pickup")
			game._story_event("brand_market_parcel", PARCEL_TITLE, PARCEL_BODY, PARCEL_SHORT)
	return "[ E ] TAKE THE SUPPLY PARCEL"


static func _stores(game, use: bool) -> String:
	if Remembrance.claimed(game, "brand_stores"):
		return ""
	if not Remembrance.room_for(game, "flask"):
		return "BONDED STORES  •  YOUR FLASKS ARE FULL"
	if use:
		if Remembrance.claim(game, "brand_stores"):
			_taken(game, "brand_stores")
			Remembrance.give(game, "flask", 1)
			game._sound("pickup")
			game._story_event("brand_market_stores", STORES_TITLE, STORES_BODY, STORES_SHORT)
	return "[ E ] OPEN THE BONDED-STORES CRATE"


static func _bill(game, use: bool) -> String:
	if Remembrance.claimed(game, "brand_bill"):
		return ""
	if not Remembrance.room_for(game, "green"):
		return "BRAND'S BILL  •  COME BACK WITH ROOM FOR GREEN MANA"
	if use:
		if game.mana < BILL_COST:
			game._message("NOT ENOUGH BLUE  •  THE BILL IS %d" % BILL_COST, 2.5)
			return "[ E ] SETTLE THE BILL  •  %d BLUE" % BILL_COST
		game.mana -= BILL_COST
		if Remembrance.claim(game, "brand_bill"):
			_taken(game, "brand_bill")
			Remembrance.give(game, "green", 30)
			game._sound("pickup")
			game._story_event("brand_market_bill", BILL_TITLE, BILL_BODY, BILL_SHORT)
			game.narrative.say("HOLLIS BRAND", BILL_LINE, 5.0, AMBER)
	return "[ E ] SETTLE THE BILL  •  %d BLUE" % BILL_COST


# --- Helpers ----------------------------------------------------------------

static func _taken(game, id: String) -> void:
	var item: Variant = game.level_root.get_meta(META).get(id)
	if is_instance_valid(item):
		(item as Node3D).hide()


static func _near(p: Vector3, target: Vector3) -> bool:
	return Vector2(p.x - target.x, p.z - target.z).length() < REACH and absf(p.y - target.y) < 1.6
