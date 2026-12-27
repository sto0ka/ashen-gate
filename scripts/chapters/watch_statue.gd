extends RefCounted

## The runners on the north eaves. The clock drives both the light on the
## paving and their warning. Only people who played know their signals.
const Ward = preload("res://scripts/chapters/watch_ward.gd")
const Memory = preload("res://scripts/depth/remembrance.gd")
const Cast = preload("res://scripts/cast.gd")
const L = preload("res://scripts/level_builder.gd")
const AI = preload("res://scripts/enemy_ai.gd")

const META := &"watch_statue"
const ROOFS := [Vector3(-24.5, 5.22, -3.3), Vector3(-33.5, 5.22, -3.3), Vector3(-42.5, 5.22, -3.3)]
const EAST := -12.8
const WEST := -53.2
const SPEED := (EAST - WEST) / 12.0
const HALF_WIDTH := .7
const WORDS := {"warm": "Warm!", "cold": "Cold!", "statue": "Statue.", "home": "Jory! Tam! Home!"}


static func default_state() -> Dictionary:
	return {"roof_call": "", "roof_home": false}


static func build(game, root: Node3D, st: Dictionary) -> void:
	if Memory.fact(game, "relay_game") != "played" or Memory.left_below(game) == "runners" or Memory.fact(game, "line").is_empty():
		return
	st.merge(default_state())
	var ward := Ward.runtime(game)
	var rt := {"lamps": [], "last": Vector3.INF, "covered": false}
	root.set_meta(META, rt)
	for i in ROOFS.size():
		var child := Node3D.new()
		child.position = ROOFS[i]
		root.add_child(child)
		Cast.paint(child, ["bess", "jory", "tam"][i], [1.0, 1.35, 1.5][i])
		var lamp := Node3D.new()
		child.add_child(lamp)
		lamp.position = Vector3(-.9, .08, .43)
		var m: Dictionary = ward.mats
		L.box(lamp, "rail", Vector3(0, -.16, -.3), Vector3(.09, .09, .82), m.iron, false)
		L.cone(lamp, "hood", Vector3.UP * .37, .32, .08, .22, m.brass, 8)
		L.cylinder(lamp, "base", Vector3.DOWN * .29, .26, .08, m.brass)
		L.cylinder(lamp, "shutter", Vector3.ZERO, .21, .53, m.soot)
		var panes := []
		for side in [-1, 1]:
			panes.append(L.cylinder(lamp, "glass", Vector3.UP * side * .13, .224, .22, m.gas))
		var sign := Label3D.new()
		sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign.position = Vector3(0, -.68, .11)
		sign.font_size = 38
		sign.pixel_size = .0065
		sign.outline_size = 10
		sign.modulate = Ward.AMBER
		lamp.add_child(sign)
		rt.lamps.append({"child": child, "panes": panes, "sign": sign})
	# A narrow strip on the paving shows exactly where the globe is looking.
	# Its two edges remain visible in low effects mode, and when shuttered.
	rt.band = Node3D.new()
	root.add_child(rt.band)
	var low: bool = game.settings.get("reduced_effects", false) or game.settings.get("reduced_motion", false)
	for side in [-1, 1]:
		L.box(rt.band, "edge", Vector3(side * HALF_WIDTH, .033, .45), Vector3(.042, .012, 7.5), ward.mats.watch, false)
	rt.pool = L.box(rt.band, "globe_light", Vector3(0, .025, .45), Vector3(2 * HALF_WIDTH, .01, 7.5),
		Ward._mat(Ward.EYE, .65, .14 if low else .32), false)
	_draw(st, rt, ward)
	_signal(rt, st.roof_call)


static func _draw(st: Dictionary, rt: Dictionary, ward: Dictionary) -> void:
	var phase := float(st.watch_phase)
	rt.band.position.x = lerpf(EAST, WEST, 1 - absf(phase * 2 - 1))
	rt.band.visible = not (Ward._account_filed(st) or st.ward_roof or st.ward_globe or st.get("verdict_choice") == "seal")
	var beam: SpotLight3D = ward.sweep
	if rt.band.visible:
		# The original light points horizontally out of the ward. Aim it
		# down the street at the same moving patch that the children see.
		beam.look_at(rt.band.position + Vector3.BACK * .45)
		beam.spot_angle = 9.0
	else:
		beam.light_energy = 0.0


static func _signal(rt: Dictionary, call: String) -> void:
	for lamp: Dictionary in rt.lamps:
		lamp.child.visible = call != "gone"
		lamp.sign.text = WORDS.get(call, "")
		lamp.panes[0].visible = call in ["cold", "warm"]
		lamp.panes[1].visible = call == "cold"


static func _nearby(game, p: Vector3) -> Array:
	var nearby := []
	var guards: Array = game.get_tree().get_nodes_in_group(&"lane_patrol")
	for e: Variant in game.enemies:
		if is_instance_valid(e) and str(e.get_meta("id", "")).begins_with("ward_watch_patrol_") and not guards.has(e):
			guards.append(e)
	for e: Node in guards:
		if not e is Node3D or e.is_queued_for_deletion() or not e.is_visible_in_tree():
			continue
		if e.get_meta("dormant", false) or int(e.get_meta("hp", 1)) <= 0:
			continue
		var offset: Vector3 = e.global_position - p
		if absf(offset.y) > 2.4:
			continue
		var approaching := e is CharacterBody3D and offset.dot(e.velocity) < 0
		if offset.length() <= (11 if approaching else 8):
			nearby.append(e)
	return nearby


static func _warning(st: Dictionary, rt: Dictionary, ward: Dictionary, p: Vector3, guards: Array) -> String:
	var warm := not guards.is_empty()
	if rt.band.visible:
		var dx: float = rt.band.position.x - p.x
		var ahead := dx if float(st.watch_phase) < .5 else -dx
		if absf(dx) <= HALF_WIDTH or (ahead > 0 and ahead <= HALF_WIDTH + SPEED * 1.25):
			return "statue"
		if absf(dx) < 4 or (ahead > 0 and ahead < SPEED * 3):
			warm = true
	if ward.mode == "key" and not st.ward_roof:
		# These eyes still see the neighbours, even when they pass over Caelen.
		for lamp: Dictionary in ward.lamps:
			if lamp.light.light_energy > 0 and not Ward._snuffed(st, lamp.idx):
				if Vector2(p.x - lamp.x, p.z - lamp.z).length() <= lamp.light.omni_range:
					warm = true
	if warm:
		return "warm"
	if Ward._account_filed(st) and (ward.mode == "blind" or Ward._route_ready(st)):
		return "gone" if st.roof_home else "home"
	return "cold"


static func _cover(guards: Array) -> void:
	# The patrols use stock combat. Drop the current strike as well as
	# delaying their next one, without despawning them or making Caelen
	# invulnerable to anything else in the City.
	for e: Node3D in guards:
		if e is CharacterBody3D:
			AI._cancel_windup(e)
			e.set_meta("rush_timer", 0.0)
			e.set_meta("attack", maxf(.75, float(e.get_meta("attack", 0))))
			if e.has_meta("warning"):
				e.get_meta("warning").visible = false


static func step(game, st: Dictionary, _delta: float) -> void:
	if not game.level_root.has_meta(META) or Ward._ui_paused(game):
		return
	var rt: Dictionary = game.level_root.get_meta(META)
	var ward := Ward.runtime(game)
	_draw(st, rt, ward)
	var p: Vector3 = game.player.global_position
	var call := ""
	rt.covered = false
	if Ward._inside(p) and p.y < 1.6 and p.z >= -3.3 and p.z <= 4.2:
		var guards := _nearby(game, p)
		call = _warning(st, rt, ward, p, guards)
		if call == "statue":
			var still: bool = game.player.velocity.length() < .5 and (rt.last == Vector3.INF or p.distance_to(rt.last) < .025)
			if still:
				rt.covered = true
				_cover(guards)
				ward.sweep.light_energy = 0.0
	rt.last = p
	rt.pool.visible = not rt.covered
	if call == "gone" and st.roof_call == "home" and game.narrative.is_group_live("watch_statue"):
		return
	if call == st.roof_call:
		return
	st.roof_call = call
	game.narrative.cancel_group("watch_statue")
	_signal(rt, call)
	if not WORDS.has(call):
		return
	if call == "home":
		st.roof_home = true
	var i := 2 if call == "cold" else (1 if call == "warm" else 0)
	game.narrative.submit_line({"group_id": "watch_statue", "world_origin": ROOFS[i] + Vector3.UP,
		"speaker": ["BESS", "JORY", "TAM"][i] + ("  •  whisper" if call == "statue" else "  •  roof"),
		"line": WORDS[call], "duration": 2 if call == "home" else 1.2, "color": Ward.AMBER,
		"italic": call == "statue", "cue": "vo_chime_echo" if call == "statue" else "cue_ilse",
		"priority": NarrativeSystem.Priority.URGENT, "interrupt": NarrativeSystem.Interrupt.RESUME_LOWER})
