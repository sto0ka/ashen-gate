extends RefCounted

## What the player picks up: cut crystals held in brass wire, and a stoppered flask.
## Everything is centred on the origin, because pickups turn and bob about it.
const Bells = preload("res://scripts/bells.gd")
const Fittings = preload("res://scripts/fittings.gd")
const TINTS := {"mana": Color("45d8ee"), "green": Color("3fd47c")}
static var _looks := {}


## What a found place gives back, once. Whoever is whole already takes a flask away instead,
## so that nobody loses the find by coming in good health.
static func restore(game, health: bool, blue: bool, green := false) -> void:
	var needed: bool = health and game.hp < game.max_hp or blue and game.mana < game.max_mana \
		or green and game.green_mana < game.max_mana
	if health:
		game.hp = maxi(game.hp, game.max_hp)
	if blue:
		game.mana = maxi(game.mana, game.max_mana)
	if green:
		game.green_mana = maxi(game.green_mana, game.max_mana)
	if not needed and game.flasks < 5:
		game.flasks += 1
		game._message("NOTHING TO MEND  •  +1 FLASK", 4.0)
	game._refresh_hud_numbers()


static func build(parent: Node3D, kind: String, mats: Dictionary, flask_glass: Material = null) -> Node3D:
	var holder := Node3D.new()
	holder.name = "supply_" + kind
	parent.add_child(holder)
	if kind == "flask":
		_flask(holder, mats, flask_glass)
	else:
		_crystal(holder, kind, mats)
	return holder


static func _show(holder: Node3D, label: String, mesh: Mesh, mat: Material) -> void:
	var look := MeshInstance3D.new()
	look.name = label
	look.mesh = mesh
	look.material_override = mat
	look.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(look)


static func _crystal(holder: Node3D, kind: String, mats: Dictionary) -> void:
	if not _looks.has(kind):
		var glint := ShaderMaterial.new()
		glint.shader = preload("res://shaders/ward_crystal.gdshader")
		glint.set_shader_parameter("tint", TINTS[kind])
		glint.set_shader_parameter("strength", 1.7)
		glint.set_shader_parameter("grain", 2.4)
		_looks[kind] = glint
	if not _looks.has(kind + "_cut"):
		# Mana is one tall point with two small ones; the green stone is squat and doubled.
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		if kind == "mana":
			Bells._shard(out, Vector3(0, -.12, 0), Vector3(.02, .42, 0), .15)
			Bells._shard(out, Vector3(0, .02, 0), Vector3(-.01, -.40, .01), .15)
			Bells._shard(out, Vector3(.08, -.14, .03), Vector3(.21, .20, .06), .075)
			Bells._shard(out, Vector3(-.08, -.12, -.03), Vector3(-.19, .12, -.09), .065)
		else:
			Bells._shard(out, Vector3(0, -.10, 0), Vector3(0, .32, .01), .19)
			Bells._shard(out, Vector3(0, .06, 0), Vector3(.01, -.32, 0), .19)
		_looks[kind + "_cut"] = out.commit()
	_show(holder, "gem", _looks[kind + "_cut"], _looks[kind])
	if not _looks.has("cage"):
		var f := Fittings.new()
		f.hoop("brass", Vector3(0, -.03, 0), .235, .035, .02, 18)
		for i in 3:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
			var line: Array[Vector3] = [way * .235 + Vector3.UP * -.03, way * .20 + Vector3.UP * -.22, way * .06 + Vector3.UP * -.37, Vector3(0, -.44, 0)]
			for k in 3:
				f.rod("brass", line[k], line[k + 1], .013, 5)
			f.rod("brass", way * .235 + Vector3.UP * -.03, way * .19 + Vector3.UP * .12, .012, 5, Color.WHITE, .004)
		f.rod("brass", Vector3(0, -.47, 0), Vector3(0, -.42, 0), .03, 8)
		var scrap := Node3D.new()
		for piece: MeshInstance3D in f.build(scrap, mats, "cage"):
			_looks.cage = piece.mesh
		scrap.free()
	_show(holder, "cage", _looks.cage, mats.brass)


static func _flask(holder: Node3D, mats: Dictionary, glass: Material) -> void:
	if not _looks.has("bottle"):
		var out := SurfaceTool.new()
		out.begin(Mesh.PRIMITIVE_TRIANGLES)
		var side: Array[Vector2] = [Vector2(.0, .0), Vector2(.14, .0), Vector2(.185, .05), Vector2(.205, .18), Vector2(.20, .36), Vector2(.165, .52), Vector2(.09, .64), Vector2(.066, .70), Vector2(.066, .86)]
		Bells._turn(out, side, Vector2(1, .66), 18, false)
		_looks.bottle = out.commit()
		var f := Fittings.new()
		f.hoop("brass", Vector3(0, .115, 0), .078, .035, .022, 14)
		f.hoop("brass", Vector3(0, -.10, 0), .205, .03, .014, 20)
		f.hoop("brass", Vector3(0, -.325, 0), .15, .03, .03, 18)
		for i in 3:
			var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 3.0)
			f.rod("brass", way * .208 + Vector3.UP * -.10, way * .16 + Vector3.UP * -.31, .011, 5)
			f.rod("brass", way * .208 + Vector3.UP * -.10, way * .172 + Vector3.UP * .01, .011, 5)
			f.rod("brass", way * .172 + Vector3.UP * .01, way * .078 + Vector3.UP * .10, .011, 5)
		f.rod("brass", Vector3(0, .30, 0), Vector3(0, .315, 0), .05, 10)
		var scrap := Node3D.new()
		for piece: MeshInstance3D in f.build(scrap, mats, "mount"):
			_looks.mount = piece.mesh
		scrap.free()
		var cork := CylinderMesh.new()
		cork.top_radius = .056
		cork.bottom_radius = .048
		cork.height = .13
		cork.radial_segments = 10
		cork.rings = 1
		_looks.cork = cork
		var red := StandardMaterial3D.new()
		red.albedo_color = Color("6e1512")
		red.roughness = .24
		red.emission_enabled = true
		red.emission = Color("a8200f")
		red.emission_energy_multiplier = .2
		red.rim_enabled = true
		red.rim = .5
		red.rim_tint = .3
		_looks.red = red
	_show(holder, "bottle", _looks.bottle, glass if glass else _looks.red)
	_show(holder, "mount", _looks.mount, mats.brass)
	_show(holder, "cork", _looks.cork, mats.timber)
	(holder.get_child(-1) as Node3D).position.y = .25
