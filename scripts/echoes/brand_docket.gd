extends RefCounted
## Chapter XV: Hollis Brand remembers the Customs choice near the watch square.
## Trusted, a filed docket on a lit clerk's desk gives the sweep timing and a
## small supply. Wronged, a notice carries Brand's own testimony about the broken
## cage, and behind it he left a flask if the market bill was settled. Unmade,
## nothing. Durable state is only Remembrance claims and journal entries; runtime
## refs live in level_root meta.

const Remembrance = preload("res://scripts/depth/remembrance.gd")
const L = preload("res://scripts/level_builder.gd")

const META := "echo_brand_docket"
const DESK := Vector3(-6, 0, 4)     # standing point, east of the desk / notice
const REACH := 2.2
const AMBER := Color("ffc27a")

const DOCKET_TITLE := "THE QUARTERMASTER'S DOCKET"
const DOCKET_BODY := "A filed docket on a lit clerk's desk, left where the Watch would not look. Brand has been timing them. The bell runs a twenty-four second round, and the sweep comes on the last six seconds. He filed this for me."
const DOCKET_SHORT := "SWEEP  •  LAST SIX SECONDS OF THE ROUND"
const NOTICE_TITLE := "BRAND'S TESTIMONY"
const NOTICE_BODY := "A notice nailed where the Watch posts its curfew. In Brand's hand: THE CAGE I HID IN IS BROKEN. I DID NOT BREAK IT. THE LOCKSMITH DID. I HEARD EVERY SLAT GO."
const NOTICE_SHORT := "BRAND'S TESTIMONY  •  NAILED UP"
const LEFT_TITLE := "SOMETHING HE LEFT"
const LEFT_BODY := "Behind the notice, a flask wrapped in tar-cloth, with a scrap that reads FOR THE BILL. So he remembered what I paid in the rain. He only wanted it to look like nothing."
const LEFT_SHORT := "A FLASK  •  HE LEFT IT ANYWAY"


static func build(game, root: Node3D, _st: Dictionary) -> void:
	var m: Dictionary = game.mats
	var trust := Remembrance.brand_trust(game)
	var room := {"trust": trust, "state": ""}
	if trust == 1:
		room.state = "trusted"
		_trusted(game, root, m, room)
	elif trust == -1:
		room.state = "wronged"
		_wronged(game, root, m, room)
	else:
		room.state = "none"
	root.set_meta(META, room)


static func step(_game, _st: Dictionary, _delta: float) -> void:
	pass


static func interact(game, use: bool) -> String:
	var trust := Remembrance.brand_trust(game)
	if not _near(game.player.global_position, DESK):
		return ""
	if trust == 1:
		return _docket(game, use)
	if trust == -1:
		return _notice(game, use)
	return ""


# --- Builders ---------------------------------------------------------------

static func _trusted(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	L.box(root, "clerk_desk", Vector3(-7.2, 0.5, 4), Vector3(1.4, 1.0, 2.2), m.timber)
	L.box(root, "clerk_desk_top", Vector3(-7.2, 1.03, 4), Vector3(1.5, 0.06, 2.3), m.brass, false)
	L.box(root, "brand_docket", Vector3(-6.95, 1.1, 4), Vector3(0.42, 0.05, 0.3), m.clay, false)
	L.box(root, "docket_tie", Vector3(-6.95, 1.13, 4), Vector3(0.44, 0.01, 0.04), m.ember, false)
	# The docket stays readable. The blue phial beside it is the supply.
	room.brand_docket = L.cylinder(root, "docket_phial", Vector3(-6.75, 1.16, 3.55), 0.05, 0.2, game._material(Color("5ab4ff"), true), false, 8)
	room.brand_docket.visible = not Remembrance.claimed(game, "brand_docket")
	L.cylinder(root, "clerk_lamp_base", Vector3(-6.75, 1.08, 4.55), 0.08, 0.1, m.brass, false, 8)
	L.cylinder(root, "clerk_lamp_glow", Vector3(-6.75, 1.18, 4.55), 0.06, 0.14, m.ember, false, 8)
	game._light(Vector3(-6.75, 1.3, 4.55), AMBER, 1.6, 5.5)


static func _wronged(game, root: Node3D, m: Dictionary, room: Dictionary) -> void:
	L.cylinder(root, "notice_post", Vector3(-7.0, 0.7, 4), 0.07, 1.4, m.iron, true, 8)
	L.box(root, "notice_board", Vector3(-6.9, 1.2, 4), Vector3(0.06, 0.9, 1.4), m.timber, false)
	L.box(root, "notice_paper", Vector3(-6.86, 1.2, 4), Vector3(0.02, 0.6, 1.0), m.clay, false)
	_sign(root, Vector3(-6.83, 1.2, 4), "THE CAGE\nHOLLIS BRAND")
	if Remembrance.claimed(game, "brand_bill"):
		var flask := L.cylinder(root, "brand_left_flask", Vector3(-7.4, 0.3, 4), 0.11, 0.26, m.blood, false, 8)
		room.brand_watch_left = flask
		flask.visible = not Remembrance.claimed(game, "brand_watch_left")


# --- Interactions -----------------------------------------------------------

static func _docket(game, use: bool) -> String:
	if use:
		game._sound("page", 1.0, -17.0)
		game._story_event("brand_watch_docket", DOCKET_TITLE, DOCKET_BODY)
		game._message(DOCKET_SHORT, 4.5)
		if Remembrance.room_for(game, "mana") and Remembrance.claim(game, "brand_docket"):
			_taken(game, "brand_docket")
			Remembrance.give(game, "mana", 35)
			game._sound("pickup")
	return "[ E ] READ THE FILED DOCKET"


static func _notice(game, use: bool) -> String:
	var settled := Remembrance.claimed(game, "brand_bill")
	var flask_left := Remembrance.claimed(game, "brand_watch_left")
	if use:
		game._sound("page", 1.0, -17.0)
		game._story_event("brand_watch_notice", NOTICE_TITLE, NOTICE_BODY, NOTICE_SHORT)
		if settled and not flask_left and Remembrance.room_for(game, "flask") and Remembrance.claim(game, "brand_watch_left"):
			_taken(game, "brand_watch_left")
			Remembrance.give(game, "flask", 1)
			game._sound("pickup")
			game._story_event("brand_watch_left", LEFT_TITLE, LEFT_BODY, LEFT_SHORT)
	if settled and not flask_left and game.story_flags.has("brand_watch_notice") and not Remembrance.room_for(game, "flask"):
		return "BEHIND THE NOTICE  •  YOUR FLASKS ARE FULL"
	if settled and not flask_left:
		return "[ E ] READ THE NOTICE  •  A FLASK BEHIND IT"
	return "[ E ] READ BRAND'S TESTIMONY"


# --- Helpers ----------------------------------------------------------------

static func _taken(game, id: String) -> void:
	var item: Variant = game.level_root.get_meta(META).get(id)
	if is_instance_valid(item):
		(item as Node3D).hide()


static func _sign(root: Node3D, pos: Vector3, text: String) -> void:
	var label := Label3D.new()
	label.position = pos
	# Written on the paper. A billboard would turn half of it into the board.
	label.rotation.y = PI * 0.5
	label.text = text
	label.modulate = Color("e8d8b4")
	label.font_size = 34
	label.outline_size = 6
	label.pixel_size = 0.0035
	root.add_child(label)


static func _near(p: Vector3, target: Vector3) -> bool:
	return Vector2(p.x - target.x, p.z - target.z).length() < REACH and absf(p.y - target.y) < 1.6
