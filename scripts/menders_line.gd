extends Node3D

## The menders use Caelen's laundry lifts to get people past the Tithe.
## Only the three decisions persist. Letting go or reloading releases a grip.
const L = preload("res://scripts/level_builder.gd")
const RELEASED := "menders_line_released"
const WEST := "menders_infirmary"
const EAST := "menders_lockhouse"
const HAULED := "menders_line_hauled"
const COURT := Vector3(-5.65, 0, 28.27)
const TOWER := Vector3(6.3, 0, 26.13)
const RIM := Vector3(9.1, 6, 14.88)
const PULL := 3.28
const WICK := Color("ffc87a")

var _game: WeakRef
var _cloth: StandardMaterial3D
var _cord: StandardMaterial3D
var _offers: Array[Dictionary] = []
var _stations: Array[Node3D] = []
var _basket: Node3D
var _rope: Node3D
var _drum: Node3D
var _sign: Label3D
var _grip: Node3D
var _suspension: Node3D
var _side := 0
var _teeth := 0


func install(game, chapter: String, level: Node3D) -> void:
	name = "menders_line"
	level.add_child(self)
	set_physics_process(false)
	_game = weakref(game)
	_cloth = _dye(Color("e3cb98"))
	_cord = _dye(Color("b43936"))
	if game.story_flags.has(WEST):
		_side = -1
	elif game.story_flags.has(EAST):
		_side = 1
	match chapter:
		"ch1_court":
			_cloister(game)
		"ch2_tower":
			_nave(game)
		"ch3_kiln":
			if _side:
				_rim(game)


func _dye(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = .95
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = .16
	return mat


func _offer(game, station: Node3D, hint: String, title: String, body: String, action: Callable) -> void:
	var entry := {
		"node": station, "interact_hint": "[ E ] " + hint, "title": title, "writing": body, "on_read": action
	}
	_offers.append(entry)
	# The original chapter's interactables retain priority.
	game.inscriptions.append(entry)


func _withdraw(game) -> void:
	for entry in _offers:
		game.inscriptions.erase(entry)
	_offers.clear()


func _station(game, p: Vector3, caption: String, yaw := PI) -> Node3D:
	var base := Node3D.new()
	add_child(base)
	base.position = p
	base.rotation.y = yaw
	_stations.append(base)
	var m: Dictionary = game.mats
	L.box(base, "oak", Vector3(0, 1.24, 0), Vector3(1.46, .72, .13), m.timber, false)
	for side in [-1, 1]:
		L.box(base, "strap", Vector3(.68 * side, 1.24, .08), Vector3(.058, .8, .04), m.brass, false)
		L.cylinder(base, "rivet", Vector3(.68 * side, 1.25, .105), .042, .05, m.iron).rotation.x = PI / 2
	var sign := Label3D.new()
	sign.name = "notice"
	sign.position = Vector3(0, 1.26, .084)
	sign.text = caption
	sign.font_size = 32
	sign.pixel_size = .0043
	sign.modulate = WICK
	base.add_child(sign)
	# Three blood-red stitches mark the same salvage guild on all three levels.
	for i in range(-1, 2):
		L.box(base, "stitch", Vector3(.115 * i, .91, .082), Vector3(.056, .23, .035), _cord, false).rotation.z = -.32
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.03, .72)
	lamp.omni_range = 3.4
	lamp.light_color = WICK
	lamp.light_energy = 1.55
	base.add_child(lamp)
	return base


func _sling(game, base: Node3D) -> Node3D:
	var sling := Node3D.new()
	sling.name = "linen_sling"
	base.add_child(sling)
	var m: Dictionary = game.mats
	L.box(sling, "basket", Vector3.ZERO, Vector3(1.5, .48, .75), m.timber, false)
	for i in 3:
		L.box(sling, "wicker", Vector3(0, .19 - i * .19, 0), Vector3(1.55, .045, .8), m.brass, false)
		L.cylinder(sling, "linen", Vector3(.4 * (i - 1), .3, 0), .23, .69, _cloth, false, 12).rotation.x = (
			PI / 2
		)
	for side in [-1, 1]:
		L.box(sling, "binding", Vector3(.48 * side, .14, 0), Vector3(.1, .78, .83), _cord, false)
		L.cylinder(sling, "bridle", Vector3(.25 * side, .8, 0), .032, .96, _cloth).rotation.z = side * .57
	L.cylinder(sling, "knot", Vector3(0, 1.23, 0), .094, .19, _cord)
	return sling


func _cloister(game) -> void:
	var done: bool = game.story_flags.has(RELEASED)
	var base := _station(game, COURT, "FREE" if done else "LINEN ONLY\nNO LIVE WEIGHT")
	var m: Dictionary = game.mats
	# Keep the frame forward of the masonry and the interaction out of the cell.
	for x in [-.54, 2.22]:
		L.box(base, "post", Vector3(x, 2.98, -.13), Vector3(.16, 5.96, .19), m.timber, false)
		L.box(base, "foot", Vector3(x, .12, -.13), Vector3(.31, .24, .34), m.iron, false)
	L.box(base, "beam", Vector3(.8, 6, .34), Vector3(3.1, .19, 1.23), m.timber, false)
	_drum = L.cylinder(base, "pulley", Vector3(1.54, 5.82, .68), .33, .23, m.brass)
	_drum.rotation.x = PI / 2
	_basket = _sling(game, base)
	_basket.position = Vector3(1.32, 4.05 if done else .42, .68)
	_rope = L.cylinder(base, "line", Vector3.ZERO, .03, 1, _cloth)
	_suspend()
	L.box(base, "balance_arm", Vector3(.42, 3.82, -.04), Vector3(.08, 4.33, .16), m.iron, false)
	L.cylinder(base, "tally", Vector3(.42, 1.99, .12), .19, .18, m.brass).rotation.x = PI / 2
	var pin := L.box(base, "seal", Vector3(.42, 1.94, .28), Vector3(.072, .61, .1), _cord, false)
	pin.rotation.z = .6
	pin.visible = not done
	if not done:
		_offer(
			game,
			base,
			"BREAK THE WEIGHT SEAL  •  SOMEONE COUGHED",
			"LINEN ONLY",
			"I built this scale to catch stowaways. A hand came out through the linen. I broke my seal. Follow the three red stitches to the Tower nave.",
			_release
		)


func _suspend() -> void:
	var top := _drum.position.y
	var bottom := _basket.position.y + 1.22
	_rope.position = Vector3(_basket.position.x, (top + bottom) * .5, _basket.position.z)
	_rope.scale.y = maxf(top - bottom, .01)


func _release() -> void:
	var game = _game.get_ref()
	if game.story_flags.has(RELEASED):
		return
	game.story_flags.append(RELEASED)
	_withdraw(game)
	var base := _stations[0]
	base.get_node("seal").hide()
	base.get_node("notice").text = "FREE\nTO THE NAVE"
	game._sound_at("iron_release", COURT + Vector3.UP)
	var lift := create_tween()
	lift.tween_method(_lift_sling, .42, 4.05, 2.35).set_trans(Tween.TRANS_SINE)
	lift.tween_callback(game._sound_at.bind("lever", COURT + Vector3.UP * 4, .78))


func _lift_sling(y: float) -> void:
	_basket.position.y = y
	_drum.get_child(0).rotation.y = y * 3.0
	_suspend()


func _nave(game) -> void:
	var active: bool = game.story_flags.has(RELEASED)
	var m: Dictionary = game.mats
	for side: int in [-1, 1]:
		var p := TOWER
		p.x *= side
		var west := side < 0
		var place := "INFIRMARY" if west else "LOCKHOUSE"
		var caption := place + "\nONE CABLE"
		if not active:
			caption = "SEALED\nSOUTH CLOISTER"
		elif _side:
			caption = place + "\nLINE CAST" if _side == side else "EMPTY"
		var base := _station(game, p, caption)
		L.cylinder(base, "guide", Vector3(0, 3.6, .16), .038, 4, _cloth)
		L.cylinder(base, "sheave", Vector3(0, 2.08, .28), .32, .24, m.brass).rotation.x = PI / 2
		L.cylinder(base, "spool", Vector3(0, 2.08, .49), .235, .26, _cord).rotation.x = PI / 2
		var weight := L.cylinder(base, "weight", Vector3(.31, .65, .19), .12, .42, m.iron)
		weight.position.y = .65 if _side != side else .23
		if _side != 0 and _side != side:
			base.get_node("spool").hide()
		if active and not _side:
			var hint := "WEST  •  LIFT THE SICK" if west else "EAST  •  LIFT THE PRISONERS"
			var answer := (
				"West for the infirmary. I could hear the keys rattling in the other shaft."
				if west
				else "East for the lockhouse. Someone in the other shaft was counting breaths."
			)
			var end := "west" if west else "east"
			_offer(
				game,
				base,
				hint + ("  •  OR PRISONERS EAST" if west else "  •  OR THE SICK WEST"),
				"ONE CABLE LEFT",
				answer + " The menders need a hand at the " + end + " rail of the Foundry Rim.",
				_cast.bind(side)
			)
	L.cylinder(self, "return_line", Vector3(0, 5.5, TOWER.z - .17), .04, 12.7, _cloth).rotation.z = PI / 2


func _cast(side: int) -> void:
	if _side:
		return
	_side = side
	var game = _game.get_ref()
	game.story_flags.append(WEST if side < 0 else EAST)
	_withdraw(game)
	for base in _stations:
		var selected := signf(base.position.x) == side
		base.get_node("notice").text = "LINE CAST" if selected else "EMPTY"
		if selected:
			game._sound_at("gear_grind", base.global_position)
			create_tween().tween_property(base.get_node("weight"), "position:y", .23, .63)
		else:
			base.get_node("spool").hide()


func _rim(game) -> void:
	var pos := RIM
	pos.x *= _side
	var done: bool = game.story_flags.has(HAULED)
	var base := _station(game, pos, "", 0)
	_sign = base.get_node("notice")
	_drum = L.cylinder(base, "capstan", Vector3(0, 1.79, 0), .2, .82, game.mats.brass)
	_drum.rotation.z = PI / 2
	_basket = _sling(game, base)
	_basket.position = Vector3(0, .23, -1.26)
	# Support the moving basket above the far side of the rail.
	for x in [-.95, .95]:
		L.box(base, "davit", Vector3(x, 3.14, -.48), Vector3(.12, 3.96, .15), game.mats.iron, false)
		L.box(base, "arm", Vector3(x, 5.08, -.92), Vector3(.16, .17, 1.13), game.mats.iron, false)
	L.box(base, "receiving_lintel", Vector3(0, 5.09, -1.26), Vector3(2.3, .25, .48), game.mats.timber, false)
	_suspension = L.cylinder(base, "lifting_rope", Vector3(0, 4.9, -1.26), .035, 1, _cloth)
	_grip = L.cylinder(base, "handgrip", Vector3(-.53, .82, .23), .065, .63, game.mats.brass)
	_grip.rotation.z = PI / 2
	_rope = L.cylinder(base, "haul", Vector3.ZERO, .032, 1, _cord)
	for i in range(1, 5):
		L.box(
			base,
			"foot_mark",
			Vector3(0, .031, PULL * i / 4),
			Vector3(.84 if i < 4 else 1.6, .02, .12),
			_cloth,
			false
		)
	if done:
		_land(game, false)
	else:
		_reset_grip(game)


func _reset_grip(game) -> void:
	set_physics_process(false)
	_teeth = 0
	_sign.text = "TAKE HOLD\nWALK BACK"
	_set_haul(0)
	_offer(
		game,
		_stations[0],
		"TAKE THE LINE  •  WALK BACK TO THE LONG STRIPE",
		"THE MENDERS’ LINE",
		"A tug from below. I can pull the sling up by walking back from the rail. If I lose my grip I can take the line again.",
		_take_hold
	)


func _take_hold() -> void:
	var game = _game.get_ref()
	_withdraw(game)
	_sign.text = "WALK BACK\nTO THE STRIPE"
	game._sound_at("lever", _stations[0].global_position)
	set_physics_process(true)


func _set_haul(amount: float) -> void:
	_basket.position.y = .23 + amount * PULL
	_drum.get_child(0).rotation.y = amount * TAU * 2
	_suspension.scale.y = 5.09 - _basket.position.y - 1.23
	_suspension.position.y = 5.09 - _suspension.scale.y * .5
	_grip.position = (
		Vector3(-.53, .82, .23)
		if amount <= 0
		else _stations[0].to_local(_game.get_ref().player.global_position) + Vector3.UP * .97
	)
	var start := _drum.position + Vector3(-.41, 0, 0)
	var span := _grip.position - start
	_rope.position = start + span * .5
	_rope.scale.y = span.length()
	_rope.quaternion = Quaternion(Vector3.UP, span.normalized())


func _physics_process(_delta: float) -> void:
	var game = _game.get_ref()
	if game == null or game.level_root != get_parent():
		set_physics_process(false)
		return
	var pos: Vector3 = _stations[0].to_local(game.player.global_position)
	if absf(pos.x) > 2.25 or absf(pos.y) > 1.6 or pos.z < -.12 or game.hp <= 0:
		_reset_grip(game)
		return
	var amount := clampf(pos.z / PULL, 0, 1)
	_set_haul(amount)
	var teeth := floori(amount * 4)
	if teeth > _teeth:
		game._sound_at("key_turn", _stations[0].global_position, .75 + .15 * teeth)
	_teeth = teeth
	if amount >= 1:
		_land(game, true)


func _land(game, live: bool) -> void:
	set_physics_process(false)
	_set_haul(1)
	_grip.hide()
	_rope.hide()
	_sign.text = "ALL CLEAR"
	var west := _side < 0
	if live:
		game.story_flags.append(HAULED)
		var reply := (
			"Six strips of linen. A pulse sewn into each. On the last, in red thread, “All six breathing. Set out soup.”"
			if west
			else "Six pairs of empty irons, each packed with wool to keep it quiet. I know the teeth on those locks. I cut them."
		)
		game._story_event("menders_answer", "THE RETURN LOAD", reply, reply)
		game._sound_at("iron_release", _stations[0].global_position)
	# The overhead receiver and the empty restraints stay changed on a revisit.
	var hatch := _stations[0]
	for i in 6:
		var p := Vector3((i - 2.5) * .24, 1.84, .24)
		if west:
			L.box(hatch, "linen_strip", p, Vector3(.19, .72, .04), _cloth, false)
			L.box(hatch, "pulse", p, Vector3(.12, .06, .06), _cord, false).rotation.z = .72
		else:
			for x in [-.052, .052]:
				var ring := MeshInstance3D.new()
				var mesh := TorusMesh.new()
				mesh.inner_radius = .039
				mesh.outer_radius = .065
				mesh.rings = 10
				mesh.ring_segments = 6
				ring.mesh = mesh
				ring.material_override = game.mats.iron
				hatch.add_child(ring)
				ring.position = p + Vector3(x, 0, 0)
				ring.rotation.x = PI / 2
	var gift := hatch.global_position + Vector3(0, .59, .92)
	if west:
		game._pickup(gift, "flask", "menders_flask")
	else:
		game._pickup(gift + Vector3.LEFT * .45, "mana", "menders_blue")
		game._pickup(gift + Vector3.RIGHT * .45, "green", "menders_green")
