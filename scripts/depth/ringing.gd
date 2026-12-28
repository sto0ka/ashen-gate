extends RefCounted

## Things that look as if they would answer, and do: bells, horns, pipes, dials and
## wheels that are nobody's puzzle. Look at one and press E, knock on it, or let the
## axe find it. A bell carries: whoever stands watch will come and see.
const L = preload("res://scripts/level_builder.gd")
const Sandbox = preload("res://scripts/physics_sandbox.gd")

const META := &"ringing"
const REACH := 3.0
const WAIT := .45
## sound, loudness, how far it carries (0: no further than his own steps), and the prompt
const KINDS := {
	"bell": ["bell", -7.0, 24.0, "RING THE BELL"],
	"chime": ["vo_chime_echo", -8.0, 12.0, "TOUCH THE CHIME"],
	"pipe": ["hollow_rise", -9.0, 16.0, "SOUND A PIPE"],
	"horn": ["wind_gust", -12.0, 0.0, "LISTEN AT THE HORN"],
	"tube": ["choir_whisper", -17.0, 0.0, "LISTEN AT THE TUBE"],
	"gauge": ["tick", -5.0, 0.0, "TAP THE DIAL"],
	"wheel": ["gear_grind", -13.0, 8.0, "TRY THE WHEEL"],
}
## where, how big, what, how high it sounds, and the part that moves
const PLACES := {
	"ch1_court": [
		[Vector3(0, 2.08, 5.2), .42, "bell", 1.3, "fountain_bell_finial"],
		[Vector3(25.2, 2.42, 2.4), .45, "bell", 1.32, "ossuary_signal_bell"],
		[Vector3(12.8, 1.8, -17.05), .45, "wheel", .8, "vault_dead_valve"],
	],
	"ch2_tower": [
		[Vector3(27.5, 1.8, 6.5), 1.7, "bell", .5, ""],
		[Vector3(-9.4, 7.8, -27.3), 1.0, "pipe", .8, ""],
		[Vector3(9.4, 7.8, -27.3), 1.0, "pipe", 1.2, ""],
	],
	"ch3_kiln": [
		[Vector3(2.2, 1.7, 10), 2.4, "bell", .42, ""],
		[Vector3(-9.1, 7.85, -9.3), .45, "horn", 1.2, ""],
		[Vector3(-27.5, 1.25, -1.3), .5, "wheel", 1.2, "frost_valve_wheel"],
	],
	"ch4_hollow": [
		[Vector3(-3.65, 1.2, 3.65), .5, "gauge", .7, ""],
		[Vector3(3.65, 1.2, -3.65), .5, "gauge", .8, ""],
	],
	"ch6_register": [[Vector3(11.4, 1.72, 6.6), .5, "gauge", .9, ""]],
	"ch7_relay": [
		[Vector3(-5.8, 3, -9.44), .8, "gauge", .6, ""],
		[Vector3(61, 1.3, -1.6), .6, "wheel", .9, "cross_feed_wheel"],
		[Vector3(43, 1.1, -20.4), .55, "wheel", 1.0, "selector_wheel"],
	],
	"ch8_reach": [
		[Vector3(-17, 3.4, -43.4), 1.6, "horn", .7, ""],
		[Vector3(16.92, 3.6, -59.18), 1.6, "horn", .8, ""],
		[Vector3(-15.5, 1.5, -58.5), 1.4, "horn", .6, ""],
	],
	"ch9_glass": [
		[Vector3(-40.4, 1.22, -14.6), .24, "bell", 1.85, ""],
		[Vector3(-52.9, 1.35, -22.7), .45, "wheel", 1.3, "lathe_wheel"],
	],
	"ch11_cathedral": [[Vector3(24.65, 1.05, 16.5), .3, "bell", 1.6, "tuner_bell"]],
	"ch13_iron": [
		[Vector3(-2.36, 1.9, -62.52), .8, "pipe", .9, ""],
		[Vector3(-2.15, 2.35, -60.31), .5, "gauge", .8, ""],
	],
	"ch17_briars": [
		[Vector3(21, 2.75, -2.55), .45, "chime", .95, "censer_bell"],
		[Vector3(21, 2.75, 2.55), .45, "chime", 1.05, "censer_bell"],
	],
	"ch18_isle": [
		[Vector3(39.6, 7.17, .65), .5, "chime", 1.3, "chime_bell"],
		[Vector3(39.6, 7.2, -10.65), .5, "chime", 1.45, "chime_bell"],
	],
}


static func places(game) -> Array:
	var level: Node3D = game.level_root
	if level.has_meta(META):
		return level.get_meta(META).all
	var all: Array = PLACES.get(str(game.chapter_id), []).duplicate()
	if game.chapter_id == "ch5_orchard":
		# The long pipes under the rose window, the deep ones in the middle.
		for side: int in [-1, 1]:
			for i in 5:
				all.append([Vector3(side * (4.2 + i * 2.15), 1.6, -13.9), .55, "pipe", .6 + i * .12, ""])
	for tube: Node3D in level.get_tree().get_nodes_in_group("speaking_tubes"):
		if level.is_ancestor_of(tube):
			all.append([tube.to_global(Vector3(0, .1, .4)), .45, "tube", .8, ""])
	level.set_meta(META, {"all": all, "offer": -1, "last": -10.0})
	return all


## The one he is looking at, within reach and with nothing in between, or -1.
static func aimed(game) -> int:
	if not is_instance_valid(game.level_root) or not is_instance_valid(game.camera):
		return -1
	var all := places(game)
	if all.is_empty():
		return -1
	var eye: Vector3 = game.camera.global_position
	var way: Vector3 = -game.camera.global_basis.z
	var best := -1
	var nearest := INF
	for i in all.size():
		var to: Vector3 = all[i][0] - eye
		var r: float = all[i][1]
		var along := to.dot(way)
		if along <= 0.0 or to.length() - r > REACH or to.length_squared() - along * along > r * r or along >= nearest:
			continue
		var q := PhysicsRayQueryParameters3D.create(eye, all[i][0], L.LAYER_WORLD, [game.player.get_rid()])
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty() and hit.position.distance_to(all[i][0]) > r + .35:
			continue
		best = i
		nearest = along
	return best


static func prompt(game) -> String:
	var i := aimed(game)
	if not game.level_root.has_meta(META):
		return ""
	game.level_root.get_meta(META).offer = i
	return "" if i < 0 else "[ E ] " + str(KINDS[places(game)[i][2]][3])


## True if E belongs to one of these now: the prompt on the screen says so.
static func use(game) -> bool:
	if not is_instance_valid(game.level_root) or not game.level_root.has_meta(META):
		return false
	var i: int = game.level_root.get_meta(META).offer
	if i < 0 or not str(game.labels.prompt.text).contains(str(KINDS[places(game)[i][2]][3])):
		return false
	sound(game, i)
	return true


## The axe or a knuckle. True if something rang.
static func strike(game) -> bool:
	var i := aimed(game)
	if i < 0 or places(game)[i][2] in ["horn", "tube"]:
		return false
	sound(game, i)
	return true


static func sound(game, i: int) -> void:
	var rt: Dictionary = game.level_root.get_meta(META)
	if game.elapsed - float(rt.last) < WAIT and game.elapsed >= float(rt.last):
		return
	rt.last = game.elapsed
	var place: Array = places(game)[i]
	var kind: Array = KINDS[place[2]]
	var at: Vector3 = place[0]
	game._sound_at(kind[0], at, place[3], kind[1])
	if kind[2] > 0.0:
		Sandbox.emit_noise(game.noise_events, at, kind[2], 2.0)
	if not str(place[4]).is_empty():
		_sway(game, at, place[4], place[2] == "wheel")


static func _sway(game, at: Vector3, title: String, turns: bool) -> void:
	var part: Node3D = null
	for node: Node3D in game.level_root.find_children("*", "Node3D", true, false):
		if String(node.name).begins_with(title):
			if part == null or node.global_position.distance_to(at) < part.global_position.distance_to(at):
				part = node
	if part == null or part.global_position.distance_to(at) > 1.0 or part.has_meta(&"swaying"):
		return
	part.set_meta(&"swaying", true)
	var rest: Basis = part.basis
	var swing := func(angle: float) -> void:
		part.basis = rest * Basis(Vector3.UP if turns else Vector3.BACK, angle)
	var tw := part.create_tween()
	var last := 0.0
	for angle: float in ([.16, .11, .15, 0.0] if turns else [.3, -.22, .12, -.05, 0.0]):
		tw.tween_method(swing, last, angle, .2).set_trans(Tween.TRANS_SINE)
		last = angle
	tw.tween_callback(func() -> void:
		part.basis = rest
		part.remove_meta(&"swaying"))
