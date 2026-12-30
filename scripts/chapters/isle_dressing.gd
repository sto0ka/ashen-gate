extends RefCounted

## Castle walls, shuttered houses and grasses for the Isle of Two Blades.
## Everything here is flush with something solid or too soft to stop a player.
const L = preload("res://scripts/level_builder.gd")
const Foliage = preload("res://scripts/foliage.gd")
const Forge = preload("res://scripts/chapters/isle_forge.gd")
const Village = preload("res://scripts/chapters/isle_village.gd")
const Witness = preload("res://scripts/chapters/isle_witness.gd")


static func build(game, root: Node3D) -> void:
	var m: Dictionary = game.mats
	var parts := {"plaster": [], "post": [], "tile": [], "stone": [], "paper": []}
	# The House of Ash stands behind a castle wall: dressed stone, then plaster between posts.
	_wall(parts, Vector2(14.25, -26), Vector2(14.25, 10), 5.6, Forge.WALL_H, 3.0)
	_wall(parts, Vector2(14, -25.75), Vector2(56, -25.75), 5.6, Forge.WALL_H, 3.0)
	_wall(parts, Vector2(14, 9.75), Vector2(56, 9.75), 5.6, Forge.WALL_H, 3.0)
	_wall(parts, Vector2(55.75, -26), Vector2(55.75, 10), 5.6, Forge.WALL_H, 3.0)
	# The village only has a coping, and the meadow a low garden wall.
	for run: Array in [[Vector2(-55.75, 12), Vector2(-55.75, 48)], [Vector2(-56, 12.25), Vector2(-14, 12.25)], [Vector2(-56, 47.75), Vector2(-14, 47.75)], [Vector2(-14.25, 12), Vector2(-14.25, 48)]]:
		_wall(parts, run[0], run[1], Village.WALL_H, Village.WALL_H, 6.0)
	for run: Array in [[Vector2(-21.7, -76), Vector2(-21.7, -32)], [Vector2(21.7, -76), Vector2(21.7, -32)], [Vector2(-22, -32.3), Vector2(-4, -32.3)], [Vector2(4, -32.3), Vector2(22, -32.3)]]:
		_wall(parts, run[0], run[1], 1.7, 4.6, 3.0)
	_house(parts, Vector3(-28, 0, 22), Vector3(5, 3, 5), 2)
	_house(parts, Vector3(-40, 0, 34), Vector3(5, 3, 5), 3)
	_house(parts, Vector3(-44, 0, 24), Vector3(2.4, 2.4, 3), 0)
	_house(parts, Vector3(-46, 0, 18), Vector3(8.4, 3, 7.4), -1)

	var plaster := tinted(m.stone, Color(1.42, 1.34, 1.18))
	var block := BoxMesh.new()
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("e9dcbc")
	paper.emission_enabled = true
	paper.emission = Color("ffcf8c")
	paper.emission_energy_multiplier = .32
	_batch(root, "isle_plaster", block, plaster, parts.plaster, false)
	_batch(root, "isle_posts", block, tinted(m.timber, Color("6d5c52")), parts.post, true)
	_batch(root, "isle_tiles", block, tinted(m.basalt, Color("8b97a3")), parts.tile, true)
	_batch(root, "isle_footings", block, m.stone, parts.stone, false)
	_batch(root, "isle_paper", block, paper, parts.paper, false)
	_meadow(root)


## A chapter's own shade of a shared surface.
static func tinted(source: StandardMaterial3D, shade: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = source.duplicate()
	mat.albedo_color = shade
	return mat


## Combed straw: the timber grain without its plank joints.
static func thatch(source: StandardMaterial3D) -> StandardMaterial3D:
	var mat := tinted(source, Color(2.1, 1.62, .92))
	mat.remove_meta(&"surface_kind")
	mat.uv1_scale = Vector3(.9, .9, .9)
	mat.roughness = .96
	return mat


static func _batch(root: Node3D, label: String, mesh: Mesh, mat: Material, list: Array, shadow: bool) -> void:
	var frames: Array[Transform3D] = []
	frames.assign(list)
	var batch := L.instances(root, label, mesh, mat, frames)
	if not shadow:
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _add(list: Array, pos: Vector3, size: Vector3, turn := Basis.IDENTITY) -> void:
	list.append(Transform3D(turn * Basis.from_scale(size), pos))


static func _wall(parts: Dictionary, a: Vector2, b: Vector2, foot: float, top: float, bay: float) -> void:
	var length := a.distance_to(b)
	var mid := (a + b) * .5
	var turn := Basis(Vector3.UP, -(b - a).angle())
	var at := func(along: float, up: float) -> Vector3:
		var p := a.lerp(b, along / length)
		return Vector3(p.x, up, p.y)
	if top > foot:
		_add(parts.plaster, Vector3(mid.x, (foot + top) * .5, mid.y), Vector3(length - .03, top - foot, .64), turn)
		_add(parts.post, Vector3(mid.x, foot, mid.y), Vector3(length + .03, .24, .78), turn)
		_add(parts.post, Vector3(mid.x, foot + (top - foot) * .56, mid.y), Vector3(length + .03, .13, .70), turn)
		var bays := maxi(1, roundi(length / bay))
		for i in bays + 1:
			_add(parts.post, at.call(clampf(length * i / bays, .14, length - .14), (foot + top) * .5), Vector3(.22, top - foot, .74), turn)
	# Two courses of tile under a ridge, with rolled ends along the eaves.
	_add(parts.tile, Vector3(mid.x, top + .07, mid.y), Vector3(length, .14, 1.30), turn)
	_add(parts.tile, Vector3(mid.x, top + .21, mid.y), Vector3(length, .16, .86), turn)
	_add(parts.tile, Vector3(mid.x, top + .39, mid.y), Vector3(length, .24, .34), turn)
	for i in int(length / .8):
		_add(parts.tile, at.call(.4 + i * .8, top + .14), Vector3(.13, .13, 1.36), turn)


# `door` is the side with a sliding door: 0 east, 1 south, 2 west, 3 north, or none.
static func _house(parts: Dictionary, foot: Vector3, size: Vector3, door: int) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add(parts.post, foot + Vector3(sx * size.x * .5, size.y * .5, sz * size.z * .5), Vector3(.24, size.y, .24))
	for side in 4:
		var turn := Basis(Vector3.UP, side * -PI * .5)
		var deep := size.x * .5 if side % 2 == 0 else size.z * .5
		var wide := size.z if side % 2 == 0 else size.x
		var put := func(list: Array, along: float, up: float, out: float, w: float, h: float, d: float) -> void:
			_add(list, foot + turn * Vector3(deep + out, up, along), Vector3(d, h, w), turn)
		if door < 0 and side == 3:
			continue
		put.call(parts.stone, 0.0, .14, .03, wide + .12, .28, .16)
		put.call(parts.post, 0.0, size.y - .12, .04, wide, .2, .14)
		if door < 0:
			put.call(parts.post, 0.0, 1.5, .04, wide, .12, .10)
			continue
		var is_door := side == door
		var w := 1.5 if is_door else minf(1.7, wide * .55)
		var h := 2.0 if is_door else 1.0
		var y := 1.28 if is_door else 1.62
		put.call(parts.paper, 0.0, y, .02, w, h, .06)
		for j in 5:
			put.call(parts.post, (j - 2) * w * .25, y, .05, .05 if j % 4 else .10, h + .1, .08)
		for j in 4:
			put.call(parts.post, 0.0, y + (j - 1.5) * h / 3.0, .05, w + .1, .04 if j % 3 else .09, .07)


static func _meadow(root: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1850
	var tufts: Array[Transform3D] = []
	while tufts.size() < 1100:
		var p := Vector3(rng.randf_range(-21.2, 21.2), 0, rng.randf_range(-75.2, -33))
		# The duelling ring, the stones and the way in stay clear.
		if p.distance_to(Witness.ARENA_CENTER) < 12.6 or p.distance_to(Witness.SITE) < 3.4 or p.distance_to(Witness.MEMORIAL) < 2.4 or (absf(p.x) < 3.0 and p.z > -38):
			continue
		# Grass drifts together, thinner near the ring.
		if sin(p.x * .45 + 1.3) * cos(p.z * .37) + rng.randf_range(-.6, .8) < .05:
			continue
		var tall := rng.randf_range(.26, .62)
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(.75, tall, .75)), p))
	var grass := Foliage.reed_material()
	grass.set_shader_parameter("stalk", Color("3b4422"))
	grass.set_shader_parameter("blade", Color("8a8a45"))
	grass.set_shader_parameter("plume", Color("c9b483"))
	# Each strip of meadow is drawn only from nearby, never from the far side of the isle.
	for strip in 4:
		var part := tufts.filter(func(t: Transform3D) -> bool: return int((t.origin.z + 76.0) / 11.0) == strip)
		_batch(root, "witness_grass", Foliage.reed_clump(2, 5, 2), grass, part, false)
		root.get_child(-1).visibility_range_end = 52.0
