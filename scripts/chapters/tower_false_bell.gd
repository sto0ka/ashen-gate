extends RefCounted

## Optional Choir Loft investigation. Two Watch bells run off the same count.
## An honest one takes its chain first and tolls after, as the Lull does in the
## Court. The other tolls before its chain drops. One wedge can quiet either.
##
## While both ring they pull a listening hunter two ways and it ignores them.
## Wedge one and the other becomes a lure: the corner bell draws the hunter clear
## of the belfry stair, the stair bell brings it to the foot. Always reversible.
##
## Durable state: st.tower_wedge ("", "corner" or "stair") and the TAG story flag.
const L = preload("res://scripts/level_builder.gd")

const TAG := "tower_false_bell"
const KEY := "tower_wedge"
const TRUE_BELL := "corner"
const FALSE_BELL := "stair"
const BELLS := {
	"corner": {"pos": Vector3(-13.2, 6, -12.6), "yaw": 1.9, "chain": 1.6, "strike": 2.2},
	"stair": {"pos": Vector3(-4.9, 6, -21.9), "yaw": 0.0, "chain": 3.8, "strike": 3.25},
}
const NOTICE := Vector3(-10.4, 6, -15.4)
const PERIOD := 4.4
const REACH := 2.0
const CONTACT := 0.6
const DROP := 0.18
const LURE_RADIUS := 17.5
const LURE_STRENGTH := 2.0
const LOFT := AABB(Vector3(-16, 5.2, -28.2), Vector3(32, 4.6, 18.6))
const AMBER := Color("ffc385")

const NOTICE_TEXT := "CHAIN, THEN BELL. A bell that speaks before its chain is not keeping our count. The eyeless ones go to whichever bell is left ringing. We have one wedge. Be sure before you use it."
const TITLE := "EARLY AGAIN"
const STORY := "A tag was tied behind the clapper, in Torin’s hand. WARE — EARLY AGAIN. Nine marks. Under the last one, in smaller writing: “There’s always someone still on the stair, Tor.” Ware rang before the chain so the slow ones could be gone when the Watch looked round. Torin counted every time and left the tag here, where no captain would read it. "
const ENDINGS := {
	"passed": "I have Ware’s lamp. I had been carrying it as if it were mine.",
	"braced": "At the Gatehouse he shouted that the cradle was holding. He sounded surprised that anyone had waited for him.",
	"unseen": "If I ever met Ware, nobody told me his name. I know how he kept time.",
}


static func build(game, root: Node3D, st: Dictionary) -> void:
	var room := {"clock": 0.0, "bells": {}}
	for id: String in BELLS:
		room.bells[id] = _bell(game, root, id)
	root.set_meta("tower_false_bell", room)
	game._inscription(NOTICE, "THE WATCH’S COUNT", NOTICE_TEXT, root)
	_sync(room, st)
	_pose(room, st)


static func wedge(st: Dictionary) -> String:
	var held: Variant = st.get(KEY, "")
	return held if held is String and BELLS.has(held) else ""


static func _bell(game, root: Node3D, id: String) -> Dictionary:
	var m: Dictionary = game.mats
	var spec: Dictionary = BELLS[id]
	var frame := Node3D.new()
	frame.name = "watch_bell_" + id
	frame.position = spec.pos
	frame.rotation.y = spec.yaw
	root.add_child(frame)
	for x: float in [-0.8, 0.8]:
		L.cylinder(frame, "bell_post", Vector3(x, 1.4, 0), 0.075, 2.8, m.timber, true, 8)
		L.box(frame, "bell_foot", Vector3(x, 0.06, 0), Vector3(0.2, 0.12, 0.8), m.iron, false)
	L.box(frame, "bell_beam", Vector3(0.2, 2.8, 0), Vector3(2.4, 0.16, 0.18), m.timber, false)
	L.cylinder(frame, "bell_hanger", Vector3(0, 2.52, 0), 0.05, 0.5, m.iron, false, 8)
	L.cone(frame, "bell_bronze", Vector3(0, 1.98, 0), 0.42, 0.19, 0.72, m.brass, 18)
	L.cylinder(frame, "bell_lip", Vector3(0, 1.63, 0), 0.45, 0.08, m.copper, false, 18)
	var clapper := Node3D.new()
	clapper.name = "clapper"
	clapper.position = Vector3(0, 2.2, 0)
	frame.add_child(clapper)
	L.cylinder(clapper, "clapper_rod", Vector3(0, -0.45, 0), 0.03, 0.9, m.iron, false, 8)
	L.cylinder(clapper, "clapper_ball", Vector3(0, -0.92, 0), 0.12, 0.2, m.copper, false, 12)
	# The count weight drops onto its block where everyone can see it.
	L.box(frame, "count_block", Vector3(1.22, 0.22, 0), Vector3(0.4, 0.44, 0.4), m.dark, false)
	L.cylinder(frame, "count_chain", Vector3(1.22, 1.75, 0), 0.025, 2.05, m.iron, false, 6)
	var weight := L.box(frame, "count_weight", Vector3(1.22, 0.62, 0), Vector3(0.32, 0.36, 0.32), m.brass, false)
	var plug := L.box(frame, "clapper_wedge", Vector3(0.24, 1.42, 0), Vector3(0.44, 0.3, 0.22), m.timber, false)
	plug.rotation.z = -0.16
	var light: OmniLight3D = game._light(spec.pos + Vector3(0, 3.4, 0) + Vector3(0, 0, 0.9).rotated(Vector3.UP, spec.yaw), AMBER, 1.5, 4.5)
	light.name = "watch_bell_light"
	var rig := {"frame": frame, "clapper": clapper, "weight": weight, "wedge": plug}
	if id == FALSE_BELL:
		var tag := L.box(frame, "ware_tag", Vector3(-0.36, 1.12, 0.12), Vector3(0.5, 0.34, 0.03), m.timber, false)
		L.cylinder(tag, "tag_cord", Vector3(0, .32, 0), .012, .32, m.timber, false, 6)
		var ink := Label3D.new()
		ink.text = "WARE\nEARLY AGAIN\n|||| |||| |"
		ink.position.z = 0.02
		ink.font_size = 36
		ink.pixel_size = 0.0019
		ink.modulate = Color("f0dfc2")
		ink.outline_size = 4
		tag.add_child(ink)
		rig.tag = tag
	return rig


static func _sync(room: Dictionary, st: Dictionary) -> void:
	var held := wedge(st)
	for id: String in room.bells:
		room.bells[id].wedge.visible = held == id
	# The tag was tied behind the clapper. It only swings clear once that is still.
	room.bells[FALSE_BELL].tag.visible = held == FALSE_BELL


static func _pose(room: Dictionary, st: Dictionary) -> void:
	var held := wedge(st)
	for id: String in room.bells:
		var rig: Dictionary = room.bells[id]
		var spec: Dictionary = BELLS[id]
		rig.clapper.rotation.z = 0.0 if held == id else clapper_angle(room.clock - spec.strike)
		rig.weight.position.y = 0.62 + weight_lift(room.clock - spec.chain)


## Seconds since the strike. The ball meets the lip at exactly zero.
static func clapper_angle(since: float) -> float:
	var t := fposmod(since, PERIOD)
	if t > PERIOD - 0.25:
		return lerpf(-CONTACT, CONTACT, (t - PERIOD + 0.25) / 0.25)
	if t > PERIOD - 0.85:
		return -CONTACT * smoothstep(PERIOD - 0.85, PERIOD - 0.25, t)
	return CONTACT * exp(-2.4 * t) * cos(5.5 * t)


## Seconds since the chain ran out. The weight is on its block at exactly zero.
static func weight_lift(since: float) -> float:
	var t := fposmod(since, PERIOD)
	if t > PERIOD - DROP:
		var fall := (t - PERIOD + DROP) / DROP
		return 1.35 * (1.0 - fall * fall)
	return 1.35 * smoothstep(0.5, PERIOD - 0.7, t)


static func _crossed(from: float, delta: float, mark: float) -> bool:
	return fposmod(mark - from, PERIOD) < delta


static func step(game, st: Dictionary, delta: float) -> void:
	if delta <= 0.0 or not is_instance_valid(game.level_root) or not game.level_root.has_meta("tower_false_bell"):
		return
	if game.hp <= 0 or game.pause_menu.visible or game.map_overlay.visible or game.journal_panel.visible:
		return
	# Nobody can see or hear the frames from the other floors.
	var pos: Vector3 = game.player.global_position
	if not LOFT.has_point(pos):
		return
	var room: Dictionary = game.level_root.get_meta("tower_false_bell")
	var before: float = room.clock
	room.clock = fposmod(before + delta, PERIOD)
	_pose(room, st)
	if _scene_playing(game):
		return
	var held := wedge(st)
	for id: String in BELLS:
		var spec: Dictionary = BELLS[id]
		var bronze: Vector3 = spec.pos + Vector3.UP * 1.6
		var audible := pos.distance_to(bronze) < 15.0
		var volume := -9.0 if held.is_empty() else -15.0
		if audible and _crossed(before, delta, spec.chain):
			game.audio_3d.play_at(game.level_root, "chain_strain", bronze, 1.5, 20.0, volume - 3.0)
		if held != id and _crossed(before, delta, spec.strike):
			if audible:
				game.audio_3d.play_at(game.level_root, "cue_malcor", bronze, 1.9, 20.0, volume)
			# Only a lone bell gives a hunter somewhere to go.
			if not held.is_empty():
				game._emit_noise(bronze, LURE_RADIUS, LURE_STRENGTH)


static func _scene_playing(game) -> bool:
	return is_instance_valid(game.story_director) and game.story_director.is_sequence_running("ch2_tower/choir_departure")


static func interact(game, use := false) -> String:
	if game.hp <= 0 or not is_instance_valid(game.level_root) or not game.level_root.has_meta("tower_false_bell"):
		return ""
	var pos: Vector3 = game.player.global_position
	for id: String in BELLS:
		if pos.distance_to(BELLS[id].pos) < REACH:
			return _use_bell(game, id, use)
	return ""


static func _use_bell(game, id: String, use: bool) -> String:
	var st: Dictionary = game._state()
	var held := wedge(st)
	# Reading waits for a quiet moment. The wedge itself always answers.
	if id == FALSE_BELL and held == id and not game.story_flags.has(TAG) and not _hunted(game):
		if use:
			game._sound("page", 1.0, -17.0)
			_read_tag(game)
		return "[ E ] READ THE TAG BEHIND THE CLAPPER"
	if use:
		st[KEY] = "" if held == id else id
		var room: Dictionary = game.level_root.get_meta("tower_false_bell")
		_sync(room, st)
		_pose(room, st)
		game._sound_at("lever", BELLS[id].pos + Vector3.UP * 1.4, 0.8 if held == id else 1.15)
	if held == id:
		return "[ E ] PULL THE WEDGE"
	return "[ E ] WEDGE THIS CLAPPER" if held.is_empty() else "[ E ] MOVE THE WEDGE TO THIS CLAPPER"


static func _hunted(game) -> bool:
	for enemy: Node3D in game.enemies:
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion() and enemy.global_position.distance_to(game.player.global_position) < 9.0:
			return true
	return false


static func _read_tag(game) -> void:
	var court: Variant = game.level_states.get("ch1_court", {})
	var outcome := str(court.get("ware_outcome", "unseen")) if court is Dictionary else "unseen"
	game._story_event(TAG, TITLE, STORY + str(ENDINGS.get(outcome, ENDINGS.unseen)),
		"“THERE’S ALWAYS SOMEONE STILL ON THE STAIR, TOR.”")
