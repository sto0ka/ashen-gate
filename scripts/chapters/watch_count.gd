extends RefCounted

## The stove billets, along the south wall behind the Last Round. This is the
## Assessor's cart detail, separate from the Ward's recallable foot patrols.
const Footfalls = preload("res://scripts/chapters/footfalls.gd")
const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")
const Count = preload("res://scripts/chapters/glass_count.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
const Ring = preload("res://scripts/chapters/cathedral_crossing.gd")
const META := &"watch_count"
const FIRST := Vector3(-10.55, 0, 37.65)
const SPACING := 1.49
const FIRST_LOOK := 16.
const SEARCH := 8.
const RIDE := 9.
const PROMPTS := ["[ E ] WIPE THE CHALK", "[ E ] MOVE THE HOUSEHOLD UP TO THE LOFT", "[ E ] CHALK THE WHOLE COUNT HERE"]
const OPTIONS := "‹  Wipe     /     Loft     /     Chalk all six alike  ›"


static func default_state() -> Dictionary:
	return {"winter_seen": false, "winter_out": Count.EMPTY, "winter_copies": 0,
		"winter_time": 0., "winter_ride": 0.}


static func door(i: int) -> Vector3:
	return FIRST + Vector3.RIGHT * (i * SPACING)


static func _inside(p: Vector3) -> bool:
	return absf(p.y) < 1.2 and p.x < -2.38 and p.x > -11.7 and p.z > 33.75 and p.z < 37.7


static func _target(rt: Dictionary, st: Dictionary) -> int:
	for i in 6:
		if rt.row[i] not in ["-", "0"] and st.winter_out[i] == "-":
			return i
	return -1


static func _short(rt: Dictionary, i: int) -> bool:
	return rt.row[i] not in ["-", "0"] and int(rt.row[i]) < Count.HEADS[i]


static func _chalk(parent: Node3D, pos: Vector3, n: int, height: float) -> Sprite3D:
	var mark := Sprite3D.new()
	mark.texture = Count.figure(n)
	mark.pixel_size = height / mark.texture.get_height()
	mark.position = pos
	mark.modulate = Color("fff9d9")
	mark.double_sided = false
	parent.add_child(mark)
	return mark


static func build(game, root: Node3D, st: Dictionary) -> void:
	if Memory.fact(game, "winter").is_empty():
		return
	var row := Count.heads(game.level_states.ch9_glass)
	if row == Count.EMPTY:
		return
	st.merge(default_state())
	var m: Dictionary = game.mats
	var rt := {"row": row, "homes": [], "guards": [], "wheels": [], "cue": Label.new()}
	root.set_meta(META, rt)
	var wall := Node3D.new()
	root.add_child(wall)
	wall.position = FIRST
	wall.rotation.y = PI
	Count.sign_at(wall, Vector3(-3.72, 4.39, .12), "LAMP SQUARE   /   WINTER BILLETS", .32)
	# Visible from the lift landing, but stepping towards the tavern is safe.
	var finger := Count.sign_at(root, Vector3(-4.25, 2.57, 30.8), "‹  STOVE BILLETS", .14)
	finger.rotation.y = 2.3
	for i in 6:
		var p := Vector3(-SPACING*i, 0, 0)
		var d := Count.doorway(wall, m, p, i)
		if row[i] not in ["0", "-"]:
			d.chalk = _chalk(d.frame, Vector3(0, .1, .16), int(row[i]), .95)
		d.copy = Node3D.new()
		d.frame.add_child(d.copy)
		for j in 6:
			if row[j] not in ["0", "-"]:
				_chalk(d.copy, Vector3(-.29 + (j%3)*.29, .36 - floorf(j/3.)*.48, .18), int(row[j]), .37)
		d.note = Count.sign_at(d.frame, Vector3(0, -.58, .18), "", .092)
		L.box(wall, "loft", p + Vector3(0, 3.26, .07), Vector3(1.25, 1.23, .13), m.timber, false)
		L.box(wall, "shutter", p + Vector3(0, 3.26, .16), Vector3(1.02, 1.04, .07), m.dark, false)
		d.loft = Cast.paint(wall, Count.PEOPLE[i], 1.49)
		d.loft.position = p + Vector3(0, 2.22, .32)
		L.box(wall, "loft_sill", p + Vector3(0, 2.67, .5), Vector3(1.39, .36, .13), m.timber, false)
		d.child = null
		if _short(rt, i):
			d.child = Cast.paint(wall, "traveller_child", 1.17)
			d.child.position = p + Vector3(.33, .02, .49)
		rt.homes.append(d)
		if i % 2 == 0:
			game._light(door(i) + Vector3(.6, 3.5, -1.6), Color("ffc077"), 2., 5.)
	if _target(rt, st) >= 0 or st.winter_out.contains("t"):
		_party(game, root, rt)
	var cue: Label = rt.cue
	root.add_child(cue)
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cue.add_theme_font_size_override("font_size", 19)
	cue.add_theme_color_override("font_color", Color("ffe8b8"))
	cue.add_theme_constant_override("outline_size", 7)
	cue.hide()
	_sync(game, st, rt)


static func _party(game, root: Node3D, rt: Dictionary) -> void:
	var m: Dictionary = game.mats
	for who in ["watch_patrol", "watch_guard"]:
		var guard := Node3D.new()
		root.add_child(guard)
		guard.add_to_group("lane_patrol")
		Cast.paint(guard, who, 1.92)
		rt.guards.append(guard)
	var hand := Vector3(.46, 1.24, -.21)
	L.box(rt.guards[0], "stove_list", hand, Vector3(.38, .54, .035), game._material(Color("f2dab1")), false)
	var sheet := Count.sign_at(rt.guards[0], hand + Vector3(0, .16, -.025), "STOVES", .068)
	sheet.rotation.y = PI
	sheet.modulate = Color("2b1d18")
	sheet.outline_size = 0
	for i in 6:
		if rt.row[i] not in ["0", "-"]:
			var mark := _chalk(rt.guards[0], hand + Vector3(.105 - .105*(i%3), .03 - floorf(i/3.)*.15, -.026), int(rt.row[i]), .12)
			mark.rotation.y = PI
			mark.modulate = Color("201310")
	rt.lamp = game._light(Vector3.ZERO, Color("ff763e"), 2., 3.2)
	rt.pointer = Count.sign_at(root, Vector3.ZERO, "▼", .36)
	rt.pointer.rotation.y = PI
	rt.cart = Node3D.new()
	root.add_child(rt.cart)
	var cart: Node3D = rt.cart
	L.box(cart, "cart_bed", Vector3(0, .66, 0), Vector3(2.54, .16, 1.14), m.timber, false)
	for side in [-1., 1.]:
		L.box(cart, "sideboard", Vector3(0, 1., side*.55), Vector3(2.54, .53, .07), m.timber, false)
		L.box(cart, "shaft", Vector3(1.65, .65, side*.42), Vector3(1.15, .09, .08), m.timber, false)
		for x in [-.85, .85]:
			var hub := Vector3(x, .44, side*.64)
			var wheel: Node3D = Ring._ring(cart, hub, .405, m.iron, .045)
			wheel.rotation.x = PI/2
			for j in 4:
				L.box(wheel, "spoke", Vector3.ZERO, Vector3(.76, .055, .055), m.brass, false).rotation.y = j * PI/4
			rt.wheels.append(wheel)
	for i in 6:
		var rider := Cast.paint(cart, Count.PEOPLE[i], 1.46)
		rider.position = Vector3((i%3 - 1)*.79 + (-.12 if i < 3 else .12), .73, -.22 if i < 3 else .22)
		rt.homes[i].rider = rider


static func _sync(game, st: Dictionary, rt: Dictionary) -> void:
	var sealed: bool = st.get("verdict_choice", "") == "seal"
	for i in 6:
		var d: Dictionary = rt.homes[i]
		var outcome: String = st.winter_out[i]
		d.copy.visible = bool(int(st.winter_copies) & (1 << i))
		if d.has("chalk"):
			d.chalk.visible = not d.copy.visible and outcome != "w"
		d.loft.visible = outcome == "m"
		if d.child:
			d.child.visible = outcome == "t"
		if d.has("rider"):
			# The seal ends martial law. Nobody is left sitting on the cart.
			d.rider.visible = outcome == "t" and not sealed
		d.note.text = {"w": "WIPED", "t": "CART", "m": "LOFT", "c": "PASSED"}.get(outcome, "")
	if rt.has("cart"):
		var active := not sealed and _target(rt, st) >= 0
		rt.cart.visible = active or st.winter_out.contains("t")
		rt.lamp.visible = active
		rt.pointer.visible = active
		for guard: Node3D in rt.guards:
			guard.visible = active
		_position(game, rt, st)


static func _position(game, rt: Dictionary, st: Dictionary) -> void:
	var i := _target(rt, st)
	var reduced := bool(game.settings.get("reduced_motion", false))
	if i >= 0:
		var t := clampf(float(st.winter_time) / _limit(st), 0., 1.)
		var post := door(i)
		rt.pointer.position = post + Vector3(0, 2.84, -.67)
		rt.lamp.position = post + Vector3(0, 1.9, -1.1)
		var start := Vector3(-8.1, 0, 34.36)
		for j in range(i - 1, -1, -1):
			if st.winter_out[j] == "t":
				start = door(j) + Vector3(0, 0, -1.46)
				break
		var stop := post + Vector3(0, 0, -1.46)
		rt.guards[0].position = start.lerp(stop, (0. if t < .65 else 1.) if reduced else t)
		rt.guards[1].position = rt.guards[0].position + Vector3(.7, 0, -.95)
	# The cart collects passengers in the lane. At the end it rounds the
	# lamp standard and comes to rest on the near side of the cordon.
	var ride := float(st.winter_ride) / RIDE
	if reduced and ride > 0.:
		ride = 1.
	var bend := Vector3(-2.48, 0, 33.05)
	var cart: Node3D = rt.cart
	cart.position = Vector3(-8., 0, 33.05).lerp(bend, minf(1., ride*4.))
	cart.rotation.y = clampf((ride-.25)*8., 0., 1.) * PI/2
	cart.position.z -= maxf(0., (ride-.375)/.625) * 13.
	for wheel: Node3D in rt.wheels:
		wheel.rotation.y = ride * 45.


static func _guard_steps(game, rt: Dictionary, dt: float) -> void:
	var guards: Array = rt.get("guards", [])
	for j in guards.size():
		var guard: Node3D = guards[j]
		if is_instance_valid(guard):
			Footfalls.walk(game, rt, "guard_%d" % j, guard.global_position, dt if guard.visible else 0.0)


static func _limit(st: Dictionary) -> float:
	return SEARCH if st.winter_out.contains("t") else FIRST_LOOK


static func _enter(game, st: Dictionary, rt: Dictionary) -> void:
	st.winter_seen = true
	var text := "The City used the stove sheet to find beds for the people from Lamp Square."
	if _target(rt, st) >= 0:
		text += " A soldier had the sheet in his hand. On the doors, in chalk, the little hook my pen makes when I lift it."
		var orders := [{"speaker": "CART GUARD", "line": "Lamp Square billets. Match the chalk to the stove sheet. Those doors go on the cart.", "duration": 5.}]
		# Every patrol obeys the command seal. This detail doesn't belong to one.
		if st.get("arsenal_done", false):
			orders.append({"speaker": "CART GUARD", "line": "That seal turns out the Watch. The cart's on the Assessor's own paper.", "duration": 4.2})
		game.narrative.play_sequence(orders, "winter_cart")
	else:
		text += " The plate from each house was there. No chalk on any of the doors."
	game._story_event("winter_billets", "THE STOVE BILLETS", text)


static func step(game, st: Dictionary, delta: float) -> void:
	if not game.level_root.has_meta(META):
		return
	var rt: Dictionary = game.level_root.get_meta(META)
	var p: Vector3 = game.player.position
	var dt := clampf(delta, 0., .1)
	var cue: Label = rt.cue
	cue.hide()
	if game.hp <= 0 or game.story_director.is_transitioning() or game.pause_menu.visible or game.journal_panel.visible or game.map_overlay.visible:
		return
	if st.get("verdict_choice", "") == "seal":
		if rt.has("cart") and not rt.get("sealed", false):
			rt.sealed = true
			_sync(game, st, rt)
		return
	var i := _target(rt, st)
	if i < 0 and st.winter_out.contains("t") and st.winter_ride < RIDE:
		var was_ride := float(st.winter_ride)
		st.winter_ride = minf(RIDE, float(st.winter_ride) + dt)
		_position(game, rt, st)
		_guard_steps(game, rt, dt)
		if rt.has("cart"):
			if was_ride <= 0.0:
				game._sound_at("timber_groan", rt.cart.global_position, 0.85)
			if was_ride < RIDE and float(st.winter_ride) >= RIDE:
				game._sound_at("iron_release", rt.cart.global_position, 0.7)
	if not _inside(p):
		if st.winter_seen and game.narrative.is_group_live("winter_cart"):
			game.narrative.cancel_group("winter_cart")
		return
	if not st.winter_seen:
		if dt <= 0. or game.narrative.is_busy() or game.narrative.chapter_timer > 0.:
			return
		if i >= 0 and not game.camera.is_position_in_frustum(rt.guards[0].position + Vector3.UP*1.4):
			return
		_enter(game, st, rt)
	if i < 0:
		return
	cue.position = Vector2(0, 77)
	cue.size.x = game.get_viewport().get_visible_rect().size.x
	cue.show()
	cue.text = "STOVE CART   •   %s   •   %ds\n%s" % [Count.HOMES[i], ceili(_limit(st) - float(st.winter_time)), OPTIONS]
	if game.narrative.is_group_live("winter_cart"):
		return
	st.winter_time = float(st.winter_time) + dt
	_position(game, rt, st)
	_guard_steps(game, rt, dt)
	if st.winter_time >= _limit(st):
		_settle(game, rt, st, i, "t")


static func _settle(game, rt: Dictionary, st: Dictionary, i: int, result: String) -> void:
	var out: String = st.winter_out
	out[i] = result
	st.winter_out = out
	if result == "t":
		st.winter_time = 0.
		var line: String = Count.HOMES[i] + "   •   TAKEN BY CART"
		if _short(rt, i):
			line += "   •   ONE CHILD LEFT IN THE CUPBOARD"
		game._message(line, 4.)
	_sync(game, st, rt)
	if _target(rt, st) < 0:
		rt.cue.hide()
		game.narrative.cancel_group("winter_cart")
		var taken := PackedStringArray()
		var short := false
		for j in 6:
			if st.winter_out[j] == "t":
				taken.append(Count.HOMES[j].capitalize())
				short = short or _short(rt, j)
		var text := "The cart went empty."
		if not taken.is_empty():
			text = "I watched them put the people from " + ", ".join(taken) + " on the cart."
			if short:
				text += " They took exactly the number I gave them. A cupboard door opened after they left."
		elif result == "c":
			text += " Six copies of the same figures. The soldier kept turning the sheet over."
		game._story_event("winter_cart", "THE CART", text)


static func interact(game, use := false) -> String:
	if not game.level_root.has_meta(META):
		return ""
	var rt: Dictionary = game.level_root.get_meta(META)
	var p: Vector3 = game.player.position
	var st: Dictionary = game._state()
	if not _inside(p) or st.get("verdict_choice", "") == "seal":
		return ""
	var i := roundi((p.x - FIRST.x)/SPACING)
	if not st.winter_seen:
		return "WINTER BILLETS   •   LOOK FOR THE CART GUARD" if _target(rt, st) >= 0 else ""
	if i < 0 or i >= 6 or p.z < 35.46:
		return ""
	var out: String = st.winter_out[i]
	if out == "t":
		return "CUPBOARD OPEN   •   ONE CHILD LEFT BEHIND" if _short(rt, i) else "TAKEN ON THE STOVE CART"
	if _target(rt, st) < 0:
		return ""
	# Facing south, the player's right is west. The last option works on
	# unlisted doors too. Only a full set of copies defeats the search.
	var x := door(i).x - p.x
	var action := 0 if x < -.24 else (2 if x > .24 else 1)
	var listed: bool = rt.row[i] not in ["-", "0"] and out == "-"
	if not listed:
		# A press too many at the same spot must not write on what was just wiped.
		if out in ["w", "m"] and action != 2:
			return "CHALK WIPED" if out == "w" else "THE ROOM IS EMPTY"
		action = 2
	if action == 2:
		var mask := int(st.winter_copies)
		if mask & (1 << i):
			return "ALREADY CHALKED"
		if use:
			st.winter_copies = mask | (1 << i)
			if st.winter_copies == 63:
				while _target(rt, st) >= 0:
					_settle(game, rt, st, _target(rt, st), "c")
				game._message("SIX IDENTICAL DOORS   •   THE GUARD FOLDS THE SHEET", 4.)
			else:
				_sync(game, st, rt)
		return PROMPTS[2] + "   •   %d/6" % String.num_uint64(mask, 2).count("1")
	if use:
		st.winter_copies = int(st.winter_copies) & ~(1 << i)
		_settle(game, rt, st, i, "w" if action == 0 else "m")
		game._message("CHALK WIPED" if action == 0 else "UP UNDER THE SLATES   •   THE ROOM IS EMPTY", 2.)
	if _short(rt, i):
		return PROMPTS[action] + "   •   ONE IN THE CUPBOARD"
	return PROMPTS[action]
