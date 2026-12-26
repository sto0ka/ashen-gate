extends RefCounted

## Chapter XV's own finish: shop fronts and slate roofs, the ward's lamps and washing, the
## arsenal's racks, and a courtroom with real pews. Nothing here collides or is read by the rules.
const Fittings = preload("res://scripts/fittings.gd")
const L = preload("res://scripts/level_builder.gd")
const Skins = preload("res://scripts/chapters/flesh_dressing.gd")
const HAZE := preload("res://shaders/watch_haze.gdshader")
const LINEN := ["8c8577", "6f7480", "7d5f52", "9a927f", "5d6a66"]


static func build(game, root: Node3D) -> void:
	var gm: Dictionary = game.mats
	var kit := gm.duplicate()
	kit.paint = Fittings.paint()
	for spec: Array in [["warm", gm.timber], ["ashlar", gm.stone], ["slate", gm.dark]]:
		kit[spec[0]] = spec[1].duplicate()
		kit[spec[0]].vertex_color_use_as_albedo = true
	kit.slate.albedo_color = Color("8e93a6")
	kit.lit = _glow(Color("ffbb66"), 1.5)
	kit.moon = _glow(Color("6f92c4"), .55)
	_masonry(root, gm)
	_square(root, kit)
	_ward(root, kit)
	_arsenal(root, kit)
	_court(root, kit)


static func _glow(color: Color, strength: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color.darkened(.5)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = strength
	return mat


## The great dark walls were one flat blue. Each quarter gets courses of its own colour.
static func _masonry(root: Node3D, gm: Dictionary) -> void:
	var looks := {}
	for spec: Array in [["square", "94807a"], ["ward", "857a78"], ["arsenal", "8b8d92"], ["court", "8f867c"]]:
		var look: StandardMaterial3D = gm.dark.duplicate()
		look.albedo_color = Color(spec[1])
		looks[spec[0]] = look
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override not in [gm.basalt, gm.dark] or not visual.mesh is BoxMesh:
			continue
		var size := (visual.mesh as BoxMesh).size
		if maxf(size.x, size.z) < 3.0 or size.y < 1.0 and size.x * size.z < 200.0:
			continue
		var at := visual.global_position
		visual.material_override = looks.court if at.z < -15.9 else looks.ward if at.x < -11.95 else looks.arsenal if at.x > 11.95 else looks.square


static func _hide(root: Node, label: String) -> Array[Node]:
	var found := root.find_children(label, "Node3D", true, false)
	for node: Node3D in found:
		for visual: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			visual.visible = false
	return found


static func _named(root: Node, label: String) -> Array[Node]:
	# Duplicate names are renamed by the engine, so the first one stands in for its size and place.
	return root.find_children(label, "", true, false)


## A pointed window: jambs, arch, mullion and bars round a pane of glass.
static func _lancet(f: Fittings, glass: String, foot: Vector3, out: Vector3, wide: float, tall: float, trim := "ashlar", tint := Color(.75, .74, .74)) -> void:
	var u := Vector3.UP.cross(out).normalized()
	var turn := Basis(u, Vector3.UP, out)
	var spring := tall * .66
	f.box(glass, foot + Vector3.UP * spring * .5 + out * .02, Vector3(wide, spring, .03), turn)
	for i in 5:
		var low := float(i) / 5.0
		f.box(glass, foot + Vector3.UP * (spring + (tall - spring) * (low + .1)) + out * .02, Vector3(wide * sqrt(1.0 - pow(low + .1, 1.6)), (tall - spring) * .205, .03), turn)
	for side: float in [-1.0, 1.0]:
		f.box(trim, foot + u * side * (wide * .5 + .06) + Vector3.UP * spring * .5 + out * .06, Vector3(.16, spring, .2), turn, tint)
		var last := foot + u * side * (wide * .5 + .06) + Vector3.UP * spring
		for i in 5:
			var up := (i + 1) / 5.0
			var next := foot + u * side * (wide * .5 + .06) * sqrt(maxf(0.0, 1.0 - pow(up, 1.6))) + Vector3.UP * (spring + (tall - spring) * up)
			f.rod(trim, last + out * .06, next + out * .06, .1, 5, tint)
			last = next
	f.rod("iron", foot + out * .06, foot + Vector3.UP * tall * .97 + out * .06, .028, 4)
	for i in 5:
		var y := spring * (i + .5) / 5.0
		f.rod("iron", foot - u * wide * .5 + Vector3.UP * y + out * .06, foot + u * wide * .5 + Vector3.UP * y + out * .06, .018, 4)
	f.box(trim, foot - Vector3.UP * .1 + out * .1, Vector3(wide + .5, .18, .32), turn, tint)


## An iron lantern frame around a flame that is already there.
static func _cage(f: Fittings, foot: Vector3, wide: float, tall: float) -> void:
	for i in 4:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, PI * .25 + PI * .5 * i)
		f.rod("iron", foot + way * wide * .52, foot + way * wide * .72 + Vector3.UP * tall, .022, 4)
	f.rod("iron", foot - Vector3.UP * .1, foot + Vector3.UP * .03, wide * .36, 8, Color.WHITE, wide * .6)
	f.rod("iron", foot + Vector3.UP * tall, foot + Vector3.UP * (tall + .06), wide * .86, 8)
	f.rod("iron", foot + Vector3.UP * (tall + .06), foot + Vector3.UP * (tall + .3), wide * .78, 8, Color.WHITE, wide * .16)
	f.rod("brass", foot + Vector3.UP * (tall + .3), foot + Vector3.UP * (tall + .46), .045, 6, Color.WHITE, .008)


# --- Toll street -----------------------------------------------------------------

## A shuttered shop: pilasters, a painted fascia, slats, and light leaking out underneath.
static func _shop(f: Fittings, foot: Vector3, out: Vector3, wide: float, dye: Color) -> void:
	var u := Vector3.UP.cross(out).normalized()
	var turn := Basis(u, Vector3.UP, out)
	f.box("warm", foot + Vector3.UP * 1.6, Vector3(wide, 3.2, .1), turn, Color(.3, .28, .28))
	for side: float in [-1.0, 1.0]:
		f.box("paint", foot + u * side * wide * .5 + Vector3.UP * 1.6 + out * .08, Vector3(.3, 3.2, .24), turn, dye)
		f.box("paint", foot + u * side * wide * .5 + Vector3.UP * 3.05 + out * .14, Vector3(.38, .42, .36), turn, dye.lightened(.08))
		f.box("ashlar", foot + u * side * wide * .5 + Vector3.UP * .2 + out * .1, Vector3(.38, .4, .34), turn, Color(.6, .6, .6))
	f.box("paint", foot + Vector3.UP * 3.05 + out * .1, Vector3(wide, .5, .2), turn, dye.darkened(.2))
	f.box("paint", foot + Vector3.UP * 3.36 + out * .22, Vector3(wide + .7, .12, .5), turn, dye.lightened(.05))
	for i in 9:
		f.box("paint", foot + Vector3.UP * (1.02 + i * .2) + out * .1 - u * wide * .16, Vector3(wide * .58, .17, .05), turn * Basis(Vector3.RIGHT, -.18), dye.darkened(.38))
	f.box("lit", foot + Vector3.UP * .88 + out * .07 - u * wide * .16, Vector3(wide * .56, .035, .02), turn)
	f.box("paint", foot + Vector3.UP * .45 + out * .1 - u * wide * .16, Vector3(wide * .6, .8, .1), turn, dye.darkened(.15))
	# The door, its fanlight, and the step in front.
	f.box("paint", foot + Vector3.UP * 1.15 + out * .09 + u * wide * .32, Vector3(.86, 2.2, .06), turn, dye.darkened(.3))
	for y: float in [.62, 1.66]:
		f.box("paint", foot + Vector3.UP * y + out * .13 + u * wide * .32, Vector3(.6, .74, .03), turn, dye.darkened(.12))
	f.box("lit", foot + Vector3.UP * 2.52 + out * .08 + u * wide * .32, Vector3(.8, .3, .03), turn)
	f.rod("brass", foot + Vector3.UP * 1.12 + out * .12 + u * wide * .22, foot + Vector3.UP * 1.12 + out * .2 + u * wide * .22, .04, 7)
	f.box("ashlar", foot + Vector3.UP * .07 + out * .3 + u * wide * .32, Vector3(1.2, .14, .5), turn, Color(.7, .7, .7))


static func _square(root: Node3D, kit: Dictionary) -> void:
	var f := Fittings.new()
	for side: float in [-1.0, 1.0]:
		var out := Vector3(-side, 0, 0)
		var x := side * 11.68
		_shop(f, Vector3(x, 0, -12.5), out, 3.6, Color("3f5a55") if side < 0 else Color("6b3f38"))
		_shop(f, Vector3(x, 0, 34.6), out, 3.8, Color("5a4a32") if side < 0 else Color("3c4a63"))
		# Storeys: a string course, a bracketed cornice, and heads over the windows.
		for span: Vector2 in [Vector2(-16, -3.6), Vector2(3.6, 37.7)]:
			var long := span.y - span.x
			var mid := (span.x + span.y) * .5
			for row: Vector2 in [Vector2(4.75, .16), Vector2(9.0, .22), Vector2(9.24, .34)]:
				if side > 0 and row.x < 5.0 and mid > 0:
					continue
				f.box("ashlar", Vector3(x - side * row.y * .5, row.x, mid), Vector3(row.y, .2, long), Basis.IDENTITY, Color(.66, .62, .6))
			for i in int(long / 1.1):
				f.box("ashlar", Vector3(x - side * .12, 8.8, span.x + .6 + i * 1.1), Vector3(.24, .24, .2), Basis.IDENTITY, Color(.6, .56, .54))
		for z: float in [-13.0, -8.0, 6.0, 11.0, 18.0, 23.0, 28.0, 33.0, 36.0]:
			for y: float in [5.8, 8.2]:
				if z + 1.05 > 37 or y > 8 and false:
					continue
				var at := Vector3(side * 11.5, y, z + 1.05)
				for i: float in [-1.0, 1.0]:
					f.box("warm", at + Vector3(-side * .02, 0, i * .98), Vector3(.07, 1.5, .46), Basis(Vector3.UP, i * side * .22), Color(.42, .5, .5))
					for k in 5:
						f.box("warm", at + Vector3(-side * .06, -.56 + k * .28, i * .98), Vector3(.05, .06, .38), Basis(Vector3.UP, i * side * .22), Color(.3, .36, .37))
				f.box("ashlar", at + Vector3(-side * .04, .9, 0), Vector3(.34, .16, 1.9), Basis.IDENTITY, Color(.68, .64, .62))
				f.rod("iron", at + Vector3(-side * .1, 0, -.02), at + Vector3(-side * .1, 0, .02), .02, 4)
		# The court's front: lancets either side of the gate and pinnacles over them.
		for x2: float in [4.9, 7.4, 9.9]:
			_lancet(f, "moon" if x2 != 7.4 else "lit", Vector3(side * x2, 5.2, -15.58), Vector3.BACK, 1.1, 4.4)
			_lancet(f, "slate", Vector3(side * x2, .9, -15.58), Vector3.BACK, 1.1, 3.3)
			f.pinnacle("ashlar", Vector3(side * (x2 - 1.25), 11.9, -15.7), .5, 2.6)
		f.box("ashlar", Vector3(side * 7.7, 4.8, -15.5), Vector3(8.2, .22, .3), Basis.IDENTITY, Color(.7, .68, .66))
		f.box("ashlar", Vector3(side * 7.7, 11.7, -15.5), Vector3(8.4, .36, .44), Basis.IDENTITY, Color(.7, .68, .66))
		# Spikes and wire along the cordon.
		f.box("iron", Vector3(side * 7, 3.8, 15.5), Vector3(9.9, .07, .3))
		for i in 25:
			var spike := Vector3(side * (2.15 + i * .4), 3.8, 15.5)
			f.rod("iron", spike, spike + Vector3(0, .5, .12), .03, 4, Color.WHITE, .004)
		for i in 5:
			var post := Vector3(side * (2.6 + i * 2.1), 0, 15.79)
			f.box("ashlar", post + Vector3.UP * 1.8, Vector3(.5, 3.6, .1), Basis.IDENTITY, Color(.68, .68, .7))
			f.box("ashlar", post + Vector3(0, .22, .04), Vector3(.62, .44, .16), Basis.IDENTITY, Color(.6, .6, .62))
	# Under the taproom roof: joists, a lit counter back and casks on the wall.
	for i in 11:
		f.box("warm", Vector3(-8.4, 3.68, 20.5 + i * 1.1), Vector3(7.1, .24, .16), Basis.IDENTITY, Color(.62, .55, .52))
	f.box("warm", Vector3(-4.86, 3.72, 26), Vector3(.14, .5, 12.1), Basis.IDENTITY, Color(.5, .44, .42))
	for i in 24:
		f.box("warm", Vector3(-4.84, 3.36, 20.25 + i * .5), Vector3(.05, .3, .42), Basis(Vector3.RIGHT, PI * .25), Color(.55, .3, .26))
	for i in 5:
		var keg := Vector3(-11.35, 1.0 + (i % 2) * .95, 29.2 + i * .52 * 2)
		f.rod("warm", keg - Vector3(.3, 0, 0), keg + Vector3(.42, 0, 0), .42, 12, Color(.74, .6, .52))
		f.rod("iron", keg + Vector3(.2, 0, 0), keg + Vector3(.28, 0, 0), .435, 12)
		f.rod("brass", keg + Vector3(.42, -.18, 0), keg + Vector3(.56, -.18, 0), .03, 5)
	var bar := Vector3(-6.6, 0, 25.3)
	f.box("warm", bar + Vector3(0, 1.02, 0), Vector3(2.5, .08, 1.24), Basis.IDENTITY, Color(.7, .58, .52))
	for i in 4:
		for z: float in [-.52, .52]:
			f.box("warm", bar + Vector3(-.81 + i * .54, .52, z), Vector3(.44, .72, .05), Basis.IDENTITY, Color(.56, .46, .43))
	for z: float in [-.62, .62]:
		f.rod("brass", bar + Vector3(-1.1, .16, z), bar + Vector3(1.1, .16, z), .03, 6)
	for i in 3:
		var pump := bar + Vector3(.55 + i * .17, 1.05, -.36)
		f.rod("brass", pump, pump + Vector3.UP * .3, .025, 6)
		f.rod("warm", pump + Vector3.UP * .3, pump + Vector3.UP * .52, .035, 6, Color(.6, .3, .24), .025)
	# The guard's booth gets a roof, a lamp-black inside and a half door.
	var booth := Vector3(3.74, 0, 17.9)
	f.box("paint", booth + Vector3(-.51, 1.1, 0), Vector3(.03, 1.5, .8), Basis.IDENTITY, Color(.05, .05, .06))
	f.box("warm", booth + Vector3(-.54, .45, 0), Vector3(.05, .86, .86), Basis.IDENTITY, Color(.42, .5, .56))
	for lean: float in [-1.0, 1.0]:
		f.box("slate", booth + Vector3(0, 2.2, lean * .36), Vector3(1.36, .07, .92), Basis(Vector3.RIGHT, lean * .52))
		for z: float in [-.5, .5]:
			f.box("warm", booth + Vector3(lean * .52, 1, z), Vector3(.09, 2.04, .1), Basis.IDENTITY, Color(.6, .54, .5))
	f.rod("brass", booth + Vector3(0, 2.4, 0), booth + Vector3(0, 2.72, 0), .05, 6, Color.WHITE, .01)
	# The gas box: feet, a gauge, and the main it feeds from.
	var gas := Vector3(-4.3, 0, -7.4)
	f.box("iron", gas + Vector3(0, 1.58, 0), Vector3(1.2, .1, .8))
	f.box("iron", gas + Vector3(0, .07, 0), Vector3(1.22, .14, .82))
	for side: float in [-1.0, 1.0]:
		for y: float in [.3, .75, 1.38]:
			f.rivet("brass", gas + Vector3(side * .47, y, .34), Vector3.BACK, .035)
		f.box("brass", gas + Vector3(side * .47, .78, .345), Vector3(.03, 1.36, .02))
	f.rod("brass", gas + Vector3(-.3, .8, .34), gas + Vector3(-.3, .8, .4), .14, 12)
	f.rod("paint", gas + Vector3(-.3, .8, .4), gas + Vector3(-.3, .8, .41), .11, 12, Color("cfc6ae"))
	f.rod("iron", gas + Vector3(-.3, .8, .415), gas + Vector3(-.23, .87, .415), .01, 4)
	f.pipe("copper", [gas + Vector3(.7, .02, 0), gas + Vector3(.7, .9, 0), gas + Vector3(.5, .9, 0)], .07)
	f.pipe("copper", [gas + Vector3(-.5, 1.1, -.1), gas + Vector3(-.8, 1.1, -.1), gas + Vector3(-.8, .02, -.1)], .05)
	# Ferry and bindery: plank doors with straps, and a row of lit panes above.
	for side: float in [-1.0, 1.0]:
		var door := Vector3(side * 11.3, 0, -7.4)
		for i in 9:
			f.box("warm", door + Vector3(0, 1.3, -2 + i * .5), Vector3(.05, 2.5, .47), Basis.IDENTITY, Color(.55, .46, .42) if i % 2 else Color(.48, .4, .38))
		for y: float in [.5, 2.1]:
			f.box("iron", door + Vector3(-side * .04, y, 0), Vector3(.04, .12, 4.1))
		for i in 6:
			f.box("lit", door + Vector3(-side * .02, 2.86, -1.75 + i * .7), Vector3(.04, .4, .58))
		f.box("iron", door + Vector3(-side * .05, 1.3, 0), Vector3(.04, 2.5, .07))
		f.rod("brass", door + Vector3(-side * .05, 1.2, .2), door + Vector3(-side * .13, 1.2, .2), .06, 8)
		for z: float in [-2.2, 2.2]:
			f.rod("iron", door + Vector3(-side * .2, 2.6, z), door + Vector3(-side * 1.5, 1.95 + 1.5, z), .035, 5)
	f.build(root, kit, "watch_street")
	# Whatever opens carries its own ironwork.
	var rt: Dictionary = root.get_meta("watch_square")
	var gate := Fittings.new()
	for z: float in [-1.0, 1.0]:
		for x: float in [-1.9, 1.9]:
			gate.box("iron", Vector3(x, 0, z * .16), Vector3(.2, 3.72, .08))
		for y: float in [-1.76, -1.2, .72, 1.3, 1.76]:
			gate.box("iron", Vector3(0, y, z * .165), Vector3(4, .16, .07))
			for i in 9:
				gate.rivet("brass", Vector3(-1.8 + i * .45, y, z * .2), Vector3(0, 0, z), .045)
		for i in 7:
			gate.rod("iron", Vector3(-1.5 + i * .5, .8, z * .17), Vector3(-1.5 + i * .5, 1.7, z * .17), .03, 5)
			gate.rod("iron", Vector3(-1.5 + i * .5, -1.7, z * .17), Vector3(-1.5 + i * .5, -1.2, z * .17), .03, 5)
	for i in 13:
		gate.rod("iron", Vector3(-1.92 + i * .32, 1.84, 0), Vector3(-1.92 + i * .32, 2.35, 0), .035, 4, Color.WHITE, .004)
	gate.build(rt.gate, kit, "gate")
	for side: float in [-1.0, 1.0]:
		for i in 7:
			gate.box("warm", Vector3(side * (.27 + i * .5), 0, .235), Vector3(.47, 5.9, .05), Basis.IDENTITY, Color(.6, .5, .46) if i % 2 else Color(.52, .43, .4))
		for y: float in [-2.3, .5, 2.3]:
			gate.box("iron", Vector3(side * 1.75, y, .28), Vector3(3.4, .2, .05))
			gate.rod("iron", Vector3(side * .3, y, .28), Vector3(side * .3, y, .33), .17, 8)
			for i in 6:
				gate.rivet("brass", Vector3(side * (.6 + i * .5), y, .305), Vector3.BACK, .05)
		gate.rod("iron", Vector3(side * .3, -.9, .27), Vector3(side * .3, -.9, .38), .13, 10)
	gate.box("iron", Vector3(0, -.6, .245), Vector3(4.6, .62, .04))
	gate.build(rt.north, kit, "gate")


# --- West ward -------------------------------------------------------------------

## Overlapping courses of slate from an eave up to a ridge.
static func _slates(f: Fittings, eave: Vector3, ridge: Vector3, long: float, rows: int, rng: RandomNumberGenerator) -> void:
	var run := ridge - eave
	var step := run.length() / rows
	var lean := atan2(run.y, absf(run.z))
	var turn := Basis(Vector3.RIGHT, lean * signf(run.z) * -1.0)
	for row in rows:
		var at := eave + run * (row + .5) / rows + Vector3.UP * .03
		var x := -long * .5
		while x < long * .5:
			var wide := minf(rng.randf_range(2.2, 4.5), long * .5 - x)
			var shade := rng.randf_range(.55, .85)
			f.box("slate", at + Vector3(x + wide * .5, 0, 0), Vector3(wide - .02, .07, step * 1.16), turn * Basis(Vector3.RIGHT, signf(run.z) * .05), Color(shade, shade, shade * 1.04))
			x += wide


static func _dormer(f: Fittings, foot: Vector3, out: float, lit: bool, deep: float) -> void:
	var back := foot - Vector3(0, 0, out * deep * .5)
	f.box("warm", back + Vector3(0, .65, 0), Vector3(1.7, 1.3, deep), Basis.IDENTITY, Color(.46, .4, .38))
	f.box("lit" if lit else "moon", foot + Vector3(0, .72, out * .02), Vector3(.98, .86, .04))
	for x: float in [-.52, 0, .52]:
		f.box("warm", foot + Vector3(x, .72, out * .05), Vector3(.07, 1.0, .07), Basis.IDENTITY, Color(.7, .6, .55))
	for y: float in [.24, .72, 1.2]:
		f.box("warm", foot + Vector3(0, y, out * .05), Vector3(1.14, .07, .07), Basis.IDENTITY, Color(.7, .6, .55))
	for lean: float in [-1.0, 1.0]:
		f.box("slate", back + Vector3(lean * .52, 1.72, out * .08), Vector3(1.42, .08, deep + .34), Basis(Vector3.BACK, -lean * .74), Color(.66, .66, .7))
		f.box("warm", foot + Vector3(lean * .5, 1.67, out * .2), Vector3(1.4, .14, .05), Basis(Vector3.BACK, -lean * .74), Color(.6, .5, .46))
	f.box("warm", foot + Vector3(0, 1.52, out * .03), Vector3(1.0, .5, .04), Basis.IDENTITY, Color(.4, .34, .33))
	f.rod("iron", foot + Vector3(0, 2.1, out * .16), foot + Vector3(0, 2.6, out * .16), .03, 5, Color.WHITE, .006)


static func _ward(root: Node3D, kit: Dictionary) -> void:
	var rt: Dictionary = root.get_meta(&"watch_ward")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1506
	# Lime plaster gone grey, streaked under the eaves.
	var plaster: StandardMaterial3D = rt.mats.brick
	plaster.albedo_color = Color("93877a")
	plaster.albedo_texture = Skins._noise(0, .009, 5, [[0.0, "4c443f"], [.34, "8d8176"], [.55, "bdb1a2"], [.8, "d2c7b6"], [1.0, "dcd2c2"]])
	plaster.normal_enabled = true
	plaster.normal_texture = Skins._noise(0, .03, 4, [], 3.0)
	plaster.normal_scale = .5
	plaster.uv1_triplanar = true
	plaster.uv1_world_triplanar = true
	plaster.uv1_scale = Vector3(.3, .2, .3)
	var f := Fittings.new()
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override == rt.mats.slate and visual.mesh is CylinderMesh:
			visual.visible = false
	for x: float in [-47.0, -38.0, -29.0, -20.0]:
		_dormer(f, Vector3(x, 5.3, -3.6), 1.0, int(x) % 2 == 0, 2.6)
		_dormer(f, Vector3(x, 5.4, 4.42), -1.0, int(x) % 2 != 0, .8)
	_slates(f, Vector3(-33, 5.2, -3.25), Vector3(-33, 7.9, -9.6), 41.6, 12, rng)
	f.box("slate", Vector3(-33, 7.98, -9.6), Vector3(41.6, .14, .34), Basis.IDENTITY, Color(.5, .5, .52))
	_slates(f, Vector3(-33, 5.2, -15.9), Vector3(-33, 7.9, -9.6), 41.6, 8, rng)
	for x: float in [-50.5, -42.5, -33.5, -24.5, -15.0]:
		for z: float in [-8.6, 14.6]:
			var foot := Vector3(x, 5.4, z)
			f.box("ashlar", foot + Vector3.UP * 1.9, Vector3(1.3, 3.8, .8), Basis.IDENTITY, Color(.52, .42, .4))
			f.box("ashlar", foot + Vector3.UP * 3.7, Vector3(1.5, .2, 1.0), Basis.IDENTITY, Color(.6, .52, .5))
			for k in 3:
				f.rod("warm", foot + Vector3(-.4 + k * .4, 3.8, 0), foot + Vector3(-.4 + k * .4, 4.35 + (k % 2) * .14, 0), .15, 7, Color(.8, .46, .36), .12)
	# House fronts: jetty brackets, door hoods and steps, sills with something growing.
	for side: float in [-1.0, 1.0]:
		var z := 4.5 if side > 0 else -3.5
		var out := -side
		for i in 10:
			var x := -51.0 + i * 4.0
			for bx: float in [-1.85, .15]:
				f.box("warm", Vector3(x + bx, 2.24, z + out * .2), Vector3(.13, .56, .14), Basis(Vector3.RIGHT, out * .7), Color(.6, .52, .48))
			f.box("warm", Vector3(x - .68, 2.36, z + out * .18), Vector3(1.8, .1, .4), Basis.IDENTITY, Color(.5, .43, .4))
			f.box("ashlar", Vector3(x - .68, .06, z + out * .34), Vector3(1.6, .12, .46), Basis.IDENTITY, Color(.7, .68, .66))
			for k in 4:
				f.box("paint", Vector3(x - 1.23 + k * .366, 1.1, z + out * .1), Vector3(.34, 2.14, .03), Basis.IDENTITY, Color(["33453f", "4a2f2b", "2f3a4c", "453a28"][(i + int(side)) % 4]).lightened(.02 * (k % 2)))
			f.rod("brass", Vector3(x - .1, 1.0, z + out * .1), Vector3(x - .1, 1.0, z + out * .2), .04, 7)
			f.box("warm", Vector3(x, 2.76, z + out * .3), Vector3(1.9, .12, .3), Basis.IDENTITY, Color(.6, .5, .46))
			if i % 3 == 0:
				f.box("warm", Vector3(x, 2.94, z + out * .34), Vector3(1.6, .24, .24), Basis.IDENTITY, Color(.5, .36, .3))
				for k in 12:
					var stem := Vector3(x - .7 + k * .127, 3.04, z + out * .34)
					f.rod("paint", stem, stem + Vector3(rng.randf_range(-.08, .08), rng.randf_range(.14, .34), out * rng.randf_range(-.02, .12)), .02, 4, Color("45543d"), .004)
			# Diagonal braces between the posts.
			var lean := 1.0 if i % 2 else -1.0
			if i < 9:
				f.rod("warm", Vector3(x + 1.2, 2.7 if lean > 0 else 5.0, z + out * .02), Vector3(x + 2.05, 5.0 if lean > 0 else 2.7, z + out * .02), .075, 4, Color(.6, .52, .48))
	# Washing across the lane.
	for x: float in [-36.6, -27.6]:
		var from := Vector3(x, 5.0, -3.4)
		var to := Vector3(x + .5, 5.0, 4.4)
		for i in 8:
			var a := from.lerp(to, i / 8.0) - Vector3.UP * sin(PI * i / 8.0) * .3
			var b := from.lerp(to, (i + 1) / 8.0) - Vector3.UP * sin(PI * (i + 1) / 8.0) * .3
			f.rod("paint", a, b, .014, 4, Color("6d6250"))
			if i in [1, 2, 4, 5, 6]:
				var drop := rng.randf_range(.5, 1.0)
				var dye := Color(LINEN[rng.randi() % LINEN.size()])
				for k in 5:
					var spot := a.lerp(b, .1 + k * .18)
					f.box("paint", spot - Vector3.UP * drop * .5, Vector3(.02, drop, .16), Basis(Vector3.UP, sin(k * 1.9) * .5), dye.darkened(.06 * (k % 2)))
	# Crates and barrels.
	for i in 3:
		var crate := Vector3(-44.0 + i * 6.0, .45, -1.6)
		for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			for face: float in [-1.0, 1.0]:
				var turn := Basis(Vector3.UP.cross(axis), Vector3.UP, axis)
				for y: float in [-.38, .38]:
					f.box("warm", crate + axis * face * .46 + Vector3.UP * y, Vector3(.92, .13, .04), turn, Color(.62, .54, .5))
				f.box("warm", crate + axis * face * .46, Vector3(1.0, .11, .035), turn * Basis(Vector3.BACK, .72), Color(.56, .48, .45))
		var barrel := Vector3(-46.0 + i * 7.0, .55, -1.8)
		for y: float in [-.42, -.14, .14, .42]:
			f.hoop("iron", barrel + Vector3.UP * y, .41, .06, .03, 12)
	# The cellar's plank door and the globe's bracket.
	for k in 5:
		f.box("warm", Vector3(-52.93, 1.15, -.62 + k * .31), Vector3(.05, 2.1, .28), Basis.IDENTITY, Color(.56, .48, .44))
	for y: float in [.55, 1.75]:
		f.box("iron", Vector3(-52.89, y, 0), Vector3(.04, .12, 1.5))
	for i in 4:
		var way := Vector3(1, 0, 0).rotated(Vector3.UP, PI * .25 + PI * .5 * i)
		f.pipe("iron", [Vector3(-32, 3.9, 0) + way * .2, Vector3(-32, 4.25, 0) + way * .75, Vector3(-32, 4.75, 0) + way * .82], .035, 6)
	f.rod("iron", Vector3(-32, 0, 0), Vector3(-32, .5, 0), .5, 10, Color.WHITE, .3)
	f.hoop("brass", Vector3(-32, 1.6, 0), .23, .1, .04, 12)
	f.build(root, kit, "watch_ward", false, 70.0)
	for i in 4:
		var head: Node3D = root.find_child("gaslamp_head_%d" % i, true, false)
		for visual: MeshInstance3D in head.find_child("lamp_case", true, false).find_children("*", "MeshInstance3D", true, false):
			visual.visible = false
		var lamp := Fittings.new()
		_cage(lamp, Vector3(0, .14, 0), .32, .56)
		lamp.rod("iron", Vector3(0, -.1, 0), Vector3(0, .1, 0), .17, 8, Color.WHITE, .12)
		lamp.rod("iron", Vector3(-.42, -.32, 0), Vector3(.42, -.32, 0), .03, 6)
		for side: float in [-1.0, 1.0]:
			lamp.rod("brass", Vector3(side * .42, -.32, 0), Vector3(side * .5, -.32, 0), .05, 6)
		lamp.rod("iron", Vector3(0, -3.5, 0), Vector3(0, -3.0, 0), .3, 8, Color.WHITE, .16)
		lamp.hoop("iron", Vector3(0, -2.2, 0), .13, .12, .05, 8)
		lamp.build(head, kit, "lamp", false, 60.0)


# --- Curfew arsenal --------------------------------------------------------------

## Poles, shields and hooks on boards along a wall.
static func _rack(f: Fittings, from: Vector3, to: Vector3, out: Vector3) -> void:
	var along := from.direction_to(to)
	var turn := Basis(along, Vector3.UP, along.cross(Vector3.UP))
	var long := from.distance_to(to)
	var mid := (from + to) * .5
	for y: float in [.7, 2.1]:
		f.box("warm", mid + Vector3.UP * y + out * .12, Vector3(long, .16, .16), turn, Color(.6, .52, .48))
	for side: float in [-1.0, 1.0]:
		f.box("warm", mid + along * side * long * .5 + Vector3.UP * 1.3 + out * .12, Vector3(.18, 2.6, .22), turn, Color(.52, .45, .42))
	for i in int(long / .42):
		var foot := from + along * (.25 + i * .42) + out * .26
		if i % 6 == 3:
			var hub := foot + Vector3.UP * 1.42
			f.rod("iron", hub, hub + out * .08, .42, 14, Color.WHITE, .36)
			f.rod("brass", hub + out * .08, hub + out * .14, .16, 10, Color.WHITE, .1)
			continue
		if i % 6 in [2, 4]:
			continue
		var top := 2.9 + (i % 3) * .1
		f.rod("warm", foot, foot + Vector3.UP * top, .026, 5, Color(.66, .52, .45))
		f.rod("iron", foot + Vector3.UP * top, foot + Vector3.UP * (top + .5), .045, 4, Color.WHITE, .004)
		f.box("iron", foot + Vector3.UP * (top - .02) + along * .13, Vector3(.24, .34, .025), turn)
		f.rod("iron", foot + Vector3.UP * (top - .04), foot + Vector3.UP * (top + .06) - along * .24, .026, 4, Color.WHITE, .005)


static func _arsenal(root: Node3D, kit: Dictionary) -> void:
	var f := Fittings.new()
	_rack(f, Vector3(14.4, 0, 15.45), Vector3(20.6, 0, 15.45), Vector3.FORWARD)
	_rack(f, Vector3(22.4, 0, -15.45), Vector3(33.2, 0, -15.45), Vector3.BACK)
	_rack(f, Vector3(33.72, 0, 5.2), Vector3(33.72, 0, 11.8), Vector3.LEFT)
	_rack(f, Vector3(33.72, 0, -15.0), Vector3(33.72, 0, -9.8), Vector3.LEFT)
	_rack(f, Vector3(12.55, 0, 5.0), Vector3(12.55, 0, 11.0), Vector3.RIGHT)
	# Stores inside the depot: shelves of seized lamps and boxed orders.
	for side: float in [-1.0, 1.0]:
		for bay in 5:
			var foot := Vector3(36.4 + bay * 3.1, 0, side * 15.3)
			for y: float in [.35, 1.35, 2.35, 3.3]:
				f.box("warm", foot + Vector3.UP * y, Vector3(2.8, .07, .55), Basis.IDENTITY, Color(.58, .5, .46))
			for x: float in [-1.42, 1.42]:
				f.box("warm", foot + Vector3(x, 1.7, 0), Vector3(.1, 3.4, .58), Basis.IDENTITY, Color(.5, .43, .4))
			for row in 3:
				for k in 5:
					var at := foot + Vector3(-1.1 + k * .55, .39 + row, -side * .04)
					match (k + row * 2 + bay) % 4:
						0:
							f.box("paint", at + Vector3.UP * .22, Vector3(.44, .42, .36), Basis.IDENTITY, Color("5b4a38"))
							f.box("paint", at + Vector3(0, .24, -side * .185), Vector3(.2, .12, .01), Basis.IDENTITY, Color("b8ab8d"))
						1:
							f.rod("iron", at, at + Vector3.UP * .06, .15, 8)
							f.rod("brass", at + Vector3.UP * .06, at + Vector3.UP * .4, .1, 8)
							f.rod("iron", at + Vector3.UP * .4, at + Vector3.UP * .56, .15, 8, Color.WHITE, .03)
						2:
							for b in 4:
								f.box("paint", at + Vector3(-.15 + b * .1, .2 + (b % 2) * .02, 0), Vector3(.085, .38 + (b % 2) * .04, .3), Basis.IDENTITY, Color(["4a2b2b", "2f3b46", "4d432c", "37302e"][b]))
	# The crates in the yard, with rope handles and a lid.
	for i in 3:
		var crate := Vector3(24.0 + i * 2.2, .45, -8.0)
		f.box("warm", crate + Vector3.UP * .48, Vector3(1.28, .07, 1.28), Basis.IDENTITY, Color(.6, .52, .48))
		for x: float in [-.5, .5]:
			for z: float in [-.62, .62]:
				f.box("iron", crate + Vector3(x, 0, z), Vector3(.1, .9, .04))
		if i == 1:
			var upper := crate + Vector3(.1, .88, .05)
			f.box("warm", upper, Vector3(.9, .7, .9), Basis(Vector3.UP, .3), Color(.72, .62, .56))
			f.box("iron", upper, Vector3(.94, .08, .94), Basis(Vector3.UP, .3))
	f.rod("iron", Vector3(20, 0, 8), Vector3(20, .5, 8), .26, 8, Color.WHITE, .13)
	_cage(f, Vector3(20, 3.84, 8), .42, .52)
	# Plates on the barred port and the searchlight's yoke.
	for i in 9:
		f.rod("iron", Vector3(33.7, .05, -8.8 + i * .45), Vector3(33.7, 4.15, -8.8 + i * .45), .04, 5)
	for y: float in [.5, 2.1, 3.7]:
		f.box("iron", Vector3(33.7, y, -7), Vector3(.1, .14, 3.9))
	f.rod("iron", Vector3(26, 0, 12), Vector3(26, .4, 12), .5, 10, Color.WHITE, .3)
	for y: float in [1.6, 3.2, 4.8, 6.4]:
		f.hoop("brass", Vector3(26, y, 12), .235, .1, .04, 10)
	for i in 14:
		f.rod("iron", Vector3(26.22, .5 + i * .45, 11.82), Vector3(26.22, .5 + i * .45, 12.18), .02, 4)
	# The seal desk.
	for i in 3:
		f.box("warm", Vector3(50.42 + i * .58, .46, .47), Vector3(.5, .7, .04), Basis.IDENTITY, Color(.6, .5, .46))
	f.box("warm", Vector3(51, .92, 0), Vector3(1.86, .06, 1.04), Basis.IDENTITY, Color(.72, .6, .54))
	f.build(root, kit, "watch_arsenal", false, 55.0)


# --- Tribunal --------------------------------------------------------------------

static func _haze(parent: Node3D, mesh: Mesh, color: Color, strength: float, round_beam: bool) -> MeshInstance3D:
	var visual := MeshInstance3D.new()
	visual.name = "haze"
	visual.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = HAZE
	mat.set_shader_parameter("glow", color)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("cone", round_beam)
	visual.material_override = mat
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(visual)
	return visual


static func _court(root: Node3D, kit: Dictionary) -> void:
	var rt: Dictionary = root.get_meta(&"watch_verdict")
	var m: Dictionary = rt.mats
	# The sweep is light in the air, not a red tent.
	var cone := (rt.cone as Node3D).get_child(0) as MeshInstance3D
	var beam := cone.mesh as CylinderMesh
	beam.cap_top = false
	beam.cap_bottom = false
	beam.radial_segments = 40
	var haze := ShaderMaterial.new()
	haze.shader = HAZE
	haze.set_shader_parameter("glow", Color("ff7350"))
	haze.set_shader_parameter("strength", .42)
	cone.material_override = haze
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Oak instead of near-black slabs, flags underfoot, and dyed cloth.
	var oak: StandardMaterial3D = kit.timber.duplicate()
	oak.albedo_color = Color("7d6455")
	var floor_look: StandardMaterial3D = kit.floor.duplicate()
	floor_look.albedo_color = Color("8c8274")
	for visual: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if visual.material_override == m.dark_wood:
			visual.material_override = oak
		elif visual.material_override == m.floor:
			visual.material_override = floor_look
		elif visual.material_override == m.banner or visual.material_override == m.grime and visual.mesh is BoxMesh and (visual.mesh as BoxMesh).size.y < .013:
			visual.visible = false
	var f := Fittings.new()
	for side: float in [-1.0, 1.0]:
		for bz: float in [-20.0, -22.4, -24.8, -27.0]:
			var at := Vector3(side * 5.4, 0, bz)
			# Backs in panels, a book ledge, a kneeler, and carved ends.
			for i in 6:
				f.box("warm", at + Vector3(-2.15 + i * .86, .94, .385), Vector3(.7, .66, .03), Basis.IDENTITY, Color(.5, .42, .38))
			f.box("warm", at + Vector3(0, 1.26, .46), Vector3(5.1, .05, .2), Basis(Vector3.RIGHT, .2), Color(.62, .52, .47))
			f.box("warm", at + Vector3(0, .16, .56), Vector3(4.9, .09, .24), Basis.IDENTITY, Color(.55, .3, .28))
			f.box("warm", at + Vector3(0, .24, -.2), Vector3(5.0, .4, .05), Basis.IDENTITY, Color(.42, .35, .32))
			for ex: float in [-2.6, 2.6]:
				var end := at + Vector3(ex, 0, -.02)
				f.box("warm", end + Vector3(0, .1, 0), Vector3(.18, .2, .92), Basis.IDENTITY, Color(.52, .44, .4))
				f.rod("warm", end + Vector3(-.07, 1.2, .3), end + Vector3(.07, 1.2, .3), .2, 10, Color(.6, .5, .45))
				f.rod("warm", end + Vector3(0, 1.36, .3), end + Vector3(0, 1.62, .3), .06, 6, Color(.62, .52, .47), .12)
				f.rod("warm", end + Vector3(0, 1.62, .3), end + Vector3(0, 1.78, .3), .12, 6, Color(.62, .52, .47), .01)
				f.box("warm", end + Vector3(signf(ex) * .06, .62, -.02), Vector3(.03, .7, .5), Basis.IDENTITY, Color(.7, .58, .52))
		# Clerestory lancets over the old barred panes, with the moon in the dust below.
		for wz: float in [-22.0, -28.0, -34.0, -40.0, -46.0]:
			_lancet(f, "moon", Vector3(side * 15.52, 6.2, wz), Vector3(-side, 0, 0), 1.3, 3.0)
			var sheet := QuadMesh.new()
			sheet.size = Vector2(1.7, 7.4)
			var ray := _haze(root, sheet, Color("8fb2ea"), .11, false)
			ray.name = "moon_shaft"
			var fall := Vector3(-side * .72, -.69, .12).normalized()
			var face := Vector3(0, 0, 1).cross(fall).normalized()
			ray.basis = Basis(fall.cross(face).normalized() * -1.0, -fall, face)
			ray.position = Vector3(side * 15.3, 7.6, wz) + fall * 3.7
			ray.visibility_range_end = 45.0
		# Linenfold along the wainscot, under the balcony.
		for i in 40:
			var z := -17.4 - i * .9
			f.box("warm", Vector3(side * 15.45, .86, z), Vector3(.05, 1.16, .7), Basis.IDENTITY, Color(.48, .41, .38))
			f.rod("warm", Vector3(side * 15.42, .38, z), Vector3(side * 15.42, 1.34, z), .05, 5, Color(.6, .5, .46))
		for hz: float in [-24.0, -36.0, -44.0]:
			f.rod("brass", Vector3(side * 13.35, 4.5, hz - .7), Vector3(side * 13.35, 4.5, hz + .7), .035, 6)
			_banner(root, Vector3(side * 13.33, 3.35, hz), -side * PI * .5, Vector2(1.15, 2.2))
		# The dais front, and great columns framing the record.
		for i in 5:
			f.box("warm", Vector3(side * (3.75 + i * 1.12), .66, -44.95), Vector3(.92, .92, .08), Basis.IDENTITY, Color(.55, .46, .42))
			f.box("warm", Vector3(side * (3.75 + i * 1.12), .66, -44.9), Vector3(.62, .62, .05), Basis.IDENTITY, Color(.72, .6, .54))
		for x: float in [10.6, 14.4]:
			f.rod("ashlar", Vector3(side * x, 0, -53.1), Vector3(side * x, .7, -53.1), .62, 10, Color(.6, .57, .54))
			f.rod("ashlar", Vector3(side * x, .7, -53.1), Vector3(side * x, 8.3, -53.1), .36, 12, Color(.74, .7, .66))
			f.rod("ashlar", Vector3(side * x, 8.3, -53.1), Vector3(side * x, 9.0, -53.1), .36, 10, Color(.66, .62, .58), .7)
		_banner(root, Vector3(side * 12.5, 5.2, -53.55), 0.0, Vector2(2.3, 5.4))
		f.rod("brass", Vector3(side * 11.2, 7.95, -53.5), Vector3(side * 13.8, 7.95, -53.5), .05, 6)
		# The magistrate's canopy.
		f.rod("warm", Vector3(side * .95, 1.4, -49.5), Vector3(side * .95, 5.2, -49.5), .1, 8, Color(.66, .55, .49))
		f.rod("brass", Vector3(side * .95, 5.2, -49.5), Vector3(side * .95, 5.55, -49.5), .1, 8, Color.WHITE, .02)
		f.box("warm", Vector3(side * .55, 5.42, -49.35), Vector3(1.3, .12, .7), Basis(Vector3.BACK, -side * .5), Color(.6, .5, .45))
		# Iron wheels of lamps over the public and the well of the court.
		for z: float in [-23.4, -41.0]:
			var hub := Vector3(side * 5.4, 6.0, z)
			f.rod("iron", hub, Vector3(hub.x, 9.7, z), .025, 5)
			f.hoop("iron", hub, 1.15, .1, .05, 16)
			for i in 6:
				var way := Vector3(1, 0, 0).rotated(Vector3.UP, TAU * i / 6)
				f.rod("iron", hub + Vector3.UP * .9, hub + way * 1.15, .016, 4)
				f.rod("iron", hub + way * 1.15 + Vector3.UP * .04, hub + way * 1.15 + Vector3.UP * .1, .1, 7)
				f.rod("lit", hub + way * 1.15 + Vector3.UP * .1, hub + way * 1.15 + Vector3.UP * .32, .05, 6, Color.WHITE, .025)
		# Lamp-posts: an open cage in place of a shut box.
		for lz: float in [-19.0, -25.5, -39.5]:
			var post := Vector3(side * 9.0, 0, lz)
			_cage(f, post + Vector3.UP * 3.42, .34, .5)
			for i in 4:
				var way := Vector3(1, 0, 0).rotated(Vector3.UP, PI * .5 * i)
				f.rod("iron", post + way * .34 + Vector3.UP * .03, post + way * .1 + Vector3.UP * .7, .035, 5)
			f.hoop("brass", post + Vector3.UP * 2.52, .13, .06, .06, 10)
	# The bench: pilasters and a moulded foot; a wire of brass along the dais steps.
	for i in 6:
		f.box("warm", Vector3(-3.5 + i * 1.4, 2.1, -46.86), Vector3(.18, 1.36, .1), Basis.IDENTITY, Color(.72, .6, .54))
	f.box("warm", Vector3(0, 1.5, -46.84), Vector3(7.2, .2, .16), Basis.IDENTITY, Color(.55, .46, .42))
	for at: Vector3 in [Vector3(3.6, .45, -42.6), Vector3(-5.6, .45, -36.0)]:
		for z: float in [-.41, .41]:
			for x: float in [-.52, .52]:
				f.box("warm", at + Vector3(x, 0, z), Vector3(.8, .66, .04), Basis.IDENTITY, Color(.62, .52, .47))
		f.box("warm", at + Vector3(0, .47, 0), Vector3(2.12 if at.x > 0 else 1.74, .05, .94), Basis.IDENTITY, Color(.72, .6, .54))
	f.build(root, kit, "watch_court", false, 60.0)
	for post: Node in root.find_children("*", "MeshInstance3D", true, false):
		var visual := post as MeshInstance3D
		if visual.material_override == m.iron and visual.mesh is BoxMesh and (visual.mesh as BoxMesh).size.is_equal_approx(Vector3(.42, .5, .42)):
			visual.visible = false


static func _banner(root: Node3D, at: Vector3, yaw: float, size: Vector2) -> void:
	var before := root.get_child_count()
	L.vestment(root, at, size, Color("3d5277"))
	var cloth := root.get_child(before) as Node3D
	cloth.rotation.y = yaw
