extends RefCounted

## Chapter VI — The Register: The Last Word.
##
## A broken royal seal with a ratcheting handle and three sockets for molten
## type. It is a chapter-only quick shot: aim at a surface, the seal projects a
## legible rectangle, draws loose iron and lesser collectors into it for
## DRAW_SECONDS, the sound drops out for HUSH_SECONDS, then a press strikes
## perpendicular to the surface and leaves a relief of the crowd in the stone.
##
## Parent contract (see docs/CHAPTER_VI_THE_REGISTER.md):
##   build(game, root, st)   once per ch6_register mount, after the level geometry.
##   slug(game, id, pos)     after build, for each floor slug the level places.
##   step(game, st, delta)   every physics frame while the chapter is mounted.
##   fire(game)              when the remappable quick-shot action is pressed.
## The parent sets st.word_taken = true and st.charges = 2 on the initial pickup,
## owns input, the HUD count and the weapon pickup, and sets st.press_done to
## retire the seal. Everything this module stores in st is JSON-safe, so a
## quicksave during an impact restores the exact strike (point, normal, time
## left); the charge is spent at fire and the damage applied once, at impact.

const L = preload("res://scripts/level_builder.gd")
const Signs = preload("res://scripts/signs.gd")
const PhysicsSandbox = preload("res://scripts/physics_sandbox.gd")
const Visuals = preload("res://scripts/visuals.gd")

const CHAPTER := "ch6_register"
const META_KEY := &"register_word"

const CAP := 3
const DRAW_SECONDS := 0.8
const HUSH_SECONDS := 0.2
const STRIKE_SECONDS := DRAW_SECONDS + HUSH_SECONDS
const SLAM_SECONDS := 0.09
const RANGE := 38.0
const RECT := Vector2(4.6, 3.0)
const DEPTH := 3.4
const PULL_RADIUS := 8.5
const PULL_SPEED := 7.5
const SLUG_REACH := 1.7
const RELIEF_LIMIT := 12

const CRUSH_DAMAGE := 400
const HEAVY_DAMAGE := 70
const BOSS_DAMAGE := 90
const FLING_DAMAGE := 35
const HEAVY_KINDS := ["executioner", "ash_sentinel", "colossus", "warden"]
const WEAK_POINT_SECONDS := 6.0

const WORLD_MASK := 1
const STAMP_TEXT := "DEPARTED"

const COLOR_BRASS := Color("f2c069")
const COLOR_MOLTEN := Color("ff8a2b")
const COLOR_INK := Color("1b1612")
const COLOR_RULE := Color("ffd58a")
const COLOR_RELIEF := Color("a9a39a")

const VIEW_REST := Vector3(-0.46, -0.40, -0.82)
const VIEW_RAISED := Vector3(-0.18, -0.20, -0.74)


# =============================================================================
# Public API
# =============================================================================

static func build(game, root: Node3D, st: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	_normalize(st)
	if root.has_meta(META_KEY):
		var old: Dictionary = root.get_meta(META_KEY)
		if is_instance_valid(old.get("holder")):
			old.holder.queue_free()
	var holder := Node3D.new()
	holder.name = "LastWord"
	root.add_child(holder)
	var rt := {
		"root": root,
		"holder": holder,
		"view": null,
		"sockets": [],
		"gear": null,
		"slugs": {},
		"strikes": {},
		"kick": 0.0,
		"clock": 0.0,
		"mats": _make_mats(),
		"impacts": 0,
	}
	root.set_meta(META_KEY, rt)
	_build_viewmodel(rt)
	for relief: Variant in st.word_reliefs:
		if relief is Dictionary:
			_build_relief(game, rt, relief)
	for entry: Variant in st.word_pending:
		if entry is Dictionary:
			_build_strike(game, rt, entry)
	_sync_viewmodel(game, rt, st, 0.0)


static func step(game, st: Dictionary, delta: float) -> void:
	var rt := _runtime(game)
	if rt.is_empty():
		return
	_normalize(st)
	var in_chapter := str(game.chapter_id) == CHAPTER
	if not in_chapter:
		# Suspended (e.g. the Orchard): nothing ticks, nothing shows.
		if is_instance_valid(rt.view):
			rt.view.visible = false
		return
	rt.clock += delta
	rt["kick"] = maxf(0.0, float(rt.kick) - delta)
	_step_slugs(game, rt, st, delta)
	_step_strikes(game, rt, st, delta)
	_sync_viewmodel(game, rt, st, delta)


static func fire(game) -> void:
	if str(game.chapter_id) != CHAPTER:
		return
	var rt := _runtime(game)
	if rt.is_empty():
		return
	var st: Dictionary = game._state()
	_normalize(st)
	if not bool(st.get("word_taken", false)) or bool(st.get("press_done", false)):
		return
	if not st.word_pending.is_empty():
		return  # One impression at a time; the press is already falling.
	if int(st.charges) <= 0:
		_say(game, "THE SEAL IS DRY", 1.2)
		_sfx(game, "lever", game.camera.global_position, 0.55)
		rt["kick"] = 0.12
		return
	var eye: Vector3 = game.camera.global_position
	var forward: Vector3 = -game.camera.global_basis.z
	var query := PhysicsRayQueryParameters3D.create(eye, eye + forward * RANGE, WORLD_MASK)
	if is_instance_valid(game.player):
		query.exclude = [game.player.get_rid()]
	var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		_say(game, "NO SURFACE TO MARK", 1.0)
		_sfx(game, "lever", eye, 1.35)
		return
	var point: Vector3 = hit.position
	var normal: Vector3 = (hit.normal as Vector3).normalized()
	var up := _rect_up(normal, forward)
	st["charges"] = int(st.charges) - 1
	st["word_seq"] = int(st.word_seq) + 1
	var entry := {
		"id": int(st.word_seq),
		"point": _v2a(point),
		"normal": _v2a(normal),
		"up": _v2a(up),
		"left": STRIKE_SECONDS,
		"floor": normal.y > 0.65,
	}
	st.word_pending.append(entry)
	_build_strike(game, rt, entry)
	rt["kick"] = 0.55
	var seal_pos: Vector3 = rt.view.global_position if is_instance_valid(rt.view) else eye
	Visuals.spawn_lightning_arc(rt.holder, seal_pos, point + normal * 0.1, COLOR_MOLTEN, 0.3)
	_sfx(game, "cast", seal_pos, 0.62)
	_sfx(game, "chain_strain", point, 0.8)
	_sfx(game, "gear_grind", point, 0.7)


static func slug(game, id: String, pos: Vector3) -> void:
	var rt := _runtime(game)
	if rt.is_empty() or id.is_empty():
		return
	var st: Dictionary = game._state() if str(game.chapter_id) == CHAPTER else {}
	if not st.is_empty():
		_normalize(st)
		if st.word_slugs.has(id):
			return
	if rt.slugs.has(id):
		return
	var m: Dictionary = rt.mats
	var node := Node3D.new()
	node.name = "WordSlug_" + id.validate_node_name()
	node.position = pos
	rt.holder.add_child(node)
	# Iron cradle on the floor.
	L.box(node, "cradle", Vector3(0, 0.08, 0), Vector3(0.62, 0.16, 0.46), m.iron, false)
	L.box(node, "cradle_lip_l", Vector3(-0.27, 0.22, 0), Vector3(0.08, 0.16, 0.46), m.iron, false)
	L.box(node, "cradle_lip_r", Vector3(0.27, 0.22, 0), Vector3(0.08, 0.16, 0.46), m.iron, false)
	# The slug: a block of molten type with a raised letter.
	var slug_type := Node3D.new()
	slug_type.name = "type"
	slug_type.position = Vector3(0, 0.62, 0)
	node.add_child(slug_type)
	L.box(slug_type, "body", Vector3.ZERO, Vector3(0.24, 0.42, 0.24), m.molten, false)
	L.box(slug_type, "shoulder", Vector3(0, 0.25, 0), Vector3(0.3, 0.08, 0.3), m.brass, false)
	var letter := Label3D.new()
	letter.name = "letter"
	letter.text = "D"
	letter.font_size = 72
	letter.pixel_size = .0026
	letter.outline_size = 0
	letter.modulate = COLOR_RULE
	letter.outline_modulate = COLOR_INK
	letter.position = Vector3(0, .44, .035)
	slug_type.add_child(letter)
	Signs.board(letter, 0, m, {"mat": m.iron, "both": true, "glow": true})
	# Beacon: a thin shaft so the next slug reads from across the floor.
	var shaft := MeshInstance3D.new()
	shaft.name = "beacon"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.05
	cyl.bottom_radius = 0.16
	cyl.height = 6.0
	shaft.mesh = cyl
	shaft.material_override = m.beacon
	shaft.position = Vector3(0, 3.4, 0)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(shaft)
	var ring := MeshInstance3D.new()
	ring.name = "ring"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.58
	torus.outer_radius = 0.68
	ring.mesh = torus
	ring.material_override = m.rule
	ring.position = Vector3(0, 0.03, 0)
	node.add_child(ring)
	var light := OmniLight3D.new()
	light.name = "glow"
	light.light_color = COLOR_MOLTEN
	light.light_energy = 1.6
	light.omni_range = 4.5
	light.position = Vector3(0, 0.9, 0)
	node.add_child(light)
	rt.slugs[id] = {"node": node, "type": slug_type, "pos": pos, "light": light, "ring": ring}


# =============================================================================
# Queries (for parent HUD / tests)
# =============================================================================

static func charges(st: Dictionary) -> int:
	return clampi(int(st.get("charges", 0)), 0, CAP)


static func is_armed(st: Dictionary) -> bool:
	return bool(st.get("word_taken", false)) and not bool(st.get("press_done", false))


static func runtime(game) -> Dictionary:
	return _runtime(game)


# =============================================================================
# State
# =============================================================================

static func _normalize(st: Dictionary) -> void:
	st["charges"] = clampi(int(st.get("charges", 0)), 0, CAP)
	st["word_seq"] = maxi(0, int(st.get("word_seq", 0)))
	for key: String in ["word_slugs", "word_pending", "word_reliefs"]:
		if not (st.get(key) is Array):
			st[key] = []
	# JSON round-trips turn ints into floats; keep slug ids as strings.
	var slugs: Array = []
	for s: Variant in st.word_slugs:
		var sid := str(s)
		if not slugs.has(sid):
			slugs.append(sid)
	st["word_slugs"] = slugs


static func _runtime(game) -> Dictionary:
	if game == null or not is_instance_valid(game.level_root):
		return {}
	var root: Node3D = game.level_root
	if not root.has_meta(META_KEY):
		return {}
	var rt: Dictionary = root.get_meta(META_KEY)
	if not is_instance_valid(rt.get("holder")):
		return {}
	return rt


static func _v2a(v: Vector3) -> Array:
	return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]


static func _a2v(a: Variant, fallback := Vector3.ZERO) -> Vector3:
	if a is Vector3:
		return a
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


static func _rect_up(normal: Vector3, forward: Vector3) -> Vector3:
	if absf(normal.y) < 0.65:
		var up := Vector3.UP - normal * normal.dot(Vector3.UP)
		return up.normalized()
	var f := forward - normal * forward.dot(normal)
	if f.length() < 0.05:
		f = Vector3.FORWARD - normal * normal.dot(Vector3.FORWARD)
	return f.normalized()


static func _frame(point: Vector3, normal: Vector3, up: Vector3) -> Transform3D:
	var n := normal.normalized()
	var u := (up - n * up.dot(n)).normalized()
	if u.length() < 0.5:
		u = _rect_up(n, Vector3.FORWARD)
	var r := u.cross(n).normalized()
	return Transform3D(Basis(r, u, n), point)


static func _motion_scale(game) -> float:
	var s: Dictionary = game.settings if game.settings is Dictionary else {}
	return 0.35 if bool(s.get("reduced_motion", false)) else 1.0


static func _effects_scale(game) -> float:
	var s: Dictionary = game.settings if game.settings is Dictionary else {}
	return 0.4 if bool(s.get("reduced_effects", false)) or bool(s.get("reduced_motion", false)) else 1.0


# =============================================================================
# Materials & viewmodel
# =============================================================================

static func _glow(color: Color, energy: float, alpha := 1.0, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	m.roughness = 0.4
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _plain(color: Color, metallic := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = rough
	return m


static func _make_mats() -> Dictionary:
	var fill := _glow(COLOR_MOLTEN, 1.2, 0.16, true)
	fill.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beacon := ShaderMaterial.new()
	beacon.shader = preload("res://shaders/glass_beam.gdshader")
	beacon.set_shader_parameter("beam", Color(COLOR_BRASS, .6))
	beacon.set_shader_parameter("pool", false)
	return {
		"brass": _plain(Color("c9a15a"), 0.85, 0.32),
		"iron": _plain(Color("3b3d42"), 0.7, 0.5),
		"dark": _plain(Color("201c1a"), 0.2, 0.8),
		"wax": _plain(Color("7a1f1c"), 0.0, 0.55),
		"molten": _glow(COLOR_MOLTEN, 3.2),
		"rule": _glow(COLOR_RULE, 2.6, 0.92, true),
		"fill": fill,
		"beacon": beacon,
		"lane": _glow(COLOR_MOLTEN, 2.0, 0.55, true),
		"relief": _plain(COLOR_RELIEF, 0.0, 0.92),
		"relief_deep": _plain(COLOR_RELIEF.darkened(0.35), 0.0, 0.95),
		"platen": _plain(Color("2c2a2a"), 0.8, 0.42),
	}


static func _mesh(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _build_viewmodel(rt: Dictionary) -> void:
	var m: Dictionary = rt.mats
	var view := Node3D.new()
	view.name = "LastWordSeal"
	view.visible = false
	rt.holder.add_child(view)
	# The broken seal face, held flat toward the target (-Z).
	var face := Node3D.new()
	face.name = "face"
	face.rotation = Vector3(PI * 0.5, 0, 0)
	view.add_child(face)
	var disc := CylinderMesh.new()
	disc.top_radius = 0.36
	disc.bottom_radius = 0.36
	disc.height = 0.07
	disc.radial_segments = 28
	_mesh(face, "disc", disc, m.wax)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.33
	rim.outer_radius = 0.41
	rim.rings = 28
	_mesh(face, "rim", rim, m.brass)
	# The break: a dark fissure and a missing wedge.
	_mesh(face, "crack", _box_mesh(Vector3(0.05, 0.09, 0.78)), m.dark, Vector3(0.03, 0, 0), Vector3(0, 0.42, 0))
	_mesh(face, "chip", _box_mesh(Vector3(0.16, 0.1, 0.12)), m.dark, Vector3(0.29, 0, -0.17), Vector3(0, 0.6, 0))
	# Crown boss on the face.
	for i in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.045
		cone.height = 0.13
		_mesh(face, "crown_%d" % i, cone, m.brass, Vector3(-0.09 + i * 0.09, -0.08, -0.06 - (0.03 if i == 1 else 0.0)), Vector3(-PI * 0.5, 0, 0))
	_mesh(face, "crown_band", _box_mesh(Vector3(0.26, 0.05, 0.05)), m.brass, Vector3(0, -0.07, 0.02))
	# Ratcheting handle on the side with a toothed gear.
	_mesh(view, "shaft", _cyl_mesh(0.035, 0.42), m.iron, Vector3(0.44, -0.02, 0.08), Vector3(0, 0, PI * 0.5))
	_mesh(view, "grip", _cyl_mesh(0.055, 0.2), m.dark, Vector3(0.66, -0.02, 0.08), Vector3(0, 0, PI * 0.5))
	var gear := Node3D.new()
	gear.name = "gear"
	gear.position = Vector3(0.4, -0.02, 0.08)
	view.add_child(gear)
	_mesh(gear, "hub", _cyl_mesh(0.09, 0.06), m.brass, Vector3.ZERO, Vector3(0, 0, PI * 0.5))
	for t in 8:
		var a := TAU * t / 8.0
		_mesh(gear, "tooth_%d" % t, _box_mesh(Vector3(0.06, 0.04, 0.04)), m.brass, Vector3(0, cos(a) * 0.105, sin(a) * 0.105), Vector3(a, 0, 0))
	rt["gear"] = gear
	# Three sockets for molten type along the upper edge.
	var sockets: Array = []
	for i in CAP:
		var ang := deg_to_rad(-34.0 + i * 34.0)
		var spos := Vector3(sin(ang) * 0.43, cos(ang) * 0.43, 0.02)
		_mesh(view, "socket_cup_%d" % i, _cyl_mesh(0.06, 0.09), m.iron, spos, Vector3(PI * 0.5, 0, 0))
		var mat := _glow(COLOR_MOLTEN, 3.0)
		var core := _mesh(view, "socket_core_%d" % i, _cyl_mesh(0.042, 0.1), mat, spos + Vector3(0, 0, -0.012), Vector3(PI * 0.5, 0, 0))
		sockets.append({"core": core, "mat": mat})
	rt["sockets"] = sockets
	var lamp := OmniLight3D.new()
	lamp.name = "seal_glow"
	lamp.light_color = COLOR_MOLTEN
	lamp.light_energy = 0.0
	lamp.omni_range = 2.2
	lamp.position = Vector3(0, 0.3, -0.2)
	view.add_child(lamp)
	view.set_meta("lamp", lamp)
	view.scale = Vector3.ONE * 0.62
	rt["view"] = view


static func _box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _cyl_mesh(radius: float, height: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 14
	return c


static func _sync_viewmodel(game, rt: Dictionary, st: Dictionary, delta: float) -> void:
	var view: Node3D = rt.view
	if not is_instance_valid(view):
		return
	var armed := is_armed(st) and str(game.chapter_id) == CHAPTER
	view.visible = armed and is_instance_valid(game.camera)
	if not view.visible:
		return
	var k := clampf(float(rt.kick) / 0.55, 0.0, 1.0)
	var lift := sin(k * PI) if k > 0.0 else 0.0
	var pending: bool = not st.word_pending.is_empty()
	if pending:
		lift = maxf(lift, 0.65)
	var local := VIEW_REST.lerp(VIEW_RAISED, lift)
	local.y += sin(float(rt.clock) * 2.1) * 0.008
	var cam: Transform3D = game.camera.global_transform
	view.global_transform = Transform3D(cam.basis * Basis.from_euler(Vector3(-0.12 * lift, 0.32 - 0.22 * lift, 0.18 - 0.1 * lift)), cam * local)
	view.scale = Vector3.ONE * 0.62
	if is_instance_valid(rt.gear):
		rt.gear.rotation.x += delta * (14.0 if pending else 0.4)
	var count := charges(st)
	for i in rt.sockets.size():
		var sock: Dictionary = rt.sockets[i]
		var lit: bool = i < count
		var mat: StandardMaterial3D = sock.mat
		var pulse := 0.5 + 0.5 * sin(float(rt.clock) * 4.0 + i)
		mat.emission_energy_multiplier = (2.4 + pulse * 1.4) if lit else 0.05
		mat.albedo_color = COLOR_MOLTEN if lit else Color("2a2422")
	var lamp: OmniLight3D = view.get_meta("lamp")
	lamp.light_energy = 0.25 * count + (1.6 if pending else 0.0)


# =============================================================================
# Slugs
# =============================================================================

static func _step_slugs(game, rt: Dictionary, st: Dictionary, delta: float) -> void:
	var player_pos: Vector3 = game.player.global_position if is_instance_valid(game.player) else Vector3(INF, INF, INF)
	var can_take := is_armed(st) and int(st.charges) < CAP
	for id: String in rt.slugs.keys():
		var s: Dictionary = rt.slugs[id]
		if not is_instance_valid(s.node):
			rt.slugs.erase(id)
			continue
		var slug_type: Node3D = s.type
		slug_type.position.y = 0.62 + sin(float(rt.clock) * 2.4 + float(id.hash() % 7)) * 0.06
		slug_type.rotation.y += delta * 1.3
		var full := int(st.charges) >= CAP
		(s.light as OmniLight3D).light_energy = 0.6 if full else 1.6 + sin(float(rt.clock) * 5.0) * 0.4
		(s.ring as Node3D).scale = Vector3.ONE * (1.0 + 0.08 * sin(float(rt.clock) * 3.0))
		if not can_take:
			continue
		var d: Vector3 = player_pos - (s.pos as Vector3)
		if Vector2(d.x, d.z).length() > SLUG_REACH or absf(d.y) > 2.2:
			continue
		st["charges"] = mini(CAP, int(st.charges) + 1)
		if not st.word_slugs.has(id):
			st.word_slugs.append(id)
		var pos: Vector3 = (s.node as Node3D).global_position
		_sfx(game, "pickup", pos, 0.8)
		_sfx(game, "key_turn", pos, 0.9)
		_say(game, "MOLTEN TYPE  ·  %d / %d" % [int(st.charges), CAP], 1.6)
		rt["kick"] = maxf(float(rt.kick), 0.25)
		(s.node as Node3D).queue_free()
		rt.slugs.erase(id)
		can_take = int(st.charges) < CAP


# =============================================================================
# Strikes
# =============================================================================

static func _build_strike(game, rt: Dictionary, entry: Dictionary) -> void:
	var id := int(entry.get("id", 0))
	if rt.strikes.has(id):
		return
	var m: Dictionary = rt.mats
	var point := _a2v(entry.get("point"))
	var normal := _a2v(entry.get("normal"), Vector3.UP).normalized()
	var up := _a2v(entry.get("up"), Vector3.UP)
	var xf := _frame(point, normal, up)
	var node := Node3D.new()
	node.name = "Strike_%d" % id
	rt.holder.add_child(node)
	node.global_transform = Transform3D(xf.basis, point + normal * 0.035)
	var hw := RECT.x * 0.5
	var hh := RECT.y * 0.5
	# Projected rectangle: ruled border, ledger lines and the legible stamp text.
	var rect := Node3D.new()
	rect.name = "rect"
	node.add_child(rect)
	_mesh(rect, "fill", _quad_mesh(RECT), m.fill)
	var bar := 0.07
	_mesh(rect, "rule_top", _box_mesh(Vector3(RECT.x + bar, bar, 0.02)), m.rule, Vector3(0, hh, 0))
	_mesh(rect, "rule_bottom", _box_mesh(Vector3(RECT.x + bar, bar, 0.02)), m.rule, Vector3(0, -hh, 0))
	_mesh(rect, "rule_left", _box_mesh(Vector3(bar, RECT.y, 0.02)), m.rule, Vector3(-hw, 0, 0))
	_mesh(rect, "rule_right", _box_mesh(Vector3(bar, RECT.y, 0.02)), m.rule, Vector3(hw, 0, 0))
	for i in 3:
		var y := -hh + RECT.y * (i + 1) / 4.0
		_mesh(rect, "ledger_%d" % i, _box_mesh(Vector3(RECT.x - 0.3, 0.018, 0.01)), m.rule, Vector3(0, y, 0))
	var label := Label3D.new()
	label.name = "stamp_text"
	label.text = STAMP_TEXT
	label.font_size = 220
	label.pixel_size = 0.0042
	label.outline_size = 28
	label.modulate = COLOR_RULE
	label.outline_modulate = Color(COLOR_INK, 0.9)
	label.position = Vector3(0, 0, 0.03)
	label.double_sided = false
	rect.add_child(label)
	rect.scale = Vector3(0.2, 0.2, 1.0)
	# Press lanes from each corner out along the normal.
	var lanes := Node3D.new()
	lanes.name = "lanes"
	node.add_child(lanes)
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		_mesh(lanes, "lane", _box_mesh(Vector3(0.05, 0.05, 7.0)), m.lane, Vector3(c.x * hw, c.y * hh, 3.5))
	# The platen that strikes perpendicular to the surface.
	var platen := Node3D.new()
	platen.name = "platen"
	platen.position = Vector3(0, 0, 9.0)
	node.add_child(platen)
	_mesh(platen, "block", _box_mesh(Vector3(RECT.x + 0.4, RECT.y + 0.4, 0.9)), m.platen, Vector3(0, 0, 0.45))
	_mesh(platen, "face", _box_mesh(Vector3(RECT.x + 0.1, RECT.y + 0.1, 0.12)), m.brass, Vector3(0, 0, -0.04))
	for i in 3:
		_mesh(platen, "tooth_%d" % i, _box_mesh(Vector3(0.24, 0.5, 0.4)), m.brass, Vector3(-1.4 + i * 1.4, hh + 0.35, 0.45))
	_mesh(platen, "ram", _cyl_mesh(0.42, 6.0), m.iron, Vector3(0, 0, 3.9), Vector3(PI * 0.5, 0, 0))
	platen.scale = Vector3.ONE * 0.6
	# Drawn iron flecks spiralling into the frame.
	var flecks: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	for i in 14:
		var f := _mesh(node, "fleck_%d" % i, _box_mesh(Vector3(0.08, 0.05, 0.12) * rng.randf_range(0.8, 1.8)), m.iron)
		var a := rng.randf_range(0.0, TAU)
		var r := rng.randf_range(2.6, 5.5)
		flecks.append({"node": f, "a": a, "r": r, "z": rng.randf_range(0.6, 2.8), "spin": rng.randf_range(-9.0, 9.0)})
	var light := OmniLight3D.new()
	light.name = "strike_light"
	light.light_color = COLOR_MOLTEN
	light.light_energy = 0.0
	light.omni_range = 9.0
	light.position = Vector3(0, 0, 1.4)
	node.add_child(light)
	rt.strikes[id] = {
		"node": node, "rect": rect, "label": label, "lanes": lanes, "platen": platen,
		"flecks": flecks, "light": light, "hushed": false, "xf": xf,
	}
	_animate_strike(rt.strikes[id], float(entry.get("left", STRIKE_SECONDS)), float(rt.clock))


static func _quad_mesh(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	return q


static func _animate_strike(s: Dictionary, left: float, clock: float) -> void:
	var elapsed := clampf(STRIKE_SECONDS - left, 0.0, STRIKE_SECONDS)
	var draw_t := clampf(elapsed / DRAW_SECONDS, 0.0, 1.0)
	var open := 1.0 - pow(1.0 - clampf(elapsed / 0.16, 0.0, 1.0), 3.0)
	var rect: Node3D = s.rect
	rect.scale = Vector3(lerpf(0.2, 1.0, open), lerpf(0.2, 1.0, open), 1.0)
	var label: Label3D = s.label
	var flicker := 0.85 + 0.15 * sin(clock * 38.0)
	label.modulate = Color(COLOR_RULE, clampf(open * flicker, 0.0, 1.0))
	(s.lanes as Node3D).scale = Vector3(1, 1, clampf(draw_t * 1.4, 0.05, 1.0))
	var platen: Node3D = s.platen
	var z := 0.0
	if left > SLAM_SECONDS:
		# Rise out of the dark and ratchet back while the frame draws.
		z = lerpf(9.0, 6.2, ease(draw_t, 0.4)) + (0.12 * sin(clock * 30.0) if draw_t < 1.0 else 0.0)
	else:
		var slam := 1.0 - left / SLAM_SECONDS
		z = lerpf(6.2, 0.0, slam * slam)
	platen.position.z = z
	platen.scale = Vector3.ONE * lerpf(0.6, 1.0, clampf(elapsed / 0.3, 0.0, 1.0))
	var r := 1.0 - draw_t
	for f: Dictionary in s.flecks:
		var fn: Node3D = f.node
		var a: float = float(f.a) + draw_t * 5.0
		fn.position = Vector3(cos(a) * float(f.r) * r, sin(a) * float(f.r) * r * 0.7, float(f.z) * r + 0.08)
		fn.rotation = Vector3(clock * float(f.spin), clock * float(f.spin) * 0.6, 0)
		fn.visible = draw_t < 0.995
	var light: OmniLight3D = s.light
	# The hush: light dims with the sound before the strike.
	light.light_energy = lerpf(0.4, 3.2, draw_t) if left > HUSH_SECONDS else 0.6


static func _step_strikes(game, rt: Dictionary, st: Dictionary, delta: float) -> void:
	for entry: Variant in st.word_pending.duplicate():
		if not (entry is Dictionary):
			st.word_pending.erase(entry)
			continue
		var id := int(entry.get("id", 0))
		if not rt.strikes.has(id):
			_build_strike(game, rt, entry)
		var s: Dictionary = rt.strikes[id]
		var left := float(entry.get("left", STRIKE_SECONDS)) - delta
		entry["left"] = maxf(0.0, left)
		if left > HUSH_SECONDS:
			_pull(game, entry, delta, clampf((STRIKE_SECONDS - left) / DRAW_SECONDS, 0.0, 1.0))
		elif not bool(s.hushed):
			s["hushed"] = true
			if is_instance_valid(game.audio_3d) and game.audio_3d.has_method("duck_music"):
				game.audio_3d.duck_music(HUSH_SECONDS + 0.3, -38.0)
		if left <= 0.0:
			# Leave st first, so the impact can never apply twice (even if the
			# parent saves from inside _register_stamp).
			st.word_pending.erase(entry)
			_impact(game, rt, st, entry)
			_retire_strike(rt, id)
			continue
		_animate_strike(s, left, float(rt.clock))
	var live := {}
	for e: Variant in st.word_pending:
		if e is Dictionary:
			live[int(e.get("id", 0))] = true
	for id: Variant in rt.strikes.keys():
		if not live.has(int(id)):
			_retire_strike(rt, int(id))


static func _retire_strike(rt: Dictionary, id: int) -> void:
	if not rt.strikes.has(id):
		return
	var s: Dictionary = rt.strikes[id]
	if is_instance_valid(s.node):
		(s.node as Node3D).queue_free()
	rt.strikes.erase(id)


static func _clear_los(game, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK)
	return game.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


static func _is_boss(e: CharacterBody3D, game) -> bool:
	return bool(e.get_meta("boss", false)) or game.bosses.has(e)


static func _is_heavy(e: CharacterBody3D) -> bool:
	return bool(e.get_meta("armored", false)) or HEAVY_KINDS.has(str(e.get_meta("kind", "")))


static func _pull(game, entry: Dictionary, delta: float, t: float) -> void:
	var point := _a2v(entry.point)
	var normal := _a2v(entry.normal, Vector3.UP).normalized()
	var target := point + normal * (0.9 if normal.y < 0.65 else 0.0)
	var lip := point + normal * 0.3
	var strength := PULL_SPEED * (0.55 + 0.45 * t)
	for e: CharacterBody3D in game.enemies.duplicate():
		if not is_instance_valid(e) or _is_boss(e, game):
			continue
		var pos := e.global_position
		if pos.distance_to(target) > PULL_RADIUS:
			continue
		var chest := pos + Vector3.UP * 0.9
		if not _clear_los(game, lip, chest):
			continue  # Solid walls stop the draw.
		var to := target - pos
		to.y = 0.0
		if to.length() < 0.35:
			continue
		var speed := strength * (0.35 if _is_heavy(e) else 1.0)
		e.velocity = Vector3(0, minf(e.velocity.y, 0.0), 0)
		e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 0.12))
		e.set_meta("pending", "")
		e.set_meta("windup", 0.0)
		e.move_and_collide(to.normalized() * minf(speed * delta, to.length()))
	for body: Variant in _loose_iron(game):
		var rb := body as RigidBody3D
		var to := target - rb.global_position
		if to.length() > PULL_RADIUS or to.length() < 0.4:
			continue
		rb.apply_central_impulse(to.normalized() * rb.mass * 9.0 * delta)


static func _loose_iron(game) -> Array:
	var out: Array = []
	for list_name: String in ["pushable_blocks", "breakables"]:
		var list: Variant = game.get(list_name)
		if list is Array:
			for b: Variant in list:
				if is_instance_valid(b) and b is RigidBody3D and not (b as RigidBody3D).freeze and (b as Node).is_inside_tree():
					out.append(b)
	return out


static func _impact(game, rt: Dictionary, st: Dictionary, entry: Dictionary) -> void:
	var point := _a2v(entry.point)
	var normal := _a2v(entry.normal, Vector3.UP).normalized()
	var up := _a2v(entry.up, Vector3.UP)
	var xf := _frame(point, normal, up)
	var inv := xf.affine_inverse()
	var on_floor := normal.y > 0.65
	var lip := point + normal * 0.25
	var figures: Array = []
	var struck := 0
	for e: CharacterBody3D in game.enemies.duplicate():
		if not is_instance_valid(e):
			continue
		var chest := e.global_position + Vector3.UP * 0.9
		var local := inv * chest
		if absf(local.x) > RECT.x * 0.5 + 0.7 or absf(local.y) > RECT.y * 0.5 + 1.1:
			continue
		if local.z < -0.8 or local.z > DEPTH:
			continue
		if not _clear_los(game, lip, chest):
			continue
		struck += 1
		if _is_boss(e, game):
			e.set_meta("weak_point", true)
			e.set_meta("weak_point_time", WEAK_POINT_SECONDS)
			e.set_meta("word_weak_point", true)
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 0.9))
			_hurt_enemy(game, e, BOSS_DAMAGE)
		elif on_floor:
			var out := e.global_position - point
			out.y = 0.0
			out = out.normalized() if out.length() > 0.05 else xf.basis.y
			e.velocity = out * (6.0 if _is_heavy(e) else 9.0) + Vector3.UP * (9.0 if _is_heavy(e) else 13.0)
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 1.6))
			e.set_meta("pending", "")
			e.set_meta("windup", 0.0)
			if _is_heavy(e):
				_shed_armour(e)
			_hurt_enemy(game, e, FLING_DAMAGE, false)
		elif _is_heavy(e):
			_shed_armour(e)
			e.set_meta("stagger", maxf(float(e.get_meta("stagger", 0.0)), 1.4))
			e.velocity = -normal * 4.0
			_hurt_enemy(game, e, HEAVY_DAMAGE)
		else:
			figures.append([snappedf(clampf(local.x, -RECT.x * 0.5, RECT.x * 0.5), 0.01), snappedf(clampf(local.y, -RECT.y * 0.5, RECT.y * 0.5), 0.01), 1.0])
			_hurt_enemy(game, e, CRUSH_DAMAGE)
	for body: Variant in _loose_iron(game):
		var rb := body as RigidBody3D
		var local := inv * rb.global_position
		if absf(local.x) <= RECT.x * 0.5 + 0.5 and absf(local.y) <= RECT.y * 0.5 + 0.5 and local.z > -0.5 and local.z < DEPTH:
			rb.apply_central_impulse((normal * (10.0 if on_floor else -6.0)) * rb.mass)
	var relief := {
		"id": int(entry.id), "point": entry.point, "normal": entry.normal, "up": entry.up,
		"figures": figures, "floor": on_floor,
	}
	st.word_reliefs.append(relief)
	while st.word_reliefs.size() > RELIEF_LIMIT:
		var gone: Variant = st.word_reliefs.pop_front()
		if gone is Dictionary:
			var old: Node = rt.holder.get_node_or_null("Relief_%d" % int(gone.get("id", -1)))
			if old:
				old.queue_free()
	_build_relief(game, rt, relief)
	rt["impacts"] = int(rt.impacts) + 1
	# Restrained flash and shake, scaled for reduced motion.
	var motion := _motion_scale(game)
	var fx := _effects_scale(game)
	game.camera_shake = maxf(float(game.camera_shake), 0.3 * motion)
	game.flash = maxf(float(game.flash), 0.38 * fx)
	game.flash_color = Color(COLOR_BRASS, 1.0)
	game.hitstop_time = maxf(float(game.hitstop_time), 0.06 * motion)
	Visuals.spawn_impact_light(rt.holder, point + normal * 1.2, COLOR_MOLTEN, 7.0 * fx, 14.0, 0.45)
	Visuals.spawn_dust_burst(rt.holder, point + normal * 0.2, normal, "dust", int(entry.id))
	if fx > 0.5:
		Visuals.spawn_dust_burst(rt.holder, point + normal * 0.3, normal, "sparks", int(entry.id) + 1)
	Visuals.spawn_surface_splatter(rt.holder, point, normal, "scorch", 2.6, int(entry.id), true)
	_sfx(game, "impact_deep", point, 0.82)
	_sfx(game, "maul", point, 0.55)
	_sfx(game, "bell_crack", point, 0.62)
	if game.get("noise_events") is Array:
		PhysicsSandbox.emit_noise(game.noise_events, point, 22.0, 2.0)
	if struck >= 3:
		_say(game, "STRUCK FROM THE REGISTER  ×%d" % struck, 1.8)
	if game.has_method("_register_stamp"):
		game._register_stamp(point, normal)


static func _shed_armour(e: CharacterBody3D) -> void:
	e.set_meta("armored", false)
	if e.get_meta("has_shield", false):
		e.set_meta("has_shield", false)
		e.set_meta("shield_hp", 0)
	e.set_meta("word_stripped", true)


static func _hurt_enemy(game, e: CharacterBody3D, amount: int, knockback := true) -> void:
	var dmg := int(round(amount * float(game.get("damage_mult") if game.get("damage_mult") != null else 1.0)))
	if game.has_method("_damage_enemy"):
		game._damage_enemy(e, dmg, knockback)
	else:
		e.set_meta("hp", int(e.get_meta("hp", 0)) - dmg)


# =============================================================================
# Relief left in the masonry
# =============================================================================

static func _build_relief(game, rt: Dictionary, relief: Dictionary) -> void:
	var id := int(relief.get("id", 0))
	if rt.holder.get_node_or_null("Relief_%d" % id):
		return
	var m: Dictionary = rt.mats
	var point := _a2v(relief.get("point"))
	var normal := _a2v(relief.get("normal"), Vector3.UP).normalized()
	var xf := _frame(point, normal, _a2v(relief.get("up"), Vector3.UP))
	var node := Node3D.new()
	node.name = "Relief_%d" % id
	rt.holder.add_child(node)
	node.global_transform = Transform3D(xf.basis, point + normal * 0.01)
	var hw := RECT.x * 0.5
	var hh := RECT.y * 0.5
	# Sunken border of the impression.
	for spec: Array in [[Vector3(0, hh, 0.04), Vector3(RECT.x + 0.2, 0.14, 0.08)], [Vector3(0, -hh, 0.04), Vector3(RECT.x + 0.2, 0.14, 0.08)],
			[Vector3(-hw, 0, 0.04), Vector3(0.14, RECT.y, 0.08)], [Vector3(hw, 0, 0.04), Vector3(0.14, RECT.y, 0.08)]]:
		_mesh(node, "edge", _box_mesh(spec[1]), m.relief_deep, spec[0])
	var plate := _mesh(node, "plate", _box_mesh(Vector3(RECT.x, RECT.y, 0.03)), m.relief, Vector3(0, 0, 0.015))
	plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var text := Label3D.new()
	text.name = "engraving"
	text.text = STAMP_TEXT
	text.font_size = 160
	text.pixel_size = 0.004
	text.outline_size = 0
	text.modulate = Color(COLOR_INK, 0.75)
	text.position = Vector3(0, hh - 0.42, 0.035)
	text.double_sided = false
	text.shaded = true
	node.add_child(text)
	# Embossed figures: the crowd pressed flat into the stone.
	var figures: Variant = relief.get("figures", [])
	if figures is Array:
		for i in figures.size():
			var f: Variant = figures[i]
			if not (f is Array) or f.size() < 2:
				continue
			var fx := float(f[0])
			var fy := clampf(float(f[1]) - 0.2, -hh + 0.7, hh - 0.9)
			var fig := Node3D.new()
			fig.name = "figure_%d" % i
			fig.position = Vector3(fx, fy, 0.03)
			fig.rotation.z = sin(float(i) * 2.3) * 0.35
			node.add_child(fig)
			var torso := CapsuleMesh.new()
			torso.radius = 0.26
			torso.height = 1.15
			var t := _mesh(fig, "torso", torso, m.relief, Vector3.ZERO)
			t.scale = Vector3(1.0, 1.0, 0.22)
			var head := SphereMesh.new()
			head.radius = 0.19
			head.height = 0.38
			var h := _mesh(fig, "head", head, m.relief, Vector3(0, 0.74, 0))
			h.scale = Vector3(1.0, 1.0, 0.25)
			for side in [-1.0, 1.0]:
				var arm := CapsuleMesh.new()
				arm.radius = 0.08
				arm.height = 0.8
				var a := _mesh(fig, "arm", arm, m.relief, Vector3(side * 0.36, 0.15, 0), Vector3(0, 0, side * 0.9))
				a.scale = Vector3(1.0, 1.0, 0.3)
			for mi in fig.get_children():
				(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


# =============================================================================
# Helpers
# =============================================================================

static func _sfx(game, sname: String, pos: Vector3, pitch := 1.0) -> void:
	if game.has_method("_sound_at"):
		game._sound_at(sname, pos, pitch)


static func _say(game, text: String, seconds: float) -> void:
	if game.has_method("_message") and game.get("labels") is Dictionary and game.labels.has("message"):
		game._message(text, seconds)
