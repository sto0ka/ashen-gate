extends RefCounted

## The sail is a blind for the cage watch. Only the village opens the gate.
const L = preload("res://scripts/level_builder.gd")
const Cast = preload("res://scripts/cast.gd")
const SKIFF := Vector3(-25, 0, 34)
const LINE := Vector3(-25, 0, 39.6)
const HOOK := Vector3(-27.8, 0, 43.2)
const PIER := Vector3(2.7, 0, 55)
const SAILOR := "THE SAILOR"
const PLAN := "fourth_plan"
const INK := Color("ffdc99")
## Round the bow, east of the barrels and the line, then across the trampled reeds.
const WAY := [SKIFF + Vector3(0, 0, -.9), Vector3(-23, 0, 34.4), Vector3(-23.2, 0, 40.6), HOOK]
const RUN := 3.0


static func build(rt: Dictionary, st: Dictionary) -> void:
	var parent: Node3D = rt.holder
	var m: Dictionary = rt.mats
	var hull := L.box(parent, "skiff_timber", SKIFF + Vector3.UP * .73, Vector3(2.9, .48, 1.16), m.timber)
	for side in [-1, 1]:
		L.box(hull, "gunwale", Vector3(0, -.24, side * .61), Vector3(3.18, .19, .13), m.brass, false)
		L.box(hull, "strake", Vector3(0, .24, side * .33), Vector3(2.8, .1, .78), m.timber, false).rotation.x = side * .36
		L.box(hull, "stem", Vector3(side * 1.5, -.03, 0), Vector3(.3, .6, 1.14), m.timber, false).rotation.z = side * .4
	L.box(hull, "keel", Vector3(0, .41, 0), Vector3(2.8, .13, .11), m.dark, false)
	rt.hand = Node3D.new()
	parent.add_child(rt.hand)
	rt.sailor = Cast.paint(rt.hand, "fishwife", 1.72)
	var hook := Node3D.new()
	rt.hand.add_child(hook)
	rt.hook = hook
	L.cylinder(hook, "ash", Vector3.ZERO, .036, 1.96, m.timber)
	L.cylinder(hook, "ferrule", Vector3.UP * .96, .048, .26, m.brass)
	L.box(hook, "crook", Vector3(.09, 1.08, 0), Vector3(.23, .05, .06), m.iron, false)
	L.box(hook, "bill", Vector3(.19, 1.01, 0), Vector3(.05, .19, .06), m.iron, false).rotation.z = -.28
	rt.sheet = Node3D.new()
	parent.add_child(rt.sheet)
	rt.sheet.position = LINE
	L.cylinder(rt.sheet, "cleat", Vector3.UP * .49, .08, .98, m.timber)
	L.box(rt.sheet, "horn", Vector3.UP * .92, Vector3(.55, .08, .1), m.brass, false)
	for i in 4:
		L.cylinder(rt.sheet, "binding", Vector3.UP * (.63 + .065 * i), .14, .05, m.cloth)
	L.box(rt.sheet, "sheet", Vector3(-2.5, .44, .2), Vector3(5, .04, .04), m.cloth, false).rotation.z = .12
	rt.sail = L.box(rt.sheet, "sail", Vector3(-5, .23, .2), Vector3(3.8, .21, .08), m.cloth, false)
	sync(st, rt)


## Where she is `elapsed` seconds after she sets out.
static func where(elapsed: float) -> Vector3:
	var left := 0.0
	for i in WAY.size() - 1:
		left += WAY[i].distance_to(WAY[i + 1])
	left *= clampf(elapsed / RUN, 0, 1)
	for i in WAY.size() - 1:
		var leg: float = WAY[i].distance_to(WAY[i + 1])
		if left < leg:
			return WAY[i].lerp(WAY[i + 1], left / leg)
		left -= leg
	return HOOK


static func sync(st: Dictionary, rt: Dictionary) -> void:
	var free := bool(st.village_crew) or bool(st.village_done)
	var working: bool = st.fourth in ["haul", "solo"]
	rt.hand.position = PIER if free else where(float(st.fourth_pull) if working else 0.0)
	rt.sailor.visible = free or st.fourth != ""
	rt.hook.position = Vector3(.35, 1, 0)
	rt.hook.rotation = Vector3(0, 0, -.16)
	if working and st.fourth_pull > RUN:
		_draw(rt, float(st.fourth_pull))
	elif not free and st.fourth == "":
		rt.hook.position = Vector3(.32, .13, .16)
		rt.hook.rotation.z = 1.48
	rt.sheet.visible = st.fourth in ["met", "haul", "solo"] and not free
	rt.sail.scale.y = 11 if st.fourth == "haul" else 1
	rt.sail.position.y = 1.23 if st.fourth == "haul" else .23
	for c in rt.crew:
		c.node.visible = not free


static func meet(game) -> void:
	var st: Dictionary = game._state()
	if game.hp <= 0 or st.get("fourth", "") != "" or st.get("village_crew", false) or st.get("village_done", false):
		return
	var rt: Dictionary = game.level_root.get_meta("isle_village", {})
	if not rt.has("hand") or game.player.position.distance_to(SKIFF) > 3.5:
		return
	st.fourth = "met"
	sync(st, rt)
	var job := "Haul the line by the barrels in a gale. The sail will hide me from the watch. Or leave it to me."
	if "village_guard_d" in st.get("dead", []):
		job = "You've cleared the watchman. Haul the line by the barrels in a gale to cover me. Or leave it to me."
	game.narrative.play_sequence([
		{"speaker": SAILOR, "line": "I got out yesterday. Came back with a hook. My lot can lift the gate if I draw the bolt.", "duration": 5.2, "color": INK},
		{"speaker": SAILOR, "line": job, "duration": 6, "color": INK},
	], PLAN)


static func interact(game, st: Dictionary, rt: Dictionary, p: Vector3, use: bool, windy: bool) -> String:
	if game.hp <= 0:
		return ""
	if st.village_crew or st.village_done:
		if st.fourth in ["", "first"] and not st.fourth_pier and p.distance_to(PIER) < 1.95:
			if use:
				st.fourth = "first"
				st.fourth_pier = true
				game.narrative.say(SAILOR, "I got out yesterday. Walked all night for this hook. You might have left me the bolt.", 5, INK)
			return "[ E ] ASK ABOUT THE BOAT HOOK"
		return ""
	if p.distance_to(SKIFF) < 2.25:
		if st.fourth == "":
			if use:
				meet(game)
			return "[ E ] LOOK UNDER THE SKIFF"
		if st.fourth == "met" and not game.narrative.is_busy():
			if use:
				st.fourth = "solo"
				sync(st, rt)
				game.narrative.say(SAILOR, "Good. I can get there when the reeds go over.", 3, INK)
			return "[ E ] LEAVE THE RESCUE TO HER"
	if st.fourth == "met" and p.distance_to(LINE) < 2:
		if not windy:
			return "SAIL LINE  •  WAIT FOR THE GALE"
		if use:
			game.narrative.cancel_group(PLAN)
			st.fourth = "haul"
			sync(st, rt)
			game._message("THE SAIL BILLOWS OUT  •  HER HOOK CATCHES", 1.8)
		return "[ E ] HAUL THE SAIL UP"
	return ""


static func _draw(rt: Dictionary, elapsed: float) -> void:
	var pull := .39 * smoothstep(.4, 1.65, elapsed - RUN)
	rt.bolt.position.x = 1.2 + pull
	rt.hook.position = Vector3(-.63 + pull, .94, .23)
	rt.hook.rotation = Vector3(0, .38, 1.65)


static func ready(game, st: Dictionary, rt: Dictionary, windy: bool, dt: float) -> bool:
	if game.hp <= 0 or st.village_crew or st.village_done or not st.fourth in ["haul", "solo"]:
		return false
	# She sets out in a gale and doesn't stop halfway if it drops.
	if st.fourth == "solo" and st.fourth_pull <= 0 and not windy:
		return false
	st.fourth_pull = float(st.fourth_pull) + dt
	rt.hand.position = where(st.fourth_pull)
	if st.fourth_pull > RUN and not game.settings.get("reduced_motion", false):
		_draw(rt, st.fourth_pull)
	if st.fourth_pull < RUN + 1.8:
		return false
	st.fourth = "help" if st.fourth == "haul" else "alone"
	return true
