extends RefCounted

## A free knock on whatever is in front of you. Every surface sounds like what
## it is made of, anything awake nearby hears it, and in a few places somebody
## answers. Nothing in the campaign ever needs it.
const L = preload("res://scripts/level_builder.gd")
const Ringing = preload("res://scripts/depth/ringing.gd")
const Sandbox = preload("res://scripts/physics_sandbox.gd")

const META := &"knock"
const REACH := 2.4
const GAP := 0.13
## Silence that ends a pattern.
const PAUSE := 0.95
const HEARD := 11.0
const FAMILY := "family"

const CUES := {"wood": "knock_wood", "metal": "knock_metal", "stone": "knock_stone", "glass": "knock_glass"}
const KINDS := {"timber": "wood", "iron": "metal", "brass": "metal", "copper": "metal",
	"stone": "stone", "dark": "stone", "floor": "stone", "basalt": "stone", "clay": "stone"}
const WORDS := {
	"wood": ["door", "crate", "timber", "wood", "plank", "locker", "shelf", "desk", "bench", "pew", "post", "beam", "cask", "log"],
	"metal": ["iron", "brass", "copper", "pipe", "rail", "gate", "steel", "valve", "boiler", "grate", "gear", "bell", "lamp", "tube"],
	"glass": ["glass", "mirror", "ice", "window", "crystal", "pane"],
}

## Where somebody is behind it. `at` is the middle of the thing knocked on,
## `half` how far around it still counts. A row of doors repeats every `step`.
const SPOTS := [
	{"id": "table", "chapter": "bonaval", "at": preload("res://scripts/chapters/monastery.gd").TABLE, "half": Vector3(1.26, .08, .71), "kind": "wood"},
	{"id": "skiff", "chapter": "ch18_isle", "at": preload("res://scripts/chapters/isle_fourth.gd").SKIFF + Vector3.UP * .73, "half": Vector3(1.46, .25, .59), "kind": "wood"},
	{"id": "vessel", "chapter": "ch3_kiln", "at": Vector3(-8.2, 7.0, 21.5), "half": Vector3(1.0, 1.1, 1.5), "kind": "stone"},
	{"id": "bond", "chapter": "ch4_hollow", "at": Vector3(-48.5, 0.5, 14.4), "half": Vector3(0.95, 0.8, 0.95), "kind": "wood"},
	{"id": "low_door", "chapter": "ch8_reach", "at": Vector3(-17.0, 0.62, 21.12), "half": Vector3(0.75, 0.8, 0.4), "kind": "wood"},
	{"id": "winter", "chapter": "ch9_glass", "at": Vector3.ZERO, "half": Vector3(0.75, 1.5, 0.5), "kind": "wood"},
	{"id": "held", "chapter": "ch9_glass", "at": preload("res://scripts/chapters/found_places.gd").HOME, "half": Vector3(0.75, 1.5, 0.5), "kind": "wood"},
	{"id": "merrow", "chapter": "ch11_cathedral", "at": Vector3(31.0, 1.15, 0.0), "half": Vector3(0.75, 1.3, 40.0), "kind": "wood"},
	{"id": "study", "chapter": "ch12_house", "at": Vector3(0.0, 2.0, -38.0), "half": Vector3(2.0, 2.0, 0.6), "kind": "wood"},
	{"id": "sleeper", "chapter": "ch13_iron", "at": Vector3(-3.45, 1.25, 27.0), "half": Vector3(1.6, 1.4, 0.5), "kind": "wood"},
	{"id": "ward", "chapter": "ch15_watch", "at": Vector3(-51.68, 1.13, 0.5), "half": Vector3(0.85, 1.3, 4.4), "kind": "wood"},
]

const WARD := [
	"It's gone the bell. Go home.",
	"We're asleep. All five of us.",
	"There's no lamp in here, sir. There never was.",
	"If you're the Watch, she's out. If you're not, she's out.",
	"One knock's a neighbour. What are you?",
]
const WARD_FREE := [
	"It's open. ...Is it allowed to be open?",
	"Knock again. I like it when it isn't them.",
	"Come round in the morning. By the front. Imagine.",
]
const WINTER := ["Rent's Thursday.", "We gave at the kiosk.", "Mind the step. There isn't one."]
const WINTER_COUNTED := ["We've been counted, love. Twice, if you count the baby.", "You wrote us down already.", "Same as before. Nobody's left."]
const WINTER_BLANK := ["You called and wrote nothing. Good night to you.", "Halloway had the sheet back empty. We're still warm.", "Nobody here. You put so yourself."]
const HELD := ["They took our door. So we came and moved in behind it.", "Wipe your feet. That's our mat as well.", "Do it again. It's nice, being knocked for."]
const SLEEPER := ["Occupied.", "Still occupied.", "There's a whole train, you know."]
const STUDY := ["It's open. It's always open.", "You never used to knock.", "Come in or go out, lad. The heat's getting away."]


## Called when the knock key goes down. True if something was knocked on.
static func press(game) -> bool:
	if int(game.hp) <= 0 or not is_instance_valid(game.camera) or not is_instance_valid(game.level_root):
		return false
	if is_instance_valid(game.held_body) or is_instance_valid(game.grasp.charge) or game.story_director.is_transitioning():
		return false
	var rt := _rt(game)
	if float(rt.time) - float(rt.last) < GAP:
		return false
	var cam: Camera3D = game.camera
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_basis.z * REACH, L.LAYER_WORLD)
	q.exclude = [game.player.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
	var spot := {} if hit.is_empty() else _spot(game, hit.position)
	if spot.is_empty() and Ringing.strike(game):
		rt.last = float(rt.time)
		return true
	if hit.is_empty():
		return false
	var kind: String = spot.get("kind", "") if not spot.is_empty() else material_of(hit.collider)
	# Turning to another surface starts a new pattern.
	var taps: Array = rt.taps
	if not taps.is_empty() and (rt.at as Vector3).distance_to(hit.position) > 1.2:
		taps.clear()
	taps.append(float(rt.time))
	rt.last = float(rt.time)
	rt.at = hit.position
	rt.spot = spot
	# A new tap cuts off the answer, but not the page about it.
	rt.replies = (rt.replies as Array).filter(func(r: Dictionary) -> bool: return r.has("page"))
	game._sound_at(CUES[kind], hit.position, 0.95 + 0.03 * (taps.size() % 4))
	game.weapon_sway.y = clampf(game.weapon_sway.y - 0.03, -0.06, 0.06)
	Sandbox.emit_noise(game.noise_events, hit.position, HEARD, 1.0)
	game.noise_events.back()["on"] = kind
	game.noise_events.back()["knock"] = true
	return true


static func step(game, delta: float) -> void:
	if not is_instance_valid(game.level_root) or not game.level_root.has_meta(META):
		return
	var rt := _rt(game)
	rt.time = float(rt.time) + delta
	var taps: Array = rt.taps
	if not taps.is_empty() and float(rt.time) - float(rt.last) > PAUSE:
		var pattern := read(taps)
		var count := taps.size()
		taps.clear()
		if not (rt.spot as Dictionary).is_empty():
			_answer(game, rt, rt.spot, count, pattern)
	var replies: Array = rt.replies
	while not replies.is_empty() and float(replies[0].t) <= float(rt.time):
		var r: Dictionary = replies.pop_front()
		# Never over somebody who has something to tell him: wait a little.
		if r.has("line") and game.narrative.is_busy() and game.player.global_position.distance_to(rt.at) < 5.0 and float(r.get("waited", 0.0)) < 8.0:
			r.t = float(rt.time) + .4
			r.waited = float(r.get("waited", 0.0)) + .4
			replies.push_front(r)
			break
		_reply(game, r)


## Once, twice, once: the middle two close together. Everything else is a count.
static func read(taps: Array) -> String:
	if taps.size() == 4:
		var a: float = taps[1] - taps[0]
		var b: float = taps[2] - taps[1]
		var c: float = taps[3] - taps[2]
		if a > b * 1.4 and c > b * 1.4:
			return FAMILY
	return str(taps.size())


static func material_of(node: Object) -> String:
	if not node is Node:
		return "stone"
	for child in [node] + (node as Node).get_children():
		if child is MeshInstance3D:
			var mat: Material = (child as MeshInstance3D).material_override
			if mat != null and mat.has_meta(&"surface_kind"):
				return KINDS.get(str(mat.get_meta(&"surface_kind")), "stone")
			# A clear pane is glass whatever its frame or its fitting is called.
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency == BaseMaterial3D.TRANSPARENCY_ALPHA:
				return "glass"
	var title := str((node as Node).name).to_lower()
	for kind: String in WORDS:
		for word: String in WORDS[kind]:
			if title.contains(word):
				return kind
	return "stone"


static func _spot(game, p: Vector3) -> Dictionary:
	for s: Dictionary in SPOTS:
		if s.chapter != str(game.chapter_id):
			continue
		var found := s.duplicate()
		match str(s.id):
			"winter":
				var Count = load("res://scripts/chapters/glass_count.gd")
				for i in 6:
					if _in(p, Count.door(i) + Vector3(0, 1.3, 0), s.half):
						found.index = i
						return found
				continue
			"merrow":
				# Three houses on each bank of the alley.
				for i in 3:
					var middle: Vector3 = s.at + Vector3(i * 5.5, 0, 0)
					if absf(p.x - middle.x) <= s.half.x and absf(p.y - middle.y) <= s.half.y and _is_house(game, p):
						found.index = i
						return found
				continue
			"ward":
				var i := roundi((p.x - s.at.x) / 4.0)
				if i >= 0 and i < 10 and (absf(p.z - 4.5) < .45 or absf(p.z + 3.5) < .45) \
						and _in(p, Vector3(s.at.x + i * 4.0, s.at.y, p.z), s.half):
					found.index = i * 2 + int(p.z > 0)
					return found
				continue
			"study":
				# Nobody is in once the evening is over for good.
				if not bool(game._state().get("yesterday", false)) or str(game._state().get("house_choice", "")) == "burn":
					continue
		if _in(p, s.at, s.half):
			return found
	return {}


static func _is_house(game, p: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.collision_mask = L.LAYER_WORLD
	for side in [-.2, .2]:
		q.position = p + Vector3(0, 0, side)
		for hit: Dictionary in game.get_world_3d().direct_space_state.intersect_point(q, 4):
			if str((hit.collider as Node).name).begins_with("house_"):
				return true
	return false


static func _in(p: Vector3, at: Vector3, half: Vector3) -> bool:
	return absf(p.x - at.x) <= half.x and absf(p.y - at.y) <= half.y and absf(p.z - at.z) <= half.z


static func _answer(game, rt: Dictionary, spot: Dictionary, count: int, pattern: String) -> void:
	var at: Vector3 = rt.at
	match str(spot.id):
		"table":
			preload("res://scripts/chapters/monastery.gd").answer(game)
		"skiff":
			preload("res://scripts/chapters/isle_fourth.gd").meet(game)
		"vessel":
			# The same count, late and slow.
			_knocks(rt, at, "stone", 2.6, _even(mini(count, 5), 1.1), "FROM INSIDE THE VESSEL")
		"bond":
			_knocks(rt, at + Vector3.DOWN * .25, "wood", .7, [0.0, .12, .24], "SOMETHING SCRATCHES BACK", 1.7)
			if not _heard(game, "bond"):
				_say(rt, 2.0, "BEHIND THE LID", "Mrrp.", 1.6)
		"low_door":
			if pattern == FAMILY:
				_knocks(rt, spot.at + Vector3.DOWN * .1, "wood", 3.2, [0.0, .75, 1.05, 1.8], "FROM INSIDE, LOW DOWN")
				(rt.replies as Array).append({"t": float(rt.time) + 6.2, "page": "low_door"})
		"winter":
			var sheet := str(game._state().get("winter_sheet", ""))
			var lines: Array = {"marked": WINTER_COUNTED, "blank": WINTER_BLANK}.get(sheet, WINTER)
			_speak(game, rt, "BEHIND THE DOOR", lines, int(spot.index))
		"held":
			_speak(game, rt, "BEHIND THE LAST DOOR", HELD, 0)
		"merrow":
			# Water in the hall: everything takes twice as long.
			_knocks(rt, at, "wood", 1.5, _even(mini(count, 5), .8), "FROM INSIDE, THROUGH WATER", .72)
		"study":
			_speak(game, rt, "MASTER VARROW", STUDY, 0)
		"sleeper":
			_speak(game, rt, "INSIDE THE LOCKER", SLEEPER, 0)
		"ward":
			var free := str(game._state().get("verdict_choice", "")) == "seal"
			_speak(game, rt, "BEHIND THE DOOR", WARD_FREE if free else WARD, int(spot.index))


static func _even(count: int, gap: float) -> Array:
	var out := []
	for i in count:
		out.append(i * gap)
	return out


static func _knocks(rt: Dictionary, at: Vector3, kind: String, wait: float, beats: Array, sign: String, pitch := .84) -> void:
	for i in beats.size():
		(rt.replies as Array).append({"t": float(rt.time) + wait + float(beats[i]), "cue": CUES[kind], "at": at,
			"pitch": pitch, "sign": "%s   %s" % [sign, "•  ".repeat(i + 1).strip_edges()]})


static func _say(rt: Dictionary, wait: float, who: String, line: String, seconds: float) -> void:
	(rt.replies as Array).append({"t": float(rt.time) + wait, "who": who, "line": line, "seconds": seconds})


## Each door has its own first line. Knocking on brings the next.
static func _speak(game, rt: Dictionary, who: String, lines: Array, start: int) -> void:
	var key := "%s%d" % [who, start]
	var n := int((rt.turns as Dictionary).get(key, 0))
	rt.turns[key] = n + 1
	var line: String = lines[(start + n) % lines.size()]
	_say(rt, .55, who, line, clampf(1.4 + line.length() * .045, 1.8, 4.2))


static func _reply(game, r: Dictionary) -> void:
	if r.has("page"):
		if not _heard(game, r.page):
			game._story_event("knock_low_door", "A LOW DOOR", "Four boards in a bank of turf, and no handle on my side. I knocked the way we knock at home. It took a while. Then it came back, from about as high as my belt.", "A LOW DOOR   •   JOURNAL")
		return
	if r.has("line"):
		if not game.narrative.is_busy():
			game.narrative.say(r.who, r.line, r.seconds, Color("cdbfa4"))
		return
	game._sound_at(r.cue, r.at, r.pitch)
	game._message(r.sign, 1.8)


## True from the second time on.
static func _heard(game, id: String) -> bool:
	var st: Dictionary = game._state()
	var list: Array = st.get("knocks", [])
	if list.has(id):
		return true
	list.append(id)
	st["knocks"] = list
	return false


static func _rt(game) -> Dictionary:
	var root: Node = game.level_root
	if not root.has_meta(META):
		root.set_meta(META, {"time": 0.0, "last": -9.0, "taps": [], "at": Vector3.ZERO, "spot": {}, "replies": [], "turns": {}})
	return root.get_meta(META)


## VIII. A low door in a bank of turf, off the road to the west shelter.
static func low_door(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var holder := Node3D.new()
	holder.name = "low_door"
	holder.position = Vector3(-17.0, 0.0, 20.0)
	root.add_child(holder)
	_bank(holder)
	for side in [-1, 1]:
		L.box(holder, "door_stone", Vector3(side * .68, .62, 1.08), Vector3(.26, 1.24, .3), m.stone, false)
	L.box(holder, "door_stone", Vector3(0, 1.32, 1.08), Vector3(1.7, .22, .34), m.stone, false)
	for i in 4:
		L.box(holder, "low_door_board", Vector3(-.41 + i * .273, .6, 1.03), Vector3(.255, 1.18, .07), m.timber, false).rotation.z = [.012, -.008, .01, -.015][i]
	for y in [.28, .92]:
		L.box(holder, "low_door_strap", Vector3(0, y, 1.075), Vector3(1.08, .07, .03), m.iron, false)


## Turf heaped over whoever lives there, open in front of the door.
static func _bank(holder: Node3D) -> void:
	var soil := ShaderMaterial.new()
	soil.shader = preload("res://shaders/reach_soil.gdshader")
	soil.set_shader_parameter("dry", 1.0)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 34
	const NZ := 28
	for iz in NZ + 1:
		for ix in NX + 1:
			var x := lerpf(-3.4, 3.4, float(ix) / NX)
			var z := lerpf(-3.6, 2.6, float(iz) / NZ)
			surface.add_vertex(Vector3(x, _turf(x, z), z))
	for iz in NZ:
		for ix in NX:
			var a := iz * (NX + 1) + ix
			for k in [a, a + 1, a + NX + 1, a + 1, a + NX + 2, a + NX + 1]:
				surface.add_index(k)
	surface.generate_normals()
	var body := StaticBody3D.new()
	body.name = "turf_bank"
	body.collision_layer = L.LAYER_WORLD
	body.collision_mask = 0
	holder.add_child(body)
	var visual := MeshInstance3D.new()
	visual.mesh = surface.commit()
	visual.material_override = soil
	body.add_child(visual)
	var shape := CollisionShape3D.new()
	shape.shape = visual.mesh.create_trimesh_shape()
	body.add_child(shape)
	# The marsh grows over it.
	const Foliage = preload("res://scripts/foliage.gd")
	var straw := Foliage.reed_material()
	straw.set_shader_parameter("stalk", Color("30351d"))
	straw.set_shader_parameter("blade", Color("7c7744"))
	straw.set_shader_parameter("plume", Color("a08f68"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 811
	var tufts: Array[Transform3D] = []
	for i in 230:
		var x := rng.randf_range(-3.1, 3.1)
		var z := rng.randf_range(-3.2, 2.3)
		var y := _turf(x, z)
		if y < .12 or (absf(x) < 1.1 and z > .75):
			continue
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.1, rng.randf_range(.14, .34), 1.1)), Vector3(x, y - .03, z)))
	var batch := L.instances(holder, "bank_grass", Foliage.reed_clump(1, 9, 2), straw, tufts)
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	batch.visibility_range_end = 48.0


static func _turf(x: float, z: float) -> float:
	var r := Vector2(x / 3.3, (z + .5) / 3.0).length()
	var y := 1.95 * pow(maxf(0.0, 1.0 - r * r), .72)
	y += .1 * sin(x * 2.3 + z) * cos(z * 1.9 - x * .7) * minf(1.0, y)
	# The cutting: turf stops at the boards and falls away to either side.
	if z > .95 and absf(x) < .8:
		return -.05
	return y - .05
